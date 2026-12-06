package hu.dncs.tracker.realtime;

import hu.dncs.tracker.chore.api.event.ChoreCompletionChanged;
import hu.dncs.tracker.chore.api.event.ChoreChanged;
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

    @TransactionalEventListener
    void afterCommit(ChoreChanged change) {
        var event = new ServerEvent<>(UUID.randomUUID(), ServerEvent.Type.CHORE_CHANGED, clock.instant(), change.choreId());
        members.otherActiveUserIds(change.householdId(), change.actorUserId()).forEach(user -> publisher.send(user, event));
    }

    @TransactionalEventListener
    void afterCommit(ChoreCompletionChanged change) {
        var type = change.needsApproval() ? ServerEvent.Type.CHORE_APPROVAL_REQUESTED : ServerEvent.Type.CHORE_COMPLETED;
        var payload = new Payload(change.choreId(), change.completionId(), change.choreTitle());
        var event = new ServerEvent<>(UUID.randomUUID(), type, clock.instant(), payload);
        change.recipients().forEach(user -> publisher.send(user, event));
    }

    record Payload(UUID choreId, UUID completionId, String choreTitle) {}
}
