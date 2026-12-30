unit DRagLint.Lint.TaintRules;

/// <summary>Interprocedural taint rules (taint-sql-injection, taint-command-injection,
/// taint-path-traversal, taint-deserialization, taint-html-output, taint-log, and v167
/// RC-G5 taint-format-string, taint-open-redirect, taint-regex-injection, v169 SONAR-3 taint-ssrf, v200 credential-exposure, taint-mail-header and 2.2 taint-weak-crypto): from every
/// catalogued SINK site, walk the data_flows facts
/// backwards across routines, fields, globals and the library store until a catalogued
/// SOURCE, a sanitizer or a dead end; one finding per (sink site, source site) with its
/// path on TLintFinding.Path.</summary>
/// <remarks>
/// T0 (2026-10-27) was the CONTRACT commit: types, rule ids, the catalogue schema and
/// the Check signature. T2 (2026-10-27) implements the walk (plan
/// docs\superpowers\plans\2026-10-27-taint-interprocedural-plan.md sections 4-7) and
/// loads the catalogues (LoadConfig).
///
/// CATALOGUE JSON SCHEMA (rules\taint-sources.json, rules\taint-sinks.json,
/// rules\taint-propagators.json; each file is ONE JSON object):
///   taint-sources.json     { "sources":     [ SOURCE, ... ] }
///   taint-sinks.json       { "sinks":       [ SINK, ... ] }
///   taint-propagators.json { "propagators": [ PROPAGATOR, ... ],
///                            "sanitizers":  [ SANITIZER, ... ] }
///   SOURCE     { "id": str (unique), "name": str (qualified 'Vcl.StdCtrls.TCustomEdit.Text'
///                or bare 'ParamStr'), "kind": "call"|"read", "confidence": "certain"|"weak",
///                "enabled": bool (default true; false = off unless second_order; since 1.68 (G-73) no
///                shipped row is off -- the database-column rows db-field-* / db-dataset-* are ON),
///                "categories": [ "sql"|"cmd"|"path"|"deser"|"html"|"log"|"fmt"|"redirect"|"regex",
///                ... ] (optional; default every rule --
///                under an unlisted rule the value is TRUSTED and the branch stops clean;
///                an unknown category raises ELintConfigError),
///                "trusted_args": [ str, ... ] (optional; a 'call' whose argument list, read
///                from the source line at the call and trimmed, equals one of these
///                case-insensitively is TRUSTED: `0` = ParamStr(0), the module path;
///                `'APPDATA'` = an OS known folder; an argument list that does not close on
///                the call's line never matches),
///                "host_args": [ str, ... ], "host_keys": [ regex, ... ], "host_categories": [ cat, ... ]
///                (optional, 2.3: the HOST environment the tool runs in -- `'BDS'` for
///                GetEnvironmentVariable, a registry key such as `^Software\\Embarcadero\\BDS\\` opened under
///                HKEY_CURRENT_USER in the reading routine -- is trusted only under host_categories, default
///                path and regex; another root or key stays a source),
///                "remote": bool (optional, default false; the value comes from another machine and
///                can hold line breaks. taint-mail-header and taint-weak-crypto read ONLY these rows),
///                "local": bool (optional, 2.4; the invoking user chose the value with their own rights:
///                command line, environment, own registry / INI, a dialog or dropped file name. The
///                "desktop" profile drops these rows; never together with "remote"),
///                "own_categories": [ cat, ... ] (optional, 2.8; rules for which the value is as much the
///                user's own choice as a "local" one: a folder typed into an edit control under path),
///                "note": str (optional) }                                 -> TTaintSourceEntry
///   SINK       { "id": str (unique), "rule": one of the TAINT_RULE_* ids, "name": str (leaf
///                name of the call or written member), "kind": "call"|"write",
///                "args": [int, ...] (0-based argument positions; [] for "write" = the RHS),
///                "receiver_suffix": str (optional; matched against refs.receiver_text,
///                e.g. ".SQL"), "type": str (optional; owning type qname or bare name, the
///                resolved target's owner must be it or a descendant), "proven": bool (optional,
///                default false; true = a receiver of unknown type never matches by name),
///                "unless_mentions": str (optional; no sink in a routine whose code names this
///                identifier: a macro whose DataType the routine sets),
///                "harmless_mention": str (optional, 2.9; a regex of the mentions unless_mentions does not count:
///                a DataType set to mdIdentifier or mdString still lets the text through), "cwe": "CWE-89",
///                "braces": bool (optional, 2.9; the text goes into a FireDAC escape, {s '..'} or {id '..'}, which ends
///                at the first closing brace: doubling the quotes (QuotedStr, a project quoter) does not clear it),
///                "remote_only": bool (optional, 2.9; only a source marked "remote" counts: a folder the user of a
///                desktop program picks is wanted, one a request names is not),
///                "safe_last_arg": str (optional; a call whose LAST argument is written exactly so is
///                no sink: TZipFile.Extract(Name, Path, False) drops the folders of the entry name),
///                "args_match": str (optional, 2.2; a regex the call's argument list must match: WinHttpSetOption
///                is a sink only for the SECURITY_FLAGS option),
///                "signature": str (optional, 2.2; a regex the declaration of the routine that holds the site
///                must match: a certificate handler names TCertificate / TIdX509),
///                "no_shell": bool (optional, 2.3; the call takes an argv command line no shell parses:
///                an "argv" sanitizer clears it) }
///                "kind" may also be "outparam" (2.2: the value written to the var / out parameter "name" of
///                the routine itself) or "result" (2.2: the routine's Result; "name" is "Result"); both need
///                "signature".                                             -> TTaintSinkEntry
///   PROPAGATOR { "name": str, "args": [int, ...] (0-based; -1 = every argument),
///                "to": "result"|"receiver"|"outparam" (default "result"),
///                "out": int (the outparam position when "to" = "outparam"; else -1) }
///                                                                   -> TTaintPropagatorEntry
///   SANITIZER  { "name": str, "sanitizes": [ "sql"|"cmd"|"path"|"deser"|"html"|"log"|"fmt"|
///                "redirect"|"regex"|"argv"|"all", ... ] } ("argv", 2.3: argument quoting; stops
///                taint-command-injection only at a "no_shell" sink that starts no shell)
///                                                                    -> TTaintSanitizerEntry
/// The `taint` object of the lint config MERGES additively: keys "sources", "sinks",
/// "propagators", "sanitizers" (same row shapes, appended), "disable": [str] (removes a
/// built-in entry by "id"; propagators/sanitizers, which have no id, by "name"), and the
/// scalars of TTaintConfig under their JSON names (max_depth, lib_depth, max_rounds,
/// follow_ambiguous, weak_receiver_regex, weak_severity_drop, max_paths_per_sink,
/// second_order, profile). "profile" (2.4): "strict" (default, every source) or "desktop"
/// (the "local" source rows are trusted: a desktop tool acting on its own user's input crosses
/// no trust boundary; typed text, network and database sources stay); the LAST override that
/// names it wins, which is how `--taint-profile` beats the config. Unknown keys are ignored
/// (the rest of TLintConfig does the same); a sink naming an unknown rule, an unknown profile,
/// a source both "local" and "remote" or a malformed catalogue raises ELintConfigError.
///
/// NAME MATCHING (sources, propagators, sanitizers): a name is 'Leaf' (a free routine:
/// matches an unresolved call of that name, or a resolved LIBRARY routine of that leaf
/// name -- a resolved PROJECT routine of the same name is project code and is walked
/// instead), or 'TType.Leaf' / 'Unit.Path.TType.Leaf' (the second-to-last segment is the
/// owning type: the resolved member's class, or the declared type of the receiver
/// variable / field / global, or the receiver text itself for `TType.Method(..)`, must
/// be TType or descend from it -- proved over the project store, then the library).
/// An unresolved bare call is 'certain' unless the project declares a routine of that
/// name (then 'weak': it could be shadowed). An unresolved `X.Text` read whose receiver
/// text matches weak_receiver_regex (case-insensitive) and that no catalogue entry
/// proves is a 'weak' source.
///
/// FIXTURE DB (what T2 develops against before T1 is green): index the fixture project
/// (tests\lint-project\taint\) with an engine built from T0 or later -- data_flows exists
/// and is empty -- then INSERT the rows T1 would emit, keyed by real ids:
/// symbol_id = symbols.id of the routine (by qualified_name), file_id = files.id (by path),
/// owner_id = the routine's parent class symbols.id or 0, every position = the
/// refs.start_line/start_col of the ref at that site; kinds = the DF_* text values;
/// via_local/cond 0|1. The INSERT code is DLT.T2h1.FlowRows (tests\dltester\areas\t2h1)
/// (python sqlite3, the run_purity_emit technique); a real T1 index of the same fixture
/// must give a superset of those rows.
/// All .pas source: strict 7-bit ASCII, CRLF line endings, no BOM.
/// </remarks>

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model // dl:unit DRagLint.Core.Model accepted -- the DF_* kind constants ARE the data_flows contract T0 put in the model; the walker compares exactly those
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>Rule id: tainted data reaches an SQL text sink (error, CWE-89).</summary>
  TAINT_RULE_SQL  = 'taint-sql-injection';
  /// <summary>Rule id: tainted data reaches a process/shell launch sink (error, CWE-78).</summary>
  TAINT_RULE_CMD  = 'taint-command-injection';
  /// <summary>Rule id: tainted data reaches a file-system path sink (warning, CWE-22).</summary>
  TAINT_RULE_PATH = 'taint-path-traversal';
  /// <summary>Rule id (v156 TAINT-1, G-14): tainted data reaches a deserializer sink -- a component or object reader fed from a request body (error, CWE-502).</summary>
  TAINT_RULE_DESER = 'taint-deserialization';
  /// <summary>Rule id (v156 TAINT-1, G-14): tainted data reaches an HTML response write that no encoder cleaned (error, CWE-79).</summary>
  TAINT_RULE_HTML  = 'taint-html-output';
  /// <summary>Rule id (v156 TAINT-1, G-14): tainted data reaches a log sink (warning, CWE-117); OFF by default.</summary>
  TAINT_RULE_LOG   = 'taint-log';
  /// <summary>Rule id (v167 RC-G5, #66): tainted data reaches the FORMAT slot of a format routine -- Format / WideFormat / FmtStr / StrFmt / StrLFmt / FormatBuf / TStringBuilder.AppendFormat / Exception.CreateFmt (warning, CWE-134); OFF by default.</summary>
  /// <remarks>Only the format argument is a sink: a literal format with tainted ARGUMENTS is fine. Command-line sources (categories sql, cmd) are trusted for this rule.</remarks>
  TAINT_RULE_FMT      = 'taint-format-string';
  /// <summary>Rule id (v167 RC-G5, #67): tainted data reaches a redirect target -- TWebResponse.SendRedirect / .Location, TIdHTTPResponseInfo.Redirect / .Location (warning, CWE-601); OFF by default.</summary>
  /// <remarks>SetCustomHeader('Location', V) is not catalogued (a sink row cannot condition on argument 0's value); a same-site relative path cannot be told from an absolute URL, so every tainted target reports.</remarks>
  TAINT_RULE_REDIRECT = 'taint-open-redirect';
  /// <summary>Rule id (v167 RC-G5, #68): tainted data reaches a regular-expression PATTERN -- TRegEx.Create, the static TRegEx.IsMatch / Match / Matches / Replace / Split pattern argument, TPerlRegEx.RegEx (warning, CWE-1333); OFF by default.</summary>
  /// <remarks>The input argument is never a sink; TRegEx.Escape / TPerlRegEx.EscapeRegExChars sanitize (category regex).</remarks>
  TAINT_RULE_REGEX    = 'taint-regex-injection';
  /// <summary>Rule id (v169 SONAR-3, SQ-10 family 1): tainted data reaches the URL of an outgoing HTTP request -- TIdHTTP.Get / Post / Put / Head / Options / Patch, THTTPClient.Get / Post / Put / Head / Options / Patch / Trace / GetRange / GetRequest and TNetHTTPClient.* (warning, CWE-918 server-side request forgery); OFF by default.</summary>
  /// <remarks>Only the URL argument is a sink, never the body or a header. The Delete verbs are not catalogued (the bare name also matches System.Delete on an unresolved receiver). A fixed URL never fires; an allow-list check is not recognised (no catalogued sanitizer), so a vetted URL needs a dl:ok review.</remarks>
  TAINT_RULE_SSRF     = 'taint-ssrf';
  /// <summary>Rule id (v200 SEC-012): a credential value reaches a log, an exception text or a file (warning, CWE-532 / CWE-209 / CWE-312).</summary>
  /// <remarks>The sources are not the catalogue's: a value is a credential because of its NAME (a text parameter, field,
  /// property, local, edit control or stored key called Password / ApiKey / AccessToken ...). The walk stops at a call whose
  /// name says it encrypts, hashes or masks. Reported where the credential is passed on, one finding per site, never with its
  /// value. Every taint-log sink row is a sink of this rule too; a match that rests on a receiver of unknown type is dropped.</remarks>
  TAINT_RULE_CRED     = 'credential-exposure';
  /// <summary>Sanitizer category of TAINT_RULE_CRED.</summary>
  TAINT_CAT_CRED   = 'secret';
  /// <summary>Rule id: text from another machine reaches a mail header -- TIdMessage.Subject / .References / .ExtraHeaders, an address item, TIdSMTP.QuickSend (warning, CWE-93); OFF by default.</summary>
  /// <remarks>Only sources marked remote count: a desktop user who types a subject is the sender. A routine that tests for or removes line breaks is clean.</remarks>
  TAINT_RULE_MAIL     = 'taint-mail-header';
  /// <summary>Sanitizer category of TAINT_RULE_MAIL.</summary>
  TAINT_CAT_MAIL      = 'mail';
  /// <summary>Rule id (2.2): text from another machine picks a cipher or digest -- the Indy SSLOptions.CipherList, the
  /// OpenSSL EVP_get_cipherbyname / EVP_get_digestbyname lookups, the CNG BCryptOpenAlgorithmProvider algorithm id
  /// (CWE-327) -- or decides a certificate check -- Indy SSLOptions.VerifyMode / .VerifyDepth, the Accepted result of
  /// a TCertificate validation handler, the Result of a TIdX509 verify handler, the WinHTTP / WinInet SECURITY_FLAGS
  /// option (CWE-295) (warning); OFF by default.</summary>
  /// <remarks>Only sources marked remote count: an operator who types a cipher list picks his own. A conversion
  /// (StrToIntDef, StrToBool), which cleans every other rule, keeps the attacker's choice here and carries its first
  /// argument. A fixed name never fires. tls-verification-disabled already reports the fixed off-switches.</remarks>
  TAINT_RULE_CRYPTO   = 'taint-weak-crypto';
  /// <summary>Sanitizer category of TAINT_RULE_CRYPTO.</summary>
  TAINT_CAT_CRYPTO    = 'crypto';
  /// <summary>Rule id (2.9): text that names the database a connection opens -- ConnectionString of a FireDAC or ADO connection, Params.Database of a FireDAC connection or definition (CWE-99, warning); OFF by default.</summary>
  /// <remarks>Every catalogued source counts, a desktop edit box included: the caller picks the database the program opens, not only the data in it. A fixed name never fires. The FireDAC raw macro sinks (AsRaw, Value) stay with taint-sql-injection (CWE-89).</remarks>
  TAINT_RULE_RESOURCE = 'taint-resource-injection';
  /// <summary>Sanitizer category of TAINT_RULE_RESOURCE.</summary>
  TAINT_CAT_RESOURCE  = 'resource';
  /// <summary>Sanitizer category of TAINT_RULE_DESER.</summary>
  TAINT_CAT_DESER  = 'deser';
  /// <summary>Sanitizer category of TAINT_RULE_HTML.</summary>
  TAINT_CAT_HTML   = 'html';
  /// <summary>Sanitizer category of TAINT_RULE_LOG.</summary>
  TAINT_CAT_LOG    = 'log';
  /// <summary>Sanitizer category of TAINT_RULE_FMT (v167 RC-G5).</summary>
  TAINT_CAT_FMT      = 'fmt';
  /// <summary>Sanitizer category of TAINT_RULE_REDIRECT (v167 RC-G5).</summary>
  TAINT_CAT_REDIRECT = 'redirect';
  /// <summary>Sanitizer category of TAINT_RULE_REGEX (v167 RC-G5).</summary>
  TAINT_CAT_REGEX    = 'regex';
  /// <summary>Sanitizer category of TAINT_RULE_SSRF (v169 SONAR-3).</summary>
  TAINT_CAT_SSRF     = 'ssrf';
  /// <summary>Sanitizer category of TAINT_RULE_SQL.</summary>
  TAINT_CAT_SQL   = 'sql';
  /// <summary>Sanitizer category of TAINT_RULE_CMD.</summary>
  TAINT_CAT_CMD   = 'cmd';
  /// <summary>2.3 sanitizer category: argument quoting (QuoteArg). It stops TAINT_RULE_CMD only at a sink marked
  /// no_shell whose call text, and the text of the sanitizer's own line, start no shell (cmd /c, powershell).</summary>
  /// <remarks>A bare name in this category also matches a resolved PROJECT routine of that name: the quoting routine is
  /// normally the project's own, and is trusted by name, not by what its body does.</remarks>
  TAINT_CAT_ARGV  = 'argv';
  /// <summary>Sanitizer category of TAINT_RULE_PATH.</summary>
  TAINT_CAT_PATH  = 'path';
  /// <summary>Sanitizer category that stops every rule (StrToInt and friends).</summary>
  TAINT_CAT_ALL   = 'all';
  /// <summary>Every taint finding's message starts with this text (distinguishes it from the
  /// local shape rules in text and SARIF).</summary>
  TAINT_MSG_PREFIX = 'Tainted data reaches';
  /// <summary>2.4 FPFIX24-5B: the default source profile -- every catalogued source is attacker data.</summary>
  TAINT_PROFILE_STRICT = 'strict';
  /// <summary>2.4 FPFIX24-5B: the opt-in desktop source profile -- the "local" source rows (command line,
  /// environment, own registry / INI, dialog and dropped file names) are trusted.</summary>
  TAINT_PROFILE_DESKTOP = 'desktop';

type
  /// <summary>One SOURCE catalogue row (rules\taint-sources.json "sources"[]).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.TaintRules.pas) ?, DRagLint.Lint.TaintRules.AppendSources (DRagLint.Lint.TaintRules.pas), DRagLint.Lint.TaintRules.SourceTitle (DRagLint.Lint.TaintRules.pas) ?, DRagLint.Lint.TaintRules.TTaintRules.LoadConfig (DRagLint.Lint.TaintRules.pas) ?, DRagLint.Lint.TaintRules.TTaintWalker.Trusts (DRagLint.Lint.TaintRules.pas) ? (+5 more)</para>
  /// <para>Used in units: DRagLint.Lint.TaintRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTaintSourceEntry = record
    /// <summary>Unique id ("disable" key).</summary>
    Id        : string ;
    /// <summary>Qualified or bare name of the call / read member.</summary>
    Name      : string ;
    /// <summary>'call' (the call's result is tainted) or 'read' (the member read is).</summary>
    Kind      : string ;
    /// <summary>'certain' or 'weak'.</summary>
    Confidence: string ;
    /// <summary>False = off unless second_order. No shipped row is False since 1.68 (G-73: the
    /// TField / TDataSet database-column rows are ON by default); a config row may still be.</summary>
    Enabled   : Boolean;
    /// <summary>Free text.</summary>
    Note      : string ;
    /// <summary>TAINT_CAT_SQL / _CMD / _PATH values this source is attacker data for; empty =
    /// every rule. Under a rule whose category is not listed the value is trusted: the
    /// branch stops clean, as at a sanitizer.</summary>
    Categories: TArray<string>;
    /// <summary>Argument lists (as written, trimmed, compared case-insensitively) that make a
    /// 'call' source trusted: `0` for ParamStr (the module path), `'APPDATA'` for
    /// GetEnvironmentVariable (an OS known folder). Empty = every call is a source.</summary>
    TrustedArgs: TArray<string>;
    /// <summary>2.3 TAINTREG23, JSON host_args: argument lists (as TrustedArgs) that name the HOST environment the
    /// tool runs in (`'BDS'`, the RAD Studio root); trusted only under HostCategories.</summary>
    HostArgs   : TArray<string>;
    /// <summary>2.3 TAINTREG23, JSON host_keys: case-insensitive regexes over the registry key a registry-read
    /// source opens (the OpenKey / OpenKeyReadOnly argument in the same routine: a literal or a string constant
    /// of the unit) under HKEY_CURRENT_USER; a routine that opens only such keys reads the host's own settings
    /// and is trusted under HostCategories. Any other root, key, or no OpenKey keeps the source.</summary>
    HostKeys   : TArray<string>;
    /// <summary>2.3 TAINTREG23, JSON host_categories: the rules HostArgs / HostKeys trust the value for; empty =
    /// path and regex. Every other rule still treats the value as a source.</summary>
    HostCategories: TArray<string>;
    /// <summary>JSON remote: the value comes from another machine and can hold line breaks;
    /// TAINT_RULE_MAIL reads only these sources.</summary>
    Remote     : Boolean;
    /// <summary>2.4 FPFIX24-5B, JSON local: the invoking user chose the value with their own rights (command
    /// line, environment, own registry / INI, a dialog or dropped file name); TAINT_PROFILE_DESKTOP drops the
    /// row. Never True together with Remote. Under the strict profile a path sink that only such rows
    /// reach is reported as a hint (2.8).</summary>
    Local      : Boolean;
    /// <summary>2.8 PREC28-B, JSON own_categories: the rules under which the value counts as Local (hint) although the
    /// row is not local: text typed into a control, under TAINT_CAT_PATH. The profiles do not look at it.</summary>
    OwnCategories: TArray<string>;
  end;

  /// <summary>One SINK catalogue row (rules\taint-sinks.json "sinks"[]).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.TaintRules.pas) ?, DRagLint.Lint.TaintRules.AppendSinks (DRagLint.Lint.TaintRules.pas), DRagLint.Lint.TaintRules.SinkShapeMatches (DRagLint.Lint.TaintRules.pas) ?, DRagLint.Lint.TaintRules.TTaintRules.LoadConfig (DRagLint.Lint.TaintRules.pas) ?, DRagLint.V156.TAINTEXC.TExcRun.AddSink (DRagLint.V156.TAINTEXC.pas) (+8 more)</para>
  /// <para>Used in units: DRagLint.Lint.TaintRules, DRagLint.V156.TAINTEXC</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTaintSinkEntry = record
    /// <summary>Unique id ("disable" key).</summary>
    Id            : string ;
    /// <summary>One of the TAINT_RULE_* ids.</summary>
    Rule          : string ;
    /// <summary>Leaf name of the call or written member.</summary>
    Name          : string ;
    /// <summary>'call' or 'write'.</summary>
    Kind          : string ;
    /// <summary>0-based argument positions that must not be tainted; empty for 'write'.</summary>
    Args          : TArray<Integer>;
    /// <summary>Required suffix of refs.receiver_text ('' = any).</summary>
    ReceiverSuffix: string ;
    /// <summary>Owning type the resolved target must be or descend from ('' = any; bare
    /// entries also match unresolved calls).</summary>
    TypeName      : string ;
    /// <summary>JSON proven: True = the receiver's type must be known to be TypeName; a receiver of
    /// unknown type is no match (default False: it matches by name, reported weak).</summary>
    Proven        : Boolean;
    /// <summary>JSON unless_mentions: no sink in a routine whose code names this identifier ('' = always a sink).</summary>
    UnlessMentions: string ;
    /// <summary>JSON harmless_mention (2.9): a regex of the mentions UnlessMentions does not count ('' = every mention counts).</summary>
    HarmlessMention: string;
    /// <summary>JSON braces (2.9): True = the text goes into a FireDAC escape that ends at the first closing brace, so quote
    /// doubling does not clean it.</summary>
    Braces        : Boolean;
    /// <summary>JSON remote_only (2.9): True = only a source marked remote counts.</summary>
    RemoteOnly    : Boolean;
    /// <summary>'CWE-89' etc.</summary>
    Cwe           : string ;
    /// <summary>JSON safe_last_arg: a call whose last argument is written exactly so is no sink ('' = no such form).</summary>
    SafeLastArg   : string ;
    /// <summary>JSON args_match: a regex the call's argument list must match ('' = any arguments).</summary>
    ArgsMatch     : string ;
    /// <summary>JSON no_shell (2.3): True = the call takes an argv command line no shell parses (CreateProcess), so an
    /// "argv" sanitizer (argument quoting) clears it unless the command line itself starts a shell (cmd /c, powershell).</summary>
    NoShell       : Boolean;
    /// <summary>JSON signature: a regex the declaration of the routine holding the site must match ('' = any
    /// routine; required by the 'outparam' and 'result' kinds).</summary>
    Signature     : string ;
  end;

  /// <summary>One PROPAGATOR row (rules\taint-propagators.json "propagators"[]).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.TaintRules.pas) ?, DRagLint.Lint.TaintRules.AppendPropagators (DRagLint.Lint.TaintRules.pas), DRagLint.Lint.TaintRules.TTaintRules.LoadConfig (DRagLint.Lint.TaintRules.pas) ?, DRagLint.Lint.TaintRules.TTaintWalker.EvalArgOut (DRagLint.Lint.TaintRules.pas) ?, DRagLint.Lint.TaintRules.TTaintWalker.EvalRef (DRagLint.Lint.TaintRules.pas) ?</para>
  /// <para>Used in units: DRagLint.Lint.TaintRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTaintPropagatorEntry = record
    /// <summary>Qualified or bare routine name.</summary>
    Name    : string ;
    /// <summary>0-based argument positions whose taint flows on; -1 = every argument.</summary>
    Args    : TArray<Integer>;
    /// <summary>'result', 'receiver' or 'outparam'.</summary>
    ToSlot  : string ;
    /// <summary>The outparam position when ToSlot = 'outparam'; else -1.</summary>
    OutIndex: Integer;
  end;

  /// <summary>One SANITIZER row (rules\taint-propagators.json "sanitizers"[]).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.TaintRules.pas) ?, DRagLint.Lint.TaintRules.AppendPropagators (DRagLint.Lint.TaintRules.pas), DRagLint.Lint.TaintRules.TTaintRules.LoadConfig (DRagLint.Lint.TaintRules.pas) ?, DRagLint.Lint.TaintRules.TTaintWalker.ArgvQuoted (DRagLint.Lint.TaintRules.pas) ?, DRagLint.Lint.TaintRules.TTaintWalker.EvalRef (DRagLint.Lint.TaintRules.pas) ?</para>
  /// <para>Used in units: DRagLint.Lint.TaintRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTaintSanitizerEntry = record
    /// <summary>Qualified or bare routine name.</summary>
    Name     : string ;
    /// <summary>TAINT_CAT_* values this sanitizer stops.</summary>
    Sanitizes: TArray<string>;
  end;

  /// <summary>The merged taint configuration: built-in catalogues plus the `taint`
  /// object of the lint config (see the unit remarks for the JSON shape).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.TaintRules.pas) ?, DRagLint.Lint.TaintRules.AppendSinks (DRagLint.Lint.TaintRules.pas) ?, DRagLint.Lint.TaintRules.AppendSources (DRagLint.Lint.TaintRules.pas) ?, DRagLint.Lint.TaintRules.TTaintConfig.Defaults (DRagLint.Lint.TaintRules.pas), DRagLint.Lint.TaintRules.TTaintRules.LoadConfig (DRagLint.Lint.TaintRules.pas) (+11 more)</para>
  /// <para>Used in units: DRagLint.Lint.TaintRules, DRagLint.V156.TAINTEXC</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTaintConfig = record
    /// <summary>Merged sources (disabled ones removed).</summary>
    Sources         : TArray<TTaintSourceEntry>;
    /// <summary>Merged sinks.</summary>
    Sinks           : TArray<TTaintSinkEntry>;
    /// <summary>Merged propagators.</summary>
    Propagators     : TArray<TTaintPropagatorEntry>;
    /// <summary>Merged sanitizers.</summary>
    Sanitizers      : TArray<TTaintSanitizerEntry>;
    /// <summary>JSON max_depth: walk depth safety cap (default 16).</summary>
    MaxDepth        : Integer;
    /// <summary>JSON lib_depth: hops inside the library store (default 4).</summary>
    LibDepth        : Integer;
    /// <summary>JSON max_rounds: fixpoint re-query rounds for a key on a cycle (default 4).</summary>
    MaxRounds       : Integer;
    /// <summary>JSON follow_ambiguous: follow 'ambiguous' call edges (default False).</summary>
    FollowAmbiguous : Boolean;
    /// <summary>JSON weak_receiver_regex: an unresolved `.Text` read on a receiver matching it
    /// (case-insensitive) is a weak source (default
    /// '(Edit|edt|Memo|mmo|Combo|cbo|cmb|Input|Query|Param)').</summary>
    WeakReceiverRegex: string;
    /// <summary>JSON weak_severity_drop: a weak finding is one severity lower (default True).</summary>
    WeakSeverityDrop: Boolean;
    /// <summary>JSON max_paths_per_sink: accepted for old configs and IGNORED since 1.52 (TAINTDEDUP):
    /// a sink site reports one finding and keeps every path (TLintFinding.Paths).</summary>
    MaxPathsPerSink : Integer;
    /// <summary>JSON second_order: enable Enabled=False sources (default False). Since 1.68 it only
    /// matters for config rows that say "enabled": false; turn the database-column sources off with
    /// "disable": ["db-field-asstring", ...].</summary>
    SecondOrder     : Boolean;
    /// <summary>2.4 FPFIX24-5B, JSON profile: TAINT_PROFILE_STRICT (default) or TAINT_PROFILE_DESKTOP (LoadConfig
    /// drops every source row with Local = True). The last override naming it wins.</summary>
    Profile         : string;
    /// <summary>The defaults above with EMPTY catalogues (LoadConfig fills them from rules\taint-*.json).</summary>
    /// <returns>A config with every scalar at its documented default.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.TaintRules.TTaintRules.LoadConfig (DRagLint.Lint.TaintRules.pas)</para>
    /// <para>Calls: Default</para>
    /// <para>Returns: Default(TTaintConfig)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Defaults: TTaintConfig; static;
  end;

  /// <summary>Counters for the DRAGLINT_DEBUG / DRAGLINT_PROFILE stderr line
  /// `taint: sinks N, keys N, rows read N, library hops N, hits N, partial keys N, depth caps N, N ms`.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.TaintRules.pas) ?, DRagLint.CLI.LintRun.RunTaintRules (DRagLint.CLI.LintRun.pas) ?, DRagLint.Lint.TaintRules.TTaintRules.Check/5 (DRagLint.Lint.TaintRules.pas) ?, DRagLint.Lint.TaintRules.TTaintRules.Check/6 (DRagLint.Lint.TaintRules.pas), DRagLint.V156.TAINTEXC.TExcRun.Execute (DRagLint.V156.TAINTEXC.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.LintRun, DRagLint.Lint.TaintRules, DRagLint.V156.TAINTEXC</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTaintStats = record
    /// <summary>Sink sites examined (one per site and rule).</summary>
    Sinks      : Integer;
    /// <summary>Memo keys (routine, slot) evaluated.</summary>
    Keys       : Integer;
    /// <summary>data_flows rows read.</summary>
    RowsRead   : Integer;
    /// <summary>Hops taken inside the library store.</summary>
    LibraryHops: Integer;
    /// <summary>Source hits found (before the per-sink path cap).</summary>
    Hits       : Integer;
    /// <summary>Sinks whose answer is partial (a cap or max_rounds was reached).</summary>
    PartialKeys: Integer;
    /// <summary>Evaluations cut at the walk-depth guard (TAINT_EVAL_DEPTH_CAP memo keys in flight
    /// plus nested row evaluations): that branch answers "unknown" (no hit), never a stack overflow.</summary>
    DepthCaps  : Integer;
    /// <summary>2.1 N26: store reads of data_flows rows -- one per file of the scope (the prefetch)
    /// plus one per routine read outside it (library, a non-SQLite store). Before 2.1 this was one per
    /// routine and kind asked.</summary>
    RowQueries : Integer;
    /// <summary>2.1 N26B: data_flows queries the exception check's inner walk made (0 once it reads through the
    /// outer walk's cache; before N26B it read every file again).</summary>
    ExcQueries : Integer;
    /// <summary>2.1 N26B: wall time of the exception check (inside ElapsedMs).</summary>
    ExcMs      : Int64;
    /// <summary>Wall time of Check.</summary>
    ElapsedMs  : Int64  ;
    /// <summary>True when the project store has no data_flows table, or the table is empty
    /// over a multi-file scope (indexed before extractor 1.26.0): the caller prints ONE
    /// stale-index note; no findings.</summary>
    StaleIndex : Boolean;
    /// <summary>The stats as the one stderr line the CLI prints under DRAGLINT_DEBUG.</summary>
    /// <returns>`taint: sinks N, keys N, rows read N, library hops N, hits N, partial keys N, depth caps N, row queries N, N ms`.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.RunTaintRules (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: System.SysUtils.Format/2</para>
    /// <para>Reads: Sinks, Keys, RowsRead, LibraryHops, Hits, PartialKeys, DepthCaps, RowQueries (+3 more)</para>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ToLine: string;
  end;

  /// <summary>The store reads a taint walk repeats, kept so a second walk over the same stores
  /// (the exception-taint check's inner walk) does not read them again.</summary>
  /// <remarks>
  /// Holds only answers of read-only stores that do not depend on the taint configuration (symbols,
  /// ancestors, callers, file paths and lines, per-file references, call edges, data_flows rows);
  /// the walker's memo, sites and catalogue indexes stay per walker. Created by TTaintRules.Check,
  /// lent to the inner walk, freed with the check. Not thread-safe.
  /// </remarks>
  TTaintReadCache = class
  private
    FSyms : TDictionary<Int64, TSymbol>;
    FChildSyms : TDictionary<string, TSymbol>;
    FAncestors : TDictionary<string, TArray<TTypeAncestor>>;
    FDescNames : TDictionary<string, TArray<string>>;
    FExactSyms : TDictionary<string, TArray<TSymbol>>;
    FCallersOf : TDictionary<Int64, TArray<TResolvedCaller>>;
    FFieldWrites : TDictionary<string, TArray<TDataFlowRow>>;
    FGlobalWrites : TDictionary<string, TArray<TDataFlowRow>>;
    FPaths : TDictionary<string, string>;
    FLines : TDictionary<string, TArray<string>>;
    FRefFiles : TObjectDictionary<Int64, TDictionary<Int64, TArray<TReference>>>;
    FEdges : TDictionary<string, TArray<TCallEdge>>;
    FEdgeRoutines : TDictionary<string, Boolean>;
    FRoutineRows : TDictionary<string, TArray<TDataFlowRow>>;
    FFileRows : TDictionary<Int64, TArray<TDataFlowRow>>;
  public
    /// <summary>Symbols by id * 2 + store.</summary>
    property Syms : TDictionary<Int64, TSymbol> read FSyms;
    /// <summary>Child symbols by store, parent and name.</summary>
    property ChildSyms : TDictionary<string, TSymbol> read FChildSyms;
    /// <summary>Transitive ancestors by store and class id.</summary>
    property Ancestors : TDictionary<string, TArray<TTypeAncestor>> read FAncestors;
    /// <summary>Descendant names by store and class name.</summary>
    property DescNames : TDictionary<string, TArray<string>> read FDescNames;
    /// <summary>Symbols by store and exact name.</summary>
    property ExactSyms : TDictionary<string, TArray<TSymbol>> read FExactSyms;
    /// <summary>Resolved callers by target id.</summary>
    property CallersOf : TDictionary<Int64, TArray<TResolvedCaller>> read FCallersOf;
    /// <summary>Field writers by store, name and owners.</summary>
    property FieldWrites : TDictionary<string, TArray<TDataFlowRow>> read FFieldWrites;
    /// <summary>Global writers by store and name.</summary>
    property GlobalWrites : TDictionary<string, TArray<TDataFlowRow>> read FGlobalWrites;
    /// <summary>File paths by store and file id.</summary>
    property Paths : TDictionary<string, string> read FPaths;
    /// <summary>Source lines by store and file id.</summary>
    property Lines : TDictionary<string, TArray<string>> read FLines;
    /// <summary>References of a file by site, per file key.</summary>
    property RefFiles : TObjectDictionary<Int64, TDictionary<Int64, TArray<TReference>>> read FRefFiles;
    /// <summary>Call edges by store and reference id.</summary>
    property Edges : TDictionary<string, TArray<TCallEdge>> read FEdges;
    /// <summary>Enclosing routines whose edges are loaded.</summary>
    property EdgeRoutines : TDictionary<string, Boolean> read FEdgeRoutines;
    /// <summary>data_flows rows per routine and kind, as RowsOf answers.</summary>
    property RoutineRows : TDictionary<string, TArray<TDataFlowRow>> read FRoutineRows;
    /// <summary>All rows of the project routines of the prefetched files, by symbol id.</summary>
    property FileRows : TDictionary<Int64, TArray<TDataFlowRow>> read FFileRows;
    /// <summary>Constructor: creates the empty dictionaries.</summary>
    constructor Create;
    /// <summary>Frees the dictionaries.</summary>
    destructor Destroy; override;
  end;

  /// <summary>The three taint rules over a store's data_flows facts.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.LintRun.FinalizeAndOutput.RulesNotEvaluableHere (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.RunTaintRules (DRagLint.CLI.LintRun.pas), DRagLint.V156.TAINTEXC.TExcRun.Execute (DRagLint.V156.TAINTEXC.pas), DRagLint.V156.TAINTEXC.TV156TaintExc.Check (DRagLint.V156.TAINTEXC.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun, DRagLint.V156.TAINTEXC</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTaintRules = class
    public
      /// <summary>Builds the merged configuration: the three built-in catalogues of
      /// ARulesDir, then each `taint` override object in order (additive lists, scalar
      /// overrides, "disable" applied last).</summary>
      /// <param name="ARulesDir">The rules directory; '' = &lt;exe-dir&gt;\rules (the same default
      /// TRuleCatalog.BuildCatalog uses).</param>
      /// <param name="AOverrides">JSON texts of `taint` objects (TLintConfig.TaintJson), applied in
      /// order; may be empty.</param>
      /// <returns>Defaults plus every merged entry; sources with "enabled": false are kept only
      /// when second_order is True; under profile "desktop" the "local" sources are dropped.</returns>
      /// <exception cref="ELintConfigError">A catalogue or override is not a JSON object, a
      /// sink names a rule that is not one of the TAINT_RULE_* ids, a "profile" is neither
      /// "strict" nor "desktop", or a source is both "local" and "remote".</exception>
      /// <remarks>
      /// A MISSING catalogue file is not an error (a dev tree without rules\) but prints
      /// ONE stderr note per process naming it, so an empty catalogue never reads as a clean
      /// run.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.RunTaintRules (DRagLint.CLI.LintRun.pas), DRagLint.V156.TAINTEXC.TV156TaintExc.Check (DRagLint.V156.TAINTEXC.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadSettings, DRagLint.Core.RuleFiles.RuleDataFile, DRagLint.Lint.TaintRules.AppendEntries, DRagLint.Lint.TaintRules.ApplyScalars, DRagLint.Lint.TaintRules.InStrs, DRagLint.Lint.TaintRules.ParseObject, DRagLint.Lint.TaintRules.TTaintConfig.Defaults, System.StrUtils.IfThen, System.SysUtils.SameText/2, Writeln</para>
      /// <para>Returns: TTaintConfig.Defaults</para>
      /// <para>Complexity: 13 (cyclomatic, outer body), 83 lines (full implementation)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadSettings"/>
      /// <seealso cref="DRagLint.Core.RuleFiles.RuleDataFile"/>
      /// <seealso cref="DRagLint.Lint.TaintRules.AppendEntries"/>
      /// <seealso cref="DRagLint.Lint.TaintRules.ApplyScalars"/>
      /// <seealso cref="DRagLint.Lint.TaintRules.InStrs"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function LoadConfig(const ARulesDir: string; const AOverrides: TArray<string>): TTaintConfig; static;
      /// <summary>The rules an engine without its taint catalogue cannot evaluate: a finding they do not report proves nothing.</summary>
      /// <returns>Every rule of this unit when a catalogue file is missing beside the exe (rules\taint-*.json); nil when all are there.</returns>
      class function RulesWithoutCatalogue: TArray<string>; static;
      /// <summary>Finds every taint path into a catalogued sink inside the scope files.</summary>
      /// <param name="AStore">The project store (must not be nil).</param>
      /// <param name="ALibStore">The library store the lint path already opened, or nil (library
      /// routines are then never walked; catalogued names still match by name).</param>
      /// <param name="AScopeFileIds">files.id of the files being linted (sinks are searched only
      /// there; the walk may leave the scope and the project).</param>
      /// <param name="ACfg">The merged configuration.</param>
      /// <param name="AStats">Counters for the trace line; zeroed on entry.</param>
      /// <returns>ONE finding per sink site and rule (file, line, col, rule; TAINTDEDUP 1.52) -- the
      /// best path (certain before weak, then shortest) in Message and Path, the message ending
      /// "(N sources, M paths)" and Paths holding every distinct path when more than one reached it --
      /// RuleId one of TAINT_RULE_*, Message starting with TAINT_MSG_PREFIX, Path = source
      /// -> hops -> sink, SymbolName = the sink's routine.</returns>
      /// <remarks>
      /// Read-only on both stores. A store without data_flows (HasDataFlows False)
      /// returns nil with AStats.StaleIndex True. Memoised per (rule category, routine, slot)
      /// for the whole call, so a lint-all run is one demand-driven fixpoint; a key met again
      /// while on the stack answers its partial set and the sink is re-queried up to
      /// ACfg.MaxRounds times until nothing grows (AStats.PartialKeys counts sinks still
      /// growing at the cap). Not thread-safe.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.RunTaintRules (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: DRagLint.Lint.TaintRules.TTaintRules.Check/6</para>
      /// <para>Returns: Check(AStore, ALibStore, AScopeFileIds, ACfg, AStats, nil)</para>
      /// <para>Overload 1 of 2</para>
      /// <para>Directives: overload; static</para>
      /// <seealso cref="DRagLint.Lint.TaintRules.TTaintRules.Check"/>
      /// <seealso cref="DRagLint.Lint.TaintRules.TTaintRules.LoadConfig"/>
      /// <seealso cref="DRagLint.Lint.TaintRules.TTaintRules.RulesWithoutCatalogue"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function Check(const AStore, ALibStore: ISymbolStore; const AScopeFileIds: TArray<Int64>;
                           const ACfg: TTaintConfig; out AStats: TTaintStats): TArray<TLintFinding>; overload; static;
      /// <summary>As Check, over store reads held in ACache (the exception check's inner walk).</summary>
      /// <param name="AStore">The project store (must not be nil), as in the first overload.</param>
      /// <param name="ALibStore">The library store, or nil, as in the first overload.</param>
      /// <param name="AScopeFileIds">files.id of the files being linted, as in the first overload.</param>
      /// <param name="ACfg">The merged configuration.</param>
      /// <param name="AStats">Counters for the trace line; zeroed on entry.</param>
      /// <param name="ACache">Cache of the outer walk; not owned; nil = a private cache.</param>
      /// <returns>The findings, as the first overload returns them.</returns>
      class function Check(const AStore, ALibStore: ISymbolStore; const AScopeFileIds: TArray<Int64>;
                           const ACfg: TTaintConfig; out AStats: TTaintStats; const ACache: TTaintReadCache): TArray<TLintFinding>; overload; static;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Core.Encoding, DRagLint.Core.RuleFiles, DRagLint.Core.TextBlocks,
  DRagLint.V156.TAINTEXC  // dl:ok circular-uses@d430 -- REVIEWED LINTFIX-B 2026-11-27 (re-stamped): implementation-only cycle by design (v156 plan settlement, PLAN-HPS 7); see the matching marker in DRagLint.V156.TAINTEXC
  , System.Generics.Defaults
  , System.Math
  , System.JSON
  , System.IOUtils
  , System.StrUtils
  , System.Diagnostics
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , FireDAC.Comp.Client
  , DRagLint.Lint.Config
  , DRagLint.Lint.RefTypeRules
  , DRagLint.Lint.InReach
  , DRagLint.V312.MemberPath
  , DRagLint.Storage.SQLite
  , DRagLint.Report.Deps
  ;

type
  PDataFlowRow    = ^TDataFlowRow;
  PTaintSinkEntry = ^TTaintSinkEntry;

const
  STORE_PROJECT  = 0;
  STORE_LIB      = 1;
  HIT_CAP        = 32;   { distinct source sites kept per memo key }
  DEFAULT_DEPTH  = 16;
  DEFAULT_LIB    = 4;
  DEFAULT_ROUNDS = 4;
  DEFAULT_PATHS  = 3;
  { memo keys in flight + nested EvalRows calls on one walk: every evaluator
    recursion passes through one of the two, so this bounds the native stack
    whatever max_depth is configured to }
  TAINT_EVAL_DEPTH_CAP = 256;
  SITE_REPEATS = 64; { incomplete answers of one value site in one round before the last of them is used again (EvalRows) }
  SEV_ERROR      = 'error';
  SEV_WARNING    = 'warning';
  SEV_INFO       = 'info';
  SEV_HINT       = 'hint';
  { 1.68 FP151-5: an existence test on one identifier (FileExists / DirectoryExists /
    TFile.Exists / TDirectory.Exists of X); group 1 = X }
  EXISTS_GUARD_RX = '\b(?:FileExists|DirectoryExists|T(?:File|Directory)\s*\.\s*Exists)\s*\(\s*([A-Za-z_]\w*)\s*\)';
  { a test that a path stays inside a folder; the groups name the tested value. A prefix that is a literal
    (S.StartsWith('tmp')) proves nothing and does not match. The value may stand inside the call that resolves its '..' parts. }
  FULL_PATH_CALL_RX = '(?:ExpandFileName|TPath\s*\.\s*GetFullPath)\s*\(\s*([A-Za-z_]\w*)\s*\)';
  FOLDER_GUARD_RX = '\b([A-Za-z_]\w*)\s*\.\s*(?:(?:ToLower|ToUpper)(?:\(\))?\s*\.\s*)?StartsWith\s*\(\s*[^''\s]'
    + '|\b' + FULL_PATH_CALL_RX + '\s*\.\s*(?:(?:ToLower|ToUpper)(?:\(\))?\s*\.\s*)?StartsWith\s*\(\s*[^''\s]'
    + '|\b(?:Ansi)?Starts(?:Text|Str)\s*\(\s*[^''\s][^;]*,\s*' + FULL_PATH_CALL_RX + '\s*\)'
    + '|\b(?:Ansi)?Starts(?:Text|Str)\s*\(\s*[^''\s][^;]*,\s*([A-Za-z_]\w*)\s*\)'
    + '|\b(?:Ansi)?Pos\s*\(\s*[^''\s][^;]*,\s*([A-Za-z_]\w*)\s*\)\s*=\s*1\b'
    + '|\bSame(?:Text|Str|FileName)\s*\(\s*Copy\s*\(\s*([A-Za-z_]\w*)\s*,\s*1\s*,'
    + '|\bHasValidFileNameChars\s*\(\s*([A-Za-z_]\w*)'
    + '|\b\w*(?:Inside|Within|IsSafe|SubPath|SubFolder|SubDir|Traversal)\w*\s*\(([^;]*)\)';
  { a test for the parent folder text '..'; read on the raw line, because CodeOnly blanks literals }
  DOTDOT_GUARD_RX = '\b([A-Za-z_]\w*)\s*\.\s*(?:Contains|IndexOf)\s*\(\s*''[\\/]?\.\.[\\/]?'''
    + '|\b(?:Ansi)?Pos\s*\(\s*''[\\/]?\.\.[\\/]?''\s*,\s*([A-Za-z_]\w*)'
    + '|\b(?:Ansi)?Contains(?:Text|Str)\s*\(\s*([A-Za-z_]\w*)\s*,\s*''[\\/]?\.\.[\\/]?''';
  { `V := ..`, `var V := ..`, `var V: T := ..` at the start of a line; group 1 = V }
  ANY_ASSIGN_RX = '^\s*(?:var\s+)?([A-Za-z_]\w*)(?:\s*:\s*[\w.<>]+)?\s*:=';
  { a variable named in an expression: no member, called routine, type qualifier or keyword }
  VALUE_RX = '(?<![\w.])(?!T[A-Z]\w*\s*\.)(?!(?i:not|and|or|xor|nil|True|False|if|then|else|div|mod|as|is|in|shl|shr|do|begin|end|Self)\b)[A-Za-z_]\w*\b(?!\s*\()';
  { a line break named in code (literals are blanked), and a line that looks for one or replaces one }
  BREAK_RX = '#(?:13|10|\$0?[DA])(?![0-9A-Fa-f])|\bsLineBreak\b|\bCR\b|\bLF\b|\bCRLF\b|\bEOL\b';
  BREAK_TEST_RX = '\b(?:StringReplace|ReplaceStr|ReplaceText|Replace|Pos|AnsiPos|Contains|ContainsStr|ContainsText'
    + '|ContainsAny|IndexOf|IndexOfAny|CharInSet|Split|SplitString|Remove)\b|\bin\s*\[';
  { 2.3 TAINT23: a command line that starts a shell, which parses quoted text again (cmd /c, cmd /k, powershell, pwsh,
    %COMSPEC%): argument quoting is no sanitizer there }
  SHELL_START_RX = '\bcmd(?:\.exe)?["'']?\s+/[ck]\b|\bpowershell\b|\bpwsh\b|\bcomspec\b';
  { 1.68 FP151-5: `V := ...` at the start of a line; group 1 = V }
  ASSIGN_LHS_RX   = '^\s*([A-Za-z_]\w*)\s*:=';
  CONF_CERTAIN   = 'certain';
  CONF_WEAK      = 'weak';
  KIND_CALL      = 'call';
  KIND_READ      = 'read';
  KIND_WRITE     = 'write';
  SLOT_RESULT    = 'result';
  SLOT_OUTPARAM  = 'outparam';
  { 2.3 TAINTREG23: TSummary.PVia entries -- a call whose body cannot be judged, and the result slot }
  VIA_UNKNOWN    = '?';
  VIA_RESULT     = 'r';
  { 2.3 TAINTREG23: the registry a TRegistry reads when no RootKey is set, and the keys it opens }
  HOST_ROOT_KEY  = 'HKEY_CURRENT_USER';
  HOST_ROOT_RX   = '\bRootKey\s*:=\s*([\w.]+)';
  HOST_OPEN_RX   = '\bOpenKey(?:ReadOnly)?\s*\(\s*(''(?:[^'']|'''')*''|[\w.]+)';
  FILE_SOURCES   = 'taint-sources.json';
  FILE_SINKS     = 'taint-sinks.json';
  FILE_PROPS     = 'taint-propagators.json';
  WEAK_TEXT_LEAF = 'Text';
  REF_TYPE_USE   = 'type_use';
  DIR_OVERRIDE   = 'override';
  { v167 RC-G5: the CWE texts of the three new rules (rule default and sink-row cwe alike) }
  CWE_TEXT_FMT      = 'CWE-134 uncontrolled format string';
  CWE_TEXT_REDIRECT = 'CWE-601 open redirect';
  CWE_TEXT_REGEX    = 'CWE-1333 regular-expression injection';
  CWE_TEXT_SSRF     = 'CWE-918 server-side request forgery';
  CWE_ID_LOGGED     = 'CWE-532';
  CWE_TEXT_LOGGED   = CWE_ID_LOGGED + ' credential written to a log';
  { v200 SEC-012: a name that ends in a credential word }
  CRED_NAME_RX    = '(password|passwd|pwd|passphrase|secret|(api|private)_?key|(auth|access|refresh|bearer|session|api)_?token)\d*$';
  { ... but says the value is protected; also the name of a call, or of the type it is called on, that protects it }
  CRED_CLEAN_RX   = 'encrypt|hash|mask|cipher|digest|redact|obfus|hmac|sha\d|md5';
  { a routine that works ON a credential and returns something else (a message, a status) }
  CRED_VERB_RX    = '^(check|valid|verify|is|has|set|change|reset|save|store|update|clear|test|confirm|delete|remove)';
  { a control by its name prefix: only its text is a credential, not the control }
  CRED_CONTROL_RX = '^F?(?i:ed|edt|edit|txt|lbl|btn|chk|cb|pnl|cx|gb)(?=[A-Z_])';
  TEXT_TYPE_RX    = '^(\w+\.)*(string|ansistring|unicodestring|widestring|utf8string|rawbytestring|shortstring|pchar|pwidechar|pansichar|variant|olevariant)\b';
  { a parameter or field that can carry text onward (the array of const of a Format wrapper, a string list) }
  CARRIER_TYPE_RX = '^(array|(\w+\.)*(tarray|tstrings|tstringlist|tstringbuilder)\b)';
  { a database connection or its transaction, by the name of the type }
  CONNECTION_TYPE_RX = '^:?\s*(\w+\.)*T\w*(Connection|Database|Transaction)\s*$';
  { units a call of a like-named RTL routine may be qualified with }
  RTL_UNIT_RECEIVERS: array[0..3] of string = ('System', 'SysUtils', 'System.SysUtils', 'System.StrUtils');
  TEXT_MEMBERS: array[0..7] of string = ('Text', 'EditText', 'EditValue', 'Value', 'AsString', 'AsWideString', 'AsAnsiString',
    'AsVariant');
  { a value read by key, in the source line from the read on: group 1 = the argument list, group 2 = the member read from it }
  KEYED_READ_RX   = '^(?:FieldByName|ParamByName|Values|ReadString)\s*[\(\[]((?:''[^'']*''|[^''\)\]])*)[\)\]]\s*(?:\.\s*(\w+))?';
  KEYED_OBJECTS: array[0..1] of string = ('FieldByName', 'ParamByName');
  LITERAL_RX      = '''([^'']*)''';
  { `Name :=` / `Name: string :=` right before a value; group 1 = the name }
  ASSIGNED_TO_RX  = '([A-Za-z_]\w*)\s*(?::\s*[\w.]+\s*)?:=\s*(?:[\w.]+\.)?$';
  CWE_TEXT_MAIL     = 'CWE-93 mail header injection: remove line breaks first';
  CWE_TEXT_ALGO     = 'CWE-327 algorithm chosen by the caller: pick it from a fixed list';
  CWE_TEXT_CERT     = 'CWE-295 certificate check decided by the caller';
  CWE_TEXT_RESOURCE = 'CWE-99 resource named by the caller: open it from a fixed list';
  { 2.2 CRYPTOSINK: the sink kinds that judge the routine's own out parameter / Result }
  KIND_OUTPARAM  = 'outparam';
  KIND_RESULT    = 'result';
  { the ordinal types a cast to keeps a number a number (c3 of EvalRef) }
  ORDINAL_CASTS: array[0..14] of string = ('Byte', 'Word', 'Cardinal', 'LongWord', 'DWORD', 'Integer', 'LongInt',
    'ShortInt', 'SmallInt', 'Int64', 'UInt64', 'NativeInt', 'NativeUInt', 'Boolean', 'LongBool');

var
  GMissingNoted: Boolean = False;

type
  { 2.1 N26: a call site of a routine's 'arg' rows -- the key ArgRowsAt groups them by. }
  TArgSite = record
    FileId: Int64;
    Line  : Integer;
    Col   : Integer;
    class function Make(AFileId: Int64; ALine, ACol: Integer): TArgSite; static; inline;
  end;

  { One source site reaching the point being evaluated. Path runs source-first. }
  THit = record
    Key    : string ;
    SrcName: string ;
    SrcKind: string ;
    Weak   : Boolean;
    Fields : Integer;
    SrcFile: Int64  ; { v200: files.id of Path[0] where credential-exposure reports; 0 for the other rules }
    Path   : TArray<TLintLocation>;
    { SLZ-TAINTFP 1.52.3: the value sits only in these fields (comma list) of a var / out
      parameter its callee wrote field by field; '' = the whole value. TagAt = index in Path
      of the 'out param' hop where that was learned, TagFields = Fields at that hop. }
    Tag      : string ;
    TagAt    : Integer;
    TagFields: Integer;
  end;

  { What a value expression inside one routine derives from: source hits, plus the
    routine's own parameters (mapped to call-site arguments by the caller). PTags is
    aligned with Params: the fields of an out parameter that parameter reaches ('' = whole). }
  TSummary = record
    Hits  : TArray<THit>;
    Params: TArray<Integer>;
    PTags : TArray<string>;
    { aligned with Params: '' when the parameter reaches the value directly; else the comma list
      of the calls it reaches it through (a call's result or out parameter -- a body no path hop
      shows): 'id:r' (result) / 'id:N' (out parameter N) of a project routine, '?' = a call whose
      body cannot be judged (a library routine, a project propagator, a field / global hop).
      2.3 TAINTREG23: a field-tagged hit is dropped past such calls when none can hand the tagged
      field on (ViaDrops); otherwise its tag ends there, as before. }
    PVia  : TArray<string>;
  end;

  { One sink site and rule (file, line, col, rule): the hits of every argument row at that
    call, merged so the site reports ONE finding (TAINTDEDUP 1.52). }
  TSinkSite = record
    X       : TSymbol;
    Row     : TDataFlowRow;
    Rule    : string;
    Cwe     : string;
    WeakSink: Boolean;
    Hits    : TArray<THit>;
  end;

  TMemoEntry = record
    Sum    : TSummary;
    Partial: Boolean;
    Round  : Integer;
  end;

  { A ref at one site, bound as far as the stores allow. }
  TResolved = record
    Found   : Boolean;
    Store   : Integer;
    Sym     : TSymbol;
    Weak    : Boolean;
    Name    : string ;
    Receiver: string ;
    RecvType: string ;
    { The receiver's static type leaf from index fact F1 (ref_receivers + ref_types); '' = no fact. }
    F1Type  : string ;
    { 1.68 GAPS168: refs.external_target of the site when nothing bound it in the project
      (`Data.DB.TField.AsString` for a chained library read); '' otherwise. }
    ExtTarget: string;
  end;

  { One folder test in a routine body: its line and the text that names the tested value (FolderTestsOf). }
  TFolderTest = record
    Line : Integer;
    Names: string ;
  end;

  { 2.5 TAINTGUARD26: one whitelist guard in a routine body (SqlGuardsOf): the guarded value as a lower-case dotted
    chain without blanks, and the line on which the guard statement (its exit branch included) ends. }
  TSqlGuard = record
    Expr   : string ;
    EndLine: Integer;
  end;

  TTaintWalker = class  // dl:ok god-class@700f, high-response@700f, class-too-large@700f -- REVIEWED 2026-10-27: ONE demand-driven fixpoint; its fields are the per-run caches (refs, edges, symbols, rows, memo, stack) every slot evaluator shares, and its methods are the mutually recursive evaluators of plan section 4 (ref, call, slot, callers, field, global). Splitting them would hand the memo and the cycle stack a second owner.; REVIEWED 2026-12-09 LINTPERF2: the per-run read-through caches and the site memo are walker state the mutually recursive evaluators share (see god-class review on this line); moving them out would give the memo a second owner
  private
    FStores      : array[STORE_PROJECT..STORE_LIB] of ISymbolStore;
    FCache       : TTaintReadCache;  { 2.1 N26B: the store reads; owned only when FOwnsCache }
    FOwnsCache   : Boolean;
    FCfg         : TTaintConfig;
    FCat         : string;
    { 2.2 CRYPTOSINK: True while a taint-weak-crypto sink is walked -- a VALUE row (an int or a bool the extractor
      classed, ValClass <> '') carries taint then: the number or flag IS the attacker's choice }
    FValuesCarry : Boolean;
    { 2.3 TAINT23: True while a taint-command-injection sink marked no_shell, whose call text starts no shell, is
      walked -- an "argv" sanitizer (argument quoting) stops a branch then. Part of every memo key (CatKey). }
    FArgvSink    : Boolean;
    { 2.9: True while a sink marked braces / remote_only is walked. Both are part of every memo key (CatKey). }
    FBraceSink   : Boolean;
    FRemoteSink  : Boolean;
    FStats       : TTaintStats;
    FMemo        : TDictionary<string, TMemoEntry>;
    FStack       : TDictionary<string, Boolean>;
    FSites       : TDictionary<string, Boolean>;
    FSiteMemo    : TDictionary<string, TSummary>;  { 1.68 LINTPERF2: complete value-site answers of this round }
    FSitePartial : TDictionary<string, TPair<Integer, TSummary>>; { 2.12: how often a site gave an incomplete answer in this round, and the last one }
    { 2.1 N26: refs of a file by site ((line shl 32) or col), per file key (file id * 2 + store), read once }
    FRefFiles    : TObjectDictionary<Int64, TDictionary<Int64, TArray<TReference>>>;
    { 2.1 N26: a routine's 'arg' rows by call site, per routine key (id * 2 + store), RowsOf order }
    FArgSites    : TObjectDictionary<Int64, TDictionary<TArgSite, TArray<TDataFlowRow>>>;
    FEdges       : TDictionary<string, TArray<TCallEdge>>;
    FEdgeRoutines: TDictionary<string, Boolean>;
    FSyms        : TDictionary<Int64, TSymbol>; { 2.1 N26: key id * 2 + store }
    FPaths       : TDictionary<string, string>;
    FLines       : TDictionary<string, TArray<string>>;
    FFolderTests : TDictionary<string, TArray<TFolderTest>>;  { FolderTestsOf, per routine }
    FQuoteFns    : TDictionary<string, Boolean>;  { QuoteDoubler, per routine (2.5 FPFIX25-5) }
    FGuardFns    : TDictionary<string, Boolean>;  { RestrictsChars, per predicate name (2.5 TAINTGUARD26) }
    FSqlGuards   : TDictionary<string, TArray<TSqlGuard>>;  { SqlGuardsOf, per routine (2.5 TAINTGUARD26) }
    FFolderRx    : TRegEx;
    FDotDotRx    : TRegEx;
    FAssignRx    : TRegEx;
    FValueRx     : TRegEx;
    FRoutineRows : TDictionary<string, TArray<TDataFlowRow>>;
    { 2.1 N26: every data_flows row of the project routines of the files Run has visited, by symbol id,
      read with ONE query per file (PrefetchFileRows); RowsOf answers a project miss from it. }
    FFileRows    : TDictionary<Int64, TArray<TDataFlowRow>>;
    FFileRowsQry : TFDQuery;
    { 2.1 N26: catalogue entry numbers by the lower-cased last segment of the entry name, catalogue order --
      NameMatches refuses every entry whose last segment is not the site's name, so only these are asked. }
    FSrcByName   : TDictionary<string, TArray<Integer>>;
    FSanByName   : TDictionary<string, TArray<Integer>>;
    FPrpByName   : TDictionary<string, TArray<Integer>>;
    FMembers     : TDictionary<Int64, Int64>;
    FProjNames   : TDictionary<string, Boolean>;
    FTypeIs      : TDictionary<string, Boolean>;
    FF1Types     : TDictionary<Int64, string>;
    FExtTargets  : TDictionary<Int64, string>;
    FExtQuery    : TFDQuery;
    FExtProbed   : Boolean;
    FExtReady    : Boolean;
    FLibCands    : TDictionary<string, TArray<TSymbol>>; { 1.52 B18: library routines with a body, by exact call name }
    FLibParents  : TDictionary<string, TArray<string>>;  { 1.52 B18: their owners' names, aligned with FLibCands }
    FF1Query     : TFDQuery;
    FF1Probed    : Boolean;
    FF1Ready     : Boolean;
    FTypeReader  : TExprTypeReader;
    FWeakRegex   : TRegEx;
    { 2.3 TAINT23: SHELL_START_RX, compiled once }
    FShellRx     : TRegEx;
    { v200 SEC-012: the name and type patterns of the credential rule }
    FCredName    : TRegEx;
    FCredClean   : TRegEx;
    FCredVerb    : TRegEx;
    FCredControl : TRegEx;
    FTextType    : TRegEx;
    FConnType    : TRegEx;
    FCarrierType : TRegEx;
    FKeyedRead   : TRegEx;
    FAssignedTo  : TRegEx;
    FLibDepth    : Integer;
    FEvalDepth   : Integer;
    FCycleReads  : Integer;
    FRound       : Integer;
    FChanged     : Boolean;
    FCapHit      : Boolean;
    FLocSyms     : TDictionary<string, TArray<TSymbol>>; { SLZ-TAINTFP: project routines named by path hops }
    FMentions    : TDictionary<string, Boolean>;         { SLZ-TAINTFP: routine body names a field, by routine + tag }
    FTagIds      : TDictionary<string, TArray<Int64>>;   { SLZ-TAINTFP: tagged field name (lower) -> its field symbols; -1 = unknown }
    FTagIdsVer   : Integer;
    { 1.68 LINTPERF: read-through caches over the store reads the walk repeats. Both stores are
      read-only for the run, so a cached answer IS the answer; every partial memo key re-walks its
      branch each round of every later sink, and each of these reads cost a FireDAC open. }
    FChildSyms   : TDictionary<string, TSymbol>;
    FAncestors   : TDictionary<string, TArray<TTypeAncestor>>;
    FDescNames   : TDictionary<string, TArray<string>>;
    FExactSyms   : TDictionary<string, TArray<TSymbol>>;
    FCallersOf   : TDictionary<Int64, TArray<TResolvedCaller>>;
    FFieldWrites : TDictionary<string, TArray<TDataFlowRow>>;
    FGlobalWrites: TDictionary<string, TArray<TDataFlowRow>>;
    FResolvedAt  : TDictionary<string, TResolved>;
    FMemberWrites: TDictionary<string, TPair<string, TArray<TDataFlowRow>>>; { 2.12 SQL312: WritersOfMember per place of the read }
    { READ169-ALIAS (G-66 slice 2): object sensitivity from the 1.69 alias facts. FInstRecv: 'routine|line|col' of a
      call on a FRESH instance -> 'routine|set'; FInstCalls: 'routine|set|line|col' of every call / allocation on that
      instance; FInstDone: routines loaded. }
    FInstQuery   : TFDQuery;
    FInstProbed  : Boolean;
    FInstReady   : Boolean;
    FInstDone    : TDictionary<Int64, Boolean>;
    FInstRecv    : TDictionary<string, string>;
    FInstCalls   : TDictionary<string, Boolean>;
    { TAINT-JSON-FLOOD 1.70: library file yes / no, by path; two routines may share an object, by routine pair }
    FLibFiles    : TDictionary<string, Boolean>;
    FRelated     : TDictionary<string, Boolean>;
    { CYCLEBASE 1.70: holder symbol ids by routine id + lowercase name }
    FHolderIds   : TDictionary<string, TArray<Int64>>;
    { SMALL171 1.70.1: the units a file uses, lowercase, in Delphi scope order (interface first), by file id }
    FUsesOrder   : TDictionary<Int64, TArray<string>>;
    function  IsLibFile(const APath: string): Boolean;
    function  CallersWithin(const ASyms: TArray<TSymbol>; ALevels: Integer): TArray<Int64>;
    function  MayShareObject(const AWriter, AReader: TLintLocation): Boolean;
    function  CrossesInstances(const H: THit; const AHop: TLintLocation; const AHolders: TArray<Int64>): Boolean;
    function  HolderIdsOf(const X: TSymbol; const AName: string): TArray<Int64>;
    function  UsesRank(AFileId: Int64; const AUnitName: string): Integer;
    function  HolderIds(const X: TSymbol; const AReceiver: string): TArray<Int64>;
    function  WriterTouches(const AWriter: TLintLocation; const AIds: TArray<Int64>): Boolean;
    procedure LoadInstances(const X: TSymbol);
    function  FreshReceiverSet(const X: TSymbol; ALine, ACol: Integer; out ASet: string): Boolean;
    function  InstanceFiltered(const X, T: TSymbol; const ARow: TDataFlowRow; const ASub: TSummary): TSummary;
    procedure NoteTagId(const AName: string; AId: Int64);
    function  Sym(AStore: Integer; AId: Int64): TSymbol;
    function  ChildNamed(AStore: Integer; AParentId: Int64; const AName: string): TSymbol;
    function  AncestorsOf(AStore: Integer; AClassId: Int64): TArray<TTypeAncestor>;
    function  DescendantNamesOf(AStore: Integer; const AName: string): TArray<string>;
    function  SymbolsNamed(AStore: Integer; const AName: string): TArray<TSymbol>;
    function  ResolvedCallersOf(ATargetId: Int64): TArray<TResolvedCaller>;
    function  FieldWritersOf(AStore: Integer; const AOwners: TArray<Int64>; const AName: string): TArray<TDataFlowRow>;
    function  GlobalWritersOf(AStore: Integer; const AName: string): TArray<TDataFlowRow>;
    function  LinesOf(AStore: Integer; AFileId: Int64): TArray<string>;
    function  BodyMentions(AStore: Integer; const S: TSymbol; const ANames: string): Boolean;
    function  FieldTagOf(AStore: Integer; const T: TSymbol; const ARow: TDataFlowRow): string;
    function  FieldPruned(const H: THit; const ASink: TSymbol): Boolean;
    function  ExistsGuarded(const X: TSymbol; const ARow: TDataFlowRow): Boolean;
    function  FolderTestsOf(AStore: Integer; const X: TSymbol): TArray<TFolderTest>;
    function  FolderChecked(AStore: Integer; const X: TSymbol; ALastLine: Integer; const AUse: string): Boolean;
    function  QuoteDoubler(AStore: Integer; const X: TSymbol): Boolean;
    function  ProvesCharSet(const S: TSymbol): Boolean;
    function  RestrictsChars(AFileId: Int64; const AName: string): Boolean;
    function  SqlGuardsOf(AStore: Integer; const X: TSymbol): TArray<TSqlGuard>;
    function  GuardHolds(AStore: Integer; const X: TSymbol; const AExpr: string; ASiteLine: Integer): Boolean;
    function  GuardFiltered(AStore: Integer; const X: TSymbol; AFileId: Int64; ALine, ACol: Integer;
                            const ARows: TArray<TDataFlowRow>): TArray<TDataFlowRow>;
    function  NumericFormatIds(AStore: Integer; AFileId: Int64; ALine, ACol: Integer): TArray<string>;
    function  BreaksHandled(AStore: Integer; const X: TSymbol; ALastLine: Integer): Boolean;
    function  Trusts(const ASource: TTaintSourceEntry): Boolean;
    function  OwnInput(const AHit: THit; const ACat: string): Boolean;
    function  UserWritesStatement(const AHit: THit; const X: TSymbol; const ARow: TDataFlowRow): Boolean;
    function  AsksDirectory(const X: TSymbol; const ARow: TDataFlowRow): Boolean;
    function  NamesATable(const AHit: THit; const ARow: TDataFlowRow): Boolean;
    function  ReadsNumberField(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow): Boolean;
    class procedure AddParamTag(var AAcc: TSummary; AIdx: Integer; const ATag: string; const AVia: string = ''); static;
    function  ViaDrops(const AVia, ATag: string): Boolean;
    function  TagOwners(const ATag: string; out AOwners: TArray<string>): Boolean;
    function  OpensOnlyHostKeys(AStore: Integer; const X: TSymbol; const AKeys: TArray<string>): Boolean;
    function  HostTrusted(AStore: Integer; const X: TSymbol; const ASource: TTaintSourceEntry; const ARow: TDataFlowRow): Boolean;
    class function  Tagged(const ASum: TSummary; const ATag: string): TSummary; static;
    function  PathOf(AStore: Integer; AFileId: Int64): string;
    function  CallArgText(AStore: Integer; AFileId: Int64; ALine, ACol: Integer): string;
    function  ChainTailCol(AStore: Integer; AFileId: Int64; ALine, ACol: Integer; out ATail: string): Integer;
    function  ChainTailHit(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow; out ASum: TSummary): Boolean;
    function  ShortName(AStore: Integer; const ASym: TSymbol): string;
    function  RefsAt(AStore: Integer; AFileId: Int64; ALine, ACol: Integer): TArray<TReference>;
    function  EdgesOf(AStore: Integer; AEnclosing, ARefId: Int64): TArray<TCallEdge>;
    function  MemberOf(ARefId: Int64): Int64;
    function  RowsOf(AStore: Integer; ARoutine: Int64; const AKind: string): TArray<TDataFlowRow>;
    function  RowsOfUncached(AStore: Integer; ARoutine: Int64; const AKind: string): TArray<TDataFlowRow>;
    procedure PrefetchFileRows(AFileId: Int64; const ASyms: TArray<TSymbol>);
    class function EntriesNamed(ADict: TDictionary<string, TArray<Integer>>; const AName: string): TArray<Integer>; static;
    class procedure IndexEntry(ADict: TDictionary<string, TArray<Integer>>; const AEntryName: string; ANo: Integer); static;
    function  ArgRowsAt(AStore: Integer; const X: TSymbol; AFileId: Int64; ALine, ACol: Integer;
                        const AIdx: TArray<Integer>): TArray<TDataFlowRow>;
    function  ProjectHasRoutine(AFileId: Int64; const AName: string): Boolean;
    function  LibRoutinesNamed(const AName, ARecvType: string): TArray<TSymbol>;
    class function  IsRoutine(const S: TSymbol): Boolean; static;
    function  DeclaredTypeOf(AStore: Integer; const X: TSymbol; const AIdent: string): string;
    function  TypeIs(AStore: Integer; AFileId: Int64; const AType, AWanted: string): Boolean;
    function  ReceiverTypeOf(AStore: Integer; const ARefs: TArray<TReference>): string;
    function  ExternalTargetOf(AStore: Integer; const ARefs: TArray<TReference>): string;
    function  InputControlVerdict(const AType: string): TDescent;
    function  Resolve(AStore: Integer; const X: TSymbol; AFileId: Int64; ALine, ACol: Integer;
                      const AName: string): TResolved;
    function  ResolveUncached(AStore: Integer; const X: TSymbol; AFileId: Int64; ALine, ACol: Integer;
                              const AName: string): TResolved;
    function  NameMatches(const AEntry: string; const R: TResolved; AFileId: Int64; out AWeak: Boolean): Boolean;
    function  Loc(AStore: Integer; const X: TSymbol; AFileId: Int64; ALine, ACol: Integer; const ANote: string): TLintLocation;
    function  SourceHit(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow; const AName, AKind, ANote: string;
                        AWeak: Boolean): THit;
    procedure AddHit(var AAcc: TSummary; const AHit: THit);
    procedure Merge(var AAcc: TSummary; const AAdd: TSummary; AWithParams: Boolean);
    procedure MergeHop(var AAcc: TSummary; const AAdd: TSummary; const AHop: TLintLocation; AWeak: Boolean; AFieldInc: Integer;
                       const AHolders: TArray<Int64> = nil);
    procedure AddParam(var AAcc: TSummary; AIdx: Integer);
    function  DepthCapped(const AWhere: string): Boolean;
    function  CatKey: string;
    function  ArgvQuoted(AStore: Integer; const ASan: TTaintSanitizerEntry; const R: TResolved; const ARow: TDataFlowRow): Boolean;
    function  Enter(const AKey: string; out ASum: TSummary; out AStartCycles: Integer): Boolean;
    procedure Leave(const AKey: string; const ASum: TSummary; AStartCycles: Integer);
    function  EvalRows(AStore: Integer; const X: TSymbol; const ARows: TArray<TDataFlowRow>): TSummary;
    function  EvalRef(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow): TSummary;
    function  EvalArgOut(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow): TSummary;
    function  CallSummary(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow; const R: TResolved;
                          const ASlot: string; AOutIdx: Integer): TSummary;
    function  SlotSummary(AStore: Integer; const T: TSymbol; const ASlot: string; AOutIdx: Integer): TSummary;
    function  CallersParam(const X: TSymbol; AIdx: Integer): TSummary;
    function  FieldSummary(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow): TSummary;
    function  IsInheritedField(AStore: Integer; const X: TSymbol; const AName: string): Boolean;
    function  GlobalSummary(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow): TSummary;
    class function  LocalWrite(const X: TSymbol; const ARead, AWrite: TDataFlowRow): Boolean; static;
    function  WriterSummary(AStore: Integer; const X, AWriter: TSymbol; const ARead, AWrite: TDataFlowRow): TSummary;
    function  WritersKey(const ABase: string; const X: TSymbol; const ARead: TDataFlowRow;
                         const AWriters: TArray<TDataFlowRow>): string;
    function  StorageOf(AStore: Integer; AFileId: Int64; const AStep: TMemberStep; AWrite: Boolean): string;
    function  MemberReached(AStore: Integer; const AWrite: TDataFlowRow; AReadFile: Int64; const ARead: TArray<TMemberStep>): Boolean;
    function  MemberWriters(AStore: Integer; const AWriters: TArray<TDataFlowRow>; const ARead: TDataFlowRow; out ALeft: string): TArray<TDataFlowRow>;
    function  WritersOfMember(AStore: Integer; const AWriters: TArray<TDataFlowRow>; const ARead: TDataFlowRow; out ALeft: string): TArray<TDataFlowRow>;
    function  Top(AStore: Integer; const X: TSymbol; const ASum: TSummary): TSummary;
    function  Implementations(AStore: Integer; const T: TSymbol): TArray<TSymbol>;
    function  BaseMethods(const X: TSymbol): TArray<TSymbol>;
    function  MentionsBeyond(const X: TSymbol; const AName, AHarmless: string): Boolean;
    function  SinkMatches(const AEntry: TTaintSinkEntry; const X: TSymbol; const ARow: TDataFlowRow; out AWeak: Boolean): Boolean;
    function  EvalSink(const X: TSymbol; const ARows: TArray<TDataFlowRow>): TSummary;
    function  SinkRow(const ARow: TDataFlowRow): TDataFlowRow;
    function  CredNamed(const AName: string): Boolean;
    function  CredHit(const X: TSymbol; const ARow: TDataFlowRow; const AName, AKind: string): THit;
    function  CredMember(const R: TResolved): string;
    function  CredOnLine(const X: TSymbol; const ARow: TDataFlowRow; const R: TResolved): string;
    function  CredArgOut(const X: TSymbol; const ARow: TDataFlowRow): string;
    function  CredRow(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow; var AAcc: TSummary): Boolean;
    function  CredFindings(const ASites: TList<TSinkSite>): TArray<TLintFinding>;
    function  Findings(const X: TSymbol; const ARow: TDataFlowRow; const ARule, ACwe: string; AWeakSink: Boolean;
                       const AHits: TArray<THit>): TArray<TLintFinding>;
  public
    constructor Create(const AStore, ALibStore: ISymbolStore; const ACfg: TTaintConfig; const ACache: TTaintReadCache = nil);
    destructor Destroy; override;
    function Run(const AScopeFileIds: TArray<Int64>): TArray<TLintFinding>;
    property Stats: TTaintStats read FStats;
    property Cache: TTaintReadCache read FCache;
  end;

{ ---- small helpers ---------------------------------------------------------- }

class function TArgSite.Make(AFileId: Int64; ALine, ACol: Integer): TArgSite;
begin
  Result.FileId:= AFileId;
  Result.Line  := ALine;
  Result.Col   := ACol;
end;

{ 2.1 N26: one Int64 for a (line, col) position inside a file -- the RefsAt key. }
function SiteKey(ALine, ACol: Integer): Int64; inline;
const
  LINE_SHIFT = 32; { the column fills the low 32 bits }
begin
  Result:= (Int64(ALine) shl LINE_SHIFT) or Int64(Cardinal(ACol));
end;

function LastSeg(const AName: string): string;
begin
  Result:= Copy(AName, LastDelimiter('.', AName) + 1, MaxInt);
end;

{ The owning type of 'TType.Leaf' / 'Unit.TType.Leaf'; '' for a bare 'Leaf'. }
function OwnerSeg(const AName: string): string;
var
  P: Integer;
begin
  P:= LastDelimiter('.', AName);
  if P = 0 then Exit('');
  Result:= LastSeg(Copy(AName, 1, P - 1));
end;

{ True when AValue is in AList; a -1 element means "every position". }
function InInts(AValue: Integer; const AList: TArray<Integer>): Boolean;
var
  V: Integer;
begin
  for V in AList do
    if (V = AValue) or (V < 0) then Exit(True);
  Result:= False;
end;

function InStrs(const AValue: string; const AList: TArray<string>): Boolean;
var
  V: string;
begin
  for V in AList do
    if SameText(V, AValue) then Exit(True);
  Result:= False;
end;

function RuleCategory(const ARule: string): string;
begin
  if SameText(ARule, TAINT_RULE_CMD) then Result:= TAINT_CAT_CMD
  else if SameText(ARule, TAINT_RULE_PATH) then Result:= TAINT_CAT_PATH
  else if SameText(ARule, TAINT_RULE_DESER) then Result:= TAINT_CAT_DESER
  else if SameText(ARule, TAINT_RULE_HTML) then Result:= TAINT_CAT_HTML
  else if SameText(ARule, TAINT_RULE_LOG) then Result:= TAINT_CAT_LOG
  else if SameText(ARule, TAINT_RULE_FMT) then Result:= TAINT_CAT_FMT
  else if SameText(ARule, TAINT_RULE_REDIRECT) then Result:= TAINT_CAT_REDIRECT
  else if SameText(ARule, TAINT_RULE_REGEX) then Result:= TAINT_CAT_REGEX
  else if SameText(ARule, TAINT_RULE_SSRF) then Result:= TAINT_CAT_SSRF
  else if SameText(ARule, TAINT_RULE_CRED) then Result:= TAINT_CAT_CRED
  else if SameText(ARule, TAINT_RULE_MAIL) then Result:= TAINT_CAT_MAIL
  else if SameText(ARule, TAINT_RULE_CRYPTO) then Result:= TAINT_CAT_CRYPTO
  else if SameText(ARule, TAINT_RULE_RESOURCE) then Result:= TAINT_CAT_RESOURCE
  else Result:= TAINT_CAT_SQL;
end;

function RuleCweText(const ARule: string): string;
begin
  if SameText(ARule, TAINT_RULE_CMD) then Result:= 'CWE-78 OS command injection'
  else if SameText(ARule, TAINT_RULE_PATH) then Result:= 'CWE-22 path traversal'
  else if SameText(ARule, TAINT_RULE_DESER) then Result:= 'CWE-502 unsafe deserialization'
  else if SameText(ARule, TAINT_RULE_HTML) then Result:= 'CWE-79 cross-site scripting'
  else if SameText(ARule, TAINT_RULE_LOG) then Result:= 'CWE-117 log forging'
  else if SameText(ARule, TAINT_RULE_FMT) then Result:= CWE_TEXT_FMT
  else if SameText(ARule, TAINT_RULE_REDIRECT) then Result:= CWE_TEXT_REDIRECT
  else if SameText(ARule, TAINT_RULE_REGEX) then Result:= CWE_TEXT_REGEX
  else if SameText(ARule, TAINT_RULE_SSRF) then Result:= CWE_TEXT_SSRF
  else if SameText(ARule, TAINT_RULE_CRED) then Result:= CWE_TEXT_LOGGED
  else if SameText(ARule, TAINT_RULE_MAIL) then Result:= CWE_TEXT_MAIL
  else if SameText(ARule, TAINT_RULE_CRYPTO) then Result:= CWE_TEXT_ALGO
  else if SameText(ARule, TAINT_RULE_RESOURCE) then Result:= CWE_TEXT_RESOURCE
  else Result:= 'CWE-89 SQL injection';
end;

{ The CWE text of a sink row: the row's own cwe (an XPath row prints CWE-643, an LDAP row
  CWE-90, not the rule's CWE-78); '' = the rule's default text. }
function SinkCweText(const ACwe, ARule: string): string;
begin
  if ACwe = '' then Result:= RuleCweText(ARule)
  else if SameText(ACwe, 'CWE-643') then Result:= 'CWE-643 XPath injection'
  else if SameText(ACwe, 'CWE-90') then Result:= 'CWE-90 LDAP injection'
  else if SameText(ACwe, 'CWE-89') then Result:= 'CWE-89 SQL injection'
  else if SameText(ACwe, 'CWE-78') then Result:= 'CWE-78 OS command injection'
  else if SameText(ACwe, 'CWE-22') then Result:= 'CWE-22 path traversal'
  else if SameText(ACwe, 'CWE-502') then Result:= 'CWE-502 unsafe deserialization'
  else if SameText(ACwe, 'CWE-79') then Result:= 'CWE-79 cross-site scripting'
  else if SameText(ACwe, 'CWE-117') then Result:= 'CWE-117 log forging'
  else if SameText(ACwe, 'CWE-134') then Result:= CWE_TEXT_FMT
  else if SameText(ACwe, 'CWE-601') then Result:= CWE_TEXT_REDIRECT
  else if SameText(ACwe, 'CWE-1333') then Result:= CWE_TEXT_REGEX
  else if SameText(ACwe, 'CWE-918') then Result:= CWE_TEXT_SSRF
  else if SameText(ACwe, CWE_ID_LOGGED) then Result:= CWE_TEXT_LOGGED
  else if SameText(ACwe, 'CWE-209') then Result:= 'CWE-209 credential in an error message'
  else if SameText(ACwe, 'CWE-312') then Result:= 'CWE-312 credential written in clear text'
  else if SameText(ACwe, 'CWE-93') then Result:= CWE_TEXT_MAIL
  else if SameText(ACwe, 'CWE-327') then Result:= CWE_TEXT_ALGO
  else if SameText(ACwe, 'CWE-295') then Result:= CWE_TEXT_CERT
  else if SameText(ACwe, 'CWE-99') then Result:= CWE_TEXT_RESOURCE
  else Result:= ACwe;
end;

function RuleBaseSeverity(const ARule: string): string;
begin
  Result:= if MatchText(ARule, [TAINT_RULE_PATH, TAINT_RULE_LOG, TAINT_RULE_FMT, TAINT_RULE_REDIRECT, TAINT_RULE_REGEX, TAINT_RULE_SSRF, TAINT_RULE_CRED, TAINT_RULE_MAIL,
                            TAINT_RULE_CRYPTO, TAINT_RULE_RESOURCE])
           then SEV_WARNING else SEV_ERROR;
end;

function DropSeverity(const ASev: string): string;
begin
  if SameText(ASev, SEV_ERROR) then Result:= SEV_WARNING
  else if SameText(ASev, SEV_WARNING) then Result:= SEV_INFO
  else Result:= ASev;
end;

{ An identifier written like a type ('TFileStream', 'TPath'): a class-method or
  constructor call names its class as the receiver. }
function LooksLikeTypeName(const AText: string): Boolean;
begin
  Result:= (Length(AText) >= 2) and CharInSet(AText[1], ['T', 'E', 'I'])
           and CharInSet(AText[2], ['A'..'Z']) and not AText.Contains('.');
end;

{ 'Unit.TType.Method' -> 'TType.Method'; 'Unit.Routine' -> 'Routine'. }
function DisplayRoutine(const AQName: string): string;
var
  Owner: string;
begin
  Owner:= OwnerSeg(AQName);
  Result:= if LooksLikeTypeName(Owner) then Owner + '.' + LastSeg(AQName) else LastSeg(AQName);
end;

{ ---- JSON catalogue parsing ---------------------------------------------------- }

function JStr(const AObj: TJSONObject; const AKey, ADefault: string): string;
var
  V: TJSONValue;
begin
  V:= AObj.GetValue(AKey);
  if (V = nil) or (V is TJSONNull) then Exit(ADefault);
  Result:= V.Value;
end;

function JBool(const AObj: TJSONObject; const AKey: string; ADefault: Boolean): Boolean;
var
  V: TJSONValue;
begin
  V:= AObj.GetValue(AKey);
  if V is TJSONBool then Exit((V as TJSONBool).AsBoolean);
  Result:= ADefault;
end;

function JInt(const AObj: TJSONObject; const AKey: string; ADefault: Integer): Integer;
var
  V: TJSONValue;
begin
  V:= AObj.GetValue(AKey);
  if V is TJSONNumber then Exit((V as TJSONNumber).AsInt);
  Result:= ADefault;
end;

{ The elements under AKey; empty when the key is absent or not an array. Owned by AObj. }
function JArr(const AObj: TJSONObject; const AKey: string): TArray<TJSONValue>;
var
  A: TJSONArray;
  I: Integer;
begin
  Result:= nil;
  if (AObj.GetValue(AKey) is not TJSONArray) then Exit;
  A:= AObj.GetValue(AKey) as TJSONArray;
  SetLength(Result, A.Count);
  for I:= 0 to A.Count - 1 do Result[I]:= A[I];
end;

function JInts(const AObj: TJSONObject; const AKey: string): TArray<Integer>;
var
  E: TJSONValue;
begin
  Result:= nil;
  for E in JArr(AObj, AKey) do
    if E is TJSONNumber then Result:= Result + [(E as TJSONNumber).AsInt];
end;

function JStrs(const AObj: TJSONObject; const AKey: string): TArray<string>;
var
  E: TJSONValue;
begin
  Result:= nil;
  for E in JArr(AObj, AKey) do Result:= Result + [E.Value];
end;
function ParseObject(const AText, AWhat: string): TJSONObject;
var
  V: TJSONValue;
begin
  V:= TJSONObject.ParseJSONValue(AText);
  if (V is not TJSONObject) then
  begin
    V.Free;
    raise ELintConfigError.CreateFmt('taint: %s is not a JSON object', [AWhat]);
  end;
  Result:= V as TJSONObject;
end;

procedure AppendSources(const AObj: TJSONObject; var ACfg: TTaintConfig; const AWhat: string);
var
  E  : TJSONValue;
  O  : TJSONObject;
  Src: TTaintSourceEntry;
  Cat: string;
begin
  for E in JArr(AObj, 'sources') do
    if E is TJSONObject then
    begin
      O:= E as TJSONObject;
      Src:= Default(TTaintSourceEntry);
      Src.Id        := JStr(O, 'id', '');
      Src.Name      := JStr(O, 'name', '');
      Src.Kind      := JStr(O, 'kind', KIND_CALL);
      Src.Confidence:= JStr(O, 'confidence', CONF_CERTAIN);
      Src.Enabled   := JBool(O, 'enabled', True);
      Src.Note      := JStr(O, 'note', '');
      Src.Categories:= JStrs(O, 'categories');
      Src.TrustedArgs:= JStrs(O, 'trusted_args');
      Src.HostArgs   := JStrs(O, 'host_args');
      Src.HostKeys   := JStrs(O, 'host_keys');
      Src.HostCategories:= JStrs(O, 'host_categories');
      Src.Remote     := JBool(O, 'remote', False);
      Src.Local      := JBool(O, 'local', False);
      Src.OwnCategories:= JStrs(O, 'own_categories');
      if Src.Local and Src.Remote then
        raise ELintConfigError.CreateFmt('taint: source "%s" in %s is both "local" and "remote"', [Src.Id, AWhat]);
      for Cat in Src.Categories + Src.HostCategories + Src.OwnCategories do
        if not MatchText(Cat, [TAINT_CAT_SQL, TAINT_CAT_CMD, TAINT_CAT_PATH, TAINT_CAT_DESER, TAINT_CAT_HTML, TAINT_CAT_LOG,
                               TAINT_CAT_FMT, TAINT_CAT_REDIRECT, TAINT_CAT_REGEX, TAINT_CAT_SSRF, TAINT_CAT_CRED, TAINT_CAT_MAIL,
                               TAINT_CAT_CRYPTO, TAINT_CAT_RESOURCE]) then
          raise ELintConfigError.CreateFmt('taint: source "%s" in %s names unknown category "%s"', [Src.Id, AWhat, Cat]);
      if Src.Name <> '' then ACfg.Sources:= ACfg.Sources + [Src];
    end;
end;

procedure AppendSinks(const AObj: TJSONObject; var ACfg: TTaintConfig; const AWhat: string);
var
  E  : TJSONValue;
  O  : TJSONObject;
  Snk: TTaintSinkEntry;
begin
  for E in JArr(AObj, 'sinks') do
    if E is TJSONObject then
    begin
      O:= E as TJSONObject;
      Snk:= Default(TTaintSinkEntry);
      Snk.Id            := JStr(O, 'id', '');
      Snk.Rule          := JStr(O, 'rule', '');
      Snk.Name          := JStr(O, 'name', '');
      Snk.Kind          := JStr(O, 'kind', KIND_CALL);
      Snk.Args          := JInts(O, 'args');
      Snk.ReceiverSuffix:= JStr(O, 'receiver_suffix', '');
      Snk.TypeName      := JStr(O, 'type', '');
      Snk.Proven        := JBool(O, 'proven', False);
      Snk.UnlessMentions:= JStr(O, 'unless_mentions', '');
      Snk.HarmlessMention:= JStr(O, 'harmless_mention', '');
      Snk.Braces        := JBool(O, 'braces', False);
      Snk.RemoteOnly    := JBool(O, 'remote_only', False);
      Snk.Cwe           := JStr(O, 'cwe', '');
      Snk.SafeLastArg   := JStr(O, 'safe_last_arg', '');
      Snk.ArgsMatch     := JStr(O, 'args_match', '');
      Snk.NoShell       := JBool(O, 'no_shell', False);
      Snk.Signature    := JStr(O, 'signature', '');
      if MatchText(Snk.Kind, [KIND_OUTPARAM, KIND_RESULT]) and (Snk.Signature = '') then
        raise ELintConfigError.CreateFmt('taint: sink "%s" in %s is kind %s without a signature', [Snk.Id, AWhat, Snk.Kind]);
      if not MatchText(Snk.Rule, [TAINT_RULE_SQL, TAINT_RULE_CMD, TAINT_RULE_PATH, TAINT_RULE_DESER, TAINT_RULE_HTML, TAINT_RULE_LOG,
                                  TAINT_RULE_FMT, TAINT_RULE_REDIRECT, TAINT_RULE_REGEX, TAINT_RULE_SSRF, TAINT_RULE_CRED, TAINT_RULE_MAIL,
                                  TAINT_RULE_CRYPTO, TAINT_RULE_RESOURCE]) then
        raise ELintConfigError.CreateFmt('taint: sink "%s" in %s names unknown rule "%s"', [Snk.Id, AWhat, Snk.Rule]);
      if Snk.Name <> '' then ACfg.Sinks:= ACfg.Sinks + [Snk];
    end;
end;

procedure AppendPropagators(const AObj: TJSONObject; var ACfg: TTaintConfig);
var
  E  : TJSONValue;
  O  : TJSONObject;
  Prp: TTaintPropagatorEntry;
  San: TTaintSanitizerEntry;
begin
  for E in JArr(AObj, 'propagators') do
      if E is TJSONObject then
      begin
        O:= E as TJSONObject;
        Prp:= Default(TTaintPropagatorEntry);
        Prp.Name    := JStr(O, 'name', '');
        Prp.Args    := JInts(O, 'args');
        Prp.ToSlot  := JStr(O, 'to', SLOT_RESULT);
        Prp.OutIndex:= JInt(O, 'out', -1);
        if Prp.Name <> '' then ACfg.Propagators:= ACfg.Propagators + [Prp];
      end;
  for E in JArr(AObj, 'sanitizers') do
      if E is TJSONObject then
      begin
        O:= E as TJSONObject;
        San:= Default(TTaintSanitizerEntry);
        San.Name     := JStr(O, 'name', '');
        San.Sanitizes:= JStrs(O, 'sanitizes');
        if San.Name <> '' then ACfg.Sanitizers:= ACfg.Sanitizers + [San];
      end;
end;

procedure AppendEntries(const AObj: TJSONObject; var ACfg: TTaintConfig; var ADisable: TArray<string>;
                        const AWhat: string);
begin
  AppendSources(AObj, ACfg, AWhat);
  AppendSinks(AObj, ACfg, AWhat);
  AppendPropagators(AObj, ACfg);
  ADisable:= ADisable + JStrs(AObj, 'disable');
end;

procedure ApplyScalars(const AObj: TJSONObject; var ACfg: TTaintConfig);
begin
  ACfg.MaxDepth         := JInt (AObj, 'max_depth',           ACfg.MaxDepth);
  ACfg.LibDepth         := JInt (AObj, 'lib_depth',           ACfg.LibDepth);
  ACfg.MaxRounds        := JInt (AObj, 'max_rounds',          ACfg.MaxRounds);
  ACfg.FollowAmbiguous  := JBool(AObj, 'follow_ambiguous',    ACfg.FollowAmbiguous);
  ACfg.WeakReceiverRegex:= JStr (AObj, 'weak_receiver_regex', ACfg.WeakReceiverRegex);
  ACfg.WeakSeverityDrop := JBool(AObj, 'weak_severity_drop',  ACfg.WeakSeverityDrop);
  ACfg.MaxPathsPerSink  := JInt (AObj, 'max_paths_per_sink',  ACfg.MaxPathsPerSink);
  ACfg.SecondOrder      := JBool(AObj, 'second_order',        ACfg.SecondOrder);
  ACfg.Profile          := JStr (AObj, 'profile',             ACfg.Profile);
  if not MatchText(ACfg.Profile, [TAINT_PROFILE_STRICT, TAINT_PROFILE_DESKTOP]) then
  begin
    raise ELintConfigError.CreateFmt('taint: profile "%s" is unknown; use "%s" or "%s"',
      [ACfg.Profile, TAINT_PROFILE_STRICT, TAINT_PROFILE_DESKTOP]);
  end;
end;

{ ---- TTaintConfig / TTaintStats ---------------------------------------------- }

class function TTaintConfig.Defaults: TTaintConfig;
begin
  Result:= Default(TTaintConfig);
  Result.MaxDepth         := DEFAULT_DEPTH;
  Result.LibDepth         := DEFAULT_LIB;
  Result.MaxRounds        := DEFAULT_ROUNDS;
  Result.FollowAmbiguous  := False;
  Result.WeakReceiverRegex:= '(Edit|edt|Memo|mmo|Combo|cbo|cmb|Input|Query|Param)';
  Result.WeakSeverityDrop := True;
  Result.MaxPathsPerSink  := DEFAULT_PATHS;
  Result.SecondOrder      := False;
  Result.Profile          := TAINT_PROFILE_STRICT;
end;

function TTaintStats.ToLine: string;
begin
  Result:= Format('taint: sinks %d, keys %d, rows read %d, library hops %d, hits %d, partial keys %d, depth caps %d, row queries %d, exc queries %d, exc %d ms, %d ms',
    [Sinks, Keys, RowsRead, LibraryHops, Hits, PartialKeys, DepthCaps, RowQueries, ExcQueries, ExcMs, ElapsedMs]);
end;

{ ---- TTaintRules ------------------------------------------------------------- }

class function TTaintRules.RulesWithoutCatalogue: TArray<string>;
begin
  Result:= nil;
  for var Name in [FILE_SOURCES, FILE_SINKS, FILE_PROPS] do
    if not TFile.Exists(RuleDataFile(Name)) then
      Exit(TArray<string>.Create(TAINT_RULE_SQL, TAINT_RULE_CMD, TAINT_RULE_PATH, TAINT_RULE_DESER, TAINT_RULE_HTML, TAINT_RULE_LOG, TAINT_RULE_FMT, TAINT_RULE_REDIRECT,
        TAINT_RULE_REGEX, TAINT_RULE_SSRF, TAINT_RULE_CRED, TAINT_RULE_MAIL, TAINT_RULE_CRYPTO));
end;

class function TTaintRules.LoadConfig(const ARulesDir: string; const AOverrides: TArray<string>): TTaintConfig;
var
  Dir    : string;
  Fn     : string;
  Obj    : TJSONObject;
  Disable: TArray<string>;
  Text   : string;
  Missing: string;
  Srcs   : TArray<TTaintSourceEntry>;
  Snks   : TArray<TTaintSinkEntry>;
  Prps   : TArray<TTaintPropagatorEntry>;
  Sans   : TArray<TTaintSanitizerEntry>;
  Src    : TTaintSourceEntry;
  Snk    : TTaintSinkEntry;
  Prp    : TTaintPropagatorEntry;
  San    : TTaintSanitizerEntry;
begin
  Result := TTaintConfig.Defaults;
  Disable:= nil;
  Missing:= '';
  for Fn in TArray<string>.Create(FILE_SOURCES, FILE_SINKS, FILE_PROPS) do
  begin
    var Path: string:= RuleDataFile(Fn, ARulesDir);
    if not TFile.Exists(Path) then
    begin
      Dir:= TPath.GetDirectoryName(Path);
      Missing:= Missing + IfThen(Missing <> '', ', ') + Fn;
      Continue;
    end;
    Obj:= ParseObject(TSourceFile.ReadSettings(Path), Fn);
    try
      AppendEntries(Obj, Result, Disable, Fn);
    finally
      Obj.Free;
    end;
  end;
  if (Missing <> '') and not GMissingNoted then
  begin
    GMissingNoted:= True;
    Writeln(ErrOutput, 'taint: catalogue file(s) not found in ' + Dir + ': ' + Missing +
      ' -- the taint rules see only what the config adds');
  end;
  for Text in AOverrides do
  begin
    Obj:= ParseObject(Text, 'the "taint" object of the lint config');
    try
      AppendEntries(Obj, Result, Disable, 'the lint config');
      ApplyScalars(Obj, Result);
    finally
      Obj.Free;
    end;
  end;
  Srcs:= nil;
  for Src in Result.Sources do
  begin
    if (Src.Enabled or Result.SecondOrder) and not InStrs(Src.Id, Disable)
       and not (Src.Local and SameText(Result.Profile, TAINT_PROFILE_DESKTOP)) then
      Srcs:= Srcs + [Src];
  end;
  Snks:= nil;
  for Snk in Result.Sinks do
    if not InStrs(Snk.Id, Disable) then
    begin
      Snks:= Snks + [Snk];
      { v200: a log sink -- a project's own rows included -- is a sink of credential-exposure too }
      if SameText(Snk.Rule, TAINT_RULE_LOG) then
      begin
        var CredSink: TTaintSinkEntry:= Snk;
        CredSink.Rule:= TAINT_RULE_CRED;
        CredSink.Cwe := CWE_ID_LOGGED;
        Snks:= Snks + [CredSink];
      end;
    end;
  Prps:= nil;
  for Prp in Result.Propagators do
    if not InStrs(Prp.Name, Disable) then Prps:= Prps + [Prp];
  Sans:= nil;
  for San in Result.Sanitizers do
    if not InStrs(San.Name, Disable) then Sans:= Sans + [San];
  Result.Sources    := Srcs;
  Result.Sinks      := Snks;
  Result.Propagators:= Prps;
  Result.Sanitizers := Sans;
end;

{ The walker's findings plus the exception check's: a site reached directly AND through an exception
  is ONE finding (file, line, col, rule) -- the walker's, whose Paths gains the exception path. }
function MergeExcFindings(const AWalker, AExc: TArray<TLintFinding>): TArray<TLintFinding>;
var
  E  : TLintFinding;
  I  : Integer;
  Hit: Integer;
begin
  Result:= Copy(AWalker);
  for E in AExc do
  begin
    Hit:= -1;
    for I:= 0 to High(AWalker) do
      if (AWalker[I].FileId = E.FileId) and (AWalker[I].StartLine = E.StartLine) and (AWalker[I].StartCol = E.StartCol)
         and SameText(AWalker[I].RuleId, E.RuleId) then Hit:= I;
    if Hit < 0 then Result:= Result + [E]
    else
    begin
      if Length(Result[Hit].Paths) = 0 then Result[Hit].Paths:= [Copy(Result[Hit].Path)];
      Result[Hit].Paths:= Result[Hit].Paths + [E.Path];
    end;
  end;
end;

class function TTaintRules.Check(const AStore, ALibStore: ISymbolStore; const AScopeFileIds: TArray<Int64>;
                                 const ACfg: TTaintConfig; out AStats: TTaintStats): TArray<TLintFinding>;
begin
  Result:= Check(AStore, ALibStore, AScopeFileIds, ACfg, AStats, nil);
end;

class function TTaintRules.Check(const AStore, ALibStore: ISymbolStore; const AScopeFileIds: TArray<Int64>;
                                 const ACfg: TTaintConfig; out AStats: TTaintStats; const ACache: TTaintReadCache): TArray<TLintFinding>;
var
  W : TTaintWalker;
  Sw: TStopwatch;
  Xw: TStopwatch;
begin
  AStats:= Default(TTaintStats);
  Result:= nil;
  if (AStore = nil) or not AStore.HasDataFlows then
  begin
    AStats.StaleIndex:= True;
    Exit;
  end;
  Sw:= TStopwatch.StartNew;
  W:= TTaintWalker.Create(AStore, ALibStore, ACfg, ACache);
  try
    Result:= W.Run(AScopeFileIds);
    Xw:= TStopwatch.StartNew;
    TV156TaintExc.UseConfig(ACfg);
    TV156TaintExc.UseCache(W.Cache); { 2.1 N26B: the inner walk reads through the outer walk's store caches } { v156 FIX-TAINT: the exception check sees the run's merged config (FA-2 request) }
    Result:= MergeExcFindings(Result, TV156TaintExc.Check(AStore, ALibStore, AScopeFileIds)); { v156 TAINT-1.1: taint through exceptions (lane FA-2) }
    AStats:= W.Stats;
    AStats.ExcMs:= Xw.ElapsedMilliseconds;
    AStats.ExcQueries:= TV156TaintExc.InnerQueries;
  finally
    W.Free;
  end;
  AStats.ElapsedMs:= Sw.ElapsedMilliseconds;
end;

{ ---- TTaintWalker -------------------------------------------------------------- }

{ ---- TTaintReadCache ------------------------------------------------------------ }

constructor TTaintReadCache.Create;
begin
  inherited Create;
  FSyms:= TDictionary<Int64, TSymbol>.Create;
  FChildSyms:= TDictionary<string, TSymbol>.Create;
  FAncestors:= TDictionary<string, TArray<TTypeAncestor>>.Create;
  FDescNames:= TDictionary<string, TArray<string>>.Create;
  FExactSyms:= TDictionary<string, TArray<TSymbol>>.Create;
  FCallersOf:= TDictionary<Int64, TArray<TResolvedCaller>>.Create;
  FFieldWrites:= TDictionary<string, TArray<TDataFlowRow>>.Create;
  FGlobalWrites:= TDictionary<string, TArray<TDataFlowRow>>.Create;
  FPaths:= TDictionary<string, string>.Create;
  FLines:= TDictionary<string, TArray<string>>.Create;
  FRefFiles:= TObjectDictionary<Int64, TDictionary<Int64, TArray<TReference>>>.Create([doOwnsValues]);
  FEdges:= TDictionary<string, TArray<TCallEdge>>.Create;
  FEdgeRoutines:= TDictionary<string, Boolean>.Create;
  FRoutineRows:= TDictionary<string, TArray<TDataFlowRow>>.Create;
  FFileRows:= TDictionary<Int64, TArray<TDataFlowRow>>.Create;
end;

destructor TTaintReadCache.Destroy;
begin
  FFileRows.Free;
  FRoutineRows.Free;
  FEdgeRoutines.Free;
  FEdges.Free;
  FRefFiles.Free;
  FLines.Free;
  FPaths.Free;
  FGlobalWrites.Free;
  FFieldWrites.Free;
  FCallersOf.Free;
  FExactSyms.Free;
  FDescNames.Free;
  FAncestors.Free;
  FChildSyms.Free;
  FSyms.Free;
  inherited Destroy;
end;

constructor TTaintWalker.Create(const AStore, ALibStore: ISymbolStore; const ACfg: TTaintConfig; const ACache: TTaintReadCache);
begin
  inherited Create;
  FOwnsCache:= ACache = nil;
  FCache    := if FOwnsCache then TTaintReadCache.Create else ACache;
  FStores[STORE_PROJECT]:= AStore;
  FStores[STORE_LIB    ]:= ALibStore;
  FCfg         := ACfg;
  FMemo        := TDictionary<string, TMemoEntry>.Create;
  FStack       := TDictionary<string, Boolean>.Create;
  FSites       := TDictionary<string, Boolean>.Create;
  FSiteMemo    := TDictionary<string, TSummary>.Create;
  FSitePartial := TDictionary<string, TPair<Integer, TSummary>>.Create;
  FRefFiles    := FCache.RefFiles;
  FArgSites    := TObjectDictionary<Int64, TDictionary<TArgSite, TArray<TDataFlowRow>>>.Create([doOwnsValues]);
  FEdges       := FCache.Edges;
  FEdgeRoutines:= FCache.EdgeRoutines;
  FSyms        := FCache.Syms;
  FPaths       := FCache.Paths;
  FLines       := FCache.Lines;
  FFolderTests := TDictionary<string, TArray<TFolderTest>>.Create;
  FQuoteFns    := TDictionary<string, Boolean>.Create;
  FMemberWrites:= TDictionary<string, TPair<string, TArray<TDataFlowRow>>>.Create;
  FGuardFns    := TDictionary<string, Boolean>.Create;
  FSqlGuards   := TDictionary<string, TArray<TSqlGuard>>.Create;
  FFolderRx   := TRegEx.Create(FOLDER_GUARD_RX, [roIgnoreCase]);
  FDotDotRx    := TRegEx.Create(DOTDOT_GUARD_RX, [roIgnoreCase]);
  FAssignRx    := TRegEx.Create(ANY_ASSIGN_RX, [roIgnoreCase]);
  FValueRx     := TRegEx.Create(VALUE_RX);
  FRoutineRows := FCache.RoutineRows;
  FFileRows    := FCache.FileRows;
  FSrcByName   := TDictionary<string, TArray<Integer>>.Create;
  FSanByName   := TDictionary<string, TArray<Integer>>.Create;
  FPrpByName   := TDictionary<string, TArray<Integer>>.Create;
  for var No: Integer:= 0 to High(FCfg.Sources) do IndexEntry(FSrcByName, FCfg.Sources[No].Name, No);
  for var No: Integer:= 0 to High(FCfg.Sanitizers) do IndexEntry(FSanByName, FCfg.Sanitizers[No].Name, No);
  for var No: Integer:= 0 to High(FCfg.Propagators) do IndexEntry(FPrpByName, FCfg.Propagators[No].Name, No);
  FMembers     := nil;
  FProjNames   := TDictionary<string, Boolean>.Create;
  FTypeIs      := TDictionary<string, Boolean>.Create;
  FF1Types     := TDictionary<Int64, string>.Create;
  FExtTargets  := TDictionary<Int64, string>.Create;
  FLibCands    := TDictionary<string, TArray<TSymbol>>.Create;
  FLibParents  := TDictionary<string, TArray<string>>.Create;
  FLocSyms     := TDictionary<string, TArray<TSymbol>>.Create;
  FMentions    := TDictionary<string, Boolean>.Create;
  FTagIds      := TDictionary<string, TArray<Int64>>.Create;
  FChildSyms   := FCache.ChildSyms;
  FAncestors   := FCache.Ancestors;
  FDescNames   := FCache.DescNames;
  FExactSyms   := FCache.ExactSyms;
  FCallersOf   := FCache.CallersOf;
  FFieldWrites := FCache.FieldWrites;
  FGlobalWrites:= FCache.GlobalWrites;
  FResolvedAt  := TDictionary<string, TResolved>.Create;
  FInstDone    := TDictionary<Int64, Boolean>.Create;
  FInstRecv    := TDictionary<string, string>.Create;
  FInstCalls   := TDictionary<string, Boolean>.Create;
  FLibFiles    := TDictionary<string, Boolean>.Create;
  FRelated     := TDictionary<string, Boolean>.Create;
  FHolderIds   := TDictionary<string, TArray<Int64>>.Create;
  FUsesOrder   := TDictionary<Int64, TArray<string>>.Create;
  FCredName   := TRegEx.Create(CRED_NAME_RX, [roIgnoreCase]);
  FCredClean  := TRegEx.Create(CRED_CLEAN_RX, [roIgnoreCase]);
  FCredVerb   := TRegEx.Create(CRED_VERB_RX, [roIgnoreCase]);
  FCredControl:= TRegEx.Create(CRED_CONTROL_RX);
  FTextType   := TRegEx.Create(TEXT_TYPE_RX, [roIgnoreCase]);
  FConnType   := TRegEx.Create(CONNECTION_TYPE_RX, [roIgnoreCase]);
  FCarrierType:= TRegEx.Create(CARRIER_TYPE_RX, [roIgnoreCase]);
  FKeyedRead  := TRegEx.Create(KEYED_READ_RX, [roIgnoreCase]);
  FAssignedTo := TRegEx.Create(ASSIGNED_TO_RX);
  if FCfg.WeakReceiverRegex <> '' then FWeakRegex:= TRegEx.Create(FCfg.WeakReceiverRegex, [roIgnoreCase]);
  FShellRx:= TRegEx.Create(SHELL_START_RX, [roIgnoreCase]);
end;

destructor TTaintWalker.Destroy;
begin
  FMemo.Free;
  FStack.Free;
  FSites.Free;
  FSiteMemo.Free;
  FSitePartial.Free;
  FArgSites.Free;
  FFolderTests.Free;
  FMemberWrites.Free;
  FQuoteFns.Free;
  FGuardFns.Free;
  FSqlGuards.Free;
  FFileRowsQry.Free;
  FSrcByName.Free;
  FSanByName.Free;
  FPrpByName.Free;
  FMembers.Free;
  FProjNames.Free;
  FTypeIs.Free;
  FF1Types.Free;
  FExtTargets.Free;
  FExtQuery.Free;
  FLibCands.Free;
  FLibParents.Free;
  FLocSyms.Free;
  FMentions.Free;
  FTagIds.Free;
  FResolvedAt.Free;
  FInstQuery.Free;
  FInstDone.Free;
  FInstRecv.Free;
  FInstCalls.Free;
  FLibFiles.Free;
  FRelated.Free;
  FHolderIds.Free;
  FUsesOrder.Free;
  FF1Query.Free;
  FTypeReader.Free;
  if FOwnsCache then FCache.Free;
  inherited Destroy;
end;

function TTaintWalker.Sym(AStore: Integer; AId: Int64): TSymbol;
var
  K: Int64;
begin
  if AId <= 0 then Exit(Default(TSymbol));
  K:= AId * 2 + AStore;
  if FSyms.TryGetValue(K, Result) then Exit;
  Result:= FStores[AStore].GetSymbolById(AId);
  FSyms.Add(K, Result);
end;

{ 1.68 LINTPERF: the read-through caches below return exactly what the store returns (same
  array, same order); the key carries every argument, the name spelled as given. }
function TTaintWalker.ChildNamed(AStore: Integer; AParentId: Int64; const AName: string): TSymbol;
var
  K: string;
begin
  K:= Format('%d|%d|%s', [AStore, AParentId, AName]);
  if FChildSyms.TryGetValue(K, Result) then Exit;
  Result:= FStores[AStore].FindChildSymbolByName(AParentId, AName);  // dl:ok index-possibly-out-of-range@ca85 -- REVIEWED 2026-12-08 LINTPERF: AStore is always STORE_PROJECT or STORE_LIB, the walker's own constants (as in Sym / PathOf)
  FChildSyms.Add(K, Result);
end;

function TTaintWalker.AncestorsOf(AStore: Integer; AClassId: Int64): TArray<TTypeAncestor>;
var
  K: string;
begin
  K:= Format('%d|%d', [AStore, AClassId]);
  if FAncestors.TryGetValue(K, Result) then Exit;
  Result:= FStores[AStore].GetTransitiveAncestors(AClassId);  // dl:ok index-possibly-out-of-range@1f09 -- REVIEWED 2026-12-08 LINTPERF: AStore is always STORE_PROJECT or STORE_LIB, the walker's own constants (as in Sym / PathOf)
  FAncestors.Add(K, Result);
end;

function TTaintWalker.DescendantNamesOf(AStore: Integer; const AName: string): TArray<string>;
var
  K: string;
begin
  K:= Format('%d|%s', [AStore, AName]);
  if FDescNames.TryGetValue(K, Result) then Exit;
  Result:= FStores[AStore].FindDescendantNames(AName);  // dl:ok index-possibly-out-of-range@e8f4 -- REVIEWED 2026-12-08 LINTPERF: AStore is always STORE_PROJECT or STORE_LIB, the walker's own constants (as in Sym / PathOf)
  FDescNames.Add(K, Result);
end;

function TTaintWalker.SymbolsNamed(AStore: Integer; const AName: string): TArray<TSymbol>;
var
  K: string;
begin
  K:= Format('%d|%s', [AStore, AName]);
  if FExactSyms.TryGetValue(K, Result) then Exit;
  Result:= FStores[AStore].FindSymbolsByExactName(AName);  // dl:ok index-possibly-out-of-range@13c6 -- REVIEWED 2026-12-08 LINTPERF: AStore is always STORE_PROJECT or STORE_LIB, the walker's own constants (as in Sym / PathOf)
  FExactSyms.Add(K, Result);
end;

function TTaintWalker.ResolvedCallersOf(ATargetId: Int64): TArray<TResolvedCaller>;
begin
  if FCallersOf.TryGetValue(ATargetId, Result) then Exit;
  Result:= FStores[STORE_PROJECT].FindResolvedCallers(ATargetId);
  FCallersOf.Add(ATargetId, Result);
end;

function TTaintWalker.FieldWritersOf(AStore: Integer; const AOwners: TArray<Int64>; const AName: string): TArray<TDataFlowRow>;
var
  K : string;
  Id: Int64;
begin
  K:= Format('%d|%s|', [AStore, AName]);
  for Id in AOwners do K:= K + IntToStr(Id) + ',';
  if FFieldWrites.TryGetValue(K, Result) then Exit;
  Result:= FStores[AStore].GetFieldWriters(AOwners, AName);  // dl:ok index-possibly-out-of-range@1ee2 -- REVIEWED 2026-12-08 LINTPERF: AStore is always STORE_PROJECT or STORE_LIB, the walker's own constants (as in Sym / PathOf)
  FFieldWrites.Add(K, Result);
end;

function TTaintWalker.GlobalWritersOf(AStore: Integer; const AName: string): TArray<TDataFlowRow>;
var
  K: string;
begin
  K:= Format('%d|%s', [AStore, AName]);
  if FGlobalWrites.TryGetValue(K, Result) then Exit;
  Result:= FStores[AStore].GetGlobalWriters(AName, 0);  // dl:ok index-possibly-out-of-range@921c -- REVIEWED 2026-12-08 LINTPERF: AStore is always STORE_PROJECT or STORE_LIB, the walker's own constants (as in Sym / PathOf)
  FGlobalWrites.Add(K, Result);
end;

function TTaintWalker.PathOf(AStore: Integer; AFileId: Int64): string;
var
  K: string;
begin
  K:= Format('%d|%d', [AStore, AFileId]);
  if FPaths.TryGetValue(K, Result) then Exit;
  Result:= FStores[AStore].GetFilePath(AFileId);
  FPaths.Add(K, Result);
end;

{ The source lines of a file (read once per run); nil when the file is unreadable. }
function TTaintWalker.LinesOf(AStore: Integer; AFileId: Int64): TArray<string>;
var
  K   : string;
  Path: string;
begin
  K:= Format('%d|%d', [AStore, AFileId]);
  if FLines.TryGetValue(K, Result) then Exit;
  Result:= nil;
  Path  := PathOf(AStore, AFileId);
  if (Path <> '') and TFile.Exists(Path) and CanReadSource(Path) then Result:= TSourceFile.ReadAllLines(Path);
  FLines.Add(K, Result);
end;

{ SLZ-TAINTFP: the receiver of a field write split into its base variable and the field
  names after it, element indexes dropped: 'pUnits[I]' -> 'pUnits' + '', 'pR.Sub[0]' ->
  'pR' + 'Sub'. }
function SplitReceiver(const ARecv: string; out ABase: string): string;
var
  S    : string;
  Prev : string;
  Parts: TArray<string>;
  I    : Integer;
  IndexRx: TRegEx;
begin
  { innermost index first, until none is left: 'a[b[0]].c' -> 'a[b].c' -> 'a.c' }
  IndexRx:= TRegEx.Create('\[[^\[\]]*\]');
  S:= ARecv;
  repeat
    Prev:= S;
    S:= IndexRx.Replace(S, '');
  until S = Prev;
  Parts:= S.Split(['.']);
  ABase:= if Length(Parts) > 0 then Trim(Parts[0]) else '';
  Result:= '';
  for I:= 1 to High(Parts) do
    if Trim(Parts[I]) <> '' then Result:= Result + IfThen(Result <> '', ',') + Trim(Parts[I]);
end;

{ SLZ-TAINTFP: the union of two comma lists of field names ('' = none), case-insensitive. }
function TagUnion(const A, B: string): string;
var
  N: string;
begin
  Result:= A;
  for N in B.Split([',']) do
    if (N <> '') and not InStrs(N, Result.Split([','])) then Result:= Result + IfThen(Result <> '', ',') + N;
end;

{ SLZ-TAINTFP: True when AId is in A. }
function InInt64s(AId: Int64; const A: TArray<Int64>): Boolean;
var
  V: Int64;
begin
  Result:= False;
  for V in A do
    if V = AId then Exit(True);
end;

{ SLZ-TAINTFP: S with every parameter marked as reaching the value through a call (a
  catalogued propagator bound to a PROJECT routine: its body is no path hop either; a
  library propagator cannot name a project record's field). }
function ViaCall(const S: TSummary): TSummary;
var
  I: Integer;
begin
  Result:= S;
  Result.PVia:= nil;
  SetLength(Result.PVia, Length(S.Params));
  for I:= 0 to High(Result.PVia) do Result.PVia[I]:= VIA_UNKNOWN;
end;

{ SLZ-TAINTFP: how many hits and parameters of S are field-tagged (a memo key whose tags
  change between rounds has changed). }
function TagCount(const S: TSummary): Integer;
var
  H: THit;
  T: string;
  V: string;
begin
  Result:= 0;
  for H in S.Hits do
    if H.Tag <> '' then Inc(Result);
  for T in S.PTags do
    if T <> '' then Inc(Result);
  for V in S.PVia do
    if V <> '' then Inc(Result);
end;

{ SLZ-TAINTFP: records that a tagged field named AName is symbol AId (-1 = not bound). }
procedure TTaintWalker.NoteTagId(const AName: string; AId: Int64);
var
  Ids: TArray<Int64>;
begin
  if not FTagIds.TryGetValue(LowerCase(AName), Ids) then Ids:= nil;
  if InInt64s(AId, Ids) then Exit;
  FTagIds.AddOrSetValue(LowerCase(AName), Ids + [AId]);
  Inc(FTagIdsVer);
end;

{ v1523 TAINT-TRIAGE: ALines[AFrom..ATo] (0-based) with every comment ('//', braces,
  paren-star) and string literal blanked to spaces, columns kept: a field name in a
  comment or a literal does not read the field. The scan starts outside any comment. }
function CodeOnly(const ALines: TArray<string>; AFrom, ATo: Integer): TArray<string>;
var
  S      : string;
  I      : Integer;
  J      : Integer;
  InBrace: Boolean;
  InParen: Boolean;
  InStr  : Boolean;
begin
  SetLength(Result, ATo - AFrom + 1);
  InBrace:= False;
  InParen:= False;
  var Shown: TArray<string>:= HideTextBlockLines(Copy(ALines, AFrom, Length(Result)));
  for I:= AFrom to ATo do
  begin
    S:= Shown[I - AFrom];
    InStr:= False;
    J:= 1;
    while J <= Length(S) do
    begin
      if InBrace then
      begin
        InBrace:= S[J] <> '}';
        S[J]:= ' ';
      end
      else if InParen then
      begin
        if (S[J] = '*') and (J < Length(S)) and (S[J + 1] = ')') then
        begin
          InParen:= False;
          S[J]:= ' ';
          Inc(J);
        end;
        S[J]:= ' ';
      end
      else if InStr then
      begin
        { a doubled quote inside a literal closes and reopens it: same blanking }
        InStr:= S[J] <> '''';
        if InStr then S[J]:= ' ';
      end
      else if S[J] = '''' then InStr:= True
      else if S[J] = '{' then
      begin
        InBrace:= True;
        S[J]:= ' ';
      end
      else if (S[J] = '(') and (J < Length(S)) and (S[J + 1] = '*') then
      begin
        InParen:= True;
        S[J]:= ' ';
        Inc(J);
        S[J]:= ' ';
      end
      else if (S[J] = '/') and (J < Length(S)) and (S[J + 1] = '/') then
      begin
        S:= Copy(S, 1, J - 1) + StringOfChar(' ', Length(S) - J + 1);
        Break;
      end;
      Inc(J);
    end;
    Result[I - AFrom]:= S;
  end;
end;

{ SLZ-TAINTFP: True when the implementation of S names one of ANames (comma list) as a
  whole word in its CODE, read or write (v1523 TAINT-TRIAGE: comments and string literals
  are blanked first -- an English 'error' in a dl:ok reason kept a FieldOut hit alive).
  Unknown body text answers True: only a proven absence lets a field-tagged hit go. }
function TTaintWalker.BodyMentions(AStore: Integer; const S: TSymbol; const ANames: string): Boolean;
var
  K    : string;
  Lines: TArray<string>;
  Code : TArray<string>;
  Names: TArray<string>;
  Rx   : TRegEx;
  I    : Integer;
begin
  K:= Format('%d|%d|%s|%d', [AStore, S.Id, ANames, FTagIdsVer]);
  if FMentions.TryGetValue(K, Result) then Exit;
  Lines:= LinesOf(AStore, S.FileId);
  Result:= True;
  if (S.ImplStartLine > 0) and (S.ImplEndLine >= S.ImplStartLine) and (S.ImplEndLine <= Length(Lines)) then
  begin
    Names:= ANames.Split([',']);
    for I:= 0 to High(Names) do Names[I]:= TRegEx.Escape(Names[I]);
    Rx:= TRegEx.Create('\b(' + string.Join('|', Names) + ')\b', [roIgnoreCase]);
    Code:= CodeOnly(Lines, S.ImplStartLine - 1, S.ImplEndLine - 1);
    Result:= False;
    for I:= S.ImplStartLine - 1 to S.ImplEndLine - 1 do
    begin
      for var M in Rx.Matches(Code[I - S.ImplStartLine + 1]) do
      begin
        { a mention bound to a field symbol that is NOT one of the tagged ones (another
          record's Error) does not count; unbound or unknown counts }
        var Ids: TArray<Int64>;
        if not FTagIds.TryGetValue(LowerCase(M.Value), Ids) or (Ids = nil) or InInt64s(-1, Ids) then Result:= True
        else
        begin
          var R:= Resolve(AStore, S, S.FileId, I + 1, M.Index, M.Value);
          Result:= (not R.Found) or (R.Sym.Id <= 0) or InInt64s(R.Sym.Id, Ids);
        end;
        if Result then Break;
      end;
      if Result then Break;
    end;
  end;
  FMentions.AddOrSetValue(K, Result);
end;

{ 1.68 FP168-MISC-B FP151-5 (owner ruling OQ10: FileExists is no sanitizer, but a guarded
  command sink is a hint). True when the body of sink routine X, from its first line up to the
  sink line ARow.DstLine, tests FileExists(G) / DirectoryExists(G) / TFile.Exists(G) /
  TDirectory.Exists(G) and the sink line names G or a
  local assigned from G after the test (`CmdLine := '"' + G + '" ' + Args`, one assignment
  level). Text-level over CodeOnly lines; a guard on another value (a config file) is no guard.
  The guard's own text is blanked on the sink line first, so `if FileExists(Cfg) then
  ShellExecute(.., Exe, ..)` does not count as guarding Exe. }
function TTaintWalker.ExistsGuarded(const X: TSymbol; const ARow: TDataFlowRow): Boolean;
var
  Lines : TArray<string>;
  Code  : TArray<string>;
  Last  : Integer;
  I, J  : Integer;
  G     : TMatch;
  A     : TMatch;
  Names : TArray<string>;
  Sink  : string;
  Gate  : string;
  GuardRx : TRegEx;
  AssignRx: TRegEx;
begin
  Result:= False;
  GuardRx:= TRegEx.Create(EXISTS_GUARD_RX, [roIgnoreCase]);
  AssignRx:= TRegEx.Create(ASSIGN_LHS_RX);
  Lines:= LinesOf(STORE_PROJECT, X.FileId);
  if (X.ImplStartLine <= 0) or (ARow.DstLine < X.ImplStartLine) or (ARow.DstLine > Length(Lines)) then Exit;
  Code:= CodeOnly(Lines, X.ImplStartLine - 1, ARow.DstLine - 1);
  Last:= High(Code);
  if Last < 0 then Exit;
  Sink:= GuardRx.Replace(Code[Last], '');
  for I:= 0 to Last do
    for G in GuardRx.Matches(Code[I]) do
    begin
      Names:= [G.Groups[1].Value];
      for J:= I + 1 to Last - 1 do
      begin
        A:= AssignRx.Match(Code[J]);
        Gate:= '\b(' + string.Join('|', Names) + ')\b';
        if A.Success and TRegEx.IsMatch(Copy(Code[J], A.Length + 1, MaxInt), Gate, [roIgnoreCase]) then
          Names:= Names + [A.Groups[1].Value];
      end;
      if TRegEx.IsMatch(Sink, '\b(' + string.Join('|', Names) + ')\b', [roIgnoreCase]) then Exit(True);
    end;
end;

{ Argument AIndex (0-based) of an argument list as CallArgText gives it, literals blanked; '' when there is none. }
function ArgText(const AArgs: string; AIndex: Integer): string;
begin
  Result:= '';
  var S: string:= CodeOnly([AArgs], 0, 0)[0];
  var Depth: Integer:= 0;
  var Arg: Integer:= 0;
  for var C: Char in S do
  begin
    if CharInSet(C, ['(', '[']) then Inc(Depth)
    else if CharInSet(C, [')', ']']) then Dec(Depth);
    if (C = ',') and (Depth = 0) then Inc(Arg)
    else if Arg = AIndex then Result:= Result + C;  // dl:ok concat-in-loop@2a56 -- one call argument, tens of characters
  end;
end;

{ The folder tests in the body of X (FOLDER_GUARD_RX, DOTDOT_GUARD_RX): the line of each and the text that names the tested
  value. Read once per routine. }
function TTaintWalker.FolderTestsOf(AStore: Integer; const X: TSymbol): TArray<TFolderTest>;
var
  Found: TArray<TFolderTest>;

  procedure Note(ALine: Integer; const AMatch: TMatch);
  begin
    var T: TFolderTest:= Default(TFolderTest);
    T.Line:= ALine;
    for var G: Integer:= 1 to AMatch.Groups.Count - 1 do
      if AMatch.Groups[G].Success then T.Names:= T.Names + ' ' + AMatch.Groups[G].Value;
    Found:= Found + [T];
  end;

begin
  var Key: string:= Format('%d|%d', [AStore, X.Id]);
  if FFolderTests.TryGetValue(Key, Result) then Exit;
  Found:= nil;
  var Lines: TArray<string>:= LinesOf(AStore, X.FileId);
  if (X.ImplStartLine > 0) and (X.ImplEndLine >= X.ImplStartLine) and (X.ImplEndLine <= Length(Lines)) then
  begin
    var Code: TArray<string>:= CodeOnly(Lines, X.ImplStartLine - 1, X.ImplEndLine - 1);
    for var I: Integer:= 0 to High(Code) do
    begin
      for var M: TMatch in FFolderRx.Matches(Code[I]) do Note(X.ImplStartLine + I, M);
      for var M: TMatch in FDotDotRx.Matches(Lines[X.ImplStartLine - 1 + I]) do
        if Copy(Code[I], M.Index, 1) = Copy(M.Value, 1, 1) then Note(X.ImplStartLine + I, M);  { not inside a comment }
    end;
  end;
  Result:= Found;
  FFolderTests.Add(Key, Result);
end;

{ 2.5 FPFIX25-5B: splits S at the commas that sit outside quotes and brackets. }
function SplitTopLevel(const S: string): TArray<string>;
begin
  Result:= nil;
  var Depth: Integer:= 0;
  var InStr: Boolean:= False;
  var From : Integer:= 1;
  for var I: Integer:= 1 to Length(S) do
    if S[I] = '''' then InStr:= not InStr
    else if not InStr then
      if CharInSet(S[I], ['(', '[']) then Inc(Depth)
      else if CharInSet(S[I], [')', ']']) then Dec(Depth)
      else if (S[I] = ',') and (Depth = 0) then
      begin
        Result:= Result + [Copy(S, From, I - From)];
        From:= I + 1;
      end;
  Result:= Result + [Copy(S, From, Length(S))];
end;

{ 2.5 FPFIX25-5B: the format types of a literal format text, one per argument slot (`%d` -> 'd', `%-8.3f` -> 'f');
  nil when the text uses an argument index (`%1:s`) or a `*` width, where slot and argument no longer pair by order. }
function FormatTypes(const AFormat: string): TArray<Char>;
begin
  Result:= nil;
  var I: Integer:= 1;
  while I <= Length(AFormat) do
    if AFormat[I] <> '%' then Inc(I)
    else if (I < Length(AFormat)) and (AFormat[I + 1] = '%') then Inc(I, 2)
    else
    begin
      Inc(I);
      while (I <= Length(AFormat)) and CharInSet(AFormat[I], ['-', '0'..'9', '.']) do Inc(I);
      if (I > Length(AFormat)) or CharInSet(AFormat[I], [':', '*']) then Exit(nil);
      Result:= Result + [AFormat[I]];
      Inc(I);
    end;
end;

{ 2.5 FPFIX25-5B: reads `Name(<format literal>, [<list>])` at the start of AText: the two argument texts, or False when the
  text is not that shape (a format that is not a literal, a list that is not a bracket, a third argument). }
function FormatCallArgs(const AText: string; out AFormat, AList: string): Boolean;
begin
  Result:= False;
  AFormat:= '';
  AList  := '';
  var Open: Integer:= Pos('(', AText);
  var Depth: Integer:= 0;
  var InStr: Boolean:= False;
  var Close: Integer:= 0;
  for var I: Integer:= Max(Open, 1) to Length(AText) do
    if AText[I] = '''' then InStr:= not InStr
    else if (not InStr) and (Close = 0) then
      if CharInSet(AText[I], ['(', '[']) then Inc(Depth)
      else if CharInSet(AText[I], [')', ']']) then
      begin
        Dec(Depth);
        if Depth = 0 then Close:= I;
      end;
  if (Open = 0) or (Close = 0) then Exit;
  var Args: TArray<string>:= SplitTopLevel(Copy(AText, Open + 1, Close - Open - 1));
  if Length(Args) <> 2 then Exit;
  AFormat:= Trim(Args[0]);
  AList  := Trim(Args[1]);
  Result:= (AFormat <> '') and (AFormat[1] = '''') and (Length(AList) > 1) and (AList[1] = '[') and (AList[Length(AList)] = ']');
end;

{ 2.5 FPFIX25-5B: the lower-case names that occur ONLY in argument slots whose format type is a number (`%d`, `%u`, `%x`,
  `%e`, `%f`, `%g`, `%n`, `%m`) in the Format call written at ALine/ACol, with a literal format text and a bracketed
  argument list. Such a slot prints digits: it cannot carry SQL text, whatever the name's flow says. A name that also
  occurs in a text slot is not listed. Text-level on the call, which may span lines; nil when the call is not that shape. }
function TTaintWalker.NumericFormatIds(AStore: Integer; AFileId: Int64; ALine, ACol: Integer): TArray<string>;
const
  MAX_CALL_LINES = 12;
  NUMERIC_TYPES  = ['d', 'D', 'u', 'U', 'x', 'X', 'e', 'E', 'f', 'F', 'g', 'G', 'n', 'N', 'm', 'M'];
begin
  Result:= nil;
  var Lines: TArray<string>:= LinesOf(AStore, AFileId);
  if (ALine < 1) or (ALine > Length(Lines)) or (ACol < 1) then Exit;
  var Text: string:= Copy(Lines[ALine - 1], ACol, MaxInt) + ' ' + string.Join(' ', Copy(Lines, ALine, MAX_CALL_LINES));
  var FormatArg, ListArg: string;
  if not FormatCallArgs(Text, FormatArg, ListArg) then Exit;
  var StrRx: TRegEx:= TRegEx.Create('''(([^'']|'''')*)''');
  { a format text that is one literal, or literals joined by +: anything else is not read }
  if not StrRx.Replace(FormatArg, '').Trim([' ', '+']).IsEmpty then Exit;
  var Joined: string:= TRegEx.Replace(FormatArg, '''\s*\+\s*''', '');
  var Literal: string:= Copy(Joined, 2, Length(Joined) - 2);
  var Types: TArray<Char>:= FormatTypes(Literal);
  var Elems: TArray<string>:= SplitTopLevel(Copy(ListArg, 2, Length(ListArg) - 2));
  if (Length(Types) = 0) or (Length(Elems) <> Length(Types)) then Exit;
  var IdRx   : TRegEx:= TRegEx.Create('[A-Za-z_][A-Za-z0-9_]*');
  var NumIds : TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var TextIds: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var E: Integer:= 0 to High(Elems) do
      for var M: TMatch in IdRx.Matches(StrRx.Replace(Elems[E], '')) do
        if CharInSet(Types[E], NUMERIC_TYPES) then NumIds.AddOrSetValue(LowerCase(M.Value), True)
        else TextIds.AddOrSetValue(LowerCase(M.Value), True);
    for var Id: string in NumIds.Keys do
      if not TextIds.ContainsKey(Id) then Result:= Result + [Id];
  finally
    TextIds.Free;
    NumIds.Free;
  end;
end;
{ 2.5 SQLINJNEG25: True when ABody (one routine as one line, its quote-doubling calls already blanked) also splices a text
  parameter as it is: an operand of a + (`.. + pTail`), or the whole result (`Result:= pTail`, `Exit(pTail)`). A parameter only
  tested, measured or copied to a local is not a splice. }
function SplicesRawParam(const ABody: string): Boolean;
const
  HEAD_RX  = '^[^(;]*\(([^)]*)\)';
  GROUP_RX = '(\w+(?:\s*,\s*\w+)*)\s*:\s*\w*(?:string|char|variant)\w*';
  RAW_RX   = '\+\s*%0:s\b|(?<![\w.])%0:s\b(?:\.\w+)*(?:\(\s*\))?\s*\+|\bResult\s*:=\s*%0:s\s*;|\bExit\s*\(\s*%0:s\s*\)';
begin
  Result:= False;
  var Code: string:= TRegEx.Replace(ABody, '''[^'']*''', '''''');
  var Head: TMatch:= TRegEx.Match(Code, HEAD_RX);
  if not Head.Success then Exit;
  for var Group: TMatch in TRegEx.Matches(Head.Groups[1].Value, GROUP_RX, [roIgnoreCase]) do
    for var Name: string in Group.Groups[1].Value.Split([',']) do
      if TRegEx.IsMatch(Code, Format(RAW_RX, [Trim(Name)]), [roIgnoreCase]) then Exit(True);
end;

{ 2.5 FPFIX25-5: True when the project function X quotes an identifier or a value: its body doubles the quote character
  (`Replace('"', '""')`, `Replace('''', '''''')`), so the text it hands back cannot end the quoted piece early -- the same
  protection QuotedStr gives. Not when it also hands back a text parameter unquoted (SplicesRawParam): one quoted part does
  not clean another. Text-level on the routine's own lines, cached per routine; a routine the lines of which are
  unreadable is not a quoter. }
function TTaintWalker.QuoteDoubler(AStore: Integer; const X: TSymbol): Boolean;
const
  PAIR_RX    = '(?:''"''\s*,\s*''""''|''''''''\s*,\s*''''''''''''(?!''))';
  DOUBLES_RX = 'Replace\b[^\r\n]*' + PAIR_RX;
  CALL_RX    = '(?:\w+\s*\.\s*)*\w*Replace\w*\s*\([^()]*' + PAIR_RX + '[^()]*\)';
begin
  var Key: string:= Format('%d|%d', [AStore, X.Id]);
  if FQuoteFns.TryGetValue(Key, Result) then Exit;
  Result:= False;
  var Lines: TArray<string>:= LinesOf(AStore, X.FileId);
  var Doubles: TRegEx:= TRegEx.Create(DOUBLES_RX, [roIgnoreCase]);
  if (X.ImplStartLine > 0) and (X.ImplEndLine <= Length(Lines)) then
  begin
    for var I: Integer:= X.ImplStartLine - 1 to X.ImplEndLine - 1 do
      if Doubles.IsMatch(Lines[I]) then Result:= True;
    var Body: string:= string.Join(' ', Copy(Lines, X.ImplStartLine - 1, X.ImplEndLine - X.ImplStartLine + 1));
    Result:= Result and not SplicesRawParam(TRegEx.Replace(Body, CALL_RX, '''''', [roIgnoreCase]));
  end;
  FQuoteFns.Add(Key, Result);
end;

{ 2.5 TAINTGUARD26: the class of a set bound -- a range is safe only inside one of A-Z, a-z, 0-9. }
type
  TBoundKind = (bkOther, bkUpper, bkLower, bkDigit);

function BoundKind(C: Char): TBoundKind;
begin
  case C of
    'A'..'Z': Result:= bkUpper;
    'a'..'z': Result:= bkLower;
    '0'..'9': Result:= bkDigit;
  else
    Result:= bkOther;
  end;
end;

{ 2.5 TAINTGUARD26: S without its blanks (a dotted chain `ACol . TableName` -> `ACol.TableName`). }
function NoBlanks(const S: string): string;
begin
  Result:= S.Replace(' ', '').Replace(#9, '');
end;

{ 2.5 TAINTGUARD26: True when the word AWord starts at AIndex of S and ends there (no identifier character follows). }
function WordAt(const S: string; AIndex: Integer; const AWord: string): Boolean;
begin
  var After: Integer:= AIndex + Length(AWord);
  Result:= SameText(Copy(S, AIndex, Length(AWord)), AWord)
    and ((After > Length(S)) or not IsNameChar(S[After]));
end;

{ 2.5 TAINTGUARD26: the `and` parts of the condition ACond (outer brackets already dropped); nil when a top-level `or` /
  `xor` joins it. }
function Conjuncts(const ACond: string): TArray<string>;
const
  KW_AND = 'and';
begin
  Result:= nil;
  var Depth: Integer:= 0;
  var From : Integer:= 1;
  for var I: Integer:= 1 to Length(ACond) do
    if ACond[I] = '(' then Inc(Depth)
    else if ACond[I] = ')' then Dec(Depth)
    else if (Depth = 0) and ((I = 1) or not IsNameChar(ACond[I - 1])) then
      if WordAt(ACond, I, 'or') or WordAt(ACond, I, 'xor') then Exit(nil)
      else if WordAt(ACond, I, KW_AND) then
      begin
        Result:= Result + [Trim(Copy(ACond, From, I - From))];
        From:= I + Length(KW_AND);
      end;
  Result:= Result + [Trim(Copy(ACond, From, MaxInt))];
end;

{ 2.5 TAINTGUARD26: True when every element of the set text AItems (`'A'..'Z', '0'..'9', '_'`) is a letter, digit, `_`, `$`
  or `.`, or a range inside one of A-Z, a-z, 0-9: no quote, blank, separator or operator can pass the set. }
function SafeCharSet(const AItems: string): Boolean;
const
  SAFE_ONE = ['A'..'Z', 'a'..'z', '0'..'9', '_', '$', '.'];
begin
  Result:= AItems.Trim <> '';
  var OneRx  : TRegEx:= TRegEx.Create('^''(?<c>.)''$');
  var RangeRx: TRegEx:= TRegEx.Create('^''(?<lo>.)''\s*\.\.\s*''(?<hi>.)''$');
  for var Item: string in AItems.Split([',']) do
  begin
    var M: TMatch:= RangeRx.Match(Trim(Item));
    if M.Success then
    begin
      var Lo: Char:= M.Groups['lo'].Value[1];
      var Hi: Char:= M.Groups['hi'].Value[1];
      if (Lo > Hi) or (BoundKind(Lo) = bkOther) or (BoundKind(Lo) <> BoundKind(Hi)) then Result:= False;
    end
    else
    begin
      M:= OneRx.Match(Trim(Item));
      if not (M.Success and CharInSet(M.Groups['c'].Value[1], SAFE_ONE)) then Result:= False;
    end;
  end;
end;

{ 2.5 TAINTGUARD26: True when the project routine S is a Boolean function of ONE parameter whose body admits only letters,
  digits, `_`, `$` and `.`: a character loop over the parameter that exits False (or sets Result False) on
  `not CharInSet(C, [..])` / `not (C in [..])`, or an anchored `TRegEx.IsMatch(P, '^[..]..$')` built of such character
  classes only; and no `Exit(True)` elsewhere. Text-level on the routine's own lines. }
function TTaintWalker.ProvesCharSet(const S: TSymbol): Boolean;
const
  SIG_RX  = '^\(\s*(?:const\s+)?(?<p>[A-Za-z_]\w*)\s*:\s*\w+\s*\)\s*:\s*Boolean\s*;?\s*$';
  RX_SAFE = '^\^(?:\[(?:[A-Za-z0-9]-[A-Za-z0-9]|[A-Za-z0-9_$.])+\](?:[*+?]|\{\d+(?:,\d*)?\})?)+\$$';
  NOT_LEN = Length('not');
  ISM_LEN = Length('TRegEx');
begin
  Result:= False;
  var Sig: TMatch:= TRegEx.Match(Trim(S.Signature), SIG_RX, [roIgnoreCase]);
  var Lines: TArray<string>:= LinesOf(STORE_PROJECT, S.FileId);
  if not (Sig.Success and (S.ImplStartLine > 0) and (S.ImplEndLine >= S.ImplStartLine) and (S.ImplEndLine <= Length(Lines))) then Exit;
  var P: string:= Sig.Groups['p'].Value;
  var Raw: string:= string.Join(' ', Copy(Lines, S.ImplStartLine - 1, S.ImplEndLine - S.ImplStartLine + 1));
  var Code: string:= string.Join(' ', CodeOnly(Lines, S.ImplStartLine - 1, S.ImplEndLine - 1));
  if TRegEx.IsMatch(Code, '\bExit\s*\(\s*True\s*\)', [roIgnoreCase]) then Exit;
  var Elem: string:= '';
  var M: TMatch:= TRegEx.Match(Code, '\bfor\s+(?:var\s+)?(?<c>\w+)\s*(?::\s*\w+\s*)?in\s+' + P + '\b', [roIgnoreCase]);
  if M.Success then Elem:= M.Groups['c'].Value
  else
  begin
    M:= TRegEx.Match(Code, '\bfor\s+(?:var\s+)?(?<c>\w+)\s*(?::\s*\w+\s*)?:=.*?\bto\s+(?:High|Length)\s*\(\s*' + P + '\s*\)', [roIgnoreCase]);
    if M.Success then Elem:= P + '\s*\[\s*' + M.Groups['c'].Value + '\s*\]';
  end;
  if Elem <> '' then
    for var T: TMatch in TRegEx.Matches(Raw, '\bnot\s*(?:CharInSet\s*\(\s*' + Elem + '\s*,\s*\[(?<a>[^\]]*)\]\s*\)|\(\s*' + Elem
        + '\s+in\s*\[(?<b>[^\]]*)\]\s*\))\s*then\s+(?:Exit\s*\(\s*False\s*\)|Result\s*:=\s*False)', [roIgnoreCase]) do
      if (Copy(Code, T.Index, NOT_LEN) = Copy(Raw, T.Index, NOT_LEN))
         and SafeCharSet(if T.Groups['a'].Success then T.Groups['a'].Value else T.Groups['b'].Value) then Result:= True;
  var SafeRx: TRegEx:= TRegEx.Create(RX_SAFE);
  if not Result then
    for var T: TMatch in TRegEx.Matches(Raw, 'TRegEx\s*\.\s*IsMatch\s*\(\s*' + P + '\s*,\s*''(?<rx>[^'']*)''\s*\)', [roIgnoreCase]) do
      if (Copy(Code, T.Index, ISM_LEN) = Copy(Raw, T.Index, ISM_LEN)) and SafeRx.IsMatch(T.Groups['rx'].Value) then Result:= True;
end;

{ 2.5 TAINTGUARD26: True when every project routine named AName (at least one) proves a restricted character set
  (ProvesCharSet), or when the taint config lists AName as a sanitizer of the sql category. Cached per name; anything
  not proven is no guard. }
function TTaintWalker.RestrictsChars(AFileId: Int64; const AName: string): Boolean;
begin
  var Key: string:= AFileId.ToString + '|' + LowerCase(AName);
  if FGuardFns.TryGetValue(Key, Result) then Exit;
  Result:= False;
  for var SanNo: Integer in EntriesNamed(FSanByName, AName) do
    if InStrs(TAINT_CAT_SQL, FCfg.Sanitizers[SanNo].Sanitizes) then Result:= True;
  if not Result then
  begin
    var Any: Boolean:= False;
    var All: Boolean:= True;
    for var S: TSymbol in InReach(FStores[STORE_PROJECT], AFileId, SymbolsNamed(STORE_PROJECT, AName)) do
      if IsRoutine(S) then
      begin
        Any:= True;
        All:= All and ProvesCharSet(S);
      end;
    Result:= Any and All;
  end;
  FGuardFns.Add(Key, Result);
end;

{ 2.5 TAINTGUARD26: the whitelist guards in the main block of X: `if not G(E) then Exit | Exit(..) | raise .. | begin ..
  Exit; end` and `if not (G1(E1) and G2(E2) ..) then ..`, where G is a RestrictsChars predicate of one argument. A guard
  nested in another statement, a top-level `or` / `xor`, or an exit branch whose last statement is not Exit / raise:
  none. Cached per routine. }
function TTaintWalker.SqlGuardsOf(AStore: Integer; const X: TSymbol): TArray<TSqlGuard>;
const
  KW_THEN  = 'then';
  KW_BEGIN = 'begin';
  IF_SPAN  = 64;
var
  Code  : string;
  Starts: TArray<Integer>;
  Found : TArray<TSqlGuard>;
  IdRx  : TRegEx;
  ExitRx: TRegEx;
  PartRx: TRegEx;
  WordRx: TRegEx;

  function LineAt(APos: Integer): Integer;
  begin
    Result:= X.ImplStartLine;
    for var I: Integer:= 0 to High(Starts) do
      if Starts[I] <= APos then Result:= X.ImplStartLine + I;
  end;

  { the index just past the bracket that closes the one at AOpen; 0 when none }
  function CloseOf(AOpen: Integer): Integer;
  begin
    Result:= 0;
    var Depth: Integer:= 0;
    var I: Integer:= AOpen;
    while (Result = 0) and (I <= Length(Code)) do
    begin
      if Code[I] = '(' then Inc(Depth)
      else if Code[I] = ')' then
      begin
        Dec(Depth);
        if Depth = 0 then Result:= I + 1;
      end;
      Inc(I);
    end;
  end;

  function SkipBlanks(APos: Integer): Integer;
  begin
    Result:= APos;
    while (Result <= Length(Code)) and (Code[Result] <= ' ') do Inc(Result);
  end;

  { the end of the condition `G(..)` or `( .. )` that starts at AFrom; 0 when it is neither }
  function CondEnd(AFrom: Integer): Integer;
  begin
    Result:= 0;
    var P: Integer:= AFrom;
    if (P <= Length(Code)) and (Code[P] <> '(') then
    begin
      var Id: TMatch:= IdRx.Match(Copy(Code, P, MaxInt));
      P:= if Id.Success then P + Id.Length else 0;
    end;
    if (P > 0) and (P <= Length(Code)) and (Code[P] = '(') then Result:= CloseOf(P);
  end;

  { the end of the exit branch that starts at P: Exit / raise up to its `;`, or a begin .. end whose last statement is
    Exit / raise; 0 when the branch is not one of those }
  function ExitBranchEnd(P: Integer): Integer;
  begin
    Result:= 0;
    var Tail: string:= Copy(Code, P, MaxInt);
    if ExitRx.IsMatch(Tail) then Exit(P + Max(Pos(';', Tail), 1) - 1);
    if not WordAt(Tail, 1, KW_BEGIN) then Exit;
    var Depth: Integer:= 0;
    for var W: TMatch in WordRx.Matches(Tail) do
    begin
      if SameText(W.Value, 'end') then Dec(Depth)
      else if not SameText(W.Value, 'if') then Inc(Depth);
      if Depth = 0 then
      begin
        var Inner: string:= Copy(Tail, Length(KW_BEGIN) + 1, W.Index - Length(KW_BEGIN) - 1).Trim.TrimRight([';', ' ', #9, #10, #13]);
        var Last: string:= Trim(Copy(Inner, LastDelimiter(';', Inner) + 1, MaxInt));
        if ExitRx.IsMatch(Last) then Result:= P + W.Index - 1;
        Break;
      end;
    end;
  end;

  procedure Parse(AAfterNot: Integer);
  begin
    var CondFrom: Integer:= SkipBlanks(AAfterNot);
    var CondTo  : Integer:= CondEnd(CondFrom);
    if CondTo = 0 then Exit;
    var P: Integer:= SkipBlanks(CondTo);
    var EndPos: Integer:= if WordAt(Code, P, KW_THEN) then ExitBranchEnd(SkipBlanks(P + Length(KW_THEN))) else 0;
    if EndPos = 0 then Exit;
    var Cond: string:= Trim(Copy(Code, CondFrom, CondTo - CondFrom));
    if Cond.StartsWith('(') and (CloseOf(CondFrom) = CondTo) then Cond:= Trim(Copy(Cond, 2, Length(Cond) - 2));
    for var Part: string in Conjuncts(Cond) do
    begin
      var C: TMatch:= PartRx.Match(Part);
      if C.Success and RestrictsChars(X.FileId, C.Groups['g'].Value) then
      begin
        var G: TSqlGuard;
        G.Expr:= LowerCase(NoBlanks(C.Groups['e'].Value));
        G.EndLine:= LineAt(EndPos);
        Found:= Found + [G];
      end;
    end;
  end;

begin
  var Key: string:= Format('%d|%d', [AStore, X.Id]);
  if FSqlGuards.TryGetValue(Key, Result) then Exit;
  Found:= nil;
  IdRx  := TRegEx.Create('^[A-Za-z_]\w*\s*');
  ExitRx:= TRegEx.Create('^(Exit|raise)\b', [roIgnoreCase]);
  PartRx:= TRegEx.Create('^(?<g>[A-Za-z_]\w*)\s*\(\s*(?<e>[A-Za-z_]\w*(?:\s*\.\s*[A-Za-z_]\w*)*)\s*\)$');
  WordRx:= TRegEx.Create('\b(begin|try|case|asm|end|if)\b', [roIgnoreCase]);
  var Lines: TArray<string>:= LinesOf(AStore, X.FileId);
  if (X.ImplStartLine > 0) and (X.ImplEndLine >= X.ImplStartLine) and (X.ImplEndLine <= Length(Lines)) then
  begin
    var Parts: TArray<string>:= CodeOnly(Lines, X.ImplStartLine - 1, X.ImplEndLine - 1);
    SetLength(Starts, Length(Parts));
    var At0: Integer:= 1;
    for var I: Integer:= 0 to High(Parts) do
    begin
      Starts[I]:= At0;
      Inc(At0, Length(Parts[I]) + 1);
    end;
    Code:= string.Join(#10, Parts);
    { the main block: the last `begin` met at depth 0; a guard counts at depth 1 of it, after `;` or that `begin` }
    var Depth: Integer:= 0;
    var MainAt: Integer:= 0;
    var Cands: TArray<Integer>:= nil;
    for var W: TMatch in WordRx.Matches(Code) do
      if SameText(W.Value, 'if') then
      begin
        var Before: string:= TrimRight(Copy(Code, 1, W.Index - 1));
        if (Depth = 1) and (Before.EndsWith(';') or Before.ToLower.EndsWith(KW_BEGIN)) then Cands:= Cands + [W.Index];
      end
      else if SameText(W.Value, 'end') then Dec(Depth)
      else
      begin
        if (Depth = 0) and SameText(W.Value, KW_BEGIN) then
        begin
          MainAt:= W.Index;
          Cands:= nil;
        end;
        Inc(Depth);
      end;
    var IfNotRx: TRegEx:= TRegEx.Create('^if\s+not\b', [roIgnoreCase]);
    for var At: Integer in Cands do
      if At > MainAt then
      begin
        var N: TMatch:= IfNotRx.Match(Copy(Code, At, IF_SPAN));
        if N.Success then Parse(At + N.Length);
      end;
  end;
  Result:= Found;
  FSqlGuards.Add(Key, Result);
end;

{ 2.5 TAINTGUARD26: True when a guard of X proves the dotted chain AExpr (lower case, no blanks) before line ASiteLine and
  nothing between the guard's end and ASiteLine writes it: no assignment to AExpr or a prefix of it, no prefix passed
  bare as a call argument (a var parameter), no `with`. }
function TTaintWalker.GuardHolds(AStore: Integer; const X: TSymbol; const AExpr: string; ASiteLine: Integer): Boolean;
begin
  Result:= False;
  var Segs: TArray<string>:= AExpr.Split(['.']);
  var Prefixes: TArray<string>:= nil;
  for var K: Integer:= 1 to Length(Segs) do
    Prefixes:= Prefixes + [string.Join('\s*\.\s*', Copy(Segs, 0, K))];
  var WriteRx: TRegEx:= TRegEx.Create('\bwith\b|(?<![\w.])(?:' + string.Join('|', Prefixes) + ')\s*(?:(?:\[[^\]]*\]\s*)?:=|[,)])',
    [roIgnoreCase]);
  for var G: TSqlGuard in SqlGuardsOf(AStore, X) do
    if (G.Expr = AExpr) and (G.EndLine < ASiteLine) then
    begin
      var Clean: Boolean:= True;
      for var S: string in CodeOnly(LinesOf(AStore, X.FileId), G.EndLine, ASiteLine - 2) do
        if WriteRx.IsMatch(S) then Clean:= False;
      if Clean then Exit(True);
    end;
end;

{ 2.5 TAINTGUARD26: ARows (the rows of the sink or propagator call written at ALine/ACol in X) without the rows whose value
  a whitelist guard proves (GuardHolds). A row with a position reads the dotted chain there; a parameter row reads every
  chain of the statement that starts with its name and is dropped only when there is one and each is guarded. A row that
  came through a local, a chain followed by `(` or `[`, or a statement that cannot be read: kept. }
function TTaintWalker.GuardFiltered(AStore: Integer; const X: TSymbol; AFileId: Int64; ALine, ACol: Integer;
                                    const ARows: TArray<TDataFlowRow>): TArray<TDataFlowRow>;
const
  MAX_STMT_LINES = 12;
  CHAIN_RX = '[A-Za-z_]\w*(?:\s*\.\s*[A-Za-z_]\w*)*';

  { the chain M of S is a plain value: no call bracket or index follows it }
  function PlainValue(const S: string; const M: TMatch): Boolean;
  begin
    var Rest: string:= TrimLeft(Copy(S, M.Index + M.Length, MaxInt));
    Result:= (Rest = '') or not CharInSet(Rest[1], ['(', '[']);
  end;

begin
  Result:= ARows;
  if (AStore <> STORE_PROJECT) or (SqlGuardsOf(AStore, X) = nil) then Exit;
  var Lines: TArray<string>:= LinesOf(AStore, AFileId);
  if (ALine < 1) or (ALine > Length(Lines)) or (ACol < 1) then Exit;
  var Last: Integer:= Min(Min(ALine - 1 + MAX_STMT_LINES, Length(Lines) - 1), Max(X.ImplEndLine - 1, ALine - 1));
  var Code: TArray<string>:= CodeOnly(Lines, ALine - 1, Last);
  Code[0]:= StringOfChar(' ', ACol - 1) + Copy(Code[0], ACol, MaxInt);
  var Stmt: string:= string.Join(' ', Code);
  if Stmt.Contains(';') then Stmt:= Copy(Stmt, 1, Pos(';', Stmt) - 1);
  var ChainRx: TRegEx:= TRegEx.Create(CHAIN_RX);
  Result:= nil;
  for var Row: TDataFlowRow in ARows do
  begin
    var Drop: Boolean:= False;
    if (not Row.ViaLocal) and (Row.SrcLine > 0) then
    begin
      if InRange(Row.SrcLine, ALine, Length(Lines)) then
      begin
        var S: string:= CodeOnly(Lines, Row.SrcLine - 1, Row.SrcLine - 1)[0];
        for var M: TMatch in ChainRx.Matches(S) do
          if InRange(Row.SrcCol, M.Index, M.Index + M.Length - 1) then
            Drop:= PlainValue(S, M) and GuardHolds(AStore, X, LowerCase(NoBlanks(M.Value)), ALine);
      end;
    end
    else if (not Row.ViaLocal) and (Row.SrcKind = DF_SRC_PARAM) then
    begin
      var Name: string:= LowerCase(Row.SrcName);
      var Seen: Integer:= 0;
      var Held: Integer:= 0;
      for var M: TMatch in ChainRx.Matches(Stmt) do
      begin
        var Ch: string:= LowerCase(NoBlanks(M.Value));
        if (Ch <> Name) and not Ch.StartsWith(Name + '.') then Continue;
        Inc(Seen);
        if PlainValue(Stmt, M) and GuardHolds(AStore, X, Ch, ALine) then Inc(Held);
      end;
      Drop:= (Seen > 0) and (Held = Seen);
    end;
    if not Drop then Result:= Result + [Row];
  end;
end;

{ True when the body of X, up to line ALastLine, tests that a path stays inside a folder, or holds no parent-folder part,
  and the tested value is connected with the text AUse: named in it, or linked to a name in it by assignments in either
  direction (`Full := TPath.Combine(Dest, N)` -- testing Full covers a sink that names N). AUse = 'Result' asks whether
  the value X hands back is tested. Text-level, and it leans to silence: a wrong link hides a finding, it never invents one. }
function TTaintWalker.FolderChecked(AStore: Integer; const X: TSymbol; ALastLine: Integer; const AUse: string): Boolean;
var
  Code  : TArray<string>;
  Linked: TArray<string>;
  M     : TMatch;
  I     : Integer;

  function Touches(const S: string): Boolean;
  begin
    Result:= False;
    for var W: TMatch in FValueRx.Matches(S) do
      if InStrs(W.Value, Linked) then Exit(True);
  end;

  procedure Link(const S: string);
  begin
    for var W: TMatch in FValueRx.Matches(S) do
      if not InStrs(W.Value, Linked) then Linked:= Linked + [W.Value];
  end;

begin
  Result:= False;
  var Tests: TArray<TFolderTest>:= FolderTestsOf(AStore, X);
  if (Tests = nil) or (Tests[0].Line > ALastLine) or (ALastLine > X.ImplEndLine) then Exit;
  Code:= CodeOnly(LinesOf(AStore, X.FileId), X.ImplStartLine - 1, ALastLine - 1);
  Linked:= nil;
  Link(AUse);
  { backwards: what the used values were built from; then forwards: what was built from those }
  for I:= High(Code) downto 0 do
  begin
    M:= FAssignRx.Match(Code[I]);
    if M.Success and InStrs(M.Groups[1].Value, Linked) then Link(Copy(Code[I], M.Length + 1, MaxInt));
  end;
  for var S: string in Code do
  begin
    M:= FAssignRx.Match(S);
    if M.Success and Touches(Copy(S, M.Length + 1, MaxInt)) then Link(M.Groups[1].Value);
  end;
  for var T: TFolderTest in Tests do
    if (T.Line <= ALastLine) and Touches(T.Names) then Exit(True);
end;
{ True when the body of X, up to line ALastLine, looks for a line break or replaces one: the header text it builds is
  taken as checked. Text-level and for the whole routine, so it leans to silence. }
function TTaintWalker.BreaksHandled(AStore: Integer; const X: TSymbol; ALastLine: Integer): Boolean;
begin
  Result:= False;
  var Lines: TArray<string>:= LinesOf(AStore, X.FileId);
  if (X.ImplStartLine <= 0) or (ALastLine < X.ImplStartLine) or (ALastLine > Length(Lines)) then Exit;
  var BreakRx: TRegEx:= TRegEx.Create(BREAK_RX, [roIgnoreCase]);
  var BreakTestRx: TRegEx:= TRegEx.Create(BREAK_TEST_RX, [roIgnoreCase]);
  for var S: string in CodeOnly(Lines, X.ImplStartLine - 1, ALastLine - 1) do
    if BreakRx.IsMatch(S) and BreakTestRx.IsMatch(S) then Exit(True);
end;

{ True when the rule being evaluated takes a value of ASource as harmless: the row names other categories, or the rule is
  about mail headers (or the sink is remote_only) and the value does not come from another machine. }
function TTaintWalker.Trusts(const ASource: TTaintSourceEntry): Boolean;
begin
  Result:= ((ASource.Categories <> nil) and not InStrs(FCat, ASource.Categories))
    or ((FRemoteSink or MatchText(FCat, [TAINT_CAT_MAIL, TAINT_CAT_CRYPTO])) and not ASource.Remote);
end;

{ The name a hit of ASource carries in the message: Type.Member, or the bare routine. }
function SourceTitle(const ASource: TTaintSourceEntry): string;
begin
  Result:= if OwnerSeg(ASource.Name) <> '' then OwnerSeg(ASource.Name) + '.' + LastSeg(ASource.Name) else LastSeg(ASource.Name);
end;

{ 2.8 PREC28-B: the hit starts at a value the user of the program chose with the same rights the program has: the command
  line, the environment, own settings, a file dialog, a folder typed into a control. Asked for command and path sinks. }
function TTaintWalker.OwnInput(const AHit: THit; const ACat: string): Boolean;
begin
  Result:= False;
  if not MatchText(ACat, [TAINT_CAT_CMD, TAINT_CAT_PATH]) then Exit;
  for var Src: TTaintSourceEntry in FCfg.Sources do
    if (Src.Local or InStrs(ACat, Src.OwnCategories)) and SameText(Src.Kind, AHit.SrcKind)
       and SameText(SourceTitle(Src), AHit.SrcName) then Exit(True);
  { text of a control the walk knows by its name or its type only (EvalRef, step e) }
  Result:= (ACat = TAINT_CAT_PATH) and SameText(AHit.SrcKind, KIND_READ) and EndsText('.' + WEAK_TEXT_LEAF, AHit.SrcName);
end;

{ SLZ-TAINTFP: the fields of out parameter ARow.DstName that the sources of the 'outparam'
  row ARow are written into inside T, when T writes that parameter ONLY field by field
  ('pUnits[I].Error := Line'); '' (the whole value) otherwise: a library routine, a source
  not matched by a field write, or a body that assigns the parameter or one of its elements
  whole ('pUnits := ...', 'pUnits[I] := ...'). }
function TTaintWalker.FieldTagOf(AStore: Integer; const T: TSymbol; const ARow: TDataFlowRow): string;
var
  Lines: TArray<string>;
  Rx   : TRegEx;
  W    : TDataFlowRow;
  Base : string;
  Flds : string;
  I    : Integer;
begin
  Result:= '';
  if (AStore <> STORE_PROJECT) or (ARow.DstName = '') or (T.ImplStartLine <= 0) then Exit;
  Lines:= LinesOf(AStore, T.FileId);
  if (T.ImplEndLine < T.ImplStartLine) or (T.ImplEndLine > Length(Lines)) then Exit;
  Rx:= TRegEx.Create('\b' + TRegEx.Escape(ARow.DstName) + '\s*(\[[^\]]*\]\s*)*:=(?!\s*Default\s*\()', [roIgnoreCase]);
  { 2.3 TAINTREG23: `pOpts := Default(TOpts)` only clears the record -- no whole value of a source }
  for I:= T.ImplStartLine - 1 to T.ImplEndLine - 1 do
    if Rx.IsMatch(Lines[I]) then Exit;
  for W in RowsOf(AStore, T.Id, DF_DST_WRITE) do
    if (W.SrcKind = ARow.SrcKind) and (W.SrcIndex = ARow.SrcIndex) and (W.SrcLine = ARow.SrcLine)
       and (W.SrcCol = ARow.SrcCol) and SameText(W.SrcName, ARow.SrcName) then
    begin
      Flds:= SplitReceiver(W.DstReceiver, Base);
      if SameText(Base, ARow.DstName) then
      begin
        Result:= TagUnion(Result, TagUnion(Flds, W.DstName));
        for var N in Flds.Split([',']) do
          if N <> '' then NoteTagId(N, -1);
        var R:= Resolve(AStore, T, W.FileId, W.DstLine, W.DstCol, W.DstName);
        NoteTagId(W.DstName, if R.Found and (R.Sym.Id > 0) then R.Sym.Id else -1);
      end;
    end;
end;

{ SLZ-TAINTFP: ASum with every hit and parameter narrowed to fields ATag of an out
  parameter ('' leaves it as it is). A hit already narrowed deeper keeps its first TagAt
  and gains the names: either set may be what a later reader has to name. }
class function TTaintWalker.Tagged(const ASum: TSummary; const ATag: string): TSummary;
var
  I: Integer;
begin
  Result:= ASum;
  if ATag = '' then Exit;
  Result.Hits:= Copy(ASum.Hits);
  for I:= 0 to High(Result.Hits) do
  begin
    if Result.Hits[I].Tag = '' then
    begin
      Result.Hits[I].TagAt    := Length(Result.Hits[I].Path);
      Result.Hits[I].TagFields:= Result.Hits[I].Fields;
    end;
    Result.Hits[I].Tag:= TagUnion(Result.Hits[I].Tag, ATag);
  end;
  Result.PTags:= Copy(ASum.PTags);
  SetLength(Result.PTags, Length(Result.Params));
  for I:= 0 to High(Result.PTags) do Result.PTags[I]:= TagUnion(Result.PTags[I], ATag);
  Result.PVia:= Copy(ASum.PVia);
  SetLength(Result.PVia, Length(Result.Params));
end;

{ SLZ-TAINTFP: a hit that reached the sink only inside fields Tag of a record its callee
  wrote field by field, when nothing after that point can have taken those fields out:
  every later hop passes an argument (no 'through' / 'out param' hop, no field or global
  hop), and neither the routine of any hop from the tag on nor the sink routine names one
  of the fields. Not provable = not pruned. }
function TTaintWalker.FieldPruned(const H: THit; const ASink: TSymbol): Boolean;
var
  K   : Integer;
  Syms: TArray<TSymbol>;
  S   : TSymbol;
begin
  Result:= False;
  if (H.Tag = '') or (H.Fields <> H.TagFields) or (H.TagAt < 0) or (H.TagAt > High(H.Path)) then Exit;
  for K:= H.TagAt + 1 to High(H.Path) do
    if StartsText('through ', H.Path[K].Note) or StartsText('out param ', H.Path[K].Note) then Exit;
  for K:= H.TagAt to High(H.Path) do
  begin
    if not FLocSyms.TryGetValue(H.Path[K].Routine + '|' + H.Path[K].FilePath, Syms) then Exit;
    for S in Syms do
      if BodyMentions(STORE_PROJECT, S, H.Tag) then Exit;
  end;
  Result:= not BodyMentions(STORE_PROJECT, ASink, H.Tag);
end;

{ 2.3 TAINTREG23: the declared type of slot ASlot ('r' = the result, else the 0-based parameter index) in the
  routine declaration ASig ('(const A: T; out B, C: U): R'); '' when the declaration does not say. }
function SlotTypeOf(const ASig, ASlot: string): string;
begin
  Result:= '';
  var Close_: Integer:= ASig.LastIndexOf(')');
  if ASlot = VIA_RESULT then
  begin
    var Tail: string:= Trim(if Close_ >= 0 then ASig.Substring(Close_ + 1) else ASig);
    if Tail.StartsWith(':') then Result:= Trim(Tail.Substring(1).Split([';'])[0]);
    Exit;
  end;
  var Want: Integer;
  if (Close_ < 0) or not TryStrToInt(ASlot, Want) then Exit;
  var Open_: Integer:= ASig.IndexOf('(');
  if (Open_ < 0) or (Open_ > Close_) then Exit;
  var N: Integer:= 0;
  for var Group: string in ASig.Substring(Open_ + 1, Close_ - Open_ - 1).Split([';']) do
  begin
    var Colon: Integer:= Group.IndexOf(':');
    if Colon < 0 then Exit;
    var Names: Integer:= Length(Group.Substring(0, Colon).Split([',']));
    if Want < N + Names then Exit(Trim(Group.Substring(Colon + 1).Split(['='])[0]));
    Inc(N, Names);
  end;
end;

{ 2.3 TAINTREG23: True when a hit tagged with the record fields ATag cannot reach a value that its record parameter
  reaches only through the calls AVia (TSummary.PVia): every call is a project routine whose body names none of the
  fields, and whose result / out slot is of a type that cannot hold the record whole (it names no owner type of a
  tagged field, and is no TValue or bare generic). An unbound field, an unknown call or an unparsed declaration
  answers False: the tag only ends, as before 2.3. }
function TTaintWalker.ViaDrops(const AVia, ATag: string): Boolean;
begin
  var Owners: TArray<string>;
  Result:= (AVia <> '') and TagOwners(ATag, Owners);
  if not Result then Exit;
  var HoldsRx: TRegEx:= TRegEx.Create('\b(' + string.Join('|', Owners) + '|TValue)\b|^T\d?$', [roIgnoreCase]);
  var LeadRx: TRegEx:= TRegEx.Create('^[\w.]+');
  for var E: string in AVia.Split([',']) do
  begin
    var Parts: TArray<string>:= E.Split([':']);
    var Id: Int64;
    if (Length(Parts) <> 2) or not TryStrToInt64(Parts[0], Id) or (Id <= 0) then Exit(False);
    var S: TSymbol:= Sym(STORE_PROJECT, Id);
    var SlotType: string:= SlotTypeOf(S.Signature, Parts[1]);
    if (SlotType = '') or HoldsRx.IsMatch(SlotType) or BodyMentions(STORE_PROJECT, S, ATag) then Exit(False);
    { a project record or alias type can be the record under another name (TOptsAlias = TOpts) }
    for var T: TSymbol in InReach(FStores[STORE_PROJECT], S.FileId, SymbolsNamed(STORE_PROJECT, LastSeg(LeadRx.Match(SlotType).Value))) do
      if T.Kind in [skRecord, skTypeAlias] then Exit(False);
  end;
end;

{ 2.3 TAINTREG23: the owning types (regex-escaped names) of the tagged fields ATag; False when any field is unbound
  or has no known owner (NoteTagId). }
function TTaintWalker.TagOwners(const ATag: string; out AOwners: TArray<string>): Boolean;
begin
  AOwners:= nil;
  for var N: string in ATag.Split([',']) do
  begin
    var Ids: TArray<Int64>:= nil;
    if (N <> '') and not FTagIds.TryGetValue(LowerCase(N), Ids) then Ids:= [-1];
    for var Id: Int64 in Ids do
    begin
      var F: TSymbol:= if Id > 0 then Sym(STORE_PROJECT, Id) else Default(TSymbol);
      var P: TSymbol:= if F.ParentId > 0 then Sym(STORE_PROJECT, F.ParentId) else Default(TSymbol);
      if P.Name = '' then Exit(False);
      AOwners:= AOwners + [TRegEx.Escape(P.Name)];
    end;
  end;
  Result:= AOwners <> nil;
end;

{ 2.3 TAINTREG23: True when catalogued source ASource at ARow (a call inside X) reads the HOST environment -- the
  installation the tool runs in -- and the rule being evaluated is one of its host_categories (path / regex by
  default): its argument list is one of host_args (GetEnvironmentVariable('BDS')), or it is a registry read in a
  routine that opens only keys matching host_keys under HKEY_CURRENT_USER (TRegistry's root when none is set; a key
  is a literal or a string constant of the unit). Any other root, an unmatched or unresolved key, or no OpenKey
  at all is not host: the source stays a source. }
function TTaintWalker.HostTrusted(AStore: Integer; const X: TSymbol; const ASource: TTaintSourceEntry;
                                 const ARow: TDataFlowRow): Boolean;
begin
  var Cats: TArray<string>:= ASource.HostCategories;
  if Cats = nil then Cats:= [TAINT_CAT_PATH, TAINT_CAT_REGEX];
  Result:= ((ASource.HostArgs <> nil) or (ASource.HostKeys <> nil)) and InStrs(FCat, Cats);
  if not Result then Exit;
  if (ASource.HostArgs <> nil) and InStrs(CallArgText(AStore, ARow.FileId, ARow.SrcLine, ARow.SrcCol), ASource.HostArgs) then
    Exit;
  Result:= (ASource.HostKeys <> nil) and OpensOnlyHostKeys(AStore, X, ASource.HostKeys);
end;

{ 2.3 TAINTREG23: True when routine X opens at least one registry key, every key it opens (a literal or a string
  constant of its unit) matches one of the regexes AKeys, and every RootKey it sets is HKEY_CURRENT_USER. }
function TTaintWalker.OpensOnlyHostKeys(AStore: Integer; const X: TSymbol; const AKeys: TArray<string>): Boolean;
begin
  Result:= False;
  var Lines: TArray<string>:= LinesOf(AStore, X.FileId);
  if (X.ImplStartLine <= 0) or (X.ImplEndLine < X.ImplStartLine) or (X.ImplEndLine > Length(Lines)) then Exit;
  var Body: string:= string.Join(#10, Copy(Lines, X.ImplStartLine - 1, X.ImplEndLine - X.ImplStartLine + 1));
  for var M: TMatch in TRegEx.Matches(Body, HOST_ROOT_RX, [roIgnoreCase]) do
    if not SameText(LastSeg(M.Groups[1].Value), HOST_ROOT_KEY) then Exit;
  for var M: TMatch in TRegEx.Matches(Body, HOST_OPEN_RX, [roIgnoreCase]) do
  begin
    var Key: string:= M.Groups[1].Value;
    if Key.StartsWith('''') then Key:= Key.Substring(1, Length(Key) - 2)
    else
    begin
      var C: TMatch:= TRegEx.Match(string.Join(#10, Lines), '\b' + TRegEx.Escape(LastSeg(Key)) + '\s*=\s*''((?:[^'']|'''')*)''\s*;',
        [roIgnoreCase]);
      Key:= if C.Success then C.Groups[1].Value else '';
    end;
    var Known: Boolean:= False;
    for var K: string in AKeys do Known:= Known or ((Key <> '') and TRegEx.IsMatch(Key.Replace('''''', ''''), K, [roIgnoreCase]));
    if not Known then Exit(False);
    Result:= True;
  end;
end;

{ The argument list of the call whose name starts at (ALine, ACol), as written and
  trimmed; '' when the file is unreadable or the list does not close on that line. }
function TTaintWalker.CallArgText(AStore: Integer; AFileId: Int64; ALine, ACol: Integer): string;
var
  Lines: TArray<string>;
  S    : string;
  P    : Integer;
  Start: Integer;
  Depth: Integer;
  InStr: Boolean;
begin
  Result:= '';
  Lines:= LinesOf(AStore, AFileId);
  if (ALine < 1) or (ALine > Length(Lines)) or (ACol < 1) then Exit;
  S:= Lines[ALine - 1];
  P:= ACol;
  while (P <= Length(S)) and (IsNameChar(S[P]) or (S[P] = '.')) do Inc(P);
  while (P <= Length(S)) and (S[P] = ' ') do Inc(P);
  if (P > Length(S)) or not CharInSet(S[P], ['(', '[']) then Exit; { 2.4 TAINTTAIL24: X.Values['Key'] := V is an index write }
  Start:= P + 1;
  Depth:= 0;
  InStr:= False;
  while P <= Length(S) do
  begin
    if S[P] = '''' then InStr:= not InStr
    else if (not InStr) and CharInSet(S[P], ['(', '[']) then Inc(Depth)
    else if (not InStr) and CharInSet(S[P], [')', ']']) then
    begin
      Dec(Depth);
      if Depth = 0 then Exit(Trim(Copy(S, Start, P - Start)));
    end;
    Inc(P);
  end;
end;

{ 1.68 GAPS168 (G-73): the member read right after the call / indexed read whose name starts at
  (ALine, ACol) -- `AsString` in `Q.FieldByName('N').AsString`, in `Q.Fields[0].AsString` -- read
  from the source line: the name, then any balanced ( ) / [ ] groups, then `.` and an identifier.
  Returns the tail's 1-based column and its name in ATail; 0 when there is no such tail on the line. }
function TTaintWalker.ChainTailCol(AStore: Integer; AFileId: Int64; ALine, ACol: Integer; out ATail: string): Integer;
begin
  Result:= 0;
  ATail := '';
  var Lines: TArray<string>:= LinesOf(AStore, AFileId);
  if (ALine < 1) or (ALine > Length(Lines)) or (ACol < 1) then Exit;
  var S: string:= Lines[ALine - 1];
  var P: Integer:= ACol;
  while (P <= Length(S)) and IsNameChar(S[P]) do Inc(P);
  while (P <= Length(S)) and (S[P] = ' ') do Inc(P);
  while (P <= Length(S)) and CharInSet(S[P], ['(', '[']) do
  begin
    var Depth: Integer:= 0;
    var InStr: Boolean:= False;
    repeat
      if S[P] = '''' then InStr:= not InStr
      else if (not InStr) and CharInSet(S[P], ['(', '[']) then Inc(Depth)
      else if (not InStr) and CharInSet(S[P], [')', ']']) then Dec(Depth);
      Inc(P);
    until (Depth = 0) or (P > Length(S));
    if Depth <> 0 then Exit;
    while (P <= Length(S)) and (S[P] = ' ') do Inc(P);
  end;
  if (P > Length(S)) or (S[P] <> '.') or (P = ACol) then Exit;
  Inc(P);
  while (P <= Length(S)) and (S[P] = ' ') do Inc(P);
  var Start: Integer:= P;
  while (P <= Length(S)) and IsNameChar(S[P]) do Inc(P);
  if P = Start then Exit;
  ATail := Copy(S, Start, P - Start);
  Result:= Start;
end;

{ 1.68 GAPS168 (G-73): a src 'ref' row at a call / indexed read whose chained member is a
  catalogued 'read' source -- `Q.FieldByName('N').AsString` is a database column read although
  the extractor's row points at FieldByName. True when the tail is such a source: ASum then holds
  its hit, or nothing when this rule trusts the source's categories. False when there is no tail
  or the tail is no source (`.AsInteger`); ASum is empty then. }
function TTaintWalker.ChainTailHit(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow; out ASum: TSummary): Boolean;
begin
  Result:= False;
  ASum  := Default(TSummary);
  var Tail: string;
  var TailCol: Integer:= ChainTailCol(AStore, ARow.FileId, ARow.SrcLine, ARow.SrcCol, Tail);
  if TailCol = 0 then Exit;
  var R: TResolved:= Resolve(AStore, X, ARow.FileId, ARow.SrcLine, TailCol, Tail);
  var Weak: Boolean;
  for var SrcNo: Integer in EntriesNamed(FSrcByName, R.Name) do
  begin
    var Src: TTaintSourceEntry:= FCfg.Sources[SrcNo];
    if SameText(Src.Kind, KIND_READ) and (OwnerSeg(Src.Name) <> '') and NameMatches(Src.Name, R, ARow.FileId, Weak) then
    begin
      if not Trusts(Src) then
      begin
        var TailRow: TDataFlowRow:= ARow;
        TailRow.SrcCol:= TailCol;
        AddHit(ASum, SourceHit(AStore, X, TailRow, OwnerSeg(Src.Name) + '.' + LastSeg(Src.Name), Src.Kind, '',
          Weak or R.Weak or SameText(Src.Confidence, CONF_WEAK)));
      end;
      Exit(True);
    end;
  end;
end;

function TTaintWalker.ShortName(AStore: Integer; const ASym: TSymbol): string;
var
  P: TSymbol;
begin
  Result:= ASym.Name;
  P:= Sym(AStore, ASym.ParentId);
  if P.Kind in [skClass, skRecord, skInterface] then Result:= P.Name + '.' + ASym.Name;
end;

function TTaintWalker.RefsAt(AStore: Integer; AFileId: Int64; ALine, ACol: Integer): TArray<TReference>;
var
  FileKey: Int64;
  Sites  : TDictionary<Int64, TArray<TReference>>;
  K : Int64;
  R : TReference;
  L : TArray<TReference>;
begin
  FileKey:= AFileId * 2 + AStore;
  if not FRefFiles.TryGetValue(FileKey, Sites) then
  begin
    Sites:= TDictionary<Int64, TArray<TReference>>.Create;
    FRefFiles.Add(FileKey, Sites);
    for R in FStores[AStore].GetReferencesFromFile(AFileId) do
    begin
      K:= SiteKey(R.StartLine, R.StartCol);
      if not Sites.TryGetValue(K, L) then L:= nil;
      Sites.AddOrSetValue(K, L + [R]);
    end;
  end;
  if not Sites.TryGetValue(SiteKey(ALine, ACol), Result) then Result:= nil;
end;

function TTaintWalker.EdgesOf(AStore: Integer; AEnclosing, ARefId: Int64): TArray<TCallEdge>;
var
  RK: string;
  K : string;
  E : TCallEdge;
  L : TArray<TCallEdge>;
begin
  RK:= Format('%d|%d', [AStore, AEnclosing]);
  if not FEdgeRoutines.ContainsKey(RK) then
  begin
    FEdgeRoutines.Add(RK, True);
    for E in CallEdgesOnly(FStores[AStore].GetCallEdgesFromSymbol(AEnclosing)) do
    begin
      K:= Format('%d|%d', [AStore, E.RefId]);
      if not FEdges.TryGetValue(K, L) then L:= nil;
      FEdges.AddOrSetValue(K, L + [E]);
    end;
  end;
  if not FEdges.TryGetValue(Format('%d|%d', [AStore, ARefId]), Result) then Result:= nil;
end;

{ member_accesses of the PROJECT store (a qualified field/property read), loaded
  once; the library store is never dumped (its table is millions of rows). }
function TTaintWalker.MemberOf(ARefId: Int64): Int64;
var
  E: TCallEdge;
begin
  if FMembers = nil then
  begin
    FMembers:= TDictionary<Int64, Int64>.Create;
    for E in FStores[STORE_PROJECT].DumpAllMemberAccesses do
      FMembers.AddOrSetValue(E.RefId, E.TargetSymbolId);
  end;
  if not FMembers.TryGetValue(ARefId, Result) then Result:= 0;
end;

function TTaintWalker.RowsOf(AStore: Integer; ARoutine: Int64; const AKind: string): TArray<TDataFlowRow>;
var
  K: string;
begin
  K:= Format('%d|%d|%s', [AStore, ARoutine, AKind]) + IfThen(FValuesCarry, '|v');
  if FRoutineRows.TryGetValue(K, Result) then Exit;
  Result:= RowsOfUncached(AStore, ARoutine, AKind);
  Inc(FStats.RowsRead, Length(Result));
  FRoutineRows.Add(K, Result);
end;

{ 2.1 N26: the rows GetDataFlowsOf(ARoutine, AKind) answers, value rows dropped (v156 FIX-TAINT: since
  1.56 (B3) the extractor also emits VALUE rows -- ValClass int / float / bool ...; a value is not a taint
  carrier, and ValClass '' is exactly the 1.55 row set). Read without a query when it can be: from the rows
  Run prefetched for the routine's file, or, for one dst_kind, from the routine's cached rows of every kind.
  GetDataFlowsOf orders by dst_kind, dst_index, dst_line, dst_col, so the rows of one kind are a run of
  the all-kinds answer in the same order. }
function TTaintWalker.RowsOfUncached(AStore: Integer; ARoutine: Int64; const AKind: string): TArray<TDataFlowRow>;
var
  Src : TArray<TDataFlowRow>;
  N   : Integer;
  Row : TDataFlowRow;
  Kind: Boolean;
begin
  Kind:= AKind <> '';
  var Held: Boolean:= (AStore = STORE_PROJECT) and FFileRows.TryGetValue(ARoutine, Src);
  if (not Held) and Kind then Held:= FRoutineRows.TryGetValue(Format('%d|%d|', [AStore, ARoutine]) + IfThen(FValuesCarry, '|v'), Src);
  if not Held then
  begin
    Src := FStores[AStore].GetDataFlowsOf(ARoutine, AKind);  // dl:ok index-possibly-out-of-range@536f -- REVIEWED 2026-12-20 N26: AStore is always STORE_PROJECT or STORE_LIB, the walker's own constants (as in Sym / PathOf)
    Kind:= False;
    Inc(FStats.RowQueries);
  end;
  SetLength(Result, Length(Src));
  N:= 0;
  for Row in Src do
    if ((Row.ValClass = '') or FValuesCarry) and ((not Kind) or (Row.DstKind = AKind)) then
    begin
      Result[N]:= Row;
      Inc(N);
    end;
  SetLength(Result, N);
end;

{ 2.1 N26: the entry numbers ADict holds for a site named AName (nil: no entry can match). }
class function TTaintWalker.EntriesNamed(ADict: TDictionary<string, TArray<Integer>>; const AName: string): TArray<Integer>;
begin
  if not ADict.TryGetValue(LowerCase(AName), Result) then Result:= nil;
end;

{ 2.1 N26: files catalogue entry ANo under the key NameMatches compares first: LastSeg of its name. }
class procedure TTaintWalker.IndexEntry(ADict: TDictionary<string, TArray<Integer>>; const AEntryName: string; ANo: Integer);
var
  Nos: TArray<Integer>;
begin
  var Key: string:= LowerCase(LastSeg(AEntryName));
  if not ADict.TryGetValue(Key, Nos) then Nos:= nil;
  ADict.AddOrSetValue(Key, Nos + [ANo]);
end;

{ 2.1 N26: one query for every data_flows row of the symbols of file AFileId (by symbol, whatever file
  a row names), kept by symbol id for the routines in ASyms (a routine without rows keeps an empty answer). Same order as GetDataFlowsOf per routine:
  dst_kind, dst_index, dst_line, dst_col, then rowid -- the order the symbol index hands equal keys to
  the sort. Only for a SQLite project store; otherwise RowsOf queries per routine, as before. }
procedure TTaintWalker.PrefetchFileRows(AFileId: Int64; const ASyms: TArray<TSymbol>);
var
  Rows : TArray<TDataFlowRow>;
  Group: TDictionary<Int64, TList<TDataFlowRow>>;
  L    : TList<TDataFlowRow>;
begin
  if FStores[STORE_PROJECT] is not TSQLiteSymbolStore then Exit;
  { 2.1 N26B: a second walk over the same cache finds the file already read }
  var Held: Boolean:= True;
  for var Known: TSymbol in ASyms do Held:= Held and FFileRows.ContainsKey(Known.Id);
  if Held and (Length(ASyms) > 0) then Exit;
  var Store: TSQLiteSymbolStore:= TSQLiteSymbolStore(FStores[STORE_PROJECT]);
  if FFileRowsQry = nil then
  begin
    FFileRowsQry:= TFDQuery.Create(nil);
    FFileRowsQry.Connection:= Store.GetConnection;
    AttachQueryReuse(FFileRowsQry); { 1.70 FIXR1: long-lived; see DRagLint.Storage.SQLite.QUERY_REPREPARE_AT }
    FFileRowsQry.SQL.Text:= 'SELECT ' + Store.DataFlowSelectCols + ' FROM data_flows ' +
      'WHERE symbol_id IN (SELECT id FROM symbols WHERE file_id = :f) ' +
      'ORDER BY symbol_id, dst_kind, dst_index, dst_line, dst_col, rowid';
  end;
  FFileRowsQry.ParamByName('f').AsLargeInt:= AFileId;
  Rows:= Store.ReadDataFlowRows(FFileRowsQry);
  Inc(FStats.RowQueries);
  Group:= TObjectDictionary<Int64, TList<TDataFlowRow>>.Create([doOwnsValues]);
  try
    for var Row: TDataFlowRow in Rows do
    begin
      if not Group.TryGetValue(Row.SymbolId, L) then
      begin
        L:= TList<TDataFlowRow>.Create;
        Group.Add(Row.SymbolId, L);
      end;
      L.Add(Row);
    end;
    for var S: TSymbol in ASyms do
      if Group.TryGetValue(S.Id, L) then FFileRows.AddOrSetValue(S.Id, L.ToArray)
      else FFileRows.AddOrSetValue(S.Id, nil);
  finally
    Group.Free;
  end;
end;

function TTaintWalker.ArgRowsAt(AStore: Integer; const X: TSymbol; AFileId: Int64; ALine, ACol: Integer;
                                const AIdx: TArray<Integer>): TArray<TDataFlowRow>;
var
  Row: TDataFlowRow;
begin
  Result:= nil;
  { 2.1 N26: the routine's arg rows are grouped by site once; each site keeps RowsOf order }
  var Sites: TDictionary<TArgSite, TArray<TDataFlowRow>>;
  if not FArgSites.TryGetValue(X.Id * 2 + AStore, Sites) then
  begin
    Sites:= TDictionary<TArgSite, TArray<TDataFlowRow>>.Create;
    FArgSites.Add(X.Id * 2 + AStore, Sites);
    for Row in RowsOf(AStore, X.Id, DF_DST_ARG) do
    begin
      var At: TArgSite:= TArgSite.Make(Row.FileId, Row.DstLine, Row.DstCol);
      var L: TArray<TDataFlowRow>;
      if not Sites.TryGetValue(At, L) then L:= nil;
      Sites.AddOrSetValue(At, L + [Row]);
    end;
  end;
  var Here: TArray<TDataFlowRow>;
  if not Sites.TryGetValue(TArgSite.Make(AFileId, ALine, ACol), Here) then Exit;
  for Row in Here do
    if InInts(Row.DstIndex, AIdx) then Result:= Result + [Row];
end;

class function TTaintWalker.IsRoutine(const S: TSymbol): Boolean;
begin
  Result:= S.Kind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor];
end;

{ A routine of the project that the file can see has the name. }
function TTaintWalker.ProjectHasRoutine(AFileId: Int64; const AName: string): Boolean;
var
  S: TSymbol;
  K: string;
begin
  K:= AFileId.ToString + '|' + LowerCase(AName);
  if FProjNames.TryGetValue(K, Result) then Exit;
  Result:= False;
  for S in InReach(FStores[STORE_PROJECT], AFileId, SymbolsNamed(STORE_PROJECT, AName)) do
    if IsRoutine(S) then
    begin
      Result:= True;
      Break;
    end;
  FProjNames.Add(K, Result);
end;

{ 1.52 B18: the library routines with a body named AName and, when more than one
  answers and the receiver's type is known, those owned by that type -- the same
  answer the inline lookup gave, cached per name (the library store is read-only
  for the run). Without the cache every unresolved call named Create re-read its
  ~19k library rows and their owners: 55-77 s of a YADF lint-all's taint pass. }
function TTaintWalker.LibRoutinesNamed(const AName, ARecvType: string): TArray<TSymbol>;
var
  All    : TArray<TSymbol>;
  Owners : TArray<string>;
  S      : TSymbol;
  I      : Integer;
  Wanted : string;
begin
  if not FLibCands.TryGetValue(AName, All) then
  begin
    All:= nil;
    for S in SymbolsNamed(STORE_LIB, AName) do
      if IsRoutine(S) and (S.ImplStartLine > 0) then All:= All + [S];
    FLibCands.Add(AName, All);
  end;
  if (Length(All) <= 1) or (ARecvType = '') then Exit(All);
  if not FLibParents.TryGetValue(AName, Owners) then
  begin
    SetLength(Owners, Length(All));
    for I:= 0 to High(All) do Owners[I]:= Sym(STORE_LIB, All[I].ParentId).Name;
    FLibParents.Add(AName, Owners);
  end;
  Result:= nil;
  Wanted:= LastSeg(ARecvType);
  for I:= 0 to High(All) do
    if SameText(Owners[I], Wanted) then Result:= Result + [All[I]];
end;

{ The declared type of an identifier at a site in routine X: a local or parameter
  of X, then a field of X's class or an ancestor, then a unit-level variable with a
  unique name. '' when none of them answers. }
function TTaintWalker.DeclaredTypeOf(AStore: Integer; const X: TSymbol; const AIdent: string): string;
var
  C  : TSymbol;
  P  : TSymbol;
  Anc: TTypeAncestor;
  Hit: TSymbol;
  N  : Integer;
  S  : TSymbol;
begin
  Result:= '';
  if AIdent = '' then Exit;
  C:= ChildNamed(AStore, X.Id, AIdent);
  if C.Id > 0 then Exit(Trim(C.Signature));
  P:= Sym(AStore, X.ParentId);
  if P.Kind in [skClass, skRecord] then
  begin
    C:= ChildNamed(AStore, P.Id, AIdent);
    if (C.Id > 0) and (C.Kind in [skField, skProperty, skVarDecl]) then Exit(Trim(C.Signature));
    for Anc in AncestorsOf(AStore, P.Id) do
      if Anc.Resolved and (Anc.SymbolId > 0) then
      begin
        C:= ChildNamed(AStore, Anc.SymbolId, AIdent);
        if (C.Id > 0) and (C.Kind in [skField, skProperty]) then Exit(Trim(C.Signature));
      end;
  end;
  N:= 0;
  Hit:= Default(TSymbol);
  for S in InReach(FStores[AStore], X.FileId, SymbolsNamed(AStore, AIdent)) do
    if S.Kind = skVarDecl then
    begin
      Inc(N);
      Hit:= S;
    end;
  if N = 1 then Result:= Trim(Hit.Signature);
end;

function TTaintWalker.TypeIs(AStore: Integer; AFileId: Int64; const AType, AWanted: string): Boolean;
var
  K: string;
  T: string;
begin
  T:= LastSeg(AType);
  if (T = '') or (AWanted = '') then Exit(False);
  if SameText(T, AWanted) then Exit(True);
  K:= LowerCase(T + '|' + AWanted);
  if FTypeIs.TryGetValue(K, Result) then Exit;
  Result:= FStores[STORE_PROJECT].IsDescendantOf(T, AWanted, if AStore = STORE_PROJECT then AFileId else 0);
  if (not Result) and (FStores[STORE_LIB] <> nil) then
    Result:= FStores[STORE_LIB].IsDescendantOf(T, AWanted, 0);
  FTypeIs.Add(K, Result);
end;

{ 1.68 GAPS168 (G-73): refs.external_target of the first of ARefs that has one -- the library
  member the resolver bound a site to when no project symbol is the target
  (`Data.DB.TField.AsString` in `Q.FieldByName('N').AsString`). '' without the column, without
  a value, or in the library store. Read-only; one prepared query, cached per ref id. }
function TTaintWalker.ExternalTargetOf(AStore: Integer; const ARefs: TArray<TReference>): string;
begin
  Result:= '';
  if (AStore <> STORE_PROJECT) or (FStores[AStore] is not TSQLiteSymbolStore) then Exit;
  if not FExtProbed then
  begin
    FExtProbed:= True;
    FExtQuery := TFDQuery.Create(nil);
    FExtQuery.Connection:= TSQLiteSymbolStore(FStores[AStore]).GetConnection;
    AttachQueryReuse(FExtQuery); { 1.70 FIXR1: long-lived; see DRagLint.Storage.SQLite.QUERY_REPREPARE_AT }
    FExtQuery.SQL.Text  := 'SELECT COUNT(*) FROM pragma_table_info(''refs'') WHERE name = ''external_target''';
    FExtQuery.Open;
    FExtReady:= FExtQuery.Fields[0].AsInteger = 1;
    FExtQuery.Close;
    FExtQuery.SQL.Text := 'SELECT external_target FROM refs WHERE id = :r';
  end;
  if not FExtReady then Exit;
  for var R: TReference in ARefs do
  begin
    if not FExtTargets.TryGetValue(R.Id, Result) then
    begin
      FExtQuery.ParamByName('r').AsLargeInt:= R.Id;
      FExtQuery.Open;
      try
        Result:= if FExtQuery.Eof then '' else Trim(FExtQuery.Fields[0].AsString);
      finally
        FExtQuery.Close;
      end;
      FExtTargets.Add(R.Id, Result);
    end;
    if Result <> '' then Exit;
  end;
end;

{ The static type leaf of the receiver of one of ARefs, from the F1 facts: ref_receivers
  names the receiver's ref, ref_types its type. '' without the tables, without a row, or in
  the library store: the caller keeps today's logic. Needs no declared type, so a dotted
  receiver (`Self.Edit1`, `Dm.Conn`) is typed like a bare one. }
function TTaintWalker.ReceiverTypeOf(AStore: Integer; const ARefs: TArray<TReference>): string;
var
  R: TReference;
  C: TFDConnection;
begin
  Result:= '';
  if (AStore <> STORE_PROJECT) or (FStores[AStore] is not TSQLiteSymbolStore) then Exit;
  C:= TSQLiteSymbolStore(FStores[AStore]).GetConnection;
  if not FF1Probed then
  begin
    FF1Probed:= True;
    FF1Query := TFDQuery.Create(nil);
    FF1Query.Connection:= C;
    AttachQueryReuse(FF1Query); { 1.70 FIXR1: long-lived; see DRagLint.Storage.SQLite.QUERY_REPREPARE_AT }
    FF1Query.SQL.Text  := 'SELECT COUNT(*) FROM sqlite_master WHERE type = ''table'' AND name IN (''ref_receivers'', ''ref_types'')';
    FF1Query.Open;
    FF1Ready:= FF1Query.Fields[0].AsInteger = 2;
    FF1Query.Close;
    FF1Query.SQL.Text := 'SELECT t.type_qname FROM ref_receivers rr JOIN ref_types t ON t.ref_id = rr.receiver_ref_id WHERE rr.ref_id = :r LIMIT 1';
  end;
  if not FF1Ready then Exit;
  for R in ARefs do
  begin
    if not FF1Types.TryGetValue(R.Id, Result) then
    begin
      FF1Query.ParamByName('r').AsLargeInt:= R.Id;
      FF1Query.Open;
      try
        Result:= if FF1Query.Eof then '' else LastSeg(Trim(FF1Query.Fields[0].AsString));
      finally
        FF1Query.Close;
      end;
      FF1Types.Add(R.Id, Result);
    end;
    if Result <> '' then Exit;
  end;
end;

{ Whether a known type is an input control: tdYes descends from one, tdNo is proven to
  descend from none of them, tdUnknown (no ancestry, no library) changes nothing. }
function TTaintWalker.InputControlVerdict(const AType: string): TDescent;
const
  BASES: array[0..3] of string = ('TCustomEdit', 'TCustomMemo', 'TCustomComboBox', 'TcxCustomEdit');
var
  B: string;
  D: TDescent;
  AllNo: Boolean;
begin
  Result:= tdUnknown;
  if FTypeReader = nil then FTypeReader:= TExprTypeReader.Create(FStores[STORE_PROJECT], FStores[STORE_LIB], 0, nil);
  AllNo:= True;
  for B in BASES do
  begin
    D:= FTypeReader.Descends(AType, B);
    if D = tdYes then Exit(tdYes);
    if D <> tdNo then AllNo:= False;
  end;
  if AllNo then Result:= tdNo;
end;

{ 1.68 LINTPERF: Resolve is a pure function of its arguments over read-only stores (X enters
  through its Id and ParentId only), so each site is bound once per run. }
function TTaintWalker.Resolve(AStore: Integer; const X: TSymbol; AFileId: Int64; ALine, ACol: Integer;
                              const AName: string): TResolved;
var
  K: string;
begin
  K:= Format('%d|%d|%d|%d|%d|%d|%s', [AStore, X.Id, X.ParentId, AFileId, ALine, ACol, AName]);
  if FResolvedAt.TryGetValue(K, Result) then Exit;
  Result:= ResolveUncached(AStore, X, AFileId, ALine, ACol, AName);
  FResolvedAt.Add(K, Result);
end;

function TTaintWalker.ResolveUncached(AStore: Integer; const X: TSymbol; AFileId: Int64; ALine, ACol: Integer;
                                      const AName: string): TResolved;
var
  Refs: TArray<TReference>;
  R   : TReference;
  E   : TCallEdge;
  M   : Int64;
  Seg : string;
begin
  Result:= Default(TResolved);
  Result.Store:= AStore;
  Result.Name := AName;
  Refs:= RefsAt(AStore, AFileId, ALine, ACol);
  for R in Refs do
    if (R.ReceiverText <> '') and (Result.Receiver = '') then Result.Receiver:= R.ReceiverText;
  for R in Refs do
  begin
    if Result.Name = '' then Result.Name:= R.NameText;
    for E in EdgesOf(AStore, X.Id, R.Id) do
      if (E.TargetSymbolId > 0) and (SameText(E.Confidence, CONF_CERTAIN) or FCfg.FollowAmbiguous) then
      begin
        Result.Found:= True;
        Result.Sym  := Sym(AStore, E.TargetSymbolId);
        Result.Weak := not SameText(E.Confidence, CONF_CERTAIN);
        Break;
      end;
    if Result.Found then Break;
  end;
  if (not Result.Found) and (AStore = STORE_PROJECT) then
    for R in Refs do
    begin
      M:= MemberOf(R.Id);
      if M > 0 then
      begin
        Result.Found:= True;
        Result.Sym  := Sym(AStore, M);
        Break;
      end;
    end;
  if not Result.Found then
    for R in Refs do
      if (R.SymbolId > 0) and not SameText(R.Kind, REF_TYPE_USE) then
      begin
        Result.Found:= True;
        Result.Sym  := Sym(AStore, R.SymbolId);
        Break;
      end;
  { The receiver's own type: only a single identifier can be looked up (a dotted
    receiver's type is a member chain this walk does not type). }
  Seg:= Result.Receiver;
  if (Seg <> '') and not Seg.Contains('.') then
  begin
    Result.RecvType:= DeclaredTypeOf(AStore, X, Seg);
    if (Result.RecvType = '') and LooksLikeTypeName(Seg) then Result.RecvType:= Seg;
  end;
  { Index fact F1: the receiver ref's own static type. It types a dotted receiver, and it
    fills a bare one the declared-type lookup could not answer. No table, no row: as before. }
  if Seg <> '' then
  begin
    Result.F1Type:= ReceiverTypeOf(AStore, Refs);
    if Result.RecvType = '' then Result.RecvType:= Result.F1Type;
  end;
  { 1.68 GAPS168: a site bound only to a library member (refs.external_target) }
  if not Result.Found then Result.ExtTarget:= ExternalTargetOf(AStore, Refs);
end;

function TTaintWalker.NameMatches(const AEntry: string; const R: TResolved; AFileId: Int64; out AWeak: Boolean): Boolean;
var
  Owner: string;
  P    : TSymbol;
begin
  AWeak:= False;
  if not SameText(LastSeg(AEntry), R.Name) then Exit(False);
  Owner:= OwnerSeg(AEntry);
  if Owner = '' then
  begin
    { A resolved PROJECT routine of this name is project code, walked, not catalogued. }
    if R.Found and (R.Store = STORE_PROJECT) and IsRoutine(R.Sym) then Exit(False);
    AWeak:= (not R.Found) and ProjectHasRoutine(AFileId, R.Name);
    Exit(True);
  end;
  if R.Found then
  begin
    P:= Sym(R.Store, R.Sym.ParentId);
    if (P.Kind in [skClass, skRecord, skInterface]) and TypeIs(R.Store, AFileId, P.Name, Owner) then Exit(True);
  end;
  { 1.68 GAPS168: the library member the resolver bound the site to -- its owning type }
  if (not R.Found) and (R.ExtTarget <> '') and SameText(LastSeg(R.ExtTarget), LastSeg(AEntry))
     and TypeIs(STORE_LIB, AFileId, OwnerSeg(R.ExtTarget), Owner) then Exit(True);
  Result:= (R.RecvType <> '') and TypeIs(STORE_PROJECT, AFileId, R.RecvType, Owner);
end;

function TTaintWalker.Loc(AStore: Integer; const X: TSymbol; AFileId: Int64; ALine, ACol: Integer;
                          const ANote: string): TLintLocation;
begin
  Result:= Default(TLintLocation);
  Result.FilePath:= PathOf(AStore, AFileId);
  Result.Line    := ALine;
  Result.Col     := ACol;
  Result.Routine := X.QualifiedName;
  Result.Note    := ANote;
  if (AStore = STORE_PROJECT) and (X.Id > 0) then
  begin
    var Key:= X.QualifiedName + '|' + Result.FilePath;
    var Syms: TArray<TSymbol>;
    if not FLocSyms.TryGetValue(Key, Syms) then Syms:= nil;
    var Known:= False;
    for var S in Syms do Known:= Known or (S.Id = X.Id);
    if not Known then FLocSyms.AddOrSetValue(Key, Syms + [X]);
  end;
end;

{ 2.9 W52: the value read is the text of a field that is declared as a number or a date, tblOrderID: TAutoIncField;
  tblOrderID.AsString: digits and signs carry no statement. A field that only comes as TField may hold anything. Behind a
  qualifier, DM.tblOrderID.AsString, every field of that name in the index has to be such a field. }
function TTaintWalker.ReadsNumberField(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow): Boolean;
const
  NUMBER_FIELDS: array[0..14] of string = ('TAutoIncField', 'TIntegerField', 'TSmallintField', 'TShortintField', 'TByteField', 'TWordField',
    'TLongWordField', 'TLargeintField', 'TFloatField', 'TSingleField', 'TExtendedField', 'TCurrencyField', 'TBCDField', 'TFMTBCDField', 'TDateField');

  function AllAreNumbers(const AName: string): Boolean;
  begin
    Result:= False;
    for var S: TSymbol in SymbolsNamed(AStore, AName) do
      if S.Kind in [skField, skVarDecl, skProperty, skFunction, skMethod] then
      begin
        if not MatchText(Trim(S.Signature), NUMBER_FIELDS) then Exit(False);
        Result:= True;
      end;
  end;

begin
  Result:= False;
  var Lines: TArray<string>:= LinesOf(AStore, ARow.FileId);
  if (ARow.SrcLine < 1) or (ARow.SrcLine > Length(Lines)) then Exit;
  var Reads: TMatchCollection:= TRegEx.Matches(Lines[ARow.SrcLine - 1], '(?<![\w.\])])(\w+\s*\.\s*)?(\w+)\s*\.\s*(?:AsString|AsWideString|AsAnsiString)\b', [roIgnoreCase]);
  for var Read: TMatch in Reads do
    if InRange(ARow.SrcCol, Read.Index, Read.Index + Read.Length) then
      Exit(if Read.Groups[1].Length > 0 then AllAreNumbers(Read.Groups[2].Value)
           else MatchText(DeclaredTypeOf(AStore, X, Read.Groups[2].Value), NUMBER_FIELDS));
end;

function TTaintWalker.SourceHit(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow;
                                const AName, AKind, ANote: string; AWeak: Boolean): THit;
begin
  Result:= Default(THit);
  Result.Key    := Format('%s|%d|%d', [PathOf(AStore, ARow.FileId), ARow.SrcLine, ARow.SrcCol]);
  Result.SrcName:= AName;
  Result.SrcKind:= AKind;
  Result.Weak   := AWeak;
  Result.Path   := [Loc(AStore, X, ARow.FileId, ARow.SrcLine, ARow.SrcCol, 'source ' + AName + ANote)];
end;

procedure TTaintWalker.AddHit(var AAcc: TSummary; const AHit: THit);
var
  I: Integer;
begin
  for I:= 0 to High(AAcc.Hits) do
    if AAcc.Hits[I].Key = AHit.Key then
    begin
      { SLZ-TAINTFP: a whole-value witness always beats a field-tagged one (the tagged one
        may be pruned at the sink; the whole one never is) }
      if (AAcc.Hits[I].Tag = '') <> (AHit.Tag = '') then
      begin
        if AAcc.Hits[I].Tag <> '' then AAcc.Hits[I]:= AHit;
        Exit;
      end;
      var Old:= AAcc.Hits[I];
      { keep the better witness: certain over weak, then the shorter path }
      if (AAcc.Hits[I].Weak and not AHit.Weak)
         or ((AAcc.Hits[I].Weak = AHit.Weak) and (Length(AHit.Path) < Length(AAcc.Hits[I].Path))) then
        AAcc.Hits[I]:= AHit;
      { two different tagged witnesses: the dropped one could survive the prune where the
        kept one does not, so the kept one is no longer prunable }
      var SameShape:= (Old.Tag = AHit.Tag) and (Old.TagAt = AHit.TagAt) and (Length(Old.Path) = Length(AHit.Path));
      var SameEnd  := SameShape and ((Length(Old.Path) = 0) or (Old.Path[High(Old.Path)].Routine = AHit.Path[High(AHit.Path)].Routine));
      if (Old.Tag <> '') and not SameEnd then
        AAcc.Hits[I].Tag:= '';
      Exit;
    end;
  if Length(AAcc.Hits) >= HIT_CAP then
  begin
    FCapHit:= True;
    Exit;
  end;
  AAcc.Hits:= AAcc.Hits + [AHit];
end;

procedure TTaintWalker.AddParam(var AAcc: TSummary; AIdx: Integer);
begin
  AddParamTag(AAcc, AIdx, '');
end;

{ SLZ-TAINTFP: a parameter reaching only fields ATag ('' = the whole value); the whole
  value wins over any tag, two tags unite. }
class procedure TTaintWalker.AddParamTag(var AAcc: TSummary; AIdx: Integer; const ATag: string; const AVia: string);
var
  I: Integer;
begin
  if AIdx < 0 then Exit;
  SetLength(AAcc.PTags, Length(AAcc.Params));
  SetLength(AAcc.PVia, Length(AAcc.Params));
  for I:= 0 to High(AAcc.Params) do
    if AAcc.Params[I] = AIdx then
    begin
      AAcc.PVia[I]:= TagUnion(AAcc.PVia[I], AVia);
      if (AAcc.PTags[I] <> '') then AAcc.PTags[I]:= if ATag = '' then '' else TagUnion(AAcc.PTags[I], ATag);
      Exit;
    end;
  AAcc.Params:= AAcc.Params + [AIdx];
  AAcc.PTags := AAcc.PTags + [ATag];
  AAcc.PVia  := AAcc.PVia + [AVia];
end;

procedure TTaintWalker.Merge(var AAcc: TSummary; const AAdd: TSummary; AWithParams: Boolean);
var
  H: THit;
  I: Integer;
begin
  for H in AAdd.Hits do AddHit(AAcc, H);
  if AWithParams then
    for I:= 0 to High(AAdd.Params) do
      AddParamTag(AAcc, AAdd.Params[I], if I <= High(AAdd.PTags) then AAdd.PTags[I] else '',
        if I <= High(AAdd.PVia) then AAdd.PVia[I] else '');
end;

function TTaintWalker.IsLibFile(const APath: string): Boolean;
begin
  if FLibFiles.TryGetValue(APath, Result) then Exit;
  Result:= DRagLint.Report.Deps.IsLibraryPath(APath);
  FLibFiles.Add(APath, Result);
end;

{ The ids of ASyms and of every routine that calls one of them through at most ALevels resolved calls. }
function TTaintWalker.CallersWithin(const ASyms: TArray<TSymbol>; ALevels: Integer): TArray<Int64>;
begin
  Result:= nil;
  for var S: TSymbol in ASyms do Result:= Result + [S.Id];
  var First: Integer:= 0;
  for var Level: Integer:= 1 to ALevels do
  begin
    var Last: Integer:= High(Result);
    for var I: Integer:= First to Last do
      for var Caller: TResolvedCaller in ResolvedCallsOnly(ResolvedCallersOf(Result[I])) do
        if (Caller.EnclosingSymbolId > 0) and not InInt64s(Caller.EnclosingSymbolId, Result) then
          Result:= Result + [Caller.EnclosingSymbolId];
    First:= Last + 1;
  end;
end;

{ TAINT-JSON-FLOOD 1.70: True when one library object can plausibly travel from project routine AWriter to project
  routine AReader: the same routine, two methods of one class, one calls the other, or one routine calls both
  (SHARE_LEVELS calls up on either side). A routine the index cannot name answers True (the hit is kept). }
function TTaintWalker.MayShareObject(const AWriter, AReader: TLintLocation): Boolean;
const
  SHARE_LEVELS = 1;
var
  W, R: TArray<TSymbol>;
begin
  var KeyW: string:= AWriter.Routine + '|' + AWriter.FilePath;
  var KeyR: string:= AReader.Routine + '|' + AReader.FilePath;
  if (KeyW = KeyR) or not FLocSyms.TryGetValue(KeyW, W) or not FLocSyms.TryGetValue(KeyR, R) then Exit(True);
  if FRelated.TryGetValue(KeyW + '|' + KeyR, Result) then Exit;
  Result:= False;
  for var A: TSymbol in W do
    for var B: TSymbol in R do
      Result:= Result or ((A.ParentId > 0) and (A.ParentId = B.ParentId)
        and (Sym(STORE_PROJECT, A.ParentId).Kind in [skClass, skRecord, skInterface]));
  if not Result then
  begin
    var UpR: TArray<Int64>:= CallersWithin(R, SHARE_LEVELS);
    for var Id: Int64 in CallersWithin(W, SHARE_LEVELS) do Result:= Result or InInt64s(Id, UpR);
  end;
  FRelated.Add(KeyW + '|' + KeyR, Result);
end;

{ TAINT-JSON-FLOOD 1.70: H left project code, went through a FIELD of a library class and comes back into project
  code at AHop. Such a field (TJSONString.FValue, TDictionary.FItems) is shared by every user of the class, and the
  field walk does not tell instances apart, so one tainted string object used to taint every reader in the program.
  The hit is kept only when the routine that handed the value to the library and the routine that reads it back may
  hold the same object (MayShareObject), or when the reader's receiver is a long-lived holder (HolderIds) that the
  writer names too (WriterTouches, CYCLEBASE 1.70). Fields of project classes keep the wide walk. }
function TTaintWalker.CrossesInstances(const H: THit; const AHop: TLintLocation; const AHolders: TArray<Int64>): Boolean;
const
  NOTE_FIELD = 'via field ';
begin
  Result:= False;
  if IsLibFile(AHop.FilePath) then Exit;
  var Field: Boolean:= False;
  var I: Integer:= High(H.Path);
  while (I >= 0) and IsLibFile(H.Path[I].FilePath) do
  begin
    Field:= Field or StartsText(NOTE_FIELD, H.Path[I].Note);
    Dec(I);
  end;
  Result:= Field and (I >= 0) and not MayShareObject(H.Path[I], AHop) and not WriterTouches(H.Path[I], AHolders);
end;

{ CYCLEBASE 1.70: the holder symbols a bare name AName means inside routine X: a field of X's class or of the nearest
  ancestor declaring it, else a unit-level variable -- the one in X's own file when there is one, else the one of the
  unit last in X's uses order that declares it (UsesRank, SMALL171 1.70.1), else every unit-level variable of that
  name. A local or a parameter of X, or an unknown name, gives nil. Cached per routine and name. }
function TTaintWalker.HolderIdsOf(const X: TSymbol; const AName: string): TArray<Int64>;
begin
  Result:= nil;
  if AName = '' then Exit;
  var Key: string:= IntToStr(X.Id) + '|' + LowerCase(AName);
  if FHolderIds.TryGetValue(Key, Result) then Exit;
  if ChildNamed(STORE_PROJECT, X.Id, AName).Id <= 0 then
  begin
    var P: TSymbol:= Sym(STORE_PROJECT, X.ParentId);
    if P.Kind in [skClass, skRecord] then
    begin
      var C: TSymbol:= ChildNamed(STORE_PROJECT, P.Id, AName);
      if (C.Id > 0) and (C.Kind in [skField, skVarDecl]) then Result:= [C.Id];
      if (Result = nil) and (C.Id <= 0) then
        for var Anc: TTypeAncestor in AncestorsOf(STORE_PROJECT, P.Id) do
          if (Result = nil) and Anc.Resolved and (Anc.SymbolId > 0) then
          begin
            C:= ChildNamed(STORE_PROJECT, Anc.SymbolId, AName);
            if (C.Id > 0) and (C.Kind = skField) then Result:= [C.Id];
          end;
    end;
    if Result = nil then
    begin
      var Own: TArray<Int64>:= nil;
      var All: TArray<Int64>:= nil;
      var Used: Int64:= 0;
      var UsedRank: Integer:= -1;
      for var S: TSymbol in SymbolsNamed(STORE_PROJECT, AName) do
        if (S.Kind = skVarDecl) and (Sym(STORE_PROJECT, S.ParentId).Kind in [skUnit, skProgram, skPackage]) then
        begin
          All:= All + [S.Id];
          if S.FileId = X.FileId then Own:= Own + [S.Id];
          { SMALL171 1.70.1: two units declaring the same name are two holders. Delphi binds the bare name to the
            unit LAST in X's uses order that declares it; the others are not this name here. }
          var Rank: Integer:= UsesRank(X.FileId, Sym(STORE_PROJECT, S.ParentId).Name);
          if Rank > UsedRank then
          begin
            UsedRank:= Rank;
            Used:= S.Id;
          end;
        end;
      if Own <> nil then Result:= Own
      else if Used > 0 then Result:= TArray<Int64>.Create(Used)
      else Result:= All;
    end;
  end;
  FHolderIds.Add(Key, Result);
end;

{ SMALL171 1.70.1: the position of unit AUnitName in the uses clauses of file AFileId -- interface entries before
  implementation entries, each in source order -- or -1 when the file does not use it. A higher rank is the unit a
  bare name binds to when several used units declare it. A dotted unit name matches its last segments too
  (System.SysUtils = SysUtils), since a uses entry may be written either way under unit scope names. }
function TTaintWalker.UsesRank(AFileId: Int64; const AUnitName: string): Integer;
begin
  Result:= -1;
  var Order: TArray<string>;
  if not FUsesOrder.TryGetValue(AFileId, Order) then
  begin
    Order:= nil;
    for var Sec: TUnitUseSection in [uusInterface, uusImplementation, uusProgram] do
      for var U: TUnitUse in FStores[STORE_PROJECT].GetUnitUsesForFile(AFileId) do
        if U.Section = Sec then Order:= Order + [LowerCase(U.UnitName)];
    FUsesOrder.Add(AFileId, Order);
  end;
  var N: string:= LowerCase(AUnitName);
  for var I: Integer:= 0 to High(Order) do
    if (Order[I] = N) or N.EndsWith('.' + Order[I]) or Order[I].EndsWith('.' + N) then Result:= I;
end;

{ CYCLEBASE 1.70: the holder symbols along the receiver AReceiver of a call in routine X when its root is a long-lived
  holder (HolderIdsOf): the root, then each further segment that is a field of the class the previous holder is
  declared as (TUser.FCache, then TCache.FText). Such a holder is the SAME object for every routine that names it,
  whatever the call graph. A local, a parameter or an unknown root gives nil. Self. is skipped. }
function TTaintWalker.HolderIds(const X: TSymbol; const AReceiver: string): TArray<Int64>;
const
  SELF_PREFIX = 'self.';
begin
  var Recv: string:= AReceiver;
  if StartsText(SELF_PREFIX, Recv) then Delete(Recv, 1, Length(SELF_PREFIX));
  var Segs: TArray<string>:= nil;
  for var Part: string in Recv.Split(['.']) do
  begin
    var Cut: Integer:= Part.IndexOfAny(['[', '(']);
    var Name: string:= Trim(if Cut >= 0 then Part.Substring(0, Cut) else Part);
    if Name <> '' then Segs:= Segs + [Name];
  end;
  Result:= if Segs = nil then nil else HolderIdsOf(X, Segs[0]);
  var Prev: TArray<Int64>:= Result;
  for var I: Integer:= 1 to High(Segs) do
  begin
    var Next: TArray<Int64>:= nil;
    for var Id: Int64 in Prev do
      for var Cls: TSymbol in InReach(FStores[STORE_PROJECT], Sym(STORE_PROJECT, Id).FileId,
        SymbolsNamed(STORE_PROJECT, LastSeg(Trim(Sym(STORE_PROJECT, Id).Signature)))) do
        if Cls.Kind in [skClass, skRecord] then
        begin
          var C: TSymbol:= ChildNamed(STORE_PROJECT, Cls.Id, Segs[I]);
          if (C.Id > 0) and (C.Kind in [skField, skVarDecl]) then Next:= Next + [C.Id];
        end;
    if Next = nil then Break;
    Result:= Result + Next;
    Prev:= Next;
  end;
end;

{ CYCLEBASE 1.70: True when the project routine at AWriter names one of the holder symbols AIds in its data flow (a
  bare written or read variable or field, or the root of a receiver), each name bound in the writer's own context
  (HolderIdsOf): it stored the value into the holder the reader reads. A same-named field of another class is not
  the same holder. }
function TTaintWalker.WriterTouches(const AWriter: TLintLocation; const AIds: TArray<Int64>): Boolean;
const
  SELF_PREFIX = 'self.';
var
  W: TArray<TSymbol>;
begin
  Result:= False;
  if (AIds = nil) or not FLocSyms.TryGetValue(AWriter.Routine + '|' + AWriter.FilePath, W) then Exit;
  for var S: TSymbol in W do
    for var Row: TDataFlowRow in RowsOf(STORE_PROJECT, S.Id, '') do
    begin
      var Root: string:= Row.DstReceiver;
      if StartsText(SELF_PREFIX, Root) then Delete(Root, 1, Length(SELF_PREFIX));
      if Root.Contains('.') then Root:= Root.Substring(0, Root.IndexOf('.'));
      var Names: TArray<string>:= [Root, Row.SrcName];
      if (Row.DstReceiver = '') or SameText(Row.DstReceiver, 'self') then Names:= Names + [Row.DstName];
      for var N: string in Names do
        for var Id: Int64 in HolderIdsOf(S, N) do
          if InInt64s(Id, AIds) then Exit(True);
    end;
end;

procedure TTaintWalker.MergeHop(var AAcc: TSummary; const AAdd: TSummary; const AHop: TLintLocation;
                                AWeak: Boolean; AFieldInc: Integer; const AHolders: TArray<Int64>);
var
  H: THit;
  C: THit;
begin
  for H in AAdd.Hits do
  begin
    if CrossesInstances(H, AHop, AHolders) then Continue;
    C:= H;
    C.Path  := Copy(H.Path) + [AHop];
    C.Weak  := H.Weak or AWeak;
    C.Fields:= H.Fields + AFieldInc;
    AddHit(AAcc, C);
  end;
end;

{ The native-stack guard, whatever max_depth says: memo keys in flight plus nested
  EvalRows calls. At TAINT_EVAL_DEPTH_CAP the branch answers unknown (no hit), the
  sink is partial, the stats line counts it and DRAGLINT_DEBUG names the first one. }
function TTaintWalker.DepthCapped(const AWhere: string): Boolean;
begin
  Result:= FStack.Count + FEvalDepth >= TAINT_EVAL_DEPTH_CAP;
  if not Result then Exit;
  FCapHit:= True;
  Inc(FStats.DepthCaps);
  if (FStats.DepthCaps = 1) and (GetEnvironmentVariable('DRAGLINT_DEBUG') <> '') then
    Writeln(ErrOutput, Format('taint: walk depth cap %d reached at %s -- that branch is unknown',
      [TAINT_EVAL_DEPTH_CAP, AWhere]));
end;

{ Memo protocol. True = the caller computes the key (seeded in ASum with the
  previous round's partial answer) and must call Leave. False = ASum is the
  answer: a final memo entry, the partial set of a key on the stack (a cycle),
  or empty at the depth cap. }
{ 2.3 TAINT23: the category part of a memo key. A walk under a no-shell sink stops at an argv sanitizer and
  answers differently from the same walk under a shell sink, so the two never share a summary. }
function TTaintWalker.CatKey: string;
begin
  Result:= if FArgvSink then FCat + '+' + TAINT_CAT_ARGV else FCat;
  if FBraceSink then Result:= Result + '+brace';
  if FRemoteSink then Result:= Result + '+remote';
end;

{ 2.3 TAINT23: ASan is an argv sanitizer (argument quoting) that clears the call R at ARow: the walk is under a
  no-shell sink (FArgvSink), the name matches -- a bare name also matches the project's own routine -- and the
  sanitizer's line starts no shell ('cmd /c ' + QuoteArg(S) is parsed by cmd again). }
function TTaintWalker.ArgvQuoted(AStore: Integer; const ASan: TTaintSanitizerEntry; const R: TResolved; const ARow: TDataFlowRow): Boolean;
var
  Weak: Boolean;
begin
  if not (FArgvSink and InStrs(TAINT_CAT_ARGV, ASan.Sanitizes)) then Exit(False);
  Result:= if OwnerSeg(ASan.Name) = '' then SameText(ASan.Name, R.Name) else NameMatches(ASan.Name, R, ARow.FileId, Weak);
  if not Result then Exit;
  var Lines: TArray<string>:= LinesOf(AStore, ARow.FileId);
  if InRange(ARow.SrcLine, 1, Length(Lines)) then
    Result:= not FShellRx.IsMatch(Lines[ARow.SrcLine - 1]);
end;

function TTaintWalker.Enter(const AKey: string; out ASum: TSummary; out AStartCycles: Integer): Boolean;
var
  E   : TMemoEntry;
  Have: Boolean;
begin
  ASum:= Default(TSummary);
  AStartCycles:= FCycleReads;
  Have:= FMemo.TryGetValue(AKey, E);
  if FStack.ContainsKey(AKey) then
  begin
    Inc(FCycleReads);
    if Have then ASum:= E.Sum;
    Exit(False);
  end;
  if Have and ((not E.Partial) or (E.Round = FRound)) then
  begin
    ASum:= E.Sum;
    Exit(False);
  end;
  if (FStack.Count >= FCfg.MaxDepth) or DepthCapped(AKey) then
  begin
    FCapHit:= True;
    Inc(FCycleReads);   { the caller's answer is incomplete: re-query next round }
    Exit(False);
  end;
  if Have then ASum:= E.Sum
  else Inc(FStats.Keys);
  FStack.Add(AKey, True);
  Result:= True;
end;

procedure TTaintWalker.Leave(const AKey: string; const ASum: TSummary; AStartCycles: Integer);
var
  E  : TMemoEntry;
  Old: TMemoEntry;
begin
  FStack.Remove(AKey);
  E.Sum    := ASum;
  E.Partial:= FCycleReads > AStartCycles;
  E.Round  := FRound;
  if FMemo.TryGetValue(AKey, Old) then
  begin
    if (Length(Old.Sum.Hits) <> Length(ASum.Hits)) or (Length(Old.Sum.Params) <> Length(ASum.Params))
       or (TagCount(Old.Sum) <> TagCount(ASum)) then
      FChanged:= True;
  end
  else if E.Partial then
    FChanged:= True;
  FMemo.AddOrSetValue(AKey, E);
end;

function TTaintWalker.EvalRows(AStore: Integer; const X: TSymbol; const ARows: TArray<TDataFlowRow>): TSummary;
var
  SiteKey: string;
begin
  Result:= Default(TSummary);
  if DepthCapped(X.QualifiedName) then Exit;
  Inc(FEvalDepth);
  try
    { 2.0 LINTSPEED: by reference. A row holds about ten strings, and for Row in ARows copied every one of
      them for each row of each step of every walk }
    for var RowNo: Integer:= 0 to High(ARows) do
    begin
      var Row: PDataFlowRow:= @ARows[RowNo];
      if (FCat = TAINT_CAT_CRED) and CredRow(AStore, X, Row^, Result) then Continue
      else if Row.SrcKind = DF_SRC_PARAM then AddParam(Result, Row.SrcIndex)
      else if (Row.SrcKind = DF_SRC_REF) or (Row.SrcKind = DF_SRC_ARGOUT) then
      begin
        { a call site already being evaluated on this walk (a loop-carried
          S := F(S) makes F's argument derive from F's own result): it adds
          nothing the other rows do not -- the least fixpoint -- so skip it, and
          count it as a cycle read so an enclosing memo key is re-queried as partial }
        SiteKey:= Format('%d|%d|%d|%d|%s|%d', [AStore, X.Id, Row.SrcLine, Row.SrcCol, Row.SrcKind, Row.SrcIndex]);
        if FSites.ContainsKey(SiteKey) then
        begin
          Inc(FCycleReads);
          Continue;
        end;
        { 1.68 LINTPERF2: a site reached again in this round answers from the site memo. Without it a
          chain of calls passing one var twice (Mix(S, S) ...) re-evaluated the previous call's out
          argument once per path: 2^N (ORM3 lint-all's taint pass never finished). Only a COMPLETE
          answer is kept -- no cycle read and no depth cap while it was computed -- so it is the
          answer a re-evaluation would give; the memo is emptied with every new round (EvalSink). }
        var MemoKey: string:= Format('%s|%d|%d|%s', [SiteKey, FLibDepth, Row.FileId, Row.SrcName]);
        var Sub: TSummary;
        if FSiteMemo.TryGetValue(MemoKey, Sub) then
        begin
          Merge(Result, Sub, True);
          Continue;
        end;
        { 2.12: an incomplete answer (a cycle, or max_depth) depends on the way that led here, so it is not kept at once. A site
          that gave SITE_REPEATS of them in one round answers with the last one: below max_depth every S := F(S) + F(S) doubled
          the work again, and the walk over DL Console's own index did not end. The answer stays marked as incomplete. }
        var Partial: TPair<Integer, TSummary>;
        if not FSitePartial.TryGetValue(MemoKey, Partial) then Partial:= Default(TPair<Integer, TSummary>);
        if Partial.Key >= SITE_REPEATS then
        begin
          Inc(FCycleReads);
          Merge(Result, Partial.Value, True);
          Continue;
        end;
        var Cycles0: Integer:= FCycleReads;
        var Caps0  : Integer:= FStats.DepthCaps;
        FSites.Add(SiteKey, True);
        try
          Sub:= if Row.SrcKind = DF_SRC_REF then EvalRef(AStore, X, Row^) else EvalArgOut(AStore, X, Row^);
        finally
          FSites.Remove(SiteKey);
        end;
        Merge(Result, Sub, True);
        if (FCycleReads = Cycles0) and (FStats.DepthCaps = Caps0) then FSiteMemo.AddOrSetValue(MemoKey, Sub)
        else
        begin
          Partial.Key  := Partial.Key + 1;
          Partial.Value:= Sub;
          FSitePartial.AddOrSetValue(MemoKey, Partial);
        end;
      end
      { TAINT-CS 1.69: with params -- X's own earlier write hands X's parameters back (WriterSummary) }
      else if Row.SrcKind = DF_SRC_FIELD then Merge(Result, FieldSummary(AStore, X, Row^), True)
      else if Row.SrcKind = DF_SRC_GLOBAL then Merge(Result, GlobalSummary(AStore, X, Row^), True);
    end;
  finally
    Dec(FEvalDepth);
  end;
end;

{ A src 'ref' row: the value of the call / read at (SrcLine, SrcCol) inside X. }
function TTaintWalker.EvalRef(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow): TSummary;  // dl:ok cyclomatic-complexity@5415, too-many-exit-points@1594, cognitive-complexity@6c95 -- REVIEWED 2026-12-27 INT29: now cyclomatic-complexity 68, cognitive-complexity 86, more branches of the same kind, the reason stands; REVIEWED 2026-12-26 SELFLZ29: grown to cyclomatic-complexity 66, cognitive-complexity 84, the reason stands; REVIEWED 2026-12-20 SELFLINT2: one flat dispatch over the data-flow row source kinds; splitting scatters the shared Result/memo state; REVIEWED 2026-12-20 INT21: same flat dispatch; each arm exits with its summary; REVIEWED 2026-12-21 TAINT23: plus the argv-sanitizer arm; REVIEWED 2026-12-23 DLSELFFIX24: re-read after the routine/line changed, the reasoning above still holds; REVIEWED 2026-12-23 SELFLZ25: re-measured, the reason above still holds
var
  R   : TResolved;
  Src : TTaintSourceEntry;
  San : TTaintSanitizerEntry;
  Prp : TTaintPropagatorEntry;
  Weak: Boolean;
  I   : Integer;
begin
  Result:= Default(TSummary);
  { 0. a bare read of a field the owner INHERITS: the extractor only classifies the
    owner's own fields (T1 contract), so an ancestor's field arrives as a ref by
    name and is resolved here -- then it is a field read like any other. }
  if IsInheritedField(AStore, X, ARow.SrcName) then
  begin
    var FRow:= ARow;
    FRow.SrcKind:= DF_SRC_FIELD;
    Exit(FieldSummary(AStore, X, FRow));
  end;
  R:= Resolve(AStore, X, ARow.FileId, ARow.SrcLine, ARow.SrcCol, ARow.SrcName);
  { a. a catalogued source (attacker input is no credential: that rule has its own sources, CredRow) }
  for var SrcNo: Integer in EntriesNamed(FSrcByName, R.Name) do
  begin
    Src:= FCfg.Sources[SrcNo];
    if NameMatches(Src.Name, R, ARow.FileId, Weak) then
    begin
      if FCat = TAINT_CAT_CRED then Exit;
      { a source this rule trusts (ParamStr under path-traversal), or a trusted argument
        (ParamStr(0)): clean, not walked into }
      if Trusts(Src) then Exit;
      if (Src.TrustedArgs <> nil) and InStrs(CallArgText(AStore, ARow.FileId, ARow.SrcLine, ARow.SrcCol), Src.TrustedArgs) then Exit;
      { 2.3 TAINTREG23: the host's own settings (BDS root) are trusted for path / regex sinks }
      if HostTrusted(AStore, X, Src, ARow) or ReadsNumberField(AStore, X, ARow) then Exit;
      AddHit(Result, SourceHit(AStore, X, ARow,
        SourceTitle(Src),
        Src.Kind, '', Weak or R.Weak or SameText(Src.Confidence, CONF_WEAK)));
      Exit;
    end;
  end;
  { a2. 1.68 GAPS168 (G-73): the member chained after this call is a catalogued read --
    `Q.FieldByName('N').AsString`, a database column (second-order) source by default }
  if (FCat <> TAINT_CAT_CRED) and (ReadsNumberField(AStore, X, ARow) or ChainTailHit(AStore, X, ARow, Result)) then Exit;
  { e. an unresolved `X.Text` on a receiver named like an input control }
  var ReadsControls: Boolean:= (FCfg.WeakReceiverRegex <> '') and not FRemoteSink and not MatchText(FCat, [TAINT_CAT_CRED, TAINT_CAT_MAIL, TAINT_CAT_CRYPTO]);
  if (not R.Found) and ReadsControls and SameText(R.Name, WEAK_TEXT_LEAF) and (R.Receiver <> '')
     and FWeakRegex.IsMatch(R.Receiver) then
  begin
    { F1: a receiver of known type is no longer judged by its spelling. An input control is
      a certain source; a type proven not to be one (a TLabel named ParamsLabel) is no source. }
    var Verdict: TDescent:= tdUnknown;
    if R.F1Type <> '' then Verdict:= InputControlVerdict(R.F1Type);
    if Verdict = tdNo then Exit;
    AddHit(Result, SourceHit(AStore, X, ARow, R.Receiver + '.' + R.Name, KIND_READ,
      if Verdict = tdYes then ' (receiver type ' + R.F1Type + ')' else ' (weak: receiver name)', Verdict <> tdYes));
    Exit;
  end;
  { b. a sanitizer for this category stops the branch }
  for var SanNo: Integer in EntriesNamed(FSanByName, R.Name) do
  begin
    San:= FCfg.Sanitizers[SanNo];
    { 2.3 TAINT23: argument quoting at a no-shell sink }
    if ArgvQuoted(AStore, San, R, ARow) then Exit;
    if (InStrs(FCat, San.Sanitizes) or InStrs(TAINT_CAT_ALL, San.Sanitizes)) and NameMatches(San.Name, R, ARow.FileId, Weak) then
    begin
      { 2.2 CRYPTOSINK: a conversion (StrToIntDef, StrToBool) keeps the attacker's choice of a setting: it carries
        its first argument instead of cleaning it }
      { 2.9: a sanitizer of SQL text only doubles quotes; a closing brace in its argument still ends a FireDAC escape }
      if (SameText(FCat, TAINT_CAT_CRYPTO) and not InStrs(FCat, San.Sanitizes))
         or (FBraceSink and not InStrs(TAINT_CAT_ALL, San.Sanitizes)) then
        Exit(EvalRows(AStore, X, ArgRowsAt(AStore, X, ARow.FileId, ARow.SrcLine, ARow.SrcCol, [0])));
      Exit;
    end;
  end;
  { b2. a call that names a line break (StringReplace(S, #13#10, ' ', ..)) cleans a mail header }
  if SameText(FCat, TAINT_CAT_MAIL) and TRegEx.IsMatch(R.Name, '^' + BREAK_TEST_RX, [roIgnoreCase])
     and TRegEx.IsMatch(CallArgText(AStore, ARow.FileId, ARow.SrcLine, ARow.SrcCol), BREAK_RX, [roIgnoreCase]) then Exit;
  { c. a propagator: the listed arguments at this site (not a path hop: the value
    stays in the same routine) }
  for var PrpNo: Integer in EntriesNamed(FPrpByName, R.Name) do
  begin
    Prp:= FCfg.Propagators[PrpNo];
    if SameText(Prp.ToSlot, SLOT_RESULT) and NameMatches(Prp.Name, R, ARow.FileId, Weak) then
    begin
      var PrpRows: TArray<TDataFlowRow>:= ArgRowsAt(AStore, X, ARow.FileId, ARow.SrcLine, ARow.SrcCol, Prp.Args);
      { 2.5 FPFIX25-5B: a Format argument printed through %d / %u / %x / %f .. is digits, not SQL text }
      if SameText(FCat, TAINT_CAT_SQL) and SameText(R.Name, 'Format') and (Length(PrpRows) > 0) then
      begin
        var DigitIds: TArray<string>:= NumericFormatIds(AStore, ARow.FileId, ARow.SrcLine, ARow.SrcCol);
        if Length(DigitIds) > 0 then
        begin
          var Kept: TArray<TDataFlowRow>:= nil;
          for var PR: TDataFlowRow in PrpRows do
            if (PR.DstIndex <> 1) or not InStrs(LowerCase(PR.SrcName), DigitIds) then Kept:= Kept + [PR];
          PrpRows:= Kept;
        end;
      end;
      { 2.5 TAINTGUARD26: an argument a whitelist guard checked before this call is no SQL text an attacker shapes }
      if SameText(FCat, TAINT_CAT_SQL) then PrpRows:= GuardFiltered(AStore, X, ARow.FileId, ARow.SrcLine, ARow.SrcCol, PrpRows);
      Result:= EvalRows(AStore, X, PrpRows);
      if R.Found and (R.Store = STORE_PROJECT) then Result:= ViaCall(Result);
      if Weak then
        for I:= 0 to High(Result.Hits) do Result.Hits[I].Weak:= True;
      Exit;
    end;
  end;
  { c2. a project routine that tests the folder itself hands back a checked path }
  if SameText(FCat, TAINT_CAT_PATH) and R.Found and (R.Store = STORE_PROJECT) and IsRoutine(R.Sym)
     and FolderChecked(R.Store, R.Sym, R.Sym.ImplEndLine, SLOT_RESULT) then Exit;
  if SameText(FCat, TAINT_CAT_MAIL) and R.Found and (R.Store = STORE_PROJECT) and IsRoutine(R.Sym)
     and BreaksHandled(R.Store, R.Sym, R.Sym.ImplEndLine) then Exit;
  { c2b. 2.5 FPFIX25-5: a project function that doubles the quote character (QuoteRepoIdent) hands back a quoted piece of SQL }
  var QuotingCounts: Boolean:= SameText(FCat, TAINT_CAT_SQL) and not FBraceSink;
  if QuotingCounts and R.Found and (R.Store = STORE_PROJECT) and IsRoutine(R.Sym) and QuoteDoubler(R.Store, R.Sym) then Exit;
  { c3. 2.2 CRYPTOSINK: a cast to a number, a flag, an enumeration or a set (Byte(N), TIdSSLVerifyModeSet(B)) keeps
    the attacker's choice under taint-weak-crypto }
  if SameText(FCat, TAINT_CAT_CRYPTO)
     and (MatchText(R.Name, ORDINAL_CASTS) or (R.Found and (R.Sym.Kind in [skEnum, skTypeAlias]))) then
    Exit(EvalRows(AStore, X, ArgRowsAt(AStore, X, ARow.FileId, ARow.SrcLine, ARow.SrcCol, [0])));
  { d. a routine whose own facts say what its Result derives from }
  Result:= CallSummary(AStore, X, ARow, R, SLOT_RESULT, -1);
end;

{ READ169-ALIAS (G-66 slice 2): the instances of routine X that are FRESH and stay inside X, from the 1.69 alias
  facts (EXT169-ALIAS2: recv events kept, Self 'escapes' summaries, alloc slot at the Create leaf). A set is fresh
  when it holds an allocation and only local / alloc slots (no parameter, field, global, call result, Result), when no
  event lets it leave (arg, store_field, store_global, return, to_intf), when every call on it is a certain call edge,
  and when neither its constructor nor any method called on it lets Self escape -- one level deeper too: the callee
  calls no routine that lets ITS Self escape (an over-approximation: any receiver). Then every field of that instance
  is written only by the calls on it in X. Loaded once per routine; no alias tables -> nothing is fresh. }
procedure TTaintWalker.LoadInstances(const X: TSymbol);
const
  { the call at the row's position, or a routine it calls, lets Self escape }
  ESC_AT =
    'EXISTS (SELECT 1 FROM refs r JOIN call_edges ce ON ce.ref_id = r.id ' +
    '  WHERE r.file_id = %0:s.file_id AND r.start_line = %0:s.line AND r.start_col = %0:s.col ' +
    '  AND (EXISTS (SELECT 1 FROM alias_summaries m WHERE m.symbol_id = ce.target_symbol_id ' +
    '               AND m.slot_kind = ''self'' AND m.effect = ''escapes'') ' +
    '    OR EXISTS (SELECT 1 FROM refs r2 JOIN call_edges c2 ON c2.ref_id = r2.id ' +
    '               JOIN alias_summaries m2 ON m2.symbol_id = c2.target_symbol_id ' +
    '               WHERE r2.enclosing_symbol_id = ce.target_symbol_id ' +
    '               AND m2.slot_kind = ''self'' AND m2.effect = ''escapes'')))';
  CERTAIN_AT =
    'EXISTS (SELECT 1 FROM refs r JOIN call_edges ce ON ce.ref_id = r.id ' +
    '  WHERE r.file_id = e.file_id AND r.start_line = e.line AND r.start_col = e.col AND ce.confidence = ''certain'')';
  COL_SRC = 0;
  COL_SET = 1;
  COL_KIND = 2;
  COL_LINE = 3;
  COL_COL = 4;
  COL_ESC = 5;
  COL_CERTAIN = 6;
  SET_BAD = 1;
  SET_ALLOC = 2;
  RECV_TAG = 'r|';
var
  Flags: TDictionary<Integer, Integer>;
  Calls: TList<string>;
  F    : Integer;
begin
  if FInstDone.ContainsKey(X.Id) then Exit;
  FInstDone.Add(X.Id, True);
  if not FInstProbed then
  begin
    FInstProbed:= True;
    FInstReady:= (FStores[STORE_PROJECT] is TSQLiteSymbolStore) and
      TSQLiteSymbolStore(FStores[STORE_PROJECT]).HasV169AliasTables;
    if not FInstReady then Exit;
    FInstQuery:= TFDQuery.Create(nil);
    FInstQuery.Connection:= TSQLiteSymbolStore(FStores[STORE_PROJECT]).GetConnection;
    AttachQueryReuse(FInstQuery); { 1.70 FIXR1: long-lived; see DRagLint.Storage.SQLite.QUERY_REPREPARE_AT }
    FInstQuery.SQL.Text:=
      'SELECT 0, a.set_no, a.slot_kind, a.line, a.col, ' + Format(ESC_AT, ['a']) + ', 1 ' +
      'FROM alias_slots a WHERE a.symbol_id = :s ' +
      'UNION ALL SELECT 1, e.set_no, e.ev_kind, e.line, e.col, ' + Format(ESC_AT, ['e']) + ', ' + CERTAIN_AT + ' ' +
      'FROM alias_events e WHERE e.symbol_id = :s';
  end;
  if not FInstReady then Exit;
  Flags:= TDictionary<Integer, Integer>.Create;
  Calls:= TList<string>.Create;  { 'set|line|col' of every call / allocation on a set }
  try
    FInstQuery.ParamByName('s').AsLargeInt:= X.Id;
    FInstQuery.Open;
    try
      while not FInstQuery.Eof do
      begin
        var LSet: Integer:= FInstQuery.Fields[COL_SET].AsInteger;
        var LKind: string:= FInstQuery.Fields[COL_KIND].AsString;
        var LPos: string:= Format('%d|%d|%d', [LSet, FInstQuery.Fields[COL_LINE].AsInteger, FInstQuery.Fields[COL_COL].AsInteger]);
        if not Flags.TryGetValue(LSet, F) then F:= 0;
        var LEsc: Boolean:= FInstQuery.Fields[COL_ESC].AsInteger <> 0;
        if FInstQuery.Fields[COL_SRC].AsInteger = 0 then
        begin
          if LKind = 'alloc' then
          begin
            F:= F or SET_ALLOC;
            Calls.Add(LPos);
            if LEsc then F:= F or SET_BAD;
          end
          else if LKind <> 'local' then F:= F or SET_BAD;
        end
        else if LKind = 'recv' then
        begin
          if LEsc or (FInstQuery.Fields[COL_CERTAIN].AsInteger = 0) then F:= F or SET_BAD
          else Calls.Add(RECV_TAG + LPos);
        end
        else if (LKind <> 'free') and (LKind <> 'intf_nil') then F:= F or SET_BAD;
        Flags.AddOrSetValue(LSet, F);
        FInstQuery.Next;
      end;
    finally
      FInstQuery.Close;
    end;
    for var C: string in Calls do
    begin
      var LIsRecv: Boolean:= StartsText(RECV_TAG, C);
      var LPos: string:= if LIsRecv then Copy(C, Length(RECV_TAG) + 1, MaxInt) else C;
      var LSet: Integer:= StrToInt(Copy(LPos, 1, Pos('|', LPos) - 1));
      if Flags[LSet] <> SET_ALLOC then Continue;
      FInstCalls.AddOrSetValue(IntToStr(X.Id) + '|' + LPos, True);
      if LIsRecv then
        FInstRecv.AddOrSetValue(IntToStr(X.Id) + '|' + Copy(LPos, Pos('|', LPos) + 1, MaxInt),
          IntToStr(X.Id) + '|' + IntToStr(LSet));
    end;
  finally
    Calls.Free;
    Flags.Free;
  end;
end;

{ True when the call at ALine:ACol of routine X is made on a fresh, non-escaping instance (LoadInstances); ASet is
  that instance's key 'routine|set'. }
function TTaintWalker.FreshReceiverSet(const X: TSymbol; ALine, ACol: Integer; out ASet: string): Boolean;
begin
  LoadInstances(X);
  Result:= FInstRecv.TryGetValue(Format('%d|%d|%d', [X.Id, ALine, ACol]), ASet);
end;

{ READ169-ALIAS (G-66 slice 2): the hits of method T's result at ARow's call site in X, without those that cannot be
  realised on THIS receiver. Applies only when the receiver is a fresh, non-escaping instance of X. A hit is dropped
  when its value went through exactly one field hop, a field of T's own class, and no global hop, and the hit never
  passes a call or allocation on this instance inside X -- it was written into the field of ANOTHER instance. Every
  other hit (no field, two or more hops through fields, a global, a field of another class) is kept. }
function TTaintWalker.InstanceFiltered(const X, T: TSymbol; const ARow: TDataFlowRow; const ASub: TSummary): TSummary;
const
  NOTE_FIELD = 'via field ';
  NOTE_GLOBAL = 'via global ';
var
  LSet, LCls, LFile: string;
  H: THit;
  L: TLintLocation;
begin
  Result:= ASub;
  if (Length(ASub.Hits) = 0) or (ARow.SrcLine <= 0) or (T.ParentId <= 0) then Exit;
  if not FreshReceiverSet(X, ARow.SrcLine, ARow.SrcCol, LSet) then Exit;
  LCls:= Sym(STORE_PROJECT, T.ParentId).Name;
  if LCls = '' then Exit;
  LFile:= PathOf(STORE_PROJECT, ARow.FileId);
  Result.Hits:= nil;
  for H in ASub.Hits do
  begin
    var LFields: Integer:= 0;
    var LGlobals: Integer:= 0;
    var LOwn: Boolean:= False;
    var LInside: Boolean:= False;
    for L in H.Path do
    begin
      if StartsText(NOTE_GLOBAL, L.Note) then Inc(LGlobals)
      else if StartsText(NOTE_FIELD, L.Note) then
      begin
        Inc(LFields);
        LOwn:= StartsText(NOTE_FIELD + LCls + '.', L.Note);
      end;
      if SameText(L.FilePath, LFile) and FInstCalls.ContainsKey(Format('%s|%d|%d', [LSet, L.Line, L.Col])) then
        LInside:= True;
    end;
    if (LGlobals = 0) and (LFields = 1) and LOwn and not LInside then Continue;
    Result.Hits:= Result.Hits + [H];
  end;
end;

{ The value a call at ARow's source site hands back through ASlot ('result', or
  'outparam' AOutIdx): the callee's summary, its parameters mapped onto the
  argument rows at the site. Unresolved project calls try the library by name. }
function TTaintWalker.CallSummary(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow; const R: TResolved;
                                  const ASlot: string; AOutIdx: Integer): TSummary;
var
  Targets: TArray<TSymbol>;
  Cand   : TArray<TSymbol>;
  TStore : Integer;
  T      : TSymbol;
  Sub    : TSummary;
  Arg    : TSummary;
  I      : Integer;
  P      : Integer;
  Q      : Integer;
  Weak   : Boolean;
  Hop    : TLintLocation;
begin
  Result:= Default(TSummary);
  Targets:= nil;
  TStore := R.Store;
  Weak   := R.Weak;
  if R.Found and IsRoutine(R.Sym) then
    Targets:= [R.Sym] + Implementations(R.Store, R.Sym)
  else if (not R.Found) and (AStore = STORE_PROJECT) and (FStores[STORE_LIB] <> nil) and (R.Name <> '') then
  begin
    { no project binding: the library by name (a unique routine with a body, or the
      one owned by the receiver's type) }
    Cand:= LibRoutinesNamed(R.Name, R.RecvType);

    if Length(Cand) = 1 then
    begin
      Targets:= Cand;
      TStore := STORE_LIB;
      Weak   := Weak or ProjectHasRoutine(X.FileId, R.Name);
    end;
  end;
  { CYCLEBASE 1.70: a receiver held in a unit variable or a project-class field is one object for every routine }
  var Holders: TArray<Int64>:= if (AStore = STORE_PROJECT) and (R.Receiver <> '') then HolderIds(X, R.Receiver) else nil;
  for T in Targets do
  begin
    if TStore = STORE_LIB then
    begin
      if FLibDepth >= FCfg.LibDepth then Continue;
      Inc(FLibDepth);
      Inc(FStats.LibraryHops);
    end;
    try
      Sub:= SlotSummary(TStore, T, ASlot, AOutIdx);
    finally
      if TStore = STORE_LIB then Dec(FLibDepth);
    end;
    if (ASlot = SLOT_RESULT) and (AStore = STORE_PROJECT) and (TStore = STORE_PROJECT) then
      Sub:= InstanceFiltered(X, T, ARow, Sub);
    Hop:= Loc(AStore, X, ARow.FileId, ARow.SrcLine, ARow.SrcCol,
      (if ASlot = SLOT_RESULT then 'through ' else Format('out param %d of ', [AOutIdx])) + ShortName(TStore, T));
    MergeHop(Result, Sub, Hop, Weak, 0, Holders);
    { a parameter that flows to the slot: the caller's argument, through this callee (a hop) }
    for I:= 0 to High(Sub.Params) do
    begin
      P:= Sub.Params[I];
      Arg:= EvalRows(AStore, X, ArgRowsAt(AStore, X, ARow.FileId, ARow.SrcLine, ARow.SrcCol, [P]));
      { SLZ-TAINTFP: the argument lands only in fields PTags[I] of the out parameter }
      if I <= High(Sub.PTags) then Arg:= Tagged(Arg, Sub.PTags[I]);
      { 2.3 TAINTREG23: name the call (and the calls inside it) the parameter reaches the value through }
      var Via: string:= if TStore = STORE_PROJECT then
        Format('%d:%s', [T.Id, if ASlot = SLOT_RESULT then VIA_RESULT else IntToStr(AOutIdx)]) else VIA_UNKNOWN;
      if I <= High(Sub.PVia) then Via:= TagUnion(Via, Sub.PVia[I]);
      MergeHop(Result, Arg, Hop, Weak, 0, Holders);
      for Q:= 0 to High(Arg.Params) do
        AddParamTag(Result, Arg.Params[Q], '', TagUnion(Via, if Q <= High(Arg.PVia) then Arg.PVia[Q] else ''));
    end;
  end;
end;

function TTaintWalker.SlotSummary(AStore: Integer; const T: TSymbol; const ASlot: string; AOutIdx: Integer): TSummary;
var
  Key : string;
  Cyc : Integer;
  Rows: TArray<TDataFlowRow>;
  Row : TDataFlowRow;
begin
  Key:= Format('%s|%s|%d|%d|%d', [CatKey, ASlot, AStore, T.Id, AOutIdx]);
  if not Enter(Key, Result, Cyc) then Exit;
  try
    Rows:= nil;
    for Row in RowsOf(AStore, T.Id, ASlot) do
      if (ASlot = SLOT_RESULT) or (Row.DstIndex = AOutIdx) then Rows:= Rows + [Row];
    if ASlot = SLOT_RESULT then Merge(Result, EvalRows(AStore, T, Rows), True)
    else
      { SLZ-TAINTFP: row by row, each narrowed to the fields its source is written into }
      for Row in Rows do Merge(Result, Tagged(EvalRows(AStore, T, [Row]), FieldTagOf(AStore, T, Row)), True);
  finally
    Leave(Key, Result, Cyc);
  end;
end;

{ A src 'argout' row: a variable passed at position SrcIndex of the earlier call at
  (SrcLine, SrcCol) carries what the callee writes to that var/out parameter. }
function TTaintWalker.EvalArgOut(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow): TSummary;
var
  R   : TResolved;
  Src : TTaintSourceEntry;
  Prp : TTaintPropagatorEntry;
  Weak: Boolean;
begin
  Result:= Default(TSummary);
  R:= Resolve(AStore, X, ARow.FileId, ARow.SrcLine, ARow.SrcCol, ARow.SrcName);
  { a source CALL fills its out arguments (ReadLn(S)) }
  for var SrcNo: Integer in EntriesNamed(FSrcByName, R.Name) do
  begin
    Src:= FCfg.Sources[SrcNo];
    if SameText(Src.Kind, KIND_CALL) and NameMatches(Src.Name, R, ARow.FileId, Weak) then
    begin
      if FCat = TAINT_CAT_CRED then Exit;
      if Trusts(Src) then Exit;
      AddHit(Result, SourceHit(AStore, X, ARow, LastSeg(Src.Name), Src.Kind, ' (out argument)',
        Weak or R.Weak or SameText(Src.Confidence, CONF_WEAK)));
      Exit;
    end;
  end;
  for var PrpNo: Integer in EntriesNamed(FPrpByName, R.Name) do
  begin
    Prp:= FCfg.Propagators[PrpNo];
    if SameText(Prp.ToSlot, SLOT_OUTPARAM) and (Prp.OutIndex = ARow.SrcIndex) and NameMatches(Prp.Name, R, ARow.FileId, Weak) then
    begin
      var PrpRows: TArray<TDataFlowRow>:= ArgRowsAt(AStore, X, ARow.FileId, ARow.SrcLine, ARow.SrcCol, Prp.Args);
      { 2.5 FPFIX25-5B: a Format argument printed through %d / %u / %x / %f .. is digits, not SQL text }
      if SameText(FCat, TAINT_CAT_SQL) and SameText(R.Name, 'Format') and (Length(PrpRows) > 0) then
      begin
        var DigitIds: TArray<string>:= NumericFormatIds(AStore, ARow.FileId, ARow.SrcLine, ARow.SrcCol);
        if Length(DigitIds) > 0 then
        begin
          var Kept: TArray<TDataFlowRow>:= nil;
          for var PR: TDataFlowRow in PrpRows do
            if (PR.DstIndex <> 1) or not InStrs(LowerCase(PR.SrcName), DigitIds) then Kept:= Kept + [PR];
          PrpRows:= Kept;
        end;
      end;
      { 2.5 TAINTGUARD26: an argument a whitelist guard checked before this call is no SQL text an attacker shapes }
      if SameText(FCat, TAINT_CAT_SQL) then PrpRows:= GuardFiltered(AStore, X, ARow.FileId, ARow.SrcLine, ARow.SrcCol, PrpRows);
      Result:= EvalRows(AStore, X, PrpRows);
      if R.Found and (R.Store = STORE_PROJECT) then Result:= ViaCall(Result);
      Exit;
    end;
  end;
  Result:= CallSummary(AStore, X, ARow, R, SLOT_OUTPARAM, ARow.SrcIndex);
end;

{ Overrides of a virtual method T in its owner's descendants: a call through the
  base can land in any of them. }
function TTaintWalker.Implementations(AStore: Integer; const T: TSymbol): TArray<TSymbol>;
var
  Cls: TSymbol;
  Dn : string;
  C  : TSymbol;
  M  : TSymbol;
begin
  Result:= nil;
  if not T.IsVirtual then Exit;
  Cls:= Sym(AStore, T.ParentId);
  if (Cls.Kind not in [skClass, skInterface]) then Exit;
  for Dn in DescendantNamesOf(AStore, Cls.Name) do
    for C in SymbolsNamed(AStore, LastSeg(Dn)) do
      if C.Kind = skClass then
      begin
        M:= ChildNamed(AStore, C.Id, T.Name);
        if (M.Id > 0) and (M.Id <> T.Id) and IsRoutine(M) then Result:= Result + [M];
      end;
end;

{ The methods an override X overrides (callers of the base reach X by dispatch). }
function TTaintWalker.BaseMethods(const X: TSymbol): TArray<TSymbol>;
var
  Cls: TSymbol;
  Anc: TTypeAncestor;
  M  : TSymbol;
begin
  Result:= nil;
  if not LowerCase(X.Directives).Contains(DIR_OVERRIDE) then Exit;
  Cls:= Sym(STORE_PROJECT, X.ParentId);
  for Anc in AncestorsOf(STORE_PROJECT, Cls.Id) do
    if Anc.Resolved and (Anc.SymbolId > 0) then
    begin
      M:= ChildNamed(STORE_PROJECT, Anc.SymbolId, X.Name);
      if (M.Id > 0) and IsRoutine(M) then Result:= Result + [M];
    end;
end;

{ Parameter AIdx of project routine X as a source: every caller's argument AIdx. }
function TTaintWalker.CallersParam(const X: TSymbol; AIdx: Integer): TSummary;
var
  Key   : string;
  Cyc   : Integer;
  Bases : TArray<TSymbol>;
  B     : TSymbol;
  Caller: TResolvedCaller;
  Seen  : TDictionary<string, Boolean>;
  SeenK : string;
  C     : TSymbol;
  Row   : TDataFlowRow;
  Hop   : TLintLocation;
begin
  Key:= Format('%s|param|%d|%d', [CatKey, X.Id, AIdx]);
  if not Enter(Key, Result, Cyc) then Exit;
  Seen:= TDictionary<string, Boolean>.Create;
  try
    Bases:= [X] + BaseMethods(X);
    for B in Bases do
      for Caller in ResolvedCallsOnly(ResolvedCallersOf(B.Id)) do
      begin
        if Caller.EnclosingSymbolId <= 0 then Continue;
        if not SameText(Caller.Confidence, CONF_CERTAIN) and not FCfg.FollowAmbiguous then Continue;
        SeenK:= Format('%d|%d|%d', [B.Id, Caller.EnclosingSymbolId, Caller.CallSiteLine]);
        if Seen.ContainsKey(SeenK) then Continue;
        Seen.Add(SeenK, True);
        C:= Sym(STORE_PROJECT, Caller.EnclosingSymbolId);
        for Row in RowsOf(STORE_PROJECT, C.Id, DF_DST_ARG) do
          if (Row.DstLine = Caller.CallSiteLine) and (Row.DstIndex = AIdx) and SameText(Row.DstName, B.Name) then
          begin
            Hop:= Loc(STORE_PROJECT, C, Row.FileId, Row.DstLine, Row.DstCol,
              Format('argument %d of %s', [AIdx, ShortName(STORE_PROJECT, X)]));
            MergeHop(Result, Top(STORE_PROJECT, C, EvalRows(STORE_PROJECT, C, [Row])), Hop, False, 0);
          end;
      end;
  finally
    Seen.Free;
    Leave(Key, Result, Cyc);
  end;
end;

function TTaintWalker.Top(AStore: Integer; const X: TSymbol; const ASum: TSummary): TSummary;
var
  I  : Integer;
  Sub: TSummary;
begin
  Result:= Default(TSummary);
  Merge(Result, ASum, False);
  if AStore = STORE_PROJECT then
    for I:= 0 to High(ASum.Params) do
    begin
      Sub:= CallersParam(X, ASum.Params[I]);
      { SLZ-TAINTFP: a parameter that reached the value through a call: its field tags end here.
        2.3 TAINTREG23: unless no such call can hand the tagged fields on -- then the hit is no part of the value }
      if (I <= High(ASum.PVia)) and (ASum.PVia[I] <> '') then
      begin
        var Kept: TArray<THit>:= nil;
        for var H: THit in Sub.Hits do
          if (H.Tag = '') or not ViaDrops(ASum.PVia[I], H.Tag) then
          begin
            Kept:= Kept + [H];
            Kept[High(Kept)].Tag:= '';
          end;
        Sub.Hits:= Kept;
      end;
      Merge(Result, Sub, False);
    end;
end;

{ TAINT-CS 1.69 (G-66 slice 1): AWrite is reader X's OWN write of the name, on a line before
  the read ARead -- the value read is the one X stored in this invocation. A global read row
  carries no source position (src_line 0): its statement line (DstLine) stands in. }
class function TTaintWalker.LocalWrite(const X: TSymbol; const ARead, AWrite: TDataFlowRow): Boolean;
begin
  var ReadLine: Integer:= if ARead.SrcLine > 0 then ARead.SrcLine else ARead.DstLine;
  Result:= (AWrite.SymbolId = X.Id) and (AWrite.FileId = ARead.FileId) and (AWrite.DstLine < ReadLine);
end;

{ What one writer row AWrite (in routine AWriter) stores into the field / global X reads at ARead.
  A local write (LocalWrite) keeps X's parameters as Params, so the caller of X's slot maps them
  onto the arguments at ITS call site (CallSummary); any other writer's parameters stand for
  every caller of AWriter (Top), as before 1.69. Hits come back without the hop (the caller adds it). }
function TTaintWalker.WriterSummary(AStore: Integer; const X, AWriter: TSymbol; const ARead, AWrite: TDataFlowRow): TSummary;
begin
  if LocalWrite(X, ARead, AWrite) then Result:= EvalRows(AStore, X, [AWrite])
  else Result:= Top(AStore, AWriter, EvalRows(AStore, AWriter, [AWrite]));
end;

{ The memo key of a field / global read: ABase (shared by every reader) unless reader X wrote
  the name itself before the read -- then the answer depends on X and the read line. }
function TTaintWalker.WritersKey(const ABase: string; const X: TSymbol; const ARead: TDataFlowRow;
                                 const AWriters: TArray<TDataFlowRow>): string;
var
  W: TDataFlowRow;
begin
  Result:= ABase;
  for W in AWriters do
    if (W.ValClass = '') and LocalWrite(X, ARead, W) then
      Exit(Format('%s|cs|%d|%d|%d', [ABase, X.Id, ARead.SrcLine, ARead.DstLine]));
end;

const
  LIBRARY_MEMBER = 'lib';

{ 2.12 SQL312: what a member stands for: 'f:<name>' = a field of the project (also through a property that names it), LIBRARY_MEMBER = a
  member no class of the project declares, '' = not known (a getter, a member the index did not bind). }
function TTaintWalker.StorageOf(AStore: Integer; AFileId: Int64; const AStep: TMemberStep; AWrite: Boolean): string;
begin
  Result:= '';
  var Bound: TSymbol:= Default(TSymbol);
  for var Ref: TReference in RefsAt(AStore, AFileId, AStep.Line, AStep.Col) do
    if SameText(Ref.NameText, AStep.Name) and (Bound.Id = 0) and not SameText(Ref.Kind, REF_TYPE_USE) then
    begin
      if Ref.SymbolId > 0 then Bound:= Sym(AStore, Ref.SymbolId)
      else if AStore = STORE_PROJECT then Bound:= Sym(AStore, MemberOf(Ref.Id));
    end;
  if Bound.Id = 0 then
  begin
    for var S: TSymbol in SymbolsNamed(AStore, AStep.Name) do
      if (S.Kind in [skField, skProperty]) or IsRoutine(S) then Exit;
    Exit(LIBRARY_MEMBER);
  end;
  if Bound.Kind = skField then Exit('f:' + LowerCase(Bound.Name));
  if Bound.Kind <> skProperty then Exit;
  var Accessor: string:= AccessorOf(LinesOf(AStore, Bound.FileId), Bound.StartLine, AWrite);
  if (Accessor <> '') and (ChildNamed(AStore, Bound.ParentId, Accessor).Kind = skField) then Result:= 'f:' + Accessor;
end;

{ 2.12 SQL312: can a value written by AWrite be seen at the members ARead of the same object? True unless the two paths part at two
  members that are known to hold different things. }
function TTaintWalker.MemberReached(AStore: Integer; const AWrite: TDataFlowRow; AReadFile: Int64; const ARead: TArray<TMemberStep>): Boolean;
begin
  Result:= True;
  var Written: TArray<TMemberStep>:= MembersAfter(LinesOf(AStore, AWrite.FileId), AWrite.DstLine, AWrite.DstCol, AWrite.DstName);
  for var I: Integer:= 0 to Min(High(Written), High(ARead)) do
  begin
    if Written[I].Name = ARead[I].Name then Continue;
    var Target: string:= StorageOf(AStore, AWrite.FileId, Written[I], True);
    var Source: string:= StorageOf(AStore, AReadFile, ARead[I], False);
    if (Target = '') or (Source = '') then Exit;
    if (Target = LIBRARY_MEMBER) and (Source = LIBRARY_MEMBER) then Exit(ShowsSameValue(Written[I].Name, ARead[I]));
    if Target <> Source then Exit(False);
  end;
end;

{ 2.12 SQL312: the flow rows mark the whole object for `Obj.Prop := X`. The writers whose member can reach the member this row reads;
  ALeft names them for the memo key ('' = every writer counts): the answer depends on them and on nothing else of the read. A key
  with the names of the read members would split one answer into hundreds, and the walk through cycles would not end. }
function TTaintWalker.WritersOfMember(AStore: Integer; const AWriters: TArray<TDataFlowRow>; const ARead: TDataFlowRow; out ALeft: string): TArray<TDataFlowRow>;
begin
  ALeft:= '';
  if AWriters = nil then Exit(nil);
  var Lines: TArray<string>:= LinesOf(AStore, ARead.FileId);
  { a global read carries no position: every place of the name in the statement }
  var Places: TArray<TMemberStep>:= nil;
  if ARead.SrcLine > 0 then
  begin
    var Place: TMemberStep:= Default(TMemberStep);
    Place.Line:= ARead.SrcLine;
    Place.Col := ARead.SrcCol;
    Places:= [Place];
  end
  else Places:= PlacesInStatement(Lines, ARead.DstLine, ARead.SrcName);
  var Reads: TArray<TArray<TMemberStep>>:= nil;
  for var P: TMemberStep in Places do
  begin
    var Steps: TArray<TMemberStep>:= MembersAfter(Lines, P.Line, P.Col, ARead.SrcName);
    if Steps = nil then Exit(AWriters);
    Reads:= Reads + [Steps];
  end;
  if Reads = nil then Exit(AWriters);
  Result:= nil;
  var Left: TArray<string>:= nil;
  for var I: Integer:= 0 to High(AWriters) do
    for var Steps: TArray<TMemberStep> in Reads do
      if MemberReached(AStore, AWriters[I], ARead.FileId, Steps) then
      begin
        Result:= Result + [AWriters[I]];
        Left  := Left + [I.ToString];
        Break;
      end;
  if Length(Result) < Length(AWriters) then ALeft:= '|of ' + string.Join(',', Left);
end;

{ 2.12 SQL312: WritersOfMember, once for each place of a read: a walk comes back to the same read many times. }
function TTaintWalker.MemberWriters(AStore: Integer; const AWriters: TArray<TDataFlowRow>; const ARead: TDataFlowRow; out ALeft: string): TArray<TDataFlowRow>;
begin
  ALeft:= '';
  if AWriters = nil then Exit(nil);
  var Key: string:= Format('%d|%d|%d|%d|%d|%d|%s|%s', [AStore, ARead.FileId, ARead.SrcLine, ARead.SrcCol, ARead.DstLine, ARead.OwnerId, ARead.SrcKind, ARead.SrcName]);
  var Known: TPair<string, TArray<TDataFlowRow>>;
  if not FMemberWrites.TryGetValue(Key, Known) then
  begin
    Known.Value:= WritersOfMember(AStore, AWriters, ARead, Known.Key);
    FMemberWrites.Add(Key, Known);
  end;
  ALeft:= Known.Key;
  Result:= Known.Value;
end;

{ A src 'field' row read inside X: every writer of that field in the owner, its ancestors and
  descendants (object-insensitive by design); X's own earlier write per call site (WriterSummary). }
function TTaintWalker.FieldSummary(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow): TSummary;
var
  Key    : string;
  Cyc    : Integer;
  Owners : TArray<Int64>;
  Writers: TArray<TDataFlowRow>;
  Cls    : TSymbol;
  Anc    : TTypeAncestor;
  Dn     : string;
  C      : TSymbol;
  W      : TDataFlowRow;
  WS     : TSymbol;
  Hop    : TLintLocation;
  Sub    : TSummary;
  Q      : Integer;
begin
  { 2.8 PREC28-B: a connection names the database a user chose; the rows read through it are not that name }
  if FConnType.IsMatch(ChildNamed(AStore, ARow.OwnerId, ARow.SrcName).Signature) then Exit(Default(TSummary));
  Owners:= [ARow.OwnerId];
  Cls:= Sym(AStore, ARow.OwnerId);
  if Cls.Id > 0 then
  begin
    for Anc in AncestorsOf(AStore, Cls.Id) do
      if Anc.Resolved and (Anc.SymbolId > 0) then Owners:= Owners + [Anc.SymbolId];
    for Dn in DescendantNamesOf(AStore, Cls.Name) do
      for C in SymbolsNamed(AStore, LastSeg(Dn)) do
        if C.Kind = skClass then Owners:= Owners + [C.Id];
  end;
  var Left: string;
  Writers:= MemberWriters(AStore, FieldWritersOf(AStore, Owners, ARow.SrcName), ARow, Left);
  if Writers = nil then Exit(Default(TSummary));
  Key:= WritersKey(Format('%s|field|%d|%d|%s%s', [CatKey, AStore, ARow.OwnerId, LowerCase(ARow.SrcName), Left]), X, ARow, Writers);
  if not Enter(Key, Result, Cyc) then Exit;
  try
    for W in Writers do
    begin
      { v156 FIXRA (REV-1 #1): a VALUE row (ValClass <> '') is no taint carrier, as in RowsOf }
      if W.ValClass <> '' then Continue;
      Inc(FStats.RowsRead);
      WS:= Sym(AStore, W.SymbolId);
      Hop:= Loc(AStore, WS, W.FileId, W.DstLine, W.DstCol,
        Format('via field %s.%s written in %s', [Cls.Name, ARow.SrcName, ShortName(AStore, WS)]));
      Sub:= WriterSummary(AStore, X, WS, ARow, W);
      MergeHop(Result, Sub, Hop, False, 1);
      { a field hop ends any field tag of the parameter (as through a call) }
      for Q in Sub.Params do AddParamTag(Result, Q, '', VIA_UNKNOWN);
    end;
  finally
    Leave(Key, Result, Cyc);
  end;
end;

{ True when AName, read bare inside routine X, is a field X's class inherits: the
  class itself declares no member of that name (its own field would already be a
  'field' row; any other own member hides the ancestor's), and the NEAREST resolved
  ancestor declaring the name declares it as a field. }
function TTaintWalker.IsInheritedField(AStore: Integer; const X: TSymbol; const AName: string): Boolean;
var
  P  : TSymbol;
  C  : TSymbol;
  Anc: TTypeAncestor;
begin
  Result:= False;
  if (AName = '') or AName.Contains('.') or (X.ParentId <= 0) then Exit;
  P:= Sym(AStore, X.ParentId);
  if P.Kind <> skClass then Exit;
  if ChildNamed(AStore, P.Id, AName).Id > 0 then Exit;
  for Anc in AncestorsOf(AStore, P.Id) do
    if Anc.Resolved and (Anc.SymbolId > 0) then
    begin
      C:= ChildNamed(AStore, Anc.SymbolId, AName);
      if C.Id > 0 then Exit(C.Kind = skField);
    end;
end;

{ A src 'global' row read inside X: every writer of that unit variable; X's own earlier write
  per call site (WriterSummary). A writer in another file is weak when more than one unit
  declares a variable of that name. }
function TTaintWalker.GlobalSummary(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow): TSummary;
var
  Key    : string;
  Cyc    : Integer;
  Decls  : Integer;
  Writers: TArray<TDataFlowRow>;
  S      : TSymbol;
  W      : TDataFlowRow;
  WS     : TSymbol;
  Hop    : TLintLocation;
  Sub    : TSummary;
  Q      : Integer;
begin
  var Left: string;
  Writers:= MemberWriters(AStore, GlobalWritersOf(AStore, ARow.SrcName), ARow, Left);
  if Writers = nil then Exit(Default(TSummary));
  Key:= WritersKey(Format('%s|global|%d|%s%s', [CatKey, AStore, LowerCase(ARow.SrcName), Left]), X, ARow, Writers);
  if not Enter(Key, Result, Cyc) then Exit;
  try
    Decls:= 0;
    for S in SymbolsNamed(AStore, ARow.SrcName) do
      if S.Kind = skVarDecl then Inc(Decls);
    for W in Writers do
    begin
      { v156 FIXRA (REV-1 #1): a VALUE row (ValClass <> '') is no taint carrier, as in RowsOf }
      if W.ValClass <> '' then Continue;
      Inc(FStats.RowsRead);
      WS:= Sym(AStore, W.SymbolId);
      Hop:= Loc(AStore, WS, W.FileId, W.DstLine, W.DstCol,
        Format('via global %s written in %s', [ARow.SrcName, ShortName(AStore, WS)]));
      Sub:= WriterSummary(AStore, X, WS, ARow, W);
      MergeHop(Result, Sub, Hop, (W.FileId <> ARow.FileId) and (Decls > 1), 1);
      for Q in Sub.Params do AddParamTag(Result, Q, '', VIA_UNKNOWN);
    end;
  finally
    Leave(Key, Result, Cyc);
  end;
end;

{ A receiver without its last argument or index list: `Q.MacroByName('W')` -> `Q.MacroByName`,
  `Q.Macros[0]` -> `Q.Macros`; a bare `MacroByName('W')` gets the dot a receiver suffix starts with. }
function WithoutArgs(const AReceiver: string): string;
begin
  Result:= AReceiver;
  if not (EndsStr(')', Result) or EndsStr(']', Result)) then Exit;
  var Depth: Integer:= 0;
  for var P: Integer:= Length(AReceiver) downto 1 do
  begin
    if CharInSet(AReceiver[P], [')', ']']) then Inc(Depth)
    else if CharInSet(AReceiver[P], ['(', '[']) then Dec(Depth);
    if Depth = 0 then
    begin
      Result:= TrimRight(Copy(AReceiver, 1, P - 1));
      Break;
    end;
  end;
  if not Result.Contains('.') then Result:= '.' + Result;
end;

{ 2.2 CRYPTOSINK: the name a sink entry is looked up by -- a 'result' row has no name of its own, it is 'Result'. }
function SinkName(const ARow: TDataFlowRow): string;
begin
  Result:= if ARow.DstKind = DF_DST_RESULT then 'Result' else ARow.DstName;
end;

{ The catalogue-only half of a sink match: name, kind, argument position, receiver suffix. }
function SinkShapeMatches(const AEntry: TTaintSinkEntry; const ARow: TDataFlowRow): Boolean;
var
  KindOk    : Boolean;
  ReceiverOk: Boolean;
begin
  if SameText(AEntry.Kind, KIND_WRITE) then KindOk:= ARow.DstKind = DF_DST_WRITE
  else if SameText(AEntry.Kind, KIND_OUTPARAM) then KindOk:= ARow.DstKind = DF_DST_OUTPARAM
  else if SameText(AEntry.Kind, KIND_RESULT) then KindOk:= ARow.DstKind = DF_DST_RESULT
  else KindOk:= (ARow.DstKind = DF_DST_ARG) and (Length(AEntry.Args) > 0) and InInts(ARow.DstIndex, AEntry.Args);
  ReceiverOk:= (AEntry.ReceiverSuffix = '') or EndsText(AEntry.ReceiverSuffix, WithoutArgs(ARow.DstReceiver));
  Result:= SameText(AEntry.Name, SinkName(ARow)) and KindOk and ReceiverOk;
end;

{ A routine declared with the external directive: its body is the operating system's, not project code. }
function IsExternalImport(const X: TSymbol): Boolean;
begin
  Result:= (X.ImplStartLine <= 0) and (' ' + X.Directives + ' ').Contains(' external ');
end;

{ 2.9: True when the code of X still names AName after every text AHarmless matches is taken out ("M.DataType:= mdString"). An
  empty AHarmless, or a body that cannot be read, answers True: every mention counts then. }
function TTaintWalker.MentionsBeyond(const X: TSymbol; const AName, AHarmless: string): Boolean;
begin
  var Lines: TArray<string>:= LinesOf(STORE_PROJECT, X.FileId);
  if (AHarmless = '') or (X.ImplStartLine <= 0) or (X.ImplEndLine > Length(Lines)) then Exit(True);
  var Code: string:= string.Join(' ', CodeOnly(Lines, X.ImplStartLine - 1, X.ImplEndLine - 1));
  Result:= TRegEx.IsMatch(TRegEx.Replace(Code, AHarmless, ' ', [roIgnoreCase]), '\b' + TRegEx.Escape(AName) + '\b', [roIgnoreCase]);
end;

function TTaintWalker.SinkMatches(const AEntry: TTaintSinkEntry; const X: TSymbol; const ARow: TDataFlowRow;
                                  out AWeak: Boolean): Boolean;
var
  R: TResolved;
  P: TSymbol;
begin
  AWeak:= False;
  if not SinkShapeMatches(AEntry, ARow) then Exit(False);
  if (AEntry.UnlessMentions <> '') and BodyMentions(STORE_PROJECT, X, AEntry.UnlessMentions)
     and MentionsBeyond(X, AEntry.UnlessMentions, AEntry.HarmlessMention) then Exit(False);
  { 2.2 CRYPTOSINK: the routine must be the handler the entry names; its own out parameter or Result needs nothing more }
  if (AEntry.Signature <> '') and not TRegEx.IsMatch(X.Signature, AEntry.Signature, [roIgnoreCase]) then Exit(False);
  if MatchText(AEntry.Kind, [KIND_OUTPARAM, KIND_RESULT]) then Exit(True);
  if (AEntry.ArgsMatch <> '') and not TRegEx.IsMatch(CallArgText(STORE_PROJECT, ARow.FileId, ARow.DstLine, ARow.DstCol),
     AEntry.ArgsMatch, [roIgnoreCase]) then Exit(False);
  if (AEntry.SafeLastArg <> '') and TRegEx.IsMatch(CallArgText(STORE_PROJECT, ARow.FileId, ARow.DstLine, ARow.DstCol),
     ',\s*' + TRegEx.Escape(AEntry.SafeLastArg) + '$', [roIgnoreCase]) then Exit(False);
  R:= Resolve(STORE_PROJECT, X, ARow.FileId, ARow.DstLine, ARow.DstCol, ARow.DstName);
  { a resolved PROJECT routine of that name is project code, not the catalogued API }
  { an external import declared in the project IS the catalogued API (v156 FIX-TAINT) }
  if AEntry.TypeName = '' then Result:= not (R.Found and IsRoutine(R.Sym) and not IsExternalImport(R.Sym))
  else if R.Found and IsRoutine(R.Sym) then
  begin
    P:= Sym(STORE_PROJECT, R.Sym.ParentId);
    Result:= (P.Kind in [skClass, skRecord, skInterface]) and TypeIs(STORE_PROJECT, ARow.FileId, P.Name, AEntry.TypeName);
  end
  else if SameText(ARow.DstReceiver, AEntry.TypeName) then Result:= True { `Exception.Create(..)`: the class itself }
  else if R.RecvType <> '' then Result:= TypeIs(STORE_PROJECT, ARow.FileId, R.RecvType, AEntry.TypeName)
  else if SameText(AEntry.Name, 'Create') and (ARow.DstReceiver <> '') then
  begin
    { 2.4 FPFIX24-5 P1: a constructor sink names a class reference, never a variable; `Exception.Create(X)` is that
      class, so it matches only a type that is, or descends from, the catalogued one -- no name-only weak match }
    Result:= TypeIs(STORE_PROJECT, ARow.FileId, WithoutArgs(ARow.DstReceiver), AEntry.TypeName);
  end
  else
  begin
    { a typed sink is a member: a bare `Copy(S, 1, 2)` is never `TFile.Copy`; a member
      call on a receiver of unknown type matches by name only, reported weak }
    { 2.8 PREC28-B: System.Move(..) and System.Delete(S, 1, 2) are bare calls too: the receiver is a unit of the RTL }
    Result:= (ARow.DstReceiver <> '') and not MatchText(ARow.DstReceiver, RTL_UNIT_RECEIVERS) and not AEntry.Proven;
    AWeak := Result;
  end;
end;
function TTaintWalker.EvalSink(const X: TSymbol; const ARows: TArray<TDataFlowRow>): TSummary;
var
  Rounds: Integer;
begin
  FChanged:= False;
  Inc(FRound);
  FSiteMemo.Clear;  { site answers hold for one round only (EvalRows) }
  FSitePartial.Clear;
  Result:= Top(STORE_PROJECT, X, EvalRows(STORE_PROJECT, X, ARows));
  { re-query while a partial (cycle-reached) key keeps growing }
  Rounds:= 1;
  while FChanged and (Rounds < FCfg.MaxRounds) do
  begin
    FChanged:= False;
    Inc(FRound);
    FSiteMemo.Clear;
    FSitePartial.Clear;
    Merge(Result, Top(STORE_PROJECT, X, EvalRows(STORE_PROJECT, X, ARows)), False);
    Inc(Rounds);
  end;
  if FChanged then Inc(FStats.PartialKeys);
end;

{ v200 SEC-015: a write to a member of a call's result (`Q.MacroByName('W').AsRaw := S`) is a 'dsfield' row
  without a member name; the ref at its position names the member. The ref's receiver text holds no blanks around the
  arguments, the row's text is as written (Q.MacroByName( 'W' )). Any other row is returned as it is. }
function TTaintWalker.SinkRow(const ARow: TDataFlowRow): TDataFlowRow;
begin
  Result:= ARow;
  if (ARow.DstKind <> DF_DST_DSFIELD) or (ARow.DstReceiver = '') then Exit;
  for var R: TReference in RefsAt(STORE_PROJECT, ARow.FileId, ARow.DstLine, ARow.DstCol) do
    if SameText(R.ReceiverText.Replace(' ', ''), ARow.DstReceiver.Replace(' ', '')) then
    begin
      Result.DstKind:= DF_DST_WRITE;
      Result.DstName:= R.NameText;
      Exit;
    end;
end;

{ A name that says the value is a credential in the clear. }
function TTaintWalker.CredNamed(const AName: string): Boolean;
begin
  Result:= FCredName.IsMatch(AName) and not FCredClean.IsMatch(AName);
end;

{ The credential enters the flow where it is passed on (the row's destination), not where it was read. }
function TTaintWalker.CredHit(const X: TSymbol; const ARow: TDataFlowRow; const AName, AKind: string): THit;
begin
  Result:= Default(THit);
  Result.Key    := Format('%s|%d|%d|%s', [PathOf(STORE_PROJECT, ARow.FileId), ARow.DstLine, ARow.DstCol, LowerCase(AName)]);
  Result.SrcName:= AName;
  Result.SrcKind:= AKind;
  Result.SrcFile:= ARow.FileId;
  Result.Path   := [Loc(STORE_PROJECT, X, ARow.FileId, ARow.DstLine, ARow.DstCol, 'credential ' + AName)];
end;

{ A read whose member or function has a credential name: that name when its type is text, '' otherwise. An
  unbound name counts unless it reads like a verb (CheckPassword) or a control (edtPassword). }
function TTaintWalker.CredMember(const R: TResolved): string;
begin
  var T: string:= Trim(R.Sym.Signature);
  var IsText: Boolean:= False;
  if not R.Found then IsText:= not FCredVerb.IsMatch(R.Name) and not FCredControl.IsMatch(R.Name)
  else if IsRoutine(R.Sym) then
  begin
    T:= Trim(Copy(T, LastDelimiter(')', T) + 1, MaxInt)); { `: string` after the parameter list }
    IsText:= T.StartsWith(':') and FTextType.IsMatch(Trim(Copy(T, 2, MaxInt))) and not FCredVerb.IsMatch(R.Name);
  end
  else if R.Sym.Kind in [skField, skProperty, skVarDecl] then IsText:= FTextType.IsMatch(T);
  Result:= if IsText then R.Name else '';
end;

{ The credential a read gives by the text of its source line: a value stored under a credential key, or any
  value put into a local of a credential name; '' when neither. }
function TTaintWalker.CredOnLine(const X: TSymbol; const ARow: TDataFlowRow; const R: TResolved): string;
begin
  Result:= '';
  var Lines: TArray<string>:= LinesOf(STORE_PROJECT, ARow.FileId);
  if (ARow.SrcLine < 1) or (Length(Lines) < ARow.SrcLine) or (ARow.SrcCol < 1) then Exit;
  var Line: string:= Lines[ARow.SrcLine - 1];
  var M: TMatch:= FKeyedRead.Match(Copy(Line, ARow.SrcCol, MaxInt));
  if M.Success then
  begin
    var Tail: string:= if M.Groups.Count > 2 then M.Groups[2].Value else '';
    if MatchText(Tail, TEXT_MEMBERS) or ((Tail = '') and not MatchText(R.Name, KEYED_OBJECTS)) then
      for var Key: TMatch in TRegEx.Matches(M.Groups[1].Value, LITERAL_RX) do
        { the literal itself is never named: the list may hold a default value }
        if CredNamed(Key.Groups[1].Value) then Exit(R.Name + ' of a credential key');
  end;
  if not ARow.ViaLocal then Exit;
  M:= FAssignedTo.Match(Copy(Line, 1, ARow.SrcCol - 1));
  if M.Success and CredNamed(M.Groups[1].Value) then
  begin
    var LocalType: string:= DeclaredTypeOf(STORE_PROJECT, X, M.Groups[1].Value);
    if (LocalType = '') or FTextType.IsMatch(LocalType) then Result:= M.Groups[1].Value;
  end;
end;

{ GetLogin(User, Pwd): the text variable of a credential name in the argument position the row names; '' when none. }
function TTaintWalker.CredArgOut(const X: TSymbol; const ARow: TDataFlowRow): string;
begin
  Result:= '';
  var Args: TArray<string>:= CallArgText(STORE_PROJECT, ARow.FileId, ARow.SrcLine, ARow.SrcCol).Split([',']);
  if (ARow.SrcIndex < 0) or (Length(Args) <= ARow.SrcIndex) then Exit;
  var Arg: string:= Trim(Args[ARow.SrcIndex]);
  if CredNamed(Arg) and FTextType.IsMatch(DeclaredTypeOf(STORE_PROJECT, X, Arg)) then Result:= Arg;
end;

{ The credential rule's own reading of one data-flow row of project code. True = the row is settled here: it
  reads a credential (the hit is in AAcc), it passes a protecting call, or its type cannot carry one. }
function TTaintWalker.CredRow(AStore: Integer; const X: TSymbol; const ARow: TDataFlowRow; var AAcc: TSummary): Boolean;
begin
  Result:= False;
  if (AStore <> STORE_PROJECT) or IsLibFile(PathOf(AStore, ARow.FileId)) then Exit;
  if MatchStr(ARow.SrcKind, [DF_SRC_PARAM, DF_SRC_FIELD, DF_SRC_GLOBAL]) then
  begin
    var T: string:= DeclaredTypeOf(AStore, X, ARow.SrcName);
    if not FTextType.IsMatch(T) then Exit((T <> '') and not FCarrierType.IsMatch(T));
    if CredNamed(ARow.SrcName) then AddHit(AAcc, CredHit(X, ARow, ARow.SrcName, ARow.SrcKind));
    Exit(CredNamed(ARow.SrcName) or FCredClean.IsMatch(ARow.SrcName));
  end;
  if not MatchStr(ARow.SrcKind, [DF_SRC_REF, DF_SRC_ARGOUT]) then Exit;
  var R: TResolved:= Resolve(AStore, X, ARow.FileId, ARow.SrcLine, ARow.SrcCol, ARow.SrcName);
  if FCredClean.IsMatch(R.Name) or FCredClean.IsMatch(R.RecvType) then Exit(True);
  var Name: string;
  if ARow.SrcKind = DF_SRC_ARGOUT then Name:= CredArgOut(X, ARow)
  else if CredNamed(R.Name) then Name:= CredMember(R)
  else if MatchText(R.Name, TEXT_MEMBERS) and CredNamed(LastSeg(R.Receiver)) then Name:= LastSeg(R.Receiver)
  else Name:= CredOnLine(X, ARow, R);
  Result:= Name <> '';
  if Result then AddHit(AAcc, CredHit(X, ARow, Name, KIND_READ));
end;

{ credential-exposure reports where the credential is passed on -- the call site in the code that holds it, not
  the log routine it ends in: one finding per such site, with the shortest way to a sink. }
function TTaintWalker.CredFindings(const ASites: TList<TSinkSite>): TArray<TLintFinding>;
begin
  Result:= nil;
  var AtSite: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var Site: TSinkSite in ASites do
    begin
      if not SameText(Site.Rule, TAINT_RULE_CRED) then Continue;
      for var H: THit in Site.Hits do
      begin
        if H.Weak or FieldPruned(H, Site.X) then Continue;
        var F: TLintFinding:= Findings(Site.X, Site.Row, Site.Rule, Site.Cwe, Site.WeakSink, [H])[0];
        F.FileId    := H.SrcFile;
        F.FilePath  := H.Path[0].FilePath;
        F.StartLine := H.Path[0].Line;
        F.StartCol  := H.Path[0].Col;
        F.EndLine   := F.StartLine;
        F.EndCol    := F.StartCol + 1;
        F.SymbolName:= LastSeg(H.Path[0].Routine);
        var Names: string:= '';
        var Prev: string := '';
        for var P: TLintLocation in F.Path do
          if (P.Routine <> '') and not SameText(P.Routine, Prev) then
          begin
            Names:= Names + (if Names <> '' then ' -> ' else '') + DisplayRoutine(P.Routine);
            Prev := P.Routine;
          end;
        F.Message:= Format('Credential value %s reaches %s%s via %s -- %s', [H.SrcName,
          if Site.Row.DstReceiver <> '' then Site.Row.DstReceiver + '.' else '', Site.Row.DstName, Names, SinkCweText(Site.Cwe, Site.Rule)]);
        var Key: string:= Format('%d|%d|%d', [F.FileId, F.StartLine, F.StartCol]);
        var K: Integer;
        if not AtSite.TryGetValue(Key, K) then
        begin
          AtSite.Add(Key, Length(Result));
          Result:= Result + [F];
        end
        else if Length(F.Path) < Length(Result[K].Path) then Result[K]:= F;
      end;
    end;
  finally
    AtSite.Free;
  end;
end;

{ 2.9 W52: the text is a search in a directory, Filter := '<LDAP://..>;(..)': no SQL. }
function TTaintWalker.AsksDirectory(const X: TSymbol; const ARow: TDataFlowRow): Boolean;
const
  DIRECTORY = '\s*:=\s*(?:Format\s*\(\s*)?''<(?:LDAP|GC)://';
begin
  Result:= False;
  var Lines: TArray<string>:= LinesOf(STORE_PROJECT, ARow.FileId);
  if not SameText(SinkName(ARow), 'CommandText') or (ARow.DstLine < 1) or (ARow.DstLine > Length(Lines)) or (X.ImplStartLine < 1) then Exit;
  var Store: TMatch:= TRegEx.Match(Lines[ARow.DstLine - 1], '\bCommandText\s*:=\s*(\w+)\s*;', [roIgnoreCase]);
  if not Store.Success then Exit(TRegEx.IsMatch(Lines[ARow.DstLine - 1], '\bCommandText' + DIRECTORY, [roIgnoreCase]));
  { the last store into the variable above the sink decides }
  var Name: string:= '(?<![\w.])' + TRegEx.Escape(Store.Groups[1].Value);
  var IsStore: TRegEx:= TRegEx.Create(Name + '\s*:=', [roIgnoreCase]);
  for var I: Integer:= ARow.DstLine - 1 downto X.ImplStartLine do
    if IsStore.IsMatch(Lines[I - 1]) then Exit(TRegEx.IsMatch(Lines[I - 1], Name + DIRECTORY, [roIgnoreCase]));
end;

{ 2.10 R3: the text stands only where SQL wants the name of a table, a trigger, a generator, and nobody types it there: it comes
  from a row of the database, or a chain through three or more fields guesses that. Such names are read from the catalogue. A name
  that a user types, and a value, stay reported. }
function TTaintWalker.NamesATable(const AHit: THit; const ARow: TDataFlowRow): Boolean;
const
  FAR_FIELDS = 3;
  BEFORE_NAME = '\b(?:FROM|JOIN|INTO|UPDATE|TABLE|VIEW|INDEX|TRIGGER|GENERATOR|SEQUENCE|CONSTRAINT|PROCEDURE|GEN_ID\s*\()\s*["\[]?';
begin
  Result:= False;
  var Lines: TArray<string>:= LinesOf(STORE_PROJECT, ARow.FileId);
  if not (AHit.Weak or (AHit.Fields >= FAR_FIELDS)) or (ARow.DstLine < 1) or (ARow.DstLine > Length(Lines)) then Exit;
  var Line: string:= Lines[ARow.DstLine - 1];
  if not Line.Contains(';') and not Line.TrimRight.EndsWith(')') then Exit;  { the statement goes on in the next line }
  var Names: Integer:= TRegEx.Matches(Line, BEFORE_NAME + '%s', [roIgnoreCase]).Count;
  if Names > 0 then Exit(Names = TRegEx.Matches(Line, '%[^d]').Count);
  Result:= TRegEx.IsMatch(Line, BEFORE_NAME + '''\s*\+\s*[\w.\[\]]+(?:\s*\+\s*''["\]]?\s*;?'')?\s*\)?\s*;', [roIgnoreCase]);
end;

{ 2.9: the user types the WHOLE statement into a memo and no line on the way joins it with other text: a tool that
  runs SQL. An edit box holds a name, a number, a filter: it stays reported. The command line and ReadLn are no such place: a script, a shortcut or a file can fill them, and a program
  that runs such text as SQL is what the rule is for. }
function TTaintWalker.UserWritesStatement(const AHit: THit; const X: TSymbol; const ARow: TDataFlowRow): Boolean;
const
  STATEMENT_LINES = 8;
  JOINS = '\+|\b(?:Format(?:UTF8String)?|(?:Ansi)?(?:StringReplace|ReplaceStr|ReplaceText)|StuffString|Insert|Concat)\s*\(|' +
    '\.\s*(?:Replace|Append\w*|Insert|Join|Format)\s*\(';
  { a macro is put into a statement, SQL[2] is one line of it: never the whole }
  PART_SINKS: array[0..5] of string = ('AsRaw', 'Value', 'AsString', 'AsIdentifier', 'SQL', 'Strings');
  STATEMENT_CONTROLS = 'memo|rich|syn|^sql$';
  SQL_WRITES = '\bSQL\s*\.\s*(?:(?:Add|Append|Insert|AddStrings)\s*\(|Text\s*:=|Strings\s*\[)';

  function JoinsAt(const ALines: TArray<string>; ALine: Integer): Boolean;
  begin
    Result:= False;
    var LText : TRegEx:= TRegEx.Create('''[^'']*''|//.*$');
    var LJoins: TRegEx:= TRegEx.Create(JOINS, [roIgnoreCase]);
    for var I: Integer:= Max(ALine, 1) to Min(ALine + STATEMENT_LINES - 1, Length(ALines)) do
    begin
      var LCode: string:= LText.Replace(ALines[I - 1], '');
      if LJoins.IsMatch(LCode) then Exit(True);
      if LCode.Contains(';') then Break;
    end;
  end;

begin
  if not (EndsText('.Lines', AHit.SrcName) or EndsText('.' + WEAK_TEXT_LEAF, AHit.SrcName)) then Exit(False);
  { 2.10 R3: Query.SQL := Memo.Lines hands over every line }
  var LLinesNow: TArray<string>:= LinesOf(STORE_PROJECT, ARow.FileId);
  var LWhole: Boolean:= SameText(SinkName(ARow), 'SQL') and InRange(ARow.DstLine, 1, Length(LLinesNow))
    and TRegEx.IsMatch(LLinesNow[ARow.DstLine - 1], '\.\s*SQL\s*:=\s*\w+\s*\.\s*Lines\s*;', [roIgnoreCase]);
  if MatchText(SinkName(ARow), PART_SINKS) and not LWhole then Exit(False);
  if not EndsText('.Lines', AHit.SrcName) then
  begin
    { the control is named by its type where that is known: TMemo.Text }
    var LControl: string:= LastSeg(Copy(AHit.SrcName, 1, Length(AHit.SrcName) - Length(WEAK_TEXT_LEAF) - 1));
    if not (SameText(LControl, 'Lines') or TRegEx.IsMatch(LControl, STATEMENT_CONTROLS, [roIgnoreCase])) then Exit(False);
  end;
  if JoinsAt(LinesOf(STORE_PROJECT, ARow.FileId), ARow.DstLine) then Exit(False);
  for var LStep: TLintLocation in AHit.Path do
    if TFile.Exists(LStep.FilePath) and JoinsAt(TSourceFile.ReadAllLines(LStep.FilePath, TSourcePage.Machine), LStep.Line) then Exit(False);
  { SQL.Add(Head); SQL.Add(Edit.Text): the statement is joined line by line, so only the one write of a routine is whole }
  Result:= True;
  if MatchText(SinkName(ARow), ['Add', 'Append', 'Insert', 'AddStrings']) and (X.ImplStartLine > 0) then
  begin
    var LLines: TArray<string>:= LinesOf(STORE_PROJECT, X.FileId);
    var LBody: string:= string.Join(#10, Copy(LLines, X.ImplStartLine - 1, X.ImplEndLine - X.ImplStartLine + 1));
    Result:= (TRegEx.Matches(LBody, SQL_WRITES, [roIgnoreCase]).Count <= 1) and not TRegEx.IsMatch(LBody, '\bwith\b[^;]*\bSQL\b', [roIgnoreCase]);
  end;
end;

{ The ONE finding of a sink site and rule (TAINTDEDUP 1.52; nil when no hit): the best path --
  certain before weak, then shorter -- names the message, which ends "(N sources, M paths)"
  when more than one distinct path reaches the site; Paths keeps every distinct path. }
function TTaintWalker.Findings(const X: TSymbol; const ARow: TDataFlowRow; const ARule, ACwe: string; AWeakSink: Boolean;
                               const AHits: TArray<THit>): TArray<TLintFinding>;
var
  Hits   : TArray<THit>;
  Uniq   : TArray<THit>;
  Seen   : TDictionary<string, Boolean>;
  Sources: TDictionary<string, Boolean>;
  H      : THit;
  F      : TLintFinding;
  Weak   : Boolean;
  Guarded: Boolean;
  L      : TLintLocation;
  Sink   : TLintLocation;
  Names  : string;
  Prev   : string;
  PathKey: string;
  Parts  : TArray<string>;
  K      : Integer;
  Hops   : Integer;
begin
  Result:= nil;
  if SameText(ARule, TAINT_RULE_SQL) and AsksDirectory(X, ARow) then Exit;
  { SLZ-TAINTFP: drop the hits that only sit in record fields nothing downstream reads }
  Hits:= nil;
  for H in AHits do
    if not FieldPruned(H, X) and not (SameText(ARule, TAINT_RULE_SQL) and (UserWritesStatement(H, X, ARow) or NamesATable(H, ARow))) then Hits:= Hits + [H];
  if Hits = nil then Exit;
  var Cat: string:= RuleCategory(ARule); { the findings are written after the walk: FCat is the last site's }
  if SameText(ARule, TAINT_RULE_MAIL) and BreaksHandled(STORE_PROJECT, X, ARow.DstLine) then Exit;
  { a path the routine tests against its folder first is no traversal }
  if SameText(ARule, TAINT_RULE_PATH) and FolderChecked(STORE_PROJECT, X, ARow.DstLine,
     ArgText(CallArgText(STORE_PROJECT, ARow.FileId, ARow.DstLine, ARow.DstCol), ARow.DstIndex)) then Exit;
  TArray.Sort<THit>(Hits, TComparer<THit>.Construct(
    function(const A, B: THit): Integer
    begin
      Result:= Ord(OwnInput(A, Cat)) - Ord(OwnInput(B, Cat)); { 2.8: the source that matters names the message }
      if Result = 0 then Result:= Ord(A.Weak) - Ord(B.Weak);
      if Result = 0 then Result:= Length(A.Path) - Length(B.Path);
      if Result = 0 then Result:= CompareStr(A.Key, B.Key);
    end));
  { distinct paths (the argument rows of one call often walk the same hops) and source sites }
  Uniq:= nil;
  Seen:= TDictionary<string, Boolean>.Create;
  Sources:= TDictionary<string, Boolean>.Create;
  try
    for H in Hits do
    begin
      SetLength(Parts, Length(H.Path));
      for K:= 0 to High(H.Path) do
        Parts[K]:= Format('%s|%d|%d|%s', [H.Path[K].FilePath, H.Path[K].Line, H.Path[K].Col, H.Path[K].Note]);
      PathKey:= string.Join(';', Parts);
      if Seen.ContainsKey(PathKey) then Continue;
      Seen.Add(PathKey, True);
      Sources.AddOrSetValue(H.Key, True);
      Uniq:= Uniq + [H];
    end;
    F:= Default(TLintFinding);
    F.RuleId    := ARule;
    F.FileId    := ARow.FileId;
    F.FilePath  := PathOf(STORE_PROJECT, ARow.FileId);
    F.StartLine := ARow.DstLine;
    F.StartCol  := ARow.DstCol;
    F.EndLine   := ARow.DstLine;
    F.EndCol    := ARow.DstCol + Length(SinkName(ARow));
    F.SymbolName:= X.Name;
    Weak:= Uniq[0].Weak or AWeakSink;
    F.Severity:= RuleBaseSeverity(ARule);
    if Weak and FCfg.WeakSeverityDrop then F.Severity:= DropSeverity(F.Severity);
    Guarded:= SameText(ARule, TAINT_RULE_CMD) and ExistsGuarded(X, ARow);
    { sorted: when the first hit is, every hit is. A command keeps its error: the value may be handed on by another program }
    var Own: Boolean:= not SameText(ARule, TAINT_RULE_CMD) and OwnInput(Uniq[0], Cat);
    if Guarded or Own then F.Severity:= SEV_HINT;
    Sink:= Loc(STORE_PROJECT, X, ARow.FileId, ARow.DstLine, ARow.DstCol, 'sink ' + SinkName(ARow));
    F.Path:= Copy(Uniq[0].Path) + [Sink];
    Names:= '';
    Prev := '';
    Hops := 0;
    for L in F.Path do
      if (L.Routine <> '') and not SameText(L.Routine, Prev) then
      begin
        Names:= Names + IfThen(Names <> '', ' -> ') + DisplayRoutine(L.Routine);
        Prev := L.Routine;
        Inc(Hops);
      end;
    F.Message:= Format('%s %s from %s (%s) via %s (%d hops, %d via fields/globals%s) -- %s',
      [TAINT_MSG_PREFIX, SinkName(ARow), Uniq[0].SrcName, Uniq[0].SrcKind, Names, Hops - 1,
       Uniq[0].Fields, IfThen(Weak, ', weak'), SinkCweText(ACwe, ARule)]);
    if Guarded then
      F.Message:= F.Message + ' (hint: the value is checked with FileExists first, which proves the file exists but does not sanitize the command)'
    else if Own then
      F.Message:= F.Message + ' (hint: the value comes from the user who runs the program, with the same rights)';
    if Length(Uniq) > 1 then
    begin
      F.Message:= F.Message + Format(' (%d %s, %d paths)',
        [Sources.Count, IfThen(Sources.Count = 1, 'source', 'sources'), Length(Uniq)]);
      for H in Uniq do F.Paths:= F.Paths + [Copy(H.Path) + [Sink]];
    end;
    Result:= [F];
  finally
    Sources.Free;
    Seen.Free;
  end;
end;

function TTaintWalker.Run(const AScopeFileIds: TArray<Int64>): TArray<TLintFinding>;
var
  Fid     : Int64;
  Path    : string;
  S       : TSymbol;
  Rows    : TArray<TDataFlowRow>;
  R2      : TDataFlowRow;
  Group   : TArray<TDataFlowRow>;
  Done    : TDictionary<string, Boolean>;
  SiteKey : string;
  SinksOf : TDictionary<string, TArray<Integer>>; { lowercased entry name -> numbers in FCfg.Sinks }
  Entries : TArray<Integer>;
  EntryNo : Integer;
  Rules   : TArray<string>;
  WeakSink: TArray<Boolean>;
  NoShell : TArray<Boolean>;
  Cwes    : TArray<string>;
  Weak    : Boolean;
  I, K    : Integer;
  Sum     : TSummary;
  Routines: Integer;
  Sites   : TList<TSinkSite>;
  SiteIdx : TDictionary<string, Integer>;
  Site    : TSinkSite;
  FileSyms: TArray<TSymbol>;
begin
  Result  := nil;
  Routines:= 0;
  Sites  := TList<TSinkSite>.Create;
  SiteIdx:= TDictionary<string, Integer>.Create;
  Done:= TDictionary<string, Boolean>.Create;
  SinksOf:= TDictionary<string, TArray<Integer>>.Create;
  try
    { 2.0 LINTSPEED: the catalogue by entry name. SinkShapeMatches asks for the name first, so an entry of
      another name can never match: the whole catalogue was compared with (and copied for) every row. The
      numbers keep catalogue order. }
    for EntryNo:= 0 to High(FCfg.Sinks) do
    begin
      var EntryName: string:= LowerCase(FCfg.Sinks[EntryNo].Name);
      if not SinksOf.TryGetValue(EntryName, Entries) then Entries:= nil;
      SinksOf.AddOrSetValue(EntryName, Entries + [EntryNo]);
    end;
    { 2.2 CRYPTOSINK: the value rows are read only when a taint-weak-crypto entry is catalogued }
    var HasValueSinks: Boolean:= False;
    for var Snk: TTaintSinkEntry in FCfg.Sinks do
      if SameText(Snk.Rule, TAINT_RULE_CRYPTO) then HasValueSinks:= True;
    for Fid in AScopeFileIds do
    begin
      Path:= PathOf(STORE_PROJECT, Fid);
      if Path = '' then Continue;
      FileSyms:= FStores[STORE_PROJECT].FindSymbolsByFile(Path);
      PrefetchFileRows(Fid, FileSyms);
      for S in FileSyms do
      begin
        if not IsRoutine(S) or (S.ImplStartLine <= 0) then Continue;
        FSyms.AddOrSetValue(S.Id * 2 + STORE_PROJECT, S);
        Inc(Routines);
        Rows:= RowsOf(STORE_PROJECT, S.Id, '');
        { 2.2 CRYPTOSINK: a taint-weak-crypto sink also sees the VALUE rows (a flag, a depth); every other rule
          keeps the plain rows only (GroupPlain below) }
        var AllRows: TArray<TDataFlowRow>:= Rows;
        if HasValueSinks then
        begin
          FValuesCarry:= True;
          try
            AllRows:= RowsOfUncached(STORE_PROJECT, S.Id, '');
          finally
            FValuesCarry:= False;
          end;
        end;
        for var RowNo: Integer:= 0 to High(AllRows) do
        begin
          var Row: PDataFlowRow:= @AllRows[RowNo]; { 2.0 LINTSPEED: no copy of the row per step }
          { every other kind can never become a sink row (SinkRow only turns a 'dsfield' into a 'write') }
          { 2.2 CRYPTOSINK: an out parameter or the Result of a handler is a sink of the 'outparam' / 'result' kinds }
          if (Row.DstKind <> DF_DST_ARG) and (Row.DstKind <> DF_DST_WRITE) and (Row.DstKind <> DF_DST_DSFIELD)
             and (Row.DstKind <> DF_DST_OUTPARAM) and (Row.DstKind <> DF_DST_RESULT) then Continue;
          var Dst: TDataFlowRow:= SinkRow(Row^);
          if Dst.DstKind = DF_DST_DSFIELD then Continue;
          { no catalogue entry of that name: no sink, and no site key to build }
          if not SinksOf.TryGetValue(LowerCase(SinkName(Dst)), Entries) then Continue;
          SiteKey:= Format('%d|%d|%d|%s|%d', [Row.FileId, Row.DstLine, Row.DstCol, Row.DstKind, Row.DstIndex]);
          if Done.ContainsKey(SiteKey) then Continue;
          Done.Add(SiteKey, True);
          Group:= nil;
          var GroupPlain: TArray<TDataFlowRow>:= nil;
          for R2 in AllRows do
            if (R2.DstKind = Row.DstKind) and (R2.DstLine = Row.DstLine) and (R2.DstCol = Row.DstCol)
               and (R2.DstIndex = Row.DstIndex) then
            begin
              Group:= Group + [R2];
              if R2.ValClass = '' then GroupPlain:= GroupPlain + [R2];
            end;
          { the rules this site is a sink of (a certain entry wins over a weak one) }
          Rules:= nil;
          WeakSink:= nil;
          NoShell:= nil;
          var Braces: TArray<Boolean>:= nil;
          var RemoteOnly: TArray<Boolean>:= nil;
          Cwes:= nil;
          for EntryNo in Entries do
          begin
            var Entry: PTaintSinkEntry:= @FCfg.Sinks[EntryNo];
            { a site of value rows only is a sink of taint-weak-crypto alone }
            if (GroupPlain = nil) and not SameText(Entry.Rule, TAINT_RULE_CRYPTO) then Continue;
            if SinkMatches(Entry^, S, Dst, Weak) and not (Weak and SameText(Entry.Rule, TAINT_RULE_CRED)) then
            begin
              K:= -1;
              for I:= 0 to High(Rules) do
                if SameText(Rules[I], Entry.Rule) then K:= I;
              if K < 0 then
              begin
                Rules:= Rules + [Entry.Rule];
                WeakSink:= WeakSink + [Weak];
                Cwes:= Cwes + [Entry.Cwe];
                NoShell:= NoShell + [Entry.NoShell];
                Braces:= Braces + [Entry.Braces];
                RemoteOnly:= RemoteOnly + [Entry.RemoteOnly];
              end
              else
              begin
                if not Weak then WeakSink[K]:= False;
                NoShell[K]:= NoShell[K] and Entry.NoShell;
                Braces[K]:= Braces[K] or Entry.Braces;
                RemoteOnly[K]:= RemoteOnly[K] and Entry.RemoteOnly;
              end;
            end;
          end;
          if Rules = nil then Continue;
          for I:= 0 to High(Rules) do
          begin
            Inc(FStats.Sinks);
            FCat:= RuleCategory(Rules[I]);
            FValuesCarry:= SameText(FCat, TAINT_CAT_CRYPTO);
            { 2.3 TAINT23: a no-shell sink (CreateProcess) whose own call text starts no shell }
            FArgvSink:= SameText(FCat, TAINT_CAT_CMD) and NoShell[I]
              and not FShellRx.IsMatch(CallArgText(STORE_PROJECT, Dst.FileId, Dst.DstLine, Dst.DstCol));
            FBraceSink:= Braces[I];
            FRemoteSink:= RemoteOnly[I];
            try
              { 2.5 TAINTGUARD26: a value a whitelist guard checked before the sink is no SQL text an attacker shapes }
              var SinkRows: TArray<TDataFlowRow>:= if FValuesCarry then Group else GroupPlain;
              if SameText(FCat, TAINT_CAT_SQL) then SinkRows:= GuardFiltered(STORE_PROJECT, S, Row.FileId, Row.DstLine, Row.DstCol, SinkRows);
              Sum:= EvalSink(S, SinkRows);
            finally
              FValuesCarry:= False;
              FArgvSink:= False;
              FBraceSink:= False;
              FRemoteSink:= False;
            end;
            Inc(FStats.Hits, Length(Sum.Hits));
            { TAINTDEDUP: every argument row of one call merges into ONE site per rule }
            SiteKey:= Format('%d|%d|%d|%s', [Row.FileId, Row.DstLine, Row.DstCol, LowerCase(Rules[I])]);
            if SiteIdx.TryGetValue(SiteKey, K) then
            begin
              Site:= Sites[K];
              Site.Hits    := Site.Hits + Sum.Hits;
              Site.WeakSink:= Site.WeakSink and WeakSink[I];
              Sites[K]:= Site;
            end
            else
            begin
              Site:= Default(TSinkSite);
              Site.X       := S;
              Site.Row     := Dst;
              Site.Rule    := Rules[I];
              Site.Cwe     := Cwes[I];
              Site.WeakSink:= WeakSink[I];
              Site.Hits    := Sum.Hits;
              SiteIdx.Add(SiteKey, Sites.Count);
              Sites.Add(Site);
            end;
          end;
        end;
      end;
    end;
    for Site in Sites do
      if not SameText(Site.Rule, TAINT_RULE_CRED) then
        Result:= Result + Findings(Site.X, Site.Row, Site.Rule, Site.Cwe, Site.WeakSink, Site.Hits);
    Result:= Result + CredFindings(Sites);
  finally
    Sites.Free;
    SiteIdx.Free;
    Done.Free;
    SinksOf.Free;
  end;
  if FCapHit then Inc(FStats.PartialKeys);
  { an existing but EMPTY data_flows over a real scope: indexed before 1.26.0 }
  FStats.StaleIndex:= (FStats.RowsRead = 0) and (Routines > 0) and (Length(AScopeFileIds) > 1);
end;

end.
