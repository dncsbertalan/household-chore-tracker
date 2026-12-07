import Foundation

/// Weekly completion counts per chore for the last eight weeks, as returned by the statistics endpoint.
nonisolated struct ChoreStatisticsResponse: Decodable, Sendable {
    let firstWeek: String
    let buckets: [Bucket]

    struct Bucket: Decodable, Sendable {
        let weekIndex: Int
        let choreId: UUID
        let title: String
        let onTime: Int
        let late: Int
        let undated: Int
        var total: Int { onTime + late + undated }
    }

    var weeklyTotals: [Int] {
        buckets.reduce(into: Array(repeating: 0, count: 8)) { weeks, bucket in
            if weeks.indices.contains(bucket.weekIndex) { weeks[bucket.weekIndex] += bucket.total }
        }
    }

    struct RankedChore: Identifiable {
        let id: UUID
        let title: String
        let count: Int
    }

    var ranking: [RankedChore] {
        Dictionary(grouping: buckets, by: \.choreId).compactMap { id, rows in
            guard let title = rows.first?.title else { return nil }
            return RankedChore(id: id, title: title, count: rows.reduce(0) { $0 + $1.total })
        }.sorted {
            if $0.count != $1.count { return $0.count > $1.count }
            let order = $0.title.localizedStandardCompare($1.title)
            return order == .orderedSame ? $0.id.uuidString < $1.id.uuidString : order == .orderedAscending
        }
    }

    func weekDate(_ index: Int, calendar: Calendar) -> Date? {
        let parts = firstWeek.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, let first = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return nil }
        return calendar.date(byAdding: .day, value: index * 7, to: first)
    }
}
