<p align="center"><img src="docs/images/icon.png" width="72" alt=""></p>
<h1 align="center">Wisp</h1>
<p align="center">A lightweight PDF reader for people and their AI agents.</p>

![Wisp for Mac, a 548 KiB download. Design by subtraction with Highlight, Underline, Add Text and one AI sidebar showing a local test reply matched to two quotes on page 7.](docs/images/Wisp-X-subtraction.png)

## Lightweight

[Download Wisp 0.4.1](https://github.com/ChrisZhangWG/Wisp/releases/download/v0.4.1/Wisp-0.4.1-arm64.zip) · 548 KiB · Apple silicon · macOS 14+ · [Build from source](docs/guide.md#build-from-source)

In two scrolling tests, the experimental 0.5.5 build used [up to 47.5% less memory than macOS Preview](docs/benchmarks.md#scrolling-memory). The public 0.4.1 download was not tested against Preview.

<details>
<summary>Wisp 0.4.1 size and launch time</summary>

| Download | Unpacked app files | Launch to first page capture |
| :---: | :---: | :---: |
| **548 KiB** | **1.81 MiB** | **2.37 s** |

Wisp uses the PDF engine built into macOS. Read and annotate offline, with no account, browser runtime or background service.

*First page captured on a 12-page PDF. Median of six launches on an M1 MacBook Air. [Measurements and method](docs/benchmarks.md)*

</details>

## Design by subtraction

Three annotation tools. One AI sidebar.

Highlight a finding (⌘K), underline a caveat (⌘U) or add text in the margin (⌘T). Wisp saves your marks separately and leaves the PDF untouched.

![A question above three charts, a highlighted finding in the caption and a blue underline in the left column](docs/images/three-tools.jpg)

For reading, you get tabs, a table of contents, search, page navigation, zoom and automatic position restore. Revisit marks in Notes. Use Copy Citation to include the page number with a quote.

### Left sidebar · 0.5.2 development preview

Browse thumbnails, jump to a section or bookmark a page. Toggle navigation and chat independently. The sidebar shown here is not included in the 0.4.1 download.

![The left sidebar shows pages 6–8 with page 7 selected and bookmarked beside the full-size charts](docs/images/navigation-preview.jpg)

### Ask AI. Check the quote.

> Does 400× mean 400× as many masks per image?

The paper reports 400× as many masks in total, but only 36× as many per image. Click a quote to see the sentence highlighted on the page. Press ⌘[ to return.

![Wisp shows two matched quotes beside the charts on page 7 and highlights the per-image figure in the paper](docs/images/check-the-quote.jpg)

[Connect your own DeepSeek key](docs/guide.md#connect-deepseek). Select passages, add comments and review the text before sending. Ask follow-ups in the same chat.

*This example uses a local test reply. Wisp matched both quotes to page 7 of a published paper.*

[User guide](docs/guide.md) · [CLI and MCP](docs/agents.md) · [Release notes](https://github.com/ChrisZhangWG/Wisp/releases/latest) · [Report an issue](https://github.com/ChrisZhangWG/Wisp/issues)
