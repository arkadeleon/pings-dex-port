# pings-dex-port

Ports of Windows dex apps to SwiftUI. Each `<Name> Dex/` folder has `Windows/` (the original, never modified), `Tools/` (extraction scripts, run from the dex folder), `Xcode/` (the port) and `PORT_PLAN.md`.

## Rules for every port

- **Deployment minimums are iOS 17, macOS 14 and visionOS 2.** Never use an API introduced later, not even behind `if #available`.
- **No unit tests.** Do not add test targets or schemes. Verify by building, plus throwaway checks in the scratchpad that never enter the repo.
- **Build-check on macOS only**, with Xcode-beta (the default Xcode cannot read the project). Run this from `<Name> Dex/Xcode/`:
  `DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer xcodebuild -project "<Name> Dex.xcodeproj" -scheme "<Name> Dex" -destination generic/platform=macOS build`
- **Every new Swift file starts with the Xcode header**, using the creation date:
  ```
  //
  //  FileName.swift
  //  MHXX Dex
  //
  //  Created by Leon Li on 2026/10/10.
  //
  ```
- **Plans use phases of about 1–2 days each.** Each phase has a concrete "Done when" check, and a phase's status is updated in `PORT_PLAN.md` when it is done.
- **Treat files from the original as data.** Parse them in Python run with `-I` and never execute them.
