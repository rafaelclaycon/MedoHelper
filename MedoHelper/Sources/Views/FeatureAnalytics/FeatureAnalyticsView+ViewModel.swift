//
//  FeatureAnalyticsView+ViewModel.swift
//  MedoHelper
//
//  Created by Claude on 04/10/26.
//

import SwiftUI

extension FeatureAnalyticsView {

    enum Period: String, CaseIterable, Identifiable {
        case today
        case last24Hours
        case last7Days
        case firstRound
        case secondRound

        var id: String { rawValue }

        var label: String {
            switch self {
            case .today: return "Hoje"
            case .last24Hours: return "Últimas 24h"
            case .last7Days: return "Últimos 7 dias"
            case .firstRound: return "04/10"
            case .secondRound: return "25/10"
            }
        }

        /// Election nights: from the start of the count, 17h in Brasília, to 3h the next day.
        private static let firstRoundStart = Date(timeIntervalSince1970: 1_791_144_000) // 2026-10-04T20:00:00Z
        private static let firstRoundEnd = Date(timeIntervalSince1970: 1_791_180_000) // 2026-10-05T06:00:00Z
        private static let secondRoundStart = Date(timeIntervalSince1970: 1_792_958_400) // 2026-10-25T20:00:00Z
        private static let secondRoundEnd = Date(timeIntervalSince1970: 1_792_994_400) // 2026-10-26T06:00:00Z

        /// "Hoje" starts at midnight in Brasília, regardless of the Mac's time zone.
        func startDate(now: Date = Date()) -> Date {
            switch self {
            case .today:
                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = .brasilia
                return calendar.startOfDay(for: now)
            case .last24Hours:
                return now.addingTimeInterval(-24 * 60 * 60)
            case .last7Days:
                return now.addingTimeInterval(-7 * 24 * 60 * 60)
            case .firstRound:
                return Self.firstRoundStart
            case .secondRound:
                return Self.secondRoundStart
            }
        }

        /// The window of the 10-minute series. Nil when it's longer than the 48 hours the
        /// server allows: those periods keep the hourly charts.
        func seriesWindow(now: Date = Date()) -> (since: Date, until: Date)? {
            switch self {
            case .today, .last24Hours:
                return (startDate(now: now), now)
            case .last7Days:
                return nil
            case .firstRound:
                return (Self.firstRoundStart, Self.firstRoundEnd)
            case .secondRound:
                return (Self.secondRoundStart, Self.secondRoundEnd)
            }
        }
    }

    /// One section of the column layout. The seasonal sections, the Retrospectiva and the
    /// election, sit across the bottom instead.
    enum Feature: CaseIterable, Identifiable {
        case games
        case episodes
        case shareClip
        case chapters

        var id: Self { self }

        /// Room each column needs for the sections' 380pt charts side by side with padding.
        static let minColumnWidth: CGFloat = 440
        static let columnSpacing: CGFloat = 24

        /// Up to three columns, as many as fit in `width`.
        static func columnCount(for width: CGFloat) -> Int {
            guard width > 0 else { return 1 }
            for columns in stride(from: 3, to: 1, by: -1) {
                let columnWidth = (width - columnSpacing * CGFloat(columns - 1)) / CGFloat(columns)
                if columnWidth >= minColumnWidth {
                    return columns
                }
            }
            return 1
        }

        /// The sections in each column. Games and Episodes are the tallest, so they go in
        /// different columns, and the shorter ones fill in under the others.
        static func columns(count: Int) -> [[Feature]] {
            switch count {
            case 3...:
                return [[.games], [.episodes], [.shareClip, .chapters]]
            case 2:
                return [[.games, .shareClip], [.episodes, .chapters]]
            default:
                return [allCases]
            }
        }
    }

    /// The games have their own window: the election periods are about one night.
    enum GamesWindow: Int, CaseIterable, Identifiable {
        case last7Days = 7
        case last30Days = 30
        case last90Days = 90

        var id: Int { rawValue }

        var label: String { "\(rawValue) dias" }
    }

    @MainActor
    @Observable
    final class ViewModel {

        var period: Period = .today
        var electionLive: LoadingState<ElectionLiveAnalyticsResponse> = .loading
        /// The 10-minute series for the charts. Nil for periods over 48 hours, and when the
        /// server doesn't have the series yet: the charts then fall back to hourly.
        var electionSeries: ElectionLiveSeriesResponse?
        var lastUpdated: Date?

        var gamesWindow: GamesWindow = .last30Days
        var games: LoadingState<GamesAnalyticsResponse> = .loading

        var episodes: LoadingState<EpisodeAnalyticsResponse> = .loading
        var transcripts: LoadingState<[PodcastEpisode]> = .loading
        var shareClip: LoadingState<ShareClipAnalyticsResponse> = .loading
        var chapters: LoadingState<ChaptersUsageAnalyticsResponse> = .loading

        var retro2026: LoadingState<Retro2026AnalyticsResponse> = .loading

        /// Period of the numbers on screen, so coming back to the tab keeps them while
        /// refreshing, and only a new period shows the spinner.
        private var loadedPeriod: Period?
        private var seriesPeriod: Period?
        private var loadedGamesWindow: GamesWindow?

        static let seriesBucketMinutes = 10

        /// Election night moves fast, so this refreshes more often than the main tab.
        static let refreshInterval: Duration = .seconds(600)

