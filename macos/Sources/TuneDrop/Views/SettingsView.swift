import SwiftUI

struct SettingsView: View {
    @ObservedObject var vm: AppViewModel
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(vm.t("设置与环境", "Settings"))
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .tracking(-0.4)
                    Text(vm.t("界面语言、默认导出参数、系统代理与内置核心组件", "Language, export defaults, network proxy & built-in audio engine"))
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }

                languageCard
                generalDefaultsCard
                proxyCard
                toolsDiagnosticsCard
            }
            .padding(.horizontal, 28)
            .padding(.top, 12)
            .padding(.bottom, vm.player.currentTrack != nil ? 112 : 28)
            .frame(maxWidth: .infinity)
        }
        .scrollContentBackground(.hidden)
    }

    private var languageCard: some View {
        LiquidGlassCard {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(vm.t("界面语言 / Language", "Language / 界面语言"))
                        .font(.system(size: 14, weight: .semibold))
                    Text(vm.t("默认跟随系统语言自动切换，手动切换即时生效无需重启", "Auto-matches system language by default · Switches instantly without restart"))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                LiquidGlassTabs(
                    options: AppLanguage.allCases,
                    selection: $vm.settings.language,
                    height: 34
                ) { lang, isSelected in
                    Text(lang.displayName)
                        .font(.system(size: 12, weight: isSelected ? .bold : .medium, design: .rounded))
                        .foregroundStyle(isSelected ? StudioTone.prominentForeground(for: colorScheme) : .secondary)
                }
                .frame(width: 246)
            }
        }
    }

    private var generalDefaultsCard: some View {
        LiquidGlassCard {
            VStack(alignment: .leading, spacing: 14) {
                Text(vm.t("默认下载偏好", "Export Defaults"))
                    .font(.system(size: 14, weight: .semibold))

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.t("默认保存目录", "Default Output Folder"))
                            .font(.system(size: 12.5, weight: .medium))
                        Text(vm.settings.outputDirectoryPath)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer()
                    LiquidGlassButton(size: .sm, style: .clear) {
                        vm.chooseOutputFolder(updateDefault: true)
                    } label: {
                        Text(vm.t("更改目录", "Change Folder"))
                    }
                }

                Divider().opacity(0.35)

                HStack(spacing: 24) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(vm.t("默认格式", "Default Format"))
                            .font(.system(size: 12, weight: .medium))
                        Picker("", selection: $vm.settings.defaultFormat) {
                            ForEach(MediaFormat.allCases) { fmt in
                                Text(fmt.displayName).tag(fmt)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 156)
                        .onChange(of: vm.settings.defaultFormat) { _, newValue in
                            vm.selectedFormat = newValue
                        }
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        Text(vm.t("默认音频音质", "Audio Quality"))
                            .font(.system(size: 12, weight: .medium))
                        Picker("", selection: $vm.settings.defaultAudioQuality) {
                            ForEach(AudioQuality.allCases) { q in
                                Text(q.displayName).tag(q)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 156)
                        .onChange(of: vm.settings.defaultAudioQuality) { _, newValue in
                            vm.selectedAudioQuality = newValue
                        }
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        Text(vm.t("并发下载数：\(vm.settings.maxConcurrentDownloads)", "Concurrent: \(vm.settings.maxConcurrentDownloads)"))
                            .font(.system(size: 12, weight: .medium))
                        Stepper("", value: $vm.settings.maxConcurrentDownloads, in: 1...4)
                            .labelsHidden()
                            .onChange(of: vm.settings.maxConcurrentDownloads) { _, _ in
                                vm.scheduleQueuedTasks()
                            }
                    }
                }

                HStack(spacing: 24) {
                    Toggle(vm.t("写入歌曲元数据", "Embed Metadata"), isOn: $vm.settings.embedMetadata)
                        .font(.system(size: 12.5))
                        .toggleStyle(LiquidGlassToggleStyle())
                        .frame(maxWidth: 185)
                        .onChange(of: vm.settings.embedMetadata) { _, newValue in
                            vm.embedMetadata = newValue
                        }

                    Toggle(vm.t("嵌入高清封面", "Embed Artwork"), isOn: $vm.settings.embedThumbnail)
                        .font(.system(size: 12.5))
                        .toggleStyle(LiquidGlassToggleStyle())
                        .frame(maxWidth: 185)
                        .onChange(of: vm.settings.embedThumbnail) { _, newValue in
                            vm.embedThumbnail = newValue
                        }

                    Toggle(vm.t("同步导出 .lrc 歌词", "Save .lrc Lyrics"), isOn: $vm.settings.saveLyricsFile)
                        .font(.system(size: 12.5))
                        .toggleStyle(LiquidGlassToggleStyle())
                        .frame(maxWidth: 205)
                        .onChange(of: vm.settings.saveLyricsFile) { _, newValue in
                            vm.saveLyricsFile = newValue
                        }

                    Spacer()
                }

                Divider().opacity(0.35)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.t("浏览器登录态（Cookies 防风控）", "Browser Cookies (Auth & Anti-Bot)"))
                            .font(.system(size: 12.5, weight: .medium))
                        Text(vm.t("遇到平台登录校验或高清音质受限时，选择你已登录该网站的浏览器即可解锁", "Select a signed-in browser if a site asks for bot verification or login"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Picker("", selection: $vm.settings.cookieBrowser) {
                        ForEach(CookieBrowser.allCases) { b in
                            Text(b.displayName).tag(b)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 170)
                }
            }
        }
    }

    private var proxyCard: some View {
        LiquidGlassCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(vm.t("网络与系统代理", "Network & Proxy"))
                        .font(.system(size: 14, weight: .semibold))
                    Spacer()
                    LiquidGlassButton(size: .sm, style: .clear) {
                        vm.refreshSystemProxy()
                    } label: {
                        Label(vm.t("刷新检测", "Refresh"), systemImage: "arrow.clockwise")
                    }
                }

                HStack(spacing: 10) {
                    Circle()
                        .fill(vm.systemProxySnapshot.preferredURL != nil ? Color.green : Color.secondary.opacity(0.5))
                        .frame(width: 7, height: 7)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.t("当前 macOS 系统代理", "Detected macOS System Proxy"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        Text(vm.systemProxySnapshot.summary)
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    }
                    Spacer()
                }
                .padding(11)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.035))
                )

                VStack(alignment: .leading, spacing: 6) {
                    ForEach(ProxyMode.allCases) { mode in
                        let selected = vm.settings.proxyMode == mode
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(selected ? .primary : .tertiary)
                                .padding(.top, 1)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(mode.displayName)
                                    .font(.system(size: 12.5, weight: selected ? .semibold : .medium))
                                Text(mode.descriptionText)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(selected ? Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05) : Color.clear)
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            withAnimation(LiquidMotion.glassSwap) {
                                vm.settings.proxyMode = mode
                            }
                        }
                    }
                }

                if vm.settings.proxyMode == .manual {
                    HStack(spacing: 10) {
                        Text(vm.t("代理地址", "Proxy URL"))
                            .font(.system(size: 12.5, weight: .medium))
                        TextField("http://127.0.0.1:7890", text: $vm.settings.manualProxyURL)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5, design: .monospaced))
                            .padding(.horizontal, 12)
                            .frame(height: 36)
                            .background(
                                Capsule()
                                    .fill(colorScheme == .dark ? Color.black.opacity(0.24) : Color.white.opacity(0.75))
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.7), lineWidth: 0.9)
                            )
                    }
                }
            }
        }
    }

    private var toolsDiagnosticsCard: some View {
        LiquidGlassCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    Text(vm.t("核心组件诊断", "Built-In Core Engine"))
                        .font(.system(size: 14, weight: .semibold))
                    Spacer()

                    LiquidGlassButton(size: .sm, style: .clear, isDisabled: vm.isCheckingEnvironment) {
                        Task { await vm.refreshEnvironment() }
                    } label: {
                        HStack(spacing: 4) {
                            if vm.isCheckingEnvironment {
                                ProgressView().controlSize(.mini)
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                            Text(vm.t("重新检测", "Recheck"))
                        }
                    }

                    LiquidGlassButton(size: .sm, style: .prominent, isDisabled: vm.isUpgradingYtDlp) {
                        Task { await vm.upgradeYtDlp() }
                    } label: {
                        HStack(spacing: 4) {
                            if vm.isUpgradingYtDlp {
                                ProgressView().controlSize(.mini)
                            } else {
                                Image(systemName: "arrow.up.circle")
                            }
                            Text(vm.isUpgradingYtDlp ? vm.t("在线更新中…", "Updating…") : vm.t("一键更新引擎", "Update Engine"))
                        }
                    }
                    .help(vm.t("在线拉取最新版通用架构 yt-dlp，平台改版时点此即可自救", "Download the latest Universal2 yt-dlp engine online without reinstalling"))
                }

                VStack(spacing: 8) {
                    toolRow(vm.environmentInfo.ytDlp, role: vm.t("核心搜歌与下载引擎（内置免配置）", "Core media & search engine (built-in)"), required: true)
                    toolRow(vm.environmentInfo.ffmpeg, role: vm.t("音频转码、淡入淡出、铃声与封装（内置免配置）", "Audio conversion, fade, ringtone & muxing (built-in)"), required: true)
                    toolRow(vm.environmentInfo.ffprobe, role: vm.t("音频时长与媒体信息校验（内置）", "Audio duration & metadata probe (built-in)"), required: false)
                }

                if !vm.upgradeLog.isEmpty {
                    ScrollView {
                        Text(vm.upgradeLog)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .frame(maxHeight: 120)
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(colorScheme == .dark ? Color.black.opacity(0.28) : Color.white.opacity(0.55))
                    )
                }
            }
        }
    }

    private func toolRow(_ tool: ToolStatus, role: String, required: Bool) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(tool.isAvailable ? Color.green : (required ? Color.red : Color.secondary.opacity(0.5)))
                .frame(width: 7, height: 7)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(tool.name)
                        .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                    if tool.bundled {
                        LiquidGlassBadge(text: vm.t("已内置", "Bundled"))
                    }
                    if let ver = tool.version {
                        LiquidGlassBadge(text: ver)
                    }
                }
                Text(tool.path ?? role)
                    .font(.system(size: 11, design: tool.path != nil ? .monospaced : .default))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            Text(tool.isAvailable ? vm.t("就绪", "Ready") : vm.t("未安装", "Missing"))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(tool.isAvailable ? Color.secondary : (required ? Color.red : Color.secondary.opacity(0.65)))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(colorScheme == .dark ? Color.white.opacity(0.04) : Color.black.opacity(0.03))
        )
    }
}
