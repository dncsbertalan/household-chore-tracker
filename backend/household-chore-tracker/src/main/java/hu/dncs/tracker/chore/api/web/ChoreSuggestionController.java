package hu.dncs.tracker.chore.api.web;

import hu.dncs.tracker.chore.api.web.response.ChoreSuggestionResponse;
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
    /** A photo as base64. Idempotent bodies are capped at 1 MiB, so clients send a downscaled JPEG. */
    record Photo(@NotBlank @Pattern(regexp = "image/(jpeg|png)") String mimeType, @NotBlank @Size(max = 900_000) String data) {}
    record Request(@Size(max = 2000) String description, @NotBlank @Size(max = 100) String timeZoneIdentifier, @Valid Photo photo) {}
    @PostMapping
    @Idempotent("chore.suggest")
    ChoreSuggestionResponse suggest(@PathVariable UUID householdId, @CurrentUserId UUID userId, @Valid @RequestBody Request request) {
        return ChoreSuggestionResponse.from(suggest.execute(householdId, userId, request.description(),
                request.timeZoneIdentifier(), request.photo() == null ? null : request.photo().data()));
    }
}
