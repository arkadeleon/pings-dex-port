# MHXX Dex

- **UI is AppKit, built in code**: no SwiftUI, storyboards or xibs. State is `@Observable`: read it in AppKit's tracked methods (`viewWillLayout()`, `layout()`, `updateConstraints()`, `draw(_:)`), and run side effects such as queries and `reloadData()` from an `Observations` task, never from layout.
- `PORT_PLAN.md` is the plan and the record of findings. Paths in it are relative to this folder.
- **Database:** `Windows/System.Data.SQLite.Linq.dll` is the RC4-encrypted SQLite database, not a DLL. Its password is `Thank_You_Ryozo_Tsujimoto!`. `DontStealMyWork!` and `StillStealingAgain??ULame!!` in the exe are decoys. The decrypted copy is `Xcode/MHXX Dex/Resources/mhxx.sqlite`. Name columns `_0`…`_8` are en, zh-CN, zh-TW, ja, ko, de, fr, it, es, and all nine are filled.
- **Strings:** strings from the Windows app live in the generated `Resources/Dex.xcstrings`. Look them up with `tableName: "Dex"` or `LocalizedStringResource(_, table: "Dex")`. Never hand-edit that file; regenerate it with `Tools/extract_strings.py`. Strings the port adds go in the Xcode-managed `Localizable.xcstrings`.
- **Module codes:** `Ara` is Arena quests and `Hfh` is Hunters for Hire.
- `monodis` is not installed, so `Tools/extract_sql.py` and `Tools/extract_weapon_tree.py` can't be rerun. Without it, read the exe's UTF-16 string literals in Python as data (as in Phase 17), or ask before installing Mono.
