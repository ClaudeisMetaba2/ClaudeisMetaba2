import SwiftUI

enum WelcomeStage: Equatable {
    case moveToApplications
    case ready
    case finished(ClaudeLink)
    case alreadyRunning
    case failed(String)
}

final class WelcomeModel: ObservableObject {
    @Published var stage: WelcomeStage
    var setUp: () -> Void = {}
    var close: () -> Void = {}
    init(stage: WelcomeStage) { self.stage = stage }
}

struct WelcomeView: View {
    @ObservedObject var model: WelcomeModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 16) {
                Image(systemName: "cup.and.saucer.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(Color(red: 0.98, green: 0.93, blue: 0.84))
                    .frame(width: 64, height: 64)
                    .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Color(red: 0.13, green: 0.14, blue: 0.21)))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(AppInfo.name).font(.title2.bold())
                    Text("Keeps your MacBook awake with the lid closed while Claude works.")
                        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            Divider()
            content
            Spacer(minLength: 0)
            HStack { Spacer(); buttons }
        }
        .padding(24)
        .frame(width: 480, height: 392)
    }

    @ViewBuilder private var content: some View {
        switch model.stage {
        case .moveToApplications:
            heading("Move the app first")
            Text("Drag \(AppInfo.name) into your Applications folder, then open it from there.")
        case .ready:
            heading("Setting up will:")
            VStack(alignment: .leading, spacing: 10) {
                point("key", "Ask for your Mac password once, so the app can turn lid sleep on and off")
                point("text.badge.plus", "Add a few lines to Claude Code's settings, so the app knows when Claude is working")
                point("power", "Open the app when you log in")
            }
            note("To undo all of this, choose Remove \(AppInfo.name) from the app's menu.")
        case .finished(let link):
            heading("You're all set")
            VStack(alignment: .leading, spacing: 10) {
                point("moon.zzz", "Click the moon icon at the top right of your screen")
                point("checkmark", link == .connected ? "Choose While Claude works" : "Choose Always on to try it")
                point("laptopcomputer", "Close the lid and go")
            }
            switch link {
            case .connected: note("Don't leave Claude working inside a closed bag. The Mac can get hot.")
            case .notInstalled: note("Claude Code isn't on this Mac yet. After you install it, choose While Claude works.")
            case .hooksOff: note("Hooks are turned off in Claude Code's settings, so only Always on works for now. See Help in the app's menu.")
            case .disconnected, .unreadable: note("Claude Code's settings file couldn't be changed, so only Always on works for now. See Help in the app's menu.")
            }
        case .alreadyRunning:
            heading("The app is already running")
            Text("Look for the cup or moon icon at the top right of your screen.")
            note("Can't see it? Your menu bar may be full. Quit an app or two that have icons there, and it will appear.")
        case .failed(let message):
            heading("Setup didn't finish")
            Text(message).fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var buttons: some View {
        switch model.stage {
        case .ready:
            Button("Not now") { model.close() }.keyboardShortcut(.cancelAction)
            Button("Set up") { model.setUp() }.keyboardShortcut(.defaultAction)
        case .failed:
            Button("Close") { model.close() }.keyboardShortcut(.cancelAction)
            Button("Try again") { model.setUp() }.keyboardShortcut(.defaultAction)
        case .moveToApplications, .alreadyRunning:
            Button("OK") { model.close() }.keyboardShortcut(.defaultAction)
        case .finished:
            Button("Done") { model.close() }.keyboardShortcut(.defaultAction)
        }
    }

    private func heading(_ text: String) -> some View { Text(text).font(.headline) }
    private func note(_ text: String) -> some View {
        Text(text).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
    private func point(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).frame(width: 20).foregroundStyle(.secondary).accessibilityHidden(true)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}
