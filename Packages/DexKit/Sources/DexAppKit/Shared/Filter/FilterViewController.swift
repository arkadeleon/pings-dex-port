//
//  FilterViewController.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// The filter popover's content: one titled row of checkboxes or a pop-up per group,
/// optional numeric range rows, then Reset.
public final class FilterViewController: NSViewController, NSTextFieldDelegate {
    private let groups: [FilterGroup]
    private let rangeFilters: [RangeFilter]
    private let settings: DexSettings
    /// Each group's controls, with the option value each one stands for.
    private var checkboxes: [[(button: NSButton, value: Int)]] = []
    private var popUps: [NSPopUpButton?] = []
    private var rangeFields: [(min: NSTextField, max: NSTextField)] = []

    private static let checkboxesPerRow = 5

    public init(groups: [FilterGroup], rangeFilters: [RangeFilter] = [], settings: DexSettings? = nil) {
        self.groups = groups
        self.rangeFilters = rangeFilters
        self.settings = settings ?? .shared
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func loadView() {
        var rows: [[NSView]] = []
        for (groupIndex, group) in groups.enumerated() {
            let title: NSView = group.kind == .toggle ? NSGridCell.emptyContentView : NSTextField(labelWithString: group.title + ":")
            var options = group.options
            if group.sortsByName, settings.sortsFilterOptionsByName {
                options.sort { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
            }

            switch group.kind {
            case .toggle:
                let button = NSButton(checkboxWithTitle: group.title, target: self, action: #selector(toggleOption(_:)))
                button.tag = groupIndex
                checkboxes.append(options.prefix(1).map { (button: button, value: $0.value) })
                popUps.append(nil)
                rows.append([title, button])

            case .checkboxes, .allOf:
                let buttons = options.map { option in
                    let button = NSButton(checkboxWithTitle: option.title, target: self, action: #selector(toggleOption(_:)))
                    button.tag = groupIndex
                    // An image would replace the checkbox, so the icon goes in the title.
                    if let image = option.iconName.flatMap(NSImage.pixelArt(named:)) {
                        let attachment = NSTextAttachment()
                        attachment.image = image
                        attachment.bounds = NSRect(x: 0, y: -3, width: image.size.width, height: image.size.height)
                        let title = NSMutableAttributedString(attachment: attachment)
                        if option.isTitleHidden {
                            button.setAccessibilityLabel(option.title)
                            button.toolTip = option.title
                        } else {
                            title.append(NSAttributedString(string: " " + option.title, attributes: [.font: button.font ?? .systemFont(ofSize: NSFont.systemFontSize)]))
                        }
                        button.attributedTitle = title
                    }
                    return (button: button, value: option.value)
                }
                checkboxes.append(buttons)
                popUps.append(nil)

                let columnCount = min(buttons.count, Self.checkboxesPerRow)
                let grid = NSGridView(numberOfColumns: columnCount, rows: 0)
                grid.columnSpacing = 12
                grid.rowSpacing = 6
                for start in stride(from: 0, to: buttons.count, by: columnCount) {
                    let slice = buttons[start..<min(start + columnCount, buttons.count)].map { $0.button as NSView }
                    grid.addRow(with: slice + Array(repeating: NSGridCell.emptyContentView, count: columnCount - slice.count))
                }
                // The popover's grid would stretch a short group to the widest group's width and
                // give the spare width to its first option, pushing the rest apart, so each
                // group keeps its own width.
                grid.widthAnchor.constraint(equalToConstant: grid.fittingSize.width).isActive = true
                rows.append([title, grid])

            case .popUp:
                let popUp = NSPopUpButton()
                popUp.addItem(withTitle: String(localized: "All", bundle: .module))
                popUp.lastItem?.tag = Int.min
                popUp.menu?.addItem(.separator())
                for option in options {
                    popUp.addItem(withTitle: option.title)
                    popUp.lastItem?.tag = option.value
                    popUp.lastItem?.image = option.iconName.flatMap(NSImage.pixelArt(named:))
                }
                popUp.tag = groupIndex
                popUp.target = self
                popUp.action = #selector(choosePopUpOption(_:))
                checkboxes.append([])
                popUps.append(popUp)
                rows.append([title, popUp])
            }
        }

        for (index, filter) in rangeFilters.enumerated() {
            let title = NSTextField(labelWithString: filter.title + ":")
            let minField = makeRangeField(
                placeholder: filter.bounds.map { String($0.lowerBound) } ?? String(localized: "Min", bundle: .module),
                tag: index * 2
            )
            let dash = NSTextField(labelWithString: "–")
            let maxField = makeRangeField(
                placeholder: filter.bounds.map { String($0.upperBound) } ?? String(localized: "Max", bundle: .module),
                tag: index * 2 + 1
            )
            let pair = NSStackView(views: [minField, dash, maxField])
            pair.spacing = 6
            pair.alignment = .firstBaseline
            rangeFields.append((minField, maxField))
            rows.append([title, pair])
        }

        let reset = NSButton(title: String(localized: "Reset", bundle: .module), target: self, action: #selector(reset(_:)))
        rows.append([NSGridCell.emptyContentView, reset])

        let grid = NSGridView(views: rows)
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        grid.columnSpacing = 8
        grid.rowSpacing = 12
        grid.row(at: rows.count - 1).topPadding = 4
        grid.translatesAutoresizingMaskIntoConstraints = false

        let view = NSView()
        view.addSubview(grid)
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: view.topAnchor, constant: 16),
            grid.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -16),
            grid.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            grid.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
        ])
        self.view = view
    }

    private func makeRangeField(placeholder: String, tag: Int) -> NSTextField {
        let field = NSTextField()
        field.placeholderString = placeholder
        field.alignment = .right
        field.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        field.tag = tag
        field.delegate = self
        field.widthAnchor.constraint(equalToConstant: 64).isActive = true
        return field
    }

    /// Shows each group's selection. AppKit runs this again when a selection changes, such as
    /// after Reset.
    public override func viewWillLayout() {
        super.viewWillLayout()
        for (index, group) in groups.enumerated() {
            for (button, value) in checkboxes[index] {
                button.state = group.selection.contains(value) ? .on : .off
            }
            if let popUp = popUps[index] {
                popUp.selectItem(withTag: group.selection.first ?? Int.min)
            }
        }
        for (index, filter) in rangeFilters.enumerated() {
            let fields = rangeFields[index]
            let minText = filter.minValue.map(String.init) ?? ""
            if fields.min.stringValue != minText && fields.min.currentEditor() == nil {
                fields.min.stringValue = minText
            }
            let maxText = filter.maxValue.map(String.init) ?? ""
            if fields.max.stringValue != maxText && fields.max.currentEditor() == nil {
                fields.max.stringValue = maxText
            }
        }
    }

    public func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField else { return }
        let index = field.tag / 2
        guard rangeFilters.indices.contains(index) else { return }
        let text = field.stringValue.trimmingCharacters(in: .whitespaces)
        let parsed = text.isEmpty ? nil : Int(text)
        if field.tag.isMultiple(of: 2) {
            rangeFilters[index].minValue = parsed
        } else {
            rangeFilters[index].maxValue = parsed
        }
    }

    @objc private func toggleOption(_ sender: NSButton) {
        guard let value = checkboxes[sender.tag].first(where: { $0.button === sender })?.value else { return }
        let group = groups[sender.tag]
        if sender.state == .on {
            group.selection.insert(value)
        } else {
            group.selection.remove(value)
        }
    }

    @objc private func choosePopUpOption(_ sender: NSPopUpButton) {
        let tag = sender.selectedTag()
        groups[sender.tag].selection = tag == Int.min ? [] : [tag]
    }

    @objc private func reset(_ sender: Any?) {
        groups.forEach { $0.reset() }
        rangeFilters.forEach { $0.reset() }
    }
}
