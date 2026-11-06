//
//  Retro2026Section.swift
//  MedoHelper
//
//  Created by Claude on 05/11/26.
//

import SwiftUI
import Charts

private let platterColor = Color.gray.opacity(0.3)
private let sectionTitle = "Retrospectiva 2026"
private let sectionIcon = "sparkles"
private let sectionColor = Color.orange

/// The Retrospectiva 2026, from the banner on Vírgulas to the share taps, next to what the
/// 2025 one can be compared on.
struct Retro2026Section: View {

    let state: LoadingState<Retro2026AnalyticsResponse>
    let onRetry: () -> Void

    var body: some View {
        switch state {
        case .loading:
            SectionLoadingView(title: sectionTitle, icon: sectionIcon, color: sectionColor)
        case .loaded(let response):
            Retro2026Content(response: response)
        case .error(let message):
            SectionErrorView(title: sectionTitle, icon: sectionIcon, color: sectionColor, message: message, retryAction: onRetry)
        }
    }
}

// MARK: - Content

private struct Retro2026Content: View {

    let response: Retro2026AnalyticsResponse

    private let cardColumns = [GridItem(.adaptive(minimum: 220), spacing: 12, alignment: .top)]
    private let chartColumns = [GridItem(.adaptive(minimum: 380), spacing: 20, alignment: .top)]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: sectionIcon)
                    .foregroundStyle(sectionColor)
                    .font(.title2)
                Text(sectionTitle)
                    .font(.title2.bold())
                Spacer()
                if let firstEvent = response.firstEventDate {
                    Text("Desde \(firstEvent.formatted(.dateTime.day().month(.wide)))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if response.firstEventAt == nil {
                ContentUnavailableView {
                    Label("Nenhum Evento Ainda", systemImage: sectionIcon)
                } description: {
                    Text("Os números aparecem quando chegar a primeira versão com o banner da Retrospectiva 2026.")
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(platterColor)
                .cornerRadius(12)
            } else {
                cards

                LazyVGrid(columns: chartColumns, alignment: .leading, spacing: 20) {
                    RetroFunnelCard(funnel: response.funnel)
                    RetroDropOffChart(dropOff: response.dropOff)
                }

                RetroDailyChart(daily: response.daily)

                Text("Por versão e plataforma")
                    .font(.headline)
                LazyVGrid(columns: chartColumns, alignment: .leading, spacing: 20) {
                    RetroBreakdownList(title: "Versão do app", rows: response.byAppVersion) { $0 }
                    RetroBreakdownList(title: "Sistema", rows: response.bySystemName) { $0 }
                    RetroBreakdownList(title: "Mac", rows: response.byMac) { $0 == "true" ? "Mac (app de iPhone)" : "iPhone e iPad" }
                }

                Text("O que as imagens compartilhadas mostravam")
                    .font(.headline)
                RetroStatsGrid(stats: response.stats, showsListening: true)
            }

            RetroComparisonView(response: response)

            Retro2026Caveats()
        }
    }

    private var cards: some View {
        let funnel = response.funnel
        return LazyVGrid(columns: cardColumns, alignment: .leading, spacing: 12) {
            EpisodeMiniStatCard(
                title: "Viram o banner",
                value: funnel.shown.formatted(),
                subtitle: "Em \(response.bannerImpressions.formatted()) aberturas do app",
                icon: "rectangle.portrait.on.rectangle.portrait.fill",
                color: sectionColor
            )
            EpisodeMiniStatCard(
                title: "Abriram",
                value: funnel.opened.formatted(),
                subtitle: "\(percent(funnel.openRate)) de quem viu · \(response.opens.formatted()) vezes",
                icon: "play.circle.fill",
                color: .blue
            )
            EpisodeMiniStatCard(
                title: "Chegaram ao fim",
                value: funnel.reachedEnd.formatted(),
                subtitle: "\(percent(funnel.completionRate)) de quem abriu",
                icon: "flag.checkered",
                color: .green
            )
            EpisodeMiniStatCard(
                title: "Tocaram em Compartilhar",
                value: funnel.tappedShare.formatted(),
                subtitle: "\(percent(funnel.shareRate)) de quem abriu · \(response.shareTaps.formatted()) toques",
                icon: "square.and.arrow.up.fill",
                color: .pink
            )
            EpisodeMiniStatCard(
                title: "Dispensaram o banner",
                value: funnel.dismissed.formatted(),
                subtitle: "\(percent(funnel.dismissRate)) de quem viu",
                icon: "xmark.circle.fill",
                color: .red
            )
            EpisodeMiniStatCard(
                title: "Fecharam carregando",
                value: response.closesBeforeLoading.formatted(),
                subtitle: "\(response.opensWithoutClose.formatted()) aberturas sem fechamento",
                icon: "hourglass",
                color: .gray
            )
        }
    }
}

