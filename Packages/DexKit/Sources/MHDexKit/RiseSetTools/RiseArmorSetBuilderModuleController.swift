//
//  RiseArmorSetBuilderModuleController.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// Sidebar entry for Armor Set Builder (`Asb`): provides a launcher to create, open,
/// and reopen `.mhrsset` `NSDocument` windows and manage My Talismans.
public final class RiseArmorSetBuilderModuleController: DexModuleController {
    private let contentViewController = ArmorSetBuilderLauncherViewController()
    public let listState: ListState? = nil

    public var layout: DexModuleLayout {
        .singlePane(content: contentViewController)
    }

    public init() {}
}

private final class ArmorSetBuilderLauncherViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {
    private let recentTable = NSTableView()
    private let recentScroll = NSScrollView()
    private let emptyRecentLabel = NSTextField(labelWithString: String(localized: "No Recent Armor Sets", bundle: .module))
    private var recentURLs: [URL] = []

    override func loadView() {
        view = NSView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        configureUI()
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        reloadRecent()
    }

    private func configureUI() {
        let icon = PixelImageView()
        icon.image = NSImage(named: RiseSetToolsConfiguration.current.builderIconName)
        icon.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = NSTextField(labelWithString: RiseSetToolsConfiguration.current.builderTitle)
        titleLabel.font = .systemFont(ofSize: 18, weight: .semibold)

        let subtitleLabel = NSTextField(wrappingLabelWithString: String(localized: "Build armor sets in dedicated document windows (.\(RiseSetToolsConfiguration.current.documentExtension)) with autosave, Versions, and undo.", bundle: .module))
        subtitleLabel.font = .systemFont(ofSize: 12)
        subtitleLabel.textColor = .secondaryLabelColor
        subtitleLabel.alignment = .center

        let newButton = NSButton(title: String(localized: "New Armor Set…", bundle: .module), target: self, action: #selector(newSetPressed(_:)))
        newButton.bezelStyle = .rounded
        newButton.controlSize = .large
        newButton.keyEquivalent = "\r"

        let openButton = NSButton(title: String(localized: "Open Armor Set…", bundle: .module), target: self, action: #selector(openSetPressed(_:)))
        openButton.bezelStyle = .rounded
        openButton.controlSize = .large

        let talismanButton = NSButton(title: String(localized: "My Talisman…", bundle: .module), target: self, action: #selector(talismanPressed(_:)))
        talismanButton.bezelStyle = .rounded
        talismanButton.controlSize = .regular

        let buttonRow = NSStackView(views: [newButton, openButton])
        buttonRow.orientation = .horizontal
        buttonRow.spacing = 10

        let recentHeader = NSTextField(labelWithString: String(localized: "Recent Armor Sets", bundle: .module))
        recentHeader.font = .systemFont(ofSize: 12, weight: .semibold)
        recentHeader.textColor = .secondaryLabelColor

        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("Recent"))
        col.resizingMask = .autoresizingMask
        recentTable.addTableColumn(col)
        recentTable.headerView = nil
        recentTable.rowHeight = 28
        recentTable.style = .inset
        recentTable.usesAlternatingRowBackgroundColors = true
        recentTable.dataSource = self
        recentTable.delegate = self
        recentTable.target = self
        recentTable.doubleAction = #selector(recentDoubleClicked(_:))
        recentScroll.documentView = recentTable
        recentScroll.hasVerticalScroller = true
        recentScroll.drawsBackground = false

        emptyRecentLabel.font = .systemFont(ofSize: 12)
        emptyRecentLabel.textColor = .tertiaryLabelColor
        emptyRecentLabel.alignment = .center
        emptyRecentLabel.translatesAutoresizingMaskIntoConstraints = false

        let stack = NSStackView(views: [icon, titleLabel, subtitleLabel, buttonRow, talismanButton])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false

        recentHeader.translatesAutoresizingMaskIntoConstraints = false
        recentScroll.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(stack)
        view.addSubview(recentHeader)
        view.addSubview(recentScroll)
        view.addSubview(emptyRecentLabel)

        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 32),
            icon.heightAnchor.constraint(equalToConstant: 32),

            stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 28),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),

            recentHeader.topAnchor.constraint(equalTo: stack.bottomAnchor, constant: 24),
            recentHeader.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),

            recentScroll.topAnchor.constraint(equalTo: recentHeader.bottomAnchor, constant: 6),
            recentScroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            recentScroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            recentScroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            emptyRecentLabel.topAnchor.constraint(equalTo: recentHeader.bottomAnchor, constant: 24),
            emptyRecentLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            emptyRecentLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
        ])
    }

    private func reloadRecent() {
        recentURLs = NSDocumentController.shared.recentDocumentURLs
        recentTable.reloadData()
        let isEmpty = recentURLs.isEmpty
        recentScroll.isHidden = isEmpty
        emptyRecentLabel.isHidden = !isEmpty
    }

    @objc private func newSetPressed(_ sender: Any?) {
        NSDocumentController.shared.newDocument(sender)
    }

    @objc private func openSetPressed(_ sender: Any?) {
        NSDocumentController.shared.openDocument(sender)
    }

    @objc private func talismanPressed(_ sender: Any?) {
        RiseTalismanWindowController.shared.showWindow(sender)
    }

    @objc private func recentDoubleClicked(_ sender: Any?) {
        let row = recentTable.clickedRow
        guard row >= 0 && row < recentURLs.count else { return }
        let url = recentURLs[row]
        NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, error in
            if let error {
                NSApp.presentError(error)
            }
        }
    }

    // MARK: - NSTableView

    func numberOfRows(in tableView: NSTableView) -> Int {
        recentURLs.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let id = NSUserInterfaceItemIdentifier("RecentCell")
        let cell = (tableView.makeView(withIdentifier: id, owner: nil) as? NSTableCellView) ?? {
            let v = NSTableCellView()
            v.identifier = id
            let tf = NSTextField(labelWithString: "")
            tf.lineBreakMode = .byTruncatingMiddle
            tf.translatesAutoresizingMaskIntoConstraints = false
            v.addSubview(tf)
            v.textField = tf
            NSLayoutConstraint.activate([
                tf.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 8),
                tf.trailingAnchor.constraint(equalTo: v.trailingAnchor, constant: -8),
                tf.centerYAnchor.constraint(equalTo: v.centerYAnchor),
            ])
            return v
        }()
        cell.textField?.stringValue = recentURLs[row].lastPathComponent
        cell.textField?.toolTip = recentURLs[row].path
        return cell
    }
}
