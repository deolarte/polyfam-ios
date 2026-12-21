# STATE.md — PolyFam

**Current Milestone:** M3 — Complete ✅

## Upgrade Checklist (M3 — TestFlight Quality, Data Integrity & HD Artwork Pipeline)
- [x] Codebase audit & `STATE.md` updated
- [x] App display name standardized to **PolyFam** + AppIcon
- [x] **1. Sign in with Apple & CloudKit Sync:** `AuthManager` (`@Observable`), Keychain `userID` storage, credential state check, `CKContainer` sync status indicator, entitlements (`applesignin`, `iCloud`/CloudKit, `remote-notification`); Error 1000 → friendly banner + "Continue Locally"
- [x] **2. Gamification & Learning Engine:** `GamificationEngine` (+5 listen, +25 Toisan record, +15 master, +30+ quiz), swipeable/flippable Flashcards, Audio Quiz, Child Mode, Family Leaderboard podium & badges; `weeklyXP` shown consistently across Profiles and Leaderboard; tie-breaking by `wordsMastered → streak → xpPoints`
- [x] **3. Expanded Curriculum (152 Cards) & Card Visuals:** 8-topic JSON seed packs, vibrant `CardArtworkView` with Application Support `.webp` lookup + audited emoji fallbacks (all 152 unique; 🍤→🦐, 🐠→🐡, 🪑→🍴, 🛌→👘, 🫗→🥤 fixed)
- [x] **4. Polished Profile Creation & Settings:** Visual avatar/color picker, role selector, daily XP goal, language display toggles, phonetics toggle
- [x] **5. Study UX:** Show All Languages vs. Recall Flip toggle; IPA phonetics hidden by default (per-member setting); swipe navigation; `contentMargins(.bottom, 90)` for tab bar
- [x] **6. HD artwork pipeline:** `generate_pack_art.py` (Fluent Emoji 3D + `gemini-nano-banana-3` / `gemini-3.1-flash-lite-image` budget flag); `build-media-packs.yml` publishes to `packs-latest` release; no `.webp`/`.zip` in Git
- [x] **7. Offline Packs tab:** Pre-populated manifest URL, Advanced Source disclosure, installed topic rows show card count/recording count/HD pack size, tap to study
- [x] **8. Unit tests:** XP ledger sync, tie-breaking, 152-card unique emoji audit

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
