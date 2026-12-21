# Folio 0.4.0 measurements

Apple M1 MacBook Air, 16 GB, macOS 27.3 (26C62), built-in display. Optimized arm64 build. Sample PDF [Deep Residual Learning for Image Recognition](https://arxiv.org/abs/1512.03385), 12 pages, 819,383 bytes, SHA-256 `1e0651b6810ecba34a3dbc5b5b0209226f889004607c1f203540a48d64e5a93a`.

| What was measured | Result |
| --- | --- |
| Release ZIP | 915,153 bytes (894 KiB rounded) |
| Uncompressed app files | 2,239,337 bytes (2.14 MiB rounded) |
| Launch request to captured first page | 0.82 s median, 6 fresh processes |
| CLI quote verification, including process startup and exit | 98.1 ms median, 7 fresh processes |

## Package size

These sizes measure the release archive and the sum of its uncompressed file sizes. Neither measures RAM use. To verify the [release](https://github.com/ChrisZhangWG/Folio/releases/tag/v0.4.0), run these commands in the download folder on macOS.

```sh
stat -f %z Folio-0.4.0-arm64.zip
unzip -l Folio-0.4.0-arm64.zip
```

## First page

Two sets of three runs, in seconds, using the same release binary. The second set used the standalone test script below after removal of unused comparison code.

- 0.96356, 0.75568, 0.80612
- 0.85661, 0.76782, 0.82892

Each run launches a new background instance with an empty reading record. The clock starts before the workspace open request and stops after an ink threshold is met in a window-only screenshot. All six captures were visually checked for the title, abstract and figure. This includes screenshot overhead and gives an upper bound on when the page became visible. Filesystem caches were left intact. The result depends on load, hardware and document complexity.

## Quote verification

93.6, 100.9, 98.1, 94.8, 89.9, 110.4, 104.3 ms. The script times a local CLI subprocess opening the PDF, matching a known sentence on page 1 and returning a JSON result. No model or network latency is included. The PDF had already been read for the MCP tests.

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
