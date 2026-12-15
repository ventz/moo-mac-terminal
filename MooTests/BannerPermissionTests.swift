import Foundation
import Testing
import UserNotifications
@testable import Moo

/// Moo explains notifications before macOS asks, and never lets macOS ask
/// unannounced. These pin that, with every system call replaced.
@MainActor
struct BannerPermissionTests {
    /// A permission whose macOS answer and alert choices are scripted.
    private final class Script {
        var status: UNAuthorizationStatus
        var continues = true
        var opensSettings = true
        var explained = 0
        var requested = 0
        var deniedShown = 0
        var settingsOpened = 0
        /// What macOS answers when asked.
        var answer: UNAuthorizationStatus = .authorized

        init(status: UNAuthorizationStatus) { self.status = status }
    }

    private func permission(_ script: Script) -> BannerPermission {
        let permission = BannerPermission()
        permission.readStatus = { script.status }
        permission.requestAuthorization = {
            script.requested += 1
            script.status = script.answer
        }
        permission.confirmExplanation = {
            script.explained += 1
            return script.continues
        }
        permission.confirmOpenSettings = {
            script.deniedShown += 1
            return script.opensSettings
        }
        permission.openSystemSettings = { script.settingsOpened += 1 }
        return permission
    }

    @Test func statusMapsToState() {
        #expect(BannerPermission.state(for: .notDetermined) == .notAsked)
        #expect(BannerPermission.state(for: .denied) == .denied)
        #expect(BannerPermission.state(for: .authorized) == .allowed)
        #expect(BannerPermission.state(for: .provisional) == .allowed)
    }

    /// Posting a banner is what used to trigger the prompt cold.
    @Test func noBannerIsPostedBeforeMacOSHasAsked() {
        #expect(!BannerPermission.mayPost(.notDetermined))
        #expect(!BannerPermission.mayPost(.denied))
        #expect(BannerPermission.mayPost(.authorized))
        #expect(BannerPermission.mayPost(.provisional))
    }

    /// The flow decides from the cached state, so each test reads it first,
    /// as launch, activation and opening Settings do.
    private func ready(_ script: Script) async -> BannerPermission {
        let permission = permission(script)
        await permission.refresh()
        return permission
    }

    @Test func explanationComesBeforeMacOSAsks() async {
        let script = Script(status: .notDetermined)
        var order: [String] = []
        let permission = await ready(script)
        permission.confirmExplanation = { order.append("explain"); return true }
        permission.requestAuthorization = { order.append("ask"); script.status = .authorized }

        let state = await permission.explainAndRequest()?.value

        #expect(order == ["explain", "ask"])
        #expect(state == .allowed)
        #expect(permission.state == .allowed)
    }

    @Test func notNowNeverAsksMacOS() async {
        let script = Script(status: .notDetermined)
        script.continues = false
        let permission = await ready(script)

        #expect(permission.explainAndRequest() == nil)
        #expect(script.explained == 1)
        #expect(script.requested == 0)
        #expect(permission.state == .notAsked)
    }

    @Test func dontAllowInTheSystemPromptReadsAsDenied() async {
        let script = Script(status: .notDetermined)
        script.answer = .denied
        let permission = await ready(script)

        #expect(await permission.explainAndRequest()?.value == .denied)
        #expect(script.requested == 1)
    }

    /// A second click while macOS is asking must not put the explainer on
    /// top of the system prompt (security review, 2026-12-15).
    @Test func aClickWhileMacOSIsAskingDoesNothing() async {
        let script = Script(status: .notDetermined)
        let permission = await ready(script)
        var release: CheckedContinuation<Void, Never>?
        permission.requestAuthorization = {
            script.requested += 1
            await withCheckedContinuation { release = $0 }
            script.status = .authorized
        }

        let first = permission.explainAndRequest()
        #expect(first != nil)
        await Task.yield()
        #expect(permission.explainAndRequest() == nil)
        #expect(script.explained == 1)

        while release == nil { await Task.yield() }
        release?.resume()
        #expect(await first?.value == .allowed)
        #expect(script.requested == 1)
    }

    /// macOS asks only once, so a denial leads to System Settings, never to
    /// a request that would silently do nothing.
    @Test func aDenialOffersSystemSettingsInsteadOfAsking() async {
        let script = Script(status: .denied)
        let permission = await ready(script)

        #expect(permission.explainAndRequest() == nil)
        #expect(script.deniedShown == 1)
        #expect(script.settingsOpened == 1)
        #expect(script.explained == 0)
        #expect(script.requested == 0)

        script.opensSettings = false
        permission.explainAndRequest()
        #expect(script.settingsOpened == 1)
    }

    @Test func alreadyAllowedShowsNothing() async {
        let script = Script(status: .authorized)
        let permission = await ready(script)

        #expect(permission.explainAndRequest() == nil)
        #expect(script.explained == 0)
        #expect(script.deniedShown == 0)
        #expect(script.requested == 0)
    }

    /// Banners from a flooding host must not each start a status read.
    @Test func manyRefreshRequestsCoalesceIntoOneRead() async {
        let script = Script(status: .denied)
        let permission = permission(script)
        var reads = 0
        var release: CheckedContinuation<Void, Never>?
        permission.readStatus = {
            reads += 1
            await withCheckedContinuation { release = $0 }
            return script.status
        }

        for _ in 0..<100 { permission.refreshIfIdle() }
        while release == nil { await Task.yield() }
        #expect(reads == 1)
        release?.resume()
        while permission.state != .denied { await Task.yield() }
        #expect(reads == 1)
    }

    @Test func bellOffersTheCommandOnlyWhenBannersCannotShow() {
        let title = AttentionStatusItem.permissionCommandTitle
        #expect(title(true, .notAsked) == "Turn On Banners…")
        #expect(title(true, .denied) == "Banners Are Off in System Settings…")
        #expect(title(true, .allowed) == nil)
        #expect(title(false, .notAsked) == nil)
        #expect(title(false, .denied) == nil)
    }

    /// The explanation must say what comes next and what works without it.
    @Test func explanationSaysWhatHappensNext() {
        let text = BannerPermission.explanationMessage
        #expect(text.contains("macOS will ask"))
        #expect(text.contains("Allow"))
        #expect(text.contains("work either way"))
    }

    /// Only BannerPermission may ask macOS, and only after explaining. Any
    /// other call site would bring back the unexplained prompt.
    @Test func onlyBannerPermissionAsksMacOS() throws {
        let sources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Moo")
        let enumerator = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        var callers: [String] = []
        var scanned = 0
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            scanned += 1
            let text = try String(contentsOf: url, encoding: .utf8)
            if text.contains(".requestAuthorization(") {
                callers.append(url.lastPathComponent)
            }
        }
        #expect(scanned > 100)
        #expect(callers == ["BannerPermission.swift"])
    }

    /// The doc Settings links to must exist, or the link is a 404.
    @Test func permissionsDocExists() throws {
        let doc = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("docs/PERMISSIONS.md")
        let text = try String(contentsOf: doc, encoding: .utf8)
        #expect(text.contains("Turn On Banners…"))
        #expect(BannerPermission.documentationURL.absoluteString.hasSuffix("docs/PERMISSIONS.md"))
    }
}
