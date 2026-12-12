//
//  DexSidebarViewController.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// The source list of modules, grouped into titled sections.
public final class DexSidebarViewController: NSViewController, NSOutlineViewDataSource, NSOutlineViewDelegate {
    /// Called when the user presses Return or Right Arrow on a module row to move focus to the list.
    public var onFocusList: (() -> Void)?

    private let navigator: DexNavigator
    private let outlineView = SidebarOutlineView()
    private var navigationTask: Task<Void, Never>?

    /// Outline items must keep their identity between calls, so sections and modules are
    /// wrapped in objects created once.
    private nonisolated final class SectionItem {
        let section: DexSidebarSection
        let modules: [ModuleItem]

        init(_ section: DexSidebarSection) {
            self.section = section
            modules = section.modules.map(ModuleItem.init)
        }
    }

    private nonisolated final class ModuleItem {
        let descriptor: DexModuleDescriptor

        init(_ descriptor: DexModuleDescriptor) {
            self.descriptor = descriptor
        }
    }

    private let sections: [SectionItem]

    public init(sections: [DexSidebarSection], navigator: DexNavigator) {
        self.sections = sections.map(SectionItem.init)
        self.navigator = navigator
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func loadView() {
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("Module"))
        outlineView.addTableColumn(column)
        outlineView.outlineTableColumn = column
        outlineView.headerView = nil
        outlineView.style = .sourceList
        outlineView.floatsGroupRows = false
        outlineView.dataSource = self
        outlineView.delegate = self
        outlineView.onFocusList = { [weak self] in self?.onFocusList?() }
        outlineView.setAccessibilityLabel(String(localized: "Modules", bundle: .module))

        let scrollView = SwipeScrollView()
        scrollView.documentView = outlineView
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false
        view = scrollView
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        outlineView.reloadData()
        for section in sections {
            outlineView.expandItem(section)
        }
    }

    public override func viewWillAppear() {
        super.viewWillAppear()
        navigationTask = observeChanges({ [navigator] in navigator.destination.moduleID }) { [weak self] moduleID in
            self?.select(moduleID)
        }
    }

    public override func viewDidDisappear() {
        super.viewDidDisappear()
        navigationTask?.cancel()
        navigationTask = nil
    }

    /// Moves keyboard focus to the sidebar outline view.
    public func focus() {
        view.window?.makeFirstResponder(outlineView)
    }

    private func select(_ moduleID: DexModuleID) {
        guard let section = sections.first(where: { $0.modules.contains(where: { $0.descriptor.id == moduleID }) }),
              let item = section.modules.first(where: { $0.descriptor.id == moduleID }) else { return }
        outlineView.expandItem(section)
        let row = outlineView.row(forItem: item)
        guard row >= 0, outlineView.selectedRow != row else { return }
        outlineView.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        outlineView.scrollRowToVisible(row)
    }

    // MARK: NSOutlineViewDataSource

    public func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        switch item {
        case nil: sections.count
        case let section as SectionItem: section.modules.count
        default: 0
        }
    }

    public func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        switch item {
        case let section as SectionItem: section.modules[index]
        default: sections[index]
        }
    }

    public func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
        item is SectionItem
    }

    // MARK: NSOutlineViewDelegate

    public func outlineView(_ outlineView: NSOutlineView, isGroupItem item: Any) -> Bool {
        item is SectionItem
    }

    public func outlineView(_ outlineView: NSOutlineView, shouldSelectItem item: Any) -> Bool {
        item is ModuleItem
    }

    public func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
        switch item {
        case let section as SectionItem:
            let cell = outlineView.makeView(withIdentifier: Self.headerCell, owner: self) as? NSTableCellView ?? makeHeaderCell()
            cell.textField?.stringValue = section.section.title
            return cell
        case let module as ModuleItem:
            let cell = outlineView.makeView(withIdentifier: Self.moduleCell, owner: self) as? NSTableCellView ?? makeModuleCell()
            cell.textField?.stringValue = module.descriptor.title
            cell.imageView?.image = NSImage(named: module.descriptor.iconName)
            return cell
        default:
            return nil
        }
    }

    public func outlineViewSelectionDidChange(_ notification: Notification) {
        guard let item = outlineView.item(atRow: outlineView.selectedRow) as? ModuleItem,
              item.descriptor.id != navigator.destination.moduleID else { return }
        navigator.show(item.descriptor.id)
    }

    // MARK: Cells

    private static let headerCell = NSUserInterfaceItemIdentifier("HeaderCell")
    private static let moduleCell = NSUserInterfaceItemIdentifier("ModuleCell")

    private func makeHeaderCell() -> NSTableCellView {
        let cell = NSTableCellView()
        cell.identifier = Self.headerCell
        let textField = NSTextField(labelWithString: "")
        textField.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(textField)
        cell.textField = textField
        NSLayoutConstraint.activate([
            textField.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
            textField.trailingAnchor.constraint(lessThanOrEqualTo: cell.trailingAnchor, constant: -2),
            textField.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
        ])
        return cell
    }

    private func makeModuleCell() -> NSTableCellView {
        let cell = NSTableCellView()
        cell.identifier = Self.moduleCell

        let imageView = PixelImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(imageView)
        cell.imageView = imageView

        let textField = NSTextField(labelWithString: "")
        textField.lineBreakMode = .byTruncatingTail
        textField.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(textField)
        cell.textField = textField

        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
            imageView.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            imageView.widthAnchor.constraint(equalToConstant: 16),
            imageView.heightAnchor.constraint(equalToConstant: 16),
            textField.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 6),
            textField.trailingAnchor.constraint(lessThanOrEqualTo: cell.trailingAnchor, constant: -2),
            textField.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
        ])
        return cell
    }
}

/// Source-list outline view that moves focus to the content list when pressing Return or Right
/// Arrow on a module row, matching Mail and Notes.
private final class SidebarOutlineView: NSOutlineView {
    var onFocusList: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        let isRightArrow = event.keyCode == 124
        let isReturn = event.keyCode == 36 || event.keyCode == 76
        if (isRightArrow || isReturn), selectedRow >= 0, !isExpandable(item(atRow: selectedRow)) {
            onFocusList?()
            return
        }
        super.keyDown(with: event)
    }
}