private func percent(_ value: Double) -> String {
    (value / 100).formatted(.percent.precision(.fractionLength(0...1)))
}

private func platter<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
    content()
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(platterColor)
        .cornerRadius(12)
}

// MARK: - Funnel

private struct RetroFunnelCard: View {

    let funnel: Retro2026Funnel

    private struct Step: Identifiable {
        var id: String { name }
        let name: String
        let count: Int
    }

    private var steps: [Step] {
        [
            Step(name: "Viram o banner", count: funnel.shown),
            Step(name: "Abriram", count: funnel.opened),
            Step(name: "Chegaram ao fim", count: funnel.reachedEnd),
            Step(name: "Compartilhar", count: funnel.tappedShare)
        ]
    }

    var body: some View {
        platter {
            VStack(alignment: .leading, spacing: 12) {
                Text("Funil")
                    .font(.headline)
                Text("Pessoas em cada etapa")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Chart(steps) { step in
                    BarMark(
                        x: .value("Pessoas", step.count),
                        y: .value("Etapa", step.name)
                    )
                    .foregroundStyle(sectionColor.gradient)
                    .annotation(position: .trailing) {
                        Text(step.count.formatted())
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .chartYScale(domain: steps.map(\.name))
                .chartYAxis {
                    AxisMarks(preset: .extended, position: .leading) { _ in
                        AxisValueLabel()
                    }
                }
                .frame(height: 160)

                HStack(spacing: 20) {
                    rate("Abertura", funnel.openRate, help: "Abriram / viram o banner")
                    rate("Conclusão", funnel.completionRate, help: "Chegaram ao fim / abriram")
                    rate("Compartilhamento", funnel.shareRate, help: "Tocaram em Compartilhar / abriram")
                }
            }
        }
    }

    private func rate(_ title: String, _ value: Double, help: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(percent(value))
                .font(.title3.bold().monospacedDigit())
        }
        .help(help)
    }
}

// MARK: - Drop-off

private struct RetroDropOffChart: View {

    let dropOff: [Retro2026PageDropOff]

    private struct Point: Identifiable {
        let id: String
        let page: String
        let reason: String
        let count: Int
    }

    private static let reasons = ["Botão fechar", "Deslizou para baixo", "Tocou depois do fim", "Outro"]

    private var points: [Point] {
        dropOff.flatMap { item in
            zip(Self.reasons, [item.closeButton, item.swipeDown, item.tappedPastEnd, item.other])
                .filter { $0.1 > 0 }
                .map { Point(id: item.page + $0.0, page: item.displayName, reason: $0.0, count: $0.1) }
        }
    }

    var body: some View {
        platter {
            VStack(alignment: .leading, spacing: 12) {
                Text("Onde fecharam")
                    .font(.headline)
                Text("Fechamentos pela página mais distante que alcançaram")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Chart(points) { point in
                    BarMark(
                        x: .value("Fechamentos", point.count),
                        y: .value("Página", point.page)
                    )
                    .foregroundStyle(by: .value("Como", point.reason))
                }
                .chartYScale(domain: dropOff.map(\.displayName))
                .chartYAxis {
                    AxisMarks(preset: .extended, position: .leading) { _ in
                        AxisValueLabel()
                    }
                }
                .chartForegroundStyleScale(domain: Self.reasons, range: [Color.red, Color.blue, Color.green, Color.gray])
                .chartLegend(position: .bottom)
                .frame(height: CGFloat(dropOff.count) * 22 + 40)
            }
        }
    }
}

// MARK: - Daily

private struct RetroDailyChart: View {

    let daily: [Retro2026Day]

    private struct Point: Identifiable {
        let id: String
        let date: Date
        let series: String
        let count: Int
    }

    private static let series = ["Viram o banner", "Abriram", "Tocaram em Compartilhar"]

    private var points: [Point] {
        daily.flatMap { item -> [Point] in
            guard let date = item.day else { return [] }
            return zip(Self.series, [item.shown, item.opened, item.tappedShare]).map {
                Point(id: item.date + $0.0, date: date, series: $0.0, count: $0.1)
            }
        }
    }

