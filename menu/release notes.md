## Fixes

- The `Send to <agent>` row now pastes only into the window that launch opened, identified by the process it started instead of by the agent's shared window app-id. It also pastes only while the clipboard still holds the query. If either check fails, nothing is pasted and the query stays on the clipboard. The query still never appears in process arguments.
