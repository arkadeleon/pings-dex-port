//
//  BowgunAmmoFilterViewController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/21.
//

import AppKit
import DexAppKit

/// The Bowgun Ammo filter popover, laid out as form `k`'s grid: the light and heavy boxes,
/// then a scrolling row per ammo with its Show box and its Load and Special Fire boxes for each
/// level, then Reset.
final class BowgunAmmoFilterViewController: NSViewController {
    private let filters: BowgunAmmoFilters
    /// Whether an ammo's columns are showing, and showing or hiding them.
    private let isShown: (Ammo) -> Bool
    private let setShown: (Ammo, Bool) -> Void

    private var typeButtons: [(button: NSButton, value: Int)] = []
    /// Each ammo row's Load and Special Fire boxes, with the values they stand for.
    private var ammoButtons: [[(button: NSButton, value: Int)]] = []
    private var showButtons: [NSButton] = []

    init(filters: BowgunAmmoFilters, isShown: @escaping (Ammo) -> Bool, setShown: @escaping (Ammo, Bool) -> Void) {
        self.filters = filters
        self.isShown = isShown
        self.setShown = setShown
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let typeRow = NSStackView(views: filters.type.options.map { option in
            let button = NSButton(checkboxWithTitle: option.title, target: self, action: #selector(toggleType(_:)))
            // An image would replace the checkbox, so the icon goes in the title.
            if let image = option.iconName.flatMap(NSImage.pixelArt(named:)) {
                let attachment = NSTextAttachment()
                attachment.image = image
                attachment.bounds = NSRect(x: 0, y: -3, width: image.size.width, height: image.size.height)
                let title = NSMutableAttributedString(attachment: attachment)
                title.append(NSAttributedString(string: " " + option.title, attributes: [.font: button.font ?? .systemFont(ofSize: NSFont.systemFontSize)]))
                button.attributedTitle = title
            }
            typeButtons.append((button, option.value))
            return button
        })
        typeRow.spacing = 16

        let grid = NSGridView()
        grid.columnSpacing = 6
        grid.rowSpacing = 4
        grid.rowAlignment = .firstBaseline
        let level = { (n: Int) in NSTextField(labelWithString: "Lv\(n)") }
        grid.addRow(with: [
            NSGridCell.emptyContentView, NSTextField(labelWithString: String(localized: "Show", table: "Dex")),
            NSTextField(labelWithString: String(localized: "Load", table: "Dex")), NSGridCell.emptyContentView, NSGridCell.emptyContentView,
            NSTextField(labelWithString: String(localized: "SpecialFire", table: "Dex")), NSGridCell.emptyContentView, NSGridCell.emptyContentView,
        ])
        grid.addRow(with: [NSGridCell.emptyContentView, NSGridCell.emptyContentView] + (1...3).map(level) + (1...3).map(level))
        for (index, ammo) in Ammo.all.enumerated() {
            let show = NSButton(checkboxWithTitle: "", target: self, action: #selector(toggleShow(_:)))
            show.tag = index
            show.setAccessibilityLabel(String(localized: "Show", table: "Dex") + " " + ammo.name)
            showButtons.append(show)
            var buttons: [(button: NSButton, value: Int)] = []
            func box(_ value: Int) -> NSView {
                guard ammo.levels.contains((value - 1) % 3 + 1) else { return NSGridCell.emptyContentView }
                let button = NSButton(checkboxWithTitle: "", target: self, action: #selector(toggleAmmo(_:)))
                button.tag = index
                button.setAccessibilityLabel(filters.ammo[index].options.first { $0.value == value }?.title)
                buttons.append((button, value))
                return button
            }
            let label = NSTextField(labelWithString: ammo.name)
            grid.addRow(with: [label, show] + (1...6).map(box))
            ammoButtons.append(buttons)
        }
        grid.column(at: 1).xPlacement = .center
        for column in 2..<8 {
            grid.column(at: column).xPlacement = .center
        }
        grid.column(at: 5).leadingPadding = 10
        grid.column(at: 2).leadingPadding = 10
        grid.mergeCells(inHorizontalRange: NSRange(location: 2, length: 3), verticalRange: NSRange(location: 0, length: 1))
        grid.mergeCells(inHorizontalRange: NSRange(location: 5, length: 3), verticalRange: NSRange(location: 0, length: 1))
        grid.cell(atColumnIndex: 2, rowIndex: 0).xPlacement = .center
        grid.cell(atColumnIndex: 5, rowIndex: 0).xPlacement = .center

        let gridContainer = FlippedView()
        grid.translatesAutoresizingMaskIntoConstraints = false
        gridContainer.addSubview(grid)
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false
        scrollView.automaticallyAdjustsContentInsets = false
        scrollView.contentInsets = NSEdgeInsetsZero
        scrollView.documentView = gridContainer
        gridContainer.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: gridContainer.topAnchor),
            grid.bottomAnchor.constraint(equalTo: gridContainer.bottomAnchor),
            grid.leadingAnchor.constraint(equalTo: gridContainer.leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: gridContainer.trailingAnchor),
            gridContainer.topAnchor.constraint(equalTo: scrollView.contentView.topAnchor),
            gridContainer.leadingAnchor.constraint(equalTo: scrollView.contentView.leadingAnchor),
            scrollView.heightAnchor.constraint(equalToConstant: 420),
            // Room for the grid and a vertical scroller beside it.
            scrollView.widthAnchor.constraint(equalTo: grid.widthAnchor, constant: 20),
        ])

        let reset = NSButton(title: String(localized: "Reset", table: "Dex"), target: self, action: #selector(reset(_:)))
        let stack = NSStackView(views: [typeRow, scrollView, reset])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        let view = NSView()
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -16),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
        ])
        self.view = view
    }

    /// Shows the filters' selections and which ammo is showing. AppKit runs this again when a
    /// selection changes, such as after Reset.
    override func viewWillLayout() {
        super.viewWillLayout()
        for (button, value) in typeButtons {
            button.state = filters.type.selection.contains(value) ? .on : .off
        }
        for (index, group) in filters.ammo.enumerated() {
            for (button, value) in ammoButtons[index] {
                button.state = group.selection.contains(value) ? .on : .off
            }
        }
        for (index, button) in showButtons.enumerated() {
            button.state = isShown(Ammo.all[index]) ? .on : .off
        }
    }

    @objc private func toggleType(_ sender: NSButton) {
        guard let value = typeButtons.first(where: { $0.button === sender })?.value else { return }
        if sender.state == .on {
            filters.type.selection.insert(value)
        } else {
            filters.type.selection.remove(value)
        }
    }

    @objc private func toggleAmmo(_ sender: NSButton) {
        guard let value = ammoButtons[sender.tag].first(where: { $0.button === sender })?.value else { return }
        let group = filters.ammo[sender.tag]
        if sender.state == .on {
            group.selection.insert(value)
        } else {
            group.selection.remove(value)
        }
    }

    @objc private func toggleShow(_ sender: NSButton) {
        setShown(Ammo.all[sender.tag], sender.state == .on)
    }

    @objc private func reset(_ sender: Any?) {
        filters.groups.forEach { $0.reset() }
    }
}