    var body: some View {
        platter {
            VStack(alignment: .leading, spacing: 12) {
                Text("Pessoas por dia")
                    .font(.headline)
                Text("Dias em UTC")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Chart(points) { point in
                    LineMark(
                        x: .value("Dia", point.date, unit: .day),
                        y: .value("Pessoas", point.count)
                    )
                    .foregroundStyle(by: .value("Série", point.series))

                    PointMark(
                        x: .value("Dia", point.date, unit: .day),
                        y: .value("Pessoas", point.count)
                    )
                    .foregroundStyle(by: .value("Série", point.series))
                    .symbolSize(20)
                }
                .chartForegroundStyleScale(domain: Self.series, range: [sectionColor, Color.blue, Color.pink])
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 8)) { _ in
                        AxisGridLine()
                        AxisTick()
                        AxisValueLabel(format: .dateTime.day().month(.twoDigits))
                    }
                }
                .environment(\.timeZone, .utc)
                .frame(height: 240)
            }
        }
    }
}

// MARK: - Breakdowns

private struct RetroBreakdownList: View {

    let title: String
    let rows: [Retro2026Breakdown]
    let displayName: (String) -> String

    var body: some View {
        platter {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.headline)

                if rows.isEmpty {
                    Text("Nada ainda.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Grid(alignment: .trailing, horizontalSpacing: 12, verticalSpacing: 6) {
                        GridRow {
                            Text("")
                                .gridColumnAlignment(.leading)
                            Text("Viram")
                            Text("Abriram")
                            Text("Compart.")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)

                        ForEach(rows) { row in
                            GridRow {
                                Text(displayName(row.name.isEmpty ? "?" : row.name))
                                    .lineLimit(1)
                                Text(row.shown.formatted())
                                Text(row.opened.formatted())
                                Text(row.tappedShare.formatted())
                            }
                            .font(.body.monospacedDigit())
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Stats

private struct RetroStatsGrid: View {

    let stats: RetroStatsSummary
    let showsListening: Bool

    private let columns = [GridItem(.adaptive(minimum: 300), spacing: 20, alignment: .top)]

    var body: some View {
        if stats.people == 0 {
            Text("Ninguém tocou em Compartilhar ainda.")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            LazyVGrid(columns: columns, alignment: .leading, spacing: 20) {
                RetroRankingList(title: "Vírgula #1", subtitle: "A primeira do ranking", items: stats.topFirstSounds, people: stats.people)
                RetroRankingList(title: "No top 5", subtitle: "Em qualquer posição", items: stats.topSounds, people: stats.people)
                RetroRankingList(
                    title: "Autores",
                    subtitle: "\(stats.withoutAuthor.formatted()) sem autor",
                    items: stats.topAuthors,
                    people: stats.people
                )
                RetroDistributionChart(
                    title: "Compartilhamentos no ano",
                    subtitle: stats.medianShareCount.map { "Mediana: \($0.formatted())" },
                    items: stats.shareCounts
                )
                RetroDistributionChart(
                    title: "Dia favorito",
                    subtitle: nil,
                    items: stats.favoriteDays.map { RetroNameCount(name: Self.shortDay($0.name), count: $0.count) }
                )
                if showsListening {
                    RetroDistributionChart(
                        title: "Tempo ouvindo episódios",
                        subtitle: listeningSubtitle,
                        items: stats.listeningMinutes
                    )
                    RetroRankingList(title: "Episódio favorito", subtitle: nil, items: stats.topEpisodes, people: stats.people)
                }
            }
        }
    }

    private var listeningSubtitle: String {
        let median = stats.medianListeningMinutes.map { "Mediana: \($0.formatted()) min · " } ?? ""
        return median + "\(stats.withoutEpisodes.formatted()) sem episódios"
    }

    private static func shortDay(_ day: String) -> String {
        day.hasSuffix("-feira") ? String(day.prefix(3)) : day
    }
}

private struct RetroRankingList: View {

    let title: String
    let subtitle: String?
    let items: [RetroNameCount]
    /// Denominator of the percentages.
    let people: Int

    var body: some View {
        platter {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.headline)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if items.isEmpty {
                    Text("Nada ainda.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        HStack {
                            Text("\(index + 1).")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 22, alignment: .trailing)
                            Text(item.name)
                                .lineLimit(1)
                                .help(item.name)
                            Spacer()
                            Text(item.count.formatted())
                                .font(.body.bold().monospacedDigit())
                            Text((Double(item.count) / Double(max(people, 1))).formatted(.percent.precision(.fractionLength(0))))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 40, alignment: .trailing)
                        }
                    }
                }
            }
        }
    }
}

private struct RetroDistributionChart: View {

    let title: String
    let subtitle: String?
    let items: [RetroNameCount]

