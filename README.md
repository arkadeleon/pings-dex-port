# pings-dex-port

Native macOS ports of Windows dex apps, one folder per dex.

| Dex | Original | Port status |
| --- | --- | --- |
| [MH3G Dex](MH3G%20Dex/) | v1.0 Build 9 | Completed |
| [MH4 Dex](MH4%20Dex/) | v1.0 Build 4 | Completed |
| [MH4G Dex](MH4G%20Dex/) | v1.0 Build 7 | Completed |
| [MHR Dex](MHR%20Dex/) | v1.0 Build 8 | Completed |
| [MHRS Dex](MHRS%20Dex/) | v1.3 Build 6 | Completed |
| [MHX Dex](MHX%20Dex/) | v1.1 Build 7 | Completed |
| [MHXX Dex](MHXX%20Dex/) | v1.2 Build 5 | Completed |
| [Poke Dex](Poke%20Dex/) | v1.2 Build 34 | Completed |

## Layout

Each dex folder has the same layout:

```
<Name> Dex/
  Windows/       The original app, unchanged
  Tools/         Python scripts that extract data from Windows/ into Xcode/
  Xcode/         The Xcode project (macOS)
```

Run the scripts in `Tools/` from the dex folder. Each script's docstring shows its usage.
