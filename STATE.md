# STATE.md — PolyFam

**Current Milestone:** M3 — TestFlight Quality, Data Integrity & HD Artwork Pipeline

## Upgrade Checklist (M2)
- [x] Codebase audit & `STATE.md` updated
- [x] App display name standardized to **PolyFam** + AppIcon
- [x] **1. Sign in with Apple & CloudKit Sync:** `AuthManager` (`@Observable`), Keychain `userID` storage, credential state check, `CKContainer` sync status indicator, entitlements (`applesignin`, `iCloud`/CloudKit, `remote-notification`)
- [x] **2. Gamification & Learning Engine:** `GamificationEngine` (+5 listen, +25 Toisan record, +15 master, +30+ quiz), swipeable/flippable Flashcards, Audio Quiz, Child Mode star-jar & Parent Dashboard, Family Leaderboard podium & badges
- [x] **3. Expanded Curriculum (150+ Words) & Card Visuals:** 8-topic JSON seed packs (`Resources/SeedPacks/`), vibrant multi-layered gradient/emoji `CardArtworkView` + WebP pack support
- [x] **4. Polished Profile Creation & Settings:** Visual avatar/color picker, role selector, daily XP goal, language display toggles
- [x] **5. TestFlight quality pass:** XP event ledger, stable leaderboard ties, friendly local-only Apple sign-in fallback, compact progress layout
- [x] **6. HD artwork pipeline:** Hybrid Fluent Emoji/Gemini generator, GitHub Release workflow, audited 152-card fallback artwork, Application Support lookup

## Completed (M1)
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
1. **Verify Cloud CI:** Check the `iOS CI` GitHub Actions workflow on `macos-latest` (`deolarte/polyfam-ios`).
2. **Apple Developer & CarPlay Entitlement:** Request the CarPlay Audio entitlement (`com.apple.developer.carplay-audio`) in the Apple Developer portal and configure CloudKit container `iCloud.<bundle-id>`.
3. **Configure TestFlight Secrets:** Add the 7 Apple signing secrets documented in `README.md` (and optional `POLYFAM_BUNDLE_ID` / `POLYFAM_MANIFEST_URL` repo variables) to run `.github/workflows/testflight.yml`.

## Media Pack Workflow

Run **Actions → Build media packs → Run workflow** on GitHub. The workflow needs the repository secret `GEMINI_API_KEY`; it generates Fluent Emoji 3D assets for standard nouns and Gemini transparent illustrations for cultural cards, then publishes `manifest.json` and per-topic WebP archives to the `packs-latest` release. Generated media is never committed locally.
