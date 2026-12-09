package hu.dncs.tracker.household.application.usecase;

import hu.dncs.tracker.household.api.event.HouseholdActivity;
import hu.dncs.tracker.household.application.HouseholdAuthorizationService;
import hu.dncs.tracker.household.application.exception.HouseholdUpdateException;
import hu.dncs.tracker.household.application.model.HouseholdDetails;
import hu.dncs.tracker.household.domain.model.Household;
import hu.dncs.tracker.household.infrastructure.persistence.HouseholdMemberRepository;
import hu.dncs.tracker.household.infrastructure.persistence.HouseholdRepository;
import hu.dncs.tracker.image.LocalImageStore;
import lombok.RequiredArgsConstructor;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.io.IOException;
import java.io.InputStream;
import java.util.UUID;

import static hu.dncs.tracker.household.application.exception.HouseholdUpdateException.Reason.NOT_FOUND;
import static hu.dncs.tracker.household.domain.model.HouseholdPermission.HOUSEHOLD_UPDATE;

/** Sets or removes the household's picture; the same permission as editing its name. */
@Service
@RequiredArgsConstructor
public class UpdateHouseholdImageUseCase {
    private final HouseholdRepository households;
    private final HouseholdAuthorizationService authorization;
    private final GetHouseholdsUseCase getHouseholds;
    private final HouseholdMemberRepository members;
    private final LocalImageStore images;
    private final ApplicationEventPublisher events;

    @Transactional(rollbackFor = IOException.class)
    public HouseholdDetails execute(UUID householdId, InputStream input, UUID userId) throws IOException {
        var household = lockForUpdate(householdId, userId);
        var id = images.save(input);
        images.replaceOnCommit(id, household.getImageUrl());
        household.changeImage(LocalImageStore.url(id));
        return saved(household, userId);
    }

    @Transactional
    public HouseholdDetails remove(UUID householdId, UUID userId) {
        var household = lockForUpdate(householdId, userId);
        images.replaceOnCommit(null, household.getImageUrl());
        household.changeImage(null);
        return saved(household, userId);
    }

    private Household lockForUpdate(UUID householdId, UUID userId) {
        var household = households.findForUpdate(householdId)
                .orElseThrow(() -> new HouseholdUpdateException(NOT_FOUND, "Household not found."));
        authorization.requirePermission(householdId, userId, HOUSEHOLD_UPDATE);
        return household;
    }

    private HouseholdDetails saved(Household household, UUID userId) {
        households.flush();
        var householdId = household.getHouseholdId();
        // Other members reload the household, as after editing its details.
        events.publishEvent(new HouseholdActivity(HouseholdActivity.Kind.UPDATED, householdId, household.getName(),
                userId, null, null, null, members.otherActiveUserIds(householdId, userId)));
        return getHouseholds.one(householdId, userId);
    }
}
