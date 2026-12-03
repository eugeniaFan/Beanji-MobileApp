# Beanji - iOS Plant Care App

![Platform](https://img.shields.io/badge/platform-iOS%2026.5%2B-black)
![Swift](https://img.shields.io/badge/Swift-5-F05138?logo=swift&logoColor=white)
![Xcode](https://img.shields.io/badge/Xcode-26.6-147EFB?logo=xcode&logoColor=white)
![UI](https://img.shields.io/badge/UI-SwiftUI-0D96F6)
![Dependencies](https://img.shields.io/badge/Dependencies-none-brightgreen)
![Persistence](https://img.shields.io/badge/Persistence-SwiftData-6E5AE6)
![Localization](https://img.shields.io/badge/Localization-EN%20%7C%20DE-2EA44F)
![Status](https://img.shields.io/badge/status-archived-lightgrey)

Beanji is a local-first iOS plant-care application for people who want a simple overview of their plants and recurring care routines. It combines an offline plant catalog with personal care schedules and persistent watering history.

> **Project status: Archived – portfolio project.**
> Beanji is no longer in active development. This repository is published as a portfolio piece to show architecture, testing, and code quality. v1.1.0 is the last update; nothing more is planned after it. The catalog is intentionally limited to three example plants.


## Features

- Browse and search a validated offline plant catalog.
- Add catalog plants or create personal plants manually.
- Edit plant details and individual watering and fertilizing intervals.
- Select a day in the weekly calendar to view upcoming watering tasks, while Today keeps overdue, due-today, and completed tasks together.
- Persist completed watering actions and automatically recalculate the next due date.
- Add your own photo to a plant. It is scaled to at most 1024 px and re-encoded as JPEG, which removes EXIF data such as the GPS location.
- Get a local notification as a watering reminder.
- See when each plant was last watered, on the plant card and in the detail view.
- Name and location are limited to 50 characters, notes to 500.

Beanji works offline and does not require an account, backend, or API key.

## Screenshots

| Care schedule | Plant collection | Plant details |
| --- | --- | --- |
| <img src="docs/screenshots/care-schedule.png" alt="Today view with watering tasks and weekly care calendar" width="260"> | <img src="docs/screenshots/plant-collection.png" alt="Personal plant collection and local catalog" width="260"> | <img src="docs/screenshots/plant-details.png" alt="Plant details with individual care schedule" width="260"> |

## Architecture and Data 

Beanji follows pragmatic MVVM with repository boundaries around persistence and catalog access.

```text
SwiftUI Views
    ↓
Observable MainActor ViewModels
    ↓
Repository and provider protocols
    ↓
SwiftData persistence / bundled JSON catalog
```

Key architectural decisions:

- Views render observable state while ViewModels coordinate feature behavior.
- Repository protocols keep SwiftData and catalog access outside the UI.
- In-memory repository implementations support previews and focused tests.
- Shared domain logic calculates watering and fertilizing schedules independently from SwiftUI.
- Completing a watering task updates the plant and persists a care event in one repository operation.

Personal plants and completed care events are stored locally with SwiftData. The bundled `houseplants.json` catalog uses a Beanji-specific schema and is decoded and validated before its entries reach the UI.

## Requirements

- Xcode 26.6 or newer
- iOS 26.5 or newer
- An available iOS simulator or compatible device

The project has no external package dependencies.

## Getting started

```bash
git clone https://github.com/eugeniaFan/Beanji-MobileApp.git
cd Beanji-MobileApp
open Beanji/Beanji.xcodeproj
```

Select the `Beanji` scheme and run the app with `Command + R`. 
No additional configuration is required.

## Testing

The unit test suite covers:

- Bundled catalog decoding, validation, and metadata mapping
- Local catalog search
- Manual plant creation, editing, and catalog-specific detail behavior
- Watering and fertilizing schedule calculations
- Care-calendar day selection, empty states, completion, and error handling
- SwiftData care-event persistence and atomic watering updates

UI coverage includes launch checks, launch performance measurement, and one focused manual Add Plant flow.

Run the complete test suite in Xcode with `Command + U`, or run the same checks as CI:

```bash
bash scripts/verify.sh
```

This runs the static checks and then `xcodebuild test` on an iPhone simulator without signing. `bash scripts/verify.sh --static` runs only the static checks and needs no Xcode. The GitHub Actions workflow `.github/workflows/ios-tests.yml` runs the same script on macOS for every commit to `main` and on manual runs.

## Localization and accessibility

Beanji supports English and German through a String Catalog and follows the standard iOS per-app language setting.

Key icon-only controls and combined care information include localized accessibility labels for assistive technologies such as VoiceOver. Decorative images are hidden from accessibility when adjacent text already provides the same information.

## Privacy

Beanji stores personal plant and care data locally on the device. It does not require an account or backend and does not transmit personal plant data.

Watering reminders are local notifications scheduled on the device; nothing is sent to a server. Photos you add stay on the device, and EXIF metadata (including location) is removed before they are stored. The photo picker needs no photo library permission.

## License

Copyright © 2026 Eugenia Fanenstiel. All rights reserved.

This repository is published for portfolio and evaluation purposes. No open-source license is granted. Use, modification, or redistribution of the source code and bundled content requires prior written permission, except where permitted by applicable law or GitHub's Terms of Service.
