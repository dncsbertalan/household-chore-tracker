package hu.dncs.tracker.household.application.suggest;

public interface HouseholdSuggestionGenerator {
    /** @param contextJson the user's answers, as untrusted data */
    HouseholdSuggestion generate(String contextJson);
}
