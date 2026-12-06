package hu.dncs.tracker;

import hu.dncs.tracker.chore.domain.model.ChoreCreationPattern;
import hu.dncs.tracker.chore.domain.model.ChoreRecurrenceUnit;
import hu.dncs.tracker.household.application.suggest.HouseholdSuggestion;
import hu.dncs.tracker.household.application.suggest.HouseholdSuggestionGenerator;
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

import java.util.*;
import java.util.concurrent.atomic.AtomicReference;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.http.MediaType.APPLICATION_JSON;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;

@SpringBootTest(properties = "identity.tokens.secret=dGVzdC1vbmx5LXNpZ25pbmcta2V5LW5vdC1mb3ItcHJvZHVjdGlvbg==")
@AutoConfigureMockMvc
@Import({TestcontainersConfiguration.class, HouseholdSuggestionIntegrationTests.StubGenerator.class})
class HouseholdSuggestionIntegrationTests {
    /** Records what the use case hands to the model instead of calling it. */
    @TestConfiguration
    static class StubGenerator {
        static final AtomicReference<String> context = new AtomicReference<>();

        @Bean @Primary
        HouseholdSuggestionGenerator stubHouseholdSuggestionGenerator() {
            return json -> {
                context.set(json);
                return new HouseholdSuggestion("Sunny Flat", "Four students sharing a kitchen.", List.of(
                        new HouseholdSuggestion.Role("Roommate", "Shares the chores.", Set.of(HouseholdPermission.CHORE_COMPLETE), false),
                        new HouseholdSuggestion.Role("Organizer", "Keeps things running.", Set.of(), true)), List.of(
                        new HouseholdSuggestion.Chore("Feed the cat", null, ChoreCreationPattern.AFTER_COMPLETION, ChoreRecurrenceUnit.DAY, 1),
                        new HouseholdSuggestion.Chore("Bad", null, ChoreCreationPattern.ONCE, null, 1)),
                        "A shared flat needs a simple rota.");
            };
        }
    }

    @Autowired MockMvc mvc;
    @Autowired ObjectMapper mapper;
    @Autowired UserRepository users;
    UUID account;

    @BeforeEach
    void setUp() {
        StubGenerator.context.set(null);
        account = users.saveAndFlush(new User(UUID.randomUUID() + "@test.invalid", "Test", "User")).getId();
    }

    @Test
    void draftsAHouseholdFromTheAnswers() throws Exception {
        var result = send(Map.of("situation", "STUDENTS", "peopleCount", 4, "pets", List.of("CAT"), "home", "APARTMENT",
                "focus", List.of("KITCHEN", "FAIR_SHARING"), "notes", "We cook together", "language", "hu"));

        assertThat(result.getResponse().getStatus()).isEqualTo(200);
        var context = mapper.readTree(StubGenerator.context.get());
        assertThat(context.path("situation").asString()).isEqualTo("STUDENTS");
        assertThat(context.path("peopleCount").asInt()).isEqualTo(4);
        assertThat(context.path("pets").get(0).asString()).isEqualTo("CAT");
        assertThat(context.path("language").asString()).isEqualTo("hu");
        assertThat(context.path("notes").asString()).isEqualTo("We cook together");

        var body = mapper.readTree(result.getResponse().getContentAsString());
        assertThat(body.path("name").asString()).isEqualTo("Sunny Flat");
        assertThat(body.path("roles").get(0).path("name").asString()).isEqualTo("Organizer");
        assertThat(body.path("roles").get(0).path("creator").asBoolean()).isTrue();
        assertThat(body.path("roles").get(0).path("permissions")).hasSize(HouseholdPermission.values().length);
        assertThat(body.path("chores")).hasSize(1);
        assertThat(body.path("chores").get(0).path("recurrenceUnit").asString()).isEqualTo("DAY");
    }

    @Test
    void rejectsAnswersOutsideTheChoices() throws Exception {
        assertThat(send(Map.of("situation", "CASTLE", "peopleCount", 2, "home", "HOUSE", "language", "en"))
                .getResponse().getStatus()).isEqualTo(400);
        assertThat(send(Map.of("situation", "FAMILY", "peopleCount", 0, "home", "HOUSE", "language", "en"))
                .getResponse().getStatus()).isEqualTo(400);
        assertThat(send(Map.of("situation", "FAMILY", "peopleCount", 3, "home", "HOUSE", "language", "en",
                "notes", "x".repeat(501))).getResponse().getStatus()).isEqualTo(400);
        assertThat(StubGenerator.context.get()).isNull();
    }

    @Test
    void requiresSignIn() throws Exception {
        var result = mvc.perform(post("/api/v1/households/suggestion").header("Idempotency-Key", UUID.randomUUID())
                .contentType(APPLICATION_JSON).content("{}")).andReturn();
        assertThat(result.getResponse().getStatus()).isIn(401, 403);
        assertThat(StubGenerator.context.get()).isNull();
    }

    private MvcResult send(Map<String, Object> request) throws Exception {
        return mvc.perform(post("/api/v1/households/suggestion")
                .with(jwt().jwt(jwt -> jwt.subject(account.toString())))
                .header("Idempotency-Key", UUID.randomUUID()).contentType(APPLICATION_JSON)
                .content(mapper.writeValueAsString(request))).andReturn();
    }
}
