//
//  DexModuleController.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit
import Observation

/// Shared per-window dependencies passed to module controllers and window-level accessories.
@MainActor
public struct DexWindowContext {
    public let navigator: DexNavigator
    public let database: Result<Database, DatabaseError>
    public let settings: DexSettings

    public init(
        navigator: DexNavigator,
        database: Result<Database, DatabaseError>,
        settings: DexSettings
    ) {
        self.navigator = navigator
        self.database = database
        self.settings = settings
    }
}

/// How a module arranges its content panes to the right of the sidebar.
@MainActor
public enum DexModuleLayout {
    /// Standard 3-pane layout: sidebar + content list + detail pane.
    case masterDetail(list: NSViewController, detail: NSViewController)
    /// 2-pane layout: sidebar + single full-width pane (for calculators, builders, or reference tables).
    /// Set `extendsUnderTitlebar` to `true` for full-bleed scrolling views (`NSScrollView`) that
    /// automatically adjust content insets under the unified toolbar.
    case singlePane(content: NSViewController, extendsUnderTitlebar: Bool = false)
}

/// A module's screens in one window. The window creates it on the first visit and keeps it,
/// so the list's search, filter, sort and scroll position survive switching modules.
@MainActor
public protocol DexModuleController: AnyObject {
    /// The pane layout for this module.
    var layout: DexModuleLayout { get }
    /// The list's search and filter, or `nil` when the module has neither.
    var listState: ListState? { get }
    /// A control the window's toolbar shows for this module, such as a weapon class picker.
    var toolbarAccessory: ToolbarAccessory? { get }
    /// The filter popover's content when the module lays out its own; `nil` shows a row per filter group.
    func makeFilterViewController() -> NSViewController?
    /// Encodes module-specific state for macOS window state restoration, or `nil` if none.
    func encodeRestorableState() -> Data?
    /// Restores module-specific state previously produced by `encodeRestorableState()`.
    func restoreState(from data: Data)
}

public extension DexModuleController {
    var listState: ListState? { nil }
    var toolbarAccessory: ToolbarAccessory? { nil }
    func makeFilterViewController() -> NSViewController? { nil }
    func encodeRestorableState() -> Data? { nil }
    func restoreState(from data: Data) {}
}

/// A module's own toolbar control, with a menu that stands in for it when the toolbar is too
/// narrow to show it.
@MainActor
public struct ToolbarAccessory {
    public let view: NSView
    public let label: String
    public let menu: NSMenu

    public init(view: NSView, label: String, menu: NSMenu) {
        self.view = view
        self.label = label
        self.menu = menu
    }
}

/// A toolbar control shared across multiple modules in one window (for example, a game version
/// picker). A module's own `toolbarAccessory` takes precedence when both are present.
@MainActor
public struct WindowToolbarAccessory {
    public let accessory: ToolbarAccessory
    public let isVisible: (DexModuleID) -> Bool

    public init(accessory: ToolbarAccessory, isVisible: @escaping (DexModuleID) -> Bool = { _ in true }) {
        self.accessory = accessory
        self.isVisible = isVisible
    }

    public init(accessory: ToolbarAccessory, moduleIDs: Set<DexModuleID>) {
        self.accessory = accessory
        self.isVisible = { moduleIDs.contains($0) }
    }
}

/// A list's search text, filter groups, and row counts, driven by the window's toolbar.
@MainActor
@Observable
public final class ListState {
    public var searchText = ""
    /// The filter's groups. A module may change them, as Weapons does for each class.
    public var filterGroups: [FilterGroup]
    /// Optional numeric range filters (such as Base Stats or Move Power).
    public var rangeFilters: [RangeFilter]
    /// The number of rows passing the current search and filter, and the total loaded rows.
    public var shownCount = 0
    public var totalCount = 0
    /// Extra reset work beyond the active `filterGroups`, such as Weapons' per-class filters.
    @ObservationIgnored public var onReset: (() -> Void)?

    public init(filterGroups: [FilterGroup] = [], rangeFilters: [RangeFilter] = []) {
        self.filterGroups = filterGroups
        self.rangeFilters = rangeFilters
    }

    /// Whether the module has any filter controls to present in the filter popover.
    public var hasFilters: Bool {
        !filterGroups.isEmpty || !rangeFilters.isEmpty
    }

    /// Whether the filter hides any rows; the toolbar's filter button is filled while it does.
    public var isFiltering: Bool {
        filterGroups.contains(where: \.isActive) || rangeFilters.contains(where: \.isActive)
    }

    /// The window subtitle summarizing the list's shown and total rows.
    public var countSubtitle: String {
        guard totalCount > 0 else { return "" }
        if shownCount == totalCount {
            return totalCount.formatted()
        }
        return String(localized: "\(shownCount.formatted()) of \(totalCount.formatted())", bundle: .module)
    }

    /// Whether `text` matches the search, ignoring case and diacritics as Finder does.
    public func matchesSearch(_ text: String) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        return query.isEmpty || text.localizedStandardContains(query)
    }

    /// Clears the search text and resets every filter group so a linked entry isn't hidden.
    public func reset() {
        searchText = ""
        for group in filterGroups {
            group.reset()
        }
        for filter in rangeFilters {
            filter.reset()
        }
        onReset?()
    }
}

/// A module whose screens aren't built yet.
@MainActor
public final class PlaceholderModuleController: DexModuleController {
    private let contentViewController: NSViewController
    public var layout: DexModuleLayout { .singlePane(content: contentViewController) }
    public let listState: ListState? = nil

    public init(title: String) {
        contentViewController = ModulePlaceholderViewController(title: title)
    }
}

/// Shows one child view controller at a time, filling its view. The split view's list and
/// detail items hold one each, so switching modules swaps children instead of split items.
public final class ContainerViewController: NSViewController {
    public private(set) var child: NSViewController?
    private var childRespectsSafeArea = false
    private var topConstraint: NSLayoutConstraint?

    public override func loadView() {
        view = NSView()
    }

    public func show(_ newChild: NSViewController, respectsSafeArea: Bool = false) {
        if newChild === child {
            if childRespectsSafeArea != respectsSafeArea {
                topConstraint?.isActive = false
                let top = newChild.view.topAnchor.constraint(
                    equalTo: respectsSafeArea ? view.safeAreaLayoutGuide.topAnchor : view.topAnchor
                )
                top.isActive = true
                topConstraint = top
                childRespectsSafeArea = respectsSafeArea
            }
            return
        }
        if let child {
            child.view.removeFromSuperview()
            child.removeFromParent()
        }
        topConstraint = nil
        addChild(newChild)
        newChild.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(newChild.view)
        let top = newChild.view.topAnchor.constraint(
            equalTo: respectsSafeArea ? view.safeAreaLayoutGuide.topAnchor : view.topAnchor
        )
        NSLayoutConstraint.activate([
            top,
            newChild.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            newChild.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            newChild.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        topConstraint = top
        childRespectsSafeArea = respectsSafeArea
        child = newChild
    }
}
