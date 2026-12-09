package hu.dncs.tracker;

import hu.dncs.tracker.identity.api.web.response.CurrentUserResponse;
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
import tools.jackson.databind.ObjectMapper;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.nio.file.*;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties = "identity.tokens.secret=dGVzdC1vbmx5LXNpZ25pbmcta2V5LW5vdC1mb3ItcHJvZHVjdGlvbg==")
@AutoConfigureMockMvc
@Import(TestcontainersConfiguration.class)
class ProfileImageIntegrationTests {
    @TempDir static Path directory;
    @DynamicPropertySource
    static void images(DynamicPropertyRegistry registry) {
        registry.add("images.directory", directory::toString);
    }

    @Autowired MockMvc mvc;
    @Autowired ObjectMapper mapper;
    @Autowired UserRepository users;

    @Test
    void uploadsReadsAndReplacesOnlyTheAuthenticatedUsersPicture() throws Exception {
        var user = users.saveAndFlush(new User(UUID.randomUUID() + "@example.com", "Profile", "Test"));
        var auth = jwt().jwt(token -> token.subject(user.getId().toString()));
        var bytes = new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(4, 4, BufferedImage.TYPE_INT_RGB), "png", bytes);
        var file = new MockMultipartFile("image", "picture.png", "image/png", bytes.toByteArray());
        var profile = "/api/v1/users/me/profile-image";
        var general = mvc.perform(multipart("/api/v1/images").file(file).with(auth).with(csrf()))
                .andExpect(status().isCreated()).andReturn().getResponse().getHeader("Location");
        mvc.perform(get(general)).andExpect(status().isUnauthorized());
        mvc.perform(get(general).with(auth)).andExpect(status().isOk()).andExpect(content().contentType("image/jpeg"));

        var created = mvc.perform(multipart(HttpMethod.PUT, profile).file(file).with(auth).with(csrf()))
                .andExpect(status().isOk()).andReturn().getResponse();
        var first = mapper.readValue(created.getContentAsByteArray(), CurrentUserResponse.class).profileImageUrl();
        var invalid = new MockMultipartFile("image", "fake.jpg", "image/jpeg", new byte[]{1, 2, 3});
        mvc.perform(multipart(HttpMethod.PUT, profile).file(invalid).with(auth).with(csrf()))
                .andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/users/me").with(auth)).andExpect(jsonPath("$.profileImageUrl").value(first));
        mvc.perform(get(first).with(auth)).andExpect(status().isOk());
        var replaced = mvc.perform(multipart(HttpMethod.PUT, profile).file(file).with(auth).with(csrf()))
                .andExpect(status().isOk()).andReturn().getResponse();
        var second = mapper.readValue(replaced.getContentAsByteArray(), CurrentUserResponse.class).profileImageUrl();
        assertThat(second).isNotEqualTo(first);
        mvc.perform(get(first).with(auth)).andExpect(status().isNotFound());
        mvc.perform(get(second).with(auth)).andExpect(status().isOk());
        try (var files = Files.list(directory)) {
            assertThat(files.count()).isEqualTo(2);
        }
        mvc.perform(delete(profile).with(auth).with(csrf()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.profileImageUrl").doesNotExist());
        mvc.perform(get(second).with(auth)).andExpect(status().isNotFound());
    }
}
