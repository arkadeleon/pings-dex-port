# MHXX Dex

- **Original:** `Windows/`, MHXX Dex v1.2 Build 5 (2018-11-15), a WinForms app on .NET 2.0.
- **Port:** `Xcode/MHXX Dex.xcodeproj`, bundle ID `com.github.arkadeleon.MHXX-Dex`, macOS 26, AppKit.
- **Status:** restarted from scratch as a native AppKit app. Only the extraction tools and the extracted data are kept from the first (SwiftUI) port; Phases 1–27 are planned. See [PORT_PLAN.md](PORT_PLAN.md).

## Regenerating resources

Run these from this folder:

```sh
python3 -I Tools/decrypt_db.py "Windows/System.Data.SQLite.Linq.dll" /tmp/raw.sqlite
sqlite3 /tmp/raw.sqlite "VACUUM INTO 'Xcode/MHXX Dex/Resources/mhxx.sqlite'"
python3 -I Tools/extract_strings.py Windows/Language "Xcode/MHXX Dex/Resources/Dex.xcstrings"
python3 -I Tools/extract_images.py "Windows/MHXX Dex.exe" "Xcode/MHXX Dex/Resources/GameImages.xcassets"
```

`Tools/extract_sql.py` and `Tools/extract_weapon_tree.py` read a `monodis` disassembly of the exe instead (see their docstrings).
