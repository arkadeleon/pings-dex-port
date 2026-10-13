# MHXX Dex

- **Original:** `Windows/`, MHXX Dex v1.2 Build 5 (2018-11-15), a WinForms app on .NET 2.0.
- **Port:** `Xcode/MHXX Dex.xcodeproj`, bundle ID `com.github.arkadeleon.MHXX-Dex`, iOS 17 / macOS 14 / visionOS 2.
- **Status:** Phases 1–19 are done: extraction, the database layer and app shell, plus items, monsters, weapons, armor, skills, decorations, quests, locations, arena quests and Palico weapons and armor. See [PORT_PLAN.md](PORT_PLAN.md).

## Regenerating resources

Run these from this folder:

```sh
python3 -I Tools/decrypt_db.py "Windows/System.Data.SQLite.Linq.dll" /tmp/raw.sqlite
sqlite3 /tmp/raw.sqlite "VACUUM INTO 'Xcode/MHXX Dex/Resources/mhxx.sqlite'"
python3 -I Tools/extract_strings.py Windows/Language "Xcode/MHXX Dex/Resources/Dex.xcstrings"
python3 -I Tools/extract_images.py "Windows/MHXX Dex.exe" "Xcode/MHXX Dex/Resources/GameImages.xcassets"
```

`Tools/extract_sql.py` and `Tools/extract_weapon_tree.py` read a `monodis` disassembly of the exe instead (see their docstrings).
