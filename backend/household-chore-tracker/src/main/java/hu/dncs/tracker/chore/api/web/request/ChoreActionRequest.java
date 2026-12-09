package hu.dncs.tracker.chore.api.web.request;

import jakarta.validation.constraints.*;

import java.time.Instant;

/**
 * Versions the client acted on. {@code completedAt} is only read when completing: a completion recorded offline
 * sends the time it actually happened.
 */
public record ChoreActionRequest(@NotNull @Min(0) Long version, @Min(0) Long occurrenceVersion,
                                 @Min(0) Long completionVersion, Instant completedAt) {

    public ChoreActionRequest(Long version, Long occurrenceVersion, Long completionVersion) {
        this(version, occurrenceVersion, completionVersion, null);
    }
}
