package hu.dncs.tracker.realtime;

import hu.dncs.tracker.household.api.event.HouseholdActivity;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionalEventListener;

import java.time.Clock;
import java.util.UUID;

@Component
@RequiredArgsConstructor
class HouseholdActivityListener {
    private final UserEventPublisher publisher;
    private final Clock clock;
    private final DisplayNames names;

    @TransactionalEventListener
    void afterCommit(HouseholdActivity activity) {
        if (activity.recipients().isEmpty()) return;
        var payload = new ActivityPayload(activity.householdId(), activity.householdName(), null, null, null,
                activity.invitationId(), names.of(activity.householdId(), activity.actorUserId()),
                names.of(activity.householdId(), activity.subjectUserId()), activity.detail());
        var event = new ServerEvent<>(UUID.randomUUID(), ServerEvent.Type.valueOf("HOUSEHOLD_" + activity.kind().name()),
                clock.instant(), payload);
        activity.recipients().forEach(user -> publisher.send(user, event));
    }
}
