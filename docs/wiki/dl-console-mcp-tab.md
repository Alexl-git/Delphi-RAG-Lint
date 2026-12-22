# dl-console MCP tools tab

The **MCP tools** tab of the [[dl-console]] window talks to the engine's MCP server by hand: you see the tools an AI
assistant would see, fill in a form for one, call it and read the raw answer. No AI is involved; it is the quickest
way to check what a tool returns for your project.

## Use it

1. Open a project in the window (the **Database** box names the index the server will serve).
2. Open the **MCP tools** tab and press **Start server**. The console spawns `drag-lint.exe serve --db <database>`, asks it for its tools
   and lists them (the state line says `<n> tools`). **Start server** is then off and **Stop server** is on.
3. Pick a tool. The form of its parameters appears (from the tool's input schema).
4. **Call tool** sends the call. The answer appears in the box under the form and the state line says `call done`. A failed call
   shows its error text in the box and in the state line (`failed: ...`), not in a dialog.
5. **Stop server** ends the server: the list empties and **Call tool** goes off. Closing the window or the tab also stops it.

Only one call runs at a time; the buttons are off while it does, and the window stays usable.

## Limits

- A running server keeps the database it started with; pick another database, then Stop and Start again.
- **Start server** stays off while no engine (`drag-lint.exe`) is found; see Start it in [[dl-console]].

## For GUI tests

With `--test-names` every control has a name a driver finds by (`btnMcpStart`, `btnMcpCall`, `btnMcpStop`, `lblMcpState`,
`lstMcpTools`, `memMcpResult`). The fields of the tool form are named `mcp--<parameter>`; the fields of a command on the
Commands tab are `prm--<flag>`, so both forms can be on screen and each field is found by its own name.

Tests: `tests\dltester\areas\v220r20gui\DLT.V220r20gui.McpTab.pas` (launches the console and reads the controls).
