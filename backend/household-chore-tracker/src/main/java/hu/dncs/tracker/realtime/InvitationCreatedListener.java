package hu.dncs.tracker.realtime;

import hu.dncs.tracker.household.api.event.InvitationCreated;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionalEventListener;

import java.time.Clock;
import java.util.UUID;

@Component
@RequiredArgsConstructor
class InvitationCreatedListener {
    private final UserEventPublisher publisher;
    private final Clock clock;

    @TransactionalEventListener
    void afterCommit(InvitationCreated event) {
        var payload = new InvitationPayload(event.invitationId(), event.householdId(), event.householdName(),
                event.inviterId(), event.inviterDisplayName());
        publisher.send(event.recipientId(), new RealtimeEvent<>(UUID.randomUUID(),
                RealtimeEvent.Type.HOUSEHOLD_INVITATION_RECEIVED, clock.instant(), payload));
    }

    record InvitationPayload(UUID invitationId, UUID householdId, String householdName,
                             UUID inviterId, String inviterDisplayName) {}
}
