# Bonker Bash for iOS

Native SwiftUI shell for the Bonker Bash vertical port. The match arena is a portrait CartoonArena (web projection, stone pavers, full-size PNG Bonker rigs) rather than a SceneKit island.

## Requirements

- Xcode 26.3 or later
- iOS 26.2 simulator or device

## Open and run

```bash
open BonkerBash.xcodeproj
```

Select the `BonkerBash` scheme and an iPhone or iPad simulator, then Run.

Command-line build:

```bash
xcodebuild -scheme BonkerBash -destination 'platform=iOS Simulator,name=iPhone 16' build
```

If that simulator runtime is older than the deployment target, pick an installed iOS 26 simulator instead.

## Layout

| Folder | Role |
|---|---|
| `BonkerBash/Data/` | Roster, combat data, guest profile, realm ladder |
| `BonkerBash/UI/` | Vertical Home, deck/dossier/settings sheets, match container |
| `BonkerBash/App/` | SwiftUI lifecycle, root navigation, UserDefaults guest profile |
| `BonkerBash/Arena/` | SwiftUI CartoonArena canvas, web projection, and full-size PNG unit rigs |
| `BonkerBash/Resources/` | Web PNGs, Archivo Black, Rubik |
| `BonkerBash/Engine/` | Rules engine from `main` |
| `BonkerBash/Audio/` | Procedural menu/plan/battle music and combat SFX, gated by the sound setting |

The app is portrait-only on iPhone and iPad.

## Fonts

Archivo Black and Rubik are bundled under `BonkerBash/Resources/Fonts/` with their OFL licenses. See that folder's README if the files need to be restored.
