# SOURCES -- do-not-repeat list (RULE-RESEARCH lane, accessed 2026-12-02)

"fetched" = page read by WebFetch this run. "search" = WebSearch result snippets only. "knowledge" = author's prior knowledge, nothing fetched, so any rule taken from it is unverified against the vendor catalogue.

| source | URL | access | what was taken |
|---|---|---|---|
| drag-lint shipped rules | `drag-lint.exe rules --json` -> rules-shipped.json | run | 488 rules (376 builtin, 112 scm); dedup base |
| Planned rules 1.64-1.66 | C:\TEMP\claude\lanes\v165\RULES-PLAN\PLAN-RULES-165.md | read | 48 planned ids (A repo, B DI, C sonar, D1) |
| COMPETITOR-GAPS-2026-11-23 | docs\COMPETITOR-GAPS-2026-11-23.md | read | G-01..G-79 gap ids used for dedup; PAL/FixInsight/Sonar/SCA/MMX/RAD audits were mined there |
| SonarDelphi (DelphiLint engine) | https://github.com/integrated-application-development/sonar-delphi (checks dir, via github tree + API) | fetched | full *Check.java class list (about 150 files). Result: 25 not-yet-shipped, mostly style ids (see CANDIDATES). Rule descriptions NOT read (names only), so semantics of a few are inferred from the name |
| DelphiLint | https://github.com/integrated-application-development/delphilint | search | confirms it is the IDE front end of SonarDelphi; no separate rules |
| nrodear StaticCodeAnalyser | https://github.com/nrodear/StaticCodeAnalyser/blob/main/docs/rules.md | fetched (first 100k of 267k chars: SCA001-SCA207 complete) | all 207 titles; about 25 not shipped (see CANDIDATES) |
| TMS FixInsight | https://www.tmssoftware.com/site/blog.asp?post=845 | fetched | W537-W542 only; all covered. Manual PDF fetched but is unreadable (binary), so W501-W536/C/O not re-read (mined 2026-11-23) |
| Peganza Pascal Analyzer / Expert | https://www.peganza.com/PALHelp/ ; search | fetched (frameset, no content) + search | nothing useful; no per-check list reachable. Only new datum: STWA10/11 GUID checks and WARN27 short-circuit, both already shipped (interface-without-guid, duplicate-interface-guid, side-effect-in-short-circuit) |
| RAD Studio Audits and Metrics | https://docwiki.embarcadero.com/RADStudio/Athens/en/Audits_and_Metrics | fetched | HTTP 403. docwiki MCP search: "No response from server". Nothing taken; re-try later with a browser session |
| Delphi compiler W/H messages | docwiki "Warning messages (Delphi)" | not readable (403 / MCP down) | nothing from the page. W1057/W1058 idea is from knowledge |
| CnPack CnWizards | https://www.cnpack.org/ | search | release notes only (Uses Unit Cleaner, Source Statistics are IDE features, not lint checks). nothing useful |
| GExperts, Castalia, ModelMaker Code Explorer | n/a | search only returned nothing | no rule catalogue found for any of them; nothing useful. Not fetched further |
| Embarcadero Object Pascal Style Guide | n/a | not fetched | SonarDelphi naming checks follow it (search result); naming is already largely shipped |
| FPC / Lazarus hints | n/a | not fetched | knowledge only: its hints (unused, uninitialised, conversion) are all compiler-level and covered |
| Error Prone bug patterns | https://errorprone.info/bugpatterns | fetched | resource, exception, concurrency, equality, API-misuse patterns; 6 translated |
| PMD errorprone (Java) | https://docs.pmd-code.org/latest/pmd_rules_java_errorprone.html | fetched (first 100k) | CloseResource, EmptyCatchBlock, DoNotThrowExceptionInFinally etc.: all already shipped; nothing new |
| clang-tidy bugprone/cert/concurrency | https://clang.llvm.org/extra/clang-tidy/checks/list.html | fetched | check names only; 7 translated |
| Roslyn CA quality rules | https://learn.microsoft.com/en-us/dotnet/fundamentals/code-analysis/quality-rules/ | fetched (first 100k) | dispose/exception/thread/crypto/injection lists; crypto + taint sinks translated |
| SonarSource RSPEC | https://rules.sonarsource.com/delphi/ | fetched | 301 redirect to a product page; not followed. nothing taken. Delphi subset already covered through SonarDelphi |
| ReSharper inspections, SpotBugs | n/a | knowledge | 3 rows (AccessToModifiedClosure, IS2_INCONSISTENT_SYNC, WA_NOT_IN_LOOP); not fetched |
| CWE Top 25 / CERT C | https://cwe.mitre.org ; https://wiki.sei.cmu.edu | knowledge | CWE-918, 1333, 367, 428, 134, 129, 908, ERR34-C, ERR33-C mapped; shipped security group (31 rules) already covers the rest (22, 78, 79, 89, 117, 209, 259, 295, 311/312, 319, 327, 330, 377, 502, 532, 611, 798) |
| Include Security: Memory Corruption in Delphi | https://blog.includesecurity.com/2025/03/memory-corruption-in-delphi/ | fetched | 5 patterns (stack array overrun, Move size, FillChar/BlockRead count, SetLength uninitialised read, use-after-free); 3 new rows, UAF already shipped |
| Delphi memory-leak articles, EurekaLog leaks | https://www.eurekalog.com/help/eurekalog/leaks.php (search) | search | nothing new beyond shipped resource-lifetime group (24 rules) |
| Delphi-PRAXiS, Stack Overflow, Quality Portal | n/a | search returned nothing usable | community rows come from author knowledge (tag KNOW): thread ctor race, SQL.Add accumulation, Screen.Cursor, OnChange recursion, SetFocus in OnCreate, stream position |

Not mined on purpose: owner ORM3 hg bug history (separate later lane).