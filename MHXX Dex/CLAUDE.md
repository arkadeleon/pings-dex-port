# MHXX Dex

- `PORT_PLAN.md` is the plan and the record of findings. Paths in it are relative to this folder.
- **Database:** `Windows/System.Data.SQLite.Linq.dll` is the RC4-encrypted SQLite database, not a DLL. Its password is `Thank_You_Ryozo_Tsujimoto!`. `DontStealMyWork!` and `StillStealingAgain??ULame!!` in the exe are decoys. The decrypted copy is `Xcode/MHXX Dex/Resources/mhxx.sqlite`. Name columns `_0`…`_8` are en, zh-CN, zh-TW, ja, ko, de, fr, it, es, and all nine are filled.
- **Strings:** strings from the Windows app live in the generated `Resources/Dex.xcstrings`. Look them up with `tableName: "Dex"` or `LocalizedStringResource(_, table: "Dex")`. Never hand-edit that file; regenerate it with `Tools/extract_strings.py`. Strings the port adds go in the Xcode-managed `Localizable.xcstrings`.
- **Module codes:** `Ara` is Arena quests and `Hfh` is Hunters for Hire.
- `monodis` is at `/opt/homebrew/bin` for disassembling `Windows/MHXX Dex.exe`.
