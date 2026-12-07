package hu.dncs.tracker.realtime;

import com.fasterxml.jackson.annotation.JsonInclude;

import java.util.UUID;

/** The payload of every person-facing event; each type fills only the fields it needs. */
@JsonInclude(JsonInclude.Include.NON_NULL)
record ActivityPayload(UUID householdId, String householdName, UUID choreId, UUID completionId, String choreTitle,
                       UUID invitationId, String actorName, String subjectName, String detail) {
    static ActivityPayload chore(UUID householdId, UUID choreId, UUID completionId, String choreTitle, String actorName) {
        return new ActivityPayload(householdId, null, choreId, completionId, choreTitle, null, actorName, null, null);
    }
}
