import SwiftUI

struct QueueView: View {
    @ObservedObject var vm: AppViewModel
    @ObservedObject var player: AudioPlayerService
    @State private var expandedLogIDs: Set<UUID> = []
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(vm.t("下载队列", "Download Queue"))
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .tracking(-0.4)
                    Text(vm.t("进行中 \(vm.activeTaskCount) 个 · 总计 \(vm.tasks.count) 个任务", "\(vm.activeTaskCount) active · \(vm.tasks.count) total"))
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()

                if vm.tasks.contains(where: { $0.status.isFinished }) {
                    LiquidGlassButton(size: .sm, style: .clear) {
                        withAnimation(LiquidMotion.glassLens) {
                            vm.clearFinishedTasks()
                        }
                    } label: {
                        Label(vm.t("清除已结束", "Clear Finished"), systemImage: "trash")
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 12)
            .padding(.bottom, 14)
            .frame(maxWidth: .infinity)

            if vm.tasks.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(vm.tasks) { task in
                            taskRow(task)
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.bottom, player.currentTrack != nil ? 112 : 28)
                    .frame(maxWidth: .infinity)
                }
                .scrollContentBackground(.hidden)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Spacer()
            VStack(spacing: 12) {
                Image(systemName: "arrow.down.circle")
                    .font(.system(size: 36, weight: .ultraLight))
                    .foregroundStyle(.secondary)
                Text(vm.t("当前没有进行中的下载", "No Active Downloads"))
                    .font(.system(size: 15.5, weight: .semibold))
                Text(vm.t("在「下载」舞台粘贴或拖入链接即可开始", "Search a song or drop a link on the Discover console to start"))
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                LiquidGlassButton(size: .md, style: .prominent) {
                    withAnimation(LiquidMotion.glassLens) {
                        vm.selectedTab = .download
                    }
                } label: {
                    Text(vm.t("返回下载舞台", "Back to Console"))
                }
                .padding(.top, 6)
            }
            Spacer(minLength: 90)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func taskRow(_ task: DownloadTaskItem) -> some View {
        let isExpanded = expandedLogIDs.contains(task.id)
        let isCurrentlyPlaying = task.outputFilePath.map { player.isPlayingFile($0) } ?? false

        return LiquidGlassCard(cornerRadius: 18, padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 14) {
                    ArtworkView(urlString: task.thumbnailURL, width: 52, height: 52, cornerRadius: 11, shadowRadius: 6)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 7) {
                            Text(task.title)
                                .font(.system(size: 14, weight: .semibold))
                                .lineLimit(1)
                            FormatBadge(format: task.request.format)
                            if let clip = task.request.clipRange {
                                LiquidGlassBadge(text: clip.displayRange)
                            }
                        }

                        HStack(spacing: 8) {
                            statusDot(task.status)
                            Text(task.statusDetail)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            if !task.speedText.isEmpty {
                                Text("· \(task.speedText)")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            if !task.etaText.isEmpty {
                                Text("· \(task.etaText)")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Spacer()

                    HStack(spacing: 8) {
                        if task.status == .completed, let path = task.outputFilePath {
                            LiquidGlassButton(size: .sm, style: .prominent, iconOnly: true) {
                                vm.playTask(task)
                            } label: {
                                Image(systemName: isCurrentlyPlaying ? "pause.fill" : "play.fill")
                            }
                            .help(isCurrentlyPlaying ? vm.t("暂停", "Pause") : vm.t("试听", "Play"))

                            LiquidGlassButtonGroup(height: 32) {
                                Button {
                                    vm.revealInFinder(path: path)
                                } label: {
                                    Image(systemName: "folder")
                                        .font(.system(size: 12.5))
                                        .frame(width: 28, height: 26)
                                }
                                .buttonStyle(.plain)
                                .help(vm.t("在访达中定位", "Reveal in Finder"))

                                Divider().frame(height: 14).opacity(0.3)

                                Button {
                                    withAnimation(LiquidMotion.glassLens) {
                                        if isExpanded { expandedLogIDs.remove(task.id) } else { expandedLogIDs.insert(task.id) }
                                    }
                                } label: {
                                    Image(systemName: isExpanded ? "chevron.up" : "terminal")
                                        .font(.system(size: 11.5))
                                        .frame(width: 28, height: 26)
                                }
                                .buttonStyle(.plain)
                                .help(vm.t("查看日志", "Toggle Log"))

                                Divider().frame(height: 14).opacity(0.3)

                                Button {
                                    withAnimation(LiquidMotion.glassLens) {
                                        vm.removeTask(task.id)
                                    }
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 11, weight: .semibold))
                                        .frame(width: 26, height: 26)
                                }
                                .buttonStyle(.plain)
                                .help(vm.t("移出队列", "Remove"))
                            }
                        } else if task.status == .queued || task.status.isActive {
                            LiquidGlassButton(size: .sm, style: .clear, iconOnly: true) {
                                vm.cancelTask(task.id)
                            } label: {
                                Image(systemName: "stop.fill")
                                    .font(.system(size: 10.5))
                            }
                            .help(vm.t("取消", "Cancel"))

                            LiquidGlassButton(size: .sm, style: .clear, iconOnly: true) {
                                withAnimation(LiquidMotion.glassLens) {
                                    if isExpanded { expandedLogIDs.remove(task.id) } else { expandedLogIDs.insert(task.id) }
                                }
                            } label: {
                                Image(systemName: isExpanded ? "chevron.up" : "terminal")
                                    .font(.system(size: 11.5))
                            }
                            .help(vm.t("查看日志", "Toggle Log"))
                        } else {
                            LiquidGlassButton(size: .sm, style: .prominent) {
                                vm.retryTask(task.id)
                            } label: {
                                Label(vm.t("重试", "Retry"), systemImage: "arrow.clockwise")
                            }

                            LiquidGlassButtonGroup(height: 32) {
                                Button {
                                    withAnimation(LiquidMotion.glassLens) {
                                        if isExpanded { expandedLogIDs.remove(task.id) } else { expandedLogIDs.insert(task.id) }
                                    }
                                } label: {
                                    Image(systemName: isExpanded ? "chevron.up" : "terminal")
                                        .font(.system(size: 11.5))
                                        .frame(width: 28, height: 26)
                                }
                                .buttonStyle(.plain)

                                Divider().frame(height: 14).opacity(0.3)

                                Button {
                                    withAnimation(LiquidMotion.glassLens) {
                                        vm.removeTask(task.id)
                                    }
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 11, weight: .semibold))
                                        .frame(width: 26, height: 26)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                // Ultra-slender studio progress rail
                if task.status.isActive || task.status == .queued {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.08))
                            Capsule()
                                .fill(StudioTone.prominentFill(for: colorScheme))
                                .frame(width: max(8, geo.size.width * CGFloat(min(max(task.progress, 0.02), 1.0))))
                                .animation(.easeOut(duration: 0.25), value: task.progress)
                        }
                    }
                    .frame(height: 4)
                }

                if let err = task.errorMessage, task.status == .failed {
                    Text(err)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.red)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.red.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))
                        .textSelection(.enabled)
                }

                if isExpanded {
                    ScrollView {
                        Text(task.logLines.isEmpty ? vm.t("暂无日志输出", "No log output yet") : task.logLines.joined(separator: "\n"))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .frame(maxHeight: 140)
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(colorScheme == .dark ? Color.black.opacity(0.28) : Color.white.opacity(0.55))
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }

    private func statusDot(_ status: DownloadStatus) -> some View {
        let color: Color = {
            switch status {
            case .queued: return .secondary
            case .preparing, .downloading, .converting: return .primary
            case .completed: return .green
            case .failed: return .red
            case .cancelled: return .orange
            }
        }()

        return HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(status.displayName)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(status == .completed || status == .failed || status == .cancelled ? color : .primary)
        }
    }
}
