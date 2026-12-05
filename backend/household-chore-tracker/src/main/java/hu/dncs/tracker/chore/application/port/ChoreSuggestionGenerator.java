package hu.dncs.tracker.chore.application.port;

import hu.dncs.tracker.chore.application.model.ChoreSuggestion;

public interface ChoreSuggestionGenerator {
    ChoreSuggestion generate(String contextJson);
}
