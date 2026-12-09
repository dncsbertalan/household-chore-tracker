package hu.dncs.tracker.household.api.web.response;

import hu.dncs.tracker.chore.domain.model.ChoreCreationPattern;
import hu.dncs.tracker.chore.domain.model.ChoreRecurrenceUnit;
import hu.dncs.tracker.household.application.suggest.HouseholdSuggestion;
import hu.dncs.tracker.household.domain.model.HouseholdPermission;
import java.util.List;
import java.util.Set;

/** A draft household for the user to review and edit. Nothing is saved until they create it. */
public record HouseholdSuggestionResponse(String name, String description, List<Role> roles, List<Chore> chores,
                                          String explanation) {
    /** @param creator whether the person creating the household gets this role */
    public record Role(String name, String description, Set<HouseholdPermission> permissions, boolean creator) {}
    public record Chore(String title, String description, ChoreCreationPattern pattern, ChoreRecurrenceUnit recurrenceUnit,
                        int recurrenceInterval) {}

    public static HouseholdSuggestionResponse from(HouseholdSuggestion suggestion) {
        return new HouseholdSuggestionResponse(suggestion.name(), suggestion.description(),
                suggestion.roles().stream().map(r -> new Role(r.name(), r.description(), r.permissions(), r.creator())).toList(),
                suggestion.chores().stream().map(c -> new Chore(c.title(), c.description(), c.pattern(), c.recurrenceUnit(),
                        c.recurrenceInterval())).toList(),
                suggestion.explanation());
    }
}
