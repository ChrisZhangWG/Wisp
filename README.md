<p align="center"><img src="docs/images/icon.png" width="94" alt="Folio app icon"></p>
<h1 align="center">Folio</h1>
<p align="center">A lightweight PDF reader for Mac. Ask a question and jump straight to the evidence.</p>
<p align="center"><a href="https://github.com/ChrisZhangWG/Folio/releases/latest">Download for Apple silicon</a> · <a href="#ask-across-pages">AI chat</a> · <a href="#connect-deepseek">Connect your key</a> · <a href="#build-from-source">Build from source</a></p>

![Two selections with separate comments in Folio](docs/images/comments.jpg)

## A small reader for long papers

The v0.3.1 download is about 0.83 MiB. The app uses Swift, AppKit, SwiftUI and PDFKit. It needs no browser runtime or local language model. Reading, search and markup work offline without an account.

Open a paper, pinch to zoom, or Option-drag to select one column. Highlight a passage in one of four colors. Put a note directly on the page. The toolbar stays out of the text, and the app remembers where you stopped.

![Folio with the chat panel closed](docs/images/reading.jpg)

## Ask across pages

Suppose the abstract reports 3.57% and a later section reports 4.49%. Can you actually compare them?

1. Select the first result and click **Ask**. Add a comment like “Which models were tested?”
2. Select the second passage and click **Add selection with comment**. You can also attach PDFs with **+** or drag files into the composer.
3. Type one question about both passages. Review the outgoing text, then send.
4. Follow up in the same conversation. Click a verified quote to locate the passage. Press ⌘[ to return within the document.

| Read the answer | Follow up |
| --- | --- |
| ![Answer with three checked passages](docs/images/answer.jpg) | ![Follow-up about comparing the two results](docs/images/followup.jpg) |

Folio checks proposed quotes against the supplied PDF text and page. A match tells you those words exist. You decide whether they support the claim. Ambiguous or missing matches do not get a jump link.

![An orange highlight shows the supporting sentence on page two](docs/images/verify.jpg)

The screenshots use an original reading guide based on [He et al.](https://arxiv.org/abs/1512.03385). A local test server supplied the illustrated replies. The distributed app has no simulated answer mode. Live DeepSeek responses have not been independently tested for this release.

## Connect DeepSeek

Open **Ask → Settings** and enter your own [DeepSeek API key](https://platform.deepseek.com/). Choose **Save to Keychain**. No key is bundled. API usage can incur charges.

<img src="docs/images/settings.jpg" alt="DeepSeek settings with an empty API key field" width="720">

- Reading a PDF does not send it anywhere. Chat sends reviewed text to DeepSeek, including comments and the text of any attached files. Full PDF attachments include all extractable pages. Images and PDF binaries are not sent.
- Chat keeps up to 12 completed turns in the request context, including their attachments. Turn off **Include Recent History** under **+** for a standalone question. Closing a tab clears its conversation.
- Notes and reading positions stay in local, unencrypted JSON files under `~/Library/Application Support/Folio/Books/`. The original PDF is untouched. Records are tied to its path.
- Very large requests require a smaller selection. Scans without a text layer need OCR first.

## Keyboard shortcuts

| Action | Shortcut | Action | Shortcut |
| --- | --- | --- | --- |
| Open | ⌘O | Find | ⌘F |
| Highlight | ⌘K | Add text | ⌘T |
| Ask | ⌘J | Back | ⌘[ |
| Notes | ⌘M | Fonts | ⌘, |

## Build from source

The downloadable build targets Apple silicon and macOS 14 or later. It is ad hoc signed and not notarized. macOS may block a downloaded copy. To build locally, install Xcode Command Line Tools and run the following.

```sh
git clone https://github.com/ChrisZhangWG/Folio.git
cd Folio
./build.sh
codesign --verify --strict Folio.app
open Folio.app
```

To check quote matching, streaming response parsing and older note formats, run the local checks.

```sh
swiftc -whole-module-optimization Sources/Evidence.swift Tests/Verify.swift -o .build-check
./.build-check
```

[Report an issue](https://github.com/ChrisZhangWG/Folio/issues) with the macOS version and steps to reproduce. Please remove API keys and private document content first.

### Rebuild the app icon

The icon is based on the SVG masters in `Assets`. To regenerate `Assets/Folio.icns` on macOS, run the following from the repository root.

```sh
mkdir -p /tmp/Folio.iconset
swift Assets/Icon.swift Assets /tmp/Folio.iconset
iconutil -c icns /tmp/Folio.iconset -o Assets/Folio.icns
```

The 16 and 32 pixel images use the simplified small-size master. Larger images use the full icon.
