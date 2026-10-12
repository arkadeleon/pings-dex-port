//
//  MonsterDetailView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// A monster's hitzones, status tolerances and trap reactions.
struct MonsterDetailView: View {
    let monsterID: Monster.ID

    @Environment(AppModel.self) private var model

    @State private var monster: Monster?
    @State private var hitzones: [MonsterHitzone] = []
    @State private var ailments: [MonsterAilment] = []
    @State private var traps: [MonsterTrap] = []
    /// Localized names of the weapon special attacks (`ID_Wpn_SpAtk`), keyed by stat ID 1–9.
    @State private var statNames: [Int: String] = [:]
    @State private var dropRanks: [MonsterDropRank] = []
    @State private var selectedRankID: MonsterDropRank.ID?
    @State private var drops: [MonsterDrop] = []

    var body: some View {
        Form {
            if let monster {
                Section {
                    HStack(spacing: 16) {
                        GameIcon(monster.largeIconName, size: 72)
                        Text(monster.name)
                            .font(.title2.weight(.semibold))
                    }
                }
            }

            if !hitzones.isEmpty || !model.hideEmptySections {
                Section {
                    ScrollView(.horizontal) {
                        HitzoneTable(hitzones: hitzones, statNames: statNames)
                            .padding(.vertical, 4)
                    }
                } header: {
                    Text("Weakness", tableName: "Dex")
                }
            }

            if !ailments.isEmpty || !model.hideEmptySections {
                Section {
                    ScrollView(.horizontal) {
                        AilmentTable(ailments: ailments, statNames: statNames)
                            .padding(.vertical, 4)
                    }
                } header: {
                    Text("Ailment", tableName: "Dex")
                }
            }

            if !traps.isEmpty || !model.hideEmptySections {
                Section {
                    ScrollView(.horizontal) {
                        TrapTable(traps: traps)
                            .padding(.vertical, 4)
                    }
                } header: {
                    Text("Trap", tableName: "Dex")
                }
            }

            if !dropRanks.isEmpty || !model.hideEmptySections {
                Section {
                    // A segmented picker replaces the Windows app's rank radio buttons.
                    Picker(selection: $selectedRankID) {
                        ForEach(dropRanks) { rank in
                            Text(rank.name).tag(Optional(rank.id))
                        }
                    } label: {
                        Text("Reward", tableName: "Dex")
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                } header: {
                    Text("Reward", tableName: "Dex")
                }

                ForEach(MonsterDrop.grouped(drops), id: \.method) { group in
                    Section {
                        ForEach(group.drops) { drop in
                            Button {
                                model.show(item: drop.itemID)
                            } label: {
                                IconRow(iconName: drop.itemIconName, title: drop.itemName) {
                                    Text(dropValue(drop))
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        Text(group.method)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(monster.map { Text($0.name) } ?? Text(verbatim: ""))
        .task(id: TaskKey(monsterID: monsterID, language: model.gameLanguage)) {
            await load()
        }
        .task(id: DropTaskKey(monsterID: monsterID, rankID: selectedRankID, language: model.gameLanguage)) {
            await loadDrops()
        }
    }

    private struct DropTaskKey: Equatable {
        let monsterID: Monster.ID
        let rankID: MonsterDropRank.ID?
        let language: GameLanguage
    }

    private func dropValue(_ drop: MonsterDrop) -> String {
        "×\(drop.quantity)  \(drop.chance.formatted(.percent.precision(.fractionLength(0...1))))"
    }

    private func loadDrops() async {
        guard let database = model.database, let selectedRankID else {
            drops = []
            return
        }
        drops = (try? await MonsterDrop.all(for: monsterID, rankID: selectedRankID, in: database, language: model.gameLanguage)) ?? []
    }

    private struct TaskKey: Equatable {
        let monsterID: Monster.ID
        let language: GameLanguage
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        let language = model.gameLanguage
        monster = try? await Monster.find(monsterID, in: database, language: language)
        hitzones = (try? await MonsterHitzone.all(for: monsterID, in: database, language: language)) ?? []
        ailments = (try? await MonsterAilment.all(for: monsterID, in: database)) ?? []
        traps = (try? await MonsterTrap.all(for: monsterID, in: database)) ?? []
        dropRanks = (try? await MonsterDropRank.all(for: monsterID, in: database, language: language)) ?? []
        if !dropRanks.contains(where: { $0.id == selectedRankID }) {
            selectedRankID = dropRanks.first?.id
        }

        let rows = (try? await database.rows(
            "SELECT Wpn_SpAtk_ID, \(language.column(prefix: "Wpn_SpAtk_")) AS Name FROM ID_Wpn_SpAtk WHERE Wpn_SpAtk_ID > 0"
        )) ?? []
        statNames = Dictionary(uniqueKeysWithValues: rows.compactMap { row in
            guard let id = try? row.int("Wpn_SpAtk_ID"), let name = try? row.string("Name") else {
                return nil
            }
            return (id, name)
        })
    }
}

// MARK: - Hitzones

private struct HitzoneTable: View {
    let hitzones: [MonsterHitzone]
    let statNames: [Int: String]

    var body: some View {
        Grid(alignment: .trailing, horizontalSpacing: 6, verticalSpacing: 4) {
            GridRow {
                Text(verbatim: "#")
                    .foregroundStyle(.secondary)
                Text("Part", tableName: "Dex")
                    .foregroundStyle(.secondary)
                    .gridColumnAlignment(.leading)
                ColumnIcon("Wpn_0101", label: "Cut")
                ColumnIcon("Wpn_0501", label: "Impact")
                ColumnIcon("Wpn_1401", label: "Shot")
                ForEach(HitzoneElement.allCases) { element in
                    ColumnIcon(String(format: "Stat_%02d", element.statID), label: statNames[element.statID] ?? "")
                }
                ColumnIcon("Stat_10", label: "Stun")
            }
            .font(.caption)

            Divider()

            ForEach(hitzones) { zone in
                GridRow {
                    Text(zone.number, format: .number)
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(zone.part)
                        if let condition = zone.condition {
                            Text(condition)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    PhysicalCell(value: zone.cut)
                    PhysicalCell(value: zone.impact)
                    PhysicalCell(value: zone.shot)
                    ElementCell(value: zone.fire, element: .fire)
                    ElementCell(value: zone.water, element: .water)
                    ElementCell(value: zone.thunder, element: .thunder)
                    ElementCell(value: zone.ice, element: .ice)
                    ElementCell(value: zone.dragon, element: .dragon)
                    PhysicalCell(value: zone.stun, highlightsWeakPoints: false)
                }
            }
        }
        .monospacedDigit()
    }
}

/// The five elements, in the column order the Windows app uses.
private enum HitzoneElement: CaseIterable, Identifiable {
    case fire, water, thunder, ice, dragon

    var id: Self { self }

    /// Matches `Stat_nn` and `ID_Wpn_SpAtk`.
    var statID: Int {
        switch self {
        case .fire: 1
        case .water: 2
        case .thunder: 3
        case .ice: 4
        case .dragon: 5
        }
    }

    /// Light-to-dark shades from the Windows app's monster form.
    var shades: [Color] {
        let rgb: [(Double, Double, Double)] = switch self {
        case .fire: [(255, 204, 204), (255, 128, 128), (255, 51, 51), (255, 0, 0), (179, 0, 0), (128, 0, 0)]
        case .water: [(204, 218, 255), (153, 180, 255), (76, 124, 255), (26, 87, 255), (0, 61, 229), (0, 41, 153)]
        case .ice: [(217, 255, 255), (153, 255, 255), (76, 255, 255), (0, 229, 229), (0, 179, 179), (0, 128, 128)]
        case .thunder: [(255, 255, 220), (255, 255, 160), (255, 255, 0), (204, 204, 0), (153, 153, 0), (102, 102, 0)]
        case .dragon: [(229, 204, 255), (204, 153, 255), (179, 102, 255), (153, 51, 255), (127, 0, 255), (89, 0, 179)]
        }
        return rgb.map { Color(red: $0.0 / 255, green: $0.1 / 255, blue: $0.2 / 255) }
    }
}

private struct ColumnIcon: View {
    let name: String
    let label: String

    init(_ name: String, label: String) {
        self.name = name
        self.label = label
    }

    var body: some View {
        GameIcon(name, size: 16)
            .frame(minWidth: 28)
            .accessibilityHidden(false)
            .accessibilityLabel(Text(verbatim: label))
    }
}

/// Cut, impact, shot and stun values. The Windows app shows 0 as "-".
private struct PhysicalCell: View {
    let value: Int
    var highlightsWeakPoints = true

    var body: some View {
        Text(value == 0 ? "-" : String(value))
            .fontWeight(highlightsWeakPoints && value >= 45 ? .bold : .regular)
            .frame(minWidth: 28, alignment: .trailing)
    }
}

/// Element values, shaded by strength.
///
/// The colors are the Windows app's; the cut-offs (every 5 points) are this port's choice.
private struct ElementCell: View {
    let value: Int
    let element: HitzoneElement

    var body: some View {
        let shade = min(max((value - 1) / 5, 0), 5)
        Text(value == 0 ? "-" : String(value))
            .frame(minWidth: 28, alignment: .trailing)
            .padding(.horizontal, 2)
            .foregroundStyle(value == 0 ? Color.secondary : (shade >= 3 ? Color.white : Color.black))
            .background(value == 0 ? Color.clear : element.shades[shade], in: RoundedRectangle(cornerRadius: 3))
    }
}

// MARK: - Ailments

private struct AilmentTable: View {
    let ailments: [MonsterAilment]
    let statNames: [Int: String]

    var body: some View {
        Grid(alignment: .trailing, horizontalSpacing: 12, verticalSpacing: 4) {
            GridRow {
                Color.clear.frame(width: 16, height: 1)
                Text("ToleranceInitial", tableName: "Dex")
                Text("ToleranceIncrease", tableName: "Dex")
                Text("ToleranceMax", tableName: "Dex")
                Text("Duration", tableName: "Dex")
                Text("Damage", tableName: "Dex")
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            Divider()

            ForEach(ailments) { ailment in
                GridRow {
                    ElementIcon(statID: ailment.statID)
                        .accessibilityHidden(false)
                        .accessibilityLabel(Text(verbatim: statName(ailment.statID)))
                    BlankableText(ailment.initialTolerance.map(String.init))
                    BlankableText(ailment.toleranceIncrease.map { "+\($0)" })
                    BlankableText(ailment.maximumTolerance.map(String.init))
                    BlankableText(ailment.duration.map(seconds))
                    BlankableText(ailment.damage.map(String.init))
                }
            }
        }
        .monospacedDigit()
    }

    private func statName(_ id: Int) -> String {
        switch id {
        case 10: String(localized: "Stun")
        case 11: String(localized: "Exhaust")
        default: statNames[id] ?? String(localized: "Status \(id)")
        }
    }
}

// MARK: - Traps

private struct TrapTable: View {
    let traps: [MonsterTrap]

    var body: some View {
        Grid(alignment: .trailing, horizontalSpacing: 12, verticalSpacing: 4) {
            GridRow {
                Color.clear.frame(width: 16, height: 1)
                Color.clear.frame(width: 16, height: 1)
                Text("Duration", tableName: "Dex")
                Text("DurationEnraged", tableName: "Dex")
                Text("DurationFatigued", tableName: "Dex")
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            Divider()

            ForEach(traps) { trap in
                GridRow {
                    GameIcon("Trap_\(trap.trapID)", size: 16)
                        .accessibilityHidden(false)
                        .accessibilityLabel(Text("Trap \(trap.trapID)"))
                    Image(systemName: trap.isEffective ? "checkmark" : "xmark")
                        .foregroundStyle(trap.isEffective ? .green : .secondary)
                        .accessibilityLabel(trap.isEffective ? Text("Effective") : Text("Not Effective"))
                    BlankableText(trap.duration.map(seconds))
                    BlankableText(trap.durationEnraged.map(seconds))
                    BlankableText(trap.durationFatigued.map(seconds))
                }
            }
        }
        .monospacedDigit()
    }
}

// MARK: - Helpers

/// Shows "-" for values the data leaves blank.
private struct BlankableText: View {
    let text: String?

    init(_ text: String?) {
        self.text = text
    }

    var body: some View {
        Text(text ?? "-")
            .foregroundStyle(text == nil ? .secondary : .primary)
    }
}

private func seconds(_ value: Double) -> String {
    "\(value.formatted(.number.precision(.fractionLength(0...1))))s"
}
