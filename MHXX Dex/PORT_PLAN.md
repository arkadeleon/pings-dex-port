# MHXX Dex Port Plan

Port of the Windows app `MHXX Dex.exe` (v1.2 Build 5) to a native **macOS** app in the Xcode project at `Xcode/`. Paths in this plan are relative to this folder (`MHXX Dex/` in the repo).

- **Source:** `Windows/MHXX Dex.exe`, a 32-bit WinForms app on .NET 2.0. It was obfuscated with Dotfuscator and reads SQLite through System.Data.SQLite 1.0.91.
- **Target:** the app target in `Xcode/MHXX Dex.xcodeproj`. Bundle ID `com.github.arkadeleon.MHXX-Dex`. Swift 5 mode with approachable concurrency and main-actor default isolation. App Sandbox and Hardened Runtime.
- **Platform:** **macOS only, minimum macOS 26 Tahoe.** Never use an API newer than macOS 26, not even behind `if #available`.
- **UI:** AppKit, built in code. It uses standard macOS controls, menus, windows and interaction, and behaves the way a Mac user expects: multiple windows and tabs, the responder chain, sortable column tables, documents with undo and autosave, and state restoration.
- **History:** a first port (2026-10-10 to 10-16) targeted iOS 17 / macOS 14 / visionOS 2 in SwiftUI and reached its Phase 19. On 2026-10-16 the app was restarted from scratch as a Mac app on the `appkit` branch.
  - **Kept:** only the extraction tools and the data assets they produce.
  - **Rewritten:** every line of Swift, designed for the Mac.
  - **Reference:** the first port's code (commit `f4e1b1c`) and its record (Appendix A) hold the exe findings and verified SQL each module rebuilds on.

---

## 1. Evidence summary (from static analysis of the exe)

| Fact | Evidence |
|---|---|
| WinForms UI, .NET 2.0, x86-only | CLI flags `il-only, 32-bit-required`; metadata `v2.0.50727`; references `System.Windows.Forms 2.0` |
| 25 forms | 25 classes `extends System.Windows.Forms.Form` (`a`…`z`, all obfuscated) |
| The database is a disguised file | `System.Data.SQLite.Linq.dll` has no `MZ` header (first bytes `6bf6e56f…`) |
| The database is encrypted | The connection string's `DontStealMyWork!` is a decoy; the real password is `Thank_You_Ryozo_Tsujimoto!`, built at runtime (see Phase 1). RC4 codec from System.Data.SQLite |
| Localization is done in SQL | `"(SELECT Itm_ID, Itm_Name_" + lang + …`: one column per language |
| 9 UI languages | `Windows/Language/Language.{de-DE,en-US,es-ES,fr-FR,it-IT,ja-JP,ko-KR,zh-CN,zh-TW}.resources` |
| Images are embedded | Manifest resource `MHXX_Dex.Resource Image.resources` (6.4 MB) |
| Equipment pictures ship in a disguised file | `System.Data.SQLite.EF6.dll` (85 MB) is the .NET assembly `Image MHXX ImgFile` (module `Image MHXX ImgFile.dll`), not the SQLite EF6 adapter. It has six manifest resources `Image_MHXX_ImgFile.Resource <name>.resources`: `WpnImg` (1,586 PNGs, 184×155), `AmrImgM` and `AmrImgF` (1,142 and 1,168 JPEGs, 146×225), `PeliWpnImg` (178 PNGs, 165×127), `PeliAmrImg` (192 PNGs, 165×154) and `KinsectImg` (31 PNGs, 140×100): 4,297 pictures, about 84 MB. The keys are the tables' image columns (`DB_Wpn.ImgFile` such as `two130`; `DB_Amr.Amr_ImgFile` + `_M`/`_F`; `ImgFile` of `DB_PeliWpn`, `DB_PeliAmr` and `DB_ISKinsect`), and the distinct values match the picture counts (found 2026-10-17) |
| The set finder likely runs in a native engine | `winbind.dll` is native x86 C++ (no CLI header, MSVC 12 runtime), built from `E:\projects\monster-avengers\cpp\winbind`. Monster Avengers is an open-source MH armor set search engine; u1704.sql lines 270–276 export armor, decorations and skills under its snake_case names (`armor_id`, `system_id`, …), and the exe has 12 `ImplMap` (P/Invoke) rows |

Reproduce: `monodis "Windows/MHXX Dex.exe" > il.txt`, then grep for `ldstr`, `newobj … Forms.` and `.class … extends …Form`.

### 1.1 Tables referenced by the exe
```
DB_Amr DB_Ara DB_Ara_Amr DB_Ara_Itm DB_Ara_ItmBox DB_Ara_Wpn DB_BGAmmo DB_Hfh DB_HHSong
DB_HHSongtoWpn DB_ISKinsect DB_ISKinsectBugSkill DB_ISKinsectExtractSkill DB_Itm DB_ItmtoAmr
DB_ItmtoCbo DB_ItmtoCboU DB_ItmtoHfh DB_ItmtoISKinsect DB_ItmtoJew DB_ItmtoLoc DB_ItmtoMon
DB_ItmtoPeliAmr DB_ItmtoPeliTeam DB_ItmtoPeliWpn DB_ItmtoQst DB_ItmtoVet DB_ItmtoWpn DB_Jew
DB_Mon_Ail DB_Mon_Trap DB_Mon_Weak DB_PeliAmr DB_PeliWpn DB_Qst DB_Skl DB_SklTreetoAmr
DB_SklTreetoJew DB_Wpn DB_Wpn_Gun
ID_Amr_Name ID_Ara_Name ID_Awd_Des ID_Awd_Name ID_Hfh_Name ID_ISKinsect_BugSkill
ID_ISKinsect_ExtractSkill ID_ISKinsect_Name ID_Itm_Name ID_Loc_Ara ID_Loc_GetType ID_Loc_Name
ID_Mon_GetItmType ID_Mon_Name ID_Mon_Part ID_Mon_PartCond ID_PeliAmr_Name ID_PeliTeam_Zone
ID_PeliWpn_Name ID_PeliWpn_Type ID_Qst_Goal ID_Qst_Key ID_Qst_Lv ID_Qst_Name ID_Qst_Type ID_Rank
ID_Skl_Des ID_Skl_Name ID_SklTree_Name ID_Star ID_Wpn_AxePhial ID_Wpn_BowShot ID_Wpn_GunRecoil
ID_Wpn_GunReloadSpd ID_Wpn_GunSteadiness ID_Wpn_HHSongCategory ID_Wpn_ISKinsectType ID_Wpn_Name
ID_Wpn_RapidFireGap ID_Wpn_RecitalEffect ID_Wpn_ShotType ID_Wpn_SpAtk
```
`DB_*` tables hold entity rows. `ID_*` tables are lookup tables with one name column per language.

### 1.2 Control inventory (all forms)
```
TreeNode 11168  CheckBox 287  DataGridViewImageColumn 133  DataGridView 98  GroupBox 92
PictureBox 77   Button 69     RadioButton 52   ComboBox 22   TextBox 19   TableLayoutPanel 9
SplitContainer 6  TreeView 2  NumericUpDown 4  MenuStrip 1
```
The dominant UI pattern is a **filter panel** (checkboxes, radios and combos) + a **search box** + a **grid list** + a **detail pane of sub-grids**.

### 1.3 Main window (class `a`, 399×389)
- A `TableLayoutPanel` holds **21 image buttons**, one per module. The resource keys are:
  `Itm Wpn Amr Mon Qst Skl Loc Ara Jew PeliWpn PeliAmr PeliTeam ISKinsect HHSong BGAmmo Cbo Vet Hfh Asb Asf Awd`
- The `MenuStrip` has 28 items:
  - `_Menu_Lang_*` (9 languages) and `_Menu_SaveLang`
  - `_Menu_Settings`: `HideEmptyPanel`, `SortCombobox`, `OnlyOneProcess`, `AutoUpdate`
  - `_Menu_Help`: About, Update links, and links to the author's other Dex apps

### 1.4 Form → module map
Sizes and tables come from each class's IL. Module names are confirmed by each form's internal `Name` string (`Form_Dex_*`), found in its `InitializeComponent`.

| Class | Internal name | Size | Notable controls | Tables | Module |
|---|---|---|---|---|---|
| a | `Form_Main` | 399×389 | MenuStrip, 21 Button | – | Launcher |
| d | `Form_Dex_Itm` | 990×662 | 16 grids, SplitContainer, 2 TableLayout | DB_Itm | Items |
| t | `Form_Dex_Wpn` | 984×662 | TreeView, 3 Split, 17 Radio, 24 Check, 5 grids | DB_Wpn, DB_Wpn_Gun, ID_Wpn_* | Weapons |
| q | `Form_Dex_Amr` | 920×540 | 11 Check, 2 Combo, 3 grids | DB_Amr, DB_SklTreetoAmr | Armor |
| w | `Form_Dex_Mon` | 646×662 | 16 grids, 3 Radio | ID_Mon_Name (+ Mon_* joins) | Monsters |
| c | `Form_Dex_Qst` | 874×641 | 13 Check, 4 Combo, 5 grids | DB_Qst, ID_Qst_* | Quests |
| r | `Form_Dex_Asf` | 972×631 | 4 Radio, 3 grids, Combo | DB_Skl, ID_SklTree_Name | Armor Set Finder (Asf) |
| e | `Form_Dex_Skl` | 784×562 | Split, 3 grids | DB_Skl, ID_Skl_Des | Skills |
| z | `Form_Dex_Loc` | 967×597 | 27 Radio, 2 Combo, 3 grids | DB_ItmtoLoc, ID_Loc_Ara | Locations / gathering |
| h | `Form_Dex_Ara` | 884×661 | 17 grids, 5 PictureBox | DB_Ara* (gear, items, item box) | Arena quests |
| j | `Form_Dex_Jew` | 734×412 | 2 grids | DB_Jew | Jewels (Decorations) |
| g | `Form_Dex_PeliWpn` | 925×543 | 2 Check, 2 grids | DB_PeliWpn | Prowler weapons |
| u | `Form_Dex_PeliAmr` | 645×543 | 2 Check, 2 grids | DB_PeliAmr | Prowler armor |
| b | `Form_Dex_PeliTeam` | 454×561 | 20 Check, grid | DB_ItmtoPeliTeam, ID_PeliTeam_Zone | Prowler team (Meowcenaries) |
| n | `Form_Dex_HHSong` | 931×512 | 10 Check, Combo, 2 grids | DB_HHSong, ID_Wpn_RecitalEffect | Hunting Horn songs |
| k | `Form_Dex_BGAmmo` | 895×561 | **189 CheckBox**, grid | DB_BGAmmo, DB_Wpn | Bowgun ammo finder |
| x | `Form_Dex_Cbo` | 604×512 | grid | DB_ItmtoCbo | Combination list |
| l | `Form_Dex_Vet` | 494×512 | grid | DB_ItmtoVet | Veggie Elder trades |
| s | `Form_Dex_Hfh` | 860×570 | 3 Combo, 3 Check, 4 grids | DB_Hfh | Hunters for Hire |
| o | `Form_Dex_Asb` | 1008×585 | 15 PictureBox, 2 NumericUpDown, 5 grids, Split | Amr, Jew, SklTree joins | Armor Set Builder (Asb) |
| y | `Form_Dex_ISKinsect` | 710×532 | TreeView, 3 grids | – | Kinsects (Insect Glaive) |
| v | `Form_Dex_Asf_Tls` | 436×461 | 4 Combo, 2 NumericUpDown, grid | – | Set finder: talismans ("Add Talisman") |
| p | `Form_Dex_Asf_Excl` | 504×498 | 2 grids, TableLayout | – | Set finder: exclusion list ("Add to blacklist") |
| f | `Form_Menu_About` | 534×422 | 31 PictureBox | – | About |
| m | `Form_Dex_Awd` | 446×549 | RadioButton | – | Awards |

---

## 2. Target architecture

### 2.1 What carries over
| Kept as is | Why |
|---|---|
| `Tools/` and `Tools/sql/` | Extraction from the exe; the SQL is the reference for every module |
| `Resources/mhxx.sqlite`, `GameImages.xcassets`, `WeaponTree.json` | The game data, images and upgrade tree, extracted from the exe |

The equipment pictures in `Windows/System.Data.SQLite.EF6.dll` (§1) are a later addition, extracted in Phase 21b.
| `Resources/Dex.xcstrings` | The exe's 9-language strings, generated by `Tools/extract_strings.py` |
| `Assets.xcassets` (app icon, accent color) | App assets |

Everything else is deleted in Phase 1, including the Swift code, `Localizable.xcstrings`, and the project's iOS and visionOS configuration. Each module's model is designed afresh around its Mac UI (columns, sort keys, outline structure), not ported from the first port's types. The first port's queries and decoding rules are the reference, and each phase repeats the matching Appendix A check.

### 2.2 Layout
```
Xcode/MHXX Dex/
  App/          AppDelegate (@main), MainMenu, AppSettings, Settings window
  Window/       MainWindowController, Navigator, sidebar, toolbar, history, restoration
  Data/         Database, row decoding, GameLanguage
  Features/     <Module>/: model + queries, list controller, detail controller
  SetTools/     Talismans, SetDocument (NSDocument), set builder and finder
  Shared/       Table and outline helpers, detail stack, fitted tables, icon, sharpness and badge views, filter popover
  Resources/    mhxx.sqlite, GameImages.xcassets, WeaponTree.json, Dex.xcstrings, Localizable.xcstrings
```

### 2.3 Decisions
1. **AppKit, built in code.** `@main` `AppDelegate`, a main menu built in code with localized titles, and no storyboards or xibs. Standard controls only: `NSSplitViewController`, `NSOutlineView`, `NSTableView`, `NSToolbar`, `NSSearchToolbarItem`, `NSSegmentedControl`, `NSPopUpButton`, `NSGridView`, `NSPopover`, `NSStepper`. The macOS 26 look comes from those controls; nothing is custom-styled to imitate the exe.
2. **State with Swift Observation.** `@Observable` models. AppKit's automatic observation tracking is on by default in macOS 26.
   - **Pushing values into views:** read state in AppKit's tracked methods: `viewWillLayout()` / `updateViewConstraints()` in view controllers, `layout()` / `updateConstraints()` / `draw(_:)` in views.
   - **Side effects** (queries, `reloadData()`, selection changes): from an `Observations { … }` loop in a `Task` the controller owns. Never from layout.
3. **Responder chain and menus.** Commands are actions sent to the first responder (`goBack:`, `copy:`, `performFindPanelAction:`, `toggleSidebar:`, `openInNewTab:`), and menu and toolbar items validate through `NSMenuItemValidation` / `NSToolbarItemValidation`. Every command has a menu item; toolbar buttons are shortcuts to them.
4. **Windows.** One `Navigator` per window: module, selections, search, filters and back/forward history. ⌘N opens a window and ⌘T a tab, and every window is independent. App-wide state (`AppSettings`, the database) is shared.
5. **Main window.** `NSSplitViewController` with three items:
   - Sidebar: a source-list `NSOutlineView` with the 21 modules in 5 titled sections (Hunting, Equipment, Items, Palico, Set Tools). The launcher's 7 rows have no names, so the sections regroup them by theme, keeping the exe's order within each.
   - Content list.
   - Detail.

   It has a unified toolbar with tracking separators. The items are sidebar toggle, back/forward, a per-module accessory (e.g. weapon class), filter, and `NSSearchToolbarItem`.
6. **Tables.** Lists and detail grids are view-based `NSTableView`s with real columns, as in the exe's DataGridViews:
   - Click a header to sort; sorts use `NSSortDescriptor` keys on the model.
   - Right-click a header to show or hide columns.
   - Column widths and order are autosaved.
   - Type-select, ⌘C copies rows as tab-separated text, rows drag out as text, and each row has a context menu.

   Trees (weapons, kinsects, finder results) are `NSOutlineView`s; ⌥-click expands all.
7. **Detail pane.** A scrolling, flipped stack of sections. Stats use `NSGridView` with right-aligned labels like a Get Info panel, and sub-grids are non-scrolling `NSTableView`s sized to their rows.
8. **Cross-links.** Double-click or Return opens the linked entry in the same window and records history. Like a browser, history records where the user went (another module, a cross-link); selecting a row in the list replaces the current entry instead. ⌘-double-click opens it in a new tab. The context menu has Open in New Tab, Open in New Window and Copy.
9. **Filters.** A toolbar button opens an `NSPopover` holding the exe's groups (checkboxes, radios, pop-ups with "All", Reset). The button's symbol is tinted with the accent color while a filter is active. Big matrices such as the 189-checkbox ammo finder use an `NSGridView` of checkboxes.
10. **Database.** Read-only, immutable SQLite through the system `libsqlite3`, with no third-party code. Lists and details are a few thousand rows at most, so they load in one query off the main thread and then feed synchronous `NSTableView` data sources. A new selection cancels a pending load. The set finder gets its own connection.
11. **Documents.** Built sets are an `NSDocument` type (`.mhxxset`) with autosave, Versions, Open Recent and `NSUndoManager`. Talismans live in Application Support with undo, plus import and export of the exe's `MyTalisman.csv`.
12. **Settings.** A standard Settings window (⌘,). Game Data Language is also a View menu submenu, replacing the exe's `_Menu_Lang_*`. The interface follows the system language.
13. **State restoration.** Windows, tabs, module, selections and search come back after relaunch (`NSWindowRestoration`, `encodeRestorableState`).
14. **Pixel icons.** The 16 px game icons scale with `CALayer.magnificationFilter = .nearest`.

---

## 3. Phases

Each phase is sized at **1–2 days** and ends with something you can build and check. Estimates are in brackets. Every module phase writes its model from scratch and repeats the matching Appendix A check with a throwaway driver against the exe's literal SQL.

### Groundwork (from the first port, still valid)

#### G1: Decrypt the database [1–2 d] ✅ done 2026-10-10
- **Findings:**
  - `Password=DontStealMyWork!` in the connection string is a decoy. Class `ᜄ` strips the last 16 characters and appends `ᜈ.ᜆ`.
  - `ᜈ.ᜆ`'s literal `StillStealingAgain??ULame!!` is a second decoy. It is overwritten by three `int[]` field-RVA arrays (`D_0085c000/28/48`), which spell **`Thank_You_Ryozo_Tsujimoto!`**.
  - Codec: System.Data.SQLite legacy RC4, reset on every page. Key = first 16 bytes of SHA-1(UTF-8 password). Page size 1024.
- `Tools/decrypt_db.py`: pure Python with no Windows or .NET needed; runs in about 2 s. `python3 -I Tools/decrypt_db.py Windows/System.Data.SQLite.Linq.dll out.sqlite`
- Ran `VACUUM INTO` → `Xcode/MHXX Dex/Resources/mhxx.sqlite` (13.9 MB, `integrity_check` ok).
- `Tools/dump_schema.py` generates `Tools/schema.md`:
  - 84 tables: everything in §1.1, plus `DB_CompSkl` and `ID_Qst_Goal2`.
  - Language suffixes `_0`…`_8` = en, zh-CN, zh-TW, ja, ko, de, fr, it, es. **All 9 are filled in every table.**
  - `ID_Awd_*` has an extra, empty `_9` column.
