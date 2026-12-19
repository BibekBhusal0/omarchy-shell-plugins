## Fixes

- The `Send to <agent>` row now writes the query to the clipboard only right before pasting it into the agent window, and holds the clipboard itself so another copy cannot replace it while the agent starts. If another app takes the clipboard first, nothing is pasted, so unrelated clipboard text never reaches the agent. The query still never appears in process arguments and stays out of clipboard history.