    var body: some View {
        platter {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.headline)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Chart(items) { item in
                    BarMark(
                        x: .value("Faixa", item.name),
                        y: .value("Pessoas", item.count)
                    )
                    .foregroundStyle(sectionColor.gradient)
                }
                .chartXScale(domain: items.map(\.name))
                .frame(height: 140)
            }
        }
    }
}

// MARK: - 2025

private struct RetroComparisonView: View {

    let response: Retro2026AnalyticsResponse

    private var retro2025: RetroStatsSummary { response.comparison.retro2025 }
    private var retro2026: RetroStatsSummary { response.stats }

    private let columns = [GridItem(.adaptive(minimum: 380), spacing: 20, alignment: .top)]

    private struct Point: Identifiable {
        let id: String
        let day: Int
        let year: String
        let count: Int
    }

    private var points: [Point] {
        response.comparison.daily.flatMap { item in
            [
                Point(id: "2025-\(item.day)", day: item.day, year: "2025", count: item.retro2025),
                Point(id: "2026-\(item.day)", day: item.day, year: "2026", count: item.retro2026)
            ]
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Comparação com 2025")
                .font(.headline)
            Text("Em 2025 só os toques em Compartilhar eram registrados, então só eles e o que as imagens mostravam se comparam.")
                .font(.caption)
                .foregroundStyle(.secondary)

            LazyVGrid(columns: columns, alignment: .leading, spacing: 20) {
                platter {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Toques em Compartilhar por dia")
                            .font(.subheadline.bold())
                        Text("Dias desde o primeiro toque de cada ano")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Chart(points) { point in
                            LineMark(
                                x: .value("Dia", point.day),
                                y: .value("Toques", point.count)
                            )
                            .foregroundStyle(by: .value("Ano", point.year))
                        }
                        .chartForegroundStyleScale(domain: ["2025", "2026"], range: [Color.gray, sectionColor])
                        .chartXAxisLabel("Dias desde o lançamento")
                        .frame(height: 200)
                    }
                }

                platter {
                    Grid(alignment: .trailing, horizontalSpacing: 16, verticalSpacing: 8) {
                        GridRow {
                            Text("")
                                .gridColumnAlignment(.leading)
                            Text("2025")
                            Text("2026")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)

                        row("Toques em Compartilhar", retro2025.shareTaps.formatted(), retro2026.shareTaps.formatted())
                        row("Pessoas", retro2025.people.formatted(), retro2026.people.formatted())
                        row(
                            "Mediana de compartilhamentos",
                            retro2025.medianShareCount?.formatted() ?? "–",
                            retro2026.medianShareCount?.formatted() ?? "–"
                        )
                        row("Vírgula #1 mais comum", retro2025.topFirstSounds.first?.name ?? "–", retro2026.topFirstSounds.first?.name ?? "–")
                        row("Autor mais comum", retro2025.topAuthors.first?.name ?? "–", retro2026.topAuthors.first?.name ?? "–")
                    }
                }
            }

            DisclosureGroup("O que as imagens de 2025 mostravam") {
                RetroStatsGrid(stats: retro2025, showsListening: false)
                    .padding(.top, 8)
            }
        }
    }

    private func row(_ title: String, _ value2025: String, _ value2026: String) -> some View {
        GridRow {
            Text(title)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(value2025)
                .lineLimit(1)
                .help(value2025)
            Text(value2026)
                .lineLimit(1)
                .help(value2026)
        }
        .font(.body.monospacedDigit())
    }
}

// MARK: - Caveats

private struct Retro2026Caveats: View {

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Como ler estes números", systemImage: "info.circle")
                .font(.subheadline.bold())
            Group {
                Text("• Pessoas são contadas por instalação. Aparelhos de desenvolvimento com a Retrospectiva forçada nas opções de dev mandam os mesmos eventos e entram nas contas.")
                Text("• \"Chegaram ao fim\" é quem fechou na página Compartilhar ou tocou em Compartilhar. Quem fecha o app com os Stories abertos não manda o fechamento.")
                Text("• Compartilhar conta toques, não compartilhamentos feitos: a folha ainda pode ser cancelada.")
                Text("• O que as imagens mostravam conta cada pessoa uma vez, com o último compartilhamento dela.")
                Text("• Os dados começam na primeira versão com estes eventos.")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(platterColor.opacity(0.5))
        .cornerRadius(12)
    }
}

#Preview {
    ScrollView {
        Retro2026Section(state: .loading) {}
            .padding()
    }
    .frame(width: 1000, height: 800)
}
