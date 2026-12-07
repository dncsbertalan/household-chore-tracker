package hu.dncs.tracker.realtime;

import hu.dncs.tracker.chore.api.event.ChoreActivity;
import hu.dncs.tracker.chore.api.event.ChoreChanged;
import hu.dncs.tracker.chore.api.event.ChoreCompletionChanged;
import hu.dncs.tracker.household.infrastructure.persistence.HouseholdMemberRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionalEventListener;

import java.time.Clock;
import java.util.UUID;

@Component
@RequiredArgsConstructor
class ChoreCompletionListener {
    private final UserEventPublisher publisher;
    private final Clock clock;
    private final HouseholdMemberRepository members;
    private final DisplayNames names;

    @TransactionalEventListener
    void afterCommit(ChoreChanged change) {
        var event = new ServerEvent<>(UUID.randomUUID(), ServerEvent.Type.CHORE_CHANGED, clock.instant(), change.choreId());
        members.otherActiveUserIds(change.householdId(), change.actorUserId()).forEach(user -> publisher.send(user, event));
    }

    @TransactionalEventListener
    void afterCommit(ChoreCompletionChanged change) {
        if (change.recipients().isEmpty()) return;
        var type = change.needsApproval() ? ServerEvent.Type.CHORE_APPROVAL_REQUESTED : ServerEvent.Type.CHORE_COMPLETED;
        var payload = ActivityPayload.chore(change.householdId(), change.choreId(), change.completionId(), change.choreTitle(),
                names.of(change.householdId(), change.completedByUserId()));
        var event = new ServerEvent<>(UUID.randomUUID(), type, clock.instant(), payload);
        change.recipients().forEach(user -> publisher.send(user, event));
    }

    @TransactionalEventListener
    void afterCommit(ChoreActivity activity) {
        if (activity.recipients().isEmpty()) return;
        var type = ServerEvent.Type.valueOf("CHORE_" + activity.kind().name());
        var payload = ActivityPayload.chore(activity.householdId(), activity.choreId(), activity.completionId(),
                activity.choreTitle(), names.of(activity.householdId(), activity.actorUserId()));
        var event = new ServerEvent<>(UUID.randomUUID(), type, clock.instant(), payload);
        activity.recipients().forEach(user -> publisher.send(user, event));
    }
}
