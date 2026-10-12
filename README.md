# pings-dex-port

Native SwiftUI ports of Windows dex apps, one folder per dex.

| Dex | Original | Port status |
| --- | --- | --- |
| [MHXX Dex](MHXX%20Dex/) | v1.2 Build 5 | Phases 1–16 of 30 done (core modules); see [PORT_PLAN.md](MHXX%20Dex/PORT_PLAN.md) |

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
