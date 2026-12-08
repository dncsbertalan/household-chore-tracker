package hu.dncs.tracker.household.api.web;

import hu.dncs.tracker.household.api.web.response.HouseholdSuggestionResponse;
import hu.dncs.tracker.household.application.suggest.HouseholdSuggestionQuery;
import hu.dncs.tracker.household.application.suggest.HouseholdSuggestionQuery.*;
import hu.dncs.tracker.household.application.suggest.SuggestHouseholdUseCase;
import hu.dncs.tracker.identity.api.web.CurrentUserId;
import hu.dncs.tracker.idempotency.api.web.Idempotent;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.Set;
import java.util.UUID;

/** Drafts a household from the answers of the guided setup. The client creates it with the regular endpoints. */
@RestController
@RequestMapping("/api/v1/households/suggestion")
@RequiredArgsConstructor
class HouseholdSuggestionController {
    private final SuggestHouseholdUseCase suggest;

    record Request(@NotNull Situation situation, @Min(1) @Max(20) int peopleCount,
                   @Size(max = 3) Set<@NotNull KidAge> kids, @Size(max = 6) Set<@NotNull Pet> pets, @NotNull Home home,
                   @Size(max = 8) Set<@NotNull Focus> focus, @Size(max = 500) String notes,
                   @NotBlank @Pattern(regexp = "[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})*") @Size(max = 20) String language) {}

    @PostMapping
    @Idempotent("household.suggest")
    HouseholdSuggestionResponse suggest(@CurrentUserId UUID userId, @Valid @RequestBody Request request) {
        return HouseholdSuggestionResponse.from(suggest.execute(userId, new HouseholdSuggestionQuery(request.situation(), request.peopleCount(),
                request.kids() == null ? Set.of() : request.kids(), request.pets() == null ? Set.of() : request.pets(),
                request.home(), request.focus() == null ? Set.of() : request.focus(), request.notes(), request.language())));
    }
}
