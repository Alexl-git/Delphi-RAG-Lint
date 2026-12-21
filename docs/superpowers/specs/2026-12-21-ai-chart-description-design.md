# AI-written chart descriptions -- design (AIDESIGN, 2.1 design, 2.2 code)

Status: DRAFT, REVISED 2026-12-20 (AIDESIGN2) with the owner's answers to Q1-Q8 (section 12). No code in 2.1. Lane AIDESIGN, branch `lane/v210-aidesign`.
Original owner decision (FEATURE-QUEUE-210.md; the MCP sampling half was dropped on 2026-12-20, see Q1): "AI text on charts: BOTH MCP sampling and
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
* ONE model path: an OpenAI-compatible endpoint. No MCP sampling (owner Q1, 2026-12-20). Until a user asks for more, the MCP side offers DL facts only (section 6).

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

**Consequence (owner answered Q1, 2026-12-20: DROP sampling entirely):** sampling is
deprecated, reaches few clients, and the client most of our users run (Claude Code) does not
document it. The rows above stay as the evidence for that decision. The design keeps ONE model
path, the **endpoint** (OpenAI-compatible HTTP, local or remote), which works from CLI, IDE and
console with no AI client. MCP sampling is not built, and neither is the `2026-07-28` MRTR form
(Q2 moot). The agent-writes fallback (a tool that hands the facts to the calling agent) is
PARKED until a user asks for it (Q3); for now the MCP side exposes DL facts only (section 6).

## 3. The facts packet (`dl-chart-facts/2`)

Built from the SAME in-memory chart model that writes `graph.dot`, in the same run, so the
picture and the packet cannot drift. Written to the bundle as `facts.json` on EVERY `ask` run
from 2.2 slice 1 (feature on or off; owner Q8 = yes; it is deterministic and useful on its own, e.g. for diffing answers).

