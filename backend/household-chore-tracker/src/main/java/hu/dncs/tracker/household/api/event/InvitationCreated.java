package hu.dncs.tracker.household.api.event;

import java.util.UUID;

public record InvitationCreated(UUID recipientId, UUID invitationId, UUID householdId, String householdName,
                                UUID inviterId, String inviterDisplayName) {}
