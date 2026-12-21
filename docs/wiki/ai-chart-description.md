# ai-chart-description

An **opt-in, labelled, AI-written paragraph** beside a chart: "what this picture says",
written by a language model from the chart's facts only. Nothing about the analysis
changes: the index, the resolver, lint, `ask` answers and exit codes are byte for byte
the same whether this layer is on or off.

## What the model sees, and what it never sees

Every `ask` bundle holds `facts.json` (schema `dl-chart-facts/2`): qualified names, units,
relative file paths, line numbers, zones (project-relative folders), a per-node certainty
(`resolved` or `by-name`), edge kinds, the call-site line of each calls edge, counts. The model gets the fixed prompt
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

$maxFactsBytes is the byte cap of the facts packet (default 131072 = 128 KiB since 2.2; was 64 KiB). Over it, or over 300 nodes, the nearest rows are kept and the packet's notes line says how many went. A model only describes a `dl-chart-facts/2` packet; any other schema id is rejected.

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
node name is cited, 120 words at most. A rejected answer writes nothing (exit 1).

## Where the text goes, and its label

`description.ai.md` in the bundle, a grey **AI-written** box under the chart in
`index.html` (citations become `File.pas:line`), and `aiDescription` in `meta.json`. Every
one carries: *AI-written description -- model via host, date, facts sha, prompt
dl-describe-prompt/1. Not verified by drag-lint; the chart is the fact.* `compare` never
reads the description.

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
