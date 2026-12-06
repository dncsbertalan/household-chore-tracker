package hu.dncs.tracker.household.application.suggest;

import hu.dncs.tracker.chore.domain.model.ChoreCreationPattern;
import hu.dncs.tracker.chore.domain.model.ChoreRecurrenceUnit;
import hu.dncs.tracker.household.domain.model.HouseholdPermission;
import java.util.List;
import java.util.Set;

/** A draft household for the user to review and edit. Nothing is saved until they create it. */
public record HouseholdSuggestion(String name, String description, List<Role> roles, List<Chore> chores, String explanation) {
    /** @param creator whether the person creating the household gets this role */
    public record Role(String name, String description, Set<HouseholdPermission> permissions, boolean creator) {}
    /** Starter chores have no dates: they recur after each completion or are done whenever needed. */
    public record Chore(String title, String description, ChoreCreationPattern pattern, ChoreRecurrenceUnit recurrenceUnit,
                        int recurrenceInterval) {}
}
