# Changelog

## 1.1.0 – 2026-12-03

### New
- **Own photos:** Each plant can now have its own photo. It's scaled down, saved as JPEG without location data, and stays on the device.
- **Watering reminders:** Turn on a reminder per plant and get a local notification at 9:00 on the day it needs water. If notifications are declined, the switch stays off and a short hint explains why.
- **Last watered:** Plant cards and the detail view now show when a plant was last watered.
- **Input limits:** Names and locations stop at 50 characters, notes at 500.

### Changed
- Beanji is now fully offline. The remote plant API and image downloads are gone; species show a local placeholder.
- Cleaner code: care defaults live in one place, the detail view owns its own sheets and alerts, and the care schedule has its own unit tests.

### Behind the scenes
- `scripts/verify.sh` runs static checks and the tests on an iPhone simulator. The static checks catch network code, broken architecture rules and personal data.
- A GitHub Actions workflow runs it on every commit to `main` and builds an unsigned `Beanji.ipa`, kept as an artifact for 7 days.
- `.gitattributes` keeps line endings consistent across Windows and macOS.

## 1.0.0 – 2026-10-05

- First release: offline plant catalog with search, personal plants, individual watering and fertilizing intervals, a weekly care calendar with a Today view, and a saved watering history. In English and German.
