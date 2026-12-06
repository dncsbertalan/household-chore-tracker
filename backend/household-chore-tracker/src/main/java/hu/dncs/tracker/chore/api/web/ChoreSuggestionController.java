package hu.dncs.tracker.chore.api.web;

import hu.dncs.tracker.chore.application.model.ChoreSuggestion;
import hu.dncs.tracker.chore.application.usecase.SuggestChoreUseCase;
import hu.dncs.tracker.identity.api.web.CurrentUserId;
import hu.dncs.tracker.idempotency.api.web.Idempotent;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/households/{householdId}/chores/suggestion")
@RequiredArgsConstructor
class ChoreSuggestionController {
    private final SuggestChoreUseCase suggest;
    record Request(@NotBlank @Size(max = 2000) String description, @NotBlank @Size(max = 100) String timeZoneIdentifier) {}
    @PostMapping
    @Idempotent("chore.suggest")
    ChoreSuggestion suggest(@PathVariable UUID householdId, @CurrentUserId UUID userId, @Valid @RequestBody Request request) {
        return suggest.execute(householdId, userId, request.description(), request.timeZoneIdentifier());
    }
}
