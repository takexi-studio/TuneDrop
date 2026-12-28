import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    var onWillTerminate: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            for window in NSApp.windows {
                window.titlebarAppearsTransparent = true
                window.titleVisibility = .hidden
                window.styleMask.insert(.fullSizeContentView)
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        onWillTerminate?()
    }
}

@main
struct TuneDropApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var vm = AppViewModel()

    var body: some Scene {
        WindowGroup("TuneDrop") {
            ContentView(vm: vm)
                .onAppear {
                    let viewModel = vm
                    appDelegate.onWillTerminate = { [weak viewModel] in
                        MainActor.assumeIsolated {
                            viewModel?.cancelAllRunningTasks()
                            viewModel?.player.stopAndClose()
                        }
                    }
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1120, height: 720)
        .commands {
            CommandMenu(L10n.t("导航", "Navigate")) {
                Button(L10n.t("下载", "Discover")) { vm.selectedTab = .download }
                    .keyboardShortcut("1", modifiers: .command)
                Button(L10n.t("队列", "Queue")) { vm.selectedTab = .queue }
                    .keyboardShortcut("2", modifiers: .command)
                Button(L10n.t("音乐库", "Library")) { vm.selectedTab = .history }
                    .keyboardShortcut("3", modifiers: .command)
                Button(L10n.t("设置", "Settings")) { vm.selectedTab = .settings }
                    .keyboardShortcut("4", modifiers: .command)

                Divider()

                Button(L10n.t("粘贴链接并解析", "Paste URL or Search")) {
                    vm.selectedTab = .download
                    vm.pasteFromClipboard()
                }
                .keyboardShortcut("v", modifiers: [.command, .shift])

                Button(L10n.t("打开保存目录", "Open Output Folder")) {
                    vm.openOutputFolder()
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])
            }
        }
    }
}
