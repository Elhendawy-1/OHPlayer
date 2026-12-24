# iOS Direct Install Guide / دليل التثبيت المباشر على iPhone

## Overview / نظرة عامة
Apple requires every iOS app to be cryptographically signed before installation. Below are the **3 verified ways** to install **OH Player** on iPhone & iPad directly from a link:

---

### Option 1: Unlisted App Store / TestFlight Direct Link (Best for Everyone)
- **Experience:** True 1-tap link you share on GitHub or WhatsApp — works on **every iPhone worldwide**, zero PC, zero expiration (Unlisted App Store) or up to 10,000 external testers / 90 days (TestFlight).
- **Requirement:** Paid **Apple Developer Program** (\$99/year) + Apple App Review.
- **Official Docs:**
  - [Apple Unlisted App Distribution](https://developer.apple.com/support/unlisted-app-distribution/)
  - [TestFlight Public Links](https://developer.apple.com/testflight/)

---

### Option 2: Direct Safari OTA (`itms-services://`) — Already Wired in This Repo!
This repository already includes:
- [`docs/manifest.plist`](manifest.plist) — Apple OTA manifest pointing to `OHPlayer-iOS-signed.ipa`.
- [`docs/index.html`](index.html) — Auto-reveals the green **Direct Safari Install (`OTA`)** button the moment `OHPlayer-iOS-signed.ipa` exists in the latest GitHub Release (also reachable directly via `https://elhendawy-1.github.io/OHPlayer/?open=ota`).
- [`.github/workflows/build-release.yml`](../.github/workflows/build-release.yml) — Automatically signs and uploads `OHPlayer-iOS-signed.ipa` when you add these **3 GitHub Repository Secrets** (`Settings → Secrets and variables → Actions`):

| Secret Name | Value |
| --- | --- |
| `IOS_P12_BASE64` | Base64-encoded `.p12` signing certificate (from Apple Developer Ad-Hoc OR low-cost UDID certificate provider like KravaSign / UDIDRegistrations) |
| `IOS_P12_PASSWORD` | Password of the `.p12` file |
| `IOS_PROVISION_PROFILE_BASE64` | Base64-encoded `.mobileprovision` file matching `com.ohplayer.app` |

Once added, push a new release tag (e.g. `v1.0.1`) — GitHub Actions signs the `.ipa`, publishes it, and the **1-tap Safari OTA button** turns ON automatically!

---

### Option 3: Feather / SideStore / AltStore Source (Active Right Now!)
- **One-Tap Source Hub:** https://elhendawy-1.github.io/OHPlayer/
- **Add to Feather (100% On-Device / Zero PC):** https://elhendawy-1.github.io/OHPlayer/?open=feather
- **Add to SideStore (Free, PC once only):** https://elhendawy-1.github.io/OHPlayer/?open=sidestore
- **Add to AltStore:** https://elhendawy-1.github.io/OHPlayer/?open=altstore
- **Source JSON URL:** `https://elhendawy-1.github.io/OHPlayer/altstore-source.json`

> - **Feather (Zero PC):** Works 100% on-device from Safari — import your `.p12` + `.mobileprovision` certificate into Feather, tap **Add to Feather**, and install/update **OH Player** directly on iPhone without a computer.
> - **SideStore (100% Free):** Outside the EU, **SideStore** only requires a computer **once** for initial installation; afterward, installing, updating, and refreshing **OH Player** happens directly on iPhone over Wi-Fi with no computer.
