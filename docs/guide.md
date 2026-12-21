# Wisp for Mac

## Read on your Mac

Wisp uses Swift, AppKit, SwiftUI and PDFKit. Read, search and mark up papers offline. No account, browser runtime or background service is required.

Pinch to zoom. Option-drag to select one column. Three tools sit above the page — Highlight, Underline and Add Text. Select a sentence first, or choose a tool and mark multiple passages. Esc returns to reading. Drag a text note to move it. Your PDF stays untouched.

## Ask across pages

Select a claim and click Ask. Add a comment to explain what you want to check. Select another passage and choose Add selection with comment. To include a whole PDF, use + or drag the file into the composer. Review the text before sending.

Click a matched quote to see the source. Press ⌘[ to return within the document. Wisp checks whether the text appears on the stated page. A match alone cannot establish that the evidence supports the answer. Ambiguous matches have no jump link.

The [README](../README.md) shows pages 12 and 7 of a published research paper. A local test server supplied the example answer. Wisp matched both quotes to the text on page 7. The distributed app has no simulated answer mode. Live DeepSeek responses have not been independently tested for this release.

## Connect DeepSeek

Open **Ask → Settings** and enter your own [DeepSeek API key](https://platform.deepseek.com/). Choose **Save to Keychain**. No key is bundled. API usage can incur charges.

- Reading a PDF does not send it anywhere. Chat sends reviewed text to DeepSeek, including comments and the text of any attached files. Full PDF attachments include all extractable pages. Images and PDF binaries are not sent.
- Chat keeps up to 12 completed turns in the request context, including their attachments. Turn off **Include Recent History** under **+** for a standalone question. Closing a tab clears its conversation.
- Notes and reading positions stay in local, unencrypted JSON files under `~/Library/Application Support/Folio/Books/`. The original directory name is retained for compatibility. The original PDF is untouched. Records are tied to its path.
- Very large requests require a smaller selection. Scans without a text layer need OCR first.

## Keyboard shortcuts

| Action | Shortcut | Action | Shortcut |
| --- | --- | --- | --- |
| Open | ⌘O | Find | ⌘F |
| Underline | ⌘U | Undo / Redo | ⌘Z / ⇧⌘Z |
| Highlight | ⌘K | Add text | ⌘T |
| Ask | ⌘J | Back | ⌘[ |
| Notes | ⌘M | Fonts | ⌘, |

## Build from source

The downloadable build targets Apple silicon and macOS 14 or later. It is ad hoc signed and not notarized. macOS may block a downloaded copy. To build locally, install Xcode Command Line Tools and run the following.

```sh
git clone https://github.com/ChrisZhangWG/Wisp.git
cd Wisp
./build.sh
codesign --verify --strict Wisp.app
open Wisp.app
```

To check quote matching, streaming response parsing and older note formats, run the local checks.

```sh
swiftc -whole-module-optimization Sources/Evidence.swift Tests/Verify.swift -o .build-check
./.build-check
```

[Report an issue](https://github.com/ChrisZhangWG/Wisp/issues) with the macOS version and steps to reproduce. Please remove API keys and private document content first.

### Rebuild the app icon

The prebuilt icon ships in the repo. Only designers regenerating it need Node.js and the SVG renderer. From the repository root on macOS, run the following.

```sh
temp=$(mktemp -d)
npm install --prefix "$temp" @resvg/resvg-js@2.6.2
NODE_PATH="$temp/node_modules" node Assets/Icon.cjs Assets/wisp-icon.svg "$temp/Wisp.iconset"
iconutil -c icns "$temp/Wisp.iconset" -o Assets/Wisp.icns
```

All sizes use the same 10W vector artwork.
