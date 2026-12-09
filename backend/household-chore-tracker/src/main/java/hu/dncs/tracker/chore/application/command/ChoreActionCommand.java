package hu.dncs.tracker.chore.application.command;

import java.time.Instant;

/** {@code completedAt} is optional; when absent the server's clock decides when a completion happened. */
public record ChoreActionCommand(Long version, Long occurrenceVersion, Long completionVersion, Instant completedAt) {

    public ChoreActionCommand(Long version, Long occurrenceVersion, Long completionVersion) {
        this(version, occurrenceVersion, completionVersion, null);
    }
}
