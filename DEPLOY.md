# Deploy: Google Play CI/CD

Status: MDocuments is registered in Play Console. Build 7 was uploaded by
hand, and GitHub Actions uploaded build 8 as an internal testing draft.

## Decisions already made

- The visible version comes from `pubspec.yaml`. GitHub Actions assigns the
  Android build number for Play uploads.
- Release track: closed testing first. Personal developer accounts created
  after November 2023 must run a closed test (at least 12 testers for 14 days
  in a row) before Play grants production access; until then CI uploads to
  the `alpha` (closed testing) track.
- Release builds come from `main`. There is no long-lived release branch.

## Already done

- Brand name: **MDocuments**. `applicationId`/`namespace` set to
  `uz.freyzan.mdocumentsmanager` (Android + iOS bundle id kept in sync).
  See the commit that moved `MainActivity.kt` and updated
  `build.gradle.kts` / `Info.plist` / `project.pbxproj`.
  The app was renamed from MDocumentsManager to MDocuments before the first
  Play upload; the package keeps the old name on purpose. Users never see
  it, and a Play package name can never change once the app is created.
- App icon generated (`flutter_launcher_icons`, adaptive icon for
  Android + full iOS set) from `assets/logo.png`.
- Store listing copy written: `metadata/listing.md` (title, short/full
  description in en/ru/uz, category, ASO keywords).
- Privacy policy page written: `docs/privacy-policy.html` (en/ru,
  toggle in-page), last revised 2026-11-30: discloses the Library tab's
  requests to the Internet Archive/arXiv, the "open selected text in…"
  actions and Android backup, matching `DATA_SAFETY.md`.
- Data Safety form answer key written: `DATA_SAFETY.md` (one data type:
  in-app search history, ephemeral, because of the Library tab).
- Privacy policy contact email filled in (`docs/privacy-policy.html`):
  freyzan2006@gmail.com.
- Phone screenshots retaken 2026-12-01 (Russian UI, 720×1440, ≤2:1):
  `metadata/screenshots/phone/01_home.png` … `07_docx.png` — home, library
  grid, DjVu reading, search, selection with highlights, the Library tab and
  a DOCX. Demo content only: public-domain books (War and Peace 1912,
  Alice ca. 1894, Twain, Tennyson, two 19th-century Russian books) and two
  self-written DOCX notes; no personal files.
- Feature graphic (needs redoing: predates DjVu/DOCX) generated programmatically (Pillow: app icon +
  Liberation Sans Bold title + violet accent subtitle on a black
  canvas matching brand colors): `metadata/feature_graphic.png`
  (1024×500, RGB PNG, no alpha).
- GitHub Pages enabled (`main` / `/docs`) and verified live:
  `https://morilogos.github.io/mdocuments/privacy-policy.html`
  — that's the URL for Play Console's privacy policy field.
- Upload keystore generated: `~/keystores/reader-documents/upload-keystore.jks`
  (alias `upload`, RSA 2048, valid until 2054-02-13, SHA-256 fingerprint
  `B6:9E:1E:27:5C:C8:FD:E8:33:FA:22:E9:F1:D7:05:7B:11:5B:B0:2D:F1:1F:8A:06:EC:C3:EA:0F:F1:FF:00:71`).
  **Back this file up outside this machine — losing it means losing the
  ability to update the app on Play, permanently.** Password is saved
  in your password manager (not repeated here).
- Release signing wired up in `android/app/build.gradle.kts`
  (`signingConfigs.release`, reading `android/key.properties`, which is
  now git-ignored along with `*.jks`/`*.keystore`). Verified: built a
  release APK and confirmed with `apksigner verify` that its signing
  certificate's SHA-256 matches the upload keystore's — it's genuinely
  signed with the upload key, not the debug one.

## Initial Play Console setup

1. Finish Google Play developer account verification.
2. Create the app in [Play Console](https://play.google.com/console): name, package name, store listing (use `metadata/listing.md` + `metadata/screenshots/phone/` + `metadata/feature_graphic.png`), content rating, privacy policy URL (see above), data safety form (use `DATA_SAFETY.md`).
3. Optional: tablet screenshots (not captured — no tablet/emulator on hand this session).
4. Build and upload the **first** release manually through the Play Console UI. Build it with the `Release (Android)` workflow, track `none`, and download the `.aab` from the run's artifacts (or locally: `flutter build appbundle --release`). The Play Developer API cannot create a new app or do this first upload — only update an app that already has at least one release.
5. In Google Cloud Console: enable the **Google Play Android Developer API**, create a service account, download its JSON key.
6. In Play Console → Users and permissions: invite that service account and
   grant it testing-track release permissions for MDocuments.

## GitHub repo secrets to add (Settings → Secrets and variables → Actions)

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | `base64 -w0 ~/keystores/reader-documents/upload-keystore.jks` output |
| `ANDROID_KEYSTORE_PASSWORD` | the password saved in your password manager |
| `ANDROID_KEY_ALIAS` | `upload` |
| `ANDROID_KEY_PASSWORD` | same as `ANDROID_KEYSTORE_PASSWORD` (keystore and key password were generated identical) |
| `PLAY_SERVICE_ACCOUNT_JSON` | full contents of the service account JSON key from step 5 |

## CI/CD

`.github/workflows/release.yml` (`Release (Android)`) builds and uploads
after successful push CI on `main` when Android build inputs changed.
It releases the checked commit to the `alpha` closed testing track.
To publish to production, run `Release (Android)` manually from `main`
with `track=production`. After the AAB is built, the `publish` job waits
for approval from the required reviewer in the GitHub `production`
environment. The service account also needs production release permission
for MDocuments in Play Console. Testing tracks use the `play-testing`
environment without an approval gate.

Documentation and store metadata changes use a lightweight `check`.
Other changes run static checks, Flutter tests, and Rust tests in
parallel. Tests, workflow files, and desktop or iOS files can require
full CI without changing the Android bundle. The path rules live in
[`classify-changes.sh`](.github/scripts/classify-changes.sh).

For an eligible release, the packaging workflow validates inputs and
secrets in `prepare`, signs and stores the AAB in `build`, then verifies
the downloaded artifact before `publish` uploads it to Play.

Run the workflow manually from the Actions tab to build an artifact
(`track=none`) or choose a Play track and release status. Manual Play
uploads require full successful CI for the selected commit on `main`.
Run CI manually if the automatic run took the lightweight path.
Both entry points build and verify a signed AAB and keep it as a 30-day
artifact.

Play uploads use the version name from `pubspec.yaml` and set
`versionCode` to the release workflow run number plus 5. Run 3 uploaded
build 8, so this continues from the highest code already in Play. Every
new workflow run has a new number. A rerun keeps its original number,
so start a new run if Google Play already accepted that build number.
Build-only runs use the version in `pubspec.yaml`. Release builds display
only the version name in the app; debug builds also show the build number.
