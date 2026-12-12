//
//  PlaceholderViewControllers.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// The list pane of a module whose screen isn't built yet.
public final class ModulePlaceholderViewController: NSViewController {
    private let moduleTitle: String

    public init(title: String) {
        moduleTitle = title
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func loadView() {
        view = EmptyStateView(title: moduleTitle, message: String(localized: "Not available yet.", bundle: .module))
    }
}

/// The detail pane while nothing is selected.
public final class NoSelectionViewController: NSViewController {
    public init() {
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func loadView() {
        view = EmptyStateView(title: String(localized: "No Selection", bundle: .module))
    }
}
