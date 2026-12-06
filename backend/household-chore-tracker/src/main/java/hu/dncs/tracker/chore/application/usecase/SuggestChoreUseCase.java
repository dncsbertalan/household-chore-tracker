package hu.dncs.tracker.chore.application.usecase;

import hu.dncs.tracker.chore.application.*;
import hu.dncs.tracker.chore.application.model.ChoreSuggestion;
import hu.dncs.tracker.chore.application.port.ChoreSuggestionGenerator;
import hu.dncs.tracker.chore.domain.model.ChoreCreationPattern;
import hu.dncs.tracker.household.application.HouseholdAuthorizationService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.http.HttpStatus;
import java.time.ZoneId;
import java.util.*;
import java.util.concurrent.Semaphore;
import static hu.dncs.tracker.household.domain.model.HouseholdPermission.CHORE_CREATE;

@Service
@RequiredArgsConstructor
public class SuggestChoreUseCase {
    private final HouseholdAuthorizationService authorization;
    private final ChoreSuggestionContext contexts;
    private final ChoreSuggestionGenerator generator;
    private final ChoreInputValidator validator;
    private final Semaphore slots = new Semaphore(4);

    public ChoreSuggestion execute(UUID householdId, UUID userId, String description, String zone) {
        authorization.requirePermission(householdId, userId, CHORE_CREATE);
        try { ZoneId.of(zone); } catch (Exception e) { throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Invalid time zone."); }
        if (!slots.tryAcquire()) throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS, "Generation is busy. Try again shortly.");
        try {
            var context = contexts.build(householdId, userId, description, zone);
            var draft = generator.generate(context.json());
            // Model output is untrusted. Never let it choose another household or invent member IDs.
            if (draft == null || draft.pattern() == null || draft.assignedMemberIds() == null
                    || !context.memberIds().containsAll(draft.assignedMemberIds())
                    || draft.explanation() == null || draft.explanation().length() > 800
                    || draft.recurrenceInterval() > 10000) {
                throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "The generated draft was invalid. Try rephrasing the request.");
            }
            try {
                validator.validate(householdId, draft.title(), draft.description(), draft.pattern(), draft.recurrenceUnit(),
                    draft.recurrenceInterval(), draft.pattern() == ChoreCreationPattern.ONCE ? null : draft.scheduledAt(),
                    draft.scheduledAt(), draft.dueAt(), zone, draft.assignedMemberIds(), draft.requiredApprovalCount(),
                    draft.pattern() != ChoreCreationPattern.ON_DEMAND);
            } catch (RuntimeException e) {
                throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "The generated draft was invalid. Try rephrasing the request.");
            }
            authorization.requirePermission(householdId, userId, CHORE_CREATE);
            // The iOS ISO8601 decoder expects whole seconds.
            return new ChoreSuggestion(draft.title(), draft.description(), draft.pattern(), draft.recurrenceUnit(),
                    draft.recurrenceInterval(),
                    draft.scheduledAt() == null ? null : draft.scheduledAt().truncatedTo(java.time.temporal.ChronoUnit.SECONDS),
                    draft.dueAt() == null ? null : draft.dueAt().truncatedTo(java.time.temporal.ChronoUnit.SECONDS),
                    draft.assignedMemberIds(), draft.requiredApprovalCount(), draft.explanation());
        } finally { slots.release(); }
    }
}
