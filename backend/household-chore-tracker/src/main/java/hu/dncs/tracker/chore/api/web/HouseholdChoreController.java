package hu.dncs.tracker.chore.api.web;

import hu.dncs.tracker.chore.api.web.response.ChoreResponse;
import hu.dncs.tracker.chore.api.web.response.ChoreStatisticsResponse;
import hu.dncs.tracker.chore.application.usecase.GetChoresUseCase;
import lombok.RequiredArgsConstructor;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/households/{householdId}/chores")
@RequiredArgsConstructor
class HouseholdChoreController {
    private final GetChoresUseCase getChores;
    private final ChoreResponseMapper responses;

    @GetMapping
    List<ChoreResponse> all(@PathVariable UUID householdId, Authentication authentication) {
        return responses.from(getChores.execute(UUID.fromString(authentication.getName()), householdId));
    }

    @GetMapping("/statistics")
    ChoreStatisticsResponse statistics(@PathVariable UUID householdId,
            @org.springframework.web.bind.annotation.RequestParam(defaultValue = "UTC") String timeZone,
            Authentication authentication) {
        return ChoreStatisticsResponse.from(getChores.statistics(UUID.fromString(authentication.getName()), householdId, timeZone));
    }
}
