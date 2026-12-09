package hu.dncs.tracker.chore.api.web;

import hu.dncs.tracker.chore.application.usecase.ChoreCompletionUseCase;
import hu.dncs.tracker.chore.api.web.request.ChoreActionRequest;
import hu.dncs.tracker.chore.application.command.ChoreActionCommand;
import hu.dncs.tracker.chore.domain.model.ChoreApprovalDecision;

import hu.dncs.tracker.chore.application.usecase.GetChoreUseCase;
import hu.dncs.tracker.chore.application.usecase.DeleteChoreUseCase;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.RequestParam;
import jakarta.validation.constraints.Min;
import hu.dncs.tracker.chore.application.usecase.UpdateChoreUseCase;
import hu.dncs.tracker.chore.api.web.request.UpdateChoreRequest;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;

import hu.dncs.tracker.chore.application.usecase.GetChoresUseCase;
import org.springframework.web.bind.annotation.GetMapping;
import java.util.List;

import hu.dncs.tracker.chore.api.web.request.CreateChoreRequest;
import hu.dncs.tracker.chore.api.web.response.ChoreResponse;
import hu.dncs.tracker.chore.application.usecase.CreateChoreUseCase;
import hu.dncs.tracker.idempotency.api.web.Idempotent;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.net.URI;
import java.util.UUID;
import hu.dncs.tracker.chore.api.web.response.ChoreHistoryEntryResponse;
import hu.dncs.tracker.chore.api.web.response.ChoreSummaryResponse;

@RestController
@RequestMapping("/api/v1/chores")
@RequiredArgsConstructor
class ChoreController {
    private final CreateChoreUseCase createChoreUseCase;

    private final GetChoresUseCase getChores;
    private final ChoreResponseMapper responses;
    private final UpdateChoreUseCase updateChore;

    private final ChoreCompletionUseCase completion;

    @PostMapping("/{id}/occurrences")
    @Idempotent("chore.occurrence.start")
    ChoreResponse start(@PathVariable UUID id, @Valid @RequestBody ChoreActionRequest request, Authentication auth) {
        return responses.from(completion.start(id, action(request), UUID.fromString(auth.getName())));
    }

    @PostMapping("/{id}/occurrences/{occurrenceId}/complete")
    @Idempotent("chore.complete")
    ChoreResponse complete(@PathVariable UUID id, @PathVariable UUID occurrenceId,
            @Valid @RequestBody ChoreActionRequest request, Authentication auth) {
        return responses.from(completion.complete(id, occurrenceId, action(request), UUID.fromString(auth.getName())));
    }

    @PostMapping("/{id}/completions/{completionId}/approve")
    @Idempotent("chore.completion.approve")
    ChoreResponse approve(@PathVariable UUID id, @PathVariable UUID completionId,
            @Valid @RequestBody ChoreActionRequest request, Authentication auth) {
        return responses.from(completion.review(id, completionId, ChoreApprovalDecision.APPROVED,
                action(request), UUID.fromString(auth.getName())));
    }

    @PostMapping("/{id}/completions/{completionId}/reject")
    @Idempotent("chore.completion.reject")
    ChoreResponse reject(@PathVariable UUID id, @PathVariable UUID completionId,
            @Valid @RequestBody ChoreActionRequest request, Authentication auth) {
        return responses.from(completion.review(id, completionId, ChoreApprovalDecision.REJECTED,
                action(request), UUID.fromString(auth.getName())));
    }

    private ChoreActionCommand action(ChoreActionRequest request) {
        return new ChoreActionCommand(request.version(), request.occurrenceVersion(), request.completionVersion(),
                request.completedAt());
    }

    @PutMapping("/{id}")
    @Idempotent("chore.update")
    ChoreResponse update(@PathVariable UUID id,
                         @Valid @RequestBody UpdateChoreRequest request,
                         Authentication authentication) {
        return responses.from(updateChore.execute(id, request.toCommand(), UUID.fromString(authentication.getName())));
    }

    private final GetChoreUseCase getChore;
    private final DeleteChoreUseCase deleteChore;

    @DeleteMapping("/{id}")
    @Idempotent("chore.delete")
    ResponseEntity<Void> delete(@PathVariable UUID id, @RequestParam @Min(0) Long version,
            @RequestParam(defaultValue = "false") boolean confirmed, Authentication authentication) {
        deleteChore.execute(id, version, confirmed, UUID.fromString(authentication.getName()));
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/{id}/summary")
    ChoreSummaryResponse summary(@PathVariable UUID id, Authentication authentication) {
        var summary = getChore.summary(id, UUID.fromString(authentication.getName()));
        return new ChoreSummaryResponse(responses.from(summary.detail()), ChoreHistoryEntryResponse.from(summary.recent()),
                summary.total());
    }

    @GetMapping("/{id}")
    ChoreResponse one(@PathVariable UUID id, Authentication authentication) {
        return responses.from(getChore.execute(id, UUID.fromString(authentication.getName())));
    }


    @GetMapping
    List<ChoreResponse> all(@RequestParam(defaultValue = "false") boolean assignedToMe, Authentication authentication) {
        return responses.from(getChores.execute(UUID.fromString(authentication.getName()), null, assignedToMe));
    }

    @PostMapping
    @Idempotent("chore.create")
    ResponseEntity<ChoreResponse> create(@Valid @RequestBody CreateChoreRequest request, Authentication authentication) {
        var created = createChoreUseCase.execute(request.toCommand(), UUID.fromString(authentication.getName()));
        return ResponseEntity.created(URI.create("/api/v1/chores/" + created.chore().getChoreId()))
                .body(responses.from(created));
    }

    @GetMapping("/overview")
    List<ChoreResponse> overview(Authentication authentication) {
        return responses.overview(getChores.overview(UUID.fromString(authentication.getName())));
    }


    @GetMapping("/history")
    List<ChoreHistoryEntryResponse> history(@RequestParam(required = false) UUID choreId,
            @RequestParam(required = false) UUID householdId, @RequestParam(defaultValue = "0") @Min(0) int page,
            Authentication authentication) {
        return ChoreHistoryEntryResponse.from(getChores.history(UUID.fromString(authentication.getName()), choreId, householdId, page));
    }
}
