# Use Folio with an agent

Folio has a command line interface (CLI) and a Model Context Protocol (MCP) server. Both ship inside the same Mac executable. Neither needs a DeepSeek key, Node, Python or a background service.

## Try it locally

From the directory containing Folio.app, set PDF to a local copy of the [ResNet paper](https://arxiv.org/abs/1512.03385).

```sh
F="$PWD/Folio.app/Contents/MacOS/Folio"
PDF="$PWD/ResNet.pdf"
"$F" --cli "$PDF" get_document
"$F" --cli "$PDF" search '{"query":"residual"}'
"$F" --cli "$PDF" underline '{"page":1,"quote":"Deeper neural networks are more difficult to train.","color":"blue"}'
"$F" --cli "$PDF" list_pending
open -a "$PWD/Folio.app" "$PDF"
```

In Folio choose Markup → Review Agent Markup… or open Notes. Click a quote to inspect its location. Remove unwanted suggestions with ×, then choose Apply All. Press ⌘Z to undo the batch. Refresh the panel if your agent adds more suggestions.

## Connect Codex

With the same F and PDF variables, register the server only for a file you want to share with Codex. This changes your Codex configuration. Remove the entry with `codex mcp remove folio` when finished.

```sh
codex mcp add folio -- "$F" --mcp "$PDF"
```

For another stdio client, use the absolute executable path as the command and `["--mcp", "/absolute/path/to/paper.pdf"]` as arguments. The file is fixed at startup. Restart the server after changing it. No port is opened.

Try asking your agent to “Find the sentence on page 1 about training deeper networks. Verify the quote and propose a blue underline. Leave it for me to review.”

## Tool reference

| Tool | Parameters and behavior |
| --- | --- |
| get_document | File name and page count |
| get_page | page, starting at 1. Returns extracted text |
| search | query. First case-insensitive excerpt on up to 50 matching pages |
| verify_quote | page, quote. Returns the matched text and UTF-16 offset |
| get_annotations | Saved local Folio marks and text boxes, with zero-based page indices |
| highlight, underline | page, quote, optional note and color (yellow, green, blue or pink) |
| add_text | page, quote, note. Places movable text below the quote after approval |
| list_pending | Review the local queue for the file |
| undo_pending | Withdraw the last pending suggestion |

The quote must occur once on the page after whitespace and line-break hyphen normalization. Use at least six non-space UTF-16 units. A match confirms location only. There is a limit of 50 pending changes per file. Text boxes may need to be moved on dense pages.

## Privacy and limits

An authorized client can read the specified PDF's entire text and local annotations for that path. Your client may send results to its own provider. Use a trusted client and a document you can share. Folio's chat review step is separate from agent access. No tool accepts a path, reads Keychain or changes the original PDF. Suggestions persist locally alongside notes until applied or discarded. The server cannot see live selections or navigate a running window. The user opens the review in Folio. Use the same file path in both.

The release tests exercise the stdio protocol directly. No hosted agent account is required for these checks.
