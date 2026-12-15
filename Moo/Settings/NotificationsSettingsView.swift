//
//  NotificationsSettingsView.swift
//  Moo
//
//  App-wide choices for how a pane that asks for the user gets noticed. The
//  list in Window → Notifications is not optional; everything else is.
//

import AppKit
import SwiftUI

struct NotificationsSettingsView: View {
    // Defaults must match AttentionDefaults and AttentionAlertSettings.
    @AppStorage(AttentionDefaults.showsBanners) private var showsBanners = true
    @AppStorage(AttentionDefaults.showsStatusItem) private var showsStatusItem = true
    @AppStorage(AttentionDefaults.showsDockBadge) private var showsDockBadge = true
    @AppStorage(AttentionDefaults.dockBounce) private var dockBounce: AttentionDockBounce = .once
    @AppStorage(AttentionDefaults.marksWaiting) private var marksWaiting = true
    @AppStorage(AttentionDefaults.sound) private var sound = AttentionAlertSettings.defaultSound
    @AppStorage(AttentionDefaults.soundVolume) private var volume = 1.0
    @AppStorage(AttentionDefaults.audioTiming) private var audioTiming: AttentionAudioTiming = .always
    @AppStorage(AttentionDefaults.speaksMessage) private var speaksMessage = false
    @AppStorage(AttentionDefaults.notifiesLongCommands) private var notifiesLongCommands =
        AttentionDefaults.defaultNotifiesLongCommands
    @AppStorage(AttentionDefaults.longCommandSeconds) private var longCommandSeconds =
        AttentionDefaults.defaultLongCommandSeconds
    @AppStorage(AttentionDefaults.marksFailedCommands) private var marksFailedCommands =
        AttentionDefaults.defaultMarksFailedCommands

    private var permission = BannerPermission.shared
    private let installedSounds = AttentionAlertSettings.availableSounds()

    var body: some View {
        Form {
            Section {
                Toggle("Show system banners", isOn: $showsBanners)
                    .settingsAnchor(.notifications, "Show system banners")
                if showsBanners, permission.state == .notAsked {
                    HStack {
                        Text("macOS has not been asked yet, so no banners appear.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Turn On Banners…") {
                            permission.explainAndRequest()
                        }
                    }
                }
                if showsBanners, permission.state == .denied {
                    HStack {
                        Text("Banners are turned off for Moo in System Settings.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Open System Settings") { BannerPermission.openNotificationSettings() }
                    }
                }
                Toggle("Show in menu bar", isOn: $showsStatusItem)
                    .settingsAnchor(.notifications, "Show in menu bar")
                Toggle("Show unread count on the Dock icon", isOn: $showsDockBadge)
                    .settingsAnchor(.notifications, "Show unread count on the Dock icon")
                Picker("Bounce the Dock icon", selection: $dockBounce) {
                    ForEach(AttentionDockBounce.allCases) { bounce in
                        Text(bounce.title).tag(bounce)
                    }
                }
                .settingsAnchor(.notifications, "Bounce the Dock icon")
                Toggle("Mark waiting tabs and projects", isOn: $marksWaiting)
                    .settingsAnchor(.notifications, "Mark waiting tabs and projects")
            } header: {
                // The page's introduction sits above the first heading as plain
                // text; a Section of its own would draw it in a box.
                VStack(alignment: .leading, spacing: 14) {
                    Text("""
                        Programs such as Claude Code can tell Moo they are waiting for you.
                        Moo always lists these in Window → Notifications; choose what else happens when one arrives.
                        Nothing fires for the pane you are already looking at.
                        """)
                        .font(.caption)
                        .fontWeight(.regular)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Link("Which macOS permissions Moo asks for, and why", destination: BannerPermission.documentationURL)
                        .font(.caption)
                        .fontWeight(.regular)
                    Text("Visual")
                }
            }

            Section {
                Toggle("Notify when a long command finishes out of sight", isOn: $notifiesLongCommands)
                    .settingsAnchor(.notifications, "Notify when a long command finishes out of sight")
                Stepper(value: $longCommandSeconds, in: 5...3600, step: 5) {
                    Text("Long means at least \(Int(longCommandSeconds)) seconds")
                }
                .disabled(!notifiesLongCommands)
                .settingsAnchor(.notifications, "Long means at least … seconds")
                Toggle("Mark tabs whose last command failed", isOn: $marksFailedCommands)
                    .settingsAnchor(.notifications, "Mark tabs whose last command failed")
            } header: {
                Text("Commands")
            } footer: {
                Text("""
                    Needs Moo's shell integration (zsh, bash, fish or elvish), which reports each command's start and exit status.
                    A long command also counts as waiting for you, so the alerts above apply.
                    """)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Audio") {
                Picker("Sound", selection: $sound) {
                    Text("None").tag(AttentionAlertSettings.noSound)
                    Divider()
                    ForEach(soundChoices, id: \.self) { name in
                        Text(name).tag(name)
                    }
                }
                .settingsAnchor(.notifications, "Sound")
                LabeledContent("Volume") {
                    HStack {
                        Slider(value: $volume, in: 0...1)
                        Button {
                            AttentionAlerts.shared.play(sound, volume: volume)
                        } label: {
                            Image(systemName: "speaker.wave.2")
                        }
                        .buttonStyle(.borderless)
                        .help("Play the sound")
                    }
                }
                .settingsAnchor(.notifications, "Volume")
                .disabled(sound.isEmpty)
                Toggle("Speak the message aloud", isOn: $speaksMessage)
                    .settingsAnchor(.notifications, "Speak the message aloud")
                Picker("Play", selection: $audioTiming) {
                    ForEach(AttentionAudioTiming.allCases) { timing in
                        Text(timing.title).tag(timing)
                    }
                }
                .settingsAnchor(.notifications, "Play")
                .disabled(sound.isEmpty && !speaksMessage)
            }

            HerdrSettingsSection()

            Section {
                HStack {
                    Text("Fires every alert turned on above, without adding to the list.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Send Test Notification") {
                        AttentionCenter.shared.sendTestAlert()
                    }
                }
            }
        }
        .formStyle(.grouped)
        .task { await permission.refresh() }
        .onChange(of: showsBanners) {
            Task { await permission.refresh() }
        }
        .onChange(of: showsDockBadge) {
            AttentionCenter.shared.refreshDockBadge()
        }
        .onChange(of: marksWaiting) {
            ProjectRuntime.shared.invalidate()
        }
        .onChange(of: sound) {
            AttentionAlerts.shared.play(sound, volume: volume)
        }
    }

    /// Keeps a chosen sound in the list even if its file has since gone.
    private var soundChoices: [String] {
        guard !sound.isEmpty, !installedSounds.contains(sound) else { return installedSounds }
        return installedSounds + [sound]
    }
}
