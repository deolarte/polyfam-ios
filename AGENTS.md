# AGENTS.md — PolyFam iOS

## Repository Rules
1. **Public Repo Hygiene (Zero PII & Zero Secrets):**
   - Never commit real family names, Apple Team IDs, signing keys (`.p8`, `.p12`, `.mobileprovision`), or `Local.xcconfig`.
   - Use synthetic placeholder names (`Parent 1`, `Parent 2`, `Little Learner`) in all seed data, previews, and tests.
   - Run `gitleaks protect --staged --redact` before every commit.
2. **Thin-Storage Discipline:**
   - Never commit `DerivedData/`, `.xcarchive`, `.xcodeproj/`, `.build/`, `.m4a` recordings, or `.zip`/`.webp` media packs.
   - Generate `PolyFam.xcodeproj` on demand via `xcodegen generate` from `project.yml`.
3. **Architecture:**
   - `Sources/PolyFamCore/`: Platform-independent SwiftData `@Model`s, `PolyFamRepository`, `PackDownloadManager`, `SeedData`, and pure-Swift ZIP unpacker. Tested with `swift test`.
   - `PolyFamApp/`: Universal SwiftUI views, `AudioService`, `CloudKitAssetSyncService`, and `CarPlaySceneDelegate`.
   - SwiftData models must use optional relationships and property default values for private CloudKit compatibility.
4. **Verification:**
   - Run `swift test` after any change to `Sources/PolyFamCore/` or `Tests/PolyFamCoreTests/`.
   - Run `xcodegen generate` and verify `project.yml` stays valid when adding/removing files in `PolyFamApp/`.

5. **HD Media Packs:**
   - Trigger `.github/workflows/build-media-packs.yml` manually from GitHub Actions.
   - Configure the repository secret `GEMINI_API_KEY` before running the workflow.
   - Use the workflow's budget-model input when a lower-cost Gemini image pass is desired.
   - Keep `dist/media-packs/`, `.webp`, and `.zip` outputs out of Git; they are published to the `packs-latest` GitHub Release.
