package hu.dncs.tracker.household.api.event;

import java.util.List;
import java.util.UUID;

/**
 * A membership change other people should hear about. {@code subjectUserId} is the person the change is about
 * (the invitee, the removed member), {@code detail} carries kind-specific text such as the new role name.
 */
public record HouseholdActivity(Kind kind, UUID householdId, String householdName, UUID actorUserId,
                                UUID subjectUserId, UUID invitationId, String detail, List<UUID> recipients) {
    public enum Kind {
        INVITATION_ACCEPTED, INVITATION_DECLINED, INVITATION_REVOKED,
        MEMBER_JOINED, MEMBER_LEFT, MEMBER_REMOVED, ROLE_CHANGED, UPDATED, DELETED
    }

    public HouseholdActivity {
        recipients = recipients.stream().filter(id -> !id.equals(actorUserId)).distinct().toList();
    }
}
