<p align="center">
  <img src="metadata/icon_512.png" width="96" height="96" alt="MDocuments app icon">
</p>

<h1 align="center">MDocuments</h1>

<p align="center">Read and organize <strong>PDF, DjVu, DOCX, and Markdown</strong> files on your device.</p>

<p align="center">
  <a href="#features">Features</a> ·
  <a href="#development">Development</a> ·
  <a href="DEPLOY.md">Android releases</a> ·
  <a href="https://freyzan2006.github.io/mdocuments/privacy-policy.html">Privacy</a>
</p>

<p align="center">
  <a href="metadata/screenshots/phone/02_documents.png"><img src="metadata/screenshots/phone/02_documents.png" width="29%" alt="Documents tab with PDF, DjVu, and DOCX previews"></a>
  &nbsp;
  <a href="metadata/screenshots/phone/05_selection.png"><img src="metadata/screenshots/phone/05_selection.png" width="29%" alt="Reader showing text selection and color highlights"></a>
  &nbsp;
  <a href="metadata/screenshots/phone/06_library.png"><img src="metadata/screenshots/phone/06_library.png" width="29%" alt="Library search results from the Internet Archive"></a>
</p>

## Features

- **Read and annotate.** Bookmark pages, search supported text, and add highlights and notes.
- **Read Markdown.** Open `.md` and `.markdown` files with formatted text and resume from your saved scroll position.
- **Organize your files.** Import documents, group them with tags, and resume where you left off.
- **Discover books and papers.** Search and download openly available titles from the Internet Archive and arXiv.
- **Reading preferences.** Choose a light or dark theme, use a warm reading filter, and switch between English, Russian, and Uzbek.

## Development

Use Flutter 3.47.5 and [rustup](https://rustup.rs/). Android builds also require JDK 17, the Android SDK, and the NDK.

```sh
dart tool/merge_arb.dart
flutter pub get
make dev-android  # Or make dev-linux on a configured Linux desktop
```

Run `make check` for formatting, localization, analysis, and Flutter and Rust tests. Run `make hooks-install` to enable the repository's Git hooks.

Documentation-only pull requests use a lightweight GitHub check.

<details>
<summary>Rendering and test fixtures</summary>

DOCX files are converted on-device by `docx_creator` and displayed as cached PDFs with `pdfrx`. Complex layouts may differ from Word. [Bundled substitute fonts](assets/docx_fonts) are used when appropriate.

[djvu-rs](https://github.com/matyushkin/djvu-rs) decodes DjVu pages in background isolates. Rebuild after changing [`rust/`](rust/) or [`hook/`](hook/). If a stale native asset prevents startup, run `flutter clean` and rebuild.

```sh
dart run tool/generate_docx_fixtures.dart
(cd rust && cargo run --example make_test_fixture -- ../test/fixtures/djvu/sample.djvu)
```

</details>

## License

Source-available under the [PolyForm Noncommercial License 1.0.0](LICENSE). Commercial use requires permission from the copyright holder.
