//
//  SettingsWindowController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// The Settings window (⌘,), with one toolbar tab per pane.
final class SettingsWindowController: NSWindowController {
    init(settings: AppSettings) {
        let tabs = NSTabViewController()
        tabs.tabStyle = .toolbar

        let general = NSTabViewItem(viewController: GeneralSettingsViewController(settings: settings))
        general.label = String(localized: "General")
        general.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
        tabs.addTabViewItem(general)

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

/// Game data language and display options.
final class GeneralSettingsViewController: NSViewController {
    private let settings: AppSettings

    private let languagePopUp = NSPopUpButton()
    private let hidesEmptySectionsCheckbox = NSButton(checkboxWithTitle: String(localized: "HideEmptyPanels", table: "Dex"), target: nil, action: nil)
    private let sortsFilterOptionsCheckbox = NSButton(checkboxWithTitle: String(localized: "SortFilterListsAlphabetically", table: "Dex"), target: nil, action: nil)

    init(settings: AppSettings) {
        self.settings = settings
        super.init(nibName: nil, bundle: nil)
        // The tab view controller shows the selected pane's title as the window title.
        title = String(localized: "General")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        for language in GameLanguage.allCases {
            languagePopUp.addItem(withTitle: language.nativeName)
            languagePopUp.lastItem?.tag = language.rawValue
        }
        languagePopUp.target = self
        languagePopUp.action = #selector(selectLanguage(_:))

        let languageNote = NSTextField(wrappingLabelWithString: String(localized: "Used for the names of items, monsters, quests and other game data. The interface follows the system language."))
        languageNote.font = .preferredFont(forTextStyle: .subheadline)
        languageNote.textColor = .secondaryLabelColor
        languageNote.preferredMaxLayoutWidth = 300

        hidesEmptySectionsCheckbox.target = self
        hidesEmptySectionsCheckbox.action = #selector(toggleHidesEmptySections(_:))
        sortsFilterOptionsCheckbox.target = self
        sortsFilterOptionsCheckbox.action = #selector(toggleSortsFilterOptions(_:))

        let grid = NSGridView(views: [
            [NSTextField(labelWithString: String(localized: "Game Data Language:")), languagePopUp],
            [NSGridCell.emptyContentView, languageNote],
            [NSTextField(labelWithString: String(localized: "Display:")), hidesEmptySectionsCheckbox],
            [NSGridCell.emptyContentView, sortsFilterOptionsCheckbox],
        ])
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        grid.columnSpacing = 8
        grid.rowSpacing = 8
        // Space the display options apart from the language and its note.
        grid.row(at: 2).topPadding = 12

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

    /// Shows the current settings. AppKit tracks the settings read here and runs this again when
    /// one changes elsewhere, such as from the View ▸ Game Data Language menu.
    override func viewWillLayout() {
        super.viewWillLayout()
        languagePopUp.selectItem(withTag: settings.gameLanguage.rawValue)
        hidesEmptySectionsCheckbox.state = settings.hidesEmptySections ? .on : .off
        sortsFilterOptionsCheckbox.state = settings.sortsFilterOptionsByName ? .on : .off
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
