import SwiftUI

/// Sculpted floating Apple Music / macOS 26 Liquid Glass mini player dock
struct MiniPlayerBar: View {
    @ObservedObject var vm: AppViewModel
    @ObservedObject var player: AudioPlayerService
    @State private var dragProgress: Double? = nil
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if let track = player.currentTrack {
            let dockShape = Capsule()

            HStack(spacing: 14) {
                // Artwork with live acoustic bars indicator
                HStack(spacing: 10) {
                    ZStack {
                        ArtworkView(
                            urlString: track.thumbnailURL,
                            nsImage: player.embeddedArtwork,
                            width: 44,
                            height: 44,
                            cornerRadius: 22,
                            shadowRadius: 6
                        )

                        if player.isPlaying {
                            Circle()
                                .fill(Color.black.opacity(0.32))
                                .frame(width: 44, height: 44)
                            AcousticEqualizerBars(
                                barCount: 3,
                                barWidth: 2.5,
                                maxHeight: 15,
                                spacing: 2.5,
                                isAnimating: true,
                                color: .white
                            )
                        }
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .font(.system(size: 12.5, weight: .semibold))
                            .lineLimit(1)
                        HStack(spacing: 5) {
                            Text(track.formatLabel)
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                            Text("·")
                                .foregroundStyle(.tertiary)
                            Text(player.playbackError ?? (player.isBuffering ? vm.t("正在缓冲音轨...", "Buffering audio...") : track.subtitle))
                                .font(.system(size: 11))
                                .foregroundStyle(player.playbackError != nil ? .red : .secondary)
                                .lineLimit(1)
                        }
                    }
                }
                .frame(width: 214, alignment: .leading)

                // Monochrome glass transport controls + slim scrubber
                VStack(spacing: 4) {
                    HStack(spacing: 16) {
                        Button {
                            vm.cycleRepeatMode()
                        } label: {
                            Image(systemName: vm.repeatMode.systemImage)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(vm.repeatMode == .sequence ? Color.secondary : Color.primary)
                        }
                        .buttonStyle(.plain)
                        .help(vm.t("切换播放模式：\(vm.repeatMode.label)", "Mode: \(vm.repeatMode.label)"))

                        Button {
                            vm.playPreviousTrack()
                        } label: {
                            Image(systemName: "backward.end.fill")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help(vm.t("上一首", "Previous"))

                        Button {
                            player.togglePlayPause()
                        } label: {
                            Group {
                                if player.isBuffering {
                                    ProgressView()
                                        .controlSize(.small)
                                } else {
                                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(.primary)
                                        .contentTransition(.symbolEffect(.replace))
                                }
                            }
                            .frame(width: 24, height: 22)
                        }
                        .buttonStyle(.plain)
                        .help(player.isPlaying ? vm.t("暂停", "Pause") : vm.t("播放", "Play"))

                        Button {
                            vm.playNextTrack()
                        } label: {
                            Image(systemName: "forward.end.fill")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help(vm.t("下一首", "Next"))
                    }

                    HStack(spacing: 7) {
                        let displayedTime = dragProgress ?? player.currentTime
                        Text(TimeFormatting.formatCompact(displayedTime))
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(width: 36, alignment: .trailing)

                        Slider(
                            value: Binding(
                                get: { dragProgress ?? player.currentTime },
                                set: { dragProgress = $0 }
                            ),
                            in: 0...max(player.duration, 1),
                            onEditingChanged: { editing in
                                if editing {
                                    player.beginScrubbing()
                                } else if let target = dragProgress {
                                    dragProgress = nil
                                    player.seek(to: target, endScrubbing: true)
                                } else {
                                    player.seek(to: player.currentTime, endScrubbing: true)
                                }
                            }
                        )
                        .controlSize(.mini)
                        .tint(StudioTone.prominentFill(for: colorScheme))

                        Text(TimeFormatting.formatCompact(player.duration))
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(width: 36, alignment: .leading)
                    }
                }
                .frame(maxWidth: .infinity)

                // Volume + compact utility actions
                HStack(spacing: 8) {
                    Button {
                        player.isMuted.toggle()
                    } label: {
                        Image(systemName: volumeIconName)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .frame(width: 16)
                    }
                    .buttonStyle(.plain)

                    Slider(
                        value: Binding(
                            get: { Double(player.isMuted ? 0 : player.volume) },
                            set: { val in
                                player.isMuted = val <= 0.01
                                player.volume = Float(val)
                            }
                        ),
                        in: 0...1
                    )
                    .controlSize(.mini)
                    .tint(StudioTone.prominentFill(for: colorScheme))
                    .frame(width: 58)

                    if !track.filePath.hasPrefix("http") {
                        Button {
                            vm.revealInFinder(path: track.filePath)
                        } label: {
                            Image(systemName: "folder")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                                .frame(width: 26, height: 26)
                        }
                        .buttonStyle(.plain)
                        .help(vm.t("在访达中显示", "Reveal in Finder"))
                    }

                    Button {
                        vm.stopPlayer()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.plain)
                    .help(vm.t("关闭播放器", "Close Player"))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: 740)
            .liquidGlassSurface(in: dockShape, style: .regular, interactive: false, specularIntensity: 1.25)
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.42 : 0.14),
                radius: 26,
                y: 12
            )
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
            .transition(.move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.94)))
        }
    }

    private var volumeIconName: String {
        if player.isMuted || player.volume <= 0.01 {
            return "speaker.slash.fill"
        } else if player.volume < 0.45 {
            return "speaker.wave.1.fill"
        } else {
            return "speaker.wave.2.fill"
        }
    }
}