```json
{
  "schema": "dl-chart-facts/2",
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
* Caps: at most 300 nodes and 128 KiB (owner 2026-12-21; was 64 KiB; `aiDescribe.maxFactsBytes` overrides); beyond that the packet keeps the target, hop-1 rows and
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
* Key: never stored in `settings.json`. Credentials come from the shared credential layer
  (section 7a): Windows Credential Manager first, environment variable `DRAGLINT_AI_KEY` as the
  fallback (CI, headless). A local endpoint (Ollama) needs none.* A non-loopback endpoint is refused unless `allowRemote: true` -- turning the feature on with a
  local model sends nothing off the machine.
* Behind an `IAiTransport` interface (one method: request text in, response text + model out),
  so tests replace it (section 9).

## 6. MCP side -- DL facts only (sampling dropped, agent-writes parked)

Owner Q1: sampling is DROPPED entirely (no `sampling/createMessage`, no MRTR, no change to
`HandleInitialize`, no incoming-response handling in the `serve` loop). Owner Q3: the
agent-writes fallback (a `describe_chart` tool returning facts + instructions for the calling
agent to write the paragraph) is PARKED until a user asks for it.

What MCP gets in 2.2: nothing new beyond what `ask` already exposes, plus the `facts.json` file in
every bundle (an agent that wants the packet reads it from the bundle). A model-written paragraph
exists only through the endpoint path (CLI / IDE / console `describe`). If a user asks for the
agent-writes tool later, it is a small addition on top of `facts.json` and the fixed prompt; this
design changes nothing to allow it.

## 7a. Credentials -- one shared layer for ALL drag-lint AI integrations

Owner 2026-12-20: environment variables are not secure; **Windows Credential Manager is THE
store for every drag-lint AI credential**, shared by every present and future AI integration
(this description layer, and anything after it). So the layer is designed once, not per feature:

* Unit `DRagLint.Ai.Credentials` (2.2, slice 2) behind `IAiCredentialStore`: `Get(target)`,
  `Put(target, secret)`, `Delete(target)`, `Exists(target)`. Win32 backend: `CredReadW` /
  `CredWriteW` / `CredDeleteW` (advapi32, generic credential, `CRED_PERSIST_LOCAL_MACHINE` off:
  per-user, per-machine, no roaming). Target name `drag-lint/ai/<integration>/<endpoint host>`,
  e.g. `drag-lint/ai/describe/localhost`. Tests use an in-memory fake store.
* Lookup order: Credential Manager entry, then the env var named by the integration (describe:
  `DRAGLINT_AI_KEY`), then none. The env var stays only as the headless/CI fallback; the settings
  page says it is less secure.
* A secret is never written to `settings.json`, logs, `meta.json`, `--describe-dry-run` output
  (printed as `Authorization: Bearer ***`), bundles, or exceptions. Guarded by a test with a
  positive control (section 9, item 4).
* Surfaces: CLI `drag-lint ai-credential set|clear|status --integration describe --endpoint <url>`
  (`set` reads the secret from a prompt or stdin, never from argv, which shows in process lists);
  IDE: the AI description page has **Set key...** / **Clear key** / "stored in Windows Credential
  Manager" status. Future AI integrations register an integration name and reuse all of this.
## 7. Privacy -- exactly what leaves the machine

Sent: the fixed prompt, the question name, and the facts packet -- qualified symbol names, unit
names, relative file paths, line numbers, counts, edge kinds. NOT sent, ever: source text,
comments, DocInsight text, SQL text, DFM property values, string constants, absolute paths, DB
paths, user/machine/domain names, the index itself.

* `sendPaths`: `relative` (default) / `basename` / `none` (lines dropped too).
* `--describe-dry-run` prints the exact request body and the destination, sends nothing.
* An organisation kill switch: env `DRAGLINT_AI_DESCRIBE=0` disables the description layer whatever the
  settings say (the IDE page shows "disabled by policy").

## 8. Settings, labelling, surfaces

Settings, `%APPDATA%\drag-lint\settings.json` (the file the chart pipeline already reads):

```json
"aiDescribe": {
  "enabled": false,
  "provider": "openai",          // the only provider in 2.2; the field is kept so a later one can be added
  "endpoint": "http://localhost:11434/v1",
  "model": "",
  "apiKeyEnv": "DRAGLINT_AI_KEY",   // fallback only; Credential Manager is read first (section 7a)
  "allowRemote": false,
  "sendPaths": "relative",
  "maxTokens": 400,
  "timeoutSec": 120,
  "maxFactsBytes": 131072        // byte cap of facts.json; beyond it the nearest rows are kept and a notes line says so
}                                (comments above are for this page only; the file is plain JSON)
```
With `enabled:true` and no reachable endpoint, `ask --describe` fails with a reason (exit 1); it never falls back to another path.

Labelling -- every place the text appears:
* `description.ai.md` in the bundle, first line:
  `AI-written description -- <model> via <endpoint host>, <date>, facts
  <sha256 of facts.json, 12 chars>, prompt dl-describe-prompt/1. Not verified by drag-lint;
  the chart is the fact.`
* `index.html`: a separate box under the chart, grey background, "AI-written" badge, the same
  line; facts header unchanged.
* `meta.json`: `aiDescription: {provider, model, endpointHost, promptVersion, factsSha256,
  validated, words}`.
* DocInsight block: NOT added by default. `--describe-in-remarks` is ALLOWED (owner Q6 = yes) on
  one condition: the AI lines must survive every later autodoc run (`document --apply`). See
  "AI lines in DocInsight" below.* `compare` ignores `description.ai.md` (prose is not a fact; it would always "change").

Surfaces:
| Surface | What |
|---|---|
| CLI | `ask ... --describe` (refused, exit 2 naming the setting, when off); `--describe-dry-run`; new verb `describe --bundle <folder>` (describes an existing bundle from its `facts.json`, so a chart can be described later or twice) |
| MCP | none new (sampling dropped, agent-writes parked); `facts.json` in every bundle is readable by an agent |
| IDE | Reports result window: button **Describe (AI)...**, visible only when enabled; result shown in the same window under a label; Copy copies facts and description separately. Tools > Options > drag-lint > **AI description** page (fields above + **Set key... / Clear key** for the Credential Manager entry + the privacy sentence + **Show what would be sent**). The plugin runs the engine; no HTTP in the plugin for this. |
| DL Console | nothing new to build: `console-commands.json` picks up `--describe` and `describe` from the registry; the settings page arrives with the console's settings slice |

### AI lines in DocInsight -- surviving `document --apply`

How autodoc preserves hand text today (read from `src\doc\DRagLint.Doc.Regions.pas`, header
"THE PROVENANCE CONTRACT"): ownership is decided by a marker and nothing else. A tag carrying
`AUTO_MARK` (`<!-- drag-lint:auto -->`) is engine-owned and regenerated every run; the facts block
is fenced `AUTO_BEGIN`..`AUTO_END` (`<!-- drag-lint:auto BEGIN/END -->`). A tag WITHOUT the marker
belongs to the human: preserved verbatim, never rewritten, reflowed or deleted by `MergeComment`;
a tag the unit does not model is carried through byte-for-byte; `document --strip` removes only
what carries the marker. Ownership is never decided by sniffing content (`Observed:` sniff was
deleted; "do not bring it back").

**Which marker form survives:** the AI lines carry NO `AUTO_MARK` and sit OUTSIDE the
`AUTO_BEGIN`..`AUTO_END` fence, so autodoc treats them as hand-written text. They get their own
visible label instead, per line: `/// AI-written (<model>, <date>, facts <sha12>): ...`, inside a
separate `<remarks>`-style paragraph below the facts block (or, if the implementer finds
`MergeComment` re-flows a second `<remarks>`, in an unmodeled tag such as
`<ai-description>`, which the unit carries byte-for-byte). A new constant `AI_LABEL`
(`'AI-written ('`) lets the harvester and `document --strip` recognise them without owning them:
`--strip` leaves them alone by default (only the engine's marked text is removed), and
`document --describe-in-remarks` is the only writer. The AI marker is NOT `AUTO_MARK` and must not
be a superstring of it (same rule `AUTO_TYPE` follows), so no existing consumer adopts the lines.
Cost of this form, stated: a human can edit an AI line and the engine will keep the edit (it is
hand text); the label then says AI-written over human words. The facts sha in the label makes
that detectable (`describe --verify` can re-check later; not in 2.2 scope unless asked).

Requirement: if the implementation cannot meet "autodoc never wipes or regenerates an AI line",
`--describe-in-remarks` is not shipped (the bundle + window remain). Slice 2 therefore starts
with a spike test, before any writer code: the regression test below, RED against a naive form.

Coding rule amendment (owner Q7: update the wording, drop sampling; to apply at approval,
`C:\Projects\CLAUDE.md` "Provide complete units..." line and this repo's docs): "No LLM calls in
analysis, indexing, linting or charts. The only allowed model call is the opt-in, labelled
description layer (`aiDescribe`): one OpenAI-compatible endpoint, off by default, behind
`IAiTransport`, credentials only through the shared AI credential store (Windows Credential
Manager)."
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
5. **Credential layer:** in-memory fake `IAiCredentialStore`: lookup order (store, then env,
   then none); a secret planted in the store never appears in `settings.json`, `meta.json`,
   dry-run output, stderr or an exception message (positive control: a deliberate leak makes the
   guard fail). One Win32 round trip test (`CredWrite` / `CredRead` / `CredDelete` on a unique
   target, cleaned up in `finally`) runs only when the store is reachable.
5a. **AI lines survive autodoc (owner Q6, regression):** fixture unit with a documented routine
   plus AI lines written by `--describe-in-remarks` (fake transport). Run `document --apply`
   twice (and once after an unrelated source-comment change): the AI lines are byte-identical
   after each run; the facts block still regenerates; `document --strip` leaves the AI lines;
   the drift check (`Doc.Drift`) does not report them. Positive control: the same test with the
   AI lines wearing `AUTO_MARK` must FAIL (autodoc wipes them), proving the test can fail.6. **Validator unit tests** on fixed strings.
7. **Label guard:** every output path (file, HTML, meta, remarks) carries the label; the facts
   DocInsight block is byte-identical with the feature on and off.
8. Analysis untouched: the existing `ask` goldens run once with `enabled:true` and a fake
   transport -> identical.

## 10. Slices for 2.2 (each shippable)

1. `facts.json` in every bundle + `--describe-dry-run` + privacy guard (no model; S).
2. `IAiTransport`, shared credential store (`DRagLint.Ai.Credentials`, `ai-credential` verb), endpoint path, validator, labelling, settings, `describe` verb (M).
3. `--describe-in-remarks` with the autodoc-survival spike test first (S-M; ships only if test 5a is green).
4. IDE button + Options page; docs, featuregen entry `ai-chart-description`, wiki page (M).

## 11. Risks

* Credential Manager is per user and per machine: a key set on one box is not on another; the env fallback exists for CI.
* An AI line edited by a human keeps the edit and still says AI-written (section 8, "Cost of this form").
* Prose can still mislead within real ids; mitigated by citations, label, temperature 0,
  120-word cap, and keeping it out of the facts block.
* First outbound HTTP in the engine: antivirus/firewall prompts on first use; corporate proxies.
* Cost on remote endpoints: one call per explicit click, never automatic, never on build.
## 12. Owner questions -- ANSWERED 2026-12-20 (revision AIDESIGN2)

- **Q1.** Keep sampling? ANSWERED 2026-12-20: **drop sampling entirely**; the endpoint is the only
  model path (sections 2, 6).
- **Q2.** MRTR form? ANSWERED 2026-12-20: **moot** (no sampling).
- **Q3.** Agent-writes fallback? ANSWERED 2026-12-20: **parked** until a user asks; for now only
  DL facts (section 6).
- **Q4.** API key storage? ANSWERED 2026-12-20: **env + Windows Credential Manager**; owner: env
  vars are not secure, Credential Manager is THE store for all drag-lint AI credentials, one
  shared layer (section 7a).
- **Q5.** Default endpoint? ANSWERED 2026-12-20: **`http://localhost:11434/v1` (Ollama)**.
- **Q6.** `--describe-in-remarks`? ANSWERED 2026-12-20: **yes, only if AI lines survive later
  `document --apply` runs** (own label, preserved like hand text, never wiped or regenerated);
  requirement, marker form and regression test in section 8 and test 5a.
- **Q7.** Coding-rule wording? ANSWERED 2026-12-20: **update it to drop sampling** (section 8).
- **Q8.** `facts.json` in every bundle? ANSWERED 2026-12-20: **yes**, from 2.2 slice 1 (section 3).