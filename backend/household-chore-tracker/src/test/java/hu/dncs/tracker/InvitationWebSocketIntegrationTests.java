package hu.dncs.tracker;

import hu.dncs.tracker.household.application.HouseholdInvitationService;
import hu.dncs.tracker.household.application.command.InviteHouseholdMemberCommand;
import hu.dncs.tracker.household.application.createhousehold.*;
import hu.dncs.tracker.household.domain.model.HouseholdPermission;
import hu.dncs.tracker.identity.domain.model.User;
import hu.dncs.tracker.identity.infrastructure.persistence.UserRepository;
import hu.dncs.tracker.identity.infrastructure.security.TokenProperties;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.context.annotation.Import;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.*;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.ObjectMapper;

import java.net.URI;
import java.net.http.*;
import java.time.Instant;
import java.util.Set;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.*;

import static org.assertj.core.api.Assertions.*;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = "identity.tokens.secret=dGVzdC1vbmx5LXNpZ25pbmcta2V5LW5vdC1mb3ItcHJvZHVjdGlvbg==")
@Import(TestcontainersConfiguration.class)
class InvitationWebSocketIntegrationTests {
    @LocalServerPort int port;
    @Autowired JwtEncoder encoder;
    @Autowired TokenProperties properties;
    @Autowired HouseholdInvitationService invitations;
    @Autowired CreateHouseholdUseCase households;
    @Autowired UserRepository users;
    @Autowired TransactionTemplate transactions;
    @Autowired ObjectMapper mapper;

    @Test
    void requiresBearerAndDeliversOnlyCommittedEventsToAllRecipientDevices() throws Exception {
        var email = UUID.randomUUID() + "@example.com";
        var recipient = users.saveAndFlush(new User(email, "Test", "Recipient")).getId();
        var inviter = users.saveAndFlush(new User(UUID.randomUUID() + "@example.com", "Test", "Inviter")).getId();
        var role = UUID.randomUUID();
        var home = UUID.randomUUID();
        households.execute(new CreateHouseholdCommand(home, "Home", "Shared chores",
                List.of(new CreateHouseholdRoleCommand(role, "Administrator", Set.of(HouseholdPermission.HOUSEHOLD_MEMBER_INVITE))),
                role, UUID.randomUUID()), inviter);
        var command = new InviteHouseholdMemberCommand(email, role);
        var endpoint = URI.create("ws://localhost:" + port + "/api/v1/events?userId=" + recipient);
        try (var client = HttpClient.newHttpClient()) {
            assertThatThrownBy(() -> client.newWebSocketBuilder().buildAsync(endpoint, new Inbox()).join())
                    .hasCauseInstanceOf(WebSocketHandshakeException.class);
            assertThatThrownBy(() -> client.newWebSocketBuilder().header("Authorization", "Bearer invalid")
                    .buildAsync(endpoint, new Inbox()).join()).hasCauseInstanceOf(WebSocketHandshakeException.class);
            var first = new Inbox();
            var second = new Inbox();
            var other = new Inbox();
            var sockets = List.of(connect(client, endpoint, recipient, first), connect(client, endpoint, recipient, second),
                    connect(client, endpoint, UUID.randomUUID(), other));
            try {
                transactions.executeWithoutResult(tx -> {
                    invitations.invite(home, command, inviter);
                    tx.setRollbackOnly();
                });
                var saved = invitations.invite(home, command, inviter);
                var frame = first.frames.poll(5, TimeUnit.SECONDS);
                assertThat(frame).isNotNull().isEqualTo(second.frames.poll(5, TimeUnit.SECONDS));
                var json = mapper.readTree(frame);
                assertThat(json.get("type").asString()).isEqualTo("HOUSEHOLD_INVITATION_RECEIVED");
                assertThat(json.get("payload").get("invitationId").asString()).isEqualTo(saved.householdInvitationId().toString());
                assertThat(json.get("payload").get("householdId").asString()).isEqualTo(home.toString());
                assertThat(json.get("payload").get("inviterId").asString()).isEqualTo(inviter.toString());
                assertThat(json.get("payload").get("inviterDisplayName").asString()).isEqualTo("Test Inviter");
                UUID.fromString(json.get("eventId").asString());
                Instant.parse(json.get("timestamp").asString());
                assertThat(other.frames.poll(250, TimeUnit.MILLISECONDS)).isNull();
                assertThat(first.frames).isEmpty();
            } finally {
                sockets.forEach(WebSocket::abort);
            }
        }
    }

    private WebSocket connect(HttpClient client, URI endpoint, UUID user, Inbox inbox) {
        var now = Instant.now();
        var claims = JwtClaimsSet.builder().subject(user.toString()).issuer(properties.issuer())
                .audience(List.of(properties.audience())).issuedAt(now).expiresAt(now.plusSeconds(60))
                .claim("token_use", "access").build();
        var jwt = encoder.encode(JwtEncoderParameters.from(JwsHeader.with(MacAlgorithm.HS256).build(), claims));
        return client.newWebSocketBuilder().header("Authorization", "Bearer " + jwt.getTokenValue())
                .buildAsync(endpoint, inbox).join();
    }

    private static class Inbox implements WebSocket.Listener {
        final BlockingQueue<String> frames = new LinkedBlockingQueue<>();
        final StringBuilder fragments = new StringBuilder();

        @Override
        public CompletionStage<?> onText(WebSocket socket, CharSequence data, boolean last) {
            fragments.append(data);
            if (last) {
                frames.add(fragments.toString());
                fragments.setLength(0);
            }
            socket.request(1);
            return null;
        }
    }
}
