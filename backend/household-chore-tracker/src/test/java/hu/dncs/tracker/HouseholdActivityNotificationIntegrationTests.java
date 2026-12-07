package hu.dncs.tracker;

import hu.dncs.tracker.household.application.HouseholdInvitationService;
import hu.dncs.tracker.household.application.HouseholdRoleManagementService;
import hu.dncs.tracker.household.application.command.InviteHouseholdMemberCommand;
import hu.dncs.tracker.household.application.createhousehold.*;
import hu.dncs.tracker.household.application.usecase.DeleteHouseholdUseCase;
import hu.dncs.tracker.household.domain.model.*;
import hu.dncs.tracker.household.infrastructure.persistence.*;
import hu.dncs.tracker.identity.domain.model.User;
import hu.dncs.tracker.identity.infrastructure.persistence.UserRepository;
import hu.dncs.tracker.realtime.ServerEvent;
import hu.dncs.tracker.realtime.UserEventPublisher;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import tools.jackson.databind.ObjectMapper;

import java.util.*;

import static hu.dncs.tracker.household.domain.model.HouseholdPermission.*;
import static org.mockito.Mockito.*;

@SpringBootTest(properties = "identity.tokens.secret=dGVzdC1vbmx5LXNpZ25pbmcta2V5LW5vdC1mb3ItcHJvZHVjdGlvbg==")
@Import(TestcontainersConfiguration.class)
class HouseholdActivityNotificationIntegrationTests {
    @MockitoSpyBean UserEventPublisher publisher;
    @Autowired ObjectMapper mapper;
    @Autowired UserRepository users;
    @Autowired CreateHouseholdUseCase createHousehold;
    @Autowired HouseholdInvitationService invitations;
    @Autowired HouseholdRoleManagementService management;
    @Autowired DeleteHouseholdUseCase deleteHousehold;
    @Autowired HouseholdRepository households;
    @Autowired HouseholdRoleRepository roles;
    @Autowired HouseholdMemberRepository members;
    @Autowired hu.dncs.tracker.household.application.usecase.UpdateHouseholdUseCase updateHousehold;

    @Test void acceptingNotifiesTheInviterAndAnnouncesTheNewMemberToTheOthers() {
        var f = fixture();
        var invitee = person("New", "Member");
        var invitation = invite(f, invitee);
        invitations.accept(invitation, invitee.getId());
        verify(publisher).send(eq(f.owner), argThat(e -> e.type() == ServerEvent.Type.HOUSEHOLD_INVITATION_ACCEPTED
                && "New Member".equals(view(e).subjectName()) && "Home".equals(view(e).householdName())));
        verify(publisher).send(eq(f.other), argThat(e -> e.type() == ServerEvent.Type.HOUSEHOLD_MEMBER_JOINED
                && "New Member".equals(view(e).actorName())));
        verify(publisher, never()).send(eq(f.owner), argThat(e -> e.type() == ServerEvent.Type.HOUSEHOLD_MEMBER_JOINED));
        verify(publisher, never()).send(eq(invitee.getId()), argThat(e -> e.type() != ServerEvent.Type.HOUSEHOLD_INVITATION_RECEIVED));
    }

    @Test void decliningNotifiesOnlyTheInviterAndRevokingNotifiesTheRecipient() {
        var f = fixture();
        var invitee = person("Maybe", "Later");
        invitations.decline(invite(f, invitee), invitee.getId());
        verify(publisher).send(eq(f.owner), argThat(e -> e.type() == ServerEvent.Type.HOUSEHOLD_INVITATION_DECLINED
                && "Maybe Later".equals(view(e).subjectName())));
        verify(publisher, never()).send(eq(f.other), argThat(e -> e.type() == ServerEvent.Type.HOUSEHOLD_INVITATION_DECLINED));
        var second = invite(f, invitee);
        invitations.revoke(f.home, second, f.owner);
        verify(publisher).send(eq(invitee.getId()), argThat(e -> e.type() == ServerEvent.Type.HOUSEHOLD_INVITATION_REVOKED
                && second.equals(view(e).invitationId()) && "Owner Person".equals(view(e).actorName())));
    }

