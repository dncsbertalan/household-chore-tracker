package hu.dncs.tracker.chore.application;

import hu.dncs.tracker.household.application.usecase.GetHouseholdsUseCase;
import hu.dncs.tracker.chore.infrastructure.persistence.*;
import hu.dncs.tracker.identity.api.UserDirectory;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.data.domain.PageRequest;
import tools.jackson.databind.json.JsonMapper;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.time.temporal.ChronoUnit;
import java.util.*;
import java.util.stream.Collectors;

@Component
@RequiredArgsConstructor
public class ChoreSuggestionContext {
    private final GetHouseholdsUseCase households;
    private final ChoreRepository chores;
    private final ChoreCompletionRepository completions;
    private final ChoreOccurrenceRepository occurrences;
    private final UserDirectory users;
    private final JsonMapper json;

    public record Context(String json, Set<UUID> memberIds) {}

    /** Limits keep the prompt small, which is what makes generation fast and cheap. */
    private static final int MAX_MEMBERS = 50;
    private static final int MAX_EXISTING_CHORES = 30;
    private static final int MAX_RECENT_COMPLETIONS = 60;
    private static final int MAX_TEXT = 160;

    @Transactional(readOnly = true)
    public Context build(UUID householdId, UUID userId, String description, String timeZone, boolean hasPhoto) {
        var household = households.one(householdId, userId);
        // Use only members the caller is allowed to see. No email addresses, tokens, or role grants.
        var visible = household.members().stream().limit(MAX_MEMBERS).toList();
        var ids = visible.stream().map(m -> m.getHouseholdMemberId()).collect(Collectors.toSet());
        var profiles = users.findUserInfoByIds(visible.stream().map(m -> m.getUserId()).toList());
        var existing = chores.findTop50ByHouseholdIdOrderByCreatedAtDesc(householdId).stream().limit(MAX_EXISTING_CHORES).toList();
        var recent = completions.recentApproved(householdId, PageRequest.of(0, MAX_RECENT_COMPLETIONS)).stream()
                .filter(c -> ids.contains(c.getCompletedByHouseholdMemberId())).toList();
        var titles = occurrences.findAllById(recent.stream().map(c -> c.getChoreOccurrenceId()).distinct().toList())
                .stream().collect(Collectors.toMap(o -> o.getChoreOccurrenceId(), o -> o.getTitle()));
        var counts = recent.stream().collect(Collectors.groupingBy(c -> c.getCompletedByHouseholdMemberId(), Collectors.counting()));

        var zone = ZoneId.of(timeZone);
        var data = new LinkedHashMap<String, Object>();
        data.put("request", description == null ? "" : description);
        data.put("now", Instant.now().truncatedTo(ChronoUnit.SECONDS).toString());
        // Local time lets the model resolve "tonight" or "on Saturday" without converting time zones itself.
        data.put("localNow", ZonedDateTime.now(zone).truncatedTo(ChronoUnit.MINUTES).toLocalDateTime().toString()
                + " " + ZonedDateTime.now(zone).getDayOfWeek());
        data.put("timeZone", timeZone);
        if (hasPhoto) data.put("photo", "A photo of the situation is attached. Base the chore on what needs doing in it.");
        data.put("members", visible.stream().map(m -> {
            var profile = profiles.get(m.getUserId());
            var name = m.getNickname() != null ? m.getNickname() : profile == null ? "Member" : profile.firstName();
            return Map.of("memberId", m.getHouseholdMemberId(), "name", name,
                    "recentApprovedCompletions", counts.getOrDefault(m.getHouseholdMemberId(), 0L));
        }).toList());
        data.put("existingChores", existing.stream().map(c -> Map.of("title", c.getTitle(),
                "description", truncate(c.getDescription()),
                "assignedMemberIds", c.getAssignedMemberIds().stream().filter(ids::contains).toList())).toList());
        // One entry per task instead of one per completion: same signal, far fewer tokens.
        var byTitle = new LinkedHashMap<String, Map<UUID, Long>>();
        var lastDone = new HashMap<String, Instant>();
        for (var completion : recent) {
            var title = titles.getOrDefault(completion.getChoreOccurrenceId(), "");
            byTitle.computeIfAbsent(title, key -> new LinkedHashMap<>())
                    .merge(completion.getCompletedByHouseholdMemberId(), 1L, Long::sum);
            lastDone.putIfAbsent(title, completion.getSubmittedAt());
        }
        data.put("recentCompletedTasks", byTitle.entrySet().stream().map(entry -> Map.of(
                "title", entry.getKey(),
                "lastCompletedAt", lastDone.get(entry.getKey()).truncatedTo(ChronoUnit.SECONDS).toString(),
                "completionsByMember", entry.getValue())).toList());
        data.put("historyNote", "Completion counts are a limited recent sample, not a measure of ability or availability.");
        return new Context(json.writeValueAsString(data), ids);
    }

    private static String truncate(String text) {
        if (text == null) return "";
        return text.length() <= MAX_TEXT ? text : text.substring(0, MAX_TEXT) + "…";
    }
}
