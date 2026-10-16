//
//  PlaceholderViewControllers.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// The list pane of a module whose screen isn't built yet.
final class ModulePlaceholderViewController: NSViewController {
    private let module: Module

    init(module: Module) {
        self.module = module
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = EmptyStateView(title: module.title, message: String(localized: "Not available yet."))
    }
}

/// The detail pane while nothing is selected.
final class NoSelectionViewController: NSViewController {
    override func loadView() {
        view = EmptyStateView(title: String(localized: "No Selection"))
    }
}
