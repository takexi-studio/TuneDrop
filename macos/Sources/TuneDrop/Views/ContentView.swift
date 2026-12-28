import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var vm: AppViewModel
    @State private var isDropTargeted = false
    @Namespace private var topNavNS
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            // Full-bleed gallery satin / obsidian studio backdrop + album-artwork ambient light
            AchromaticLiquidBackdrop(
                paletteColors: vm.artworkPalette,
                artworkURLString: vm.activeArtworkURLString,
                isParsing: vm.isParsing
            )

            VStack(spacing: 0) {
                topNavigationBar
                    .padding(.top, 10)
                    .padding(.bottom, 6)

                ZStack {
                    detailContent
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .animation(LiquidMotion.glassSwap, value: vm.selectedTab)

                    // Floating Liquid Glass Toast
                    VStack {
                        if let toast = vm.toastMessage {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(StudioTone.prominentFill(for: colorScheme))
                                    .frame(width: 6, height: 6)
                                Text(toast)
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(.primary)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .liquidGlassSurface(in: Capsule(), style: .regular, interactive: false, specularIntensity: 1.2)
                            .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.14), radius: 14, y: 6)
                            .padding(.top, 8)
                            .transition(.move(edge: .top).combined(with: .opacity).combined(with: .scale(scale: 0.94)))
                            .onTapGesture {
                                withAnimation(LiquidMotion.glassSwap) {
                                    vm.toastMessage = nil
                                }
                            }
                        }
                        Spacer()
                    }
                    .zIndex(20)
                    .animation(LiquidMotion.glassArrive, value: vm.toastMessage)

                    // Floating Liquid Glass Audio Player Dock
                    VStack {
                        Spacer()
                        MiniPlayerBar(vm: vm, player: vm.player)
                    }
                    .zIndex(15)
                    .animation(LiquidMotion.glassLens, value: vm.player.currentTrack?.filePath)
                }
            }
        }
        .overlay {
            if isDropTargeted {
                ZStack {
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .ignoresSafeArea()

                    VStack(spacing: 18) {
                        ZStack {
                            Circle()
                                .strokeBorder(Color.primary.opacity(0.20), lineWidth: 1.5)
                                .frame(width: 148, height: 148)
                            Circle()
                                .fill(Color(white: 0.10))
                                .frame(width: 112, height: 112)
                                .overlay(
                                    Circle()
                                        .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
                                )
                                .overlay(
                                    Circle()
                                        .fill(Color(red: 0.95, green: 0.93, blue: 0.89))
                                        .frame(width: 40, height: 40)
                                )
                                .shadow(color: .black.opacity(0.28), radius: 18, y: 8)
                        }
                        Text(vm.t("放上唱片，即刻落针开转", "Drop URL or Audio Files to Spin"))
                            .font(.system(size: 19, weight: .semibold, design: .rounded))
                    }
                }
                .transition(.opacity.animation(.easeOut(duration: 0.2)))
            }
        }
        .onDrop(of: [.fileURL, .url, .plainText], isTargeted: $isDropTargeted) { providers in
            handleDroppedProviders(providers)
        }
        .onChange(of: vm.selectedTab) { _, _ in
            vm.refreshAmbientPalette()
        }
        .frame(minWidth: 960, minHeight: 640)
    }

    // MARK: - Crisp High-Contrast Top Floating Liquid Glass Navigation

    private var topNavigationBar: some View {
        ZStack {
            HStack(spacing: 3) {
                ForEach(SidebarTab.allCases) { tab in
                    let isSelected = vm.selectedTab == tab
                    Button {
                        withAnimation(LiquidMotion.glassLens) {
                            vm.selectedTab = tab
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: tab.systemImage)
                                .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                            Text(tab.shortTitle)
                                .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))

                            if tab == .queue && vm.activeTaskCount > 0 {
                                Text("\(vm.activeTaskCount)")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 5.5)
                                    .padding(.vertical, 1.5)
                                    .background(
                                        isSelected
                                            ? StudioTone.prominentForeground(for: colorScheme).opacity(0.22)
                                            : StudioTone.prominentFill(for: colorScheme),
                                        in: Capsule()
                                    )
                                    .foregroundStyle(
                                        isSelected
                                            ? StudioTone.prominentForeground(for: colorScheme)
                                            : StudioTone.prominentForeground(for: colorScheme)
                                    )
                            }
                        }
                        .foregroundStyle(
                            isSelected
                                ? StudioTone.prominentForeground(for: colorScheme)
                                : Color.primary.opacity(0.68)
                        )
                        .padding(.horizontal, 15)
                        .frame(height: 32)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(StudioTone.prominentFill(for: colorScheme))
                                .overlay(
                                    Capsule()
                                        .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.35 : 0.18), lineWidth: 0.8)
                                )
                                .matchedGeometryEffect(id: "topNavLens", in: topNavNS)
                                .shadow(color: .black.opacity(colorScheme == .dark ? 0.30 : 0.16), radius: 6, y: 2)
                        }
                    }
                }
            }
            .padding(4)
            .frame(height: 40)
            .liquidGlassSurface(in: Capsule(), style: .regular, interactive: false, specularIntensity: 1.05)
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.25 : 0.08), radius: 14, y: 5)

            HStack {
                Spacer()
                HStack(spacing: 6) {
                    Circle()
                        .fill(vm.environmentInfo.isReady ? Color.green.opacity(0.85) : Color.orange)
                        .frame(width: 6, height: 6)
                    Text("TuneDrop")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                .padding(.trailing, 22)
            }
        }
        .frame(height: 44)
    }

    @ViewBuilder
    private var detailContent: some View {
        switch vm.selectedTab {
        case .download:
            DownloadView(vm: vm, player: vm.player, isDropHovering: isDropTargeted)
        case .queue:
            QueueView(vm: vm, player: vm.player)
        case .history:
            HistoryView(vm: vm, player: vm.player)
        case .settings:
            SettingsView(vm: vm)
        }
    }

    private func handleDroppedProviders(_ providers: [NSItemProvider]) -> Bool {
        var matched = false
        for provider in providers {
            if provider.canLoadObject(ofClass: URL.self) {
                matched = true
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url else { return }
                    Task { @MainActor in
                        if url.isFileURL {
                            await vm.importFileURLs([url], autoPlaySingle: providers.count == 1)
                        } else {
                            vm.loadIntoComposer(url: url.absoluteString)
                        }
                    }
                }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                matched = true
                provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { item, _ in
                    let text: String?
                    if let s = item as? String {
                        text = s
                    } else if let d = item as? Data {
                        text = String(data: d, encoding: .utf8)
                    } else {
                        text = nil
                    }
                    guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                    Task { @MainActor in
                        vm.selectedTab = .download
                        vm.ingestRawLinkInput(text)
                    }
                }
            }
        }
        return matched
    }
}
