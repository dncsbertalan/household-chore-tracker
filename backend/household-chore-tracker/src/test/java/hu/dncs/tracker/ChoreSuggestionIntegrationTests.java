package hu.dncs.tracker;

import hu.dncs.tracker.chore.application.model.ChoreSuggestion;
import hu.dncs.tracker.chore.application.port.ChoreSuggestionGenerator;
import hu.dncs.tracker.chore.domain.model.ChoreCreationPattern;
import hu.dncs.tracker.household.application.createhousehold.CreateHouseholdCommand;
import hu.dncs.tracker.household.application.createhousehold.CreateHouseholdRoleCommand;
import hu.dncs.tracker.household.application.createhousehold.CreateHouseholdUseCase;
import hu.dncs.tracker.household.domain.model.HouseholdPermission;
import hu.dncs.tracker.identity.domain.model.User;
import hu.dncs.tracker.identity.infrastructure.persistence.UserRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.ObjectMapper;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.util.*;
import java.util.concurrent.atomic.AtomicReference;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.http.MediaType.APPLICATION_JSON;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;

@SpringBootTest(properties = "identity.tokens.secret=dGVzdC1vbmx5LXNpZ25pbmcta2V5LW5vdC1mb3ItcHJvZHVjdGlvbg==")
@AutoConfigureMockMvc
@Import({TestcontainersConfiguration.class, ChoreSuggestionIntegrationTests.StubGenerator.class})
class ChoreSuggestionIntegrationTests {
    /** Records what the use case hands to the model instead of calling it. */
    @TestConfiguration
    static class StubGenerator {
        static final AtomicReference<String> context = new AtomicReference<>();
        static final AtomicReference<byte[]> photo = new AtomicReference<>();

        @Bean @Primary
        ChoreSuggestionGenerator stubChoreSuggestionGenerator() {
            return (json, jpeg) -> {
                context.set(json);
                photo.set(jpeg);
                return new ChoreSuggestion("Wipe the table", null, ChoreCreationPattern.ONCE, null, 1, null, null,
                        List.of(), 0, "The photo shows crumbs on the table.");
            };
        }
    }

    @Autowired MockMvc mvc;
    @Autowired ObjectMapper mapper;
    @Autowired UserRepository users;
    @Autowired CreateHouseholdUseCase createHousehold;
    UUID account;
    UUID householdId;

    @BeforeEach
    void setUp() {
        StubGenerator.context.set(null);
        StubGenerator.photo.set(null);
        account = users.saveAndFlush(new User(UUID.randomUUID() + "@test.invalid", "Test", "User")).getId();
        householdId = UUID.randomUUID();
        var roleId = UUID.randomUUID();
        createHousehold.execute(new CreateHouseholdCommand(householdId, "Home", null,
                List.of(new CreateHouseholdRoleCommand(roleId, "Member", Set.of(HouseholdPermission.CHORE_CREATE))),
                roleId, UUID.randomUUID()), account);
    }

    @Test
    void suggestsFromTextWithCompactContext() throws Exception {
        var result = send(Map.of("description", "Water the plants", "timeZoneIdentifier", "Europe/Budapest"));
        assertThat(result.getResponse().getStatus()).isEqualTo(200);
        var context = mapper.readTree(StubGenerator.context.get());
        assertThat(context.path("request").asString()).isEqualTo("Water the plants");
        assertThat(context.has("localNow")).isTrue();
        assertThat(context.has("photo")).isFalse();
        assertThat(StubGenerator.photo.get()).isNull();
    }

    @Test
    void suggestsFromPhotoAloneAndStripsItToAJpeg() throws Exception {
        var png = new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(3000, 1500, BufferedImage.TYPE_INT_RGB), "png", png);
        var result = send(Map.of("timeZoneIdentifier", "Europe/Budapest",
                "photo", Map.of("mimeType", "image/png", "data", Base64.getEncoder().encodeToString(png.toByteArray()))));
        assertThat(result.getResponse().getStatus()).isEqualTo(200);
        var jpeg = ImageIO.read(new ByteArrayInputStream(StubGenerator.photo.get()));
        assertThat(jpeg).isNotNull();
        assertThat(Math.max(jpeg.getWidth(), jpeg.getHeight())).isLessThanOrEqualTo(1024);
        assertThat(mapper.readTree(StubGenerator.context.get()).has("photo")).isTrue();
    }

    @Test
    void rejectsARequestWithNeitherTextNorPhoto() throws Exception {
        var result = send(Map.of("description", "  ", "timeZoneIdentifier", "Europe/Budapest"));
        assertThat(result.getResponse().getStatus()).isEqualTo(400);
        assertThat(StubGenerator.context.get()).isNull();
    }

    @Test
    void rejectsAPhotoThatIsNotAnImage() throws Exception {
        var result = send(Map.of("timeZoneIdentifier", "Europe/Budapest",
                "photo", Map.of("mimeType", "image/jpeg", "data", Base64.getEncoder().encodeToString("not an image".getBytes()))));
        assertThat(result.getResponse().getStatus()).isEqualTo(400);
        assertThat(StubGenerator.context.get()).isNull();
    }

    private MvcResult send(Map<String, Object> request) throws Exception {
        return mvc.perform(post("/api/v1/households/" + householdId + "/chores/suggestion")
                .with(jwt().jwt(jwt -> jwt.subject(account.toString())))
                .header("Idempotency-Key", UUID.randomUUID()).contentType(APPLICATION_JSON)
                .content(mapper.writeValueAsString(request))).andReturn();
    }
}
