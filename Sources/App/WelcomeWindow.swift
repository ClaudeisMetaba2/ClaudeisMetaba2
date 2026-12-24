import AppKit
import SwiftUI

/// The window people see when they first open the app, or when setup needs repairing.
final class WelcomeWindow: NSObject, NSWindowDelegate {
    private let setup: Setup
    private let model: WelcomeModel
    private let onFinish: () -> Void
    private var window: NSWindow?

    init(setup: Setup, stage: WelcomeStage, onFinish: @escaping () -> Void) {
        self.setup = setup
        self.model = WelcomeModel(stage: stage)
        self.onFinish = onFinish
    }

    func show() {
        model.setUp = { [weak self] in self?.setUp() }
        model.close = { [weak self] in self?.window?.close() }
        let window = NSWindow(contentViewController: NSHostingController(rootView: WelcomeView(model: model)))
        window.title = AppInfo.name
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.window = window
    }

    func windowWillClose(_ notification: Notification) { onFinish() }

    private func setUp() {
        do {
            let connected = try setup.install()
            guard setup.start() else { model.stage = .failed("The app couldn't be started. Restart your Mac and try again."); return }
            model.stage = .finished(claudeInstalled: setup.claudeInstalled, claudeConnected: connected)
        } catch Setup.Problem.cancelled {
            model.stage = .ready
        } catch Setup.Problem.permissionRefused(let reason) {
            model.stage = .failed("The permission wasn't given, so nothing was changed.\n\n\(reason)")
        } catch Setup.Problem.failed(let reason) {
            model.stage = .failed(reason)
        } catch {
            model.stage = .failed(error.localizedDescription)
        }
        NSApp.activate(ignoringOtherApps: true)
    }
}
