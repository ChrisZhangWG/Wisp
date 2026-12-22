# Wisp measurements

## Public release 0.4.1

Apple M1 MacBook Air, 16 GB, macOS 27.3 (26C62), Optimized arm64 build. Sample PDF [Deep Residual Learning for Image Recognition](https://arxiv.org/abs/1512.03385), 12 pages, 819,383 bytes, SHA-256 `1e0651b6810ecba34a3dbc5b5b0209226f889004607c1f203540a48d64e5a93a`.

| What was measured | Result |
| --- | --- |
| Release ZIP | 561,262 bytes (548 KiB rounded) |
| Uncompressed app files | 1,902,573 bytes (1.81 MiB rounded) |
| Launch request to captured first page | 2.37 s median, 6 fresh processes |
| CLI quote verification, including process startup and exit | 162.6 ms median, 7 fresh processes |

## Package size

These sizes measure the release archive and the sum of its uncompressed file sizes. Neither measures RAM use. To verify the [release](https://github.com/ChrisZhangWG/Wisp/releases/tag/v0.4.1), run these commands in the download folder on macOS.

```sh
stat -f %z Wisp-0.4.1-arm64.zip
unzip -l Wisp-0.4.1-arm64.zip
```

## First page

Six runs in seconds, in order, using the release binary.

- 2.64389, 1.64909, 1.48498, 2.09867, 3.15356, 4.96711

The first capture already showed page content in each run. The last capture caught a window animation. All six runs are included. The previous [0.4.0 measurements](https://github.com/ChrisZhangWG/Wisp/blob/36c3c45/docs/benchmarks.md) recorded 0.82 s. These separate sessions did not control machine load or capture overhead, so the difference cannot be attributed to the app alone.

Each run launches a new background instance with an empty reading record. The clock starts before the workspace open request and stops after an ink threshold is met in a window-only screenshot. All six captures were visually checked for the title, abstract and figure. This includes screenshot overhead and gives an upper bound on when the page became visible. Filesystem caches were left intact. The result depends on load, hardware and document complexity.

## Quote verification

110.7, 171.1, 162.6, 137.0, 168.8, 213.4, 134.2 ms. The script times a local CLI subprocess opening the PDF, matching a known sentence on page 1 and returning a JSON result. No model or network latency is included. The PDF had already been read for the MCP tests.

## Reproduce

Run from the repository root with the app built. Use the public sample only. The optional window test requires macOS screen recording access and saves captures in Results. Inspect each capture before using the timings.

```sh
mkdir -p Results
curl -fLsS https://arxiv.org/pdf/1512.03385 -o Results/ResNet.pdf
shasum -a 256 Results/ResNet.pdf
python3 Tests/agent.py Results/ResNet.pdf
swiftc Tests/FirstPage.swift -o Results/first
for i in 1 2 3 4 5 6; do Results/first Results/ResNet.pdf; sleep 1; done
```

No comparison with Preview or another reader was made for this release.

## Scrolling memory

The experimental Wisp 0.5.5 build 14 used less memory than macOS Preview 11.0 (1147.3.4) on both papers. The 548 KiB download is a different version, Wisp 0.4.1.

| Paper | Wisp mean RSS | Preview mean RSS | Reduction |
| --- | ---: | ---: | ---: |
| [Segment Anything](https://arxiv.org/abs/2304.02643) · 30 pages | 195.1 MiB | 371.5 MiB | 47.5% |
| [Deep Residual Learning](https://arxiv.org/abs/1512.03385) · 12 pages | 152.9 MiB | 195.6 MiB | 21.8% |

Each value is the mean of 120 resident memory samples during four seconds of scrolling. RSS includes shared memory. The reduction is one minus the Wisp mean divided by the Preview mean, calculated before rounding. [Download the four sample series in KiB](scrolling-memory.csv).

Both apps ran on the same 16 GB M1 MacBook Air with macOS 27.3 (26C62). Each opened a fresh copy of the same PDF on the built-in Retina display with thumbnails visible, a 910 × 680 pt scroll area and a 1,334 px paper width. Accessibility controls moved the scrollbar from the top to 55%. Start and end screenshots confirmed the page size and location.

Each app ran once per paper in separate sessions, with Preview measured first. Cache state and background activity may differ. These results describe only the tested documents and builds. During scrolling, Wisp used 2.2% more CPU time on Segment Anything and 14.6% more on Deep Residual Learning.
