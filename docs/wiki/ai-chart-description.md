# ai-chart-description

An **opt-in, labelled, AI-written paragraph** beside a chart: "what this picture says",
written by a language model from the chart's facts only. Nothing about the analysis
changes: the index, the resolver, lint, `ask` answers and exit codes are byte for byte
the same whether this layer is on or off.

## What the model sees, and what it never sees

Every `ask` bundle holds `facts.json` (schema `dl-chart-facts/2`): qualified names, units,
relative file paths, line numbers, zones (project-relative folders), a per-node certainty
(`resolved` or `by-name`), edge kinds, the call-site line of each calls edge, counts; for [field-journey](ask-field-journey) also
the events of the column with their side and the names they call. The model gets the fixed prompt
(`dl-describe-prompt/1`), the question name and that packet. **Never** sent: source text,
comments, SQL, DFM values, string constants, absolute paths, the index, user or machine
names. `--describe-dry-run` prints the exact request and destination and sends nothing.
A privacy guard refuses to send a request that carries an absolute path or a user or
machine name.

## Turning it on

Off by default. In `%APPDATA%\drag-lint\settings.json`:

```json
"aiDescribe": {
  "enabled": true,
  "endpoint": "http://localhost:11434/v1",
  "model": "<the model your endpoint serves>",
  "allowRemote": false,
  "sendPaths": "relative",
  "maxTokens": 400,
  "timeoutSec": 120,
  "maxFactsBytes": 131072
}
```

`maxFactsBytes` is the byte cap of the facts packet (default 131072 = 128 KiB since 2.2; was 64 KiB). Over it, or over 300 nodes, the nearest rows are kept and the packet's notes line says how many went. A model only describes a `dl-chart-facts/2` packet; any other schema id is rejected. A malformed settings.json is never silent: `ask` prints one warning line (`warning: settings.json is malformed, the aiDescribe settings are ignored (defaults used): <why>`) and uses the defaults; `describe` and `--describe` stop with exit 2. The file is parsed once per process.

One transport: an OpenAI-compatible endpoint (Ollama by default; also LM Studio,
llama.cpp, vLLM, OpenAI, OpenRouter). A non-local endpoint is refused unless
`allowRemote` is true. `DRAGLINT_AI_DESCRIBE=0` disables the layer whatever the settings say.

## Using it

```
drag-lint ask who-calls --target A.Leaf --project P.dproj --describe
drag-lint ask who-calls --target A.Leaf --project P.dproj --describe-dry-run
drag-lint describe --bundle <bundle folder> [--dry-run]
```

Off, `--describe` exits 2 naming the setting and writes nothing. The answer is validated:
every cited id (`[n3]`, `[n3,n7]`) exists in the facts, every sentence with a number or a
node name is cited, 120 words at most. With an event list in the facts, an event name counts as a
name, and an event the facts do not hold (`OnExit`) rejects the answer. A rejected answer writes nothing (exit 1).

## Where the text goes, and its label

`description.ai.md` in the bundle, a grey **AI-written** box under the chart in
`index.html` (citations become `File.pas:line`), and `aiDescription` in `meta.json`. Every
one carries: *AI-written description -- model via host, date, facts sha, prompt
dl-describe-prompt/1. Not verified by drag-lint; the chart is the fact.* `compare` never
reads the description.

## In a DocInsight block (`--describe-in-remarks`)

Not done by default. To copy a described chart's text into the doc comment of the symbol the
chart is about:

```
drag-lint document --qname uMain.TFoo.Bar --describe-in-remarks <bundle folder> [--apply] [--no-backup] [--db PATH]
```

It writes (or, on a later run, replaces) one element, above the block's `<remarks>`:

```
/// <ai-description>
/// AI-written (llama3, 2026-12-21, facts 0123456789ab): uMain.TFoo.Bar calls uMain.TFoo.Baz [n1].
/// </ai-description>
```

One labelled line per sentence: model, date and the facts hash of the bundle's own label.
The lines carry no `drag-lint:auto` marker and sit outside the managed facts block, so
autodoc treats them as hand text: `document --apply` never rewrites or removes them (the
facts block still refreshes), `document --strip` leaves them, and the doc-drift check does
not report them. The cost of that: a hand edit of an AI line is kept too, under the AI label.
No model is called here -- the text is the bundle's validated `description.ai.md`. Refused
(exit 2) when the layer is off, the bundle has no description or its `facts.json` changed
since, the bundle is about another symbol, or with `--unit` / `--project`; exit 1 when the
declaration has no DocInsight block yet (run `document --qname <name> --apply` first).
Without `--apply` it prints the edit and writes nothing.

## In the IDE

* **the AI description page (Tools > Options, Third Party, drag-lint)**: the switch (off by default), endpoint (default local
  Ollama), model, allow remote, send paths, max tokens and timeout -- the `aiDescribe` section of
  `%APPDATA%\drag-lint\settings.json`. **Set key...** pipes the key you type to `drag-lint ai-credential set` on stdin
  (never on a command line); **Clear key** removes it; the page shows whether a key is stored. **Show what would be sent**
  runs `describe --dry-run` on the latest chart and shows the exact request; nothing is sent. The page says it is
  disabled by policy when `DRAGLINT_AI_DESCRIBE=0`.
* **drag-lint > Reports**: the report text window has **Describe (AI)...**, shown only when the page is enabled and the
  answer has a chart. The result appears under the facts with its AI-written label; **Copy** copies the facts and
  **Copy AI text** copies the description, separately.
* The plugin makes no HTTP call and no Credential Manager call: both are the engine's.
## The key

The one credential store of every drag-lint AI feature is **Windows Credential Manager**
(target `drag-lint/ai/<integration>/<host>`):

```
drag-lint ai-credential set --integration describe --endpoint https://api.example.com/v1
drag-lint ai-credential status --integration describe --endpoint https://api.example.com/v1
drag-lint ai-credential clear --integration describe --endpoint https://api.example.com/v1
```

`set` reads the key from a prompt (no echo) or stdin, never from the command line. The
environment variable `DRAGLINT_AI_KEY` is the less secure headless / CI fallback. The key
is never written to settings, logs, bundles or dry-run output. A local endpoint needs none.
