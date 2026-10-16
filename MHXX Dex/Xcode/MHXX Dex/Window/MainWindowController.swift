//
//  MainWindowController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A main window. Every window and tab has its own controller.
final class MainWindowController: NSWindowController, NSWindowDelegate {
    /// Called when the window closes, so the app delegate can release this controller.
    var onClose: (() -> Void)?

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1100, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )
        window.title = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? ""
        window.contentMinSize = NSSize(width: 720, height: 420)
        window.contentViewController = NSViewController.empty()
        window.center()
        super.init(window: window)
        window.delegate = self
        window.setFrameAutosaveName("MainWindow")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// File ▸ New Tab and the tab bar's + button.
    override func newWindowForTab(_ sender: Any?) {
        guard let window, let delegate = NSApp.delegate as? AppDelegate else { return }
        delegate.openWindow(tabbedWith: window)
    }

    func windowWillClose(_ notification: Notification) {
        onClose?()
    }
}

private extension NSViewController {
    /// A placeholder content controller, until the split view arrives in Phase 3.
    static func empty() -> NSViewController {
        let controller = NSViewController()
        controller.view = NSView(frame: NSRect(x: 0, y: 0, width: 1100, height: 700))
        return controller
    }
}
