//
//  PlaceholderViewControllers.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// The list pane of a module whose screen isn't built yet.
final class ModulePlaceholderViewController: NSViewController {
    private let navigator: Navigator
    private let emptyState = EmptyStateView()

    init(navigator: Navigator) {
        self.navigator = navigator
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        emptyState.message = String(localized: "Not available yet.")
        view = emptyState
    }

    /// Reads the current module, so AppKit runs this again when the window switches modules.
    override func viewWillLayout() {
        super.viewWillLayout()
        emptyState.title = navigator.destination.module.title
    }
}

/// The detail pane while nothing is selected.
final class NoSelectionViewController: NSViewController {
    override func loadView() {
        view = EmptyStateView(title: String(localized: "No Selection"))
    }
}
