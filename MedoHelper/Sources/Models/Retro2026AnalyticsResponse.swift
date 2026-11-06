//
//  Retro2026AnalyticsResponse.swift
//  MedoHelper
//
//  Created by Claude on 05/11/26.
//

import Foundation

/// How the Retrospectiva 2026 is doing, from `v4/retro2026-analytics`. People are counted
/// by install. Percentages go from 0 to 100.
struct Retro2026AnalyticsResponse: Codable, Equatable {
    /// The first 2026 event, `nil` before any.
    let firstEventAt: String?
    let funnel: Retro2026Funnel
    /// Launches the banner was seen in.
    let bannerImpressions: Int
    let opens: Int
    let closes: Int
    /// Closes before the data loaded. Part of `closes`.
    let closesBeforeLoading: Int
    /// Mostly the app killed with the Stories open.
    let opensWithoutClose: Int
    let shareTaps: Int
    /// `loading` first, then the pages in display order.
    let dropOff: [Retro2026PageDropOff]
    /// One per UTC day from the first event to today, oldest first.
    let daily: [Retro2026Day]
    /// Newest version first.
    let byAppVersion: [Retro2026Breakdown]
    let bySystemName: [Retro2026Breakdown]
    /// "false" (iPhone and iPad), then "true" (iPhone app on a Mac).
    let byMac: [Retro2026Breakdown]
    let stats: RetroStatsSummary
    let comparison: Retro2025Comparison
    let generatedAt: String

    var firstEventDate: Date? {
        firstEventAt.flatMap { try? Date($0, strategy: .iso8601.year().month().day().time(includingFractionalSeconds: true)) }
    }
}

struct Retro2026Funnel: Codable, Equatable {
    let shown: Int
    let opened: Int
    /// Closed on the last page, or tapped share.
    let reachedEnd: Int
    let tappedShare: Int
    let dismissed: Int
    let openRate: Double
    let completionRate: Double
    let shareRate: Double
    let dismissRate: Double
}

struct Retro2026PageDropOff: Codable, Identifiable, Equatable {
    var id: String { page }
    let page: String
    let closeButton: Int
    let swipeDown: Int
    let tappedPastEnd: Int
    let other: Int
    let total: Int

    /// The page as the Stories call it.
    var displayName: String {
        switch page {
        case "loading": return "Carregando"
        case "intro": return "Abertura"
        case "shares": return "Compartilhamentos"
        case "topAuthor": return "Autor"
        case "topSound3": return "Top 3"
        case "topSound2": return "Top 2"
        case "topSound1": return "Top 1"
        case "listening": return "Episódios ouvidos"
        case "topEpisode": return "Episódio favorito"
        case "habits": return "Hábitos"
        case "share": return "Compartilhar"
        default: return page
        }
    }
}

struct Retro2026Day: Codable, Identifiable, Equatable {
    var id: String { date }
    /// UTC day, `yyyy-MM-dd`.
    let date: String
    let shown: Int
    let opened: Int
    let tappedShare: Int

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = .utc
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    /// Midnight UTC. Charts using it need `.environment(\.timeZone, .utc)`.
    var day: Date? { Self.dayFormatter.date(from: date) }
}

struct Retro2026Breakdown: Codable, Identifiable, Equatable {
    var id: String { name }
    let name: String
    let shown: Int
    let opened: Int
    let tappedShare: Int
}

/// What the shared images showed, each install once with its latest share.
struct RetroStatsSummary: Codable, Equatable {
    /// One per share tap.
    let shareTaps: Int
    let people: Int
    let topFirstSounds: [RetroNameCount]
    /// Anywhere in the top 5.
    let topSounds: [RetroNameCount]
    let topAuthors: [RetroNameCount]
    let withoutAuthor: Int
    /// Monday first, "Nunca" last.
    let favoriteDays: [RetroNameCount]
    let shareCounts: [RetroNameCount]
    let medianShareCount: Int?
    /// Empty in 2025.
    let listeningMinutes: [RetroNameCount]
    let withoutEpisodes: Int
    let medianListeningMinutes: Int?
    let topEpisodes: [RetroNameCount]
}

struct Retro2025Comparison: Codable, Equatable {
    /// Share taps per day since each year's first, day 0 first.
    let daily: [RetroComparisonDay]
    let retro2025: RetroStatsSummary
}

struct RetroComparisonDay: Codable, Identifiable, Equatable {
    var id: Int { day }
    let day: Int
    let retro2025: Int
    let retro2026: Int
}

struct RetroNameCount: Codable, Identifiable, Equatable {
    var id: String { name }
    let name: String
    let count: Int
}
