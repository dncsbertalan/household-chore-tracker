package hu.dncs.tracker.realtime;

import hu.dncs.tracker.household.infrastructure.persistence.HouseholdMemberRepository;
import hu.dncs.tracker.identity.api.UserDirectory;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.UUID;

/** Resolves the name a notification shows for a person: their household nickname, else their full name. */
@Component
@RequiredArgsConstructor
class DisplayNames {
    private final HouseholdMemberRepository members;
    private final UserDirectory users;

    String of(UUID householdId, UUID userId) {
        if (userId == null) return null;
        var nickname = members.findIncludingRemoved(householdId, userId).map(m -> m.getNickname()).orElse(null);
        if (nickname != null) return nickname;
        var info = users.findUserInfoByIds(List.of(userId)).get(userId);
        return info == null ? null : (info.firstName() + " " + info.lastName()).trim();
    }
}
