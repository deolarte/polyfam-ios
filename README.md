# PolyFam

Universal iOS 17+, iPadOS 17+, and CarPlay family language-learning app for **English**, **Spanish**, **Mandarin Chinese**, and optional **Toisan (Taishanese)** dialect—including a distraction-free **Child Mode** and **CarPlay Commute Mode**.

## Thin-Storage Public Repo Architecture

- **Zero Git Bloat:** Large media binaries (`.webp`, `.m4a`, `.zip`), Xcode `DerivedData`, `.xcarchive`, and `.xcodeproj` are excluded by `.gitignore`.
- **Cloud Builds:** GitHub Actions (`macos-latest`) runs `swift test` and `xcodebuild` verification on every push/PR.
- **External Language Packs:** `PackDownloadManager` fetches `manifest.json` and topic `.zip` packs from a configurable public URL (GitHub Releases or Cloudflare R2) into `Application Support/PolyFam/Packs/` for 100% offline use.
- **First-Launch Fallback:** Includes a lightweight 2-topic ("Animals", "Food") 10-card SF-Symbol fallback seed so the app works immediately offline.
- **Private Family Data:** Family profiles, streaks, progress, and custom Toisan `.m4a` recordings sync privately via **SwiftData + CloudKit** (`CKAsset`) and are never committed to Git.

## Local Setup

1. Copy the config template (gitignored):
   ```sh
   cp .xcconfig.template Local.xcconfig
   ```
2. Fill in `DEVELOPMENT_TEAM`, `PRODUCT_BUNDLE_IDENTIFIER`, `ICLOUD_CONTAINER_IDENTIFIER`, and `POLYFAM_MANIFEST_URL` in `Local.xcconfig`.
3. Generate the Xcode project:
   ```sh
   xcodegen generate
   open PolyFam.xcodeproj
   ```
4. Run unit tests quickly without Xcode:
   ```sh
   swift test
   ```

## GitHub Actions Secrets (for TestFlight / Signed Releases)

The default `ios-ci.yml` workflow runs unsigned simulator builds and `swift test` with zero secrets. When adding TestFlight distribution, configure these GitHub repository secrets:

| Secret | Purpose |
| --- | --- |
| `APPLE_TEAM_ID` | Apple Developer Team ID |
| `BUILD_CERTIFICATE_BASE64` | Base64-encoded `.p12` distribution certificate |
| `P12_PASSWORD` | Password for the `.p12` certificate |
| `PROVISIONING_PROFILE_BASE64` | Base64-encoded App Store / Ad Hoc provisioning profile |
| `APP_STORE_CONNECT_API_KEY_ID` | App Store Connect API Key ID |
| `APP_STORE_CONNECT_ISSUER_ID` | App Store Connect Issuer ID |
| `APP_STORE_CONNECT_API_KEY_BASE64` | Base64-encoded `.p8` App Store Connect key |
