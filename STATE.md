# STATE.md — PolyFam

**Current Milestone:** M1 — Core Architecture, Offline Packs, SwiftUI Views & CarPlay Scaffolded

## Completed
- Standalone thin-storage public repo scaffolded (`Package.swift`, `project.yml`, `.gitignore`, `.xcconfig.template`, `.github/workflows/ios-ci.yml`).
- SwiftData CloudKit-compatible models (`FamilyMember`, `Topic`, `Flashcard`, `WordProgress`).
- `PolyFamRepository` + 2-topic ("Animals", "Food") 10-card fallback seed with English, Spanish, Mandarin Pinyin, and Toisan phonetics.
- `PackDownloadManager` with pure-Swift ZIP unpacker (`Compression`) + `Packs/sample-manifest.json` & `Packs/manifest.schema.json`.
- `AudioService` (`AVAudioPlayer`, `AVSpeechSynthesizer` for `en-US`/`es-MX`/`zh-CN`, `AVAudioRecorder` for Toisan `.m4a`) + `CloudKitAssetSyncService` (`CKAsset`).
- SwiftUI views: Profile Switcher, Leaderboard, Adaptive Flashcard Study View (`NavigationSplitView` + iPhone stack), Child Mode (3-second parent gate), and Offline Packs Manager.
- `CarPlaySceneDelegate` (`CPListTemplate`, `CPNowPlayingTemplate`, `MPNowPlayingInfoCenter`, `.playback` audio loop).
- Registered in PilotDeck / PilotDeckMobile via `~/Developer/polyfam-ios`.

## External Pack Hosting Instructions (GitHub Releases / Cloudflare R2)
1. Prepare a topic folder containing `cards.json`, `images/*.webp`, and `audio/*.m4a`, then zip it as `<topic-id>-v<version>.zip`.
2. Upload the `.zip` to either:
   - **GitHub Releases:** Create a release tag (e.g., `packs-v1.0.0`) and attach the `.zip` assets.
   - **Cloudflare R2:** Upload to a public R2 bucket with CORS enabled for `GET`.
3. Update `manifest.json` (matching `Packs/manifest.schema.json`) with the public `downloadURL`, `sizeBytes`, `sha256`, and `version`, and host `manifest.json` at `POLYFAM_MANIFEST_URL`.

## Next Tasks
1. **Create Public GitHub Repo:**
   ```sh
   gh repo create polyfam-ios --public --source=. --remote=origin --push
   ```
2. **Verify Cloud CI:** Check the `iOS CI` GitHub Actions workflow on `macos-latest`.
3. **Apple Developer & CarPlay Entitlement:** Request the CarPlay Audio entitlement (`com.apple.developer.carplay-audio`) in the Apple Developer portal and configure CloudKit container `iCloud.<bundle-id>`.
4. **TestFlight Setup:** Add Apple signing secrets to GitHub Actions and add a `testflight.yml` Fastlane/xcodebuild export job.