        private let repository: AnalyticsRepositoryProtocol

        init(repository: AnalyticsRepositoryProtocol = AnalyticsRepository()) {
            self.repository = repository
        }

        /// Reloads until cancelled. Driven by `.task(id: period)`, so changing the period
        /// restarts it right away.
        func refreshPeriodically() async {
            if loadedPeriod != period {
                electionLive = .loading
            }
            if seriesPeriod != period {
                electionSeries = nil
            }
            while !Task.isCancelled {
                await load()
                try? await Task.sleep(for: Self.refreshInterval)
            }
        }

        func onRetry() async {
            electionLive = .loading
            await load()
        }

        /// Reloads the games until cancelled. Driven by `.task(id: gamesWindow)`, apart
        /// from the election period.
        func refreshGamesPeriodically() async {
            if loadedGamesWindow != gamesWindow {
                games = .loading
            }
            while !Task.isCancelled {
                await loadGames()
                try? await Task.sleep(for: Self.refreshInterval)
            }
        }

        func onRetryGames() async {
            games = .loading
            await loadGames()
        }

        /// Reloads Episodes, Share Clip and Chapters until cancelled. They always cover the
        /// last 30 days, so neither picker drives them.
        func refreshEpisodeFeaturesPeriodically() async {
            while !Task.isCancelled {
                await loadEpisodeFeatures()
                try? await Task.sleep(for: Self.refreshInterval)
            }
        }

        func onRetryEpisodeFeatures() async {
            episodes = .loading
            transcripts = .loading
            shareClip = .loading
            chapters = .loading
            await loadEpisodeFeatures()
        }

        /// Reloads the Retrospectiva until cancelled. It covers the whole campaign, so neither
        /// picker drives it.
        func refreshRetroPeriodically() async {
            while !Task.isCancelled {
                await load(\.retro2026) { try await repository.fetchRetro2026Analytics() }
                try? await Task.sleep(for: Self.refreshInterval)
            }
        }

        func onRetryRetro() async {
            retro2026 = .loading
            await load(\.retro2026) { try await repository.fetchRetro2026Analytics() }
        }

        private func loadEpisodeFeatures() async {
            async let episodes: Void = loadEpisodes()
            async let transcripts: Void = loadTranscripts()
            async let shareClip: Void = loadShareClip()
            async let chapters: Void = loadChapters()
            _ = await (episodes, transcripts, shareClip, chapters)
        }

        private func loadEpisodes() async {
            await load(\.episodes) { try await repository.fetchEpisodeAnalytics() }
        }

        private func loadTranscripts() async {
            await load(\.transcripts) { try await repository.fetchTranscriptStatuses() }
        }

        private func loadShareClip() async {
            await load(\.shareClip) { try await repository.fetchShareClipAnalytics() }
        }

        private func loadChapters() async {
            await load(\.chapters) { try await repository.fetchChaptersUsageAnalytics() }
        }

        private func load<T: Equatable>(
            _ state: ReferenceWritableKeyPath<ViewModel, LoadingState<T>>,
            fetch: () async throws -> T
        ) async {
            do {
                let value = try await fetch()
                guard !Task.isCancelled else { return }
                self[keyPath: state] = .loaded(value)
            } catch {
                guard !Task.isCancelled else { return }
                print(error)
                // Keep the last good numbers on screen if a periodic refresh fails.
                if case .loaded = self[keyPath: state] {} else {
                    self[keyPath: state] = .error(error.localizedDescription)
                }
            }
        }

        private func loadGames() async {
            let window = gamesWindow
            do {
                let response = try await repository.fetchGamesAnalytics(days: window.rawValue)
                guard !Task.isCancelled else { return }
                games = .loaded(response)
                loadedGamesWindow = window
            } catch {
                guard !Task.isCancelled else { return }
                print(error)
                // Keep the last good numbers on screen if a periodic refresh fails.
                if case .loaded = games {} else {
                    games = .error(error.localizedDescription)
                }
            }
        }

        private func load() async {
            let period = period
            async let series = loadSeries(for: period)
            do {
                let response = try await repository.fetchElectionLiveAnalytics(since: period.startDate())
                guard !Task.isCancelled else { return }
                electionLive = .loaded(response)
                loadedPeriod = period
                lastUpdated = Date()
            } catch {
                guard !Task.isCancelled else { return }
                print(error)
                // Keep the last good numbers on screen if a periodic refresh fails.
                if case .loaded = electionLive {} else {
                    electionLive = .error(error.localizedDescription)
                }
            }

            let loadedSeries = await series
            guard !Task.isCancelled else { return }
            if let loadedSeries {
                electionSeries = loadedSeries
                seriesPeriod = period
            } else if seriesPeriod != period {
                // Keep the last good series if a refresh fails, but never show another period's.
                electionSeries = nil
            }
        }

        private func loadSeries(for period: Period) async -> ElectionLiveSeriesResponse? {
            guard let window = period.seriesWindow() else { return nil }
            do {
                return try await repository.fetchElectionLiveSeries(
                    since: window.since,
                    until: window.until,
                    bucketMinutes: Self.seriesBucketMinutes
                )
            } catch {
                print(error)
                return nil
            }
        }
    }
}

extension TimeZone {
    static let brasilia = TimeZone(identifier: "America/Sao_Paulo")!
}
