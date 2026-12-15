//
//  BannerPermission.swift
//  Moo
//
//  Notifications are the one macOS permission Moo asks for itself, so Moo
//  explains it before macOS asks: what banners are for, what the system
//  prompt will look like, and what still works without them. The prompt is
//  never shown cold. Until the user chooses "Turn On Banners…" (Settings →
//  Notifications, or the menu bar bell), banners are simply not posted; the
//  list, sound, Dock badge and bounce work regardless.
//
//  Accessibility and Screen Recording are not asked for here or anywhere:
//  Moo never needs them. macOS names Moo when a program running inside it
//  asks, which docs/PERMISSIONS.md explains.
//

import AppKit
import Observation
import UserNotifications

@Observable
final class BannerPermission {
    static let shared = BannerPermission()

    nonisolated enum State: Equatable, Sendable {
        /// macOS has not asked yet. Moo posts no banner until it has.
        case notAsked
        case allowed
        case denied
    }

    /// Where docs/PERMISSIONS.md lives on GitHub; Settings links to it.
    static let documentationURL =
        URL(string: "https://github.com/ventz/moo-mac-terminal/blob/main/docs/PERMISSIONS.md")!

    /// What Moo says before macOS asks. Kept here so tests can read it.
    static let explanationTitle = "Moo is about to ask to show notifications"
    static let explanationMessage = """
        When a program in one of your tabs, such as Claude Code, says it is waiting for you, Moo can show a macOS banner, even while you are in another app.

        Next, macOS will ask whether Moo may send notifications. Choose Allow to get banners.

        Moo's list in the menu bar and Window → Notifications, its sound and the Dock badge work either way. You can change this later in System Settings → Notifications → Moo.
        """
    static let deniedTitle = "Banners are turned off for Moo"
    static let deniedMessage = """
        macOS asks only once. To get banners, open System Settings → Notifications → Moo and turn on Allow Notifications.
        """

    /// Last known answer; `refresh()` updates it. Starts as `.allowed` so a
    /// menu built before the first refresh never offers to ask again.
    private(set) var state: State = .allowed

    /// Replaceable for tests: reads macOS's answer, and asks.
    @ObservationIgnored var readStatus: () async -> UNAuthorizationStatus = {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }
    @ObservationIgnored var requestAuthorization: () async -> Void = {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }
    /// Shows the explanation; true means the user chose Continue.
    @ObservationIgnored var confirmExplanation: @MainActor () -> Bool = { BannerPermission.runExplanationAlert() }
    @ObservationIgnored var confirmOpenSettings: @MainActor () -> Bool = { BannerPermission.runDeniedAlert() }
    @ObservationIgnored var openSystemSettings: @MainActor () -> Void = { BannerPermission.openNotificationSettings() }

    @ObservationIgnored private var activationObserver: NSObjectProtocol?

    /// Keeps `state` current: at launch and whenever Moo comes forward,
    /// since the answer can change in System Settings while Moo runs.
    func startTracking() {
        guard activationObserver == nil else { return }
        activationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in await BannerPermission.shared.refresh() }
        }
        Task { await refresh() }
    }

    @discardableResult
    func refresh() async -> State {
        let current = Self.state(for: await readStatus())
        state = current
        return current
    }

    /// One re-read at a time, however many banners ask for it.
    func refreshIfIdle() {
        guard pendingRefresh == nil else { return }
        pendingRefresh = Task {
            await refresh()
            pendingRefresh = nil
        }
    }

    @ObservationIgnored private var pendingRefresh: Task<Void, Never>?

    nonisolated static func state(for status: UNAuthorizationStatus) -> State {
        switch status {
        case .notDetermined: return .notAsked
        case .denied: return .denied
        case .authorized, .provisional: return .allowed
        @unknown default: return .notAsked
        }
    }

    /// Whether a banner may be posted now. Never true before macOS has
    /// asked: posting is what used to trigger the prompt unexplained. Only
    /// a known yes counts; a status a later macOS adds does not.
    nonisolated static func mayPost(_ status: UNAuthorizationStatus) -> Bool {
        switch status {
        case .authorized, .provisional: return true
        default: return false
        }
    }

    /// "Turn On Banners…": explain, then let macOS ask. If macOS already
    /// has an answer, it will not ask again, so a denial leads to System
    /// Settings instead.
    ///
    /// Synchronous on purpose, and called straight from the click: the
    /// alerts use `runModal`, and a modal run inside a main-actor `Task`
    /// holds the serial main queue, so every pane would stop drawing and
    /// reading output until the alert closed. Decides from the cached
    /// `state` (refreshed at launch, on activation and when Settings opens).
    ///
    /// Returns the pending request when macOS is asking, else nil. A click
    /// while one is pending does nothing, so the explainer never lands on
    /// top of the macOS prompt.
    @discardableResult
    func explainAndRequest() -> Task<State, Never>? {
        guard pendingRequest == nil else { return nil }
        switch state {
        case .allowed:
            return nil
        case .denied:
            if confirmOpenSettings() { openSystemSettings() }
            return nil
        case .notAsked:
            guard confirmExplanation() else { return nil }
            let request = Task { () -> State in
                await requestAuthorization()
                let answer = await refresh()
                pendingRequest = nil
                return answer
            }
            pendingRequest = request
            return request
        }
    }

    @ObservationIgnored private var pendingRequest: Task<State, Never>?

    // MARK: Alerts

    private static func runExplanationAlert() -> Bool {
        NSApp.activate()
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = explanationTitle
        alert.informativeText = explanationMessage
        alert.addButton(withTitle: "Continue")
        alert.addButton(withTitle: "Not Now")
        return alert.runModal() == .alertFirstButtonReturn
    }

    private static func runDeniedAlert() -> Bool {
        NSApp.activate()
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = deniedTitle
        alert.informativeText = deniedMessage
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }

    static func openNotificationSettings() {
        let bundleID = Bundle.main.bundleIdentifier ?? ""
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(bundleID)"
        ) else { return }
        NSWorkspace.shared.open(url)
    }
}
