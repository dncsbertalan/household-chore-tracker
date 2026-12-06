package hu.dncs.tracker.household.application.suggest;

import hu.dncs.tracker.chore.domain.model.ChoreCreationPattern;
import hu.dncs.tracker.chore.domain.model.ChoreRecurrenceUnit;
import hu.dncs.tracker.household.domain.model.HouseholdPermission;
import hu.dncs.tracker.identity.api.UserDirectory;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;
import tools.jackson.databind.json.JsonMapper;

import java.util.*;
import java.util.concurrent.Semaphore;

import static hu.dncs.tracker.household.domain.model.HouseholdPermission.*;

@Service
@RequiredArgsConstructor
public class SuggestHouseholdUseCase {
    static final int MAX_ROLES = 4;
    static final int MAX_CHORES = 8;
    private static final Set<ChoreRecurrenceUnit> STARTER_UNITS = EnumSet.of(ChoreRecurrenceUnit.DAY, ChoreRecurrenceUnit.WEEK, ChoreRecurrenceUnit.MONTH);

    private final HouseholdSuggestionGenerator generator;
    private final UserDirectory users;
    private final JsonMapper json;
    private final Semaphore slots = new Semaphore(4);

    public HouseholdSuggestion execute(UUID userId, HouseholdSuggestionQuery query) {
        if (!users.userExists(userId)) throw new ResponseStatusException(HttpStatus.FORBIDDEN);
        if (!slots.tryAcquire()) throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS, "Generation is busy. Try again shortly.");
        try {
            return sanitize(generator.generate(context(query)));
        } finally { slots.release(); }
    }

    private String context(HouseholdSuggestionQuery query) {
        var data = new LinkedHashMap<String, Object>();
        data.put("situation", query.situation());
        data.put("peopleCount", query.peopleCount());
        data.put("kids", sorted(query.kids()));
        data.put("pets", sorted(query.pets()));
        data.put("home", query.home());
        data.put("focus", sorted(query.focus()));
        data.put("notes", query.notes() == null ? "" : query.notes().strip());
        data.put("language", query.language());
        return json.writeValueAsString(data);
    }

    private static <E extends Enum<E>> List<E> sorted(Set<E> values) {
        return values == null ? List.of() : values.stream().sorted().toList();
    }

    /**
     * Model output is untrusted. Keep what is valid, drop what is not, and make sure the creator can manage
     * the household they create. Fails only when nothing usable is left.
     */
    static HouseholdSuggestion sanitize(HouseholdSuggestion draft) {
        var name = draft == null ? "" : clip(draft.name(), 100);
        if (name.isEmpty() || draft.roles() == null) throw invalid();

        var roles = new ArrayList<HouseholdSuggestion.Role>();
        var roleNames = new HashSet<String>();
        for (var role : draft.roles()) {
            if (role == null || roles.size() == MAX_ROLES) continue;
            var roleName = clip(role.name(), 50);
            if (roleName.isEmpty() || !roleNames.add(roleName.toLowerCase(Locale.ROOT))) continue;
            var permissions = EnumSet.noneOf(HouseholdPermission.class);
            if (role.permissions() != null) role.permissions().stream().filter(Objects::nonNull).forEach(permissions::add);
            // Self-approval only means something together with approval.
            if (!permissions.contains(CHORE_APPROVE_COMPLETION)) permissions.remove(CHORE_SELF_APPROVE_COMPLETION);
            roles.add(new HouseholdSuggestion.Role(roleName, clip(role.description(), 200), permissions, role.creator()));
        }
        if (roles.isEmpty()) throw invalid();
        // Exactly one creator role, listed first, with every permission.
        var creatorIndex = 0;
        for (int i = 0; i < roles.size(); i++) if (roles.get(i).creator()) { creatorIndex = i; break; }
        var creator = roles.remove(creatorIndex);
        var result = new ArrayList<HouseholdSuggestion.Role>();
        result.add(new HouseholdSuggestion.Role(creator.name(), creator.description(), EnumSet.allOf(HouseholdPermission.class), true));
        for (var role : roles) {
            // Only the creator may delete the household, whatever the draft says.
            var permissions = EnumSet.noneOf(HouseholdPermission.class);
            permissions.addAll(role.permissions());
            permissions.remove(HOUSEHOLD_DELETE);
            result.add(new HouseholdSuggestion.Role(role.name(), role.description(), permissions, false));
        }

        var chores = new ArrayList<HouseholdSuggestion.Chore>();
        var titles = new HashSet<String>();
        for (var chore : draft.chores() == null ? List.<HouseholdSuggestion.Chore>of() : draft.chores()) {
            if (chore == null || chores.size() == MAX_CHORES) continue;
            var title = clip(chore.title(), 100);
            if (title.isEmpty() || !titles.add(title.toLowerCase(Locale.ROOT))) continue;
            if (chore.pattern() == ChoreCreationPattern.AFTER_COMPLETION) {
                if (!STARTER_UNITS.contains(chore.recurrenceUnit()) || chore.recurrenceInterval() < 1 || chore.recurrenceInterval() > 365) continue;
                chores.add(new HouseholdSuggestion.Chore(title, clip(chore.description(), 500), chore.pattern(),
                        chore.recurrenceUnit(), chore.recurrenceInterval()));
            } else if (chore.pattern() == ChoreCreationPattern.ON_DEMAND) {
                chores.add(new HouseholdSuggestion.Chore(title, clip(chore.description(), 500), chore.pattern(), null, 1));
            }
        }
        return new HouseholdSuggestion(name, clip(draft.description(), 500), List.copyOf(result), List.copyOf(chores),
                clip(draft.explanation(), 600));
    }

    private static String clip(String text, int max) {
        if (text == null) return "";
        var trimmed = text.strip();
        return trimmed.length() <= max ? trimmed : trimmed.substring(0, max).strip();
    }

    private static ResponseStatusException invalid() {
        return new ResponseStatusException(HttpStatus.BAD_GATEWAY, "The generated household was invalid. Try again.");
    }
}
