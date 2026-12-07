package hu.dncs.tracker.household.api.web.response;

import hu.dncs.tracker.household.application.model.HouseholdInvitationDetails;
import hu.dncs.tracker.household.domain.model.HouseholdInvitationStatus;
import hu.dncs.tracker.identity.api.UserInfo;

import java.time.Instant;
import java.util.UUID;

public record HouseholdInvitationResponse(
        UUID householdInvitationId,
        UUID householdId,
        String householdName,
        String email,
        UUID householdRoleId,
        String householdRoleName,
        UUID invitedByUserId,
        String invitedByLastName,
        String invitedByFirstName,
        HouseholdInvitationStatus status,
        Instant expiresAt,
        Instant createdAt
) {
    public static HouseholdInvitationResponse from(HouseholdInvitationDetails invitation) {
        return new HouseholdInvitationResponse(invitation.householdInvitationId(), invitation.householdId(),
                invitation.householdName(), invitation.email(), invitation.householdRoleId(),
                invitation.householdRoleName(), invitation.invitedByUserId(), invitation.invitedByLastName(),invitation.invitedByFirstName(),
                invitation.status(), invitation.expiresAt(), invitation.createdAt());
    }
}