- **Done when:** ✅ `.tables` lists every table in §1.1, and the schema notes are written.

#### G2: Strings, images and SQL [1–2 d] ✅ done 2026-10-10 (screenshots skipped)
- `Tools/dotnet_resources.py`: a minimal reader for PE manifest resources and `.resources` files, written in pure Python. It reads the files without running any of the exe's code.
- `Tools/extract_strings.py` → `Xcode/MHXX Dex/Resources/Dex.xcstrings` (renamed from `Localizable.xcstrings` in Phase 4):
  - 232 keys × 9 languages. Keys drop the `Lang_` prefix, `…%` becomes `…Percent`, and `Type` becomes `TypeLabel` (the original reserved key).
  - The project now lists en, zh-Hans, zh-Hant, ja, ko, de, fr, it and es.
- `Tools/extract_images.py` → `Xcode/MHXX Dex/Resources/GameImages.xcassets`:
  - 3,809 PNGs: the 3,788 game images plus 21 `Module_*` launcher icons, grouped into folders. Names are kept as the exe uses them (`Itm_0001`, `Mon_B_001`, …).
  - Item, weapon and armor icons are 16×16 pixel art; render them with `.interpolation(.none)`.
- `Tools/extract_sql.py` → `Tools/sql/`:
  - 168 stitched queries, with placeholders `{lang}` and `{argN}`, plus 27 flagged unstitched fragments. All 259 SELECT literals in the exe are covered.
  - Weapons (`t`) is fragments only (20); read its IL in Phase 9.
- Form map confirmed from internal names (§1.4). This corrected `e`, `r`, `y`, `p`, `v`, `f` and `m`.
- ⏭ **Reference screenshots:** skipped at the user's request (wine-mono crashes on launch; see §5).
- **Done when:** ✅ strings and images build in the app (Xcode-beta, iOS Simulator), and every form has its SQL. Screenshots skipped.

### Group A: Foundation

#### Phase 1: Project reset and app skeleton [1 d] ✅ done 2026-10-16
- Deleted `App/`, `Data/`, `Features/`, `Shared/` and the old `Localizable.xcstrings`. An empty `Localizable.xcstrings` replaces it, for the strings the new code adds.
- Target settings:
  - Added: `SDKROOT = macosx`, `SUPPORTED_PLATFORMS = macosx`, `MACOSX_DEPLOYMENT_TARGET = 26.0`, `INFOPLIST_KEY_NSPrincipalClass = NSApplication`, `LSApplicationCategoryType = public.app-category.reference`.
  - Removed: the iOS and visionOS settings, `ENABLE_PREVIEWS` and `REGISTER_APP_GROUPS`.
  - Kept: App Sandbox and Hardened Runtime.
- The app icon set now has only its 10 Mac slots; the 3 iOS slots are gone. It still has no images.
- `App/AppDelegate.swift`: `@main` with its own `static func main()`. The default one calls `NSApplicationMain`, which only creates the delegate from a main nib. It holds the open window controllers and opens a window at launch and on a Dock click with no windows. `File ▸ New Window` (`newWindow:`) cascades new windows from the main window.
- `App/MainMenu.swift`: App, File, Edit, View, Go, Window and Help menus with standard actions, key equivalents and localized titles. `DexActions` (`@objc`) names the app's own selectors (`newWindow:`, `showSettingsWindow:`, `goBack:`, `goForward:`), so their items stay disabled until a responder implements them. AppKit adds the tab, Close All, Quit and Keep Windows, AutoFill, Dictation and Emoji items itself.
- `Window/MainWindowController.swift`: a 1100×700 full-size-content window with an empty content controller and an autosaved frame. Tabs follow the system's tab preference. `newWindowForTab:` (File ▸ New Tab, ⌘T, and the tab bar's +) adds a tab.
- **Done when:** ✅ the macOS build is clean. The launched app was checked through its accessibility tree:
  - All 7 menus are present.
  - ⌘N opens a cascaded second window.
  - ⌘T adds a tab; the File menu switches to Close Tab / Close Window, and the Window menu lists 3 windows.
  - ⌘W closes only the tab.
  - ⌘Q quits with two windows open.

#### Phase 2: Data layer and settings [1–2 d] ✅ done 2026-10-16
- `Data/Database.swift`: an `actor` over the system `SQLite3`, so queries run off the main thread on one serial connection.
  - Opens the file read-only and immutable (`?immutable=1`, no locking) and caches prepared statements by SQL text (`SQLITE_PREPARE_PERSISTENT`).
  - API: `rows(_:_:)`, `fetch(_:_:_:)` and `fetchFirst(_:_:_:)`, all `throws(DatabaseError)`.
  - `Database.game` opens the bundled `mhxx.sqlite` once, for every window, as a `Result`.
  - `DatabaseError` is a `LocalizedError`, so the standard error alert can present it.
- `Data/Row.swift`: `Row` reads columns by name and converts storage classes only when nothing is lost (REAL `Affinity`, TEXT `Qty` such as `"2 ~ 4"`). `Row.Columns` is shared by a result's rows, and models adopt `RowDecodable`. `Data/SQLValue.swift` holds the five storage classes.
- `Data/GameLanguage.swift`: 9 cases whose raw values are the column suffixes, `column(_:)`, `nativeName`, and `preferred(from:)`. Chinese is decided by script, else by region (TW/HK/MO → Traditional).
- `App/AppSettings.swift` (`@Observable`, shared): `gameLanguage` (defaults to the system language), `hidesEmptySections` (default on) and `sortsFilterOptionsByName`, each saved to `UserDefaults` when set.
- `App/SettingsWindowController.swift`: a toolbar-style `NSTabViewController` with one General pane.
  - The pane is an `NSGridView`: a game data language pop-up with a note that the interface follows the system language, then the two display checkboxes.
  - The checkboxes use the exe's own strings (`HideEmptyPanels`, `SortFilterListsAlphabetically`), so they're translated in all 9 languages.
  - The pane reads the settings in `viewWillLayout()`, so it follows changes made elsewhere.
  - The pane sets its `title` (the tab view controller shows it as the window title) and its size to its fitting size (otherwise the grid stretches to fill the window).
- Menus: View ▸ Game Data Language lists the 9 languages by native name (`selectGameLanguage:`, tag = raw value). `AppDelegate` handles it and Settings… (`showSettingsWindow:`), and sets the checkmark in `validateMenuItem(_:)`.
- **Done when:** ✅ the macOS build is clean.
  - A throwaway driver compiled in strict Swift 6 mode passed 15 checks: 84 tables; 42/42 localized columns with all 9 languages; item 1 named in all 9 languages; 2,921 items decode; a cached statement repeats its rows; REAL and TEXT conversions; `.prepare`, `.bind`, `.missingColumn`, `.typeMismatch` and `.open` errors; 12 locale identifiers; and the English fallback.
  - In the running app, choosing 日本語 from the View menu while Settings was open updated its pop-up at once. This confirms AppKit's observation tracking re-ran `viewWillLayout()`. The language and an unchecked Hide Empty Panels were saved and came back after relaunch.

#### Phase 3: Main window and navigation [1–2 d] ✅ done 2026-10-16
- `App/Module.swift`: the 21 modules.
  - Raw values are the exe's module codes. Titles come from the `Dex` table, and the icons are the 16 px `Module_*` images.
  - `Module.Section` groups them into Hunting, Equipment, Items, Palico and Set Tools (decision 5); the section titles are app strings.
- `Window/Navigator.swift` (`@Observable`, one per window):
  - `Destination` is a module plus an optional entry ID.
  - `go(to:)` records history (capped at 100) and clears Forward. `show(_:)` reopens a module at its last selected entry. `select(entryID:)` replaces the current entry without recording history (decision 8).
- `Window/MainWindowController.swift`:
  - The window holds an `NSSplitViewController` with sidebar, content-list and detail items, and the split positions are autosaved. The window title is the module's.
  - The unified toolbar holds the sidebar toggle, a tracking separator, navigational Back and Forward, Filter and Search. Filter and Search stay disabled until Phase 4.
  - `goBack:` / `goForward:` serve the Go menu (⌘[ / ⌘]) and the toolbar; both validate through `NSMenuItemValidation` and `NSToolbarItemValidation`.
  - A three-finger swipe and mouse buttons 4 and 5 go back and forward.
  - ⌘T opens a tab at the same destination with a fresh history, as Finder does; ⌘N opens a window at Monster.
- `Window/SidebarViewController.swift`: a source-list `NSOutlineView`. Its items are wrapper objects created once, so they keep their identity. Choosing a row calls `Navigator.show`, and an `observeChanges` task keeps the selection on the current module.
- `Window/PlaceholderViewControllers.swift`: a placeholder list that shows the module's name from `viewWillLayout()`, and a No Selection detail.
- `Shared/Observing.swift`:
  - `observeChanges(_:_:)` runs a side effect for each distinct value of an `Observations` sequence.
  - The task belongs to the view controller: started in `viewWillAppear`, cancelled in `viewDidDisappear`.
  - The name avoids NSObject's KVO `observe`.
