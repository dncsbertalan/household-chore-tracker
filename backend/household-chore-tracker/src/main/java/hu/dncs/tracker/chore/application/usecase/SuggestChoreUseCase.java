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
import hu.dncs.tracker.image.LocalImageStore;
import java.io.ByteArrayInputStream;
import java.io.IOException;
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
    private final LocalImageStore images;
    /** Longest side of a photo sent to the model. Enough to recognize a task, small enough to stay fast. */
    private static final int PHOTO_MAX_SIDE = 1024;
    private final Semaphore slots = new Semaphore(4);

    public ChoreSuggestion execute(UUID householdId, UUID userId, String description, String zone) {
        return execute(householdId, userId, description, zone, null);
    }

    /** @param photoBase64 an optional JPEG or PNG photo of the task, base64 encoded */
    public ChoreSuggestion execute(UUID householdId, UUID userId, String description, String zone, String photoBase64) {
        authorization.requirePermission(householdId, userId, CHORE_CREATE);
        try { ZoneId.of(zone); } catch (Exception e) { throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Invalid time zone."); }
        var text = description == null ? "" : description.strip();
        if (text.isEmpty() && photoBase64 == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Describe the chore or attach a photo.");
        }
        var photo = photoBase64 == null ? null : sanitize(photoBase64);
        if (!slots.tryAcquire()) throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS, "Generation is busy. Try again shortly.");
        try {
            var context = contexts.build(householdId, userId, text, zone, photo != null);
            var draft = generator.generate(context.json(), photo);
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

    /** Decodes and re-encodes the photo, which rejects anything that is not a real image and strips its metadata. */
    private byte[] sanitize(String base64) {
        byte[] bytes;
        try { bytes = Base64.getMimeDecoder().decode(base64); }
        catch (IllegalArgumentException e) { throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "The photo is not valid base64."); }
        try { return images.toJpeg(new ByteArrayInputStream(bytes), PHOTO_MAX_SIDE); }
        catch (IOException e) { throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "The photo could not be read."); }
    }
}
