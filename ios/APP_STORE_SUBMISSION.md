# Readable iPhone release

## Product scope

Version 1.0 is a free, on-device reading app. It imports text-based PDFs and text files, presents one passage at a time, saves highlights, bookmarks and notes, and reads aloud with the iPhone voice. It has no account, sync, purchases, ads or online voices in the Release build. The natural voice experiment remains available only in Debug builds.

## App Store listing draft

- **Name:** Readable
- **Subtitle:** Read, save, remember
- **Primary category:** Books
- **Price:** Free
- **Bundle ID:** `com.mariangasinu.readable`
- **Version:** 1.0 (1)
- **Support URL:** https://readable.mariangasinu.com/support/
- **Privacy policy URL:** https://readable.mariangasinu.com/privacy/
- **Keywords:** reading,books,pdf,highlights,notes,bookmarks,offline,text,reader

### Description

Readable helps you focus on one passage at a time and keep the ideas you want to remember.

Add a text-based PDF or a text file from your iPhone, or paste text to start reading. Adjust the type size, font, spacing and background to make each passage comfortable. Highlight a phrase, leave a note, like a passage or save your place with a bookmark. When you want to listen, your iPhone can read passages aloud offline.

Your books, progress and saved items stay on your iPhone. No account is needed.

Readable supports PDF, plain text, RTF, HTML and Markdown files. Scanned PDFs need text recognition before their words can be read.

## Verified locally

- Debug simulator build passed and launched on an iPhone 17 simulator.
- Release iPhone build passed with code signing disabled.
- App icon is an opaque 1024 × 1024 PNG.
- `Info.plist` and Xcode project parse successfully.
- The Release build exposes only the offline iPhone voice.

## Still required before submission

- Xcode is configured for the Marian Gasinu team (`YYRZVH329N`). A signed Debug build was installed and launched on an iPhone 17 Pro as a separate `Readable Preview` app (`com.mariangasinu.readable.preview`). The existing `Readable` install uses team `8932C4YG2G`, so iOS will not replace it with a build signed by this team. Create and validate a signed Release archive before submission.
- Publish and verify the local `/privacy/` and `/support/` pages. The current live privacy URL returns 404.
- Create or verify the App Store Connect app record for the bundle ID.
- Capture real iPhone screenshots with original or licensed sample text. The supplied *Play Like a Man, Win Like a Woman* file is copyrighted; the Figma examples should not become public App Store screenshots without rights clearance.
- Complete App Store Connect age rating, privacy answers, availability and review details.
- Test a signed build on a physical iPhone: import a text PDF and a text file, save and reopen a note, resume reading, and check offline/background listening.

Apple's current [screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications) require at least one iPhone screenshot for a Dynamic Island medium display. The app targets iPhone only.
