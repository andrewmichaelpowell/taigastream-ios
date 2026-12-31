//  Taiga Stream (iOS)
//  github.com/andrewmichaelpowell

import AppIntents
import Foundation

nonisolated struct RadioStationEntity: AppEntity {
	static var typeDisplayRepresentation: TypeDisplayRepresentation {
		TypeDisplayRepresentation(name: "Radio Station")
	}

	static var defaultQuery: RadioStationEntityQuery {
		RadioStationEntityQuery()
	}

	let id: UUID
	let name: String

	var displayRepresentation: DisplayRepresentation {
		DisplayRepresentation(title: "\(name)")
	}
}

nonisolated struct RadioStationEntityQuery: EntityStringQuery {
	@MainActor
	func entities(for identifiers: [UUID]) async throws -> [RadioStationEntity]
	{
		let wanted = Set(identifiers)
		return allStations().filter { wanted.contains($0.id) }
	}

	@MainActor
	func entities(matching string: String) async throws -> [RadioStationEntity]
	{
		let query = string.trimmingCharacters(in: .whitespacesAndNewlines)
		let stations = allStations()
		guard !query.isEmpty else { return stations }
		return stations.filter {
			$0.name.localizedCaseInsensitiveContains(query)
		}
	}

	@MainActor
	func suggestedEntities() async throws -> [RadioStationEntity] {
		allStations()
	}

	@MainActor
	private func allStations() -> [RadioStationEntity] {
		let info = StreamInfo.shared
		return info.stations.enumerated().compactMap { index, station in
			guard !station.url.isEmpty else { return nil }
			return RadioStationEntity(
				id: station.id,
				name: info.fallbackTitle(forSlot: index + 1)
			)
		}
	}
}

nonisolated struct PodcastEntity: AppEntity {
	static var typeDisplayRepresentation: TypeDisplayRepresentation {
		TypeDisplayRepresentation(name: "Podcast")
	}

	static var defaultQuery: PodcastEntityQuery {
		PodcastEntityQuery()
	}

	let id: UUID
	let name: String

	var displayRepresentation: DisplayRepresentation {
		DisplayRepresentation(title: "\(name)")
	}
}

nonisolated struct PodcastEntityQuery: EntityStringQuery {
	@MainActor
	func entities(for identifiers: [UUID]) async throws -> [PodcastEntity] {
		let wanted = Set(identifiers)
		return allPodcasts().filter { wanted.contains($0.id) }
	}

	@MainActor
	func entities(matching string: String) async throws -> [PodcastEntity] {
		let query = string.trimmingCharacters(in: .whitespacesAndNewlines)
		let podcasts = allPodcasts()
		guard !query.isEmpty else { return podcasts }
		return podcasts.filter {
			$0.name.localizedCaseInsensitiveContains(query)
		}
	}

	@MainActor
	func suggestedEntities() async throws -> [PodcastEntity] {
		allPodcasts()
	}

	@MainActor
	private func allPodcasts() -> [PodcastEntity] {
		PodcastLibrary.shared.podcasts.enumerated().compactMap {
			index,
			podcast in
			guard !podcast.feedUrl.isEmpty else { return nil }
			let trimmed = podcast.name.trimmingCharacters(in: .whitespaces)
			let title =
				trimmed.isEmpty
				? String(localized: "Podcast \(index + 1)") : trimmed
			return PodcastEntity(id: podcast.id, name: title)
		}
	}
}

struct ResumePlaybackIntent: AudioPlaybackIntent {
	static let title: LocalizedStringResource = "Resume Playback"
	static let description = IntentDescription(
		"Resumes the last played radio station or podcast in Taiga Stream."
	)

	@MainActor
	func perform() async throws -> some IntentResult {
		await PlayStream.shared.resumeLastPlayed()
		return .result()
	}
}

struct PlayStationIntent: AudioPlaybackIntent {
	static let title: LocalizedStringResource = "Play Radio Station"
	static let description = IntentDescription(
		"Starts playing a saved radio station in Taiga Stream."
	)

	@Parameter(title: "Station")
	var station: RadioStationEntity

	static var parameterSummary: some ParameterSummary {
		Summary("Play \(\.$station)")
	}

	@MainActor
	func perform() async throws -> some IntentResult {
		await PlayStream.shared.start(stationID: station.id)
		return .result()
	}
}

struct PlayPodcastIntent: AudioPlaybackIntent {
	static let title: LocalizedStringResource = "Play Podcast"
	static let description = IntentDescription(
		"Starts or resumes a saved podcast in Taiga Stream."
	)

	@Parameter(title: "Podcast")
	var podcast: PodcastEntity

	static var parameterSummary: some ParameterSummary {
		Summary("Play \(\.$podcast)")
	}

	@MainActor
	func perform() async throws -> some IntentResult {
		await PodcastPlayer.shared.startOrResume(podcastID: podcast.id)
		return .result()
	}
}

nonisolated struct TaigaStreamShortcuts: AppShortcutsProvider {
	static var appShortcuts: [AppShortcut] {
		AppShortcut(
			intent: ResumePlaybackIntent(),
			phrases: [
				"Resume \(.applicationName)",
				"Play \(.applicationName)",
			],
			shortTitle: "Resume Playback",
			systemImageName: "play.fill"
		)
		AppShortcut(
			intent: PlayStationIntent(),
			phrases: [
				"Play \(\.$station) on \(.applicationName)",
				"Listen to \(\.$station) on \(.applicationName)",
			],
			shortTitle: "Play Radio Station",
			systemImageName: "radio"
		)
		AppShortcut(
			intent: PlayPodcastIntent(),
			phrases: [
				"Play \(\.$podcast) on \(.applicationName)",
				"Listen to \(\.$podcast) on \(.applicationName)",
			],
			shortTitle: "Play Podcast",
			systemImageName: "mic"
		)
	}
}
