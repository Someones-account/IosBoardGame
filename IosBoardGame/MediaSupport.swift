//
//  MediaSupport.swift
//  TableTop Hub
//
//  Audio effects (AVFoundation) and bundled walkthrough video player (AVKit).
//

import SwiftUI
import Foundation
import AVFoundation
import AVKit

enum AppMedia {
    static let diceRollAudio = (name: "dice_role_memesound", ext: "mp3")
    static let walkthroughVideo = (name: "intro_video_ios", ext: "mp4")
}

// MARK: - Sound Effects

@MainActor
final class SoundEffects {
    static let shared = SoundEffects()

    private var players: [String: AVAudioPlayer] = [:]
    private var didConfigureSession = false

    private init() {}

    func playDiceRoll() {
        play(resource: AppMedia.diceRollAudio.name, ext: AppMedia.diceRollAudio.ext)
    }

    func play(resource: String, ext: String) {
        guard AppSettings.shared.soundEffectsEnabled else { return }

        configureAudioSessionIfNeeded()

        let key = "\(resource).\(ext)"
        if let cached = players[key] {
            cached.currentTime = 0
            cached.play()
            return
        }

        guard let url = Bundle.main.url(forResource: resource, withExtension: ext) else {
            return
        }

        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.prepareToPlay()
            players[key] = player
            player.play()
        } catch {
            print("[SoundEffects] Failed to play \(key): \(error)")
        }
    }

    private func configureAudioSessionIfNeeded() {
        guard !didConfigureSession else { return }
        didConfigureSession = true
        #if os(iOS) || os(tvOS) || os(visionOS)
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("[SoundEffects] Audio session configuration failed: \(error)")
        }
        #endif
    }
}

// MARK: - Walkthrough Video Sheet

struct WalkthroughVideoSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer?
    @State private var missingAsset = false

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("App Walkthrough")
                        .font(.system(size: 22, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                    Text("Quick tour of TableTop Hub")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                }

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Theme.card))
                        .overlay(Circle().stroke(Theme.stroke, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close walkthrough video")
            }
            .padding(.top, 6)

            if let player {
                VideoPlayer(player: player)
                    .aspectRatio(9.0 / 16.0, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(Theme.stroke, lineWidth: 1)
                    )
                    .shadow(color: Theme.shadow, radius: 14, y: 6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if missingAsset {
                VStack(spacing: 10) {
                    Image(systemName: "video.slash")
                        .font(.system(size: 36))
                        .foregroundStyle(Theme.muted)
                    Text("Walkthrough video not found in app bundle.")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.card))
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background.ignoresSafeArea())
        .onAppear {
            loadAndPlay()
        }
        .onDisappear {
            player?.pause()
            player = nil
        }
    }

    private func loadAndPlay() {
        guard player == nil else { return }
        guard let url = Bundle.main.url(
            forResource: AppMedia.walkthroughVideo.name,
            withExtension: AppMedia.walkthroughVideo.ext
        ) else {
            missingAsset = true
            return
        }
        let avPlayer = AVPlayer(url: url)
        player = avPlayer
        avPlayer.play()
    }
}
