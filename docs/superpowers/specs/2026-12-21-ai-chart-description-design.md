# AI-written chart descriptions -- design (AIDESIGN, 2.1 design, 2.2 code)

Status: DRAFT for owner review. No code in 2.1. Lane AIDESIGN, branch `lane/v210-aidesign`.
Owner decision (FEATURE-QUEUE-210.md): "AI text on charts: BOTH MCP sampling and
OpenAI-compatible endpoint, opt-in, labelled AI-written; DESIGN in 2.1, code 2.2. The 'No LLM
calls' coding rule becomes 'never in the analysis; only an opt-in description layer' (amend at
design approval)."

## 1. What this is, and what it is not

A chart (`drag-lint ask <question>`) is facts: every row has a file and a line, drawn from the
index. This feature adds ONE optional paragraph of prose next to a chart ("what this picture
says"), written by a language model from those facts only.

* The analysis never uses a model. Index, resolver, lint, charts, `ask` answers, exit codes:
  unchanged, byte for byte, whether the feature is on or off.
* The model sees a **facts packet** built from the chart, never source code.
* The text is always labelled AI-written, stored beside the chart, never inside the facts,
  never written into a source file by drag-lint.
* Off by default. Nothing leaves the machine until the user turns it on AND names a provider.

## 2. What was verified, and how (2026-12-20)

| Claim | How verified |
|---|---|
| Sampling is **deprecated** as of MCP protocol revision `2026-07-28` (SEP-2577); stays in the spec at least 12 months; "New implementations SHOULD NOT adopt it; existing implementations SHOULD migrate to integrating directly with LLM provider APIs." | WebFetch of https://modelcontextprotocol.io/specification/latest/client/sampling (banner at the top) and the SEP-2577 page (reason: "few clients support sampling", low adoption). |
| In `2026-07-28` the request is no longer a server-to-client JSON-RPC call: the server returns an `InputRequiredResult` whose `inputRequests` holds `sampling/createMessage`; the client retries the original call with `inputResponses`. The client declares `sampling` in `params._meta["io.modelcontextprotocol/clientCapabilities"]` on EACH request. | Same page, "Protocol Messages" and "Capabilities". |
| In `2025-11-25` and earlier (`2024-11-05`, `2025-03-26`, `2025-06-18`) the client declares `capabilities.sampling` once at `initialize`, and the server sends a JSON-RPC request `sampling/createMessage` while it handles a `tools/call`. | MCP site search results for those revisions' sampling pages. |
| Request fields: `messages` (role user/assistant, content text), `systemPrompt`, `maxTokens` (required; client MUST respect it), `temperature`, `stopSequences`, `metadata`, `modelPreferences` (`hints[].name`, `costPriority`, `speedPriority`, `intelligencePriority`), `includeContext` (`thisServer`/`allServers` deprecated; omit = `none`), `tools`/`toolChoice` (only with `sampling.tools`). Result: `role`, `content`, `model`, `stopReason` (`endTurn`, `stopSequence`, `maxTokens`, `toolUse`). Human in the loop SHOULD be able to deny; client MAY modify or ignore `systemPrompt`. | Same page, "Data Types", "Result Fields". |
| drag-lint's MCP server today: `protocolVersion` `2024-11-05`, capabilities `{tools:{}}` only, does not read the client's capabilities, single-threaded `ReadLn` loop, no handling of incoming RESPONSES (messages with `id` and no `method`). | Read `src\mcp\DRagLint.MCP.Server.pas` `HandleInitialize` (impl 959-981) and `Run` (from line 2456) on lane/v210-int 3899eb40a. |
| The engine has no outbound HTTP client today (only the IDE plugin's update check, `DragLint.Plugin.Updates.pas`). The OpenAI path adds the first network call to the engine. | Grep for THTTPClient/TNetHTTPClient/Indy over `src\*.pas`: the other hits are lint-rule tables naming those classes. |

Client support for sampling:

| Client | Sampling | Evidence |
|---|---|---|
| VS Code (GitHub Copilot) | YES (added experimental in 1.101, May 2025; developer guide: uses the user's configured models, honours `modelPreferences` hints among allowed models, "Show Sampling Requests" in MCP: List Servers) | VS Code 1.101 release notes and MCP developer guide, via web search; the current user page (dated 2026-12-15) does not mention sampling. Which protocol revision it speaks NOW: not verified. |
| Claude Code | NOT FOUND -- its MCP page (read in full, 2 parts) never says "sampling"; it documents elicitation, roots, tasks and per-request `clientCapabilities` on `2026-07-28` | WebFetch https://code.claude.com/docs/en/mcp + grep of the saved second half. Absence in docs, not a live test. |
| Claude Desktop | "tracking", not supported (third-party list, 2025) | ai-sdk.dev community mcp-sampling page, via search. Not verified first-hand. |
| Cursor | NOT VERIFIED; a 2025/26 forum thread titled "MCP Sampling Support" is a request | forum.cursor.com search hit only. |
| Official feature-support matrix (modelcontextprotocol.io/clients) | could not be read: the URL now redirects to the introduction page | WebFetch. |

**Consequence (design changes the brief slightly -- owner question Q1):** sampling cannot be the
main path. It is deprecated, it reaches few clients, and the client most of our users run
(Claude Code) does not document it. This design therefore has THREE ways to get the text, of
which the owner asked for two:

1. **Endpoint** (OpenAI-compatible HTTP, local or remote) -- the main path; works from CLI, IDE
   and console with no AI client.
2. **Sampling** (MCP `sampling/createMessage`) -- the old-style request only (protocol
   `<= 2025-11-25`), used only when the client declared `sampling` at `initialize`. No MRTR
   (`2026-07-28`) support unless the owner asks (Q2).
3. **Agent-writes** (no model call by drag-lint at all) -- when an MCP client has no sampling,
   `describe_chart` returns the facts packet plus the fixed instructions, and the calling agent
   writes the paragraph itself. Costs nothing, needs no settings, works in every MCP client.

## 3. The facts packet (`dl-chart-facts/1`)

Built from the SAME in-memory chart model that writes `graph.dot`, in the same run, so the
picture and the packet cannot drift. Written to the bundle as `facts.json` on EVERY `ask` run
(feature on or off; it is deterministic and useful on its own, e.g. for diffing answers).

```json
{
  "schema": "dl-chart-facts/1",
  "question": "change-impact",
  "target": { "id": "n0", "qname": "DRagLint.Preprocess.Profile.ProfileFromDproj" },
  "engine": "2.2.0",
  "index": { "fingerprint": "<from meta.json>", "stale": false },
  "params": { "depth": 3, "cap": 16 },
  "counts": { "nodes": 16, "edges": 15, "shown": 16, "hidden": 0, "zones": 1 },
  "zones":  [ { "id": "z1", "label": "src\\preprocess", "kind": "directory" } ],
  "nodes":  [ { "id": "n1", "qname": "...ResolveIndexProfile", "kind": "function",
                "unit": "DRagLint.Preprocess.Profile", "zone": "z1",
                "file": "src/preprocess/DRagLint.Preprocess.Profile.pas", "line": 412,
                "hop": 1, "certainty": "resolved" } ],
  "edges":  [ { "from": "n1", "to": "n0", "kind": "calls",
                "site": { "file": "src/...Profile.pas", "line": 430 }, "grade": "resolved" } ],
  "notes":  [ "+3 more callers in zone z2 not shown (cap 8)" ],
  "refusal": null
}
```

Rules:
* `id`s are short and stable within one packet (`n0` = the target). The model cites them.
* `kind` per edge comes from the question (`calls`, `writes`, `reads`, `uses`, `uses-impl`,
  `inherits`, `implements`, `registers`, `raises`, `catches`, `reads-table`, `writes-table`,
  `shows`, `feeds`, `sends`, `handles`) -- the list is closed and versioned with the schema.
* `certainty`/`grade`: `resolved` or `by-name` (the chart's solid vs dashed).
* `file` is RELATIVE to the project folder, forward slashes. Never an absolute path, a DB path,
  a user or machine name (privacy, section 7).
* Caps: at most 300 nodes and 64 KiB; beyond that the packet keeps the target, hop-1 rows and
  the counts, and adds a `notes` line saying what it dropped. Never silent.
* A refused question (`refusal` set) produces a packet but is never described.
* `round-trip` (a text trace, not a graph) maps each trace step to a node and each hop to an edge.

## 4. The prompt (`dl-describe-prompt/1`)

Fixed text, shipped as `rules\ai\describe-prompt-1.txt` beside the engine, versioned, never
built from user input. System part (abridged):

> You describe one drag-lint chart for a Delphi developer. Use ONLY the JSON facts given. Every
> sentence that states a fact ends with the ids it rests on, like [n3] or [n3,n7]. Do not guess
> why code exists, do not judge quality, do not name anything absent from the facts. If counts
> show hidden rows, say so. At most 120 words, plain text, no lists, no markdown.

User part: the question's one-line meaning (from the question catalogue) + the packet JSON.

**Validation after the model answers** (deterministic, in the engine): every cited id exists in
the packet; at least one citation per sentence that contains a digit or a node name; length cap;
ASCII-fold for `.pas` use; empty or uncited answers are REJECTED (no file written, exit 1, reason
on stderr). Citations are then rendered as clickable `File.pas:line` links in the HTML. The
validator proves the text refers only to real rows; it cannot prove the prose is right -- which
is why the label says "not verified by drag-lint".

## 5. Path 1 -- OpenAI-compatible endpoint (main path)

* `POST <endpoint>/chat/completions`, body `{model, messages:[system,user], max_tokens,
  temperature:0, stream:false}`; answer = `choices[0].message.content`; the `model` field of the
  response is recorded. Works with OpenAI, Azure OpenAI's compatible route, Ollama
  (`http://localhost:11434/v1`), LM Studio, llama.cpp server, vLLM, OpenRouter.
* Transport: `System.Net.HttpClient` (RTL, no new dependency), system proxy, TLS from Windows,
  timeout from settings, one request, no retries except one on HTTP 429/503 after `Retry-After`.
* Key: never stored in `settings.json`. The setting names an environment variable
  (`apiKeyEnv`, default `DRAGLINT_AI_KEY`); a local endpoint needs none. (Q4: Windows Credential
  Manager instead?)
* A non-loopback endpoint is refused unless `allowRemote: true` -- turning the feature on with a
  local model sends nothing off the machine.
* Behind an `IAiTransport` interface (one method: request text in, response text + model out),
  so tests replace it (section 9).

## 6. Path 2 -- MCP sampling, and the agent-writes fallback

New MCP tool `describe_chart` (params: `question`, `target`, optional `db`, `depth`, `cap`) and
MCP prompt `describe-chart` (via `prompts/list`, today an empty list).

Server changes (`DRagLint.MCP.Server.pas`):
1. `HandleInitialize` keeps `params.capabilities` of the client; `FClientSampling` = it has a
   `sampling` key. `protocolVersion` stays `2024-11-05` (old-style requests are legal there).
2. `describe_chart` runs the question in-process (as `ask` does), builds the packet, then:
   * **sampling declared and `provider` = `mcp-sampling` or `auto`:** write a JSON-RPC request
     `{"jsonrpc":"2.0","id":"dl-s<n>","method":"sampling/createMessage","params":{messages,
     systemPrompt, maxTokens, temperature:0, modelPreferences:{intelligencePriority:0.3,
     speedPriority:0.7, costPriority:0.7}}}` (no `includeContext`, no `tools`). Then read stdin
     lines until a message with that `id` arrives: answer `ping` meanwhile, honour
     `notifications/cancelled`, queue any other request and answer it after (the loop is
     single-threaded; queueing keeps it that way). Timeout from settings. A JSON-RPC error
     (user declined) or a timeout -> fall through to agent-writes, saying why.
   * **otherwise (agent-writes):** the tool result is the facts packet + the prompt, with the
     line "drag-lint did not call a model. Write the description yourself from these facts and
     label it AI-written." The text then belongs to the agent; drag-lint stores nothing.
3. The sampled text is validated (section 4) and returned labelled; the bundle gets
   `description.ai.md` as on the endpoint path.
4. `provider` = `openai` in settings makes `describe_chart` use the endpoint even under MCP.

MRTR (`2026-07-28` `InputRequiredResult`) is NOT in this design: it needs a protocol-revision
bump of the whole server (per-request capabilities, retried calls). Q2.

## 7. Privacy -- exactly what leaves the machine

Sent: the fixed prompt, the question name, and the facts packet -- qualified symbol names, unit
names, relative file paths, line numbers, counts, edge kinds. NOT sent, ever: source text,
comments, DocInsight text, SQL text, DFM property values, string constants, absolute paths, DB
paths, user/machine/domain names, the index itself.

* `sendPaths`: `relative` (default) / `basename` / `none` (lines dropped too).
* `--describe-dry-run` prints the exact request body and the destination, sends nothing.
* Sampling: the packet goes to the MCP client, which picks the model and the place; drag-lint
  cannot know where it ends up -- the settings page says so in one sentence.
* Agent-writes: the packet goes to the agent that asked, which already has the code.
* An organisation kill switch: env `DRAGLINT_AI_DESCRIBE=0` disables all paths whatever the
  settings say (the IDE page shows "disabled by policy").

## 8. Settings, labelling, surfaces

Settings, `%APPDATA%\drag-lint\settings.json` (the file the chart pipeline already reads):

```json
"aiDescribe": {
  "enabled": false,
  "provider": "auto",            // auto | openai | mcp-sampling | agent
  "endpoint": "http://localhost:11434/v1",
  "model": "",
  "apiKeyEnv": "DRAGLINT_AI_KEY",
  "allowRemote": false,
  "sendPaths": "relative",
  "maxTokens": 400,
  "timeoutSec": 120
}                                (comments above are for this page only; the file is plain JSON)
```
`auto` = sampling when an MCP client declared it, else the endpoint when one is set, else
agent-writes under MCP / refusal on the CLI.

Labelling -- every place the text appears:
* `description.ai.md` in the bundle, first line:
  `AI-written description -- <model> via <endpoint host | MCP client name>, <date>, facts
  <sha256 of facts.json, 12 chars>, prompt dl-describe-prompt/1. Not verified by drag-lint;
  the chart is the fact.`
* `index.html`: a separate box under the chart, grey background, "AI-written" badge, the same
  line; facts header unchanged.
* `meta.json`: `aiDescription: {provider, model, endpointHost, promptVersion, factsSha256,
  validated, words}`.
* DocInsight block: NOT added by default. With `--describe-in-remarks` each line reads
  `/// AI-written (<model>, <date>): ...` below the facts, never mixed with them.
* `compare` ignores `description.ai.md` (prose is not a fact; it would always "change").

Surfaces:
| Surface | What |
|---|---|
| CLI | `ask ... --describe` (refused, exit 2 naming the setting, when off); `--describe-dry-run`; new verb `describe --bundle <folder>` (describes an existing bundle from its `facts.json`, so a chart can be described later or twice) |
| MCP | tool `describe_chart`, prompt `describe-chart` |
| IDE | Reports result window: button **Describe (AI)...**, visible only when enabled; result shown in the same window under a label; Copy copies facts and description separately. Tools > Options > drag-lint > **AI description** page (fields above + the privacy sentence + **Show what would be sent**). The plugin runs the engine; no HTTP in the plugin for this. |
| DL Console | nothing new to build: `console-commands.json` picks up `--describe` and `describe` from the registry; the settings page arrives with the console's settings slice |

Coding rule amendment (to apply at approval, `C:\Projects\CLAUDE.md` "Provide complete units..."
line and this repo's docs): "No LLM calls in analysis, indexing, linting or charts. The only
allowed model call is the opt-in, labelled description layer (`aiDescribe`), off by default,
behind `IAiTransport`."

## 9. Tests without a live model

All in DLTester (area `v220aidesc`), no network, no model:
1. **Packet goldens:** one fixture index, 6 questions (butterfly, change-impact, deps,
   who-writes, round-trip, a refusal) -> `facts.json` byte-compared. Plus a parity check: every
   node in `graph.plain` is in the packet and vice versa.
2. **Privacy guard with a positive control:** the packet of a fixture whose project sits under a
   path containing the user name must contain no absolute path, no `\Users\`, no source line
   text; the control plants an absolute path and must make the guard FAIL.
3. **Off by default:** fresh settings -> `ask --describe` exits 2; a counting fake transport
   records 0 calls on every path (CLI, MCP, IDE command line).
4. **Endpoint path:** fake `IAiTransport` returning canned JSON (good, uncited, unknown id,
   empty, too long, HTTP 401/429/500, timeout). One end-to-end test against a loopback stub HTTP
   server in the test exe proves the real `System.Net` request body (headers, JSON shape, no key
   in logs). `allowRemote:false` + a non-loopback endpoint -> refused before any connect.
5. **Sampling path:** a scripted fake MCP client drives `drag-lint serve` over pipes: declares
   `sampling` -> receives `sampling/createMessage` (assert shape, no `includeContext`) -> answers;
   variants: no capability (agent-writes text), JSON-RPC error (declined), no answer (timeout),
   `ping` and an unrelated `tools/call` arriving mid-wait (answered, in order), wrong id ignored.
6. **Validator unit tests** on fixed strings.
7. **Label guard:** every output path (file, HTML, meta, remarks) carries the label; the facts
   DocInsight block is byte-identical with the feature on and off.
8. Analysis untouched: the existing `ask` goldens run once with `enabled:true` and a fake
   transport -> identical.

## 10. Slices for 2.2 (each shippable)

1. `facts.json` in every bundle + `--describe-dry-run` + privacy guard (no model; S).
2. `IAiTransport`, endpoint path, validator, labelling, settings, `describe` verb (M).
3. MCP `describe_chart` + prompt: agent-writes first, then old-style sampling (M).
4. IDE button + Options page; docs, featuregen entry `ai-chart-description`, wiki page (M).

## 11. Risks

* Sampling may be removed from the spec around mid-2027; slice 3 keeps it isolated (one branch
  in `describe_chart`) so removal is a delete.
* Prose can still mislead within real ids; mitigated by citations, label, temperature 0,
  120-word cap, and keeping it out of the facts block.
* First outbound HTTP in the engine: antivirus/firewall prompts on first use; corporate proxies.
* Cost on remote endpoints: one call per explicit click, never automatic, never on build.

## 12. Owner questions (answer in OWNER-LIVE-RESULTS or reply to ENGINE)

- **Q1.** Sampling is deprecated (MCP 2026-07-28) and Claude Code does not document it. Keep it
  as one of the paths anyway? Open this file, section 2, last paragraph. Answer: `keep` /
  `drop sampling, keep agent-writes + endpoint`.
- **Q2.** Support the new `2026-07-28` MRTR sampling form (bigger server change), or old-style
  only? Answer: `old-style only` / `both`.
- **Q3.** Add the agent-writes fallback (section 6, point 2, "otherwise")? Answer: `yes` / `no`.
- **Q4.** API key: environment variable only (section 5, "Key"), or also Windows Credential
  Manager? Answer: `env` / `env + credman`.
- **Q5.** Default endpoint shown in the settings page: `http://localhost:11434/v1` (Ollama) or
  empty? Answer: `ollama` / `empty`.
- **Q6.** May `--describe-in-remarks` exist at all (AI text inside a pasted DocInsight block,
  labelled per line)? Answer: `yes` / `no, bundle and window only`.
- **Q7.** Coding-rule wording, section 8 last paragraph: approve as written? Answer: `approve`
  / your wording.
- **Q8.** `facts.json` in EVERY bundle from 2.2 slice 1, feature off or on? Answer: `yes` /
  `only with --describe`.
