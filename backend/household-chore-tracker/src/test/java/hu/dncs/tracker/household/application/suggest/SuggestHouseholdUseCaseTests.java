package hu.dncs.tracker.household.application.suggest;

import hu.dncs.tracker.chore.domain.model.ChoreCreationPattern;
import hu.dncs.tracker.chore.domain.model.ChoreRecurrenceUnit;
import hu.dncs.tracker.household.application.suggest.HouseholdSuggestion.Chore;
import hu.dncs.tracker.household.application.suggest.HouseholdSuggestion.Role;
import hu.dncs.tracker.household.domain.model.HouseholdPermission;
import org.junit.jupiter.api.Test;
import org.springframework.web.server.ResponseStatusException;

import java.util.EnumSet;
import java.util.List;
import java.util.Set;
import java.util.stream.IntStream;

import static hu.dncs.tracker.household.domain.model.HouseholdPermission.*;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class SuggestHouseholdUseCaseTests {
    private static Chore chore(String title, ChoreCreationPattern pattern, ChoreRecurrenceUnit unit, int interval) {
        return new Chore(title, "", pattern, unit, interval);
    }

    @Test
    void putsTheCreatorRoleFirstWithEveryPermission() {
        var draft = new HouseholdSuggestion("  Kovács family ", "Our home", List.of(
                new Role("Kid", "Helps out", Set.of(CHORE_COMPLETE, HOUSEHOLD_DELETE), false),
                new Role("Parent", "Runs things", Set.of(CHORE_CREATE), true)), List.of(), "Fits");

        var result = SuggestHouseholdUseCase.sanitize(draft);

        assertThat(result.name()).isEqualTo("Kovács family");
        assertThat(result.roles()).extracting(Role::name).containsExactly("Parent", "Kid");
        assertThat(result.roles().get(0).creator()).isTrue();
        assertThat(result.roles().get(0).permissions()).isEqualTo(EnumSet.allOf(HouseholdPermission.class));
        assertThat(result.roles().get(1).creator()).isFalse();
        assertThat(result.roles().get(1).permissions()).containsExactly(CHORE_COMPLETE);
    }

    @Test
    void makesTheFirstRoleTheCreatorWhenNoneIsMarkedAndDropsDuplicates() {
        var draft = new HouseholdSuggestion("Flat", null, List.of(
                new Role("Roommate", null, Set.of(CHORE_SELF_APPROVE_COMPLETION), false),
                new Role("roommate ", null, Set.of(), false),
                new Role(" ", null, Set.of(), true)), null, null);

        var result = SuggestHouseholdUseCase.sanitize(draft);

        assertThat(result.roles()).hasSize(1);
        assertThat(result.roles().get(0).creator()).isTrue();
        assertThat(result.description()).isEmpty();
        assertThat(result.chores()).isEmpty();
    }

    @Test
    void removesSelfApprovalWithoutApproval() {
        var draft = new HouseholdSuggestion("Flat", null, List.of(
                new Role("Organizer", null, Set.of(), true),
                new Role("Roommate", null, Set.of(CHORE_COMPLETE, CHORE_SELF_APPROVE_COMPLETION), false)), List.of(), null);

        assertThat(SuggestHouseholdUseCase.sanitize(draft).roles().get(1).permissions()).containsExactly(CHORE_COMPLETE);
    }

    @Test
    void keepsOnlyStarterChoresWithoutDates() {
        var draft = new HouseholdSuggestion("Home", null, List.of(new Role("Owner", null, Set.of(), true)), List.of(
                chore("Walk the dog", ChoreCreationPattern.AFTER_COMPLETION, ChoreRecurrenceUnit.DAY, 1),
                chore("Walk the dog", ChoreCreationPattern.AFTER_COMPLETION, ChoreRecurrenceUnit.DAY, 1),
                chore("Hourly", ChoreCreationPattern.AFTER_COMPLETION, ChoreRecurrenceUnit.HOUR, 1),
                chore("No unit", ChoreCreationPattern.AFTER_COMPLETION, null, 1),
                chore("Too rare", ChoreCreationPattern.AFTER_COMPLETION, ChoreRecurrenceUnit.DAY, 400),
                chore("Scheduled", ChoreCreationPattern.FIXED, ChoreRecurrenceUnit.WEEK, 1),
                chore("Fix the tap", ChoreCreationPattern.ON_DEMAND, ChoreRecurrenceUnit.WEEK, 3)), null);

        var chores = SuggestHouseholdUseCase.sanitize(draft).chores();

        assertThat(chores).extracting(Chore::title).containsExactly("Walk the dog", "Fix the tap");
        assertThat(chores.get(1).recurrenceUnit()).isNull();
        assertThat(chores.get(1).recurrenceInterval()).isEqualTo(1);
    }

    @Test
    void capsRolesAndChoresAndClipsLongText() {
        var roles = IntStream.range(0, 10).mapToObj(i -> new Role("Role " + i, null, Set.<HouseholdPermission>of(), i == 0)).toList();
        var chores = IntStream.range(0, 20).mapToObj(i -> chore("Chore " + i, ChoreCreationPattern.ON_DEMAND, null, 1)).toList();
        var draft = new HouseholdSuggestion("x".repeat(300), "y".repeat(900), roles, chores, null);

        var result = SuggestHouseholdUseCase.sanitize(draft);

        assertThat(result.name()).hasSize(100);
        assertThat(result.description()).hasSize(500);
        assertThat(result.roles()).hasSize(SuggestHouseholdUseCase.MAX_ROLES);
        assertThat(result.chores()).hasSize(SuggestHouseholdUseCase.MAX_CHORES);
    }

    @Test
    void rejectsADraftWithoutANameOrRoles() {
        assertThatThrownBy(() -> SuggestHouseholdUseCase.sanitize(new HouseholdSuggestion(" ", null,
                List.of(new Role("Owner", null, Set.of(), true)), List.of(), null))).isInstanceOf(ResponseStatusException.class);
        assertThatThrownBy(() -> SuggestHouseholdUseCase.sanitize(new HouseholdSuggestion("Home", null, List.of(), List.of(), null)))
                .isInstanceOf(ResponseStatusException.class);
        assertThatThrownBy(() -> SuggestHouseholdUseCase.sanitize(null)).isInstanceOf(ResponseStatusException.class);
    }
}
