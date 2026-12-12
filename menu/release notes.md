## Fixes

- The `Send to <agent>` row no longer passes the query as a command-line argument. It opens the agent and pastes the query into its prompt input instead, so private text stays out of process arguments. The query replaces your clipboard so it can be pasted.
- Selecting that row opens the agent in the same unattended mode as Omarchy's agent keybinding, which disables the agent's tool-approval prompts.
