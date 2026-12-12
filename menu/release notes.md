## Fixes

- The `Send to <agent>` row now pastes the query into the agent window it opens, and only when that window is unambiguous. If a second agent window appears while it starts, nothing is pasted and the query stays on the clipboard, so the text can never land in another agent session. The query still never appears in process arguments.
