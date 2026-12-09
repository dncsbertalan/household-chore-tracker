package hu.dncs.tracker;

import hu.dncs.tracker.household.application.createhousehold.CreateHouseholdCommand;
import hu.dncs.tracker.household.application.createhousehold.CreateHouseholdRoleCommand;
import hu.dncs.tracker.household.application.createhousehold.CreateHouseholdUseCase;
import hu.dncs.tracker.household.domain.model.HouseholdPermission;
import hu.dncs.tracker.identity.domain.model.User;
import hu.dncs.tracker.identity.infrastructure.persistence.UserRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpMethod;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.ObjectMapper;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.EnumSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

import static hu.dncs.tracker.household.domain.model.HouseholdPermission.HOUSEHOLD_UPDATE;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.csrf;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties = "identity.tokens.secret=dGVzdC1vbmx5LXNpZ25pbmcta2V5LW5vdC1mb3ItcHJvZHVjdGlvbg==")
@AutoConfigureMockMvc
@Import(TestcontainersConfiguration.class)
class HouseholdImageIntegrationTests {
    @TempDir static Path directory;
    @DynamicPropertySource
    static void images(DynamicPropertyRegistry registry) {
        registry.add("images.directory", directory::toString);
    }

    @Autowired MockMvc mvc;
    @Autowired ObjectMapper mapper;
    @Autowired UserRepository users;
    @Autowired CreateHouseholdUseCase createHousehold;

    @Test
    void editorsSetReplaceAndRemoveThePictureAndDeletingTheHouseholdRemovesIt() throws Exception {
        var editor = household(Set.of(HOUSEHOLD_UPDATE));
        var path = "/api/v1/households/" + editor.home() + "/image";

        var first = upload(path, editor.auth());
        mvc.perform(get("/api/v1/households/summaries").with(editor.auth()))
                .andExpect(jsonPath("$[0].imageUrl").value(first));
        mvc.perform(get(first).with(editor.auth())).andExpect(status().isOk());

        var second = upload(path, editor.auth());
        assertThat(second).isNotEqualTo(first);
        mvc.perform(get(first).with(editor.auth())).andExpect(status().isNotFound());

        mvc.perform(delete(path).with(editor.auth()).with(csrf()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.imageUrl").doesNotExist());
        mvc.perform(get(second).with(editor.auth())).andExpect(status().isNotFound());

        var last = upload(path, editor.auth());
        var owner = household(EnumSet.allOf(HouseholdPermission.class));
        upload("/api/v1/households/" + owner.home() + "/image", owner.auth());
        var version = mapper.readTree(mvc.perform(get("/api/v1/households/" + owner.home()).with(owner.auth()))
                .andReturn().getResponse().getContentAsByteArray()).get("version").asLong();
        mvc.perform(delete("/api/v1/households/" + owner.home()).param("version", String.valueOf(version)).param("confirmed", "true")
                        .header("Idempotency-Key", UUID.randomUUID()).with(owner.auth()).with(csrf()))
                .andExpect(status().isNoContent());
        try (var files = Files.list(directory)) {
            assertThat(files.map(file -> "/api/v1/images/" + file.getFileName().toString().replace(".jpg", "")).toList())
                    .containsExactly(last);
        }
    }

    @Test
    void membersWithoutTheUpdatePermissionCannotChangeThePicture() throws Exception {
        var member = household(EnumSet.complementOf(EnumSet.of(HOUSEHOLD_UPDATE)));
        var path = "/api/v1/households/" + member.home() + "/image";
        mvc.perform(multipart(HttpMethod.PUT, path).file(picture()).with(member.auth()).with(csrf()))
                .andExpect(status().isForbidden());
        mvc.perform(delete(path).with(member.auth()).with(csrf())).andExpect(status().isForbidden());
        var outsider = household(EnumSet.allOf(HouseholdPermission.class));
        mvc.perform(multipart(HttpMethod.PUT, path).file(picture()).with(outsider.auth()).with(csrf()))
                .andExpect(status().is4xxClientError());
    }

    private String upload(String path, RequestPostProcessor auth) throws Exception {
        var response = mvc.perform(multipart(HttpMethod.PUT, path).file(picture()).with(auth).with(csrf()))
                .andExpect(status().isOk()).andReturn().getResponse();
        return mapper.readTree(response.getContentAsByteArray()).get("imageUrl").asString();
    }

    private static MockMultipartFile picture() throws Exception {
        var bytes = new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(4, 4, BufferedImage.TYPE_INT_RGB), "png", bytes);
        return new MockMultipartFile("image", "picture.png", "image/png", bytes.toByteArray());
    }

    private Fixture household(Set<HouseholdPermission> grants) {
        var user = users.saveAndFlush(new User(UUID.randomUUID() + "@test.invalid", "Picture", "Editor")).getId();
        var home = UUID.randomUUID();
        var role = UUID.randomUUID();
        createHousehold.execute(new CreateHouseholdCommand(home, "Home", null,
                List.of(new CreateHouseholdRoleCommand(role, "Role", grants)), role, UUID.randomUUID()), user);
        return new Fixture(home, jwt().jwt(token -> token.subject(user.toString())));
    }

    private record Fixture(UUID home, RequestPostProcessor auth) {}
}
