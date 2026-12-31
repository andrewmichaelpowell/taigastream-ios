//  Taiga Stream (iOS)
//  github.com/andrewmichaelpowell

import AVFoundation
import Foundation

class PlayStream {
	static let shared = PlayStream()

	private func deactivateSession() async {
		let session = AVAudioSession.sharedInstance()
		if #available(iOS 27.0, *) {
			_ = try? await session.deactivate()
		} else {
			try? session.setActive(false, options: .notifyOthersOnDeactivation)
		}
	}

	private func activateSession() async {
		let session = AVAudioSession.sharedInstance()
		if #available(iOS 27.0, *) {
			_ = try? await session.activate()
		} else {
			try? session.setActive(true)
		}
	}

	func prepareSession(mode: AVAudioSession.Mode) async {
		await deactivateSession()
		try? AVAudioSession.sharedInstance().setCategory(
			.playback,
			mode: mode,
			options: []
		)
		await activateSession()
	}

	private func startStream(_ streamUrl: URL, streamNumber: Int) async {
		PodcastPlayer.shared.deactivate()
		let newStreamItem = AVPlayerItem(url: streamUrl)
		let data = StreamInfo.shared

		await prepareSession(mode: .default)

		data.audioPlayer.replaceCurrentItem(with: newStreamItem)
		data.audioPlayer.audiovisualBackgroundPlaybackPolicy =
			.continuesIfPossible
		data.currentStream = streamNumber
		data.currentStreamUrl = streamUrl
		if data.stations.indices.contains(streamNumber - 1) {
			data.recordLastPlayedStation(data.stations[streamNumber - 1])
		}
		data.resetKnownNowPlaying()
		data.isFallbackArtworkSet = false
		data.updateNowPlaying(title: data.fallbackTitle(forSlot: streamNumber))
		data.setFallbackArtwork()
		data.isFallbackArtworkSet = true
		data.observeMetadata()
		data.audioPlayer.play()
		data.startPlaybackHeartbeat()
		data.startMetadataPolling(streamUrl: streamUrl)
	}

	private func playAction(streamUrl: URL, streamNumber: Int) async {
		let data = StreamInfo.shared
		if data.isPlaying && data.currentStream == streamNumber {
			data.audioPlayer.pause()
			data.stopPlaybackHeartbeat()
			data.stopMetadataPolling()
			await deactivateSession()
			data.clearNowPlaying()
		} else {
			await deactivateSession()
			await startStream(streamUrl, streamNumber: streamNumber)
		}
	}

	public func play(streamNumber: Int) async {
		let streams = StreamInfo.shared.stream
		guard streams.indices.contains(streamNumber - 1),
			let url = URL(string: streams[streamNumber - 1])
		else { return }
		await playAction(streamUrl: url, streamNumber: streamNumber)
	}

	public func start(streamNumber: Int) async {
		let data = StreamInfo.shared
		guard data.stations.indices.contains(streamNumber - 1),
			let url = URL(string: data.stations[streamNumber - 1].url),
			!data.stations[streamNumber - 1].url.isEmpty
		else { return }
		if !PodcastPlayer.shared.isActive && data.isPlaying
			&& data.currentStream == streamNumber
		{
			return
		}
		await deactivateSession()
		await startStream(url, streamNumber: streamNumber)
	}

	public func start(stationID: UUID) async {
		guard
			let index = StreamInfo.shared.stations.firstIndex(where: {
				$0.id == stationID && !$0.url.isEmpty
			})
		else { return }
		await start(streamNumber: index + 1)
	}

	public func resumeLastPlayed() async {
		let data = StreamInfo.shared
		if data.isPlaying { return }

		if PodcastPlayer.shared.isActive {
			await PodcastPlayer.shared.resume()
			return
		}

		switch data.lastPlayedKind {
		case .podcast:
			if let podcastID = data.lastPlayedPodcastID,
				PodcastLibrary.shared.podcast(id: podcastID) != nil
			{
				await PodcastPlayer.shared.startOrResume(podcastID: podcastID)
				return
			}
		case .radio:
			if let number = resolveRadioNumber(in: data) {
				await start(streamNumber: number)
				return
			}
		case nil:
			if data.currentStream >= 1,
				data.stations.indices.contains(data.currentStream - 1),
				!data.stations[data.currentStream - 1].url.isEmpty
			{
				await start(streamNumber: data.currentStream)
				return
			}
		}

		if let firstRadio = data.stations.firstIndex(where: { !$0.url.isEmpty })
		{
			await start(streamNumber: firstRadio + 1)
		} else if let firstPodcast = PodcastLibrary.shared.podcasts.first(
			where: { !$0.feedUrl.isEmpty }
		) {
			await PodcastPlayer.shared.startOrResume(podcastID: firstPodcast.id)
		}
	}

	private func resolveRadioNumber(in data: StreamInfo) -> Int? {
		if let savedID = data.lastPlayedStationID,
			let index = data.stations.firstIndex(where: {
				$0.id == savedID && !$0.url.isEmpty
			})
		{
			return index + 1
		}
		if let savedURL = data.lastPlayedStationURL,
			let index = data.stations.firstIndex(where: {
				$0.url == savedURL && !$0.url.isEmpty
			})
		{
			return index + 1
		}
		if data.currentStream >= 1,
			data.stations.indices.contains(data.currentStream - 1),
			!data.stations[data.currentStream - 1].url.isEmpty
		{
			return data.currentStream
		}
		return nil
	}
}
