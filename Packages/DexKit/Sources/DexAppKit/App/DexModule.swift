//
//  DexModule.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/12/10.
//

import Foundation

/// Identifies a module within a Dex application (for example, `"Mon"` or `"DexPM"`).
public struct DexModuleID: RawRepresentable, Hashable, Codable, Sendable, ExpressibleByStringLiteral {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(stringLiteral value: String) {
        self.rawValue = value
    }
}

/// Static display metadata for a module shown in the sidebar and window title.
public struct DexModuleDescriptor: Hashable, Sendable {
    public let id: DexModuleID
    public let title: String
    public let iconName: String

    public init(id: DexModuleID, title: String, iconName: String) {
        self.id = id
        self.title = title
        self.iconName = iconName
    }
}

/// A titled group of modules in the sidebar.
public struct DexSidebarSection: Hashable, Sendable {
    public let title: String
    public let modules: [DexModuleDescriptor]

    public init(title: String, modules: [DexModuleDescriptor]) {
        self.title = title
        self.modules = modules
    }
}

/// What a window shows: a module, and the entry selected in it.
public struct DexDestination: Hashable, Codable, Sendable {
    public var moduleID: DexModuleID
    /// The selected entry's ID in the module's own table, such as `Itm_ID` for items.
    public var entryID: Int?
    /// An optional inline filter prefilled when jumping from a related table (for example,
    /// an item name in a Location detail's gathering filter).
    public var itemFilter: String?

    public init(moduleID: DexModuleID, entryID: Int? = nil, itemFilter: String? = nil) {
        self.moduleID = moduleID
        self.entryID = entryID
        self.itemFilter = itemFilter
    }
}

/// A strongly typed module enum defined by a Dex application.
///
/// Conforming a `String`-backed `RawRepresentable` module enum provides `moduleID`,
/// `descriptor`, and `init?(moduleID:)` automatically.
public protocol DexAppModule: RawRepresentable, Hashable, Sendable where RawValue == String {
    var title: String { get }
    var iconName: String { get }
}

public extension DexAppModule {
    var moduleID: DexModuleID {
        DexModuleID(rawValue: rawValue)
    }

    var descriptor: DexModuleDescriptor {
        DexModuleDescriptor(id: moduleID, title: title, iconName: iconName)
    }

    init?(moduleID: DexModuleID) {
        self.init(rawValue: moduleID.rawValue)
    }
}
