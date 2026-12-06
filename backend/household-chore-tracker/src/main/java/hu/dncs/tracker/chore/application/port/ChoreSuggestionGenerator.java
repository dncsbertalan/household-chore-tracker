package hu.dncs.tracker.chore.application.port;

import hu.dncs.tracker.chore.application.model.ChoreSuggestion;

public interface ChoreSuggestionGenerator {
    /**
     * @param contextJson the request and household context, as untrusted data
     * @param photoJpeg an optional photo of the task, as a sanitized JPEG, or {@code null}
     */
    ChoreSuggestion generate(String contextJson, byte[] photoJpeg);
}