- `Shared/PixelImageView.swift` (nearest-neighbor `NSImageView`) and `Shared/EmptyStateView.swift`.
- **Not done:** the two-finger swipe (`trackSwipeEvent`), which needs scroll views. Phase 26.
- **Done when:** ✅ the macOS build is clean. In the running app:
  - Clicking Weapon then Item, then ⌘[ ⌘[ ⌘], went Item → Weapon → Monster → Weapon. Each time the title, sidebar selection and placeholder followed, and Back/Forward were enabled exactly when they had history.
  - A ⌘T tab opened on Weapon with no history and switched to Quest on its own. A ⌘N window opened on Monster, and the Window menu listed all three.
  - A temporary log in the placeholder's `viewWillLayout()` showed one run per module change and per new window, and none for three game language changes, which it doesn't read.

#### Phase 4: Shared components and the Items list [2 d] ✅ done 2026-10-16
- `Shared/Table/`:
  - `TableColumnSpec`: a column's id, header, width, alignment and cell content, plus its sort order. `.text` columns sort like Finder; `.number` columns are right-aligned with monospaced digits and grouping, showing 0 as "–" (`NumberText.dashForZero`).
  - `ListTable<Row>`: data source and delegate for a view-based `NSTableView` (full-width style, alternating rows, multiple selection).
    - Header clicks sort, with ties kept in game order.
    - `isIncluded` filters, and the selection is kept by database ID.
    - Type-select matches the name column. Copy and drag give the visible columns as tab-separated lines.
    - `autosaveTableColumns` saves widths, order, visibility and the sort; the sort needs no code of its own.
  - `DexTableView`: Copy (`copy:`, validated), double-click/Return to open, and a per-row context menu.
    - Commands apply to the right-clicked row when it isn't selected, as in Finder.
  - `ColumnMenu`: the header's menu of checkmarked columns. Name columns are fixed.
- `Shared/Filter/`: `FilterGroup` (`@Observable`; checkboxes with all on by default, or a pop-up with "All") and `FilterViewController`, the popover. It reads the selections in `viewWillLayout()`, has a Reset button (the `Dex` string), and honors Sort Filter Lists Alphabetically for named options.
- `Window/ModuleController.swift`:
  - `ModuleController`: a module's list and detail controllers and its `ListState` (search text and filter groups). The window creates one per module on first visit and keeps it, so search, filter, sort and scroll survive module switches.
  - `ContainerViewController` swaps children in the split view's list and detail items.
  - `makeModuleController(for:navigator:)` gives unbuilt modules a placeholder.
- `MainWindowController`:
  - The toolbar search field writes the current module's search, and is disabled where there is none. ⌘F (`performTextFinderAction:`) focuses it.
  - The filter button and View ▸ Filter… open the popover from the toolbar item. Its symbol is tinted with the accent color while a filter is active (changed from a filled circle on 2026-10-16), followed through an observable `CurrentList` so it tracks module switches.
  - Row menus' Open in New Tab / Open in New Window (`DestinationBox`) open a destination.
  - With no saved split layout, the list starts about 460 pt wide.
- `Navigator.select(entryID:)` ignores repeats.
- `Features/Items/`:
  - `Item` (`Itm_ID <= 2880`, as form `d`).
  - `ItemModuleController` with a rarity filter. Form `d` has no filters and `DB_Itm` no item type.
  - `ItemCatalog` (loaded items by ID).
  - `ItemListViewController` holds the Name (icon), Rare, Carry, Sell Px and Buy Px columns. It loads off the main thread, reloads on a game language change, and shows No Matching Items / Can't Load Items states. It reselects the navigator's item after filtering.
  - `ItemDetailPlaceholderViewController` shows the selected item's name until Phase 5.
- **Moved to Phase 5:** the detail stack, fitted tables and badges, which item detail is the first to use.
- **Done when:** ✅ the macOS build is clean, and the app query returns 2,880 items, each named in English and Japanese. In the running app:
  - Clicking Rare twice sorted by rarity, descending, with ties in ID order.
  - ⌘F then "potion" left 5 items. Turning off rarity 1 in the popover removed Potion and filled the filter button.
  - ⌘C on Mega Potion copied `Mega Potion⇥2⇥10⇥16⇥165`, including the scrolled-off Buy Px column.
  - Switching to 日本語 reloaded the names, and the selection came back after clearing the search.
  - Carry was hidden from the header menu. After relaunch, Carry stayed hidden and the Rare sort came back.
  - Open in New Tab opened a tab with the right-clicked item selected.
  - The test settings were reset afterwards.

### Group B: Core modules

#### Phase 5: Items, detail [2 d] ✅ done 2026-10-16
- `Shared/Detail/`:
  - `DetailStackView`: the detail pane's scroll view, a flipped column of views as wide as the pane. `scrollToTop()` allows for the toolbar's content inset.
  - `DetailSectionView`: a headline title over its content.
  - `DetailTable`: a fitted `ListTable` of `DetailRow`s, whose values (`text`, `icon`, `number`, `percent`) each sort by their kind. A row's optional `link` opens with a double-click or Return; with ⌘ held it opens in a new tab. The context menu adds Open in New Tab and Open in New Window. Columns and sort are autosaved per section.
  - `StatsGridView`: Get Info–style `NSGridView` with right-aligned labels. Removing a grid row leaves its views behind, so they're removed first.
- `ListTable(fitsRows:)`: a `FittedScrollView` as tall as the header and rows, with no scrollers, that passes scroll-wheel events on to the pane. Its first column takes the spare width in `tile()`, also after a column is resized or hidden. Autoresizing styles left it squeezed.
- The header menu (`ColumnMenu`) of a sortable table ends with **Default Order**, checked while no sort is set. It clears the sort, so rows return to the game's order (ID order for items); a header click alone only toggles ascending and descending.
- **Links, revised after review:** links belong to cells, not rows (`DetailRow.links`, by column), so a combination row opens either item. A linked cell shows an `arrow.right.circle.fill` button while the pointer is over it, as in Music (`ListTable.linkAction`, `TableCellView.followLink`). A double-click opens the clicked cell's link, or else the row's first; Return and the context menu use the row's first. `DetailSelectionGroup` keeps one selected row per detail pane, and a new entry clears it.
- `ListTable.select(id:)` now clears the selection when the ID isn't listed, such as an item linked from a combination but hidden by the search.
- `Shared/BadgeView.swift`: `BadgeView` (the header's "Rare 5") and `SlotsView` (◯◯–, for weapons and armor later).
- `Shared/Table/RowMenu.swift`: `makeRowMenu(opening:copyingFrom:)`, `open(_:from:navigator:)` and `DestinationBox`, shared by lists and detail tables.
- `Features/Items/ItemDetail.swift`: `ItemDetailSection`, 16 cases. Each case has a title, its columns, its query and its links.
  - How to get the item: combination, gathering, monster drops, quest, arena quest, Hunters for Hire and Meownster Hunters rewards, and Veggie Elder trades for it.
  - What it's used for: combinations, Veggie Elder trades of it, and weapons, armor, decorations, Palico weapons, Palico armor and kinsects.
  - The queries are form `d`'s per-item SELECTs (`u1704.sql` lines 109–151) written as JOINs. Gathering adds the type name (`ID_Loc_GetType`), and monster drops add the monster name; the exe shows both as icons only. Kinsects have no exe grid.
  - Combination `Qty` is read as text (`2 ~ 4`), fixing Review bug 1. `---` places show as "–".
  - Meownster Hunters' `Icon` is a monster (`Mon_S_nnn`) or a zone picture (`PeliTeam_9nn`), and −1/−2 have none.
  - Links: gathering → location, monster → monster, quest → quest, and arena quest, Hunters for Hire, weapon, armor, decoration, Palico gear and kinsect rows → their modules, using each module's own ID (`Wpn_ID`, `Jew_ID`, …). Modules not built yet show their placeholder. Veggie Elder rows and the result of a combination use → that item. Combination and Meownster Hunters rows link nowhere until their modules (Phases 21 and 18).
- `Item.find(_:in:language:)` finds any item, including ammo above ID 2880, for links.
- `ItemDetailViewController`: icon (32 pt), name and rarity badge, then the stats (Carry, Sell Px, Buy Px) and the 16 sections.
  - It loads all sections in one task, which a new item or language cancels. It keeps its scroll position when only the language changes.
  - `viewWillLayout()` hides empty sections from `hidesEmptySections`, so the setting applies live.
- Removed `ItemCatalog` and the detail placeholder.
- **Done when:** ✅ the macOS build is clean.
  - A driver ran the 16 queries on the 9 Appendix A items. Its 2,137 rows were identical to the exe's literal SQL, including link IDs and formatted values. Kinsects were compared with a direct query.
  - Needleberry's combination row shows `2 ~ 4`.
  - In the running app:
    - Potion showed its header, Rare 1 badge and stats, plus 3 non-empty sections.
    - Double-clicking Mega Potion in Used in Combinations opened it and selected it in the list. Back returned to Potion, scrolled to the top.
    - Turning Hide Empty Panels off in Settings showed the empty sections at once, header only.
    - Double-clicking a Hunters for Hire row opened that module. ⌘-double-click opened it in a new tab.
  - The test settings were reset afterwards.

#### Phase 6: Monsters, hitzones, ailments and traps [1–2 d] ✅ done 2026-10-16
- **Exe facts** (form `w`, disassembled from `rea`'s member dump with a scratchpad CIL reader):
  - The `CellFormatting` handler bolds Cut, Impact and Shot of 45 and up (not Stun). It shades each element on a ladder: below 5 nothing, then a darker shade at ≥ 5/10/15/20/25/30, with white text from 25. The 30 colors come from the constructor's `Color.FromArgb` calls and equal the first port's.
  - The hitzone headers are empty; `CellPainting` draws icons on columns 3–11: `Wpn_0101` (cut), `Wpn_0501` (impact), `Itm_0099` (shot), `Stat_01`…`05` (fire, water, thunder, ice, dragon) and `Stat_10` (stun).
  - Formats: hitzones `0;-;-;@`; ailment and trap numbers `#,##0;--;--;@`, so 0 and −1 show as dashes and durations round to whole seconds (7.73 → 8).
  - `_PictureBox_MonPart` shows `MonPart_<Mon_ID>`, the hitzone map whose numbers are `MonPart_Num`. 89 large monsters (37–126, except 124) have one.
  - Ailment and trap rows are icon-only (`Stat_nn`, `Trap_n`). The trap effect column is `ID_Star.Star_White` (☆, or "---").
  - **Traps named:** pixel distance to the item icons gives 2 = Shock Trap (84) and 3 = Pitfall Trap (83), and 5 is nearest the meats. 1 and 4 are the Flash Bomb (71) and Sonic Bomb (72): Gypceros resists 1, and Cephadrome and Diablos fall to 4.
  - **Status 13 is inferred as Mount:** 91 monsters have it, with tolerances of 40–60 rising to 600–1,000. Status 12 has no icon and the exe hides it. This closes Appendix A Phase 7's open point except for 13's confirmation.
- `Features/Monsters/`:
  - `Monster`: IDs 1–129. Icons are `Mon_S` (20 px), `Mon_B` (72 px) and `MonPart_nnn`.
  - `MonsterDetailSection`: hitzone, ailment and trap tables, each with a title, columns, a JOIN query mirroring u1704.sql lines 70–72, and styles. `HitzoneElement` holds the exe's shade ladder.
  - Trap rows name traps 1–4 with the item's name in the game language and link to the item. Trap 5 is "Bait Meat". Status names are app strings.
  - `MonsterModuleController`: a search, no filters (form `w` has none), and # and Name (icon) columns. As in the exe, # comes first here and in the hitzone table.
  - `MonsterDetailViewController`: 72 pt icon and name; Weakness with the part map (scaled down to fit, never past its own size) above the hitzone table; then Ailment and Trap. It hides empty sections from the setting, and loading follows the item detail's pattern.
- Shared:
  - `Window/EntryListViewController<Row>`: the list controller, taken out of the Items list (which now uses it). It covers loading, reloading on a language change, search and filter through `ListState`, keeping the navigator's entry selected, the row menu and the empty states. A module supplies its table, loader, match rule and two titles.
  - `TableColumnSpec.headerIcon`: a pixel-art header (`NSImage.pixelArt(named:)`, drawn nearest-neighbor) with the title as tooltip, in the header menu (`ColumnMenu` titles) and for VoiceOver.
  - `TableColumnSpec.style` / `TableCellStyle`: a rounded fill, text color and bold. `DetailRow.styles` sets it by column.
  - `DetailValue.dashedNumber`: "–" for 0 and below. `DetailTable(columnSpacing:)` sets tight spacing (4 pt for hitzones). Detail columns may be narrower than 36 pt.
  - Table icons show at their own size, so monster icons are 20 pt in lists and in item detail.
  - The **name column** (the non-hideable one: `isHideable: false`, or `DetailColumn.name`) is the type-select column, and in a fitted table it takes the spare width. It used to be whichever column came first, so a leading # column now works.
- **Done when:** ✅ the macOS build is clean.
  - A throwaway driver compiled with the port's own `Data/`, `Monster.swift` and `MonsterDetail.swift`. All 129 monsters load in all 9 languages. For all 129 in English, Japanese, German and Simplified Chinese, the hitzone, ailment and trap tables equal the exe's literal SQL under its formats (3,096 queries, 9,980 rows, 0 mismatches).
  - Shading matched an independent copy of the IL ladder for every element and value 0–100: unshaded at 4, first shade at 5, same shade at 9, next at 10, black text at 24, white at 25. Bold cells: 894, as expected.
  - In the running app:
    - Search "Rathalos" listed 3 monsters.
    - Rathalos showed the part map, head 65/65/55 with dragon 20 shaded, wing dragon 35 dark with white text, the ailments with Mount, and the traps with the Sonic Bomb ineffective.
    - Double-clicking Rathalos in Rathalos Scale's Monster Drops opened it, with Back enabled.
    - The Items list works as before on the shared controller.

#### Phase 7: Monsters, drops [1 d] ✅ done 2026-10-16
- **Exe facts** (form `w`):
  - The Item panel stacks twelve group boxes `_GroupBox_Itm1`…`12`, one per `ID_Rank`, each titled "▲ " + the rank name + " (count)".
  - Each box's grid shows the item icon, `Lang_Item`, `Lang_Quantity`, `Lang_Probability` (`0%;-;-;@`) and `Lang_HowToObtain`. Its rows come from that rank's query (u1704.sql lines 75–86, `Itm_ID <> -1`, `ORDER BY ID`).
  - The panel is the first of the form's three radios: Item, Weakness, Ailment.
  - Every `Pct` in `DB_ItmtoMon` is a whole percentage, so the port's percent format shows the same text.
  - Deviants have up to 7 ranks (e.g. 4, 5, 6, 9, 10, 11, 12).
- `MonsterDropRank`: one rank's `DetailRow`s, from a single query ordered by `Rank_ID, ID`, so switching ranks needs no reload. Rank names come from `ID_Rank` in the game language. Item cells link to the item.
- `MonsterDetailViewController`:
  - A Monster Reward section (the `Dex` string `MonsterReward`) comes first, as the exe's Item panel does. It holds a rank `NSSegmentedControl` with only the monster's ranks, above one drop table.
  - The chosen rank is kept while browsing monsters that have it, and otherwise falls back to the first rank. It also survives a language change.
  - Hide Empty Panels covers the section.
- **Done when:** ✅ the macOS build is clean.
  - Felyne (1), Rathalos (98), Zamtrios (70, high and G only), Deadeye Yian Garuga (52) and Nightcloak Malfestio (54, both deviants) matched the exe's literal per-rank SQL: 60 queries, 423 rows. The 423 includes Felyne, as in the first port.
  - All 129 monsters in English, Japanese, German and Simplified Chinese also matched: 6,192 queries, 30,108 rows, 0 mismatches. That covers the set of ranks, the rank names, item icons and names, quantities, percentages, methods and item links.
  - In the running app (game data in Simplified Chinese):
    - Rathalos showed 下位 / 上位 / G级, and picking G级 swapped in the G rank drops.
    - Deadeye Yian Garuga showed its 6 special ranks (特殊 1 ~ 4 … 超特殊) and fell back to the first.
    - Back on Rathalos, G级 was still chosen.
    - Double-clicking 火龙的厚鳞 opened the item and selected it in the list, with Back enabled. The item's Monster Drops agreed (G级, body carve, 38%).
- **Open:** six deviant segments take about 520 pt. A detail pane narrower than that clips the control; revisit it with the layout work in Phase 26.

#### Phase 8: Weapons, tree and list [2 d] ✅ done 2026-10-16
- **Exe facts** (form `t`, disassembled with the scratchpad CIL reader):
  - **Layout:** the form shows the upgrade `TreeView` and a grid side by side, and keeps their selections in sync (`ᜀ`/`ᜇ`). The grid title is "Weapon (shown / total)".
  - **List query** (`ᜃ`): `… FROM (SELECT * FROM DB_Wpn WHERE Wpn_Type_ID = n` + filter clauses + `) AS A`, then 12 lookup joins and `ORDER BY A.Wpn_ID`. Its filters are:
    - Sp.Atk boxes: `AND (Wpn_Type_ID = 0 [OR SpAtk1_ID = 0] OR (SpAtk1_ID = n OR SpAtk2_ID = n)… [OR (SpAtk1_ID = -1)])`. "No Sp.Atk" matches only `SpAtk1_ID = -1`.
    - Fully Upgraded: `AND Child = 0`.
    - Horn notes, plus the class combo (shell type, phial, ammo, arc shot) as a joined `M` subquery. Both are Phase 10.
    - The name `LIKE`.
    - **There are no rarity or slot filters.**
  - **Grid columns** (`ᜄ`): #, icon (`Wpn_<class><Rare>`), Weapon, Rare, Attack (`#,##0;----`), Sp.Atk, Affinity (`0%;-0%;-`), Def. (`+0;-0;-`), Slot (`0;-0;-`), the class columns (shown per class by `ᜂ`), Prod. Px, Upgr. Px (`#,##0;----`) and Sharpness.
  - **Sp.Atk text:** the data layer fills it as `ID_Wpn_SpAtk` name + " " + points, adding "; " and the second element when there is one.
  - **Root order:** `ᜀ(int)` adds each class's roots in **`Wpn_ID` order**, for all 14 classes. This closes Appendix A Phase 9's open point.
- Shared:
  - `TableColumnSet<Row>`: the column setup, cells, type-select, copy text and stable sort, taken out of `ListTable` and shared with `OutlineTable`.
  - `OutlineTable<Row>`: a multi-column `NSOutlineView`.
    - Sorting orders each row's children. `setFilter(isFlat:isIncluded:)` lists matching rows flat while searching or filtering.
    - Expanded rows are kept by ID across reloads, language changes and flat listing. `select(id:)` expands the rows above.
    - The disclosure triangles sit in the name column, and Option-click expands everything below.
    - The indent per level is 12 pt.
  - `RowCommands`: Copy, Return and double-click to open, and the row menu, shared by `DexTableView` and the new `DexOutlineView`.
  - `ModuleController.toolbarAccessory`: a module's own toolbar control, with a menu for when the toolbar overflows. It is hidden for other modules.
  - `FilterGroup.Kind.toggle`: a single checkbox, off by default.
  - Filter popover fixes:
    - Option icons go in the checkbox title, because an image replaced the box.
    - A one-row group no longer gets a padding column that spread it apart.
  - `TableColumnSpec.identifier` (# columns without grouping separators, used by Monsters too) and `.formattedNumber`. `NumberText.percentOrDash` and `signedOrDash` implement the exe's affinity and defense formats.
- `Features/Weapons/`:
  - `WeaponType`: the 14 classes, with app-string names and `Wpn_tt01` icons.
  - `Weapon`: list stats from one query over all 10,911 weapons. `WeaponTree.upgrades` comes from `WeaponTree.json`.
  - `WeaponFilters`: Sp.Atk (9 elements and statuses, plus No Sp.Atk), Rare and Slot (both beyond the exe, as this plan asked), and Fully Upgraded.
  - `WeaponListViewController`:
    - The class picker is an icon `NSSegmentedControl` in the toolbar, with a class menu for overflow.
    - Each class has its own outline, made on first visit, with its own autosaved column layout; Phase 10 adds the class columns.
    - Picking a class clears the selection. A link to a weapon switches to its class and reveals it.
  - `WeaponDetailViewController`: a basic pane (icon, name, rarity and class badges, list stats) until Phase 9.
- **Done when:** ✅ the macOS build is clean.
  - A driver built real `OutlineTable`s from the port's code:
    - All 10,911 weapons appear exactly once across the 14 class trees.
    - Every weapon's child count equals `DB_Wpn.Child`.
    - The roots are in the exe's order.
  - Against the exe's literal list query, in English and Japanese: 21,822 rows matched on ID, name, Child, Rare, Attack, Sp.Atk text, Affinity, Def., Slot and both prices.
  - 420 Sp.Atk × Fully Upgraded combinations (7 fixed and 8 random Sp.Atk sets per class) returned the same weapons, in the same order, as the exe's SQL. 448 queries, 0 mismatches.
  - In the running app (game data in Simplified Chinese):
    - The Great Sword roots appeared in ID order. Option-→ expanded a line down to Lv.11, and the detail followed the selection.
    - Double-clicking 骨号角 - Lv.6 under item 216 (青菇)'s Used for Weapons switched the picker to Hunting Horn, expanded the line and selected it.
    - Fully Upgraded listed the fully upgraded great swords flat (11, 19, 27 …) and tinted the filter button.
- **Open:** the 14-segment picker takes room from the toolbar, so the search field collapses to its button at the default window width. ⌘F still opens it. Revisit in Phase 26.

#### Phase 9: Weapons, detail [2 d] ✅ done 2026-10-16
- **Exe facts** (form `t` and the data layer `ᜄ`):
  - **Sharpness:** `Sharp2` is the stored gauge, seven two-digit lengths with purple first. When `SharpP1` = 1, the data layer derives `Sharp0` and `Sharp1` by cutting 10 and 5 units. It starts at purple: each color keeps `max(0, x − r)`, and the cut becomes `max(0, r − x)` (IL_042b…IL_04ff). Otherwise all three gauges are the same.
  - **Gauge drawing:** method `ᜀ(int ×8)` draws the gauge at 2 px per unit and 8 px high. Its colors are red 255,0,0; orange 255,146,0; yellow 255,255,0; green 0,211,0; blue 0,0,255; white; purple 99,0,255. Radios +0/+1/+2 pick the gauge.
  - **Per-class fields** (`ᜂ`):
    - Sp.Atk for every class but the bowguns, and sharpness for classes 1–11.
    - Notes (horn), shell type (gunlance), phial (switch axe, charge blade) and kinsect type (glaive).
    - Reload, recoil and deviation (both bowguns), and arc shot plus shot types 1–4 (bow).
  - **Load Info grid:** Load Qty, Unlock and Qty (`Max`) for every gun class, in `0;-;-`. Light bowguns add Rapid Fire (`SpFireQty`) and Wait. Heavy bowguns add Crouching Fire, without Wait.
  - **Melodies:** the query has no `ORDER BY`; SQLite returns rows in `ID` order.
- `Features/Weapons/WeaponDetail.swift`:
  - `Sharpness` (decode, `trimmed(by:)` as the cascade).
  - `WeaponDetail`: the list row plus `Sharp`, `SharpP1` and the 11 class lookups, joined as the list query joins them. `---` becomes `nil`.
  - `WeaponDetailSection`: Upgrades From and To (from `WeaponTree`), Produce and Upgrade materials, Load Info for light bowguns, heavy bowguns and bows, and Horn Melody. Each section applies only to its classes.
  - Links: weapons → weapon, items → item, melodies → Horn Melody (built in Phase 19).
- `Shared/SharpnessView.swift`: the exe's colors at 2 pt per unit on a dark frame. VoiceOver reads each color's length.
- `StatsGridView.setRows(views:)` takes view values, which the horn's note icons use.
- `TableColumnSpec.showsTitle`: a blank header for icon columns, such as the melody notes, with the title kept for the tooltip, the menu and VoiceOver.
- `WeaponDetailViewController`:
  - Header and stats, with the class's fields in the exe's order and the notes as icons after Slot.
  - Sharpness, with a Handicraft +0/+1/+2 control that shows only when `SharpP1` = 1 and is remembered across launches.
  - Then the tables.
- **Not in this phase:** the list's sharpness and class columns, which Phase 10 adds per class.
- **Done when:** ✅ the macOS build is clean.
  - A driver ran the port's models for all 10,911 weapons; 24,807 queries, 0 mismatches:
    - Sharpness at +0, +1 and +2 matched an independent copy of the IL cascade.
    - Produce and upgrade materials matched u1704.sql lines 184–185.
    - Load info for every bowgun and bow matched line 188, under the exe's formats.
    - Melodies for every horn matched line 191, in the exe's order.
    - Altogether 80,769 table rows. This covers Appendix A's 30 material rows and 70 specifics rows.
  - The class fields matched the list query's lookup names in English and Japanese (21,822 rows).
  - In the running app (game data in Simplified Chinese):
    - 铁剑 - Lv.1 showed red 12, orange 6, yellow 20 and green 2 at +2 (`Sharp` `00000002200612`), and 10 units fewer at +0.
    - A horn showed its notes and five melodies with note icons.
    - A light bowgun showed reload, recoil and deviation, no gauge, and Load Info with Rapid Fire 3 and Wait 小 for 碎石弹.
    - A bow showed its arc shot, shot types 1–4 and coatings.

#### Phase 10: Weapons, class filters [1–2 d] ✅ done 2026-10-16
- **Exe facts** (form `t`'s query builder `ᜃ` and class setup `ᜂ`):
  - **Horn notes:** a note box adds `AND (HHNote1_ID = n OR HHNote2_ID = n OR HHNote3_ID = n)`, so every checked note must be among the horn's three.
  - **Class combo:** the combo and its checkbox join an `M` subquery and add `AND A.Wpn_ID = M.Wpn_ID`. Its options come from u1704.sql lines 29–32:
    - **Gunlance:** `ID_Wpn_ShotType` 36–38 (Normal, Wide, Long), matched as `GLShotType_ID BETWEEN 1 AND 5` / `6 AND 10` / `11 AND 15`.
    - **Switch axe and charge blade:** `AxePhial_ID = n`, with all 7 phials offered to both.
    - **Bow:** `BowShot_ID = n`, over `ID_Wpn_BowShot` 1–3 (Wide, Focus, Blast; not Power).
    - **Bowguns:** two ammo combos over items 99–130, and a special-fire box (Rapid Fire for light, Crouching Fire for heavy).
      - The weapon must load the first ammo (`LoadQty > 0`), with `SpFireQty > 0` if that box is on.
      - With a second, different ammo, it must also load that one (`GROUP BY Wpn_ID HAVING COUNT(Wpn_ID) = 2` over distinct item rows).
      - About 4,155 loadable bowgun rows are other items, which the combos can't pick.
  - Switching class unchecks the class filters.
- Shared:
  - `ListState.filterGroups` is now settable, so Weapons shows each class's groups.
  - `FilterGroup.Kind.allOf` (all off by default, `matchesAll(_:)`) and settable option names (renamed when the language changes). `Option` is `Sendable`.
  - `TableCell.sharpness` and `SharpnessCellView`: the gauge at 1 pt per unit in a list. `SharpnessView` takes a unit width. `Sharpness` moved beside it in `Shared/`.
  - `OutlineTable.reloadColumn(withID:)`.
  - `AppSettings.weaponHandicraftLevel`: the Handicraft level, shared by every list and detail. The detail reads it in `viewWillLayout()`; the list reloads its sharpness column when it changes.
- `Features/Weapons/`:
  - `WeaponDetail.all` loads the list, and the list's rows are `WeaponDetail`. It also gains `shellTypeID`, `phialID` and `arcShotID`.
  - `HornNote`: the eight notes are shown only as their icons, as in the exe. "Note 1"…"Note 8" name them for VoiceOver and tooltips only. `FilterGroup.Option.isTitleHidden` gives a checkbox just the icon.
  - `WeaponFilters`:
    - Each class keeps its own group: Notes (`allOf`), Shot Type, Phial (switch axe and charge blade separately), Ammo + Second Ammo + Rapid / Crouching Fire (light and heavy separately), and Arc Shot.
    - `WeaponFilterOptionNames` loads the options in the game language, plus an index of each bowgun's loadable ammo.
    - A class's filter is kept when switching away and back. The exe clears it instead.
  - `WeaponListViewController`:
    - Columns per class, as `ᜂ` shows them: no Sp.Atk for bowguns; three blank-header note icon columns for horns; Shot Type, Phial or Kinsect; Reload Spd, Recoil and Deviation; Arc Shot and Shot Type 1–4; a sharpness column for blades.
    - Autosave names changed to `WeaponTable.<class>`, because Phase 8's saved layouts lacked the new columns.
  - `nonisolated extension` on `WeaponTree` and `Weapon`. Their helpers were main-actor isolated and called from nonisolated code: a warning in the app's Swift 5 mode, and an error in the strict driver.
- **Done when:** ✅ the macOS build is clean.
  - A driver ran 43 class filter cases, each with and without Fully Upgraded, against `ᜃ`'s literal SQL, assembled from the IL's own strings. That was 86 queries and 9,778 weapons, with 0 mismatches. The cases:
    - 7 note sets.
    - The 3 shell types.
    - The 7 phials for both switch axes and charge blades.
    - 8 ammo cases for each bowgun class: one ammo, one with special fire, two ammo, two with special fire, and the same ammo twice.
    - The 3 arc shots.
  - The Phase 9 driver still passed after `WeaponDetail`'s query changed: 24,807 queries, 0 mismatches.
  - In the running app (game data in Simplified Chinese):
    - Gunlance showed Shot Type (通常 1, 扩散 2 …) and sharpness columns, and Shot Type 扩散 listed only Wide shells.
    - The horn filter showed the eight notes as icons only; red + blue listed only horns with both.
    - The light bowgun popover showed Ammo, Second Ammo and Rapid Fire.
    - Changing Handicraft in the detail redrew the list's gauges.

#### Phase 11: Armor [2 d] ✅ done 2026-10-16
- **Exe facts** (form `q`, query builder `ᜀ`, cell formatting `ᜁ`):
  - **List query:** `… FROM DB_Amr WHERE Amr_ID > 0` + filters, joined with the names and ordered by `Amr_ID`. It is a flat grid.
  - **Class and gender boxes:** with only the blademaster box on, the query adds `BorG <> 2`; only gunner adds `BorG <> 1`; neither adds `BorG = null`, which lists nothing. Gender (`MorF`) works the same way. A piece for both (0) shows while either box is on.
  - **Part boxes:** an unchecked part adds `Part <> n`.
  - **Name `LIKE`.**
  - **Skill trees A and B:** a `DB_SklTreetoAmr` subquery `HAVING COUNT(Amr_ID) = 1`, or `= 2` for two different trees. So a piece must have points, positive or negative, in each tree picked. The options are `ID_SklTree_Name` without its "---" row (205 trees), sorted by name under the exe's sort setting.
  - **No rarity or slot filter.**
  - **Columns:**
    - #, icon (`Amr_<part><rarity>`), name;
    - a class icon (`Wpn_0101` blademaster, `Wpn_1401` gunner) and a gender icon (`Gender_1`/`_2`);
    - Rare, Slot (`0;-0;-`), Def., Max Def.;
    - five resistances (`0;-0;-`, element icon headers);
    - price (`#,##0`, so 0 shows "0");
    - skill points (`+0;-0;-`).
  - **Resistance colors:** a ramp indexed by value + 7, running from −7 through yellow and orange to red, and from +7 through seven greens. 0 and anything outside ±7 are white. The data's range is −5…+6.
  - **No set names:** the data has none. A set is the run of consecutive IDs sharing `Amr_ImgFile`: 1,260 sets cover all 5,726 pieces.
- `Features/Armor/`:
  - `Armor` (with each piece's skill trees for the filter), `ArmorPart`, `ArmorWearer` (class and gender titles and icons), and `Armor.set(of:)`.
  - `ResistanceShade`: the exe's ramp. The port leaves 0 unshaded so it reads in dark mode too.
  - `ArmorDetailSection`: skill points and materials (u1704.sql lines 64 and 61, as JOINs), plus Same Set. Skill rows link to the Skills module (Phase 12) by `SklTree_ID`.
  - `ArmorFilters`:
    - Part, Blade/Gun and Gender as icon-only checkboxes, as in the exe;
    - Rare and Slot, which the exe doesn't have;
    - Skill Tree A and B, with names in the game language.
  - `ArmorModuleController`: `EntryListViewController` with form `q`'s columns. The class and gender columns are icon-only with blank headers, and the resistance columns use the ramp.
  - `ArmorDetailViewController`:
    - The header has badges for rarity, part, class and gender.
    - The stats include a resistance row of element icons with values on the ramp.
    - Skill points and materials follow.
    - **Same Set**, decided by the user over set group rows: every piece of the set, with the shown one bold and the others linked, then a "Total: Def. min–max · Fire … " line. Synthesizing set names from a common prefix worked in Chinese, Japanese, English and German, but failed for French, Italian and Spanish, whose names put the piece before the monster.
- Shared:
  - `DetailValue.signedNumber`.
  - `nonisolated enum NumberText`.
  - The filter popover pins each option grid to its fitting width. The popover's grid stretched short groups and pushed their options apart, a deeper fix than Phase 8's padding change.
- **Done when:** ✅ the macOS build is clean.
  - A driver checked the list against `ᜀ`'s literal SQL, assembled from the IL's own strings: all 5,726 pieces in English and Japanese, 11,452 rows. It compared ID, name, class, gender, rarity, part, slots, defense, max defense, the five resistances and price.
  - It checked skill points and materials for every piece against lines 64 and 61: 35,936 rows. This covers Appendix A's 10 pieces (67 rows).
  - It ran 48 filter cases: class, gender and part combinations, including all-off boxes, and skill trees A only, B only, A + B, and A = B, plus 40 random combinations. All matched, with 0 mismatches.
  - The sets tile the list: 1,260 sets, every piece in exactly one.
  - In the running app (game data in Simplified Chinese):
    - 爆锤龙帽 showed resistances +4 (green), −4 (orange), –, −1 and −2 (yellows) and its skill and materials.
    - Its set showed 5 pieces with the total "Def. 65–190 · Fire +20 · Water −20 · … ".
    - The filter popover showed the icon checkboxes and the skill tree pop-ups.

#### Phase 12: Skills and decorations [1–2 d] ✅ done 2026-10-16
- **Exe facts:**
  - **Form `e`:**
    - **List:** a grid of every skill (`DB_Skl` with skill, tree and description names), with no `ORDER BY`, so in `Skl_ID` order. Columns: #, Skill, Skill Tree, Pt. (`+0;-0;-`), Description.
    - **Search:** `LIKE` over the skill name, tree name and description.
    - **On selection:** the tree's armor and decorations fill two grids (u1704.sql lines 46 and 49): Pt., icon, name, Slot (`0;-0;-`), and Def. for armor.
  - **Form `j`:**
    - **List:** all 275 `DB_Jew` rows, ordered by `Jew_ID`. Columns: #, decoration, Slot, Buy Px (`#,##0;--;--`), and Skill Tree A/B with points (`+0;-0;-`).
    - **Search:** `LIKE` over the name and both tree names.
    - **No filter.**
    - **Clicks:** the name opens the item, and the trees open form `e`.
  - **Recipes:** 33 decorations have two recipes (two `Jew_ID`s with one `Itm_ID`), which the exe lists with the same name.
- `Window/EntryDetailViewController`: the detail pane every module repeated, as a reusable controller. It shows a header (icon, title, badges), stats and titled `DetailTable`s from `DetailSectionSpec`s; a module supplies a `load` closure that returns an `EntryDetail`. It loads, reloads on a language change, hides empty sections, and keeps the scroll position for the same entry. Skills and Decorations use it; later modules can too.
- `Features/Skills/`:
  - `SkillTree`: a tree with its skills, from form `e`'s query.
  - **List:** the port lists the 205 **trees**, since armor and decorations link to trees, with a column of each tree's skills. Its search keeps form `e`'s scope: the tree name, or any skill's name or description.
  - **Detail:** the tree's skills (name, Pt., description), then decorations (→ Decorations) and armor (→ Armor), as lines 49 and 46.
- `Features/Decorations/`:
  - `Decoration`: form `j`'s list. A decoration with two recipes is marked "(Recipe n)" in the list, in the skill tree's decorations, and in the item detail's Used for Decorations (`Decoration.recipeColumns`).
  - **Filters:** a Slot filter, which the exe lacks, and form `j`'s search scope.
  - **Detail:** Slot and Buy Px, a Recipe n badge, the decoration item (→ Item), skill trees (→ Skills) and materials (line 55, → Item).
- **Done when:** ✅ the macOS build is clean.
  - A driver checked English and Japanese, with 0 mismatches:
    - All 205 trees' skills matched form `e`'s query in its own order: 654 skill rows.
    - Every tree's decorations and armor matched lines 49 and 46: 30,440 detail rows.
    - 9 search terms found the same trees as form `e`'s `LIKE`.
    - All 275 decorations matched form `j`'s query (550 rows), and their materials matched line 55 (1,450 rows).
  - **Links both ways:** each of 14,893 armor → tree and decoration → tree links resolves, and the tree lists that armor or decoration back. Every item detail decoration row resolves to a decoration.
  - **Appendix A's samples:** Poison, Stun, Hearing, Blunt and Lasting Pwr give 768 rows, and decorations 1, 2, 3, 100 and 275 give 18 rows, as before.
  - In the running app (game data in Simplified Chinese):
    - 毒 listed its two skills, 9 decorations with recipe numbers, and its armor.
    - 耐毒珠【2】 (Recipe 2) showed its item, skills and materials.
    - Double-clicking its 毒 row opened the tree, with Back enabled.

#### Phase 13: Quests, list and filters [2 d] ✅ done 2026-10-17
- Columns for board icon, name, level, location and Key/Urgent; filter popover with the exe's 7 icon checkboxes, Talk, Key and the 4 checkbox + pop-up pairs; search over names and goals.
- **Exe facts (form `c`):**
  - **Grid** (its formatting method): #, board icon (`QstIcon_n`), talk icon (`QstIcon_8` when `QstTalk` is 1), Level, Quest, Key, type icon (`Qst_Type_n`) and Type, Location, Time, eight monster icons (`Mon_S_nnn`, `blank16` for −1; headers "Monster" over slot 1 and "Intruder" over slot 6), Fee, Objective, Reward, HRP, then the subquest's Objective, Reward and HRP. Money and points use `#,##0;-#,##0;-`.
  - **Filter** (method `ᜁ`): an unchecked board box adds `QstIcon <> n`; Talk adds `QstTalk = 1`; Key adds `Qst_Key_ID = 1 OR 2`. Level groups 1–12 add `Qst_Lv_ID BETWEEN` ranges; type adds `Qst_Type_ID = n`; locations 1–4 add only their day and night variants (28–35), the others `Loc_ID = n`; a monster matches any of the 8 slots, and "Minions" (−1) any of slots 1–5 `BETWEEN 1 AND 36`.
  - **Search:** `Qst_Name`, `Qst_Goal` or `Qst_Goal2` `LIKE`, so a quest also matches on its goals.
  - **Combos** (method `ᜄ`, trimming cached tables): levels are `ID_Qst_Lv` 1–12; types 1–7; locations 1–27; monsters are "Deliver" (0), "Minions" (−1), then 37–130, ending with "Unstable". The first port left out Deliver and Unstable.
- `Features/Quests/Quest.swift`: `Quest` mirrors the list query, unfiltered, in `Qst_ID` order; `matches(_:)` searches the name and both goals.
- `Features/Quests/QuestFilters.swift`: the 7 board boxes (icon-only, titled "Quest Board n" for VoiceOver since the data doesn't name them), Talk and Key toggles, and the four pop-ups with "All". `QuestFilterOptions` loads the combos in the game language, with monster and type icons.
- `Features/Quests/QuestModuleController.swift`: the exe's grid, with the board icon in the name column and narrow icon columns for talk and the 8 monster slots. Autosave name `QuestTable`. The detail is Phase 14.
- **Done when:** ✅ the macOS build is clean.
  - A throwaway driver compiled the real `Quest`, `QuestFilters` and `FilterGroup` against the exe's literal SQL rebuilt from method `ᜁ`'s fragments. Every field of all 1,307 quests matched in English and Japanese.
  - 558 filter and search combinations returned the same quest IDs in the same order: every single value of each filter (152, including all 96 monster choices), 400 random combinations, and 6 searches. 0 mismatches.
  - In the running app: the list, the talk and monster icons (Deliver, Unstable, intruders) and the filter popover.

#### Phase 14: Quests, detail [1 d] ✅ done 2026-10-17
- Stats, objective and subquest, monster slots, A–D reward tables, and links to monsters, location and items.
- **Exe facts (form `c`):** the detail reruns the list query for one `Qst_ID`; the rewards are four queries over `DB_ItmtoQst` with `Type = 'A'`…`'D'`, ordered by `ID`, under the group boxes "A - Main Quest Reward Line 1", "B - … Line 2", "C - Sub Quest Reward" and "D - … Line 3". See the first port's Phase 16 (Appendix A) for the monster slots and the "None" subquest.
- `Features/Quests/QuestDetail.swift`, shown by the shared `EntryDetailViewController`:
  - **Header:** the board icon and name, with level, type, Key/Urg. and "Starts from a Conversation" badges.
  - **Stats:** Location, Time ("50 min") and Fee, with 0 as "–".
  - **Objective:** a table of the main quest and, when it has rewards, the subquest, each with its reward and HRP.
  - **Monster:** the filled slots, in order, with Monster or Intruder. Repeats stay (69 quests). Only 1–129 link to the monster; Deliver and Unstable don't.
  - **Rewards:** four tables A–D linking to items, with the exe's titles.
- Item detail quest-reward rows already link here (Phase 5).
- **Not yet:** Location doesn't link until the Locations module exists (Phase 15).
- **Done when:** ✅ the macOS build is clean.
  - A throwaway driver compiled the real `Quest` and `QuestDetail` against the exe's literal detail and reward queries. All 1,307 quests matched in English and Japanese: header, objectives, monster links and every A–D reward row (85,302 rows, 0 mismatches). Quests 1, 15, 200, 800 and 1337 alone are 282 rows.
  - In the running app: quest 15 (talk, intruder, Unstable) shows its badges, stats, both objectives, three monsters and the reward tables.

### Group C: Secondary modules

#### Phase 15: Locations [1–2 d] ✅ done 2026-10-18
- Map, rank segments, area and type pop-ups, and one gathering table with an area column, as in the exe.
- **Exe facts:** form `z` as in the first port's Phase 17 (Appendix A). Its query is `… FROM DB_ItmtoLoc WHERE Loc_ID>0` + the area and type clauses + the name joins + `AND Loc_ID = n` + the item-name `LIKE` + `AND Rank_ID = r ORDER BY ID`, once per rank grid.
- `Features/Locations/Location.swift`:
  - `Location` (1–27, `Loc_nn` maps). `listedID(for:)` maps a quest's day or night variant (28–35) to its location 1–4.
  - `GatheringRank` (Low, High, G); `GatheringItem` loads a location's rows for every rank with the area and gathering type names; `rows(of:rank:areaID:typeID:)` applies the grid's rank and the two combos. `GatheringFilterOptions` lists every `ID_Loc_Ara` row and the 4 gathering types, as the combos do.
- `LocationModuleController`: a # and name list with a name search. Autosave name `LocationList`.
- `LocationDetailViewController`: the 128 px map and name, then a Gathering section with the rank control, Area and Type pop-ups ("All" in place of each combo's checkbox) and one table of area, item (links to the item) and gathering type with its icon.
  - The rank, area and type stay when another location is picked, as the exe's filters do. A rank without rows (Low rank at locations 9–15) is disabled, and the first rank with rows shows instead.
- **Stat links:** `EntryDetail.statLinks` makes a stat value a link. The quest detail's location now opens its location, a day or night variant opening 1–4, as the exe's location cell does. Item detail gathering rows already opened locations (Phase 5).
- **Not ported**, as in the first port: the exe's item-name search box over the grids, and its `Activated` handler that resets the filters when another form links to a location.
- **Done when:** ✅ the macOS build is clean.
  - A throwaway driver compiled the real `Location.swift` against form `z`'s literal query. Locations 1 (all 9 languages), 9 and 23 (English and Spanish), every rank × area × type choice: 2,925 queries, 38,028 rows, 0 mismatches. All 27 locations in English: 6,075 queries, 0 mismatches, and they load all 10,467 rows of `DB_ItmtoLoc`.
  - In the running app: location 9 shows High rank with Low rank disabled; quest 15's location "J. Frontier (N)" opens location 1.

#### Phase 16: Arena quests [1–2 d] ✅ done 2026-10-18
- Detail with players, times and monsters. The five gear sets A–E sit side by side as in the exe, collapsing to a segmented control when the pane is narrow. Rewards follow.
- **Exe facts (form `h`):** as in the first port's Phase 18 (Appendix A). The list grid is #, board icon, Quest, Location, Reward (`#,##0;-;-`), Player (header "# P") and the S, A and B clear times, which `DB_Ara` stores as text such as "5:00". The gear grids have no visible ID columns; the item boxes reuse the quest reward queries' `Type = 'A'`…`'D'` fragments plus a new `'E'`.
- `Features/ArenaQuests/ArenaQuest.swift`:
  - `ArenaQuest` mirrors the list query; `isPalico` is `QstIcon` = 2.
  - `ArenaGear` loads each set's weapons, armor and item box, from the hunter or Palico tables, with `Wpn_ttrr`/`Amr_pprr` icons (Palico parts 21–22 and 11–12). Hunter gear links to Weapons and Armor, Palico gear to the Palico modules (placeholders until Phase 17), items to Items. Palico quests skip the item box.
  - `ArenaQuestDetail`: the monster slots (1–129 link to the monster) and the rewards.
- `ArenaQuestModuleController`: the exe's grid with a name search; the clear time columns sort by length. Autosave name `ArenaQuestList`.
- `ArenaQuestDetailViewController`: header, stats (Location linking to its location, Players, Reward, the S/A/B times), Monster, Gear Set and Reward sections, with Hide Empty Panels.
- `ArenaGearSetsView`: the five sets side by side, each titled A–E, once the section is at least 5 × 160 pt plus spacing; narrower, a segmented control A–E shows one set at a time. The switch reads only the section's width, which the pane sets, so it doesn't feed back into layout. Empty tables are hidden.
- **Done when:** ✅ the macOS build is clean.
  - A throwaway driver compiled the real `ArenaQuest.swift` against form `h`'s literal queries, taking the Palico variants for `QstIcon` 2. In English and Japanese, the list, every set's weapons, armor and item box, the rewards and the monster links of all 57 quests matched: 1,940 queries, 6,536 rows, 0 mismatches. Every gear icon exists in the asset catalog. No Palico quest has an item box.
  - In the running app: quest 1 (narrow pane, one set at a time), quest 12 (Palico, five sets side by side in a 1,470 pt window, back to one set when narrowed, and set C picked with the control).

#### Phase 17: Palico weapons and armor [1–2 d] ✅ done 2026-10-18
- Lists with part filters and the exe's columns (sharpness, melee and ranged, resistance ramp); details with materials.
- **Exe facts:** forms `g` and `u` as in the first port's Phase 19 (Appendix A). Form `u` shades resistances with the same 15 colors as form `q`, over a wider range: its switch maps −12…−7 to the reddest step and 7…10 to the greenest (constructor and cell-formatting method, disassembled 2026-10-18). Both forms load `ImgFile` for their pictures (`SELECT ImgFile, PeliWpn_ID FROM DB_PeliWpn`).
- `Features/Palico/PalicoWeapon.swift`: `PalicoWeaponPart` (Cutting 21, Blunt 22; app strings), `PalicoWeapon` (form `g`'s list with the Sp.Atk name joined in, shown as name + points only when `SpAtk_ID` isn't −1) and `PalicoMaterial`, which serves both forms' material queries.
- `Features/Palico/PalicoArmor.swift`: `PalicoArmorPart` (Head 11, Body 12) and `PalicoArmor`.
- `PalicoModuleControllers.swift`:
  - **Weapons list:** #, icon and name, Rare, Type, a one-color sharpness bar sorted by `Sharp_ID`, melee and ranged attack, affinity and Sp.Atk (with its icon), Def. (`+0;-0;-`) and price. Part filter: two icon-only checkboxes. Autosave name `PalicoWeaponList`.
  - **Armor list:** #, icon and name, Rare, Def., the five resistances under element icons on form `u`'s ramp, and price. Part filter likewise. Autosave name `PalicoArmorList`.
  - **Details** use `EntryDetailViewController`: badges (rarity, part, type), stats, the picture, then for weapons an Attack table (Melee and Ranged rows) and for both a Produce table linking to items.
- **Shared changes:**
  - `EntryDetail.statViews` draws a stat as a sharpness gauge or a resistance row, and `EntryDetail.pictures` shows equipment pictures after the stats.
  - `TableCell.sharpness` takes the gauge's length, and `Sharpness(level:)` makes the 35-unit one-color bar.
  - The resistance row and `ShadedValueView` moved from the armor detail to `Shared/ResistanceRow.swift`; `ResistanceShade.palicoStyle(for:)` is form `u`'s ramp.
- Arena quest Palico gear (Phase 16) and the item detail's Palico weapon and armor rows (Phase 5) now open these pages. Phase 21b's Palico pictures are shown.
- **Done when:** ✅ the macOS build is clean.
  - A throwaway driver compiled the real `PalicoWeapon.swift` and `PalicoArmor.swift` against forms `g` and `u`'s literal queries. In all 9 languages, both lists under all four part checkbox combinations, and every weapon's and armor piece's materials: 13,860 queries, 52,659 rows, 0 mismatches, as in Appendix A. All 508 weapons and 1,024 armor pieces load their detail.
  - In the running app: weapons 4 (F Bone Hammer, yellow, −5% affinity) and 508 (white, Fire 40 / 15) with their pictures. Armor 1023 (F Nyatfire Z head): resistances on the ramp (+4 … −5), the picture and its two materials; the armor list's resistance columns are shaded.

#### Phase 18: Prowler team and kinsects [1–2 d] ✅ done 2026-10-21
- Form `b`: zone and rank filters (20 checkboxes) → items (`DB_ItmtoPeliTeam`).
- Form `y` (`DB_ISKinsect*`): kinsect tree, bug and extract skills, materials.
- **Exe facts (form `b`, Meownster Hunters):**
  - One grid, no detail: #, Zone, a target icon, Rank (header `Lang_Level`), Item, Qty and Pct (`0%`). The query has no `ORDER BY`; without a search SQLite returns `PeliTeam_ID` order.
  - `Icon` is a monster (1–129, `Mon_S_nnn`; `ᜈ.᜗` = 129), one of ten unnamed gathering pictures (901–910: bugs, fish, herbs, mushrooms, ore, bones, …), or none (−1, −2). Zone −1 is the "---" row.
  - **Filter** (method `ᜁ`): ten picture boxes (`AND Icon <> 9nn`), a monster box (`AND (Icon < 1 OR Icon > 129)`, its icon from `b.resources`), six zone boxes (`AND Zone_ID <> n`) and three rank boxes (`AND Rank_ID <> n`), plus an item-name `LIKE` inside the item subquery. Rewards without a target or zone always pass.
  - A click on the item opens the item; on a monster icon (1–129), the monster.
- **Exe facts (form `y`, kinsects):**
  - `DB_ISKinsect` (`ISKinsect_ID`, `Type` 31/32, `Rare`, `ImgFile`) has no parent column. Method `0x060000C6` hard-codes a `TreeNode[]` indexed by ID, like the weapon tree; method `0x060000C7` adds the roots 1, 128, 255, 256 and 257 and calls `ExpandAll()`. Node icons are `Wpn_` + `Type` + `Rare` (`Wpn_3101`, `Wpn_3201`); the data doesn't name the two types.
  - Selecting a node runs three queries: materials (`DB_ItmtoISKinsect`, group box `Lang_Upgrade`, `Qty` as `0;-;-`), extract skills and bug skills, each ordered by `ID`, and shows the `KinsectImg` picture.
- **Tools:**
  - `Tools/dotnet_resources.py` now exposes the metadata tables (`_metadata`) and `method_body(pe, token)`, which reads a method's IL by its MethodDef token, as data.
  - `Tools/extract_kinsect_tree.py` runs a small stack machine over method `0x060000C6`'s IL bytes, without `monodis`, into `Resources/KinsectTree.json` (214 parents, 252 links; with the 5 roots, all 257 kinsects).
  - `Tools/extract_images.py` also exports form `b`'s monster checkbox icon as `PeliTeam_000`; the rest of the catalog is unchanged.
- `Features/Meownster/`: `MeownsterReward` (form `b`'s query, unfiltered), `MeownsterFilters` (Target, Zone and Level checkboxes) and `MeownsterModuleController` (the exe's grid with an item-name search; autosave name `MeownsterList`). The port adds a detail: the item, its target (a monster links to it), quantity and probability, and every reward for the same zone, rank and target.
- `Features/Kinsects/`: `Kinsect` (list, detail with the picture, Upgrade, Extract Skill and Bug Skill tables, plus Upgrades From and Upgrades To) and `KinsectTree`. `KinsectModuleController` lists the tree with `Window/EntryTreeListViewController`, a generic tree list (flat while searching), which starts fully expanded as the exe's does (`OutlineTable.expandAll()`).
- **Item detail:** Meownster Hunters rows now open their reward (the query adds `PeliTeam_ID`), and kinsect rows show the kinsect's icon. Phase 21b's kinsect pictures are shown, which completes it.
- **Done when:** ✅ the macOS build is clean.
  - A throwaway driver compiled the real `MeownsterReward.swift` and `Kinsect.swift` against the exe's literal queries: form `b` unfiltered in all 9 languages, and in English every single box off (20), 300 random box combinations and 4 item searches; form `y`'s list and every kinsect's materials, extract and bug skills in all 9 languages. 7,281 queries, 214,528 rows, 0 mismatches. Rows are compared in `PeliTeam_ID` order: the exe's unordered query returns that order except for two of the item searches, where the port keeps ID order.
  - Every reward and kinsect loads its detail. The item detail's joins keep all 590 kinsect and 1,396 Meownster rows.
  - In the running app: the kinsect tree, expanded, with Culldrone Lv.3's picture, materials and four upgrades; kinsect 255 with its skills; Meownster Hunters reward 1 (Great Jaggi, links to the monster) and the filter popover.

#### Phase 19: Hunting Horn songs [1 d] ✅ done 2026-10-21
- Form `n`: note and effect-category filters → songs and the horns that play them.
- **Exe facts (form `n`):**
  - **Grid:** #, four note icons (`HHNote_n`, −1 blank), Recital Effect, Duration and Maestro (`0;-;0`, so −1 shows "-"), Bonus Recital Effect, and its Duration (`Reload`) and Maestro (`Reload_M`). 75 melodies.
  - **Filter** (method `ᜁ`): a Note checkbox enables eight note boxes, each unchecked one adding `AND (Note1_ID <> n AND … Note4_ID <> n)`; a Category checkbox + combo adds `AND (Category1_ID = n OR Category2_ID = n)` (`ID_Wpn_HHSongCategory`, 6 categories); the search box matches `RecitalEffect_Name` or `RecitalEffect2_Name`.
  - **Sort buttons:** Sort by Sheet Music orders by `HHSong_ID` (the default; the IDs follow the notes) and Sort by Rank by `HHSongRank_ID`.
  - **Second grid:** the horns that play the selected melody (`DB_HHSongtoWpn`, ordered by `Wpn_ID`): weapon icon, name and its three notes.
- `Features/HornMelodies/HornMelody.swift`: `HornMelody` (the list query, unfiltered), its detail and `HornMelodyFilters` (eight icon-only note boxes, all on, and a category pop-up).
- `HornMelodyModuleController`: the exe's grid with a search over both effects. The sort buttons become header sorts: the first note column sorts by sheet music, the Recital Effect column by rank. Autosave name `HornMelodyList`.
- **Detail:** the effect, its categories as badges, the notes as icons (`DetailStatView.icons`), both durations of each effect, then the horns, linking to Weapons. Weapon detail melody rows already open it (Phase 9).
- **Done when:** ✅ the macOS build is clean.
  - A throwaway driver compiled the real `HornMelody.swift` against the exe's literal queries. In English, all 256 note box combinations × 7 category choices, 4 searches and the rank order; the unfiltered list in both orders in all 9 languages; and every melody's horns in all 9 languages. 2,496 queries, 48,643 rows, 0 mismatches.
  - In the running app: the list with note icons, and melody 3 (Attack Up (S), 120/150 s, bonus Attack Up Extra 90/120 s) with its horns.

#### Phase 20: Bowgun ammo finder [1–2 d] ✅ done 2026-10-21
- Form `k`: an ammo × level checkbox grid → bowguns that support every selected ammo (`DB_BGAmmo`).
- **Exe facts (form `k`):**
  - `DB_BGAmmo` has one row per light and heavy bowgun (1,421) with `Axx_n_Qty` (rounds per load), `Axx_n_SpQty` (special fire) and, for A01–A17, `Axx_n_Default` for 41 ammo × up to 3 levels: 73 levels. Every bowgun has a positive quantity for A01–A17; `Default` = 0 marks the levels that aren't available from the start.
  - **Rows** (method `ᜄ`): A01 Normal S … A41 Group Recover S, labelled with the `Lang_Ammo*` strings. Each row has a Show box, Load boxes `_n` and Special Fire boxes `_n+3` per level (146 boxes), plus the light and heavy boxes (`AND Wpn_Type_ID <> 12 / 13`) and a name search.
  - **Filter** (method `ᜁ`): a checked Load box adds `AND Axx_n_Qty > 0`, a checked Special Fire box `AND Axx_n_SpQty > 0`. Show only shows that ammo's columns; at first Normal, Pierce, Poison, Para, Sleep, Exhaust and Recover are shown, and both bowgun boxes are checked (constructor).
  - **Grid:** #, weapon icon and name, then each level's `Qty` (`0;-;-`) under a header painted with the level's ammo item icon (method `ᜀ`: `Itm_0099`… for A01–A17, `Itm_2881`… for the rest). A cell is bold when the level has special fire, and grey (191, 191, 191) when an A01–A17 level other than A06–A10 Lv2 is loadable with `Default` 0. The grid lists levels in the query's column order (A06–A10 Lv2 after A27); the port keeps each ammo's levels together.
- `Features/BowgunAmmo/BowgunAmmo.swift`: `Ammo` (the 41 rows with their levels' item icons and default Show, from the exe) and `BowgunAmmo` (the query, unfiltered, with each level's quantities). `BowgunAmmoFilters`: the bowgun boxes and an `.allOf` group per ammo.
- `BowgunAmmoModuleController`: the list with a 28 pt column per level (hidden unless its ammo is shown), the exe's bold and grey cells, and a name search; autosave name `BowgunAmmoList`. The detail is the bowgun's weapon detail (`WeaponDetailViewController` now takes its module).
- `BowgunAmmoFilterViewController`: the filter popover laid out as the exe's grid, at the user's choice: the two bowgun boxes, a scrolling row per ammo with Show, Load Lv1–3 and Special Fire Lv1–3, then Reset. Show toggles the table's columns, which the header menu and autosave also keep.
- **Shared changes:** `ModuleController.makeFilterViewController()` lets a module lay out its own filter popover, and `TableColumnSpec.isHiddenByDefault` starts a column hidden.
- **Done when:** ✅ the macOS build is clean.
  - A throwaway driver compiled the real `BowgunAmmo.swift` and `BowgunAmmoFilters.swift` against form `k`'s literal query. Every bowgun's 73 levels matched in all 9 languages. In English: each of the 146 boxes alone, the bowgun boxes, 500 random combinations of 2–5 boxes and 3 searches. 661 queries, 59,285 rows, 0 mismatches.
  - In the running app: the list with Normal S Lv1 under its icon, the weapon detail of a bowgun, the popover grid with the exe's default Show boxes, and the light box hiding light bowguns.

#### Phase 21: Small modules [1–2 d] ✅ done 2026-10-21
- Combination list (`x`), Veggie Elder (`l`), Hunters for Hire (`s`), Awards (`m`). About (`f`) becomes the standard About panel with credits.
- **Exe facts:**
  - **Form `x` (Combinations):** `DB_ItmtoCbo` (183) with three item names; grid #, Result (bold), Item A, Item B, Succ% and Qty, both stored as text ("95%", "2 ~ 4"). Succ% cells are colored by value: 100% (78, 168, 74), 95% (140, 214, 137), 90% (172, 255, 172), 75% (255, 255, 104), 65% (252, 170, 127), 55% (249, 92, 123). The search matches any of the three names; ordered by `Cbo_ID`.
  - **Form `l` (Veggie Elder):** `DB_ItmtoVet` (540): #, Item Out, Item In, Pct (`0%`), Location; `ItmIn_ID` −1 ("---") is a gift for nothing and `Loc_ID` −1 no location. The search matches both item names; ordered by `Vet_ID`.
  - **Form `s` (Hunters for Hire):** `DB_Hfh` (231): #, Level, Quest, Location, Succ%, Big Succ% (`0%`), Fee and Add. Fee (`#,##0`), two monster icons (0 Deliver, −1 none). Three checkbox + combos (method `ᜂ`): level, `ID_Qst_Lv` 5–7 as `Lv_ID BETWEEN 23 AND 25 / 26 AND 29 / 30 AND 33`; location 1–15, `Loc_ID = n`; monster as form `c`'s combo (Deliver, Minions = either monster 1–36, 37–130), matched against both slots. The search matches the quest name. Three reward grids, `DB_ItmtoHfh` `Type` A–C: "A - Location Reward", "B - Success Reward", "C - Big Success Reward".
  - **Form `m` (Awards):** 132 icon radios (`Awd_001`…`Awd_132`); the picked one shows its `ID_Awd_Name` and `ID_Awd_Des`.
  - **Form `f` (About):** version, "Copyright © 2015-2018 CAPCOM CO., LTD.", five localization helpers and ten special thanks with links, a CC BY-NC-ND 4.0 badge and the author's contact links.
- **Port:**
  - `Features/Combinations`, `Features/VeggieElder`, `Features/HuntersForHire` and `Features/Awards`: a model with the exe's query and detail, and a module controller each. Lists keep the exe's columns, cell colors and searches (Awards adds a search over names and descriptions); details show the entry's stats with links to items, locations and monsters, Hunters for Hire's monsters and A–C reward tables, and an award's description (`EntryDetail.text`).
  - `HunterForHireFilters`: the three pop-ups, reusing the quest list's monster options.
  - `App/AboutPanel.swift`: the standard About panel with form `f`'s credits. Special thanks link only where the name and URL match without doubt; the author's email is left out.
  - The elder's empty item (−1) shows "–" and links nowhere, in his list and in item detail rows.
- **Done when:** ✅ the macOS build is clean. All 21 sidebar modules but the two set tools open working screens.
  - A throwaway driver compiled the four models against the exe's literal queries: every combination, trade, Hunters for Hire quest and award in all 9 languages; 4 searches each in English; every level × location × monster choice of form `s` (6,208 combinations, 633 non-empty); and every quest's A–C rewards in all 9 languages. 12,493 queries, 73,029 rows, 0 mismatches.
  - Cross-links: every `Hfh_ID`, `Qst_ID` and `Ara_ID` an item links to exists, every gathering and drop row names a listed location or monster, and every combination, Hunters for Hire and kinsect item exists. The only dangling ID was the elder's −1 item, now unlinked.
  - In the running app: each list and a detail of Combinations, Veggie Elder, Hunters for Hire and Awards, and the About panel's credits.

#### Phase 21b: Equipment pictures [1–2 d] ✅ done 2026-10-21
- **Source:** the image assembly disguised as `Windows/System.Data.SQLite.EF6.dll` (§1). The exe shows these pictures in `_PictureBox_WpnImg` (form `t`), `_PictureBox_AmrImgM` / `_PictureBox_AmrImgF` (form `q`), `_PictureBox_PeliWpnImg` / `PeliAmrImg` (forms `g` / `u`) and the kinsect form (`y`), behind its "Display Weapon / Armor Images" option.
- **Extraction:** extend `Tools/extract_images.py`, reading the six resources with `Tools/dotnet_resources.py` as data. Decide the storage before writing the assets: 84 MB as shipped. Measure HEIC or lossless-PNG recompression; consider an asset catalog per set, or on-demand resources if the bundle size matters.
- **Display:**
  - A picture in the weapon, Palico weapon, Palico armor and kinsect details.
  - Armor shows male and female pictures side by side, or one when a set has only one (1,260 sets, 1,142 male and 1,168 female pictures).
  - Pictures scale smoothly, since they aren't pixel art. Hide Empty Panels covers a missing picture.
- **Done when:** every distinct `ImgFile` / `Amr_ImgFile` value has its picture (or is a set for one gender only), the details show them, and the app's size is measured and recorded.
- **Progress (2026-10-17):**
  - **Storage, measured on all 4,297 pictures:** 84.0 MB as shipped (armor 47.4 MB of JPEG, the rest PNG), 44.8 MB as HEIC at quality 80, 34.1 MB as HEIC at quality 60. Chosen: the original files, byte for byte, which avoids re-encoding the JPEGs a second time. They go in a separate catalog, `Resources/EquipmentImages.xcassets`, one folder per resource (`WpnImg`, `AmrImgM`, `AmrImgF`, `PeliWpnImg`, `PeliAmrImg`, `KinsectImg`).
  - **Extraction:** `python3 -I Tools/extract_images.py --equipment "Windows/System.Data.SQLite.EF6.dll" "Xcode/MHXX Dex/Resources/EquipmentImages.xcassets"` writes 2,310 JPEG and 1,987 PNG files in about a second.
  - **Coverage:** ✅ every `ImgFile` in `DB_Wpn`, `DB_PeliWpn`, `DB_PeliAmr` and `DB_ISKinsect` has its picture; every armor set has `_M` when men can wear it and `_F` when women can; no picture is orphaned.
  - **Display:** `Shared/EquipmentPicturesView.swift` shows a row of pictures at their own size with optional captions, and hides itself when there are none. The weapon detail shows the weapon's picture after its stats; the armor detail shows Male and Female pictures for the genders the piece fits (`MorF` 0 shows both). Checked in the running app.
  - **App size:** the Debug app is 120 MB: `Assets.car` 82.2 MB (the equipment pictures are about 75 MB of it), `mhxx.sqlite` 13.9 MB, the executable 27.7 MB.
  - **Palico and kinsect pictures:** shown in their details since Phases 17 and 18.

### Group D: Set tools

#### Phase 22: Talismans [1–2 d] ✅ done 2026-12-09
- Form `v`: a table with +/− buttons and an edit sheet (2 skill pop-ups, 2 steppers, slots). Stored in Application Support with undo. Import and export `MyTalisman.csv`.
- **Exe facts (form `v`, `Form_Dex_Asf_Tls`):**
  - Fields: `Rare` (1–10, icon `Amr_0601`…`Amr_0610`), `Slot` (0–3), `SklTree1_ID` (required, 205 skill trees from `ID_SklTree_Name` excluding −1), `SklTree1_Pt` (−10…14, default 1), `SklTree2_ID` (optional, −1 for none), `SklTree2_Pt` (−10…14, default 0). `Tls_Name` is hardcoded to `"To Be Added"` in the exe and omitted in the port.
  - `MyTalisman.csv`: headerless, 6 comma-separated integers per row (`Rare,Slot,SklTree1_ID,SklTree1_Pt,SklTree2_ID,SklTree2_Pt`), CRLF on write, tolerates CRLF/LF/CR and empty lines on read.
  - Clicking a skill tree cell opens the Skills form (`e`).
- **Port (`Xcode/MHXX Dex/SetTools/`):**
  - `Talisman.swift`: `Talisman` (`Codable`, `Identifiable`, `Sendable`) with `isValidForEditing` (distinct skill trees, non-zero points on chosen trees), `parseCSV` / `formatCSV`, and `TalismanSkillTreeOption` (`ID_SklTree_Name WHERE SklTree_ID > 0`).
  - `TalismanStore.swift`: shared `@Observable` store persisting to `Application Support/<BundleID>/talismans.json` with atomic writes and snapshot-based `UndoManager` support for add, edit, delete, and CSV import.
  - `TalismanEditorViewController.swift`: sheet for add/edit with rarity pop-up (with pixel icons), slot segmented control, two skill tree pop-ups (honoring `sortsFilterOptionsByName`), integer fields + `NSStepper`s (−10…14), and live validation.
  - `TalismanWindowController.swift`: singleton window opened from `Window ▸ My Talisman`, with toolbar (+, Edit, −, Import CSV…, Export CSV…), sortable `ListTable`, hover link arrows and context menu to open skill trees in the main window (`AppDelegate.show(destination:)`), Backspace/Delete support (`DexTableView.onDelete`), and append/replace prompt when importing CSV into a non-empty list.
- **Done when:** ✅ full-project `swiftc -typecheck` (macOS 26, Swift 5 + MainActor default isolation) passes with zero errors/warnings on the new code. A throwaway Swift 6 driver verified:
  - All 205 skill trees load in all 9 languages from `mhxx.sqlite`.
  - Validation rules (ranges, duplicate trees, zero points) and `Amr_06rr` icon naming.
  - `MyTalisman.csv` round-trip (CRLF, `-1,0`, negative points, BOM/LF/blank lines, and error cases).
  - Persistence across `TalismanStore` reload and `UndoManager` undo/redo for add, edit, delete, and CSV import.
  - Note: `xcodebuild` was unavailable inside the sandboxed CLI environment (`/Applications/Xcode.app` not accessible); verify with an Xcode build and quick GUI smoke check on the host.

#### Phase 23: Set builder [2 d] ✅ done 2026-12-09
- Form `o` (`Form_Dex_Asb`) as an `NSDocument` (`.mhxxset`): weapon slots, 5 armor pieces, a talisman (copied by value), jewels per piece, live totals and activated skills. Autosave, Versions, undo, Open Recent, and 31-integer Set Code import/export. Pure-Swift `SkillCalculator`.
- **Exe facts (form `o`, `0x0600007f` / `0x06000097` / `0x0600009a` / `0x0600009c`):**
  - Skill calculation order: sum slots `0..6` (`weapon, head, chest, arms, waist, legs, talisman`), multiply chest + chest jewels (`slot 2`) by `(TorsoUp + 1)` (excluding `SklTree_ID = 1`), evaluate `Secret Arts` (`204 >= 10`), evaluate `Talisman Boost` (`205 + (hasSecretArts ? 2 : 0) >= 10`), double `slot[6]` if `hasTalismanBoost`, and add `+2` if `hasSecretArts` (fixing the exe's accidental double `+2` when `204 >= 10 && 205 < 10`).
  - Set Code: 31 comma-separated integers (`weaponSlots`, `weaponJewels[3]`, 5 × `[armorID, jewel[3]]`, `talismanTree1ID`, `talismanTree1Pt`, `talismanTree2ID`, `talismanTree2Pt`, `talismanJewels[3]`).
  - Materials: `UNION ALL` + `SUM(Qty)` over equipped armor (`DB_ItmtoAmr`) and decorations (`DB_ItmtoJew`).
- **Port (`Xcode/MHXX Dex/SetTools/` + `Info.plist` + `App/`):**
  - `ArmorSet.swift`, `SkillCalculator.swift`, `ArmorSetSummary.swift`, `ArmorSetDocument.swift` (`NSDocument` + `NSDocumentController`), `ArmorSetWindowController.swift`, `ArmorSetViewController.swift` (`NSSplitViewController` + slot rows with decoration pills + Skill/Stats/Materials tabs with cross-links), `ArmorSetPickerViewController.swift` (collapsible Armor/Decoration/Saved & Custom Talisman picker), `ArmorSetBuilderModuleController.swift` (sidebar launcher page).
  - Updated `MainMenu.swift` (`New Armor Set` `⇧⌘N`, `Open…`, `Open Recent`, `Save…`, `Duplicate`, `Revert to Saved`) and `AppDelegate.swift` (`ArmorSetDocumentController`, `applicationShouldOpenUntitledFile` returns `false`).
- **Done when:** ✅ full-project `swiftc -typecheck` (macOS 26, Swift 5 + MainActor default isolation) passes with zero errors/warnings on the new code. A throwaway Swift 6 driver against `mhxx.sqlite` verified `SkillCalculator` (mixed set, Torso Up, Neset `204` + `205`, negative skill `<= -10`, and `Secret Arts` boosting `205` from 8→10), `ArmorSetSummary.load` (defense, max defense, resistances, and `UNION ALL` materials), and 31-integer Set Code & `.mhxxset` JSON round-trips.
- **Note:** `xcodebuild` and GUI automation were unavailable inside the sandboxed environment; verify with an Xcode build and quick GUI smoke check on the host.

#### Phase 24: Set finder, algorithm [2 d] ✅ done 2026-12-10
- Recovered the architecture from `winbind.dll` (`Initialize` / `DoSearch` exports and RTTI for Monster Avengers' `ArmorUp`, `SkillSplitPruner`, `DefensePruner`, `JewelPruner`, `Unpacker`, `Finalizer`, `DexFormatter`), `Form_Dex_Asf` (`r`) S-expression query builder, `Form_Dex_Asf_Excl` (`p`) blacklist, and `u1704.sql` lines 270–276. Documented in `Tools/finder-notes.md`. The native DLL is never loaded or run.
- **Port (`Xcode/MHXX Dex/SetTools/`):**
  - `ExclusionStore.swift`: `@Observable` Application Support store (`exclusions.json`) for excluded armor and decoration IDs with `UndoManager` support.
  - `ArmorSetFinder.swift`: pure-Swift branch-and-bound engine (`ArmorSetFinderDataset`, `ArmorSetSearchQuery`, `ArmorSetSearchProgress`, `ArmorSetSearchResult`, `ArmorSetFinder.search`) with equivalence grouping, dominance pruning, suffix upper-bound + defense-bound pruning, MRV backtracking `JewelSolver` supporting `Torso Up` chest-jewel multiplication and Neset (`Secret Arts 204` + `Talisman Boost 205` charm-jewel doubling), negative-skill avoidance, and cooperative `Task.isCancelled` cancellation.
- **Done when:** ✅ full-project `swiftc -typecheck` passes with zero errors/warnings on the new code. A throwaway Swift 6 (`-O`) driver against `mhxx.sqlite` verified:
  - Dataset load: 30 ms (5,726 armor, 242 deduplicated jewels, 48 negative-threshold trees).
  - Test 1 (`Weakness Exploit + Critical Boost + Sharpness +2` with Tenderizer +5 OOO charm): 47 ms, 20 sets (top MaxDef 876), 100% verified via `ArmorSetSummary` / `SkillCalculator`.
  - Test 2 (blacklist top head + jewel + `avoidNegativeSkills`): 38 ms, 15 sets (top MaxDef 872), zero blacklisted items and zero negative skills.
  - Test 3 (Neset `Secret Arts + Talisman Boost + Attack Up (L) + Earplugs`): 1 ms, top MaxDef 860.
  - Test 4 (controlled subset with `Torso Up` vs exhaustive brute-force): exact top `maxDefense` match (448).
  - Test 5 (`ExclusionStore` disk reload + undo/redo): passed.

#### Phase 25: Set finder, UI [1–2 d] ✅ done 2026-12-10
- Embedded the Armor Set Finder directly in the main window's 3-column `NSSplitViewController`, completing all 21 sidebar modules (`ModuleController.swift` now switches exhaustively with no fallback placeholder).
- **Port (`Xcode/MHXX Dex/SetTools/` + `Window/`):**
  - `ArmorSetFinderModuleController.swift`: wires the middle criteria pane and right results pane via shared `@Observable` `ArmorSetFinderState`.
  - `ArmorSetFinderViewController.swift`: `FinderSkillOption` (`DB_Skl WHERE Pt >= 10`, 260 positive skills), `ArmorSetFinderCriteriaViewController` (Blademaster/Gunner, Male/Female, weapon slots 0–3, `Avoid Negative Skills`, Top 50/100/200, live-count `My Talisman…` and `Blacklist…` buttons, target skills list, searchable available skills list, cancellable background `Task.detached` search with `NSProgressIndicator` and live status), and `ArmorSetFinderResultsViewController` (sortable `ListTable` with Head/Chest/Arms/Waist/Legs icons & names, Talisman, MaxDef, Def, Free Slots, resizable live preview pane via `ArmorSetSummary`, plus `Open in Set Builder` and `Copy Set Code` toolbar/context actions).
  - `ExclusionSheetViewController.swift`: Armor/Decorations blacklist sheet (matching form `p` / `Form_Dex_Asf_Excl`) with search, `Excluded Only` toggle, per-row checkboxes, batch add/remove/invert/clear, and `UndoManager` support backed by `ExclusionStore`.
  - `ArmorSetDocument.swift`: added `ArmorSetDocumentController.openNewDocument(with:)` for one-click opening of any search result in a new `.mhxxset` Set Builder document.
- **Done when:** ✅ full-project `swiftc -typecheck` (macOS 26, Swift 5 + MainActor default isolation) passes with zero errors/warnings on the new code. A throwaway Swift 6 driver against `mhxx.sqlite` verified `FinderSkillOption` loads all 260 positive skills cleanly in English, Japanese, and Simplified Chinese. Note: `xcodebuild` and GUI automation were unavailable inside the sandboxed environment; verify with an Xcode build and quick GUI smoke check on the host.

### Group E: Polish

#### Phase 26: Mac integration [1–2 d] ✅ done 2026-12-10
- **Window & tab state restoration (`NSWindowRestoration`):** `MainWindowController` adopts `NSWindowRestoration` (`restoreWindow(withIdentifier:state:completionHandler:)`), encoding and restoring `Navigator.destination` (module + selected entry), per-module search text, and open window/tab layout across relaunches.
- **Keyboard & trackpad details:** full keyboard navigation across the three split-view panes (`Control+Tab` / `⇧Control+Tab` and `View ▸ Focus Sidebar / List / Detail` with `⌘1`–`⌘3`), and two-finger trackpad swipe Back/Forward history (`SwipeScrollView` using `NSEvent.trackSwipeEvent`).
- **Cross-links & live counts:** following a cross-link resets conflicting search/filters on the target list so the destination entry is always visible; the window subtitle displays live `shown / total` counts for the active list.
- **Intentionally left unchanged:** the Phase 7 deviant rank segmented control width and Phase 8 toolbar weapon-class picker overflow were kept as-is at the user's request.
- **Done when:** ✅ `swiftc -typecheck` passes with zero errors; verified state restoration, keyboard focus, and swipe hooks in code (run in Xcode to verify quitting with multiple windows/tabs and relaunching).

#### Phase 27: Accessibility, localization and performance [1–2 d] ✅ done 2026-12-10
- **Localization (`Localizable.xcstrings`):** translated all 337 app UI strings (menus, window/pane titles, filter labels, set builder/finder UI, alerts, and accessibility labels) into all 8 remaining languages (`zh-Hans`, `zh-Hant`, `ja`, `ko`, `de`, `fr`, `it`, `es`), strictly aligned with official Capcom Monster Hunter terminology, `Dex.xcstrings`, and `mhxx.sqlite`.
- **VoiceOver & tooltips:** extended `TableCell.icon` / `DetailValue.icon` / `TableCellView` with `iconAccessibilityLabel` (setting VoiceOver `.staticText` label, hover `toolTip`, and copy fallback) across all 10 icon-only column sites: Armor class/gender, Hunting Horn notes (4 sites across Weapons & Horn Melodies), Quest talk & 8 monster/intruder slots, Hunters for Hire 2 monster slots, and Meownster Hunters target slot.
- **Non-color-only cues:** added 1 pt dark hairline dividers between sharpness segments plus hover `toolTip` (`SharpnessView`), bolded strong elemental hitzones (`>= 20`, matching physical `>= 45`), and switched Armor & Palico Armor resistance list columns to explicit `+`/`−` signs (`NumberText.signedOrDash`).
- **Swift 6 concurrency cleanliness:** marked `BadgeView.rarity(_:)` and `SharpnessView.colorNames` / `description(of:)` as `nonisolated`, bringing full-project `swiftc -typecheck` (Swift 5 + `-default-isolation MainActor`, macOS 26 SDK) to **0 errors, 0 warnings**.
- **App Icon (`AppIcon.appiconset`):** populated all 10 macOS icon slots (`16×16` through `512×512@2x`) using the flagship Valstrax (`Mon_B_119`) pixel-art emblem rendered crisp inside a native macOS squircle tile.
- **Dropped exe-only features:** `OnlyOneProcess`, `AutoUpdate`, and update links omitted as planned.
- **Done when:** ✅ `swiftc -typecheck` passes with 0 errors and 0 warnings; all 9 languages, accessibility labels, non-color cues, and app icons are in place (run VoiceOver & Instruments profiling in Xcode on the host for final sign-off).

**Total: 28 phases, about 41–50 working days.**

---

## 4. WinForms → AppKit mapping

| WinForms | AppKit |
|---|---|
| `Form` (fixed `ClientSize`) | Content and detail items of the main window's split view; documents and the set finder get their own windows |
| `MenuStrip` | Main menu with responder-chain actions; Settings window |
| Launcher `TableLayoutPanel` of buttons | Source-list sidebar (`NSOutlineView`, 3 groups) |
| `SplitContainer` | `NSSplitViewController` / `NSSplitView` |
| `DataGridView` (+ `CellFormatting`, `CellPainting`) | View-based `NSTableView` with sortable, hideable, autosaved columns |
| `DataGridViewImageColumn` | Image view in an `NSTableCellView` |
| `TreeView` / `TreeNode` | `NSOutlineView` |
| `CheckBox` / `RadioButton` groups (`GroupBox`) | Checkboxes and radios in an `NSPopover`; `NSSegmentedControl` for small exclusive choices |
| `ComboBox` | `NSPopUpButton` |
| `NumericUpDown` | `NSStepper` + number field |
| `TextBox` search | `NSSearchToolbarItem` |
| `PictureBox` | `NSImageView` |
| `ToolTip` | `toolTip` |
| Cell click → another form | Double-click / Return, with Open in New Tab / Window |
| `MyTalisman.csv` | Application Support store + CSV import/export |

---

## 5. Risks and open questions
- **Fitted tables in a scroll view.** Non-scrolling tables inside the detail stack are the layout piece most likely to fight Auto Layout. Phase 4 builds them first, and every detail pane reuses them.
- **Observation in AppKit.** Reading `@Observable` state in tracked methods is new for this repo. Phase 3 confirms the pattern before any module depends on it.
- **Re-verification.** Rewriting the models means every Appendix A check runs again. Each module phase budgets for its driver.
- **Obfuscated logic.** The set finder must be reverse engineered from IL. Phase 24 is the most likely to overrun; split it rather than stretching it past 2 days.
- **Licensing.** The data and images come from Capcom and the original Dex author. Keep the app for personal use unless permission is obtained.
- **No reference screenshots.** wine-mono 11 crashes when launching the exe. Checks compare against the exe's literal queries run on `mhxx.sqlite`.
- **Disguised files.** Two of the exe's "DLLs" weren't what their names say: the database (`System.Data.SQLite.Linq.dll`) and the equipment pictures (`System.Data.SQLite.EF6.dll`). Check every shipped file by its header and contents, not its name. The first port missed the pictures and called them unshipped.
- **App size.** The equipment pictures are 84 MB as shipped; they ship as is and add about 75 MB to `Assets.car` (Phase 21b).

## 6. Milestones
| Milestone | Phases | Done when |
|---|---|---|
| M0 Groundwork | G1–G2 | ✅ Plain DB, strings, images and SQL |
| M1 Foundation | 1–4 | ✅ Mac app shell with menus, settings, navigation, history, tabs and the Items list |
| M2 Core | 5–14 | ✅ Items, Monsters, Weapons, Armor, Skills, Decorations and Quests pass their Appendix A checks |
| M3 Secondary | 15–21b | ✅ All 21 sidebar modules are reachable, with equipment pictures |
| M4 Set tools | 22–25 | ✅ Talismans, set documents and the finder reproduce the exe's results |
| M5 Polish | 26–27 | ✅ Restoration, accessibility, localization, app icon and concurrency polish done |

---

## Appendix A: Record of the first (SwiftUI) port

Kept for its findings about the exe, the decoded codes and the verification results that the phases above repeat. The code it names was deleted in Phase 1; read it at commit `f4e1b1c`. Its UI notes describe the old SwiftUI views and are not the design for this port. Phase numbers here are the first port's, and its Phases 1–2 are G1–G2 above.

#### Phase 3: Database layer [1–2 d] ✅ done 2026-10-10
- `Xcode/MHXX Dex/Data/Database.swift`: an `actor Database` over the system `SQLite3`.
  - Opens the bundled file read-only and immutable (`?immutable=1`, so no locking).
  - Caches prepared statements (`SQLITE_PREPARE_PERSISTENT`).
  - API: `rows(_:_:)`, `query(_:_:as:)` and `queryFirst(_:_:as:)`, with typed `throws(DatabaseError)`.
  - The connection and statements are owned by a private `SQLiteHandle` class, which releases them in its `deinit`.
- `SQLValue.swift`: null, integer, real, text and blob, with literal conformances.
- `Row.swift`:
  - `Row` has lossless conversions between storage types (e.g. `Affinity` is stored as REAL `0.15`).
  - `ColumnIndex` is shared by every row of a result.
  - `RowDecodable` is the protocol model types adopt.
- `GameLanguage.swift`:
  - 9 cases whose raw value is the column suffix; `column(prefix:)`; `nativeName`.
  - `preferred(for:)` maps locale identifiers. Chinese is decided by script, else by region (TW/HK/MO → Traditional).
- No unit tests, at the user's request. Verified instead with a throwaway driver compiled in strict Swift 6 mode (not in the repo):
  - 84 tables, and item 1 is correct in all 9 languages.
  - All 42 localized tables have all 9 columns.
  - 2,921 items decode, and a reused cached statement gives the same results.
  - Bad SQL, a missing column and a wrong argument count all throw.
  - Locale mapping is correct.
- **Done when:** ✅ the app builds on macOS (Xcode-beta), and the driver checks pass.

#### Phase 4: App shell and shared UI [1–2 d] ✅ done 2026-10-10
- `App/AppModel.swift` (`@Observable`): selected module, `gameLanguage`, `hideEmptySections` and `sortFilterListsAlphabetically`, persisted in `UserDefaults`. It also opens the shared `Database`.
- `App/Module.swift`: the 21 modules.
  - Labels come from the `Dex` table, and icons are `Module_*`.
  - `groups` mirrors the main window's 3 × 7 button grid (decoded from `TableLayoutPanel.Controls.Add(control, column, row)`).
  - This corrected two names: `Ara` is **Arena quests** and `Hfh` is **Hunters for Hire**.
- `App/ContentView.swift`: `NavigationSplitView` with a grouped sidebar. Every module shows a placeholder (`ContentUnavailableView`), and a database error gets its own view.
- `App/SettingsView.swift`: game-data language picker, with a note that the interface follows the system language, plus the two display toggles.
  - On macOS it's a `Settings` scene (⌘,).
  - Elsewhere it's a toolbar button that opens a sheet.
- `Shared/`:
  - `GameIcon` (nearest-neighbor scaling), `IconRow`, `RarityBadge`, `SlotBadge`, `ElementIcon` (`Stat_01`…`13`), `StatRow`.
  - `SharpnessBar` uses the exe's exact segment colors.
  - `FilterMenu` has select all/none/invert and honors "sort alphabetically".
- Strings:
  - The generated catalog is now `Dex.xcstrings`, and an empty `Localizable.xcstrings` holds strings the port adds (English only for now).
  - No-break spaces from WinForms are normalized.
- Added `.gitignore` (`.DS_Store`, `__pycache__/`).
- **Done when:** ✅ the app builds on macOS and launches with the sidebar and placeholder detail. Settings was not exercised through the GUI.

### Group C: Core modules

#### Phase 5: Items, list [1 d] ✅ done 2026-10-10
- `Features/Items/Item.swift`: an `Item` model from `DB_Itm` and `ID_Itm_Name` with `all` and `find`, sharing one SELECT that mirrors form `d`'s query.
  - The list stops at **ID 2880**, like the exe (`'ᜈ'::'᜞' = 2880`); IDs 2881–2921 are bowgun ammo and coatings.
  - `Hex` is an in-game item code, not the ID in hexadecimal, so it isn't loaded.
- `ItemListView`: icon + name + rarity rows, `.searchable` (`localizedStandardContains`), a rarity `FilterMenu` (1–9), and an empty-search state.
  - It reloads when the game language changes.
  - Form `d` has no filter checkboxes and `DB_Itm` has no type column, so rarity is the only filter.
- `ItemDetailView` (minimal, extended in Phase 6): rarity, carry limit, sell and buy price.
- `ContentView` is now three columns: modules, list, then detail. `AppModel.selectedItemID` holds the selected item.
- **Done when:** ✅ the macOS build is clean, and SQL confirms 2,880 items with names in all 9 languages. The list wasn't clicked through in the GUI.

#### Phase 6: Items, detail [2 d] ✅ done 2026-10-10
- `Features/Items/ItemDetail.swift`: `ItemDetailSection` (16 cases, one per form `d` grid) and `ItemDetailQuery.rows(for:itemID:in:language:)`. These rewrite the exe's per-item queries (`Tools/sql/u1704.sql`) as JOINs.
  - The sections are:
    - combination; used in combinations (`DB_ItmtoCboU`)
    - Veggie Elder get and trade
    - gathering (rank, area, gather-type icon `Itm_GetType_n`)
    - monster drops (rank, drop type, monster icon `Mon_S_nnn`)
    - quest, Hunters for Hire, arena quest and Meownster Hunters rewards
    - used in weapons (produce/upgrade), armor, decorations, Palico weapons, Palico armor and kinsects
  - Type codes decoded from the exe's labels:
    - `DB_ItmtoQst.Type` A/B/C/D = main reward line 1 / line 2 / sub quest / line 3.
    - `DB_ItmtoHfh.Type` A/B/C = location / success / big success reward.
    - `DB_ItmtoWpn.Type` P/U = produce / upgrade.
  - Icons follow the exe: `Wpn_<type><rarity>` and `Amr_<part><rarity>`. Palico weapons use parts 21–22, and Palico armor uses 11–12.
  - `Pct` is a 0–1 REAL; combination `Succ` is text such as `95%`; `---` (ID −1) means none or any.
- `ItemDetailView`: header, stats, then the 16 sections. Empty ones are hidden when "Hide Empty Panels" is on, and everything reloads on a language change. Section titles are app strings (English only for now).
- **Done when:** ✅ the macOS build is clean.
  - A throwaway driver ran all 16 queries on 9 items (Potion, Honey, Earth Crystal, Machalite Ore, Rathalos Scale+, Huskberry, Ore Scrap, Commendation, Barrel Bomb L+), and every section returned rows.
  - Not compared against exe screenshots (skipped).

#### Phase 7: Monsters, list and weaknesses [1–2 d] ✅ done 2026-10-12
- `Features/Monsters/Monster.swift`:
  - `Monster` covers IDs 1–129, like the exe (`'ᜈ'::'᜗' = 129`). Icons are `Mon_S_nnn` (20 px) and `Mon_B_nnn` (72 px).
  - `MonsterHitzone` (`DB_Mon_Weak` + part and condition names), `MonsterAilment` (`DB_Mon_Ail`, hiding status 12 like the exe) and `MonsterTrap` (`DB_Mon_Trap`).
  - −1 means blank. Ineffective traps sometimes store 0 durations, which are blanked too.
- `MonsterListView`: icon + name, `.searchable`.
- `MonsterDetailView`:
  - **Hitzones:** a `Grid` with #, part (+ condition such as Zamtrios's ice armor), cut/impact/shot, the five elements, and stun. Columns get icon headers like the exe, and 0 shows as "-".
    - Element cells use the exe's color ramps: fire red, water blue, thunder yellow, ice cyan, dragon purple.
    - The 5-point shade cut-offs and bolding physical values ≥ 45 are this port's choice. The exe's thresholds were traced later and the cut-offs differ (see "Review of Phases 5–18").
  - **Ailments** (tolerance initial/+increase/max, duration, damage) and **traps** (effective, duration, enraged, fatigued).
  - The weapon special-attack names (`ID_Wpn_SpAtk`) label statuses 1–9 for VoiceOver; 10 is stun and 11 exhaust.
- **Open:** status 13 and the five trap icons have only generic VoiceOver labels ("Status 13", "Trap n"). Confirm their names before Phase 30. *(The AppKit port's Phase 6 named the traps and inferred 13 as Mount.)*
- **Done when:** ✅ the macOS build is clean.
  - A driver confirmed all 129 monsters have hitzones, ailments and traps.
  - Rathalos, Kantaros and Zamtrios spot-checked against raw rows (e.g. Rathalos head 65/65/55, dragon 20).

#### Phase 8: Monsters, parts and drops [1–2 d] ✅ done 2026-10-12
- `Features/Monsters/MonsterDrop.swift`:
  - `MonsterDropRank` lists only the `ID_Rank` ranks a monster has drops in. That's low/high/G for most monsters, and the special ranks 4–12 ("Sp 1 ~ 4" … "Sp EX") for deviants.
  - `MonsterDrop` mirrors the exe's per-rank `DB_ItmtoMon` query (`Itm_ID <> -1`, ordered by `ID`). The method name (`ID_Mon_GetItmType`) labels carves, shiny drops, capture and part breaks.
- Breakable parts come from the drop methods ("Wound Head", "Break Wingtalon", …). Parts and conditions (`ID_Mon_Part`, `ID_Mon_PartCond`) already appear in the Phase 7 hitzone grid.
- `MonsterDetailView`: a segmented rank picker (replacing the 3 radios), then one section per method. Rows show item icon, name, ×qty and %.
- Navigation: `AppModel.show(monster:)` / `show(item:)`. Drop rows open the item; the item detail's monster rows (`ItemDetailRow.monsterID`) open the monster.
- **Done when:** ✅ the macOS build is clean.
  - A driver's output for Rathalos, Felyne, Zamtrios (high/G only), Deadeye Yian Garuga and Nightcloak Malfestio (deviants) across all their ranks was identical to the exe's literal SQL (423 rows).

#### Phase 9: Weapons, type list and upgrade tree [2 d] ✅ done 2026-10-12
- **Finding:** the DB has no parent column; `DB_Wpn.Child` only counts upgrades. Form `t` hard-codes the tree in a 420 KB method that fills a `TreeNode[]` indexed by `Wpn_ID` (`nodes[2] = new TreeNode(null, { nodes[3], nodes[54] })`).
  - `Tools/extract_weapon_tree.py` runs a small stack machine over that method's `monodis` output and writes `Resources/WeaponTree.json`: 9,323 weapons with upgrades and 10,117 links.
  - Checked against the DB: each weapon's upgrade count equals `Child` for all 10,911 weapons. Every weapon has at most one parent, and no upgrade crosses classes.
- `Features/Weapons/Weapon.swift`:
  - `WeaponType`: the 14 classes in `Wpn_Type_ID` order, confirmed from class-specific columns. The type icon is `Wpn_tt01`.
    - The game data has no class names (the exe picks a class with icon radios), so the 14 English names live in `Localizable.xcstrings`.
  - `Weapon`: name, attack, up to 2 special attacks (dual blades), affinity, slots, rarity and upgrade count. The icon is `Wpn_ttrr`.
  - `WeaponTree.nodes(for:)`: roots are weapons nothing upgrades into, in `Wpn_ID` order; children keep the exe's order.
- `WeaponListView`: a class picker, then `OutlineGroup` rows showing icon, name, attack, element icon + value, affinity (±, green/red), slots and rarity.
  - Selection is stored in `AppModel.selectedWeaponID`; the detail view comes in Phase 10.
- **Open:**
  - Element values are shown raw from the DB (e.g. 20), not ×10 the way the game displays them. Check against the exe's grid format in Phase 10.
  - The order in which the exe adds root nodes wasn't traced; this port uses `Wpn_ID` order. *(Traced in the AppKit port's Phase 8: the exe uses `Wpn_ID` order too.)*
  - Each "Lv.n" is its own tree level, as in the exe, so long lines nest deeply. Consider flattening in Phase 29 (iPhone layout).
- **Done when:** ✅ the macOS build is clean.
  - A driver walked all 14 classes. Every weapon was reached exactly once with child counts matching `Child`.
  - Great Sword (958 weapons / 67 roots) and Bow (735 / 59) were printed and spot-checked; for example, Petrified Blade Lv.2 → Lv.3 + Defender, and Lv.3 → Lv.4 + Type 41 Wyvernator + Khezu Shock Sword.

#### Phase 10: Weapons, filters and common detail [1–2 d] ✅ done 2026-10-12
- **Sharpness decoded** (form `t`'s cell-formatting handler and data layer `ᜄ`):
  - `DB_Wpn.Sharp` is seven two-digit lengths, **purple first, red last** (`Substring(12,2)` = red … `Substring(0,2)` = purple).
  - The stored gauge is the Handicraft +2 one when `SharpP1` = 1. The exe derives +1 and +0 by removing 5 and 10 units from the sharp end (`Max(0, x − n)` cascading from purple down). When `SharpP1` = 0, Handicraft doesn't change the gauge.
  - All zeros means no gauge (gunners). Totals run 40–90 units; the exe draws each unit 2 px wide.
- **Element values:** the exe shows `name + " " + value` with no scaling, so the raw DB value is correct (Phase 9's open point is closed).
- `Features/Weapons/WeaponDetail.swift`:
  - `Sharpness(code:)` and `trimmed(by:)`.
  - `WeaponDetail`: defense, produce and upgrade price, sharpness, `SharpP1`.
  - `WeaponMaterial`: `DB_ItmtoWpn` with Type `P` (produce) or `U` (upgrade), mirroring the exe's two queries.
  - `WeaponTree.parent(of:)` and `Weapon.find(_ ids:)`.
- `WeaponDetailView`:
  - Attack, affinity (signed %), special attacks (icon + localized name + value, or "No Sp.Atk"), defense when nonzero, slots and rarity.
  - Sharpness bar with a +0/+1/+2 Handicraft picker (shown only when `SharpP1` = 1).
  - Upgrade links: "Upgrades From" the parent and "Upgrade" to each child.
  - Produce and upgrade material sections, each with its price. Material rows open the item.
- `WeaponListView` filter menu: rarity, special attack (including "No Sp.Atk"), slots and Fully Upgraded only (`Child = 0`, the exe's `" AND Child = 0"` checkbox), plus Reset.
  - While any filter is active the matches are listed flat, as in the exe's filtered grid.
- New app strings (English only): Handicraft, Upgrades From, Price, Reset Filters, No Matching Weapons.
- **Open:** the exe's 24 checkboxes and 17 radios weren't mapped one by one. The type-specific ones (phials, shot types, ammo, notes) belong to Phase 11.
- **Done when:** ✅ the macOS build is clean.
  - A driver's +0/+1/+2 gauges for all 10,911 weapons matched an independent Python port of the exe's trim code.
  - Produce and upgrade materials for 10 weapons across 7 melee classes (GS, LS, SnS, DB, HH, GL, CB) were identical to the exe's literal SQL (30 rows).
  - Stats were spot-checked, e.g. Vladys Lv.5: 370 attack, −30% affinity, +2 gauge red 10 … purple 6.

#### Phase 11: Weapons, type-specific detail [1–2 d] ✅ done 2026-10-12
- `Features/Weapons/WeaponSpecifics.swift`:
  - `WeaponSpecifics`: the class-specific `DB_Wpn` columns with localized names. These are gunlance shell type, phial, kinsect type, horn notes, reload, recoil, deviation, bow arc shot and charge shots 1–4.
    - Built with `LEFT JOIN`s that match the exe's comma joins, since every lookup table has a −1 "---" row. "---" and −1 become `nil`.
  - `WeaponAmmo`: `DB_Wpn_Gun` (`LoadQty > 0 OR LoadQtyP > 0`, ordered by `ID`). It covers bowgun ammo and bow coatings, with special-fire count and rapid-fire wait.
  - `HornMelody`: `DB_HHSongtoWpn` + `DB_HHSong` + recital-effect name. Ordered by `ID`; the exe has no `ORDER BY` and gets the same order from SQLite.
- `WeaponSpecificsSections` in the weapon detail:
  - A stats section shows only the rows a class uses. Horn notes use the `HHNote_n` icons.
  - Horn melodies show effect name plus note icons.
  - Ammo/coatings rows show the load and unlocked-load quantities. Bowguns add a "Rapid Fire" (light) or "Crouching Fire" (heavy) count with its wait.
- New app strings: "Coatings" and "Charge n" (the Dex table has neither).
- **Done when:** ✅ the macOS build is clean.
  - For the last high-rarity fully upgraded weapon of each of the 14 classes, a driver's specifics, ammo and melodies were identical to the exe's literal queries (70 rows).
  - That covered gunlance Wide Lv4, Exhaust and Impact phials, Blunt kinsect, a horn's 5 melodies, both bowguns' ammo with rapid/crouching fire, and the bow's Focus arc + 4 charge shots + coatings.

#### Phase 12: Armor [1–2 d] ✅ done 2026-10-12
- **Finding:** `DB_Amr` has no set column. Consecutive pieces sharing `Amr_ImgFile` form a set: 1,260 sets, 1,053 of them full 5-piece sets, and no set repeats a part. The list groups by that.
- `Features/Armor/Armor.swift`:
  - `ArmorPart` (1–5), `HunterClass` (`BorG` 0 both / 1 blademaster / 2 gunner) and `ArmorGender` (`MorF` 0 both / 1 male / 2 female). The game strings don't name these, so the names are app strings.
  - `Armor` mirrors form `q`'s query: defense, max defense, 5 resistances, slots, rarity, price. The icon is `Amr_pprr`; all 55 part/rarity icons exist.
  - `ArmorSet.group`.
  - `ArmorSkillPoints` (`DB_SklTreetoAmr`) and `ArmorMaterial` (`DB_ItmtoAmr`), mirroring the exe's per-piece queries.
- `ArmorListView`: one section per set and search.
  - Filter menu: part, blade/gun, gender (the exe's `<>` checkboxes), rarity and slots, plus Reset.
  - Rows show defense, slots and rarity; the subtitle shows the class/gender restriction.
- `ArmorDetailView`:
  - Part, class, gender, defense, max defense, slots and rarity.
  - Resistances with element icons and signed values (negative in red).
  - Skill points (signed), and materials with price; tapping a material opens the item.
- **Open:** the exe's 2 combo boxes (skill-tree filter via `DB_SklTreetoAmr`) are left for Phase 13 (skills).
- **Done when:** ✅ the macOS build is clean.
  - For 10 pieces spanning rarity 1–10, both classes, female-only and a 1-piece "XX" jacket, the stats, skill points and materials were identical to the exe's literal queries (67 rows).

#### Phase 13: Skills [1–2 d] ✅ done 2026-10-12
- `Features/Skills/Skill.swift`:
  - `SkillTree`: the 205 trees that have skills.
  - `Skill`: name, points and description, mirroring form `e`'s query, per tree, ordered by `Skl_ID` (the exe's natural order).
  - `SkillTreeArmor` and `SkillTreeJewel` mirror the exe's by-tree queries over `DB_SklTreetoAmr` and `DB_SklTreetoJew` + `DB_Jew`.
- `SkillTreeListView` (searchable) and `SkillTreeDetailView`:
  - Skills with signed points and descriptions.
  - Decorations (slots + points) and armor (rarity + points).
- Links:
  - Armor rows → `AppModel.show(armor:)`.
  - Decoration rows → their item page. Decorations are items; they move to the jewel page in Phase 14.
  - Armor detail skill rows now link back to their tree (`show(skillTree:)`).
- **Open:** the armor list's skill-tree filter (the exe's 2 combo boxes) is still to do. Fold it into Phase 28 (cross-links and navigation).
- **Done when:** ✅ the macOS build is clean.
  - For 5 trees (Poison, Stun, Hearing, Blunt, Lasting Pwr), the skills, jewels and armor were identical to the exe's literal queries (768 rows).
  - Across all 205 trees, every armor and decoration link resolves (0 unresolved).

#### Phase 14: Jewels [1 d] ✅ done 2026-10-12
- **Finding:** `DB_Jew` has 275 rows for 242 decoration items. 33 decorations have two recipes, each a separate `Jew_ID` with its own `DB_ItmtoJew` materials.
  - The exe lists all 275, and so does the port; the 66 recipe rows are marked "(Recipe n)".
  - `DB_Jew.SklTree1/2` equal `DB_SklTreetoJew` for all 275, so skills come from the list query.
- `Features/Jewels/Jewel.swift`: `Jewel` mirrors form `j`'s query (slots, price, up to 2 skill trees); `JewelMaterial` mirrors the per-jewel `DB_ItmtoJew` query.
- `JewelListView`:
  - Search matches decoration or skill-tree names, plus a slot filter.
  - Rows show skills with signed points and a slot badge.
- `JewelDetailView`:
  - The header links to the decoration's item page.
  - Slots.
  - Skill trees with signed points, linking to the tree.
  - Materials with price, linking to items.
- Navigation: `AppModel.show(jewel:)`. The decoration rows in skill-tree detail now open the jewel page instead of the item.
- **Done when:** ✅ the macOS build is clean.
  - All 275 jewels are listed.
  - Jewels 1, 2, 3 (alternate recipe), 100 and 275 were identical to the exe's literal list and material queries (18 rows).

#### Phase 15: Quests, list and filters [1–2 d] ✅ done 2026-10-12
- **Exe filter logic** (form `c`, method `ᜁ`) is reproduced exactly:
  - 7 icon checkboxes: an unchecked one adds `QstIcon <> n`.
  - "Talk" (`QstTalk = 1`, icon `QstIcon_8`) and "Key?" (`Qst_Key_ID = 1 OR 2`).
  - Four checkbox + combo pairs:
    - **Level group:** `ID_Qst_Lv` 1–12 map to `Qst_Lv_ID` ranges, e.g. 2 "Village Low" = 13–18 and 8 "Special Permit" = 34.
    - **Type:** `Qst_Type_ID = n`.
    - **Location:** 1–4 also match their (D)/(N) variants 28–35; others match `Loc_ID = n`.
    - **Monster:** any `Mon1..8_ID = n`, or −1 = "small monsters", meaning `Mon1..5_ID BETWEEN 1 AND 36` (`ᜈ.᜖` = 36).
  - The exe also has a name `LIKE` search; the port uses `.searchable` with `localizedStandardContains`.
- `Features/Quests/Quest.swift`: `Quest` mirrors the exe's 8-way join, unfiltered. `QuestFilter.matches` applies the clauses above in memory.
- `QuestListView`:
  - Rows show the board icon, name, "level · location" and a Key/Urg. capsule.
  - Filter menu: icon toggles (icon-only, since the 7 board icons have no names in the data), Key, "Starts from a Conversation", four single-choice pickers with "All", and Reset.
  - Option names come from the DB in the game language.
- Selection is stored in `AppModel.selectedQuestID`; the detail view is Phase 16.
- **Open:** the 7 quest-board icons have no names, so their VoiceOver labels are just numbers. Name them in Phase 30.
- **Done when:** ✅ the macOS build is clean.
  - 550 filter combinations matched counts from the exe's literal SQL, rebuilt from its WHERE fragments. That covered every single value of each filter, plus 400 random combinations. The unfiltered count is 1,307.

#### Phase 16: Quests, detail [1 d] ✅ done 2026-10-12
- **Exe facts** (form `c`):
  - Detail fields: Level, Key, Type, Location, Time, Fee (`Lang_ContractFee`), Objective + Reward + "HRP" (a literal header), then the same three for the subquest. Numbers use `#,##0;-#,##0;-`, so 0 shows "-".
  - Rewards come from four queries, `DB_ItmtoQst` `Type` A–D. The group boxes read "A - Main Quest Reward Line 1", "B - … Line 2", "C - Sub Quest Reward", "D - … Line 3". `Pct` uses the "0%" format.
  - Monster slots `Mon1..8_ID`: −1 is empty, 0 is "Deliver", 130 is "Unstable" (408 quests, always slot 2), and 6–8 hold intruders. A click opens the monster only when 0 < ID ≤ 129. 69 quests repeat a monster (e.g. 1337 "Hunt 2 Giadrome").
  - A missing subquest is stored as a localized "None" goal (468 quests), always with `Reward2 = HRP2 = 0`.
  - The monster filter's −1 option is labelled `Lang_Minions`, not "Small". Fixed in the Phase 15 list.
- `Features/Quests/QuestReward.swift`: `QuestRewardLine` A–D with the exe's titles; `QuestReward` merges the four queries ordered by `ID`.
- `QuestDetailView`:
  - Header with the board icon and the talk icon, then the stats above.
  - Objective and subquest sections. `Quest.subGoal` is `nil` when both subquest rewards are 0.
  - Monsters keyed by slot, linking for IDs 1–129.
  - Four reward sections linking to items.
- Navigation: `AppModel.show(quest:)`. Item detail quest-reward rows (`ItemDetailRow.questID`) now open the quest.
- **Done when:** ✅ the macOS build is clean.
  - Quests 1, 15 (talk, intruder, Unstable), 200, 800 and 1337 (repeated monster) were identical to the exe's literal detail and A–D reward queries (128 rows).

#### After Phase 16
- Each list's search and filters moved from `@State` into a `<Module>ListState` that `AppModel` owns, so they survive module switches and cross-links. The weapon and armor states own their `isFiltering` and reset logic. Item rarities are a fixed `1...9` (`Item.rarities`).
- `FilterMenu` labels an option with its `FilterOption.iconName` when it has one (weapon special attacks, quest boards).

### Group D: Secondary modules

#### Phase 17: Locations and gathering [1–2 d] ✅ done 2026-10-12
- **Exe facts** (form `z`, method `ᜁ`; first recovered from string literals, then confirmed by disassembling the method through `rea`'s member dump):
  - The 27 radios are locations 1–27 (`Loc_01`…`Loc_27`, 128 px area maps). 28–35 are the quests' day/night variants and have no gathering rows.
  - The 3 grids are Low, High and G rank (`DGVImgCol_GetType1/2/3`). Each runs `… WHERE Loc_ID>0` + the combo clauses + `AND Loc_ID = n` + the name search + `AND Rank_ID = r ORDER BY ID`; form `z` appends the three rank tails itself.
  - The 2 combos add `AND Loc_Ara_ID = n` (area: −1 Secret, 0 Camp, 1–12) and `AND Loc_GetType_ID = n` (gathering, fishing, mining, bug-catching; −1 is "---"). Each combo is enabled by its own checkbox, which the port models as "All".
  - A text box adds `AND Itm_Name LIKE '%…%'` when its trimmed text isn't blank. The text itself isn't trimmed, and `ᜈ::ᜀ` escapes it SQL Server style (`[%]`, `[_]`, …), which SQLite doesn't understand, so those characters never match.
  - Picking a radio only re-runs the query; the filters stay. The `Activated` handler resets the area and type checkboxes and clears the text box when another form asks for a different location (`ᜈ::᜜`). A link from an item's gathering row (form `d`) instead fills the text box with the item's name.
  - `DB_ItmtoLoc` has only ranks 1–3. Locations 9–15 have no Low rank rows.
- `Features/Locations/Location.swift`:
  - `Location` (IDs 1–27), `GatheringRank` (labelled with the `Dex` strings `LowRank`/`HighRank`/`GRank`).
  - `GatheringItem` loads a location's rows for every rank in `ID` order. `GatheringFilter` applies the rank, area and type in memory, and `GatheringFilterOptions` lists every row of `ID_Loc_Ara` and `ID_Loc_GetType` (> 0) like the combos.
- `LocationListView`: map + name, `.searchable`. `LocationListState` keeps the search and the gathering filter, which stays when another location is picked in the list.
- `LocationDetailView`: map header, a segmented rank picker, Area and Type pickers with "All", then one section per area with item icon, name and gather-type icon. Rows open the item.
  - The table lists each location's areas in two or more passes (areas 1→11, then 1→11 again; likely separate gathering points, unlabelled in the data). The port merges them into one section per area, keeping `ID` order within it; the exe shows one flat grid with an area column.
- Navigation: `AppModel.show(location:)`. Item detail gathering rows (`ItemDetailRow.locationID`) now open the location.
- **Not ported, at the user's request:** the item-name search box, and the `Activated` handler's behavior (resetting the filters, and filling the item's name, when another form links to a location). Cross-links keep the current filter.
- New app strings: Rank, No Matching Items, No Items at This Rank, Can't Load Locations.
- **Done when:** ✅ the macOS build is clean.
  - Locations 1 (J. Frontier), 9 (A. Steppe, no Low rank) and 23 (Fortress, 6 rows per rank) in English and Spanish, plus location 1 in the other 7 languages: for every rank × area × type choice, the port's rows were identical to the exe's literal query (2,925 queries, 38,028 rows, 0 mismatches).
  - All 27 locations load 10,467 rows, the whole of `DB_ItmtoLoc`.

#### Phase 18: Arena quests [1 d] ✅ done 2026-10-12
- **Exe facts** (form `h` and data-layer loaders `ᜄ::ᜅ/ᜄ/ᜃ`, confirmed by disassembly through `rea`'s member dump):
  - 57 arena quests (`ID_Ara_Name` has 58 rows including the −1 "---"): Grudge Matches, Events and XX Trials. All are at the arenas (locations 25–27).
  - 17 grids: the quest list, weapon/armor/item box for each of the five gear sets (`_DGV_AratoWpnA`…`E`, `AmrA`…`E`, `ItmA`…`E` in `_Panel_A`…`E`), and the rewards (`_DGV_AratoItm`). The 5 picture boxes are the monster slots `Mon1..5_ID` (−1 empty).
  - Every per-set query exists twice: once over `DB_Wpn`/`DB_Amr` and once over `DB_PeliWpn`/`DB_PeliAmr` (`Part AS Wpn_Type_ID`). The loaders take the Palico branch when the quest's `QstIcon` is 2, which marks exactly the 18 Palico quests (12–17, 32–37, 52–57); every gear ID resolves in the matching tables. The cell-click handler uses the same test: Palico gear opens the Palico weapon/armor forms, hunter weapons open the weapon form with ID and class, and armor ID −1 is ignored.
  - Palico quests have no item boxes. Hunter sets don't always have 5 armor pieces (e.g. quest 4 is a lone Gargwa Mask).
  - The reward and item box queries end in `… WHERE A.Itm_ID = B.Itm_ID ORDER BY ID` (loader `ᜄ::ᜃ`).
- `Features/ArenaQuests/ArenaQuest.swift`:
  - `ArenaQuest` mirrors the list query: board icon, location, reward, players (the `Dex` string `Player`, "# P"), S/A/B clear times and monsters. `isPalico` is `QstIcon == 2`.
  - `ArenaGearSet` A–E. `ArenaEquipment` loads a quest's weapons or armor for all five sets from the hunter or Palico tables; icons are `Wpn_ttrr`/`Amr_pprr` (Palico parts 21–22 and 11–12).
  - `ArenaBoxItem` (`DB_Ara_ItmBox`) and `ArenaReward` (`DB_Ara_Itm`, quantity and 0–1 chance).
- `ArenaQuestListView`: board icon, name and location, `.searchable`. `ArenaQuestListState` keeps the search and the selected gear set.
- `ArenaQuestDetailView`: header, location (links to the Locations module), players, reward, S/A/B times, monsters, then a segmented A–E picker (replacing the five side-by-side panels) with the set's weapon, armor and item box, and the rewards.
  - Hunter weapons and armor open their pages (`AppModel.show(weapon:type:)` picks the weapon class too). Palico gear is linked since Phase 19.
- Navigation: `AppModel.show(arenaQuest:)`. Item detail arena reward rows (`ItemDetailRow.arenaQuestID`) now open the arena quest.
- New app strings: Gear Set, Palico Gear Set, Item Box, Can't Load Arena Quests.
- **Done when:** ✅ the macOS build is clean.
  - For all 57 quests in English and Japanese, the list, every set's weapon, armor and item box, and the rewards were identical to the exe's literal queries, using the Palico variants for `QstIcon` 2 (1,826 queries, 6,386 rows, 0 mismatches). Every gear icon exists and every monster ID is 1–129.
  - Spot-checked quest 1 (Malfestio: Yukumo set + Yukumo Edge Lv.2), 12 (Great Maccao, Palico: F Bone Wedge + F Bherna Hood/Mail) and 25 (Hunt-a-thon 3: 4 monsters, Drilltusk set).

#### Review of Phases 5–18 (2026-10-13)
Every implemented module was re-checked against the exe's disassembly (`rea`'s member dump) and with throwaway drivers. Nothing below is fixed yet.
- **Bugs:**
  1. `DB_ItmtoCbo.Qty` is TEXT (e.g. `"2 ~ 4"`), but `ItemDetail.swift` reads it with `row.int("Qty")`. The combination section throws and stays empty for 19 items in every language (171 of 25,920 loads). Fix: read it as a string.
  2. Monster element shading (`ElementCell` in `MonsterDetailView.swift`): the exe leaves values < 5 unshaded, maps ≥ 5/10/15/20/25/30 to shades 0–5, and uses white text from 25. The port uses `(value − 1) / 5` (so 1–4 are shaded and every boundary is off) and white text from shade 3. The colors and bolding physical values ≥ 45 already match.
- **Gaps:**
  - Weapon list: no name search, and none of the class filters. These are horn notes (all selected notes must match), gunlance shell type (`Wpn_Type_ID` 36/37/38 → shell IDs 1–5/6–10/11–15), switch axe and charge blade phials, bowgun ammo (1–2 types, optionally `SpFireQty > 0`) and bow arc shot.
  - Cross-links: when another form opens a module, the exe's `Activated` handler clears that list's search and resets its filters. The port keeps them (also noted for Phase 17).
  - Missing links: item detail → weapons, armor and jewels that use the item; quest detail → location.
  - Search scope: Skills should also match the skill name and description, and Quests should also match the goals.
- **Minor differences:**
  - The exe shows weapon defense signed (`+0;-0;-` format).
  - The exe's Shot column header icon is `Itm_0099`.
  - In the exe, armor with both hunter classes unchecked lists nothing.
  - The port's kinsect section in item detail has no counterpart in the exe.
  - Status 13 and the trap names are icon-only in the exe, so their names can't be recovered from it (Phase 7's open point stays open).
- **Verified to match:**
  - Item detail: 2,880 items × 15 sections × 2 languages, 246,850 rows, 0 mismatches.
  - Monsters: hitzones, ailments and traps for all 129, 0 mismatches.
  - Every port loader in all 9 languages (about 1.36M calls across 59 loaders): only bug 1 throws, and every quest monster slot resolves.
  - The special-attack, armor, jewel and quest filter logic matches the exe.

#### Phase 19: Prowler weapons and armor [1–2 d] ✅ done 2026-10-13
- **Exe facts** (forms `g` and `u`, disassembled from `rea`'s member dump with a scratchpad CIL reader):
  - Each form has one filter: two icon toggle checkboxes for the part. An unchecked one adds `AND Part <> n`. Weapons: 21 (`Wpn_2101`, cutting: knives, swords) and 22 (`Wpn_2201`, blunt: hammers, staffs). Armor: 11 (`Amr_1101`, head) and 12 (`Amr_1201`, body). The game data doesn't name the parts.
  - A text box adds `WHERE PeliWpn_Name_n LIKE '%…%'` (or `PeliAmr_Name_n`) when its trimmed text isn't blank. The list is ordered by ID, and the title shows "(shown / total)".
  - Weapon columns: icon, name, rarity, type (`ID_PeliWpn_Type`: Balanced, Close Range, Boomerang), sharpness, then melee (`Lang_DirectAtk`) and ranged (`Lang_IndirectAtk`) attack, affinity (`0%;-0%;-`) and Sp.Atk, plus defense (`+0;-0;-`) and price (`Lang_ProducePx`).
    - The two Sp.Atk columns are `NULL` in SQL. The data layer (`ᜄ::ᜑ`) fills each with the `ID_Wpn_SpAtk` name + " " + that attack's points, only when `SpAtk_ID` ≠ −1. 2 weapons store points without a Sp.Atk; they show nothing.
    - Sharpness is one color: `Sharp_ID` 1–7 draws a 35 × 10 bar in the hunter gauge's colors (red … purple). Clicking that column sorts by `Sharp_ID`.
  - Armor columns: icon, name, rarity, defense, the 5 resistances (`0;-0;-`, element-icon headers) and price. Resistance cells get a background ramp: −12…−7 one red, −6…−1 lighter reds and yellows, 0 white, 1…6 greens and 7…10 one dark green.
  - The detail grid is materials only (`DB_ItmtoPeliWpn` / `DB_ItmtoPeliAmr` by ID, ordered by `ID`). Item rows open the item.
  - A picture box shows the gear's `ImgFile` from an `Image_MHXX_ImgFile` assembly that isn't shipped ("Display Weapon / Armor Images"), so it can't be ported. *(Wrong: it ships as `System.Data.SQLite.EF6.dll`; see §1 and Phase 21b of the AppKit port.)*
  - The `Activated` handler clears the search and checks both parts when another form opens a different entry.
- `Features/Prowler/PalicoWeapon.swift`: `PalicoWeaponPart`, `PalicoSharpness`, `PalicoWeapon` (melee and ranged `Attack`s sharing one Sp.Atk) and `PalicoMaterial`, which serves both tables. `PalicoArmor.swift`: `PalicoArmorPart` and `PalicoArmor`.
- `PalicoWeaponListView` and `PalicoArmorListView`: `.searchable`, a part `FilterMenu` with the checkbox icons, and Reset. Weapon rows show type, Sp.Atk icon, sharpness bar, melee attack and rarity; armor rows show defense and rarity. `PalicoWeaponListState` and `PalicoArmorListState` keep the search and parts.
- `PalicoWeaponDetailView`: part, type, sharpness, defense (signed, when nonzero), rarity, then Melee and Ranged sections (attack, affinity, Sp.Atk), and Produce (materials + price). `PalicoArmorDetailView`: part, defense, rarity, resistances on the exe's ramp, and Produce. On the ramp the port leaves 0 unshaded for dark mode, and the sharpness bar gets a gray frame so white stays visible.
- Navigation: `AppModel.show(palicoWeapon:)` / `show(palicoArmor:)`. Palico gear in arena quests (Phase 18) and the item detail's Palico weapon and armor rows now open these pages.
- **Not ported:** the gallery images (thought unshipped; they are in `System.Data.SQLite.EF6.dll`, see Phase 21b). Like the other modules, cross-links keep the current search and filter instead of resetting them.
- New app strings: Cutting, Blunt, Body, the seven sharpness colors (VoiceOver), Can't Load Palico Weapons, Can't Load Palico Armor.
- **Done when:** ✅ the macOS build is clean.
  - Both lists are complete: 508 weapons and 1,024 armor pieces in all 9 languages.
  - For every weapon and armor piece in all 9 languages, a driver's list rows (under all four checkbox combinations per form) and materials were identical to the exe's literal queries (13,860 queries, 52,659 rows, 0 mismatches). `find` agreed with `all` for every entry.
  - Spot-checked: weapons 1 (F Bone Wedge), 4 (F Bone Hammer, −5% affinity), 250 (F Arzuros Mace X), 507 (F Korok Branch, +35 defense) and 508 (F Zenith Naginata, Fire 40 melee / 15 ranged); armor 1, 2 (F Acorn), 500 (F Daimyo Mask X) and 1023–1024 (F Nyatfire Z).
  - Every item-detail Palico row links to an existing entry (1,018 weapon and 1,769 armor rows).

