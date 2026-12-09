package hu.dncs.tracker.chore.api.web.response;

import hu.dncs.tracker.chore.application.usecase.GetChoresUseCase;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/** Approved completions of a household per week and chore, starting at {@code firstWeek} (a Monday). */
public record ChoreStatisticsResponse(LocalDate firstWeek, List<Bucket> buckets) {
    /** Completions of one chore in the week {@code weekIndex} weeks after {@code firstWeek}. */
    public record Bucket(int weekIndex, UUID choreId, String title, long onTime, long late, long undated) {}

    public static ChoreStatisticsResponse from(GetChoresUseCase.Statistics statistics) {
        return new ChoreStatisticsResponse(statistics.firstWeek(), statistics.buckets().stream()
                .map(b -> new Bucket(b.getWeekIndex(), b.getChoreId(), b.getTitle(), b.getOnTime(), b.getLate(), b.getUndated()))
                .toList());
    }
}
