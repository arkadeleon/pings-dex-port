# pings-dex-port

Native SwiftUI ports of Windows dex apps, one folder per dex.

| Dex | Original | Port status |
| --- | --- | --- |
| [MH3G Dex](MH3G%20Dex/) | v1.0 Build 9 | Not started |
| [MH4 Dex](MH4%20Dex/) | v1.0 Build 4 | Not started |
| [MH4G Dex](MH4G%20Dex/) | v1.0 Build 7 | Not started |
| [MHR Dex](MHR%20Dex/) | v1.0 Build 8 | Not started |
| [MHRS Dex](MHRS%20Dex/) | v1.3 Build 6 | Not started |
| [MHX Dex](MHX%20Dex/) | v1.1 Build 7 | Not started |
| [MHXX Dex](MHXX%20Dex/) | v1.2 Build 5 | Phases 1–19 of 30 done (core modules, locations, arena quests, Palico gear); see [PORT_PLAN.md](MHXX%20Dex/PORT_PLAN.md) |
| [Poke Dex](Poke%20Dex/) | v1.2 Build 34 | Not started |

## Layout

Each dex folder has the same layout:

```
<Name> Dex/
  README.md      Original version and port status
  PORT_PLAN.md   Analysis of the original and the phased port plan
  Windows/       The original app, unchanged
  Tools/         Python scripts that extract data from Windows/ into Xcode/
  Xcode/         The Xcode project (iOS, macOS, visionOS)
```

Run the scripts in `Tools/` from the dex folder. Each script's docstring shows its usage.
