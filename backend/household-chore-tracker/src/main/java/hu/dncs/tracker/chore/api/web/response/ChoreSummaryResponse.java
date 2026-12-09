package hu.dncs.tracker.chore.api.web.response;

import java.util.List;

/** The chore detail screen in one request: the chore, its latest completions and how many there are in total. */
public record ChoreSummaryResponse(ChoreResponse chore, List<ChoreHistoryEntryResponse> recent, long total) {}
