//
//  DexSettingsWindowController.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// One labeled row in the General settings pane, with an optional secondary footnote below it.
@MainActor
public struct DexSettingsRow {
    public let label: String?
    public let control: NSView
    public let footnote: String?

    public init(label: String? = nil, control: NSView, footnote: String? = nil) {
        self.label = label
        self.control = control
        self.footnote = footnote
    }
}

/// The Settings window (⌘,), with one toolbar tab per pane.
public final class DexSettingsWindowController: NSWindowController {
    public init(
        settings: DexSettings,
        showsDisplaySettings: Bool = true,
        additionalGeneralRows: [DexSettingsRow] = [],
        additionalTabs: [NSTabViewItem] = []
    ) {
        let tabs = NSTabViewController()
        tabs.tabStyle = .toolbar

        let general = NSTabViewItem(
            viewController: GeneralSettingsViewController(
                settings: settings,
                showsDisplaySettings: showsDisplaySettings,
                additionalRows: additionalGeneralRows
            )
        )
        general.label = String(localized: "General", bundle: .module)
        general.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
        tabs.addTabViewItem(general)

        for tab in additionalTabs {
            tabs.addTabViewItem(tab)
        }

        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        super.init(window: window)
        window.center()
        window.setFrameAutosaveName("Settings")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// Game data language and optional display options.
public final class GeneralSettingsViewController: NSViewController {
    private let settings: DexSettings
    private let showsDisplaySettings: Bool
    private let additionalRows: [DexSettingsRow]

    private let languagePopUp = NSPopUpButton()
    private let hidesEmptySectionsCheckbox = NSButton(checkboxWithTitle: String(localized: "Hide Empty Panels", bundle: .module), target: nil, action: nil)
    private let sortsFilterOptionsCheckbox = NSButton(checkboxWithTitle: String(localized: "Sort Filter Lists Alphabetically", bundle: .module), target: nil, action: nil)

    public init(
        settings: DexSettings,
        showsDisplaySettings: Bool = true,
        additionalRows: [DexSettingsRow] = []
    ) {
        self.settings = settings
        self.showsDisplaySettings = showsDisplaySettings
        self.additionalRows = additionalRows
        super.init(nibName: nil, bundle: nil)
        // The tab view controller shows the selected pane's title as the window title.
        title = String(localized: "General", bundle: .module)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func loadView() {
        for language in GameLanguage.allCases {
            languagePopUp.addItem(withTitle: language.nativeName)
            languagePopUp.lastItem?.tag = language.rawValue
        }
        languagePopUp.target = self
        languagePopUp.action = #selector(selectLanguage(_:))

        let languageNote = makeFootnoteLabel(
            String(localized: "Used for the names of in-game data. The interface follows the system language.", bundle: .module)
        )

        var rows: [[NSView]] = [
            [NSTextField(labelWithString: String(localized: "Game Data Language:", bundle: .module)), languagePopUp],
            [NSGridCell.emptyContentView, languageNote],
        ]

        let displayStartRow = rows.count
        if showsDisplaySettings {
            hidesEmptySectionsCheckbox.target = self
            hidesEmptySectionsCheckbox.action = #selector(toggleHidesEmptySections(_:))
            sortsFilterOptionsCheckbox.target = self
            sortsFilterOptionsCheckbox.action = #selector(toggleSortsFilterOptions(_:))
            rows.append([NSTextField(labelWithString: String(localized: "Display:", bundle: .module)), hidesEmptySectionsCheckbox])
            rows.append([NSGridCell.emptyContentView, sortsFilterOptionsCheckbox])
        }

        let extraStartRow = rows.count
        for row in additionalRows {
            let labelView: NSView = row.label.map { NSTextField(labelWithString: $0) } ?? NSGridCell.emptyContentView
            rows.append([labelView, row.control])
            if let footnote = row.footnote {
                rows.append([NSGridCell.emptyContentView, makeFootnoteLabel(footnote)])
            }
        }

        let grid = NSGridView(views: rows)
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        grid.columnSpacing = 8
        grid.rowSpacing = 8
        if showsDisplaySettings {
            grid.row(at: displayStartRow).topPadding = 12
        }
        if !additionalRows.isEmpty {
            grid.row(at: extraStartRow).topPadding = 12
        }

        grid.translatesAutoresizingMaskIntoConstraints = false
        let view = NSView()
        view.addSubview(grid)
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: view.topAnchor, constant: 20),
            grid.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -20),
            grid.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            grid.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
        ])
        // The tab view controller sizes the window to the pane, so start at the content's size.
        view.frame.size = view.fittingSize
        preferredContentSize = view.frame.size
        self.view = view
    }

    private func makeFootnoteLabel(_ text: String) -> NSTextField {
        let label = NSTextField(wrappingLabelWithString: text)
        label.font = .preferredFont(forTextStyle: .subheadline)
        label.textColor = .secondaryLabelColor
        label.preferredMaxLayoutWidth = 300
        return label
    }

    /// Shows the current settings. AppKit tracks the settings read here and runs this again when
    /// one changes elsewhere, such as from the View ▸ Game Data Language menu.
    public override func viewWillLayout() {
        super.viewWillLayout()
        languagePopUp.selectItem(withTag: settings.gameLanguage.rawValue)
        if showsDisplaySettings {
            hidesEmptySectionsCheckbox.state = settings.hidesEmptySections ? .on : .off
            sortsFilterOptionsCheckbox.state = settings.sortsFilterOptionsByName ? .on : .off
        }
    }

    @objc private func selectLanguage(_ sender: NSPopUpButton) {
        if let language = GameLanguage(rawValue: sender.selectedTag()) {
            settings.gameLanguage = language
        }
    }

    @objc private func toggleHidesEmptySections(_ sender: NSButton) {
        settings.hidesEmptySections = sender.state == .on
    }

    @objc private func toggleSortsFilterOptions(_ sender: NSButton) {
        settings.sortsFilterOptionsByName = sender.state == .on
    }
}
