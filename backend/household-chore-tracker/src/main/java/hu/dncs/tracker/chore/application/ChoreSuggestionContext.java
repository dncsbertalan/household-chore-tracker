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

    @Transactional(readOnly = true)
    public Context build(UUID householdId, UUID userId, String description, String timeZone) {
        var household = households.one(householdId, userId);
        // Use only members the caller is allowed to see. No email addresses, tokens, or role grants.
        var visible = household.members().stream().limit(100).toList();
        var ids = visible.stream().map(m -> m.getHouseholdMemberId()).collect(Collectors.toSet());
        var profiles = users.findUserInfoByIds(visible.stream().map(m -> m.getUserId()).toList());
        var existing = chores.findTop50ByHouseholdIdOrderByCreatedAtDesc(householdId);
        var recent = completions.recentApproved(householdId, PageRequest.of(0, 100));
        var completedOccurrences = occurrences.findAllById(recent.stream().map(c -> c.getChoreOccurrenceId()).distinct().toList())
                .stream().collect(Collectors.toMap(o -> o.getChoreOccurrenceId(), o -> o.getTitle()));
        var counts = recent.stream().filter(c -> ids.contains(c.getCompletedByHouseholdMemberId()))
                .collect(Collectors.groupingBy(c -> c.getCompletedByHouseholdMemberId(), Collectors.counting()));
        var data = new LinkedHashMap<String, Object>();
        data.put("request", description);
        data.put("now", Instant.now().toString());
        data.put("timeZone", timeZone);
        data.put("members", visible.stream().map(m -> {
            var profile = profiles.get(m.getUserId());
            return Map.of("memberId", m.getHouseholdMemberId(), "name", m.getNickname() != null ? m.getNickname() : profile.firstName(),
                    "recentApprovedCompletions", counts.getOrDefault(m.getHouseholdMemberId(), 0L));
        }).toList());
        data.put("existingChores", existing.stream().map(c -> Map.of("title", c.getTitle(),
                "description", c.getDescription() == null ? "" : c.getDescription(),
                "assignedMemberIds", c.getAssignedMemberIds().stream().filter(ids::contains).toList())).toList());
        data.put("recentCompletedTasks", recent.stream().filter(c -> ids.contains(c.getCompletedByHouseholdMemberId()))
                .map(c -> Map.of("memberId", c.getCompletedByHouseholdMemberId(), "title", completedOccurrences.getOrDefault(c.getChoreOccurrenceId(), ""),
                        "completedAt", c.getSubmittedAt().toString())).toList());
        data.put("historyNote", "Completion counts are a limited recent sample, not a measure of ability or availability.");
        return new Context(json.writeValueAsString(data), ids);
    }
}