    @Test void roleChangesRemovalsDeparturesAndDeletionReachTheRightPeople() {
        var f = fixture();
        var target = members.findByHousehold_HouseholdIdAndUserId(f.home, f.other).orElseThrow();
        var admin = roles.findById(f.adminRole).orElseThrow();
        management.assign(f.home, target.getHouseholdMemberId(), admin.getHouseholdRoleId(), target.getVersion(), admin.getVersion(), f.owner);
        verify(publisher).send(eq(f.other), argThat(e -> e.type() == ServerEvent.Type.HOUSEHOLD_ROLE_CHANGED
                && "Administrator".equals(view(e).detail())));

        var third = person("Third", "Member").getId();
        // Leaving uses the removal endpoint, so the leaver needs the removal grant.
        invitations.accept(invitations.invite(f.home, new InviteHouseholdMemberCommand(users.findById(third).orElseThrow().getEmail(), f.adminRole), f.owner).householdInvitationId(), third);
        var leaving = members.findByHousehold_HouseholdIdAndUserId(f.home, third).orElseThrow();
        management.removeMember(f.home, leaving.getHouseholdMemberId(), leaving.getVersion(), third);
        verify(publisher).send(eq(f.owner), argThat(e -> e.type() == ServerEvent.Type.HOUSEHOLD_MEMBER_LEFT
                && "Third Member".equals(view(e).subjectName())));

        var removed = members.findByHousehold_HouseholdIdAndUserId(f.home, f.other).orElseThrow();
        management.removeMember(f.home, removed.getHouseholdMemberId(), removed.getVersion(), f.owner);
        verify(publisher).send(eq(f.other), argThat(e -> e.type() == ServerEvent.Type.HOUSEHOLD_MEMBER_REMOVED));
        verify(publisher, never()).send(eq(f.owner), argThat(e -> e.type() == ServerEvent.Type.HOUSEHOLD_MEMBER_REMOVED));

        var last = join(f, person("Last", "One"));
        deleteHousehold.execute(f.home, households.findById(f.home).orElseThrow().getVersion(), true, f.owner);
        verify(publisher).send(eq(last), argThat(e -> e.type() == ServerEvent.Type.HOUSEHOLD_DELETED
                && "Home".equals(view(e).householdName()) && "Owner Person".equals(view(e).actorName())));
        verify(publisher, never()).send(eq(f.owner), argThat(e -> e.type() == ServerEvent.Type.HOUSEHOLD_DELETED));
    }

    @Test void editingAndLeavingNotifyTheOtherMembers() {
        var f = fixture();
        updateHousehold.execute(f.home, new hu.dncs.tracker.household.application.command.UpdateHouseholdCommand(
                "New home", null, households.findById(f.home).orElseThrow().getVersion()), f.owner);
        verify(publisher).send(eq(f.other), argThat(e -> e.type() == ServerEvent.Type.HOUSEHOLD_UPDATED
                && "New home".equals(view(e).householdName())));
        verify(publisher, never()).send(eq(f.owner), argThat(e -> e.type() == ServerEvent.Type.HOUSEHOLD_UPDATED));

        // Leaving needs no removal grant: the plain member leaves on their own.
        management.leave(f.home, f.other);
        verify(publisher).send(eq(f.owner), argThat(e -> e.type() == ServerEvent.Type.HOUSEHOLD_MEMBER_LEFT
                && "Other Member".equals(view(e).subjectName())));
    }

    private ActivityView view(ServerEvent<?> event) { return mapper.convertValue(event.payload(), ActivityView.class); }
    record ActivityView(String householdName, UUID invitationId, String actorName, String subjectName, String detail) {}

    private UUID invite(Fixture f, User invitee) {
        return invitations.invite(f.home, new InviteHouseholdMemberCommand(invitee.getEmail(), f.memberRole), f.owner).householdInvitationId();
    }
    private UUID join(Fixture f, User person) {
        invitations.accept(invite(f, person), person.getId());
        return person.getId();
    }
    private User person(String first, String last) {
        return users.saveAndFlush(new User(UUID.randomUUID() + "@test.invalid", first, last));
    }
    private Fixture fixture() {
        var owner = person("Owner", "Person").getId();
        var home = UUID.randomUUID(); var adminRole = UUID.randomUUID(); var memberRole = UUID.randomUUID();
        createHousehold.execute(new CreateHouseholdCommand(home, "Home", null, List.of(
                new CreateHouseholdRoleCommand(adminRole, "Administrator", EnumSet.allOf(HouseholdPermission.class)),
                new CreateHouseholdRoleCommand(memberRole, "Member", Set.of(CHORE_COMPLETE))), adminRole, UUID.randomUUID()), owner);
        var f = new Fixture(owner, null, home, adminRole, memberRole);
        return new Fixture(owner, join(f, person("Other", "Member")), home, adminRole, memberRole);
    }
    private record Fixture(UUID owner, UUID other, UUID home, UUID adminRole, UUID memberRole) {}
}
