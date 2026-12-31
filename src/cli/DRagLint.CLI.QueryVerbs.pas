unit DRagLint.CLI.QueryVerbs;

/// <summary>The verbs that answer from an index: query with its forms, usages, resolve-uses, typeat.</summary>
/// <remarks>Cut out of DRagLint.CLI.pas in 2.7 without a change of the code. A unit of this group uses only the ones before it: Support, QueryVerbs, IndexRun, LintRun, UsesVerbs, DocVerbs, OtherVerbs.</remarks>

interface

uses
  DRagLint.CLI.Common;

/// <summary>XERJ item 3: the text-row suffix for a caller that is not an exact bind.</summary>
/// <param name="AResolution">A RESOLUTION_* value or ''.</param>
/// <returns>`  [name-only]` | `  [ambiguous]` | `  [external]`; '' for exact or unknown.</returns>
function ResolutionSuffix(const AResolution: string): string;

/// <summary>The text tag of a row whose call edge was bound from a DelphiLSP fact.</summary>
/// <param name="AResolvedBy">How the edge was bound.</param>
/// <returns>'' for an edge of the engine.</returns>
function LspSuffix(const AResolvedBy: string): string;

/// <summary>Runs the verb `resolve-uses`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoResolveUses(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `query`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoQuery(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `usages`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoUsages(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `type-at`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoTypeAt(const AArgs: TArgs): Integer;

implementation

uses
  DRagLint.Core.Model  // dl:unit DRagLint.Core.Model accepted -- caller_mode_built_in, caller_mode_event, external_kind_indirect, external_kind_intrinsic, lsp_edge_tag, ref_access_readwrite, ref_access_var, resolution_exact, resolved_by_lsp belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.CLI.VerbHint
  , DRagLint.Core.JsonFile { JsonDocText }
  , Winapi.Windows
  , DRagLint.Core.Encoding { EnsureUtf8Bytes -- ApplyLineMarkers reads a file the way the rules did }
  , DRagLint.Query.Regions { 1.56 IDX-U: outline region rows }
  , DRagLint.Query.ConceptRepo { 1.56 FRAME-1: query --concept over the field-repository copy (lane CON-Q) }
  , DRagLint.Query.CopyShadow { 1.67 COND-READ: merging readers drop library rows of a file a project index holds as a conditional copy }
  , DRagLint.Query.PlaceRows { v156 TS-N: place on query --name / --text and find-unit rows, repository rows, --place, notes }
  , DRagLint.Query.NamedInStrings
  , DRagLint.Query.DfmRefs { v167 DATAMOD-1 G1: usages counts the .dfm properties that name a component }  // dl:unit DRagLint.Query.DfmRefs accepted -- dfm_event_kind belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Core.OutputEncoding { --output-encoding / "outputEncoding": stdout + stderr bytes (2026-10-26) }
  , System.SysUtils
  , System.Classes
  , System.IOUtils
  , DRagLint.CLI.UnitContext { usages --in with no --db: which project does this file belong to }
  , System.JSON
  , System.StrUtils
  , System.DateUtils
  , System.Generics.Collections
  , System.Generics.Defaults { Task 5: TComparer<string>.Construct for the lint-all skip-report sort }
  , System.SyncObjs { TEvent -- the resolve-stage heartbeat's interruptible wait }
  , System.Math
  , Data.DB
  , FireDAC.Comp.Client
  , TreeSitter
  , DRagLint.Core.DeclText { v(A2): TDeclTextReader -- `query find --decl-contains` }
  { DRagLint.Core.Model moved to the INTERFACE uses (for DRAGLINT_VERSION); it
    must not be listed twice. }
  , DRagLint.Core.Interfaces
  , DRagLint.Storage.SQLite
  , DRagLint.Storage.FileMembership { DbContainsFile: membership probe for resolve-dbs --in; ConnectReadOnly: the raw reader open }
  , DRagLint.Core.UsageLog { RecordUsage + BuildGainReport behind `gain` }  // dl:unit DRagLint.Core.UsageLog accepted -- usage_bytes_per_token belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Project.Resolver
  , Vcl.Graphics // v0.95 Task 1: clBlack/clRed for DoContrastSelfTest
  , DRagLint.Resolver.TypeAt
  , DRagLint.Query.UsageScope { 1.52 FUSCOPE: usages --scope }  // dl:unit DRagLint.Query.UsageScope accepted -- usage_note_bare_name, usage_scope_default, usage_scope_names belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Index.Manifest
  , DRagLint.Index.DbSelect
  , DRagLint.Report.Deps
  , DRagLint.Query.Callers { v(hover bundle): shared with the LSP -- find-callers renders from it }
  , DRagLint.CLI.ConsumerDbs { ResolveConsumerDbs + platform detection + project index auto-create (v1511 SPLIT) }
  , DRagLint.CLI.Export { export / top / import-log / query hints verbs (v1511 SPLIT) }
  , DRagLint.CLI.Wiring { wiring / implementors / impact / surface verbs (v1511 SPLIT) }
  , DRagLint.CLI.GroupQuery { find-callers --group }
  , DRagLint.CLI.ScmFind { --scm / --pattern }
  , DRagLint.CLI.Support;
function ResolveFrameworkContextDb(const AArgs: TArgs; const APathsToScan: TArray<string>): string; forward;

function ResolutionSuffix(const AResolution: string): string;
begin
  Result:= if (AResolution = '') or (AResolution = RESOLUTION_EXACT) then '' else '  [' + AResolution + ']';
end; // function

{ 2.2 LSPS7P: the text tag of a row whose call edge was bound from a DelphiLSP fact; '' for a DL edge. }
function LspSuffix(const AResolvedBy: string): string;
begin
  Result:= if AResolvedBy = RESOLVED_BY_LSP then LSP_EDGE_TAG else '';
end; // function

{ 2.6 ADDREDGE26: the text tag of a site that takes the routine's address, as find-callees prints it; '' for a call. }
function EdgeKindSuffix(const AEdgeKind: string): string;
begin
  Result:= if AEdgeKind = '' then '' else '  [' + AEdgeKind + ']';
end; // function

/// <summary>Appends one JSON object per reference to AJArr: id, kind,
///  name_text, file_path, start/end line and column, plus `context` when the
///  row carries source lines (--context N) and `resolution` (LAST key) when known.</summary>
/// <param name="AStore">The store that owns ARefs -- file ids are per store.</param>
/// <param name="ARefs">The rows to render.</param>
/// <param name="AJArr">The ONE array the whole answer goes into.</param>
/// <remarks>Appending rather than printing is the point. The old printer wrote a
///  complete array per database, so `find-callers --json` over two --db emitted
///  two arrays back to back -- not a JSON document -- and printed NOTHING at all
///  when no database had a hit.</remarks>
procedure AppendReferencesJson(const AStore: ISymbolStore; const ARefs: TArray<TReference>; AJArr: TJSONArray);
var
  JObj: TJSONObject;
  R   : TReference ;
begin
  for R in ARefs do
  begin
    JObj:= TJSONObject.Create;
    JObj.AddPair('id', TJSONNumber.Create(R.Id));
    JObj.AddPair('kind'     , R.Kind    );
    JObj.AddPair('name_text', R.NameText);
    JObj.AddPair('file_path', AStore.GetFilePath(R.FileId));
    JObj.AddPair('start_line', TJSONNumber.Create(R.StartLine));
    JObj.AddPair('start_col' , TJSONNumber.Create(R.StartCol ));
    JObj.AddPair('end_line'  , TJSONNumber.Create(R.EndLine  ));
    JObj.AddPair('end_col'   , TJSONNumber.Create(R.EndCol   ));
    if R.ContextText <> '' then JObj.AddPair('context', R.ContextText);
    { D08 / D10 (owner ruling 2026-11-08): an event firing or a built-in, not a routine call. }
    if R.ExternalKind = EXTERNAL_KIND_INDIRECT then JObj.AddPair('mode', CALLER_MODE_EVENT)
    else if R.ExternalKind = EXTERNAL_KIND_INTRINSIC then JObj.AddPair('mode', CALLER_MODE_BUILT_IN);
    if R.EdgeKind <> '' then JObj.AddPair('edge', R.EdgeKind); { 2.6 ADDREDGE26: address sites only }
    if R.ResolvedBy <> '' then JObj.AddPair('resolved_by', R.ResolvedBy); { 2.2 LSPS7P: lsp rows only }
    if R.Resolution <> '' then JObj.AddPair('resolution', R.Resolution); { XERJ item 3: LAST key }
    AJArr.AddElement(JObj);
  end;
end; // procedure

{ One symbol as its --json object; the caller owns it. AFile and APlace are left out when empty. }
function SymbolToJson(const ASym: TSymbol; AFuzzy: Boolean; const AMatchKind, AFile, APlace: string): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('id', TJSONNumber.Create(ASym.Id));
  { 'exact' | 'fuzzy' -- see the AFuzzy param. A consumer that wants only
    real hits must reject 'fuzzy'; the row is a SUGGESTION, and the name
    it carries is NOT the name that was asked for. }
  { AMatchKind exists because `exact` is a CLAIM ABOUT THE NAME, not a
    statement that the lookup succeeded: it tells a consumer "this symbol
    IS what you asked for". A --name-like row is neither exact nor fuzzy
    -- `qlitesymbol` matched TSQLiteSymbolStore as a SUBSTRING, and
    labelling that `exact` asserts something false in precisely the way
    this field was added to prevent. Callers with a third kind of match
    pass its name; every existing caller is unchanged. }
  if AMatchKind <> '' then Result.AddPair('match_kind', AMatchKind)
  else Result.AddPair('match_kind', (if AFuzzy then 'fuzzy' else 'exact'));
  Result.AddPair('kind', ASym.Kind.ToText);
  Result.AddPair('name'          , ASym.Name         );
  Result.AddPair('qualified_name', ASym.QualifiedName);
  Result.AddPair('signature'     , ASym.Signature    );
  Result.AddPair('modifiers'     , ASym.Modifiers    );
  Result.AddPair('section'       , ASym.Section      );
  { v22: emitted UNCONDITIONALLY, unlike heritage just below, and that is
    the point rather than an inconsistency. An omitted-when-empty field
    cannot express "this routine has no directives" -- it is
    indistinguishable from an engine that does not know the column at all,
    so the negative control could not be written. '' means none; the field
    being absent means the engine predates v22. }
  Result.AddPair('directives'    , ASym.Directives   );
  Result.AddPair('vis_explicit'  , TJSONBool.Create(ASym.VisExplicit));
  { v23 (spec G1/G8): the generic parameter list as written ('T: class',
    'K, V'); '' for a non-generic symbol. `name` stays BARE -- the
    display form is name<generic_params>, see TSymbol.DisplayName. }
  Result.AddPair('generic_params', ASym.GenericParams);
  { v22: is_virtual was never in this JSON. It is added here because a
    guard asserting the v12 bit is UNCHANGED by the directives work had no
    way to observe it -- and an assertion whose subject is absent from the
    output reads an absent field as False and passes for the wrong reason.
    Measured exactly that way while writing run_directives_in_index.ps1. }
  Result.AddPair('is_virtual'    , TJSONBool.Create(ASym.IsVirtual));
  { 1.40 (CLASSCTOR-KIND): declared with `class`. Always present, so a
    consumer can tell False from an engine that predates the column. }
  Result.AddPair('is_class_method', TJSONBool.Create(ASym.IsClassMethod));
  { v11 (M1): class/interface ancestor list; omitted when empty. }
  if ASym.Heritage <> '' then Result.AddPair('heritage', ASym.Heritage);
  { interface-section symbols (and members of interface-section types) are
    callable from another unit; implementation-only ones are not. }
  Result.AddPair('usable_from_other_units', TJSONBool.Create(ASym.Section <> 'implementation'));
  Result.AddPair('file_id', TJSONNumber.Create(ASym.FileId));
  { v8: resolved absolute path (the index has it in files.path; the JSON
    used to drop it, leaving only the internal file_id). Per-symbol so a
    multi-db query reports each symbol's own store path. }
  if AFile <> '' then Result.AddPair('file', AFile);
  Result.AddPair('start_line', TJSONNumber.Create(ASym.StartLine));
  Result.AddPair('start_col' , TJSONNumber.Create(ASym.StartCol ));
  Result.AddPair('end_line'  , TJSONNumber.Create(ASym.EndLine  ));
  Result.AddPair('end_col'   , TJSONNumber.Create(ASym.EndCol   ));
  { v9: the routine's implementation BODY span (header..final 'end');
    0 when the symbol has no body. start_line/end_line stay the decl. }
  Result.AddPair('impl_start_line', TJSONNumber.Create(ASym.ImplStartLine));
  Result.AddPair('impl_end_line'  , TJSONNumber.Create(ASym.ImplEndLine  ));
  { C2.5: the line of the forward declaration this row was folded from
    (`TFoo = class;` earlier in the same unit). OMITTED when there is none,
    like heritage: the field's presence IS the statement "a stub was folded". }
  if ASym.ForwardLine > 0 then Result.AddPair('forward_line', TJSONNumber.Create(ASym.ForwardLine));
  if APlace <> '' then Result.AddPair('place', APlace); { v156 TS-N: where the entity lives }
end;

{ The --json array of PrintSymbols, row by row (JsonRowsSource): the array of a whole library index does not fit one
  string. The repository rows go in front of symbol ARepoAt, at the end when it is past the last one; -1 = none. }
function SymbolsJsonSource(const ASymbols: TArray<TSymbol>; const AFilePaths: TArray<string>; AFuzzy: Boolean;
  const AMatchKind: string; const APlaces: TArray<string>; const ARepoRows: TArray<TRepoNameRow>; ARepoAt: Integer): TTextSource;
var
  Symbols: TArray<TSymbol>;
  Files, Places: TArray<string>;
  RepoRows: TArray<TRepoNameRow>;
  MatchKind: string;
  RepoFrom, RepoCount: Integer;
  Envelope: TJSONArray;
begin
  Symbols:= ASymbols;
  Files:= AFilePaths;
  Places:= APlaces;
  RepoRows:= ARepoRows;
  MatchKind:= AMatchKind;
  RepoCount:= if ARepoAt < 0 then 0 else Integer(Length(RepoRows));
  RepoFrom:= Min(ARepoAt, Integer(Length(Symbols)));
  Envelope:= TJSONArray.Create;
  try
    Result:= JsonRowsSource(Envelope, Envelope, 1, Integer(Length(Symbols)) + RepoCount,
      function(ARow: Integer): TJSONValue
      var
        i: Integer;
      begin
        { v156 TS-N: the repository rows sit between project and library rows }
        if (RepoCount > 0) and (ARow >= RepoFrom) and (ARow < RepoFrom + RepoCount) then Exit(RepoNameRowJson(RepoRows[ARow - RepoFrom]));
        i:= if (RepoCount > 0) and (ARow >= RepoFrom) then ARow - RepoCount else ARow;
        Result:= SymbolToJson(Symbols[i], AFuzzy, MatchKind, (if i <= High(Files) then Files[i] else ''),
          (if i <= High(Places) then Places[i] else ''));
      end);
  finally
    Envelope.Free;
  end;
end;

/// <param name="AFuzzy">True when these rows came from the FUZZY FALLBACK (the
///  trigram + Levenshtein path taken only after an exact lookup returned zero
///  rows), not from an exact match. Emits <c>"match_kind"</c> in the JSON.</param>
/// <remarks>WHY match_kind EXISTS (INBOX 2.10, second half). The TEXT output has
///  always prefixed a fuzzy result set with '(no exact match for "X" - closest
///  matches:)', but that banner is printed ONLY when --json is absent -- so a
///  JSON consumer received a near-miss in exactly the same shape as a hit, with
///  nothing marking it a guess. That is the shape the conversion team's editor
///  reads, and it is how 'ANotifyEvent' came back looking like a successful
///  lookup of a symbol that does not exist: TNotifyEvent is 13 chars, so
///  FuzzyMaxDistanceFor allows 3, and the two differ by 1.
///  <para>Emitted on EVERY row, including exact ones, rather than only on fuzzy
///  rows: a field that appears only in the bad case is one a consumer can forget
///  to check, and its absence would be ambiguous between "exact" and "written by
///  an older engine". Additive -- existing consumers ignore it.</para></remarks>
procedure PrintSymbols(const ASymbols: TArray<TSymbol>; AsJson: Boolean; const AFilePaths: TArray<string> = nil;
  AFuzzy: Boolean = False; const AMatchKind: string = ''; const APlaces: TArray<string> = nil;
  const ARepoRows: TArray<TRepoNameRow> = nil; ARepoAt: Integer = -1);
var
  Sym : TSymbol    ;
  Line: string     ;
  i   : Integer    ;
begin
  if AsJson then
  begin
    WriteStdoutDocument(WithLineEnd(SymbolsJsonSource(ASymbols, AFilePaths, AFuzzy, AMatchKind, APlaces, ARepoRows, ARepoAt))); // after every stderr byte (T2i R18)
  end // if
  else
  begin
    Writeln(Format('%-12s %-30s %s', ['kind', 'name', 'qualified_name']));
    Writeln(StringOfChar('-', 75));
    for i:= 0 to High(ASymbols) do
    begin
      Sym:= ASymbols[i];
      Line:= Format('%-12s %-30s %s', [Sym.Kind.ToText, Sym.DisplayName, Sym.QualifiedName]);
      if Sym.Signature <> '' then { gap #1/#2: show sig, distinguish overloads }
      begin
        { v0.42: Signature now carries the full param list (+ return type).
          A function's sig already begins with ': ' (e.g. ': Boolean'), so
          only inject the separator when it doesn't start with '(' or ':'. }
        Line:= if (Sym.Signature[1] = '(') or (Sym.Signature[1] = ':') then Line + ' ' + Sym.Signature else Line + ' : ' + Sym.Signature;
      end;
      { WHERE it is, as (path:line) -- the text form used to name the symbol and
        never its file, so every answer needed a second search to open it. Placed
        BEFORE the [impl-only] / forward-at suffixes, which consumers match at the
        end of the row. }
      if (i <= High(AFilePaths)) and (AFilePaths[i] <> '') then
        Line:= Line + Format('  (%s:%d)', [AFilePaths[i], Sym.StartLine]);
      Line:= Line + ImplAndClassTags(Sym); { 1.40: before the end-of-row suffixes, see above }
      if Sym.Section = 'implementation' then { gap #3: not usable from other units }
        Line:= Line + '  [impl-only]';
      if Sym.ForwardLine > 0 then { C2.5: the stub was folded into this row }
        Line:= Line + Format('  forward at line %d', [Sym.ForwardLine]);
      if (i <= High(APlaces)) and (APlaces[i] <> '') then Line:= Line + ' place=' + APlaces[i]; { v156 TS-N: appended, so a reader anchored at the line start keeps working }
      if i = ARepoAt then PrintRepoRowsText(ARepoRows);
      Writeln(Line);
    end;
    if ARepoAt >= Length(ASymbols) then PrintRepoRowsText(ARepoRows);
    Writeln(Format('%d match(es)', [Length(ASymbols) + Length(ARepoRows)]));
  end; // else
end; // procedure

{ DropRefsThatCannotBeCallers and CollapseRefsAtSameSite MOVED to
  DRagLint.Query.Callers (2026-10-15, Gitea #31) so the MCP find_callers tool
  filters name matches exactly as `query find-callers` does. }

/// <summary>The stderr hint `query find-callers` prints beside "0 caller(s)".</summary>
/// <param name="pName">The --name the user passed.</param>
/// <param name="pResolved">True for the --resolved form, False for the plain name-based form.</param>
/// <returns>One "hint: ..." line. A DOTTED name in the plain form is told to use the bare member name
/// (refs.name_text holds no qualifier, so TFoo.Bar can never match) -- the old text sent it to
/// `usages --name TFoo.Bar`, which was no better. Any other plain zero also names --resolved, which
/// reaches a property's getter/setter that the name-based form cannot (FC-GETTER-DEFAULT: the default
/// stays name-based, only the hint changed).</returns>
/// <param name="pKnown">False when no symbol of the index(es) matches pName (GH #30, 1.66): the answer is then
/// "no symbol", not "nobody calls it", and the usages --rw hint, which cannot help a name that does not exist,
/// is left out.</param>
/// <remarks>Pure; stderr only, so JSON documents on stdout are untouched. Pinned by DLTester DLT.T4bs2.Qcli142Guard and
/// run_v166_GH30.ps1.</remarks>
function ZeroCallersHint(const pName: string; pResolved, pKnown: Boolean): string;
const
  BASE_HINT = 'hint: find-callers reports calls only; field/property reads are not callers. Try: drag-lint usages --rw --name ';
begin
  var DotAt: Integer:= LastDelimiter('.', pName);
  if not pKnown then
    Exit(Format('find-callers: no symbol %s in this database, so this is not "nobody calls it" (misspelt, or renamed '
      + 'since the last index?). Check the name: drag-lint query --name %s', [pName, Copy(pName, DotAt + 1, MaxInt)]));
  if pResolved then Exit(BASE_HINT + pName);
  Result:= if DotAt > 0 then
    Format('hint: the plain form matches the BARE member name (references carry no qualifier), so "%s" cannot match. '
      + 'Try: drag-lint query find-callers --name %s   or   --resolved --name %s', [pName, Copy(pName, DotAt + 1, MaxInt), pName])
  else
    BASE_HINT + pName + '. A property getter/setter is reached through its property: try find-callers --resolved --name ' + pName;
end; // function

{ 1.71 IDORDER: ASyms by file path, then position. FindSymbolsByKind answers in row-id order, which is the order the
  files were stored in; the sort is here and not in its SQL because the purity stage reads every parameter of a library
  through the same statement and needs no order. }
function InPathOrder(const AStore: ISymbolStore; const ASyms: TArray<TSymbol>): TArray<TSymbol>;
begin
  Result:= ASyms;
  var Paths: TDictionary<Int64, string>:= TDictionary<Int64, string>.Create;
  try
    for var S: TSymbol in ASyms do
      if not Paths.ContainsKey(S.FileId) then Paths.Add(S.FileId, AStore.GetFilePath(S.FileId));
    TArray.Sort<TSymbol>(Result, TComparer<TSymbol>.Construct(
      function(const L, R: TSymbol): Integer
      begin
        Result:= if L.FileId = R.FileId then 0 else CompareText(Paths[L.FileId], Paths[R.FileId]);
        if Result = 0 then Result:= CompareValue(L.StartLine, R.StartLine);
        if Result = 0 then Result:= CompareValue(L.StartCol, R.StartCol);
        if Result = 0 then Result:= CompareValue(L.Id, R.Id);
      end));
  finally
    Paths.Free;
  end;
end;

{ v(A2): the --decl-contains arm of `query find`.

  Answers "which declarations SAY this?" for the clauses the extractor does not
  model. `query --text` cannot: it indexes .pas STRING LITERALS plus .dfm/.sql
  text, so `query --text "stored IsFontStored"` returns 0 matches on a phrase
  that is present verbatim in Vcl.Controls.pas. Both a review agent and the
  engine work hit that on the same day and both fell back to grepping the RTL,
  which is exactly the outcome the "index is a product" rule exists to prevent.

  Reads the declaring line via the SHARED TDeclTextReader, the same one
  BuildPropTree uses -- one declaration of that reader, not two.

  Matching is case-insensitive SUBSTRING on the declaration text, because that
  is what the question is ("does this declaration mention `stored`?"). It is
  deliberately not whole-word: `stored IsFontStored` is itself two tokens and a
  user narrowing by hand wants the literal phrase.

  A capped candidate scan reports the cap when it bites. Truncating silently
  would let a caller read "3 matches" as the complete answer, which is the same
  defect class as an unknown --doc-tag returning 0 rows. }
function QueryFindByDecl(const AArgs: TArgs; const AStore: ISymbolStore): Integer;
const
  { SIZED BY MEASUREMENT, and the first two values were both wrong.

    The cost is per FILE, not per symbol -- TDeclTextReader caches each file's
    lines -- so a row cap prices the wrong resource. Measured on
    library-Win32.sqlite (9,593 files), `--decl-contains "stored IsFontStored"
    --kind property`:

      cap     20,000  ->   3 matches, INCOMPLETE
      cap    250,000  ->  95 matches, INCOMPLETE, 31.7 s
      cap  2,000,000  ->  97 matches, COMPLETE   , 18.9 s   (298,982 candidates)

    The library holds 298,982 properties, so this value is effectively uncapped
    for the largest index that exists here, and the whole answer arrives in
    under 20 s. At 20,000 the verb answered "3" to the very question it was
    built for -- enumerating every `stored IsXStored` pair a rule book might
    touch -- which is worse than refusing, because 3 looks like an answer.

    The cap is kept, and the INCOMPLETE note with it, because a cap that never
    fires is still the difference between a truncated answer and a silent one. }
  DECL_SCAN_CAP = 2_000_000;
var
  Cands  : TArray<TSymbol>;
  Reader : TDeclTextReader;
  S      : TSymbol        ;
  Needle : string         ;
  DeclTxt: string         ;
  Path   : string         ;
  Hits   : Integer        ;
  Scanned: Integer        ;
begin
  Needle := LowerCase(AArgs.DeclContains);
  Hits   := 0;
  Scanned:= 0;

  { Candidate selection follows the narrowing the user gave, most specific
    first. --name is exact, not fuzzy: this verb is an audit tool, and a fuzzy
    candidate set would make a zero-result mean two different things. }
  if AArgs.Name <> '' then Cands:= AStore.FindSymbolsByExactName(AArgs.Name)
  else if AArgs.UnitName <> '' then
    { A qualified name begins with its unit, so a prefix scan IS the unit's
      symbol set -- no new store query for a narrowing that already has one. }
    Cands:= AStore.FindSymbolsByPrefix(AArgs.UnitName + '.', DECL_SCAN_CAP)
  else Cands:= InPathOrder(AStore, AStore.FindSymbolsByKind(AArgs.Kind, AArgs.PublicOnly, DECL_SCAN_CAP));

  Reader:= TDeclTextReader.Create(AStore);
  try
    for S in Cands do
    begin
      // --kind narrows the OTHER two paths as well, so `--name Color --kind
      // property` means what it looks like rather than silently ignoring one.
      if (AArgs.Kind <> '') and (not SameText(S.Kind.ToText, AArgs.Kind)) then Continue;
      Inc(Scanned);
      DeclTxt:= Reader.TextOf(S);
      if DeclTxt = '' then Continue; // unreadable file: UNKNOWN, never "no match"
      if Pos(Needle, LowerCase(DeclTxt)) = 0 then Continue;

      Inc(Hits);
      Path:= AStore.GetFilePath(S.FileId);
      Writeln(System.SysUtils.Format('%s  [%s]  %s:%d', [S.QualifiedName, S.Kind.ToText, Path, S.StartLine]));
      // The declaration itself is the EVIDENCE. Printing only a location sends
      // the reader back to the file, which is the grep round-trip this verb
      // exists to remove.
      Writeln('    ' + DeclTxt);
    end;
  finally
    Reader.Free;
  end;

  Writeln(System.SysUtils.Format('%d match(es) in %d candidate(s).', [Hits, Scanned]));
  if Length(Cands) >= DECL_SCAN_CAP then
    Writeln(System.SysUtils.Format(
      'NOTE: candidate scan hit its cap of %d -- this answer is INCOMPLETE. Narrow further with --kind/--name/--unit.',
      [DECL_SCAN_CAP]));

  Result:= if Hits = 0 then 1 else 0;
end;

/// <summary>The --kind / --name narrowing of `query find` on its doc paths (v240 CLIBUGS24-E).</summary>
/// <param name="ASyms">The rows the store query returned.</param>
/// <param name="AKind">--kind K ('' = any kind); compared with the kind text, case-insensitively.</param>
/// <param name="AName">--name N ('' = any name); an EXACT, case-insensitive match on the symbol's simple name, as on the --decl-contains path.</param>
/// <returns>The rows that satisfy every non-empty filter, in their original order.</returns>
/// <remarks>--doc-tag and --doc-contains take no kind or name in the store, so the flags were parsed and ignored there
/// and the answer was every symbol carrying the tag. Applying the filter to the rows is idempotent for --no-docs, whose
/// store query already takes the kind.</remarks>
function KeepKindAndName(const ASyms: TArray<TSymbol>; const AKind, AName: string): TArray<TSymbol>;
begin
  Result:= nil;
  for var Sym: TSymbol in ASyms do
  begin
    if (AKind <> '') and (not SameText(Sym.Kind.ToText, AKind)) then Continue;
    if (AName <> '') and (not SameText(Sym.Name, AName)) then Continue;
    Result:= Result + [Sym];
  end;
end;
// v0.16: query find --doc-tag X | --doc-contains Y | --decl-contains Z | --no-docs [--kind K] [--public]
// Output per result: "<qualified_name>  [<kind>]  <file_path>:<start_line>"
// Exit 0 if any results, 1 if none, 2 on usage error or a missing/stale db.
function DoQueryFind(const AArgs: TArgs): Integer;
var
  Store   : ISymbolStore   ;
  Syms    : TArray<TSymbol>;
  S       : TSymbol        ;
  FilePath: string         ;
begin
  if (AArgs.DocTag = '') and (AArgs.DocContains = '') and (AArgs.DeclContains = '')
     and (not AArgs.NoDocs) then
  begin
    Writeln('Usage: drag-lint query find [--doc-tag X | --doc-contains Y | --decl-contains Z | --no-docs] ' + '[--kind K] [--public] [--db <file.sqlite>]');
    Writeln('  --doc-tag: summary|remarks|returns|param|exception|example|seealso|since|deprecated');
    Writeln('  --decl-contains: matches the DECLARING SOURCE LINE (needs --kind, --name or --unit)');
    Exit(2);
  end;

  { v(A2): --decl-contains needs NARROWING, and refusing is the whole point.

    It answers "which declarations say <phrase>" for the clauses the extractor
    does not model -- `stored IsFontStored`, `default clWindow`, `nodefault`,
    `read FColor write SetColor`. None of that is in the database (the stored
    signature for TCustomEdit.AutoSize is exactly `Boolean`), so the only way to
    answer is to RE-READ each candidate's declaring source line. That is file
    I/O per candidate. Unnarrowed against the platform library index -- 1.5M
    symbols -- it is not a slow query, it is thousands of file reads, and the
    person who typed it did not ask for that.

    So it fails with the narrowing flags NAMED. A query flag that silently does
    something enormous is worse than one that refuses. }
  if (AArgs.DeclContains <> '') and (AArgs.Kind = '') and (AArgs.Name = '')
     and (AArgs.UnitName = '') then
  begin
    Writeln('ERROR: --decl-contains needs narrowing -- pass --kind K, --name N or --unit U.');
    Writeln('  It re-reads the DECLARING SOURCE LINE of every candidate, so an');
    Writeln('  unnarrowed run over a library index is thousands of file reads.');
    Writeln('  e.g. drag-lint query find --decl-contains "stored IsFontStored" --kind property --db <db>');
    Exit(2);
  end;

  { An unknown --doc-tag used to fall through every branch of the store query and
    return 0 rows, which is indistinguishable from "no symbol carries this tag"
    -- the worst shape for a query flag, because the caller concludes a fact
    about the codebase from what is really an unsupported argument. Reject it
    loudly and name the valid set. }
  if AArgs.DocTag <> '' then
  begin
    var TagOk: Boolean:= False;
    for var T in ['summary', 'remarks', 'returns', 'param', 'exception', 'example', 'seealso', 'since', 'deprecated'] do
      if SameText(T, AArgs.DocTag) then
      begin
        TagOk:= True;
        Break;
      end;
    if not TagOk then
    begin
      Writeln('ERROR: unknown --doc-tag "', AArgs.DocTag, '".');
      Writeln('Valid tags: summary, remarks, returns, param, exception, example, seealso, since, deprecated');
      Exit(2);
    end;
  end;

  if NoDbResolved(AArgs.DbPath, 'query-find') then Exit(2);
  if not TFile.Exists(AArgs.DbPath) then
  begin
    Writeln('ERROR: database not found: ', AArgs.DbPath);
    Writeln('Run "drag-lint index <path>" first.');
    Exit (2 );
  end;

  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if not RoOk then Exit(2); // stale schema: 2 like every bad --db -- 1 is reserved for an EMPTY answer

  if AArgs.DeclContains <> '' then Exit(QueryFindByDecl(AArgs, Store));

  if AArgs.NoDocs then Syms:= Store.FindUndocumented(AArgs.Kind, AArgs.PublicOnly)
  else if AArgs.DocTag <> '' then Syms:= Store.FindByDocTag(AArgs.DocTag)
  else Syms:= Store.FindByDocContains(AArgs.DocContains);

  { v240 CLIBUGS24-A: --unit U keeps only the symbols of unit U (a qualified name begins with its unit, as on the
    --decl-contains path above). The three store queries take no unit, so the filter is applied to their rows;
    without it the flag was parsed and ignored and the answer was every symbol of the index. }
  if AArgs.UnitName <> '' then
  begin
    var UnitPrefix: string:= AArgs.UnitName + '.';
    var Kept: TArray<TSymbol>:= nil;
    for S in Syms do
    begin
      if S.QualifiedName.StartsWith(UnitPrefix, True) or SameText(S.QualifiedName, AArgs.UnitName) then
        Kept:= Kept + [S];
    end;
    Syms:= Kept;
  end;

  Syms:= KeepKindAndName(Syms, AArgs.Kind, AArgs.Name);

  for S in Syms do
  begin
    FilePath:= Store.GetFilePath(S.FileId);
    Writeln(System.SysUtils.Format('%s  [%s]  %s:%d', [S.QualifiedName, S.Kind.ToText, FilePath, S.StartLine]));
  end;

  Result:= if Length(Syms) = 0 then 1 else 0;
end; // function

{ resolve-uses: "which unit defines this symbol, and which should I add to my
  uses clause?"  Finds every indexed symbol named <name>, groups by defining
  unit (first segment of the qualified name), and ranks:
    1. units NOT already in the caller's uses (--in) -- the actionable add
    2. project units before library/RTL units (path heuristic)
    3. units defining the requested --kind
    4. more definitions of the name, then alphabetical
  Value-type affinity is intentionally out of scope (the index stores a const's
  location, not its resolved value type) -- this is a ranked suggestion, not a
  compiler. }
function DoResolveUses(const AArgs: TArgs): Integer;
type
  TUnitHit = record
    UnitName   : string ;
    BestKind   : string ;
    Kinds      : string ;
    SampleFile : string ;
    SampleLine : Integer;
    Count      : Integer;
    AlreadyUsed: Boolean;
    IsLibrary  : Boolean;
    HasUsable  : Boolean; { symbol declared in this unit's interface section }
    Score      : Integer;
  end;

  function IsLibraryPath(const P: string): Boolean;
  var
    L: string;
  begin
    L:= LowerCase(P);
    Result:= (L.Contains('\embarcadero\')) or (L.Contains('\program files')) or (L.Contains('\dcc\'));
  end;

var
  Store    : ISymbolStore                ;
  Syms     : TArray<TSymbol>             ;
  S        : TSymbol                     ;
  Map      : TDictionary<string, Integer>;
  UsedUnits: TDictionary<string, Boolean>;
  Hits     : TArray<TUnitHit>            ;
  H        : TUnitHit                    ;
  UnitName : string                      ;
  DotPos   : Integer                     ;
  InFileId : Int64                       ;
  UU       : TArray<TUnitUse>            ;
  U        : TUnitUse                    ;
  FilePath : string                      ;
  i        : Integer                     ;
  J        : Integer                     ;
  Idx      : Integer                     ;
  JArr     : TJSONArray                  ;
  JO       : TJSONObject                 ;
begin
  if not ExplicitDbsExist(AArgs, 'resolve-uses') then Exit(2);
  if AArgs.Name = '' then
  begin
    Writeln('Usage: drag-lint resolve-uses --name <Symbol> [--in <file.pas>] ' + '[--kind K] [--json] [--db <file.sqlite>]');
    Writeln('  Finds which unit(s) define <Symbol> and ranks which to add to ' + 'your uses clause.'                       );
    Exit(2);
  end;
  { INBOX find-unit-silently-uses-only-the-last-db, "Related, unexamined". This
    carried the SAME defect `find-unit` did (16456a2): it opened `AArgs.DbPath`,
    the LAST `--db`, while ParseArgs accepted every earlier one and appended it
    to DbPaths. Every earlier `--db` was silently discarded, so the answer to
    "which unit do I add to my uses clause?" -- which AI-USAGE names this verb as
    THE way to ask -- depended on the order of flags a caller has every reason to
    think are commutative.

    It matters here for a second reason `find-unit` did not have: THE
    `AlreadyUsed` TERM WAS INERT ON THE CONFIGURATION PEOPLE USE. The
    already-imported set is built from the `--in` file's own uses rows, which
    only exist in the store that INDEXES that file. Ask a library-only index and
    `InFileId` is 0, the set stays EMPTY, and every candidate silently collects
    the "not already used" +1000 bonus -- so a unit the caller ALREADY imports is
    ranked and suggested as a fresh add. The failure looks like a plausible
    answer, not like an error.

    So the two facts are gathered from different places, deliberately: the
    already-imported set from whichever store contains `--in`, and the
    declarations from every store. `GetFilePath` must go against the store that
    owns each symbol, because file ids are per-DB -- hence the parallel
    SymPaths array rather than a single `Store`.

    OpenReadOnlyStore rather than Create+Migrate, which is what the single-store
    form did: a read-only query verb should not migrate, and migrating each of
    several indexes to answer one question would be worse still. }
  var PathsToScan: TArray<string>:= ResolveConsumerDbs(AArgs);
  var AnyDb: Boolean:= False;
  var SymPaths: TArray<string>:= nil;
  Syms:= nil;

  UsedUnits:= TDictionary<string, Boolean>.Create;
  Map      := TDictionary<string, Integer>.Create;
  try
    var UsesLoaded: Boolean:= False;
    var Shadow: ICopyShadow:= LoadShadow(PathsToScan); { 1.67 COND-READ }
    for var DbP in PathsToScan do
    begin
      if not TFile.Exists(DbP) then Continue;
      AnyDb:= True;
      var RoOk: Boolean;
      Store:= OpenReadOnlyStore(DbP, RoOk);
      if (not RoOk) or (Store = nil) then
      begin
        { Store = nil with RoOk true is an OPEN failure, not a stale schema, so
          only the stale case can refuse the run. }
        if (not RoOk) and StaleDbRefusesRun(AArgs, 'resolve-uses', DbP) then Exit(2);
        Continue; { manifest-resolved: stale DB reported, scan the rest }
      end;
      for S in KeepSymbols(Shadow, DbP, Store, Store.FindSymbolsByExactName(AArgs.Name)) do
      begin
        Syms    := Syms     + [S];
        SymPaths:= SymPaths + [Store.GetFilePath(S.FileId)];
      end;
      { units already imported by the caller (from the index, not re-parsed).
        UsesLoaded, not `UsedUnits.Count = 0`: a file that genuinely imports
        nothing is a real answer, and testing the count would keep re-asking
        every later store for it. }
      if (AArgs.InFile <> '') and not UsesLoaded then
      begin
        InFileId:= Store.FindFileIdByPath(TPath.GetFullPath(AArgs.InFile));
        if InFileId <= 0 then InFileId:= Store.FindFileIdByPath(AArgs.InFile);
        if InFileId > 0 then
        begin
          UU:= Store.GetUnitUsesForFile(InFileId);
          for U in UU do UsedUnits.AddOrSetValue(LowerCase(U.UnitName), True);
          UsesLoaded:= True;
        end;
      end;
    end;
    if not AnyDb then
    begin
      Writeln('ERROR: database not found: ', AArgs.DbPath);
      Writeln('Run "drag-lint index <path>" first.');
      Exit(2);
    end;

    SetLength(Hits, 0);
    for var K:= 0 to High(Syms) do
    begin
      S:= Syms[K];
      if (AArgs.Kind <> '') and not SameText(S.Kind.ToText, AArgs.Kind) then Continue;
      { Unit name = the .pas file's basename stem.  Delphi requires the unit
        name to equal the file name, and this is correct for DOTTED unit names
        (Blueprint4.Interfaces.pas -> "Blueprint4.Interfaces"), unlike taking
        the first segment of the qualified name. }
      FilePath:= SymPaths[K];
      UnitName:= ChangeFileExt(ExtractFileName(FilePath), '');
      if UnitName = '' then
      begin
        DotPos:= Pos('.', S.QualifiedName);
        UnitName:= if DotPos > 0 then Copy(S.QualifiedName, 1, DotPos - 1) else S.QualifiedName;
      end;
      if UnitName = '' then Continue;

      if Map.TryGetValue(LowerCase(UnitName), Idx) then
      begin
        Inc(Hits[Idx].Count);
        if Pos(S.Kind.ToText, Hits[Idx].Kinds) = 0 then Hits[Idx].Kinds:= Hits[Idx].Kinds + ',' + S.Kind.ToText;
        if S.Section <> 'implementation' then Hits[Idx].HasUsable:= True;
      end
      else
      begin
        H:= Default(TUnitHit);
        H.UnitName:= UnitName;
        H.BestKind:= S.Kind.ToText;
        H.Kinds   := S.Kind.ToText;
        H.SampleFile:= FilePath;
        H.SampleLine:= S.StartLine;
        H.Count:= 1;
        H.AlreadyUsed:= UsedUnits.ContainsKey(LowerCase(UnitName));
        H.IsLibrary:= IsLibraryPath(FilePath);
        H.HasUsable:= S.Section <> 'implementation';
        SetLength(Hits, Length(Hits) + 1);
        Hits[High(Hits)]:= H;
        Map.AddOrSetValue(LowerCase(UnitName), High(Hits));
      end;
    end; // for

    { score }
    for i:= 0 to High(Hits) do
    begin
      Hits[i].Score:= 0;
      { a unit where the symbol is only in the implementation section can't be
        satisfied by a `uses` -- push it well below usable units. }
      if Hits[i].HasUsable then Inc(Hits[i].Score, 10000);
      if not Hits[i].AlreadyUsed then Inc(Hits[i].Score, 1000);
      if not Hits[i].IsLibrary   then Inc(Hits[i].Score, 100 );
      if (AArgs.Kind <> '') and SameText(Hits[i].BestKind, AArgs.Kind) then Inc(Hits[i].Score, 10);
      Inc(Hits[i].Score, Hits[i].Count);
    end;

    { sort: score desc, then unit name asc (bubble -- result sets are tiny) }
    for i:= 0 to High(Hits) - 1 do
      for J:= 0 to High(Hits) - 2 - i do
        if (Hits[J].Score < Hits[J + 1].Score) or ((Hits[J].Score = Hits[J + 1].Score) and (CompareText(Hits[J].UnitName, Hits[J + 1].UnitName) > 0)) then
        begin
          H:= Hits[J];
          Hits[J]:= Hits[J + 1];
          Hits[J + 1]:= H;
        end;

    if AArgs.AsJson then
    begin
      JArr:= TJSONArray.Create;
      try
        for i:= 0 to High(Hits) do
        begin
          JO:= TJSONObject.Create;
          JO.AddPair('unit' , Hits[i].UnitName  );
          JO.AddPair('kinds', Hits[i].Kinds     );
          JO.AddPair('file' , Hits[i].SampleFile);
          JO.AddPair('line'           , TJSONNumber.Create(Hits[i].SampleLine ));
          JO.AddPair('count'          , TJSONNumber.Create(Hits[i].Count      ));
          JO.AddPair('already_in_uses', TJSONBool  .Create(Hits[i].AlreadyUsed));
          JO.AddPair('library'        , TJSONBool  .Create(Hits[i].IsLibrary  ));
          JArr.AddElement(JO);
        end;
        Writeln(JArr.ToJson);
      finally
        JArr.Free;
      end; // try
    end // if
    else if Length(Hits) = 0 then Writeln(Format('No unit in the index defines "%s".', [AArgs.Name]))
    else
    begin
      Writeln(Format('"%s" is defined in %d unit(s):', [AArgs.Name, Length(Hits)]));
      for var Item in Hits do Writeln(Format(
          '  %-28s [%s]%s%s%s  (%s:%d)', [
            Item.UnitName, Item.Kinds, IfThen(Item.AlreadyUsed, '  <already in uses>', ''), IfThen(Item.IsLibrary, '  <library>', ''),
            IfThen(not Item.HasUsable, '  <impl-only: NOT usable via uses>', ''), Item.SampleFile, Item.SampleLine]));
      { suggest the top unit only if it is actually usable + not already used }
      if Hits[0].HasUsable and (not Hits[0].AlreadyUsed) then Writeln(Format('Suggestion: add "%s" to your uses clause.', [Hits[0].UnitName]));
    end; // else

    Result:= if Length(Hits) = 0 then 1 else 0;
  finally
    Map.Free;
    UsedUnits.Free;
  end; // try
end; // begin

{ Does a stored receiver_text name the type ATypeName?

  refs.receiver_text holds the LITERAL receiver expression: `L.Free` stores the
  variable 'L', `TStringList.Create` stores the type 'TStringList', and a GENERIC
  construction `TList<Integer>.Create` therefore stores 'TList<Integer>'. A
  caller asking "is type X referenced in this file" means the base type, so the
  type-argument list is stripped HERE rather than at write time -- truncating the
  column in the extractor would make it mean the receiver expression for a plain
  receiver and something else for a generic one.

  Before the generic-typeref extractor fix a generic construction emitted no ref
  at all, so this comparison had nothing to match and the omission was invisible.
  tests\autotest\run_generic_typeref_refs.ps1 pins both halves. }
function ReceiverNamesType(const AReceiverText, ATypeName: string): Boolean;
var
  Base: string ;
  P   : Integer;
begin
  Base:= Trim(AReceiverText);
  P   := Pos('<', Base);
  if P > 0 then Base:= Trim(Copy(Base, 1, P - 1));
  Result:= (Base <> '') and SameText(Base, ATypeName);
end;

{ The unit's EXPORT SURFACE: the interface-section children of its unit symbol
  -- i.e. what another unit can name after adding it to `uses`.

  TWO THINGS THIS GETS RIGHT THAT THE OBVIOUS VERSION DOES NOT, both measured
  against System.IniFiles in the Win32 library index:

  1. NOT FindSymbolsByQualifiedName(<unit>). A unit's members are qualified
     `System.IniFiles.TIniFile`, so an exact qualified-name lookup on
     'System.IniFiles' returns exactly ONE row -- the unit symbol itself -- and
     the verb then answered about a one-element "export surface". The members
     hang off the unit symbol as CHILDREN; that is where to look.
     (`symbols.parent_id` is never NULL in this schema: every symbol roots at
     its unit, so "top level" means "parent IS the unit symbol".)

  2. THE UNIT IS RESOLVED IN WHICHEVER STORE HAS IT, not in the store that
     happens to contain the consuming file. Those are routinely different: a
     PROJECT index is the compile closure and deliberately excludes
     library-path units, so asking "does CSVRoutines.pas use System.IniFiles"
     needs the project DB for the file and the LIBRARY DB for the unit.
     Resolving both in one store made the verb fail with "no interface-section
     symbols found" on precisely the case it was built for.

  Members (methods, fields, properties) are deliberately NOT included: they are
  not addressable by bare name from another unit, and folding them in is what
  makes a loop counter named `I` inside System.IniFiles look like a reference
  to it.

  Extracted from DoQueryUnitUsage when the project-wide mode was added, so both
  modes answer from the SAME surface. Two copies of this resolution would be
  two chances to disagree about what a unit exports. }
function ResolveUnitExportSurface(const APathsToScan: TArray<string>; const AUnitName: string): TArray<TSymbol>;
var
  DbPath: string;
begin
  Result:= nil;
  for DbPath in APathsToScan do
  begin
    if not TFile.Exists(DbPath) then Continue;
    var UOk: Boolean;
    var Cand: ISymbolStore := OpenReadOnlyStore(DbPath, UOk);
    if not UOk or (Cand = nil) then Continue;
    var FoundUnit: Boolean := False;
    for var U: TSymbol in Cand.FindSymbolsByExactName(AUnitName) do
      if U.Kind = skUnit then
      begin
        FoundUnit:= True;
        for var Ch: TSymbol in Cand.FindAllChildSymbols(U.Id) do
          if SameText(Ch.Section, 'interface') then Result:= Result + [Ch];
        Break;
      end;
    { The FIRST store that holds the unit wins, even if it exports nothing --
      the same precedence the per-file mode has always had. Falling through to
      a later store on an empty surface would silently answer about a DIFFERENT
      copy of the unit, which is worse than saying it exports nothing. }
    if FoundUnit then Break;
  end;
end;

// S6: `query unit-usage --unit <UnitName>` with NO --in -- which files in this
// index reference the unit at all?
//
// The reverse of the per-file question, and the one that actually arises.
// DataCopy's grep-fallback audit (2026-09-02, gap G1) put it plainly: asking it
// today needed a shell loop over every file, "which is enough friction that
// grep wins". `find-callers` already has this shape for a symbol; this is the
// unit-level equivalent.
//
// THE CANDIDATE SET IS THE USES GRAPH, NOT EVERY FILE. FindUsersOfUnit gives
// the files that name the unit in a uses clause, and in Delphi you cannot
// reference a unit's exports without one. Scanning every file instead would
// cost N times more and could only add FALSE hits -- a local `I` in some
// unrelated unit matching an export named `I`.
//
// A file that imports the unit and references NOTHING is reported as a DEAD
// IMPORT rather than omitted. That is the same judgement the per-file mode
// already makes ("Empty = dead import"), and it is the answer people are
// usually looking for when they ask this question about a unit they want to
// delete.
function DoQueryUnitUsageProjectWide(const AArgs: TArgs): Integer;
type
  TFileHit = record
    Path     : string ;
    Section  : string ;
    Refs     : Integer;
    ExportsUsed: Integer; { Exports alone is a reserved word (the exports clause) }
    FirstLine: Integer;
    ProjectFile: Boolean; { GitHub #28: a .dpr / .dpk uses line puts the unit in the build }
  end;
var
  PathsToScan: TArray<string>;
  ExportSyms : TArray<TSymbol>;
  Hits       : TArray<TFileHit>;
  DbPath     : string;
  SeenPaths  : TDictionary<string, Boolean>;
begin
  if not ExplicitDbsExist(AArgs, 'query unit-usage') then Exit(2);
  PathsToScan:= ResolveConsumerDbs(AArgs);
  ExportSyms := ResolveUnitExportSurface(PathsToScan, AArgs.UnitName);
  { NO EXPORT SURFACE IS NOT NO ANSWER.

    This used to exit 2 the moment the unit's interface symbols were missing --
    which is the NORMAL case for an RTL/VCL/third-party unit when only the
    project DB is open, because those units live in the platform library index.
    The importer list was sitting in `unit_uses` the whole time (measured: 4
    DataCopy files importing ExceptionLog7, 0 ms), and the caller was told
    nothing and sent to grep.

    So the empty surface is now carried as a MODE, not an exit: collect the
    importers below, and if there are none, THEN it really is an unknown unit
    and the error above still stands. What the degraded answer must not do is
    report "0 refs" as though it had looked -- with no export surface every
    count is structurally zero, and printing DEAD IMPORT for four live imports
    is the most confidently wrong thing this verb could say. The rendering
    below splits on ExportsKnown for exactly that reason. }
  var ExportsKnown: Boolean := Length(ExportSyms) > 0;

  { ONE LOOKUP PER REF, NOT ONE COMPARISON PER EXPORT (Gitea drag-lint#39). Every
    ref of every importing file was compared with every export -- SameText plus
    ReceiverNamesType -- which on UConfig (hundreds of importers, hundreds of
    exports) took 13 s. Each export's lowercased name maps to its FIRST index;
    a ref matches the smaller of the indexes its name and its receiver's base
    type hit, which is the export the old loop's `Break` stopped at, so the
    counts are the same. The refs themselves are read in ONE query per store, of
    the importing files, already filtered to these names (FindRefsNamingInFiles)
    -- reading every ref of 208 files to keep a few was the rest of the time. }
  var ExportIdx: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  { Lowered A-Z ONLY: SameText folds nothing else, and neither does SQLite's
    lower() in FindRefsNamingInFiles -- LowerCase would also fold accented
    letters and match an identifier the old comparison did not. }
  var AsciiLower: TFunc<string, string>:= function(A: string): string
    begin
      Result:= A;
      for var CI: Integer:= 1 to Length(Result) do
        if CharInSet(Result[CI], ['A'..'Z']) then Result[CI]:= Char(Ord(Result[CI]) - Ord('A') + Ord('a'));
    end;
  for var XI: Integer:= High(ExportSyms) downto 0 do
    ExportIdx.AddOrSetValue(AsciiLower(ExportSyms[XI].Name), XI);
  Hits:= nil;
  SeenPaths:= TDictionary<string, Boolean>.Create;
  try
    for DbPath in PathsToScan do
    begin
      if not TFile.Exists(DbPath) then Continue;
      var Ok: Boolean;
      var Store: ISymbolStore := OpenReadOnlyStore(DbPath, Ok);
      if not Ok or (Store = nil) then Continue;

      { FindUsersOfUnit KEYS ON unit_uses.unit_name_norm, WHICH IS THE LOWERCASED
        TRAILING SEGMENT -- 'reviewmarker', not 'draglint.lint.reviewmarker'.
        Passing the dotted name returns zero rows, silently, and a zero here
        reads as "nothing uses this unit", which is the most confidently wrong
        answer this verb could give. (Measured: it did exactly that on the first
        build of this feature.)

        The tail is not unique -- A.Foo and B.Foo both normalise to 'foo' -- so
        the rows are then filtered on the FULL name. A caller who passed a bare
        name without dots meant the tail, so that case keeps every row. }
      var WantNorm: string := LowerCase(AArgs.UnitName);
      var DotPos  : Integer := LastDelimiter('.', WantNorm);
      if DotPos > 0 then WantNorm:= Copy(WantNorm, DotPos + 1, MaxInt);
      var WantIsBare: Boolean := LastDelimiter('.', AArgs.UnitName) = 0;

      var UnitUses: TArray<TUnitUse>:= Store.FindUsersOfUnit(WantNorm);
      var RefsByFile: TObjectDictionary<Int64, TList<TReference>>:=
        TObjectDictionary<Int64, TList<TReference>>.Create([doOwnsValues]);
      try
      if ExportsKnown then
      begin
        var ImportIds: TArray<Int64>:= nil;
        for var U: TUnitUse in UnitUses do
          if WantIsBare or SameText(U.UnitName, AArgs.UnitName) then ImportIds:= ImportIds + [U.FileId];
        var Fetched: TArray<TReference>:= Store.FindRefsNamingInFiles(ImportIds, ExportIdx.Keys.ToArray);
        if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then
          Writeln(ErrOutput, Format('unit-usage: %d ref(s) read from %d importing file(s) of %s',
            [Length(Fetched), Length(ImportIds), DbPath]));
        for var FR: TReference in Fetched do
        begin
          var FL: TList<TReference>;
          if not RefsByFile.TryGetValue(FR.FileId, FL) then
          begin
            FL:= TList<TReference>.Create;
            RefsByFile.Add(FR.FileId, FL);
          end;
          FL.Add(FR);
        end;
      end;
      for var Use: TUnitUse in UnitUses do
      begin
        if not (WantIsBare or SameText(Use.UnitName, AArgs.UnitName)) then Continue;
        var Path: string := Store.GetFilePath(Use.FileId);
        if Path = '' then Continue;
        { One row per FILE, not per store. The authoritative set is a project DB
          plus a library DB, and a file can legitimately sit in both. }
        if SeenPaths.ContainsKey(LowerCase(Path)) then Continue;
        SeenPaths.Add(LowerCase(Path), True);

        var Hit: TFileHit;
        Hit.Path     := Path;
        Hit.Section  := UnitUseSectionToStr(Use.Section);
        Hit.ProjectFile:= Use.Section in [uusProgram, uusPackage];
        Hit.Refs     := 0;
        Hit.ExportsUsed:= 0;
        { With no export surface the reference scan below cannot run, so the one
          line number we can honestly report is the `uses` clause itself. }
        if ExportsKnown then Hit.FirstLine:= 0 else Hit.FirstLine:= Use.HostLine; // N-06: the include directive's line for an include row

        var Used: TDictionary<string, Boolean> := TDictionary<string, Boolean>.Create;
        try
          { Skipped entirely without an export surface -- not merely empty:
            GetReferencesFromFile walks every reference in the file, and there is
            nothing to match them against. }
          var FileRefs: TList<TReference>:= nil;
          if ExportsKnown and RefsByFile.TryGetValue(Use.FileId, FileRefs) then
          for var R: TReference in FileRefs do
          begin
            var ByName, ByRecv: Integer;
            if not ExportIdx.TryGetValue(AsciiLower(R.NameText), ByName) then ByName:= MaxInt;
            { ReceiverNamesType's own reading of the receiver: the text before any
              generic argument list, trimmed; an empty base matches nothing. }
            var RecvBase: string:= Trim(R.ReceiverText);
            if RecvBase.Contains('<') then RecvBase:= Trim(Copy(RecvBase, 1, Pos('<', RecvBase) - 1));
            if (RecvBase = '') or not ExportIdx.TryGetValue(AsciiLower(RecvBase), ByRecv) then ByRecv:= MaxInt;
            var Hit1: Integer:= Min(ByName, ByRecv);
            if Hit1 = MaxInt then Continue;
            var Sym: TSymbol:= ExportSyms[Hit1];
            Inc(Hit.Refs);
            if not Used.ContainsKey(LowerCase(Sym.Name)) then
            begin
              Used.Add(LowerCase(Sym.Name), True);
              Inc(Hit.ExportsUsed);
            end;
            if (Hit.FirstLine = 0) or (R.StartLine < Hit.FirstLine) then Hit.FirstLine:= R.StartLine;
          end;
        finally
          Used.Free;
        end;

        Hits:= Hits + [Hit];
      end;
      finally
        RefsByFile.Free;
      end;
    end;
  finally
    SeenPaths.Free;
    ExportIdx.Free;
  end;

  { Only NOW is an empty answer really empty: no export surface AND no importer
    anywhere is what "this unit is not in any open index" actually looks like. }
  if (not ExportsKnown) and (Length(Hits) = 0) then
  begin
    ReportNotFound(AArgs, 'ERROR: no interface-section symbols found in unit: ' + AArgs.UnitName);
    ReportNotFound(AArgs, '       The unit may not be indexed, or it contains no public symbols.');
    Exit(2);
  end;

  const EXPORTS_NOT_HERE = 'exports not in this DB -- pass the platform library DB for the reference breakdown';

  { GitHub #28: a project file (.dpr uses / .dpk contains) lists a unit to put it in the build, so a line with no
    reference there is not a dead import: it is labelled PROJECT FILE and left out of the "N of M" count. }
  var UsedFiles: Integer:= 0;
  var ProjFiles: Integer:= 0;
  for var H: TFileHit in Hits do
    if H.Refs > 0 then Inc(UsedFiles)
    else if H.ProjectFile then Inc(ProjFiles);

  { --limit N (Gitea #38): the first N importing files; the summary keeps the
    full counts. A much-used unit answered 27,000 characters. }
  var AllHits: Integer:= Length(Hits);
  if (AArgs.Limit > 0) and (AllHits > AArgs.Limit) then SetLength(Hits, AArgs.Limit);
  var CapNote: string:= '';
  if Length(Hits) < AllHits then
    CapNote:= Format('unit-usage: first %d of %d importing file(s) (--limit %d)', [Length(Hits), AllHits, AArgs.Limit]);

  if AArgs.AsJson then
  begin
    if CapNote <> '' then Writeln(ErrOutput, CapNote); // stderr: the array stays the document
    var Arr: TJSONArray:= TJSONArray.Create;
    try
      for var H: TFileHit in Hits do
      begin
        var O: TJSONObject:= TJSONObject.Create;
        O.AddPair('file', H.Path);
        O.AddPair('uses_section', H.Section);
        { A consumer must not be able to read the degraded answer as a measured
          one, so the per-file reference fields are ABSENT rather than zero, and
          exports_known says which shape this is. }
        O.AddPair('exports_known', TJSONBool.Create(ExportsKnown));
        if ExportsKnown then
        begin
          O.AddPair('referenced'  , TJSONBool.Create(H.Refs > 0)      );
          O.AddPair('ref_count'   , TJSONNumber.Create(H.Refs)        );
          O.AddPair('exports_used', TJSONNumber.Create(H.ExportsUsed) );
        end
        else
          O.AddPair('note', EXPORTS_NOT_HERE);
        if H.FirstLine > 0 then O.AddPair('first_line', TJSONNumber.Create(H.FirstLine));
        if H.ProjectFile then O.AddPair('project_file', TJSONBool.Create(True));
        Arr.AddElement(O);
      end;
      Writeln(Arr.ToJSON);
    finally
      Arr.Free;
    end;
  end
  else if ExportsKnown then
  begin
    Writeln('unit: ', AArgs.UnitName, Format('  (%d export(s))', [Length(ExportSyms)]));
    for var H: TFileHit in Hits do
      if (H.Refs = 0) and H.ProjectFile then
        Writeln(Format('  %-70s uses(%s)  PROJECT FILE (lists the unit in the build; no reference needed)', [H.Path, H.Section]))
      else if H.Refs = 0 then
        Writeln(Format('  %-70s uses(%s)  DEAD IMPORT', [H.Path, H.Section]))
      else
        Writeln(Format('  %-70s uses(%s)  %d ref(s) to %d export(s), first line %d',
          [H.Path, H.Section, H.Refs, H.ExportsUsed, H.FirstLine]));
    if CapNote <> '' then Writeln(CapNote);
    if ProjFiles > 0 then
      Writeln(Format('%d of %d importing file(s) reference it; %d project file(s) list it', [UsedFiles, AllHits - ProjFiles, ProjFiles]))
    else
      Writeln(Format('%d of %d importing file(s) reference it', [UsedFiles, AllHits]));
  end
  else
  begin
    { The degraded answer. It says WHO imports the unit and WHERE, and says
      plainly that it did not look at what they reference -- never DEAD IMPORT,
      which here would be an artefact of the missing surface rather than a fact
      about the code. }
    Writeln('unit: ', AArgs.UnitName, '  (' + EXPORTS_NOT_HERE + ')');
    for var H: TFileHit in Hits do
      Writeln(Format('  %-70s uses(%s)  line %d', [H.Path, H.Section, H.FirstLine]));
    if CapNote <> '' then Writeln(CapNote);
    Writeln(Format('%d importing file(s); reference counts NOT computed', [AllHits]));
  end;
  Result:= 0;
end;

// v1.8: `query unit-usage --in <file.pas> --unit <UnitName>` -- of this unit's
// exported symbols, which does THIS file reference?
function DoQueryUnitUsage(const AArgs: TArgs): Integer;
type
  TSymbolTally = record
    Symbol: TSymbol;
    Kinds : TDictionary<string, Integer>;
    First : Integer;
    Total : Integer;
  end;
var
  PathsToScan: TArray<string>;
  DbPath     : string        ;
  Store      : ISymbolStore  ;
  Tallies    : TArray<TSymbolTally>;
  I          : Integer       ;
begin
  if not ExplicitDbsExist(AArgs, 'query unit-usage') then Exit(2);
  if AArgs.UnitName = '' then
  begin
    ReportNotFound(AArgs, 'ERROR: query unit-usage requires --unit <UnitName>');
    Exit(2);
  end;
  { --in is now OPTIONAL, and its absence is a DIFFERENT QUESTION rather than an
    error: with a file it asks "what does THIS file use of that unit", without
    one it asks "which files use that unit at all". S6 / gap G1 of DataCopy's
    2026-09-02 grep-fallback audit. }
  if AArgs.InFile = '' then Exit(DoQueryUnitUsageProjectWide(AArgs));

  if not TFile.Exists(AArgs.InFile) then
  begin
    ReportNotFound(AArgs, 'ERROR: file not found: ' + AArgs.InFile);
    Exit(2);
  end;

  PathsToScan:= ResolveConsumerDbs(AArgs);

  try
    var Abs           : string := ExpandFileName(AArgs.InFile);
    var TargetFid     : Int64  := -1;
    var ExportSyms    : TArray<TSymbol>;
    var Found         : Boolean := False;

    for DbPath in PathsToScan do
    begin
      if not TFile.Exists(DbPath) then Continue;
      if not DbContainsFile(DbPath, Abs) then Continue;

      var RoOk: Boolean;
      Store:= OpenReadOnlyStore(DbPath, RoOk);
      if not RoOk then
      begin
        if StaleDbRefusesRun(AArgs, 'query unit-usage', DbPath) then Exit(2);
        Continue; { manifest-resolved: stale DB reported, scan the rest }
      end;

      var Fid: Int64:= Store.FindFileIdByPath(Abs);
      if Fid <= 0 then Continue;
      TargetFid:= Fid;
      Found:= True;
      Break;
    end;

    if not Found then
    begin
      ReportNotFound(AArgs, 'ERROR: no index contains ' + AArgs.InFile);
      ReportNotFound(AArgs, 'Run "drag-lint index <dir> --db <db>" first, or pass --db explicitly.');
      Exit(2);
    end;

    { See ResolveUnitExportSurface -- the reasoning that used to live here moved
      with the code when the project-wide mode began sharing it. }
    ExportSyms:= ResolveUnitExportSurface(PathsToScan, AArgs.UnitName);

    if Length(ExportSyms) = 0 then
    begin
      ReportNotFound(AArgs, 'ERROR: no interface-section symbols found in unit: ' + AArgs.UnitName);
      ReportNotFound(AArgs, '       The unit may not be indexed, or it contains no public symbols.');
      Exit(2);
    end;

    { Build tallies for each export }
    SetLength(Tallies, Length(ExportSyms));
    for I:= 0 to High(ExportSyms) do
    begin
      Tallies[I].Symbol:= ExportSyms[I];
      Tallies[I].Kinds := TDictionary<string, Integer>.Create;
      Tallies[I].First := 0;
      Tallies[I].Total := 0;
    end;

    { Scan the target file for references to each export }
    for var R: TReference in Store.GetReferencesFromFile(TargetFid) do
      for I:= 0 to High(Tallies) do
      begin
        var Sym := Tallies[I].Symbol;
        if SameText(R.NameText, Sym.Name) or ReceiverNamesType(R.ReceiverText, Sym.Name) then
        begin
          var C: Integer;
          if not Tallies[I].Kinds.TryGetValue(R.Kind, C) then C:= 0;
          Tallies[I].Kinds.AddOrSetValue(R.Kind, C + 1);
          Inc(Tallies[I].Total);
          if (Tallies[I].First = 0) or (R.StartLine < Tallies[I].First) then
            Tallies[I].First:= R.StartLine;
          Break;
        end;
      end;

    var Used: Integer:= 0;
    for I:= 0 to High(Tallies) do if Tallies[I].Total > 0 then Inc(Used);

    if AArgs.AsJson then
    begin
      var Arr: TJSONArray:= TJSONArray.Create;
      try
        for I:= 0 to High(Tallies) do
        begin
          var O: TJSONObject:= TJSONObject.Create;
          var Sym := Tallies[I].Symbol;
          O.AddPair('name', Sym.Name);
          O.AddPair('qualified', Sym.QualifiedName);
          O.AddPair('kind', Sym.Kind.ToText);
          O.AddPair('referenced', TJSONBool.Create(Tallies[I].Total > 0));
          O.AddPair('count', TJSONNumber.Create(Tallies[I].Total));
          if Tallies[I].First > 0 then O.AddPair('first_line', TJSONNumber.Create(Tallies[I].First));
          var K: TJSONObject:= TJSONObject.Create;
          for var Pair in Tallies[I].Kinds do K.AddPair(Pair.Key, TJSONNumber.Create(Pair.Value));
          O.AddPair('kinds', K);
          Arr.AddElement(O);
        end;
        Writeln(Arr.ToJSON);
      finally
        Arr.Free;
      end;
    end
    else
    begin
      Writeln('file: ', AArgs.InFile);
      Writeln('unit: ', AArgs.UnitName);
      for I:= 0 to High(Tallies) do
      begin
        var Sym := Tallies[I].Symbol;
        if Tallies[I].Total = 0 then
          Writeln(Format('  %-32s %-48s UNUSED', [Sym.Name, Sym.QualifiedName]))
        else
        begin
          var KindStr: string:= '';
          for var Pair in Tallies[I].Kinds do
            KindStr:= KindStr + Format('%s=%d ', [Pair.Key, Pair.Value]);
          Writeln(Format('  %-32s %-48s USED  %-40s first line %d',
            [Sym.Name, Sym.QualifiedName, Trim(KindStr), Tallies[I].First]));
        end;
      end;
      Writeln(Format('%d of %d export(s) referenced', [Used, Length(Tallies)]));
    end;
    Result:= 0;
  finally
    for var Item in Tallies do Item.Kinds.Free;
  end;
end; // function

// v1.7: `query type-usage --in <file.pas> --names A,B,C` -- of these type names,
// which does THIS file actually reference?
//
// The question this answers is "does this unit touch any of <list>", asked of a
// list rather than one name at a time. Grep answers a different question: it
// cannot tell a reference from the same word inside a comment or a string
// literal, and on an RTL-sized name list that difference is most of the output.
//
// WHY refs IS THE WHOLE ANSWER, verified against the live index before this was
// written rather than assumed:
//   * a declaration `V: TStringBuilder`      -> refs.kind='type_use'
//   * a construction `TStringBuilder.Create` -> a 'read' of the name PLUS a
//     'member-access' whose receiver_text is the name. So the scan must look at
//     receiver_text too, or every X.Create site is missed.
//   * inheritance `class(TInterfacedObject)` -> ALSO a plain type_use ref in the
//     same file (checked: TIndexer, TSQLiteSymbolStore). type_ancestors does not
//     need joining, which is just as well -- it holds 20 rows here.
//   * string literals live in their own table and comments are not indexed at
//     all, so the comment/literal exclusion is free rather than a filter.
//
// NAME-KEYED, and the output says so. RTL type names are matched as text: a
// project type that happens to share a name is indistinguishable, because
// refs.symbol_id is NULL for every type_use row.
function DoQueryTypeUsage(const AArgs: TArgs): Integer;
type
  TNameTally = record
    Name : string ;
    Kinds: TDictionary<string, Integer>;
    First: Integer;
    Total: Integer;
  end;
var
  PathsToScan: TArray<string>;
  DbPath     : string        ;
  Store      : ISymbolStore  ;
  Wanted     : TArray<string>;
  Tallies    : TArray<TNameTally>;
  I          : Integer       ;
begin
  if not ExplicitDbsExist(AArgs, 'query type-usage') then Exit(2);
  if AArgs.InFile = '' then
  begin
    ReportNotFound(AArgs, 'ERROR: query type-usage requires --in <file.pas>');
    Exit(2);
  end;

  { The list may come from --names or --names-file. A file is the practical form
    once the list is an RTL surface rather than three names on a command line,
    and it sidesteps the shell's own quoting limits. }
  Wanted:= nil;
  if AArgs.TypeNames <> '' then
    for var Nm: string in SplitString(AArgs.TypeNames, ',') do
      if Trim(Nm) <> '' then Wanted:= Wanted + [Trim(Nm)];
  if AArgs.NamesFile <> '' then
  begin
    if not TFile.Exists(AArgs.NamesFile) then
    begin
      ReportNotFound(AArgs, 'ERROR: --names-file not found: ' + AArgs.NamesFile);
      Exit(2);
    end;
    for var Ln: string in TSourceFile.ReadAllLines(AArgs.NamesFile) do
      if (Trim(Ln) <> '') and (not Trim(Ln).StartsWith('#')) then Wanted:= Wanted + [Trim(Ln)];
  end;
  if Length(Wanted) = 0 then
  begin
    ReportNotFound(AArgs, 'ERROR: query type-usage requires --names A,B,C or --names-file <f>');
    Exit(2);
  end;

  if not TFile.Exists(AArgs.InFile) then
  begin
    ReportNotFound(AArgs, 'ERROR: file not found: ' + AArgs.InFile);
    Exit(2);
  end;

  PathsToScan:= ResolveConsumerDbs(AArgs);

  SetLength(Tallies, Length(Wanted));
  for I:= 0 to High(Wanted) do
  begin
    Tallies[I].Name := Wanted[I];
    Tallies[I].Kinds:= TDictionary<string, Integer>.Create;
    Tallies[I].First:= 0;
    Tallies[I].Total:= 0;
  end;
  try
    { MEMBERSHIP, not position -- the same rule the lint flow-check store follows.
      The first configured DB is an unrelated project on a multi-project box, and
      an index that does not hold this file answers "no usage" for everything,
      which is indistinguishable from a clean answer. }
    var Abs   : string := ExpandFileName(AArgs.InFile);
    var Found : Boolean:= False;
    for DbPath in PathsToScan do
    begin
      if not TFile.Exists(DbPath) then Continue;
      if not DbContainsFile(DbPath, Abs) then Continue;
      var RoOk: Boolean;
      Store:= OpenReadOnlyStore(DbPath, RoOk);
      if not RoOk then
      begin
        if StaleDbRefusesRun(AArgs, 'query type-usage', DbPath) then Exit(2);
        Continue; { manifest-resolved: stale DB reported, scan the rest }
      end;
      var Fid: Int64:= Store.FindFileIdByPath(Abs);
      if Fid <= 0 then Continue;
      Found:= True;

      for var R: TReference in Store.GetReferencesFromFile(Fid) do
        for I:= 0 to High(Tallies) do
          if SameText(R.NameText, Tallies[I].Name) or ReceiverNamesType(R.ReceiverText, Tallies[I].Name) then
          begin
            var C: Integer;
            if not Tallies[I].Kinds.TryGetValue(R.Kind, C) then C:= 0;
            Tallies[I].Kinds.AddOrSetValue(R.Kind, C + 1);
            Inc(Tallies[I].Total);
            if (Tallies[I].First = 0) or (R.StartLine < Tallies[I].First) then
              Tallies[I].First:= R.StartLine;
            Break; { one requested name per ref }
          end;
      Break; { the owning index answered }
    end;

    if not Found then
    begin
      ReportNotFound(AArgs, 'ERROR: no index contains ' + AArgs.InFile);
      ReportNotFound(AArgs, 'Run "drag-lint index <dir> --db <db>" first, or pass --db explicitly.');
      Exit(2);
    end;

    var Hits: Integer:= 0;
    for I:= 0 to High(Tallies) do if Tallies[I].Total > 0 then Inc(Hits);

    if AArgs.AsJson then
    begin
      var Arr: TJSONArray:= TJSONArray.Create;
      try
        for I:= 0 to High(Tallies) do
        begin
          var O: TJSONObject:= TJSONObject.Create;
          O.AddPair('name'      , Tallies[I].Name);
          O.AddPair('referenced', TJSONBool.Create(Tallies[I].Total > 0));
          O.AddPair('count'     , TJSONNumber.Create(Tallies[I].Total));
          if Tallies[I].First > 0 then O.AddPair('first_line', TJSONNumber.Create(Tallies[I].First));
          var K: TJSONObject:= TJSONObject.Create;
          for var Pair in Tallies[I].Kinds do K.AddPair(Pair.Key, TJSONNumber.Create(Pair.Value));
          O.AddPair('kinds', K);
          Arr.AddElement(O);
        end;
        Writeln(Arr.ToJSON);
      finally
        Arr.Free;
      end;
    end
    else
    begin
      Writeln('file: ', AArgs.InFile);
      for I:= 0 to High(Tallies) do
      begin
        if Tallies[I].Total = 0 then
          Writeln(Format('  %-32s -', [Tallies[I].Name]))
        else
        begin
          var KindStr: string:= '';
          for var Pair in Tallies[I].Kinds do
            KindStr:= KindStr + Format('%s=%d ', [Pair.Key, Pair.Value]);
          Writeln(Format('  %-32s REFERENCED  %-46s first line %d',
            [Tallies[I].Name, Trim(KindStr), Tallies[I].First]));
        end;
      end;
      Writeln(Format('%d of %d name(s) referenced (name-keyed: a same-named project type is indistinguishable)',
        [Hits, Length(Tallies)]));
    end;
    Result:= 0;
  finally
    for var Item in Tallies do Item.Kinds.Free;
  end;
end; // function

const
  DefaultNearHops = 2;      // query --text --near: --hops default
  MaxNearHops     = 3;      // query --text --near: --hops ceiling (wider = impact --depth)
  NearFetchLimit  = 100000; // rows fetched before the neighbourhood filter cuts to --limit
  OutsideHood     = -1;     // hop value of a hit outside the --near neighbourhood

/// <summary>Resolves the `--near` seed in one store and returns its call-graph
/// neighbourhood keyed by qualified name (case-insensitive) to the fewest hops.</summary>
/// <param name="AStore">Open store to read.</param>
/// <param name="AArgs">Parsed args; NearQName is the seed, HopsUses adds unit-uses edges.</param>
/// <param name="AHops">Hop ceiling, 1..MaxNearHops.</param>
/// <param name="AStatus">0 = seed found; 1 = not in this store; 2 = ambiguous (several
/// qualified names answer to the bare name); AErr then lists them.</param>
/// <param name="AErr">Error text when AStatus is 2, else empty.</param>
/// <returns>A new dictionary the caller frees; empty unless AStatus is 0.</returns>
function CollectNearHops(const AStore: ISymbolStore; const AArgs: TArgs; AHops: Integer;
  out AStatus: Integer; out AErr: string): TDictionary<string, Integer>;
var
  Seeds: TArray<TSymbol>;
  S    : TSymbol        ;
  H    : TSymbolHop     ;
  Cur  : Integer        ;
begin
  Result:= TDictionary<string, Integer>.Create(TIStringComparer.Ordinal);
  AErr:= '';
  Seeds:= AStore.FindSymbolsByQualifiedName(AArgs.NearQName);
  if Length(Seeds) = 0 then
  begin
    AStatus:= 1;
    Exit;
  end;
  for S in Seeds do
    if not SameText(S.QualifiedName, Seeds[0].QualifiedName) then
    begin
      AStatus:= 2;
      AErr:= 'ERROR: --near "' + AArgs.NearQName + '" is ambiguous (' + Seeds[0].QualifiedName + ', ' +
        S.QualifiedName + ', ...); qualify it, e.g. Unit.Routine or Type.Method';
      Exit;
    end;
  AStatus:= 0;
  for S in Seeds do
    for H in AStore.FindSymbolsWithinHops(S.Id, AHops, AArgs.HopsUses) do
      if (not Result.TryGetValue(H.QualifiedName, Cur)) or (H.Hop < Cur) then
        Result.AddOrSetValue(H.QualifiedName, H.Hop);
end; // function

/// <summary>Applies the `--near` result policy to the fetched rows: restrict to the
/// neighbourhood (hop &gt;= 0), or with ABoost keep every row and put neighbourhood
/// rows first, nearest hop first. Stable within a hop, so the SQL ranking survives.</summary>
/// <param name="AMatches">Fetched rows; replaced by the kept rows.</param>
/// <param name="AHops">Hop per row, -1 = outside the neighbourhood; replaced in step.</param>
/// <param name="AMaxHop">Highest hop present in the neighbourhood.</param>
/// <param name="ABoost">True keeps rows outside the neighbourhood, last.</param>
procedure ApplyNearFilter(var AMatches: TArray<TStringLitMatch>; var AHops: TArray<Integer>;
  AMaxHop: Integer; ABoost: Boolean);
var
  OutM: TList<TStringLitMatch>;
  OutH: TList<Integer>        ;
  Hop : Integer               ;
  i   : Integer               ;
begin
  OutM:= TList<TStringLitMatch>.Create;
  OutH:= TList<Integer>.Create;
  try
    for Hop:= 0 to AMaxHop do
      for i:= 0 to High(AMatches) do
        if AHops[i] = Hop then
        begin
          OutM.Add(AMatches[i]);
          OutH.Add(Hop);
        end;
    if ABoost then
      for i:= 0 to High(AMatches) do
        if AHops[i] < 0 then
        begin
          OutM.Add(AMatches[i]);
          OutH.Add(OutsideHood);
        end;
    AMatches:= OutM.ToArray;
    AHops   := OutH.ToArray;
  finally
    OutH.Free;
    OutM.Free;
  end; // try
end; // procedure

// v0.57 Task 8: text-constant search (phrase / any-order / substring).
// Placed immediately before DoQuery so no forward declaration is needed.
const
  { A reader that prints through a helper cannot report its own byte count; one
    result row (a path, a name, a kind) is estimated at 15 tokens (~60 chars).
    Only `context` (TContextBundle.TokenEstimate) and `query --text` (actual
    characters) use a measured figure. }
  USAGE_TOKENS_PER_ROW = 15;
  { v167 DATAMOD-2: a .dfm property naming a component, as find-callers lists it -- confidence / resolution of a
    --resolved row, mode of that row, kind of a plain row. }
  DFM_BINDING_CONFIDENCE = 'dfm';
  DFM_BINDING_MODE = 'dfm-binding';
  DFM_BINDING_KIND = 'dfm_binding';

function DoQueryText(const AArgs: TArgs): Integer;
const
  TRIGRAM_MIN_CHARS = 3; // --substring floor: the trigram tokenizer cannot match a shorter needle
  TEXT_DEFAULT_LIMIT = 200; // rows printed when --limit is absent
var
  PathsToScan: TArray<string>         ;
  DbPath     : string                 ;
  Store      : ISymbolStore           ;
  Mode       : string                 ;
  Lim        : Integer                ;
  Matches    : TArray<TStringLitMatch>;
  AllMatches : TArray<TStringLitMatch>;
  M          : TStringLitMatch        ;
  JArr       : TJSONArray             ;
  JObj       : TJSONObject            ;
  Omitted    : Integer                ;
  TextChars  : Int64                  ;
  UsagePaths : TArray<string>         ;
  I          : Integer                ;
  NearOn     : Boolean                ;
  Hops       : Integer                ;
  FetchLim   : Integer                ;
  NearMap    : TDictionary<string, Integer>;
  NearStatus : Integer                ;
  NearErr    : string                 ;
  SeedFound  : Boolean                ;
  AllHops    : TArray<Integer>        ;
  HopOf      : Integer                ;
  OwnerKey   : string                 ;
  HopTag     : string                 ;
  EnclTag    : string                 ;
begin
  if not ExplicitDbsExist(AArgs, 'query --text') then Exit(2);
  if AArgs.TextQuery = '' then
  begin
    Writeln('ERROR: query --text requires a phrase');
    Exit(2);
  end;
  if AArgs.TextSubstring then Mode:= 'substring'
  else if AArgs.TextAnyOrder then Mode:= 'anyorder'
  else Mode:= 'phrase';
  Lim:= if AArgs.Limit > 0 then AArgs.Limit else TEXT_DEFAULT_LIMIT;
  NearOn:= AArgs.NearQName <> '';
  if (not NearOn) and ((AArgs.HopsRaw <> '') or AArgs.HopsUses or AArgs.NearBoost) then
  begin
    Writeln('ERROR: --hops, --hops-uses and --near-boost require --near <QName>');
    Exit(2);
  end;
  Hops:= DefaultNearHops;
  if NearOn and (AArgs.HopsRaw <> '') then
  begin
    Hops:= StrToIntDef(AArgs.HopsRaw, 0);
    if Hops > MaxNearHops then
    begin
      Writeln('ERROR: --hops ', AArgs.HopsRaw, ': ', MaxNearHops, ' hops max; use impact --depth for wider');
      Exit(2);
    end;
    if Hops < 1 then
    begin
      Writeln('ERROR: --hops must be a whole number from 1 to ', MaxNearHops);
      Exit(2);
    end;
  end;
  FetchLim:= if NearOn then NearFetchLimit else Lim + 1; { cap + 1: one extra row proves the cap hid something (XERJ item 2) }
  { B29: the floor applies to the text AFTER the enclosing Pascal quotes are stripped ('ok' is 2 characters, not 4). }
  var ShortNeedle: string:= Trim(AArgs.TextQuery);
  if (Length(ShortNeedle) >= 2) and ShortNeedle.StartsWith('''') and ShortNeedle.EndsWith('''') then
    ShortNeedle:= Copy(ShortNeedle, 2, Length(ShortNeedle) - 2);
  if (Mode = 'substring') and (Length(ShortNeedle) < TRIGRAM_MIN_CHARS) then
    Writeln('NOTE: --substring needs a query of at least 3 characters (trigram tokenizer); "' + AArgs.TextQuery + '" is too short, so it is matched as a whole word instead.');

  PathsToScan:= ResolveConsumerDbs(AArgs);
  for DbPath in PathsToScan do
    if not TFile.Exists(DbPath) then
    begin
      Writeln('ERROR: database not found: ', DbPath);
      Writeln('Run "drag-lint index <path>" first.');
      Exit (2 );
    end;

  { v156 TS-N: --place narrows the places; each match remembers the place of its database (path|line|col key, the near filter reorders). }
  var TextPlaces: TSearchPlaces;
  if not ParsePlaces(AArgs.Place, TextPlaces) then
  begin
    Writeln(ErrOutput, PlaceUsageError);
    Exit(2);
  end;
  var PlaceKeys: TArray<string>:= nil;
  var PlaceVals: TArray<string>:= nil;
  SetLength(AllMatches, 0);
  SetLength(AllHops, 0);
  SeedFound:= False;
  var Shadow: ICopyShadow:= LoadShadow(PathsToScan); { 1.67 COND-READ }
  var Libraries: TArray<string>:= LibrariesOfRun(AArgs);
  for DbPath in PathsToScan do
  begin
    if PlaceOfDb(DbPath, Libraries) not in TextPlaces then Continue; { v156 TS-N }
    var RoOk: Boolean;
    Store:= OpenReadOnlyStore(DbPath, RoOk);
    if not RoOk then
    begin
      if StaleDbRefusesRun(AArgs, 'query --text', DbPath) then Exit(2);
      Continue; { manifest-resolved: stale DB reported, scan the rest }
    end;
    NearMap:= nil;
    if NearOn then
    begin
      NearMap:= CollectNearHops(Store, AArgs, Hops, NearStatus, NearErr);
      if NearStatus = 2 then
      begin
        NearMap.Free;
        Writeln(NearErr);
        Exit(2);
      end;
      if NearStatus = 1 then { seed lives in another scanned DB }
      begin
        NearMap.Free;
        Continue;
      end;
      SeedFound:= True;
    end;
    try
      Matches:= Store.SearchText(AArgs.TextQuery, Mode, AArgs.TextSource, FetchLim, AArgs.Kind);
      for M in Matches do
      begin
        if Shadow.Drops(DbPath, M.FilePath) then Continue; { 1.67 COND-READ: the copy holds the same text }
        SetLength(AllMatches, Length(AllMatches) + 1);
        AllMatches[High(AllMatches)]:= M;
        PlaceKeys:= PlaceKeys + [Format('%s|%d|%d|%s', [M.FilePath, M.StartLine, M.StartCol, M.Text])]; { v156 TS-N }
        PlaceVals:= PlaceVals + [PlaceName(PlaceOfDb(DbPath, Libraries))];
        if NearOn then
        begin
          OwnerKey:= if M.OwnerName <> '' then M.OwnerName else M.EnclosingQName;
          if not NearMap.TryGetValue(OwnerKey, HopOf) then HopOf:= OutsideHood;
          SetLength(AllHops, Length(AllHops) + 1);
          AllHops[High(AllHops)]:= HopOf;
        end;
      end;
    finally
      NearMap.Free;
    end; // try
  end;
  if NearOn then
  begin
    if not SeedFound then
    begin
      Writeln('ERROR: --near symbol not found in the scanned index: ', AArgs.NearQName);
      Exit(2);
    end;
    ApplyNearFilter(AllMatches, AllHops, Hops, AArgs.NearBoost);
  end;
  { v156 TS-N: the repository place's rows (a --near run keeps to the code's neighbourhood, so it has none), then
    project rows, repository rows, library rows -- today's order inside a place. }
  var RepoMatches: TArray<TStringLitMatch>:= nil;
  if (spRepository in TextPlaces) and not NearOn then
    RepoMatches:= RepoTextRows(PathsToScan, AArgs.TextQuery, Mode, AArgs.TextSource, AArgs.Kind, FetchLim);
  var MatchPlaces: TArray<string>;
  SetLength(MatchPlaces, Length(AllMatches) + Length(RepoMatches));
  for I:= 0 to High(AllMatches) do
  begin
    MatchPlaces[I]:= PlaceName(spProject);
    for var PK:= 0 to High(PlaceKeys) do
      if PlaceKeys[PK] = Format('%s|%d|%d|%s', [AllMatches[I].FilePath, AllMatches[I].StartLine, AllMatches[I].StartCol, AllMatches[I].Text]) then
        MatchPlaces[I]:= PlaceVals[PK];
  end;
  var RepoPlaceName: string:= PlaceName(spRepository);
  for I:= 0 to High(RepoMatches) do MatchPlaces[Length(AllMatches) + I]:= RepoPlaceName;
  AllMatches:= AllMatches + RepoMatches;
  var TextOrder: TArray<Integer>:= PlaceSortOrder(MatchPlaces);
  var OrderedMatches: TArray<TStringLitMatch>;
  var OrderedPlaces: TArray<string>;
  var OrderedHops: TArray<Integer>;
  SetLength(OrderedMatches, Length(TextOrder));
  SetLength(OrderedPlaces, Length(TextOrder));
  SetLength(OrderedHops, Length(AllHops));
  for I:= 0 to High(TextOrder) do
  begin
    OrderedMatches[I]:= AllMatches[TextOrder[I]];
    OrderedPlaces[I]:= MatchPlaces[TextOrder[I]];
    if NearOn then OrderedHops[I]:= AllHops[TextOrder[I]];
  end;
  AllMatches:= OrderedMatches;
  MatchPlaces:= OrderedPlaces;
  if NearOn then AllHops:= OrderedHops;
  Omitted:= Max(0, Length(AllMatches) - Lim);
  if Omitted > 0 then SetLength(AllMatches, Lim);
  PrintPlaceNotes(PathsToScan, TextPlaces, AArgs.ProjectPath, Length(RepoMatches) > 0, True, AArgs.Quiet); { stderr first }

  if AArgs.AsJson then
  begin
    JArr:= TJSONArray.Create;
    try
      for I:= 0 to High(AllMatches) do
      begin
        M:= AllMatches[I];
        JObj:= TJSONObject.Create;
        JObj.AddPair('file_path', M.FilePath );
        JObj.AddPair('start_line', TJSONNumber.Create(M.StartLine));
        JObj.AddPair('start_col' , TJSONNumber.Create(M.StartCol ));
        JObj.AddPair('source'    , M.Source        );
        JObj.AddPair('kind'      , M.Kind          );
        JObj.AddPair('owner_name', M.OwnerName     );
        JObj.AddPair('text'      , M.Text          );
        JObj.AddPair('enclosing' , M.EnclosingQName);
        if NearOn then
          if AllHops[I] >= 0 then JObj.AddPair('hop', TJSONNumber.Create(AllHops[I]))
          else JObj.AddPair('hop', TJSONNull.Create);
        JObj.AddPair('place', MatchPlaces[I]); { v156 TS-N }
        JArr.AddElement(JObj);
      end;
      Writeln(JsonDocText(JArr));
    finally
      JArr.Free;
    end; // try
  end // if
  else
  begin
    for I:= 0 to High(AllMatches) do
    begin
      M:= AllMatches[I];
      HopTag:= '';
      if NearOn and (AllHops[I] >= 0) then HopTag:= '  hop=' + IntToStr(AllHops[I]);
      EnclTag:= if M.EnclosingQName <> '' then '  -> ' + M.EnclosingQName else '';
      Writeln(Format('%s:%d:%d  [%s/%s]  %s%s%s place=%s', [M.FilePath, M.StartLine, M.StartCol, M.Source, M.Kind, M.Text, EnclTag, HopTag, MatchPlaces[I]])); { v156 TS-N: place appended }
    end;
    Writeln(Format('%d match(es)', [Length(AllMatches)]));
  end;
  ReportCap(Omitted, Lim, True, '--limit', Lim * 2, nil, AArgs.AsJson);
  if Length(AllMatches) > 0 then
  begin
    TextChars:= 0;
    SetLength(UsagePaths, Length(AllMatches));
    for var K:= 0 to High(AllMatches) do
    begin
      UsagePaths[K]:= AllMatches[K].FilePath;
      Inc(TextChars, Length(AllMatches[K].FilePath) + Length(AllMatches[K].Text) + Length(AllMatches[K].EnclosingQName));
    end;
    LogReaderUsage('query', PathsToScan[0], (TextChars + USAGE_BYTES_PER_TOKEN - 1) div USAGE_BYTES_PER_TOKEN, UsagePaths);
  end;
  Result:= if Length(AllMatches) > 0 then 0 else 1;
end; // function

{ INBOX converter-editor-phase-g 2.5, product half. Puts the rows declared by
  AFramework's units first, when -- and only when -- the run's project told us
  which framework that is (ResolveFrameworkContextDb; '' means it did not).

  REORDERS, NEVER FILTERS. The tie stays visible: `--name TEdit` still returns
  both TEdits and still lets a consumer report "2 classes carry that name". All
  that changes is which one a caller taking the FIRST row gets -- and taking the
  first row is what every consumer does, which is why an arbitrary
  ORDER BY qualified_name handed VCL projects the FMX declaration.

  Three ranks, and the middle one is the point: a unit outside both GUI
  namespaces is SHARED ground -- System.*, Winapi.*, Data.*, the project's own
  units, an undotted legacy unit -- not a competing answer, so it must not be
  pushed behind the preferred framework, only ahead of the rejected one. The
  three-way split comes straight from IsGuiFrameworkPrefix, which is the single
  place that knows the pair.

  STABLE within each rank, so the existing total ordering (and every test that
  pins it) survives untouched wherever the framework does not discriminate. }
procedure PreferFrameworkFirst(const AFramework: string; var ASymbols: TArray<TSymbol>; var APaths: TArray<string>);
var
  Rank    : Integer;
  i       : Integer;
  Seg     : string ;
  R       : Integer;
  OutSyms : TArray<TSymbol>;
  OutPaths: TArray<string> ;
  Lockstep: Boolean;
begin
  if (AFramework = '') or (Length(ASymbols) < 2) then Exit;
  Lockstep:= Length(APaths) = Length(ASymbols);
  SetLength(OutSyms , 0);
  SetLength(OutPaths, 0);
  for Rank:= 0 to 2 do
    for i:= 0 to High(ASymbols) do
    begin
      Seg:= UnitFrameworkPrefix(DeclaringUnitOfQName(ASymbols[i].QualifiedName));
      if      SameText(Seg, AFramework)  then R:= 0
      else if IsGuiFrameworkPrefix(Seg)  then R:= 2
      else                                    R:= 1;
      if R <> Rank then Continue;
      OutSyms:= OutSyms + [ASymbols[i]];
      if Lockstep then OutPaths:= OutPaths + [APaths[i]];
    end;
  ASymbols:= OutSyms;
  if Lockstep then APaths:= OutPaths;
end; // procedure


/// <summary>drag-lint query --concept: ranked BM25 search over identifier words
/// (camelCase split) and doc-comment prose, for the "I know what it does, not
/// what it is called" question.</summary>
/// <param name="AArgs">Parsed CLI args. ConceptQuery is the free-text words;
/// Limit caps the hits (default 20); Kind optionally filters (comma-separated);
/// AsJson selects JSON output.</param>
/// <returns>0 when there were hits; 1 when none; 2 on a usage error or an
/// unreadable --db; 3 when the index has no concept-search table yet
/// (ConceptSearchReady False) -- a one-line note goes to stderr.</returns>
/// <remarks>Read-only. Searches the first resolved DB only. Score is -bm25 over
/// (tokens 3, summary 2, remarks 1); larger ranks first.</remarks>
function DoQueryConcept(const AArgs: TArgs): Integer;
const
  CONCEPT_DEFAULT_LIMIT  = 20;
  CONCEPT_EXIT_NOT_READY = 3;
var
  PathsToScan: TArray<string>;
  DbPath     : string        ;
  Store      : ISymbolStore  ;
  Lim        : Integer       ;
  Hits       : TArray<TConceptHit>;
  H          : TConceptHit   ;
  AllCount   : Integer       ;
  Rank       : Integer       ;
  RoOk       : Boolean       ;
  JRoot      : TJSONObject   ;
  JArr       : TJSONArray    ;
  JObj       : TJSONObject   ;
  JMatched   : TJSONArray    ;
  Col        : string        ;
  RepoQuery  : TConceptRepoQuery;
  RepoExit   : Integer       ;
begin
  if not ExplicitDbsExist(AArgs, 'query --concept') then Exit(2);
  if Trim(AArgs.ConceptQuery) = '' then
  begin
    Writeln('ERROR: query --concept requires words');
    Exit(2);
  end;
  Lim:= if AArgs.Limit > 0 then AArgs.Limit else CONCEPT_DEFAULT_LIMIT;
  PathsToScan:= ResolveConsumerDbs(AArgs);
  if (Length(PathsToScan) = 0) or not TFile.Exists(PathsToScan[0]) then
  begin
    Writeln('ERROR: database not found; pass --db <file.sqlite> (run "drag-lint index <path>" first).');
    Exit(2);
  end;
  DbPath:= PathsToScan[0];
  Store:= OpenReadOnlyStore(DbPath, RoOk);
  if not RoOk then
  begin
    StaleDbRefusesRun(AArgs, 'query --concept', DbPath);
    Exit(2);
  end;
  { 1.56 FRAME-1 (lane CON-Q): the field-repository copy in the index answers first when it takes the request;
    the scaffold never does, so the identifier / doc-prose search below runs as before. }
  RepoQuery:= Default(TConceptRepoQuery);
  RepoQuery.DbPath:= DbPath;
  RepoQuery.Words:= AArgs.ConceptQuery;
  RepoQuery.Kinds:= AArgs.Kind;
  RepoQuery.Limit:= Lim;
  RepoQuery.AsJson:= AArgs.AsJson;
  RepoQuery.OtherDbs:= Copy(PathsToScan, 1); { v156 CON-Q: the library index is one of the other resolved databases }
  RepoQuery.ProjectFile:= AArgs.ProjectPath; { v156 CON-Q: named in the refresh command of the stale-copy note }
  if TryRunConceptRepoQuery(RepoQuery, RepoExit) then Exit(RepoExit);
  if not Store.ConceptSearchReady then
  begin
    Writeln(ErrOutput, 'note: this index has no concept-search table yet; run "drag-lint index" on it once -- it backfills from the existing rows, no re-parse.');
    Exit(CONCEPT_EXIT_NOT_READY);
  end;
  Hits:= Store.SearchConcept(AArgs.ConceptQuery, Lim, AArgs.Kind);
  AllCount:= 0;
  for H in Hits do if H.AllTerms then Inc(AllCount);
  if AArgs.AsJson then
  begin
    JRoot:= TJSONObject.Create;
    try
      JRoot.AddPair('query', AArgs.ConceptQuery);
      JRoot.AddPair('count', TJSONNumber.Create(Length(Hits)));
      JRoot.AddPair('allTermsCount', TJSONNumber.Create(AllCount));
      JArr:= TJSONArray.Create;
      JRoot.AddPair('hits', JArr);
      Rank:= 0;
      for H in Hits do
      begin
        Inc(Rank);
        JObj:= TJSONObject.Create;
        JObj.AddPair('rank', TJSONNumber.Create(Rank));
        JObj.AddPair('qname', H.QualifiedName);
        JObj.AddPair('kind', H.Kind);
        JObj.AddPair('file', H.FilePath);
        JObj.AddPair('line', TJSONNumber.Create(H.Line));
        JObj.AddPair('score', TJSONNumber.Create(H.Score));
        JMatched:= TJSONArray.Create;
        for Col in H.Matched.Split([',']) do if Col <> '' then JMatched.Add(Col);
        JObj.AddPair('matched', JMatched);
        JObj.AddPair('allTerms', TJSONBool.Create(H.AllTerms));
        JArr.AddElement(JObj);
      end;
      Writeln(JRoot.ToJSON);
    finally
      JRoot.Free;
    end; // try
  end // if
  else
  begin
    Writeln(Format('concept "%s": %d hit(s) (%d match every word)', [AArgs.ConceptQuery, Length(Hits), AllCount]));
    Rank:= 0;
    for H in Hits do
    begin
      Inc(Rank);
      Writeln(Format('  %d  %.2f  %-10s %s   %s:%d   [%s]', [Rank, H.Score, H.Kind, H.QualifiedName, H.FilePath, H.Line, H.Matched]));
    end;
  end;
  Result:= if Length(Hits) > 0 then 0 else 1;
end; // function

{ ---------------------------------------------------------------------------
  query --name-like <term> -- substring search over symbol NAMES.

  THE SHAPE OF QUESTION THIS ANSWERS
    Every other drag-lint query assumes you already know the identifier. This
    is the one that gets you TO it. The case it was filed for: "does this
    Delphi install have anything that can rasterise an SVG?" -- asked by
    someone who does not yet know the answer is called TSkSvgBrush.

    `query --name SVG` returned two rows, both literally NAMED `SVG`, because
    the fuzzy fallback is EDIT-DISTANCE shaped, not substring shaped: `SVG`
    cannot fuzzy-match `TSkSvgBrush`, which is four times longer. And
    `query --text` searches string LITERALS, not identifiers -- correct
    behaviour, wrong question. So the fallback was grep over the RTL and
    DevExpress trees, which is exactly what this index exists to prevent.

  IT IS A SEPARATE FLAG ON PURPOSE
    Quietly turning `--name` into a substring search would change what every
    existing caller gets back, the IDE plugin included. `--name` keeps its
    contract; discovery gets its own flag.

  THE SLOW CASE IS ANNOUNCED, NOT HIDDEN
    Under three characters there is no trigram to drive the search, so it
    degrades to a full scan -- ~19 s on a 3.3 GB library index. The user is
    told, on stderr, rather than left wondering why a two-letter query hung.
  --------------------------------------------------------------------------- }

/// <summary>drag-lint query --name-like: case-insensitive SUBSTRING search over
/// symbol names, ordered shortest-name-first so the most likely answer to a
/// discovery question comes out on top.</summary>
/// <param name="AArgs">Parsed CLI args. NameLike is the search term; Kind
/// optionally filters (comma-separated, e.g. "class,interface"); Limit caps the
/// result set (default 50); AsJson or Format='json' selects JSON.</param>
/// <returns>0 when the search ran (including when it matched nothing); 2 on a
/// usage error or an unreadable --db.</returns>
/// <remarks>Read-only. Driven by the `symbol_trigrams` table -- see
/// TSQLiteSymbolStore.FindByNameLike for why, and for the measurements.</remarks>
function DoQueryNameLike(const AArgs: TArgs): Integer;
var
  PathsToScan: TArray<string>;
  DbPath     : string        ;
  Store      : ISymbolStore  ;
  Ok         : Boolean       ;
  Found      : TArray<TSymbol>;
  All        : TArray<TSymbol>;
  AllPaths   : TArray<string> ;
  S          : TSymbol        ;
  Limit      : Integer        ;
  Term       : string         ;
begin
  if not ExplicitDbsExist(AArgs, 'query name-like') then Exit(2);
  Term:= Trim(AArgs.NameLike);
  if Term = '' then
  begin
    Writeln(ErrOutput, 'Usage: drag-lint query --name-like <substring> [--kind class,interface,...] [--limit N] [--json] --db <file.sqlite>');
    Exit(2);
  end;

  Limit:= AArgs.Limit;
  if Limit <= 0 then Limit:= 50;

  { Say it BEFORE the wait, not after. Below three characters there is no
    trigram, so this is a full table scan and on a multi-gigabyte library index
    that is tens of seconds. Stderr, so a --json consumer's document stays
    clean. }
  if Length(Term) < 3 then
    Writeln(ErrOutput, 'NOTE: "', Term, '" is shorter than 3 characters, so the trigram index cannot ',
                       'narrow it -- this falls back to a full scan and will be slow on a large index.');

  PathsToScan:= ResolveConsumerDbs(AArgs);
  if Length(PathsToScan) = 0 then
  begin
    Writeln(ErrOutput, 'ERROR: no index database resolved. Pass --db, or run "drag-lint resolve-dbs --project <x.dproj>".');
    Exit(2);
  end;
  for DbPath in PathsToScan do
    if not TFile.Exists(DbPath) then
    begin
      Writeln(ErrOutput, 'ERROR: database not found: ', DbPath);
      Exit(2);
    end;

  SetLength(All     , 0);
  SetLength(AllPaths, 0);
  var Shadow: ICopyShadow:= LoadShadow(PathsToScan); { 1.67 COND-READ }
  for DbPath in PathsToScan do
  begin
    Store:= OpenReadOnlyStore(DbPath, Ok, {AQuiet=}True);
    if (Store = nil) or (not Ok) then Continue;
    { FindByNameLike is on the concrete store rather than ISymbolStore, the same
      way FindChildSymbols is; the cast mirrors the existing call sites. }
    Found:= TSQLiteSymbolStore(Store).FindByNameLike(Term, AArgs.Kind, Limit);
    Found:= KeepSymbols(Shadow, DbPath, Store, Found); { 1.67 COND-READ }
    for S in Found do
    begin
      All     := All      + [S];
      AllPaths:= AllPaths + [Store.GetFilePath(S.FileId)];
    end;
  end;

  { Re-cap AFTER the merge. Each store was asked for at most Limit rows, so N
    databases could otherwise return N*Limit -- a cap that the user's --limit
    silently failed to mean. }
  if Length(All) > Limit then
  begin
    SetLength(All     , Limit);
    SetLength(AllPaths, Limit);
  end;

  PrintSymbols(All, AArgs.AsJson or SameText(AArgs.Format, 'json'), AllPaths,
               {AFuzzy=}False, {AMatchKind=}'substring');
  if not (AArgs.AsJson or SameText(AArgs.Format, 'json')) then
  begin
    { PrintSymbols already emits its own "N match(es)" line; a second one here
      was pure duplication in the first build. Only the cap notice is added. }
    { NEVER a silent cap. }
    if Length(All) = Limit then
      Writeln(Format('-- LIMIT REACHED at %d; there may be more. Pass --limit N, or narrow with --kind.', [Limit]));
  end;
  Result:= 0;
end; // function

/// <summary>True when one of the indexed files lies under a folder (the folder scope of `query regions` without --db).</summary>
/// <param name="AStamps">The index's file rows.</param>
/// <param name="AFolderPrefix">The folder with a trailing path delimiter.</param>
/// <returns>True when a stamp's path starts with the folder, case-insensitively.</returns>
function StampsHoldFolder(const AStamps: TArray<TFileStamp>; const AFolderPrefix: string): Boolean;
begin
  Result:= False;
  for var Stamp: TFileStamp in AStamps do
    if Stamp.Path.StartsWith(AFolderPrefix, True) then Exit(True);
end;

/// <summary>1.65 ORMQ165 (T13): `query regions` -- counts (and with --list names) the indexed symbols of every
/// {$REGION} of the selected units, e.g. the DB-RAD generated regions of the ORM3 object units.</summary>
/// <param name="AArgs">--file (InFile; a path, a trailing path part or a mask; '' = every indexed Pascal
/// file), --region (RegionFilter; see RegionIdMatches), --list (WikiList), --json.</param>
/// <param name="APaths">The databases DoQuery resolved; each is opened read-only. With neither --db, --file nor --project
/// only those holding a file under the current folder are read (v240 CLIBUGS24-A; a NOTE on stderr when none does).</param>
/// <returns>0 when at least one region was reported; 1 when none matched (JSON `[]`); 2 when a stale
/// database refuses the run.</returns>
/// <remarks>Region spans are read from the files ON DISK (DRagLint.Query.Regions), symbol lines from the
/// index; a file newer than its index row gets a warning on stderr. A symbol inside nested regions counts
/// in each of them, so the total can exceed the distinct symbols. Pinned by DLTester DLT.T3s10.V165Ormq.</remarks>
function DoQueryRegions(const AArgs: TArgs; const APaths: TArray<string>): Integer;
begin
  var Regions: Integer:= 0;
  var SymTotal: Integer:= 0;
  var KeyRegions: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var KeySyms   : TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var KeyOrder  : TArray<string>:= nil;
  var JOut: TJSONArray:= nil;
  if AArgs.AsJson then JOut:= TJSONArray.Create;
  { v240 CLIBUGS24-A: with neither --db, --file nor --project the run reads only the index(es) that hold a file under the current
    folder (the manifest names every project's database; another project's regions are not this folder's). }
  var ScopeToCwd: Boolean:= (Length(AArgs.DbPaths) = 0) and (AArgs.InFile = '') and (AArgs.ProjectPath = '');
  var CwdPrefix: string:= IncludeTrailingPathDelimiter(GetCurrentDir);
  var ScopedDbs: Integer:= 0;
  var Shadow: ICopyShadow:= LoadShadow(APaths); { 1.67 COND-READ }
  try
    for var DbPath: string in APaths do
    begin
      var RoOk: Boolean;
      var Store: ISymbolStore:= OpenReadOnlyStore(DbPath, RoOk);
      if not RoOk then
      begin
        if StaleDbRefusesRun(AArgs, 'query', DbPath) then Exit(2);
        Continue;
      end;
      var Stamps: TArray<TFileStamp>:= Store.GetAllFileStamps;
      if ScopeToCwd and not StampsHoldFolder(Stamps, CwdPrefix) then Continue; { v240 CLIBUGS24-A: another project's index }
      Inc(ScopedDbs);
      for var Stamp: TFileStamp in Stamps do
      begin
        if not RegionFileMatches(Stamp.Path, AArgs.InFile) then Continue;
        if Shadow.Drops(DbPath, Stamp.Path) then Continue; { 1.67 COND-READ: the project copy counts its regions }
        var Spans: TArray<TRegionSpan>:= FindRegionsInFile(Stamp.Path);
        if Length(Spans) = 0 then Continue;
        if TFile.Exists(Stamp.Path) and (DateTimeToUnix(TFile.GetLastWriteTimeUtc(Stamp.Path)) > Stamp.MTimeUnix) then
          Writeln(ErrOutput, Format('WARNING: %s changed after it was indexed; region spans come from the file, ' +
            'symbol lines from the index -- reindex for exact counts.', [Stamp.Path]));
        var Syms: TArray<TSymbol>:= Store.FindSymbolsByFile(Stamp.Path);
        for var Span: TRegionSpan in Spans do
        begin
          if not RegionIdMatches(Span.Id, AArgs.RegionFilter) then Continue;
          var InRegion: TArray<TRegionSymbol>:= SymbolsInRegion(Span, Syms);
          var Inside: string:= EnclosingRoutine(Span, Syms);
          var Key: string:= RegionKey(Span.Id);
          Inc(Regions);
          Inc(SymTotal, Length(InRegion));
          if not KeyRegions.ContainsKey(Key) then KeyOrder:= KeyOrder + [Key];
          var Prev: Integer;
          if not KeyRegions.TryGetValue(Key, Prev) then Prev:= 0;
          KeyRegions.AddOrSetValue(Key, Prev + 1);
          if not KeySyms.TryGetValue(Key, Prev) then Prev:= 0;
          KeySyms.AddOrSetValue(Key, Prev + Length(InRegion));
          if AArgs.AsJson then
          begin
            var JObj: TJSONObject:= TJSONObject.Create;
            JObj.AddPair('path'        , Stamp.Path);
            JObj.AddPair('id'          , Span.Id   );
            JObj.AddPair('key'         , Key       );
            JObj.AddPair('start_line'  , TJSONNumber.Create(Span.StartLine));
            JObj.AddPair('end_line'    , TJSONNumber.Create(Span.EndLine  ));
            JObj.AddPair('depth'       , TJSONNumber.Create(Span.Depth    ));
            JObj.AddPair('symbol_count', TJSONNumber.Create(Length(InRegion)));
            if Inside <> '' then JObj.AddPair('inside', Inside);
            if AArgs.WikiList then
            begin
              var JSyms: TJSONArray:= TJSONArray.Create;
              JObj.AddPair('symbols', JSyms);
              for var RS: TRegionSymbol in InRegion do
              begin
                var JS: TJSONObject:= TJSONObject.Create;
                JS.AddPair('kind'          , RS.Kind         );
                JS.AddPair('qualified_name', RS.QualifiedName);
                JS.AddPair('line'          , TJSONNumber.Create(RS.Line));
                JS.AddPair('where'         , RS.Where        );
                JSyms.AddElement(JS);
              end;
            end;
            JOut.AddElement(JObj);
          end
          else
          begin
            var EndText: string:= if Span.EndLine > 0 then IntToStr(Span.EndLine) else '?';
            Writeln(Format('%s:%d-%s  %s  %d symbol(s)%s', [Stamp.Path, Span.StartLine, EndText, Span.Id, Length(InRegion),
              (if Inside <> '' then '  inside ' + Inside else '')]));
            if AArgs.WikiList then
              for var RS: TRegionSymbol in InRegion do
                Writeln(Format('    %-11s %s  :%d  [%s]', [RS.Kind, RS.QualifiedName, RS.Line, RS.Where]));
          end;
        end; // for Span
      end; // for Stamp
    end; // for DbPath
    if AArgs.AsJson then Writeln(JsonDocText(JOut))
    else
    begin
      if Length(KeyOrder) > 1 then
      begin
        Writeln('by region id:');
        for var K: string in KeyOrder do
          Writeln(Format('  %s: %d region(s), %d symbol(s)', [K, KeyRegions[K], KeySyms[K]]));
      end;
      Writeln(Format('%d region(s), %d symbol(s)', [Regions, SymTotal]));
    end;
  finally
    JOut.Free;
    KeySyms.Free;
    KeyRegions.Free;
  end;
  if ScopeToCwd and (ScopedDbs = 0) then
    Writeln(ErrOutput, 'NOTE: no index holds a file under the current folder (' + GetCurrentDir + '); run from the project folder, or pass --db or --file.');
  Result:= if Regions = 0 then 1 else 0;
end; // function

/// <summary>`query find-callers --qname Unit.TClass.Method` as the resolved form of `--name`.</summary>
/// <param name="pArgs">The parsed arguments of a `query` run.</param>
/// <returns>pArgs unchanged, except for find-callers with --qname and no --name: Name takes the qname and
/// Resolved is set, because only the resolved form binds a qualified name (the plain form matches bare names).</returns>
/// <remarks>GH #29 (1.66): find-callees, callgraph and impact took --qname; find-callers refused it with
/// "requires --name". Pinned by DLTester DLT.T4as5.V166Gh29.</remarks>
function FindCallersQNameAsName(const pArgs: TArgs): TArgs;
begin
  Result:= pArgs;
  if (Result.SubCommand = 'find-callers') and (Result.Name = '') and (Result.QName <> '') then
  begin
    Result.Name    := Result.QName;
    Result.Resolved:= True;
  end;
end; // function

function DoQuery(const AArgs: TArgs): Integer;
var
  Symbols       : TArray<TSymbol>                 ;
  AllSymbols    : TArray<TSymbol>                 ;
  AllPaths      : TArray<string>                  ; { v8: abs path per AllSymbols entry (own store) }
  Refs          : TArray<TReference>              ;
  AllRefs       : TArray<TReference>              ;
  DbPath        : string                          ;
  Store         : ISymbolStore                    ;
  PathsToScan   : TArray<string>                  ;
  S             : TSymbol                         ;
  EffSizeGuardMB: Integer                         ;
  Places        : TSearchPlaces                   ; { v156 TS-N: --place }
  Libraries     : TArray<string>                  ; { 2.11: the libraries of the run, whatever their file names are }
  RepoRows      : TArray<TRepoNameRow>            ; { v156 TS-N: the repository place's rows }
  PlaceKeys     : TArray<string>                  ; { v156 TS-N: Id|path of every symbol row ... }
  PlaceVals     : TArray<string>                  ; { v156 TS-N: ... and the place of the database it came from }

  { v156 TS-N: remembers the place of a symbol row (the row arrays are reordered by PreferFrameworkFirst, so the place travels by key). }
  procedure NotePlace(const pSym: TSymbol; const pPath, pDb: string);
  begin
    PlaceKeys:= PlaceKeys + [IntToStr(pSym.Id) + '|' + pPath];
    PlaceVals:= PlaceVals + [PlaceName(PlaceOfDb(pDb, Libraries))];
  end; // procedure

  { v156 TS-N: orders the rows project, repository, library (stable) and says where the repository rows go. }
  procedure PlaceOrderRows(var pSyms: TArray<TSymbol>; var pPaths: TArray<string>; out pRowPlaces: TArray<string>; out pRepoAt: Integer);
  var
    Raw, Sorted: TArray<string>;
    SortedSyms: TArray<TSymbol>;
    SortedPaths: TArray<string>;
    Perm: TArray<Integer>;
    K, J: Integer;
  begin
    SetLength(Raw, Length(pSyms));
    for K:= 0 to High(pSyms) do
    begin
      Raw[K]:= 'project';
      for J:= 0 to High(PlaceKeys) do
        if PlaceKeys[J] = IntToStr(pSyms[K].Id) + '|' + pPaths[K] then Raw[K]:= PlaceVals[J];
    end;
    Perm:= PlaceSortOrder(Raw);
    SetLength(Sorted, Length(Perm));
    SetLength(SortedSyms, Length(Perm));
    SetLength(SortedPaths, Length(Perm));
    pRepoAt:= Length(Perm);
    for K:= 0 to High(Perm) do
    begin
      Sorted[K]:= Raw[Perm[K]];
      SortedSyms[K]:= pSyms[Perm[K]];
      SortedPaths[K]:= pPaths[Perm[K]];
      if (pRepoAt = Length(Perm)) and (Sorted[K] = PlaceName(spLibrary)) then pRepoAt:= K;
    end;
    pSyms:= SortedSyms;
    pPaths:= SortedPaths;
    pRowPlaces:= Sorted;
  end; // procedure

begin
  { a typing error is answered before any database is looked for }
  if not MatchText(AArgs.SubCommand, ['', 'ancestors', 'border-links', 'descendants', 'find', 'find-callers', 'hints', 'implementors', 'regions', 'type-usage', 'typecat', 'unit-usage']) then
  begin
    Writeln('ERROR: unknown query subcommand: ', AArgs.SubCommand);
    var Typed: string:= AArgs.SubCommand; { through a local: featuregen takes a routine handed SubCommand for a sub-verb dispatcher }
    var Hint: string:= TopVerbHint(Typed);
    if Hint <> '' then Writeln(Hint);
    Exit(2);
  end;
  if (AArgs.UsagesGroup <> '') or (AArgs.SubCommand = 'border-links') then Exit(DoQueryInGroup(AArgs));
  if not ExplicitDbsExist(AArgs, 'query') then Exit(2);
  if (AArgs.ScmQuery <> '') or (AArgs.ScmPattern <> '') then Exit(DoQueryScm(AArgs)); { 2.9 SCMFIND29: DRagLint.CLI.ScmFind }
  // v0.57 Task 8: text-content search routes to its own handler.
  if AArgs.TextQuery <> '' then Exit(DoQueryText(AArgs));
  if AArgs.ConceptQuery <> '' then Exit(DoQueryConcept(AArgs));
  // substring/discovery search over NAMES (distinct from --name, whose
  // contract stays exact-plus-edit-distance-fallback).
  if AArgs.NameLike <> '' then Exit(DoQueryNameLike(AArgs));
  { query implementors (wave 150 G7): the global verb table names it, so it routes to the
    top-level implementors verb (an alias, same report and exit codes). --name is accepted as the
    target when --target/--qname is absent. Pinned by tests\query\run_query_implementors_alias.ps1. }
  if AArgs.SubCommand = 'implementors' then
  begin
    var Alias: TArgs:= AArgs;
    if (Alias.Target = '') and (Alias.QName = '') then Alias.Target:= Alias.Name;
    Exit(DoImplementors(Alias));
  end;
  // v1.7: "which of these type names does this file reference?"
  if AArgs.SubCommand = 'type-usage' then Exit(DoQueryTypeUsage(AArgs));
  // v1.8: "of a unit's exports, which does this file reference?"
  if AArgs.SubCommand = 'unit-usage' then Exit(DoQueryUnitUsage(AArgs));

  // v0.45 Task 9: resolve DB list (explicit --db or manifest-driven).
  PathsToScan:= ResolveConsumerDbs(AArgs);
  for DbPath in PathsToScan do
    if not TFile.Exists(DbPath) then
    begin
      Writeln('ERROR: database not found: ', DbPath);
      Writeln('Run "drag-lint index <path>" first.');
      Exit (2 );
    end;
  { 1.67 COND-READ: every loop below MERGES the stores' rows; a library row of a file a project index
    holds as a conditional copy is dropped (the copy answers). Empty set = unchanged answers. }
  var Shadow: ICopyShadow:= LoadShadow(PathsToScan);
  // Size guard: determine effective threshold then check each DB.
  if AArgs.SizeGuardMBSet then EffSizeGuardMB:= AArgs.SizeGuardMB
  else
  begin
    // Load manifest for sizeGuardMB setting (best-effort; ignore errors).
    EffSizeGuardMB:= 1500; // default
    try
      var SgManifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
      EffSizeGuardMB:= SgManifest.Settings.SizeGuardMB;
    except
      // ignore
    end;
  end;
  for DbPath in PathsToScan do SizeGuardCheck(DbPath, EffSizeGuardMB, AArgs.Force32);
  { Exit 1 is this verb's EMPTY answer. Every loop below skips a stale store of a
    MANIFEST-resolved list (an explicit one is refused per store by
    StaleDbRefusesRun), so a list whose every store is stale answered nothing and
    then printed "0 caller(s)" / zero hits and exited 1 -- a stale index read as
    a real empty answer. Refuse it with 2 instead. }
  if (Length(AArgs.DbPaths) = 0) and (Length(PathsToScan) > 0) and not AnyDbSchemaCurrent(PathsToScan) then
  begin
    var Empty: Integer:= 0;
    for DbPath in PathsToScan do
      if DbHoldsNoSchema(DbPath) then Inc(Empty);
    if Empty = Length(PathsToScan) then
      Writeln(ErrOutput, 'ERROR: query: no database the manifest resolved holds an index yet (an index run was stopped before it wrote anything) -- nothing was answered.')
    else
      Writeln(ErrOutput, 'ERROR: query: every database the manifest resolved is at an OLD SCHEMA -- nothing was answered.');
    Writeln(ErrOutput, (if Empty = Length(PathsToScan) then '       Build them: ' else '       Migrate them: ') + 'drag-lint index --all (manifest indexes) or index --project <file.dproj|.dpr|.dpk> --db <db>');
    Writeln(ErrOutput, '                 or: drag-lint index <dir> --db <db>              (library index)');
    Exit(2);
  end;

  SetLength(AllSymbols, 0);
  SetLength(AllRefs   , 0);

  // For find-callers we need to render with the store that owns each ref
  // (for GetFilePath). Easiest: iterate DBs, accumulate, render once we know
  // the dominant store. Or render per-db. For v0.3 minimum, just print
  // header once and concat. PrintReferences walks per-row; we pass the
  // store that owns the rows in that batch.
  if AArgs.SubCommand = 'find-callers' then
  begin
    { GH #29: --qname re-enters as the resolved --name (AArgs is const; Name is then set, so this runs once). }
    if (AArgs.Name = '') and (AArgs.QName <> '') then Exit(DoQuery(FindCallersQNameAsName(AArgs)));
    if AArgs.Name = '' then
    begin
      Writeln('ERROR: find-callers requires --name <callee> or --qname <Unit.TClass.Method>');
      Exit(2);
    end;

    { 1.65 ORMQ165 (T14): --receiver-type <mask> -- see DoFindCallersByReceiverType. }
    if AArgs.ReceiverType <> '' then Exit(DoFindCallersByReceiverType(AArgs, PathsToScan));

    // v14 (D5 T8): --resolved is a pure additive branch -- WITHOUT it, the
    // name-based path below (unchanged) still runs. With it, we resolve
    // --name to its matching target symbol(s) PER STORE and render only the
    // PRECISE callers (via call_edges), grouped by which target they resolved
    // to -- this is what fixes the name-collision noise the plain path has.
    if AArgs.Resolved then
    begin
      { v(hover bundle): the computation -- resolved call edges plus the
        callback-reach rules -- MOVED to DRagLint.Query.Callers so the LSP's
        `draglint/hoverBundle` answers from the same code instead of the IDE
        having to spawn this exe. Only the RENDERING lives here now, and it is
        unchanged: per-target headers in the text form, callbacks without one,
        and a JSON key order of
        caller_qname,file,confidence,target_qname[,line][,caller_line][,mode][,path],resolution
        with caller_line OMITTED when the enclosing symbol is unknown.
        Pinned by DLTester DLT.T4fs5.QueryCallersSharedGuard. }
      var TotalCallers:= 0;
      var CallerFiles: TArray<string>:= nil;
      var ResDfm: TArray<TDfmBinding>:= nil; { v167 DATAMOD-2 }
      var ResNamed: TArray<TNamedInString>:= nil;
      var ResTally: TResolutionTally:= Default(TResolutionTally);
      var NameKnown: Boolean:= False;  { GH #30: does ANY store declare the name? }
      var SizeNote: string:= '';       { GH #26: a unit skipped for size may hold it }
      var JOut: TJSONArray:= nil;
      if AArgs.AsJson then JOut:= TJSONArray.Create;
      try
        for DbPath in PathsToScan do
        begin
          var RoOk: Boolean;
          Store:= OpenReadOnlyStore(DbPath, RoOk);
          if not RoOk then
          begin
            if StaleDbRefusesRun(AArgs, 'query', DbPath) then Exit(2);
            Continue; { manifest-resolved: stale DB reported, scan the rest }
          end;
          if not NameKnown then NameKnown:= Length(Store.FindSymbolsByExactName(AArgs.Name)) > 0;
          if SizeNote = '' then SizeNote:= OversizeSkippedNote(Store);

          for var Row: TQueryCallerRow in CallRowsOnly(KeepCallerRows(Shadow, DbPath, ResolvedCallersForName(Store, AArgs.Name, True)), AArgs.CallsOnly) do
          begin
            if AArgs.AsJson then
            begin
              var JObj:= TJSONObject.Create;
              JObj.AddPair('caller_qname', Row.CallerQName);
              JObj.AddPair('file'        , Row.FilePath   );
              JObj.AddPair('confidence'  , Row.Confidence );
              JObj.AddPair('target_qname', Row.TargetQName);
              { C1 (2026-09-23): `line` is the SITE on every row. It used to be
                the caller routine's declaration line on the call_edges rows
                (call, property/field, enum value, parenless) and the site on
                callback rows -- one key, two meanings. The declaration line is
                kept under its own key, `caller_line`, omitted when the
                enclosing symbol is unknown. }
              if Row.CallSiteLine > 0 then JObj.AddPair('line', TJSONNumber.Create(Row.CallSiteLine));
              if Row.HasLine then JObj.AddPair('caller_line', TJSONNumber.Create(Row.Line));
              { 2026-09-16: a PROPERTY/FIELD access carries its mode; routine rows
                keep the pinned key order exactly (no key when empty). }
              if Row.Mode <> '' then JObj.AddPair('mode', Row.Mode);
              { RB-5 P1: a site that reaches the target only through the interface
                method it implements names that method; direct rows gain no key. }
              if Row.Via <> '' then
              begin
                JObj.AddPair('via'     , Row.Via    );
                JObj.AddPair('via_kind', Row.ViaKind);
                if Row.ViaEdge = 'ambiguous' then JObj.AddPair('via_edge', Row.ViaEdge);
              end;
              { XERJ item 3 (owner ruling 2026-10-28): `resolution` is the LAST key; the
                pinned key order of DLTester DLT.T4fs5.QueryCallersSharedGuard gained it on purpose. }
              { Q-RESOLVED-PATH (owner ruling D1, 2026-11-03): path is the FULL path of the caller's file, so a
                consumer can open it (file stays the bare name the diffs key on). It sits BEFORE
                resolution, which stays the LAST key. Omitted when the row has no full path. }
              { 1.68 READ168 (GitHub #24): a callback row whose site owns an ADDRESS edge says so. }
              if Row.EdgeKind <> '' then JObj.AddPair('edge', Row.EdgeKind);
              if Row.ResolvedBy <> '' then JObj.AddPair('resolved_by', Row.ResolvedBy); { 2.2 LSPS7P: lsp rows only }
              if Row.FullPath <> '' then JObj.AddPair('path', Row.FullPath);
              JObj.AddPair('resolution', Row.Resolution);
              JOut.AddElement(JObj);
            end
            else
            begin
              { The text form names the same line the JSON `line` does (C1). }
              { Q-RESOLVED-PATH (D1): the text row names the FULL path (it opens), as the JSON path. }
              var Where: string:= if Row.FullPath <> '' then Row.FullPath else Row.FilePath;
              if Row.CallSiteLine > 0 then Where:= Format('%s:%d', [Where, Row.CallSiteLine]);
              if Row.Confidence = 'callback' then
                { A callback reach is reported WITHOUT a target header -- it is a
                  reach, not a call, and the shape is what keeps the two from
                  being confused. }
                Writeln(Format('    %s  (%s)  [callback]%s', [Row.CallerQName, Where, EdgeKindSuffix(Row.EdgeKind)]))
              else
              begin
                { Header per TARGET, not per distinct name -- two OVERLOADS share
                  one qualified name and each gets its own header, exactly as the
                  inline version printed it. }
                if Row.FirstOfTarget then Writeln(Format('  %s:', [Row.TargetQName]));
                var Tag: string:= Row.Confidence;
                if Row.Mode <> '' then Tag:= Tag + ', ' + Row.Mode;
                { RB-5 P1: the via group gets one header line, its sites sit one level in. }
                if Row.ViaCount > 0 then
                  Writeln(Format('    via %s dispatch (%s): %d site(s)%s',
                    [Row.ViaKind, Row.Via, Row.ViaCount, (if Row.ViaEdge = 'ambiguous' then ' [ambiguous edge]' else '')]));
                Writeln(Format('%s%s  (%s)  [%s]%s', [(if Row.Via <> '' then '      ' else '    '), Row.CallerQName, Where, Tag, LspSuffix(Row.ResolvedBy)]));
              end;
            end;
            Inc(TotalCallers);
            CallerFiles:= CallerFiles + [Row.FilePath];
            ResTally.Add(Row.Resolution);
          end; // for Row
          { v167 DATAMOD-2: the .dfm properties that bind a component of that name, scoped to the declarations'
            .dfm files (DataSet = dmMain.qryCust). Not a call: a row of its own, confidence / resolution dfm. }
          var DeclFiles: TArray<string>:= nil;
          for var DeclSym: TSymbol in Store.FindSymbolsByExactName(AArgs.Name) do DeclFiles:= DeclFiles + [Store.GetFilePath(DeclSym.FileId)];
          ResDfm:= ResDfm + DfmEventBindingsOf((Store as TSQLiteSymbolStore).GetConnection, AArgs.Name); { 2.7 MCPCLI27: a handler's .dfm bindings }  // dl:ok query-in-loop@33ec -- REVIEWED 2026-12-24 MCPCLI27: one call per database of the scope (a handful), each a DIFFERENT store
          if Length(DeclFiles) > 0 then ResNamed:= ResNamed + NamedInStringsOf((Store as TSQLiteSymbolStore).GetConnection, AArgs.Name, DeclFiles);
          if Length(DeclFiles) > 0 then ResDfm:= ResDfm + DfmBindingsOf((Store as TSQLiteSymbolStore).GetConnection, AArgs.Name, DeclFiles);  // dl:ok query-in-loop@c301 -- REVIEWED 2026-12-05 DATAMOD-2: one DfmBindingsOf call per database of the scope (a handful), each a DIFFERENT store, scoped to the declarations of that store
        end; // for DbPath
        if AArgs.CallsOnly then ResDfm:= nil; { 2.6 CALLSONLY26: a .dfm binding is no call }
        if AArgs.CallsOnly then ResNamed:= nil;
        for var DfmIdx: Integer:= 0 to High(ResDfm) do
        begin
          var B: TDfmBinding:= ResDfm[DfmIdx];
          var Caller: string:= TPath.GetFileNameWithoutExtension(B.FilePath) + '.' + B.ObjectName;
          if AArgs.AsJson then
          begin
            var JObj:= TJSONObject.Create;
            JObj.AddPair('caller_qname', Caller);
            JObj.AddPair('file'        , ExtractFileName(B.FilePath));
            JObj.AddPair('confidence'  , DFM_BINDING_CONFIDENCE);
            JObj.AddPair('target_qname', B.TargetRoot + '.' + B.TargetName);
            JObj.AddPair('line'        , TJSONNumber.Create(B.Line));
            JObj.AddPair('mode'        , if B.IsEvent then DFM_EVENT_KIND else DFM_BINDING_MODE);
            JObj.AddPair('path'        , B.FilePath);
            JObj.AddPair('resolution'  , DFM_BINDING_CONFIDENCE);
            JOut.AddElement(JObj);
          end
          else
          begin
            if DfmIdx = 0 then Writeln('  dfm bindings:');
            Writeln('    ' + DfmBindingText(B));
          end;
        end;
        if AArgs.AsJson then
          for var Place in ResNamed do
          begin
            var JObj:= TJSONObject.Create;
            JObj.AddPair('caller_qname', Place.Holder);
            JObj.AddPair('file', ExtractFileName(Place.FilePath));
            JObj.AddPair('confidence', NAMED_IN_STRING_KIND);
            JObj.AddPair('target_qname', Place.Text);
            JObj.AddPair('line', TJSONNumber.Create(Place.Line));
            JObj.AddPair('mode', NAMED_IN_STRING_KIND);
            JObj.AddPair('path', Place.FilePath);
            JObj.AddPair('resolution', NAMED_IN_STRING_KIND);
            JOut.AddElement(JObj);
          end;
        if AArgs.AsJson then Writeln(JsonDocText(JOut))
        else if TotalCallers = 0 then Writeln('0 caller(s)')
        else Writeln(Format('%d callers (%s)', [TotalCallers, ResTally.ToText]));
        if (not AArgs.AsJson) and (Length(ResDfm) > 0) then
          Writeln(Format('dfm bindings: %d in %d .dfm file(s)', [Length(ResDfm), Length(DfmBindingFiles(ResDfm))]));
        if not AArgs.AsJson then
          for var Row in NamedInStringsText(ResNamed, '') do Writeln(Row);
        { --json kept its quiet stderr for a known name; "no symbol" is said in both forms (GH #30). }
        if (TotalCallers = 0) and (Length(ResDfm) = 0) and (Length(ResNamed) = 0) and not (AArgs.AsJson and NameKnown) then
        begin
          Writeln(ErrOutput, ZeroCallersHint(AArgs.Name, True, NameKnown));
          if (not NameKnown) and (SizeNote <> '') then Writeln(ErrOutput, SizeNote);
        end;
      finally
        JOut.Free;
      end; // try
      if TotalCallers > 0 then LogReaderUsage('find-callers', PathsToScan[0], TotalCallers * USAGE_TOKENS_PER_ROW, CallerFiles);
      Result:= if (TotalCallers = 0) and (Length(ResDfm) = 0) and (Length(ResNamed) = 0) then 1 else 0;
      Exit;
    end; // if AArgs.Resolved

    { ONE answer across every store: a single JSON array (`[]` when empty) or
      the rows of every store followed by ONE total line. Printing per store
      emitted an array per --db -- not a JSON document -- and nothing at all
      under --json when no store had a hit. }
    var TotalRefs:= 0;
    var AddressSites: Integer:= 0; { 2.6 ADDREDGE26: rows of TotalRefs that take the address }
    var EventSites: Integer:= 0; { 2.7 MCPCLI27: rows of TotalRefs that are .dfm event bindings }
    var RefFiles: TArray<string>:= nil;
    var PlainDfm: TArray<TDfmBinding>:= nil; { v167 DATAMOD-2 }
    var PlainNamed: TArray<TNamedInString>:= nil;
    var RefTally: TResolutionTally:= Default(TResolutionTally);
    var NameKnown: Boolean:= False;  { GH #30: as in the --resolved branch }
    var SizeNote: string:= '';       { GH #26 }
    var JRefs: TJSONArray:= nil;
    if AArgs.AsJson then JRefs:= TJSONArray.Create;
    try
      for DbPath in PathsToScan do
      begin
        var RoOk: Boolean;
        Store:= OpenReadOnlyStore(DbPath, RoOk);
        if not RoOk then
        begin
          if StaleDbRefusesRun(AArgs, 'query', DbPath) then Exit(2);
          Continue; { manifest-resolved: stale DB reported, scan the rest }
        end;
        if not NameKnown then NameKnown:= Length(Store.FindSymbolsByExactName(AArgs.Name)) > 0;
        if SizeNote = '' then SizeNote:= OversizeSkippedNote(Store);
        // v0.17: use context variant if --context N is provided
        Refs:= if AArgs.ContextLines > 0 then Store.FindCallersByNameWithContext(AArgs.Name, AArgs.ContextLines) else Store.FindCallersByName(AArgs.Name);
        { v156 IDX-U (INBOX-find-callers-field-write-sites): the plain WRITE sites of a field (refs.kind 'write') are
          part of "who touches X". DropRefsThatCannotBeCallers drops every write (it is shared with the charts), so the
          writes are read back from the same rows, minus those that hit a local variable / parameter of the enclosing
          routine (the filter it applies to reads), and merged in by position. Each row says read or write. }
        var RawRefs: TArray<TReference>:= Refs;
        Refs:= DropRefsThatCannotBeCallers(Store, Refs);
        for var Wr: TReference in RawRefs do
        begin
          if not SameText(Wr.Kind, 'write') then Continue;
          if Wr.EnclosingSymbolId > 0 then
          begin
            var Local: TSymbol:= Store.FindChildSymbolByName(Wr.EnclosingSymbolId, Wr.NameText);
            if (Local.Id > 0) and (Local.Kind in [skLocalVar, skParam, skVarDecl, skConstDecl]) then Continue;
          end;
          Refs:= Refs + [Wr];
        end;
        { 1.71 IDORDER: the files in the order the store answered them (by path), never by row id }
        var FileRank: TDictionary<Int64, Integer>:= TDictionary<Int64, Integer>.Create;
        try
        for var Raw: TReference in RawRefs do FileRank.TryAdd(Raw.FileId, FileRank.Count);
        TArray.Sort<TReference>(Refs, TComparer<TReference>.Construct(
          function(const L, R: TReference): Integer
          begin
            Result:= CompareValue(FileRank[L.FileId], FileRank[R.FileId]);
            if Result = 0 then Result:= CompareValue(L.StartLine, R.StartLine);
            if Result = 0 then Result:= CompareValue(L.StartCol, R.StartCol);
          end));
        finally
          FileRank.Free;
        end;
        Refs:= CollapseRefsAtSameSite(Refs); { one row per call site -- see the note on the function }
        Refs:= CallRefsOnly(KeepRefs(Shadow, DbPath, Store, Refs), AArgs.CallsOnly); { 1.67 COND-READ; 2.6 --calls-only }
        if AArgs.AsJson then AppendReferencesJson(Store, Refs, JRefs)
        else
          for var Rf: TReference in Refs do
          begin
            Writeln(Format('%s:%d:%d  %s%s%s%s%s', [Store.GetFilePath(Rf.FileId), Rf.StartLine, Rf.StartCol, Rf.NameText, ResolutionSuffix(Rf.Resolution), EdgeKindSuffix(Rf.EdgeKind), LspSuffix(Rf.ResolvedBy),
              if SameText(Rf.Kind, 'write') or SameText(Rf.Kind, 'read') then '  [' + LowerCase(Rf.Kind) + ']'
              else if MatchText(Rf.AccessMode, ['read', 'write', 'readwrite', 'var']) then '  [' + LowerCase(Rf.AccessMode) + ']'
              else if SameText(Rf.Kind, DFM_EVENT_KIND) then '  [' + DFM_EVENT_KIND + ']' else '']));
            if Rf.ContextText <> '' then Writeln('  ' + StringReplace(Rf.ContextText, sLineBreak, sLineBreak + '  ', [rfReplaceAll]));
            RefTally.Add(Rf.Resolution);
          end;
        Inc(TotalRefs, Length(Refs));
        for var Rf: TReference in Refs do
        begin
          RefFiles:= RefFiles + [Store.GetFilePath(Rf.FileId)];
          if Rf.EdgeKind <> '' then Inc(AddressSites);
          if SameText(Rf.Kind, DFM_EVENT_KIND) then Inc(EventSites);
        end;
        { v167 DATAMOD-2: the .dfm properties that bind a component of that name (DataSet = dmMain.qryCust), every
          component so named (the plain form is name-based); kind dfm_binding, after the code rows. }
        var StoreDfm: TArray<TDfmBinding>:= DfmBindingsOf((Store as TSQLiteSymbolStore).GetConnection, AArgs.Name, nil);  // dl:ok query-in-loop@232a -- REVIEWED 2026-12-05 DATAMOD-2: one DfmBindingsOf call per database of the scope (a handful), each a DIFFERENT store; the refs lookups beside it run per database the same way
        if AArgs.CallsOnly then StoreDfm:= nil; { nor is it one here }
        if AArgs.AsJson then
          for var B: TDfmBinding in StoreDfm do
          begin
            var JObj: TJSONObject:= TJSONObject.Create;
            JObj.AddPair('id', TJSONNumber.Create(0));
            JObj.AddPair('kind', DFM_BINDING_KIND);
            JObj.AddPair('name_text', B.ValueText);
            JObj.AddPair('file_path', B.FilePath);
            JObj.AddPair('start_line', TJSONNumber.Create(B.Line));
            JObj.AddPair('start_col', TJSONNumber.Create(B.Col));
            JObj.AddPair('end_line', TJSONNumber.Create(B.Line));
            JObj.AddPair('end_col', TJSONNumber.Create(B.Col + Length(B.PropName)));
            JObj.AddPair('object', B.ObjectName);
            JObj.AddPair('property', B.PropName);
            JObj.AddPair('target_dfm', B.TargetDfm);
            JRefs.AddElement(JObj);
          end;
        PlainDfm:= PlainDfm + StoreDfm;
        if not AArgs.CallsOnly then PlainNamed:= PlainNamed + NamedInStringsOf((Store as TSQLiteSymbolStore).GetConnection, AArgs.Name, nil);
      end; // for
      if AArgs.AsJson then
        for var Place in PlainNamed do
        begin
          var JObj: TJSONObject:= TJSONObject.Create;
          JObj.AddPair('id', TJSONNumber.Create(0));
          JObj.AddPair('kind', NAMED_IN_STRING_KIND);
          JObj.AddPair('name_text', Place.Text);
          JObj.AddPair('file_path', Place.FilePath);
          JObj.AddPair('start_line', TJSONNumber.Create(Place.Line));
          JObj.AddPair('start_col', TJSONNumber.Create(Place.Col));
          JObj.AddPair('end_line', TJSONNumber.Create(Place.Line));
          JObj.AddPair('end_col', TJSONNumber.Create(Place.Col + Place.Text.Length + 1));
          JObj.AddPair('holder', Place.Holder);
          JRefs.AddElement(JObj);
        end;
      if AArgs.AsJson then Writeln(JsonDocText(JRefs))
      else
      begin
        Writeln(Format('%d caller(s)%s%s%s', [TotalRefs, (if RefTally.ToText <> '' then ' (' + RefTally.ToText + ')' else ''),
          (if AddressSites > 0 then Format(', address sites, not calls: %d', [AddressSites]) else ''),
          (if EventSites > 0 then Format(', .dfm event bindings, not calls: %d', [EventSites]) else '')]));
        if Length(PlainDfm) > 0 then
        begin
          Writeln(Format('dfm bindings: %d in %d .dfm file(s)', [Length(PlainDfm), Length(DfmBindingFiles(PlainDfm))]));
          for var B: TDfmBinding in PlainDfm do
            Writeln(Format('%s:%d:%d  %s.%s = %s  [%s]', [B.FilePath, B.Line, B.Col, B.ObjectName, B.PropName, B.ValueText,
              DFM_BINDING_CONFIDENCE]));
        end
        else if (TotalRefs = 0) and (Length(PlainNamed) = 0) then
          Writeln(ErrOutput, ZeroCallersHint(AArgs.Name, False, NameKnown));
        for var Row in NamedInStringsText(PlainNamed, '') do Writeln(Row);
      end;
      if (TotalRefs = 0) and (Length(PlainDfm) = 0) and (Length(PlainNamed) = 0) and not NameKnown then
      begin
        if AArgs.AsJson then Writeln(ErrOutput, ZeroCallersHint(AArgs.Name, False, False)); { GH #30: said in both forms }
        if SizeNote <> '' then Writeln(ErrOutput, SizeNote);
      end;
    finally
      JRefs.Free;
    end; // try
    if TotalRefs > 0 then LogReaderUsage('find-callers', PathsToScan[0], TotalRefs * USAGE_TOKENS_PER_ROW, RefFiles);
    Result:= if (TotalRefs = 0) and (Length(PlainDfm) = 0) and (Length(PlainNamed) = 0) then 1 else 0;
    Exit;
  end; // if

  if AArgs.SubCommand = 'hints' then
  begin
    Result:= DoQueryHints(AArgs);
    Exit;
  end;

  if AArgs.SubCommand = 'regions' then  { 1.65 ORMQ165 (T13) }
  begin
    Result:= DoQueryRegions(AArgs, PathsToScan);
    Exit;
  end;

  if AArgs.SubCommand = 'find' then
  begin
    Result:= DoQueryFind(AArgs);
    Exit;
  end;

  // v11 (M1): transitive type ancestry. `--name T` lists T's resolved ancestor
  // closure; adding `--of A` reports whether T descends from / implements A.
  if AArgs.SubCommand = 'ancestors' then
  begin
    if AArgs.Name = '' then
    begin
      Writeln('ERROR: query ancestors requires --name <type>');
      Exit (2 );
    end;
    for DbPath in PathsToScan do
    begin
      var RoOk: Boolean;
      Store:= OpenReadOnlyStore(DbPath, RoOk);
      if not RoOk then
      begin
        if StaleDbRefusesRun(AArgs, 'query', DbPath) then Exit(2);
        Continue; { manifest-resolved: stale DB reported, scan the rest }
      end;
      var StartId : Int64:= 0   ;
      var StartKind: string:= '';
      var StartShown: string:= AArgs.Name; { v23 (G8): the root's own header, name<params> }
      for S in Store.FindSymbolsByExactName(AArgs.Name) do
        if S.Kind in [skClass, skInterface, skRecord] then
        begin
          StartId   := S.Id;
          StartKind := S.Kind.ToText;
          StartShown:= S.DisplayName;
          Break;
        end;
      if StartId <= 0 then Continue; { try the next DB }

      if AArgs.OfName <> '' then
      begin
        var IsDesc:= Store.IsDescendantOf     (AArgs.Name, AArgs.OfName, 0);
        var Impl  := Store.ImplementsInterface(AArgs.Name, AArgs.OfName, 0);
        if AArgs.AsJson then
        begin
          var JO:= TJSONObject.Create;
          try
            JO.AddPair('name', AArgs.Name  );
            JO.AddPair('of'  , AArgs.OfName);
            JO.AddPair('is_descendant', TJSONBool.Create(IsDesc));
            JO.AddPair('implements'   , TJSONBool.Create(Impl  ));
            Writeln(JsonDocText(JO));
          finally JO.Free; end;
        end
        else Writeln(Format('%s descends %s: %s; implements: %s', [AArgs.Name, AArgs.OfName, BoolToStr(IsDesc, True), BoolToStr(Impl, True)]));
        Exit(0);
      end; // if

      var Ancs:= Store.GetTransitiveAncestors(StartId);
      if AArgs.AsJson then
      begin
        var JO:= TJSONObject.Create;
        try
          JO.AddPair('name', AArgs.Name);
          JO.AddPair('kind', StartKind);
          var Arr:= TJSONArray.Create;
          for var A in Ancs do
          begin
            var AO:= TJSONObject.Create;
            AO.AddPair('name' , A.Name);
            AO.AddPair('kind' , A.Kind);
            AO.AddPair('resolved', TJSONBool.Create(A.Resolved));
            { ADDITIVE: '' on every ordinary edge; the TARGET class name when
              this row is a late-resolved TYPE ALIAS. `--of` matches both. }
            AO.AddPair('resolved_name', A.ResolvedName);
            { ADDITIVE (v23 sweep): the instantiation's arguments as WRITTEN on
              the edge (TObjectList<TPlain> -> 'TPlain'); '' on a plain edge.
              The text branch below already folds this into an unresolved
              row's display; JSON consumers had no way to see it. }
            AO.AddPair('type_args', A.TypeArgs);
            Arr.AddElement(AO);
          end;
          JO.AddPair('ancestors', Arr);
          Writeln(JsonDocText(JO));
        finally JO.Free; end;
      end // if
      else
      begin
        Writeln(StartShown, ' ancestors:');
        for var A in Ancs do
        begin
          { v23 (spec G8): a row shows the ancestor as DECLARED -- name<params>
            (TList<T>, TObjectList<T: class>) -- when the edge resolved to a
            symbol; an unresolved edge can only show what was WRITTEN, so it
            carries the instantiation's arguments instead (TObjectList<TPlain>).
            The JSON branch above is untouched: `name` is a match key there. }
          var Shown : string := A.Name;
          var Target: TSymbol:= Default(TSymbol);
          if A.Resolved and (A.ResolvedName = '') then Target:= Store.GetSymbolById(A.SymbolId);
          if Target.Id > 0 then Shown:= Target.DisplayName
          else if A.TypeArgs <> '' then Shown:= Shown + '<' + A.TypeArgs + '>';
          { A late-resolved TYPE ALIAS is one ancestor under two names; render
            both, or the reader cannot tell why `--of <target>` is True. }
          if A.Resolved then Writeln(Format('  %s [%s]%s', [Shown, A.Kind,
            if A.ResolvedName <> '' then ' -> ' + A.ResolvedName else '']))
          else Writeln(Format('  %s [%s] (unresolved)', [Shown, A.Kind]));
        end;
        if Length(Ancs) = 0 then Writeln('  (none)');
      end;
      Exit(0);
    end; // for DbPath

    if AArgs.AsJson then Writeln(Format('{"name":"%s","ancestors":[]}', [DRagLint.Core.Model.JsonEscape(AArgs.Name)]))
    else Writeln('type not found: ', AArgs.Name);
    Exit(1);
  end; // if

  // Reverse of ancestors: list every class that descends from --of <ancestor>.
  // Aggregates the distinct descendant names across all scanned DBs. One indexed
  // lookup per DB (type_ancestors.ancestor_name). Backs the conversion editor's
  // control-class pickers ("all TControl descendants").
  if AArgs.SubCommand = 'descendants' then
  begin
    if AArgs.OfName = '' then
    begin
      Writeln('ERROR: query descendants requires --of <ancestor>');
      Exit(2);
    end;
    { Found is read AFTER the list is freed, so it has to be captured BEFORE.
      This line used to be `if Names.Count = 0` sitting below the `finally` that
      frees Names -- an exit code chosen from released memory. It presented as a
      full 6,323-name result set returned with exit 1, reported by the converter
      team on 2026-09-09; their adapter still carries an undocumented "only exit
      2 counts as failure" workaround because of it. Pinned by
      tests\query\run_query_descendants_exitcode.ps1, which asserts BOTH the
      found and the empty case -- an unconditional Exit(0) would have destroyed
      the only signal a caller has for "no such ancestor". }
    var Found: Integer;
    var Names: TStringList:= TStringList.Create;
    try
      Names.Sorted:= True;
      Names.Duplicates:= dupIgnore;
      Names.CaseSensitive:= False;
      for DbPath in PathsToScan do
      begin
        var RoOk: Boolean;
        Store:= OpenReadOnlyStore(DbPath, RoOk);
        if not RoOk then
        begin
          if StaleDbRefusesRun(AArgs, 'query', DbPath) then Exit(2);
          Continue; { manifest-resolved: stale DB reported, scan the rest }
        end;
        for var Nm in Store.FindDescendantNames(AArgs.OfName) do
          Names.Add(Nm);
      end;
      if AArgs.AsJson then
      begin
        var JO:= TJSONObject.Create;
        try
          JO.AddPair('of', AArgs.OfName);
          var Arr:= TJSONArray.Create;
          for var Nm in Names do Arr.Add(Nm);
          JO.AddPair('descendants', Arr);
          Writeln(JsonDocText(JO));
        finally JO.Free; end;
      end
      else
      begin
        for var Nm in Names do Writeln(Nm);
        if Names.Count = 0 then Writeln('(none)');
      end;
      Found:= Names.Count;
    finally
      Names.Free;
    end;
    Result:= if Found = 0 then 1 else 0;
    Exit;
  end; // if

  // v11 (M1): resolve a type name to its broad category (intrinsic / declared /
  // alias-chased). Useful standalone and as the test surface for the resolver.
  if AArgs.SubCommand = 'typecat' then
  begin
    if AArgs.Name = '' then
    begin
      Writeln('ERROR: query typecat requires --name <type>');
      Exit (2 );
    end;
    var RoOk: Boolean;
    Store:= OpenReadOnlyStore(PathsToScan[0], RoOk);
    if not RoOk then Exit(2); // stale schema: 2 like every bad --db -- 1 is reserved for an EMPTY answer
    var Cat:= Store.ResolveTypeCategory(AArgs.Name, 0).ToText;
    if AArgs.AsJson then
    begin
      var JO:= TJSONObject.Create;
      try
        JO.AddPair('name', AArgs.Name);
        JO.AddPair('category', Cat);
        Writeln(JsonDocText(JO));
      finally JO.Free; end;
    end
    else Writeln(Format('%s: %s', [AArgs.Name, Cat]));
    Exit(0);
  end; // if

  { `query --kind <k> --all` (2026-09-28, INBOX-2026-09-24-converter-to-engine-
    list-units-and-object-leak #1): EVERY symbol of one kind -- no name, no doc
    clause, no row cap. The converter's unit picker had to use
    `query find --no-docs --kind unit`, which is a FILTER (undocumented only) and
    listed 2,103 of 5,646 library units, then `sql` with its 200-row default.
    `--all` is the existing global flag (IndexAll); here it means "all of this
    kind". FindSymbolsByKind returns nothing for a limit below 1, so MaxInt is
    the uncapped listing. }
  if AArgs.IndexAll and (AArgs.QName = '') and (AArgs.Name = '') then
  begin
    if AArgs.Kind = '' then
    begin
      Writeln('ERROR: query --all requires --kind <kind> (e.g. --kind unit)');
      Exit(2);
    end;
    for DbPath in PathsToScan do
    begin
      var RoOk: Boolean;
      Store:= OpenReadOnlyStore(DbPath, RoOk);
      if not RoOk then
      begin
        if StaleDbRefusesRun(AArgs, 'query', DbPath) then Exit(2);
        Continue; { manifest-resolved: stale DB reported, scan the rest }
      end;
      for S in KeepSymbols(Shadow, DbPath, Store, InPathOrder(Store, Store.FindSymbolsByKind(AArgs.Kind, AArgs.PublicOnly, MaxInt))) do
      begin
        SetLength(AllSymbols, Length(AllSymbols) + 1);
        AllSymbols[High(AllSymbols)]:= S;
        SetLength(AllPaths, Length(AllPaths) + 1);
        AllPaths[High(AllPaths)]:= Store.GetFilePath(S.FileId);
      end;
    end;
    PrintSymbols(AllSymbols, AArgs.AsJson, AllPaths);
    if Length(AllSymbols) = 0 then Exit(1) else Exit(0);
  end;

  if (AArgs.QName = '') and (AArgs.Name = '') then
  begin
    Writeln('ERROR: query requires --name or --qname');
    Exit(2);
  end;

  { v156 TS-N: --place <list> narrows the places; the repository place answers a --name from the copy in the project index. }
  if not ParsePlaces(AArgs.Place, Places) then
  begin
    Writeln(ErrOutput, PlaceUsageError);
    Exit(2);
  end;
  Libraries:= LibrariesOfRun(AArgs);
  RepoRows:= nil;
  if (spRepository in Places) and (AArgs.QName = '') then RepoRows:= RepoNameRows(PathsToScan, AArgs.Name, '');

  for DbPath in PathsToScan do
  begin
    if PlaceOfDb(DbPath, Libraries) not in Places then Continue; { v156 TS-N }
    var RoOk: Boolean;
    Store:= OpenReadOnlyStore(DbPath, RoOk);
    if not RoOk then
    begin
      if StaleDbRefusesRun(AArgs, 'query', DbPath) then Exit(2);
      Continue; { manifest-resolved: stale DB reported, scan the rest }
    end;
    if AArgs.QName <> '' then Symbols:= Store.FindSymbolsByQualifiedName(AArgs.QName)
    else
    begin
      Symbols:= Store.FindSymbolsByExactName(AArgs.Name);
      { INBOX 2.4, second half: `--name` used to REJECT a qualified name --
        `--name Abcbtn.TabcButtonStyle` returned [] and exit 1, so every caller
        had to know which flag a given string wanted. A bare identifier can
        never contain a dot, so a dotted --name is unambiguously a qualified
        name and there is nothing to guess. Tried only AFTER the bare lookup
        misses, so a symbol legitimately named with a dot (none today) would
        still win. }
      if (Length(Symbols) = 0) and (AArgs.Name.Contains('.')) then
        Symbols:= Store.FindSymbolsByQualifiedName(AArgs.Name);
    end;
    Symbols:= KeepSymbols(Shadow, DbPath, Store, Symbols); { 1.67 COND-READ }
    for S in Symbols do
    begin
      SetLength(AllSymbols, Length(AllSymbols) + 1);
      AllSymbols[High(AllSymbols)]:= S;
      SetLength(AllPaths, Length(AllPaths) + 1);
      AllPaths[High(AllPaths)]:= Store.GetFilePath(S.FileId);
      NotePlace(S, AllPaths[High(AllPaths)], DbPath); { v156 TS-N }
    end;
  end; // for

  { INBOX 2.4: --exact suppresses the fuzzy fallback entirely, so "no rows" means
    "no such symbol" and nothing else. The team asked for this after
    `--name TNotifyEvent` returned a local variable named `ANotifyEvent` and they
    had to filter client-side; match_kind now LABELS such a row, but a consumer
    that never wants suggestions should not have to receive and reject them. }
  if (Length(AllSymbols) = 0) and (Length(RepoRows) = 0) and (AArgs.Name <> '') and not AArgs.ExactOnly then
  begin
    // Fuzzy fallback: hit each DB, accumulate, top-K overall.
    for DbPath in PathsToScan do
    begin
      if PlaceOfDb(DbPath, Libraries) not in Places then Continue; { v156 TS-N }
      var RoOk: Boolean;
      Store:= OpenReadOnlyStore(DbPath, RoOk);
      if not RoOk then
      begin
        if StaleDbRefusesRun(AArgs, 'query', DbPath) then Exit(2);
        Continue; { manifest-resolved: stale DB reported, scan the rest }
      end;
      Symbols:= Store.FindSymbolsFuzzy(AArgs.Name, 10);
      Symbols:= KeepSymbols(Shadow, DbPath, Store, Symbols); { 1.67 COND-READ }
      for S in Symbols do
      begin
        SetLength(AllSymbols, Length(AllSymbols) + 1);
        AllSymbols[High(AllSymbols)]:= S;
        SetLength(AllPaths, Length(AllPaths) + 1);
        AllPaths[High(AllPaths)]:= Store.GetFilePath(S.FileId);
        NotePlace(S, AllPaths[High(AllPaths)], DbPath); { v156 TS-N }
      end;
    end;
    if Length(AllSymbols) > 0 then
    begin
      if not AArgs.AsJson then Writeln(Format('(no exact match for "%s" - closest matches:)', [AArgs.Name]));
      { v156 TS-N: the notes go first (stderr before the stdout document); the fuzzy rows carry their place too }
      var FuzzyPlaces: TArray<string>;
      var FuzzyRepoAt: Integer;
      PlaceOrderRows(AllSymbols, AllPaths, FuzzyPlaces, FuzzyRepoAt);
      PrintPlaceNotes(PathsToScan, Places, AArgs.ProjectPath, False, True, AArgs.Quiet);
      PrintSymbols(AllSymbols, AArgs.AsJson, AllPaths, {AFuzzy=}True, '', FuzzyPlaces);
      Exit(0);
    end;
  end; // if
  { INBOX converter-editor-phase-g 2.5: prefer the framework this run's project
    actually uses. Costs one small read-only open, and only when there is a tie
    to break at all -- a single row cannot be ordered wrong. Both halves fail
    SILENT to today's behaviour: no project context, or a project whose uses do
    not name one framework, leaves the rows exactly as the SQL ordered them. }
  if Length(AllSymbols) > 1 then
  begin
    var FwDb: string:= ResolveFrameworkContextDb(AArgs, PathsToScan);
    if FwDb <> '' then
    begin
      var FwOk: Boolean;
      var FwStore:= OpenReadOnlyStore(FwDb, FwOk);
      if FwOk and (FwStore <> nil) then
        PreferFrameworkFirst(FwStore.GuiFrameworkInUse, AllSymbols, AllPaths);
    end;
  end;
  { v156 TS-N: every row carries its place; project rows, then repository rows, then library rows; the notes go to stderr first. }
  var RowPlaces: TArray<string>;
  var RepoAt: Integer;
  PlaceOrderRows(AllSymbols, AllPaths, RowPlaces, RepoAt);
  PrintPlaceNotes(PathsToScan, Places, AArgs.ProjectPath, Length(RepoRows) > 0, True, AArgs.Quiet);
  PrintSymbols(AllSymbols, AArgs.AsJson, AllPaths, {AFuzzy=}False, '', RowPlaces, RepoRows, RepoAt);
  if (Length(AllSymbols) > 0) and (Length(PathsToScan) > 0) then
    LogReaderUsage('query', PathsToScan[0], Length(AllSymbols) * USAGE_TOKENS_PER_ROW, AllPaths);
  Result:= if Length(AllSymbols) + Length(RepoRows) = 0 then 1 else 0;
  { GH #26 (1.66): an empty answer from an index that skipped units for size says so (stderr). }
  if Result = 1 then
    for var SkDb: string in PathsToScan do
    begin
      var SkOk: Boolean;
      var SkStore: ISymbolStore:= OpenReadOnlyStore(SkDb, SkOk, {AQuiet=}True);
      { 2.14: the name is that of a unit whose file is in the index, without a symbol: that is not "there is no such unit" }
      var Mute: string:= if SkOk and (AArgs.Name <> '') then SkStore.UnreadableUnitFile(AArgs.Name) else '';
      if Mute <> '' then Writeln(ErrOutput, Format('note: the file of unit %s was found, but nothing could be read from it: %s', [AArgs.Name, Mute]));
      var SkNote: string:= if SkOk then OversizeSkippedNote(SkStore) else '';
      if SkNote <> '' then
      begin
        Writeln(ErrOutput, SkNote);
        Break;
      end;
    end;
end; // function

/// <summary>True when a library index declares the unit AName, as written or under
/// one of the default unit scopes (`SysUtils` is System.SysUtils).</summary>
/// <param name="AStore">The open library store.</param>
/// <param name="AName">The unit name from a uses clause.</param>
/// <returns>True when a unit symbol of that name exists.</returns>
function LibraryHasUnit(const AStore: ISymbolStore; const AName: string): Boolean;
const
  DEFAULT_SCOPES: array[0..10] of string = ('', 'System.', 'Vcl.', 'Winapi.', 'Data.', 'Datasnap.', 'Soap.', 'Xml.', 'Web.', 'FMX.', 'Bde.');
begin
  Result:= False;
  for var Scope: string in DEFAULT_SCOPES do
    for var S: TSymbol in AStore.FindSymbolsByExactName(Scope + AName) do
      if S.Kind = skUnit then Exit(True);
end;

/// <summary>The library half of UsagesDbForFile: no project owns AAbs, so it is a
/// library unit on the assumed platform, if what it uses says so.</summary>
/// <param name="AArgs">Parsed args; InFile and LibraryDbs are read.</param>
/// <param name="AAbs">The file, expanded.</param>
/// <param name="ALib">The library database; may be '' or missing.</param>
/// <param name="ALibHoldsFile">True when ALib holds AAbs: what it uses is not questioned.</param>
/// <param name="APlatform">The platform so far; '' assumes Win64.</param>
/// <param name="ADb">Receives ALib on 0.</param>
/// <returns>0, or 2 with the reason and what to do on stderr.</returns>
function UsagesLibraryDb(const AArgs: TArgs; const AAbs, ALib: string; ALibHoldsFile: Boolean; const APlatform: string; out ADb: string): Integer;
begin
  Result:= 2;
  ADb:= '';
  var Platform: string:= APlatform;
  if Length(AArgs.LibraryDbs) > 0 then
  begin
    if ContainsText(ALib, 'win64') then Platform:= 'Win64'
    else if ContainsText(ALib, 'win32') then Platform:= 'Win32';
  end;
  if Platform = '' then Platform:= 'Win64';
  if (ALib = '') or not TFile.Exists(ALib) then
  begin
    Writeln(ErrOutput, Format('ERROR: usages: no project lists %s and no %s library index exists to treat it as a library unit.', [AArgs.InFile, Platform]));
    Writeln(ErrOutput, '  Pass --db <project db>; resolve-dbs --project <x.dproj> prints it. Or pass --library-db <lib.sqlite>.');
    Exit;
  end;
  var RoOk: Boolean;
  var Store: ISymbolStore:= OpenReadOnlyStore(ALib, RoOk);
  if (not RoOk) or (Store = nil) then
  begin
    Writeln(ErrOutput, 'ERROR: usages: the library index cannot be read: ', ALib);
    Exit;
  end;
  var Foreign: TArray<string>:= nil;
  if not ALibHoldsFile then
    for var U: string in UnitsUsedBy(AAbs) do
      if not LibraryHasUnit(Store, U) then Foreign:= Foreign + [U];
  if Length(Foreign) > 0 then
  begin
    Writeln(ErrOutput, Format('ERROR: usages: no project lists %s, and it uses units the %s library does not have: %s.', [AArgs.InFile, Platform, string.Join(', ', Foreign)]));
    Writeln(ErrOutput, '  Which project is it part of? Pass that project''s database with --db; resolve-dbs --project <x.dproj> prints it,');
    Writeln(ErrOutput, '  and drag-lint index --project <x.dproj> creates it.');
    Exit;
  end;
  Writeln(ErrOutput, Format('usages: no project lists %s; treating it as a library unit, assumed platform %s, database %s', [AArgs.InFile, Platform, ALib]));
  ADb:= ALib;
  Result:= 0;
end; // function

/// <summary>Finds the database `usages --in F` with no --db answers from: a unit does
/// not exist by itself (owner Q2, 2026-11-04).</summary>
/// <param name="AArgs">Parsed args; InFile, CheckPlatform, LibraryDbs are read.</param>
/// <param name="ADb">Receives the database on 0.</param>
/// <returns>0 with ADb set, the choice said on stderr; 2 with what to do said on
/// stderr. The CLI cannot prompt, so every "ask" is that message and that exit.</returns>
/// <remarks>
/// <para>A project owns F when its project file names it (the folder of F and its
/// ancestors are searched), when that project's DB holds it, or when a project DB of
/// the manifest holds it. One owner with a DB answers; one owner without a DB gets
/// the index command; two owners are named and nothing is guessed.</para>
/// <para>With no owner F is a library unit on the assumed platform, which only
/// holds while everything it uses is in the library: a unit the library lacks
/// needs a project, and the message names it.</para>
/// </remarks>
function UsagesDbForFile(const AArgs: TArgs; out ADb: string): Integer;
var
  Manifest: TIndexManifest;
  HaveManifest: Boolean;
  Abs: string;
  Owners: TArray<string>;
  OwnerDbs: TArray<string>;

  procedure AddOwner(const AOwner, ADbPath: string);
  begin
    for var Have: string in OwnerDbs do
      if SameText(Have, ADbPath) then Exit;
    Owners  := Owners   + [AOwner];
    OwnerDbs:= OwnerDbs + [ADbPath];
  end;

begin
  Result:= 2;
  ADb:= '';
  Abs:= ExpandFileName(AArgs.InFile);
  if not TFile.Exists(Abs) then
  begin
    Writeln(ErrOutput, 'ERROR: usages: file not found: ', AArgs.InFile);
    Exit;
  end;
  HaveManifest:= False;
  Manifest:= Default(TIndexManifest);
  try
    Manifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    HaveManifest:= True;
  except
    on E: Exception do Writeln(ErrOutput, 'NOTE: usages: manifest not read (', E.Message, '); searching from the file''s folder only.');
  end;

  for var Proj: string in ProjectFilesNear(Abs) do
  begin
    var Db: string;
    var Claimants: TArray<string>;
    var Match: TProjectDbMatch:= ResolveOwnProjectDb(Manifest, Proj, Db, Claimants);
    var Named: Boolean:= ProjectListsFile(Proj, Abs);
    if Match = pdmAmbiguous then
    begin
      if not Named then Continue;
      ReportAmbiguousProject('usages', Proj, Claimants);
      Exit;
    end;
    if Named or (TFile.Exists(Db) and DbContainsFile(Db, Abs)) then AddOwner(Proj, Db);
  end;

  var Platform: string:= AArgs.CheckPlatform;
  if HaveManifest then
  begin
    if Platform = '' then Platform:= Manifest.Settings.DefaultPlatform;
    var LibDbs: TArray<string>:= LibrarySectionDbs(Manifest);
    var Resolver:= DRagLint.Project.Resolver.TProjectResolver.Create;
    try
      for var Cand: string in TDbSelect.Resolve(Manifest, Platform, Resolver, True) do
        if (not IsLibrarySectionDb(LibDbs, Cand)) and DbContainsFile(Cand, Abs) then AddOwner('(manifest project)', Cand);
    finally
      Resolver.Free;
    end;
  end;

  { The library's own source sits under the vendor's build projects, which nobody
    indexes: a library that holds the file outranks an owner with no index. }
  var Lib: string:= LintLibraryDb(AArgs);
  var LibHoldsFile: Boolean:= (Lib <> '') and TFile.Exists(Lib) and DbContainsFile(Lib, Abs);
  if LibHoldsFile then
  begin
    var KeptOwners: TArray<string>:= nil;
    var KeptDbs   : TArray<string>:= nil;
    for var I: Integer:= 0 to High(OwnerDbs) do
      if TFile.Exists(OwnerDbs[I]) then
      begin
        KeptOwners:= KeptOwners + [Owners[I]];
        KeptDbs   := KeptDbs    + [OwnerDbs[I]];
      end;
    Owners  := KeptOwners;
    OwnerDbs:= KeptDbs;
  end;

  if Length(OwnerDbs) > 1 then
  begin
    Writeln(ErrOutput, Format('ERROR: usages: %s belongs to %d projects; which one? Pass its database with --db:', [AArgs.InFile, Length(OwnerDbs)]));
    for var I: Integer:= 0 to High(OwnerDbs) do Writeln(ErrOutput, Format('  %s  --db "%s"', [Owners[I], OwnerDbs[I]]));
    Exit;
  end;

  if Length(OwnerDbs) = 1 then
  begin
    if not TFile.Exists(OwnerDbs[0]) then
    begin
      { C8: the file named its project, so this verb builds that project's missing index under the same limits as --project. }
      var OwnerArgs: TArgs:= AArgs;
      OwnerArgs.ProjectPath:= Owners[0];
      AutoCreateMissingProjectDb(OwnerArgs, OwnerDbs[0]);
    end;
    if not TFile.Exists(OwnerDbs[0]) then
    begin
      Writeln(ErrOutput, Format('ERROR: usages: %s belongs to project %s, which has no index yet. Create it:', [AArgs.InFile, Owners[0]]));
      Writeln(ErrOutput, Format('  drag-lint index --project "%s" --db "%s"', [Owners[0], OwnerDbs[0]]));
      Exit;
    end;
    Writeln(ErrOutput, Format('usages: project %s, database %s', [Owners[0], OwnerDbs[0]]));
    ADb:= OwnerDbs[0];
    Exit(0);
  end;

  Result:= UsagesLibraryDb(AArgs, Abs, Lib, LibHoldsFile, Platform, ADb);
end; // function

/// <summary>`usages --rw`: the users of a property or member, split into readers and
/// writers, one block per declaration. See MemberUsersForName for what is gathered.</summary>
/// <param name="AArgs">Parsed args; Name, Limit, AsJson / Format are read.</param>
/// <param name="ADbs">The databases to scan; a missing file is skipped.</param>
/// <returns>0 with any declaration or unbound site, 1 with neither (a usage answer
/// of nothing is said on stderr), 2 on an explicit stale database.</returns>
function DoUsagesReadersWriters(const AArgs: TArgs; const ADbs: TArray<string>): Integer;
const
  NOTE_DIRECTIONS = 'the whole argument of Inc/Dec, and of a var (read+write) or out (write) parameter of a RESOLVED call, is listed as a writer (arg: inc-dec, var-arg, out-arg); '
    + 'the same argument of an unresolved or ambiguous call, or inside a longer expression (F + 1, F.X, @F, F[I]), is still indexed as a read; '
    + 'a writer marked write-through assigns a member reached through this one (X.Member := ..), not this one itself, and is listed as a reader too; '
    + 'Inc/Dec of such a chain, a with body, and a cast, call or index in the chain are still indexed as reads';

  function RowsJson(const ARows: TArray<TMemberUserRow>): TJSONArray;
  begin
    Result:= TJSONArray.Create;
    for var I: Integer:= 0 to High(ARows) do
    begin
      if (AArgs.Limit > 0) and (I >= AArgs.Limit) then Break;
      var O: TJSONObject:= TJSONObject.Create;
      O.AddPair('caller'    , ARows[I].CallerQName);
      O.AddPair('path'      , ARows[I].FullPath);
      O.AddPair('line'      , TJSONNumber.Create(ARows[I].Line));
      O.AddPair('via'       , ARows[I].Via);
      O.AddPair('via_name'  , ARows[I].ViaName);
      O.AddPair('confidence', ARows[I].Confidence);
      O.AddPair('resolution', ARows[I].Resolution);
      if ARows[I].Arg <> '' then O.AddPair('arg', ARows[I].Arg);
      if ARows[I].Access <> '' then O.AddPair('access', ARows[I].Access);
      Result.AddElement(O);
    end;
  end;

  procedure WriteRows(const ATitle: string; const ARows: TArray<TMemberUserRow>);
  begin
    Writeln(Format('  %s (%d):', [ATitle, Length(ARows)]));
    for var I: Integer:= 0 to High(ARows) do
    begin
      if (AArgs.Limit > 0) and (I >= AArgs.Limit) then Break;
      Writeln(Format('    %s  (%s:%d)  [via %s %s]%s%s', [ARows[I].CallerQName, ARows[I].FullPath, ARows[I].Line, ARows[I].Via, ARows[I].ViaName,
        if ARows[I].Arg <> '' then '  [arg ' + ARows[I].Arg + ']' else '', if ARows[I].Access <> '' then '  [' + ARows[I].Access + ']' else '']));
    end;
  end;

var
  AsJson : Boolean;
  JRoot  : TJSONObject;
  JTargets: TJSONArray;
  Found  : Integer;
  Unbound: TUnboundUsers;
begin
  Result:= 0;
  AsJson:= AArgs.AsJson or SameText(AArgs.Format, 'json');
  Found:= 0;
  Unbound:= Default(TUnboundUsers);
  JRoot:= TJSONObject.Create;
  try
    JTargets:= TJSONArray.Create;
    JRoot.AddPair('name', AArgs.Name);
    JRoot.AddPair('targets', JTargets);
    var Shadow: ICopyShadow:= LoadShadow(ADbs); { 1.67 COND-READ }
    for var DbPath: string in ADbs do
    begin
      if not TFile.Exists(DbPath) then Continue;
      var RoOk: Boolean;
      var Store: ISymbolStore:= OpenReadOnlyStore(DbPath, RoOk);
      if (not RoOk) or (Store = nil) then
      begin
        if (not RoOk) and StaleDbRefusesRun(AArgs, 'usages', DbPath) then Exit(2);
        Continue;
      end;
      for var U: TMemberUsers in KeepMemberUsers(Shadow, DbPath, MemberUsersForName(Store, AArgs.Name)) do
      begin
        Inc(Found);
        { v167 DATAMOD-2: the .dfm properties that bind the declaration (DataSet = dmMain.qryCust), scoped to its own
          unit's .dfm the way `usages` scopes a qualified name; a member that is no component has none. }
        var NamedRows: TArray<TNamedInString>:= NamedInStringsOf((Store as TSQLiteSymbolStore).GetConnection, U.Target.Name, [U.FilePath]);
        var DfmRows: TArray<TDfmBinding>:= DfmBindingsOf((Store as TSQLiteSymbolStore).GetConnection, U.Target.Name, [U.FilePath]);  // dl:ok query-in-loop@0382 -- REVIEWED 2026-12-05 DATAMOD-2: one DfmBindingsOf call per declaration the name matches (a handful), each scoped to that declaration's own .dfm
        if AsJson then
        begin
          var T: TJSONObject:= TJSONObject.Create;
          T.AddPair('qname', U.Target.QualifiedName);
          T.AddPair('kind' , U.Target.Kind.ToText);
          T.AddPair('file' , U.FilePath);
          T.AddPair('line' , TJSONNumber.Create(U.Target.StartLine));
          if U.ReadAccessor <> '' then
          begin
            T.AddPair('read_accessor'     , U.ReadAccessor);
            T.AddPair('read_accessor_kind', U.ReadAccessorKind);
          end;
          if U.WriteAccessor <> '' then
          begin
            T.AddPair('write_accessor'     , U.WriteAccessor);
            T.AddPair('write_accessor_kind', U.WriteAccessorKind);
          end;
          var JBacks: TJSONArray:= TJSONArray.Create;
          for var B: string in U.BacksProperties do JBacks.Add(B);
          T.AddPair('backs_properties', JBacks);
          T.AddPair('readers', RowsJson(U.Readers));
          T.AddPair('writers', RowsJson(U.Writers));
          T.AddPair('calls'  , RowsJson(U.Calls));
          var JDfm: TJSONArray:= TJSONArray.Create;
          for var B: TDfmBinding in DfmRows do JDfm.AddElement(DfmBindingJson(B));
          T.AddPair('dfm_bindings', JDfm);
          var JNamed: TJSONArray:= TJSONArray.Create;
          for var Place in NamedRows do JNamed.AddElement(Place.ToJson);
          T.AddPair(NAMED_IN_STRINGS_KEY, JNamed);
          var JTotals: TJSONObject:= TJSONObject.Create;
          JTotals.AddPair('readers', TJSONNumber.Create(Length(U.Readers)));
          JTotals.AddPair('writers', TJSONNumber.Create(Length(U.Writers)));
          JTotals.AddPair('calls'  , TJSONNumber.Create(Length(U.Calls)));
          JTotals.AddPair('dfm_bindings', TJSONNumber.Create(Length(DfmRows)));
          T.AddPair('totals', JTotals);
          JTargets.AddElement(T);
        end
        else
        begin
          Writeln(Format('%s (%s)  %s:%d', [U.Target.QualifiedName, U.Target.Kind.ToText, U.FilePath, U.Target.StartLine]));
          if U.ReadAccessor <> '' then Writeln(Format('  read accessor: %s (%s)', [U.ReadAccessor, U.ReadAccessorKind]));
          if U.WriteAccessor <> '' then Writeln(Format('  write accessor: %s (%s)', [U.WriteAccessor, U.WriteAccessorKind]));
          for var B: string in U.BacksProperties do Writeln('  backs property: ' + B);
          WriteRows('readers', U.Readers);
          WriteRows('writers', U.Writers);
          if Length(U.Calls) > 0 then WriteRows('calls', U.Calls);
          if Length(DfmRows) > 0 then
          begin
            Writeln(Format('  dfm bindings (%d):', [Length(DfmRows)]));
            for var I: Integer:= 0 to High(DfmRows) do
            begin
              if (AArgs.Limit > 0) and (I >= AArgs.Limit) then Break;
              Writeln(Format('    %s.%s = %s  (%s:%d)', [DfmRows[I].ObjectName, DfmRows[I].PropName, DfmRows[I].ValueText,
                DfmRows[I].FilePath, DfmRows[I].Line]));
            end;
          end;
          for var Row in NamedInStringsText(NamedRows, '  ', AArgs.Limit) do Writeln(Row);
        end;
      end;
      var One: TUnboundUsers:= UnboundUsersForName(Store, AArgs.Name);
      Unbound.Reads := Unbound.Reads  + KeepRefs(Shadow, DbPath, Store, One.Reads);
      Unbound.Writes:= Unbound.Writes + KeepRefs(Shadow, DbPath, Store, One.Writes);
      Unbound.Other := Unbound.Other  + KeepRefs(Shadow, DbPath, Store, One.Other);
    end;
    var UnboundCount: Integer:= Length(Unbound.Reads) + Length(Unbound.Writes) + Length(Unbound.Other);
    if AsJson then
    begin
      var JU: TJSONObject:= TJSONObject.Create;
      JU.AddPair('reads' , TJSONNumber.Create(Length(Unbound.Reads)));
      JU.AddPair('writes', TJSONNumber.Create(Length(Unbound.Writes)));
      JU.AddPair('other' , TJSONNumber.Create(Length(Unbound.Other)));
      JRoot.AddPair('unbound', JU);
      JRoot.AddPair('note', NOTE_DIRECTIONS);
      Writeln(JsonDocText(JRoot));
    end
    else
    begin
      if UnboundCount > 0 then
        Writeln(Format('unbound name matches (not attributed to any declaration): reads %d, writes %d, other %d; a qualified name leaves them out',
          [Length(Unbound.Reads), Length(Unbound.Writes), Length(Unbound.Other)]));
      if Found > 0 then Writeln('note: ' + NOTE_DIRECTIONS);
    end;
    if (Found = 0) and (UnboundCount = 0) then
    begin
      Writeln(ErrOutput, Format('usages --rw: no declaration or reference named "%s"; check the name, or that this is the project''s database.', [AArgs.Name]));
      Result:= 1;
    end;
  finally
    JRoot.Free;
  end; // try
end; // function

// v0.42: drag-lint usages --name <X> [--width narrow|wide|very-wide]
//        [--db ...] [--depth N] [--format text|json]
// Find every place a symbol is used -- not just calls. After a DEEP index,
// 'refs' includes read/write/attribute usages, so this finds variable and
// component usages (e.g. dxDBGrid1.DataSource := X). Width:
//   narrow    - the declaration(s) + every reference to exactly <X>.
//   wide      - narrow + transitive callers to depth 2 (blast radius).
//   very-wide - narrow + transitive callers to --depth (default 4).
// Output is grouped by category. Multi-DB via repeated --db.
function DoUsages(const AArgs: TArgs): Integer;
var
  PathsToScan: TArray<string>;
  DbPath     : string        ;
  Width      : string        ;
  Store      : ISymbolStore  ;
  Depth      : Integer       ;
  JRoot      : TJSONObject   ;
  JDecls     : TJSONArray    ;
  JReads     : TJSONArray    ;
  JWrites    : TJSONArray    ;
  JCalls     : TJSONArray    ;
  JTypes     : TJSONArray    ;
  JAttrs     : TJSONArray    ;
  JEvents    : TJSONArray    ;
  JRaises    : TJSONArray    ; { 1.36.0 raise / raise-expr / reraise rows }
  JHandles   : TJSONArray    ; { 1.36.0 handle / handle-all rows }
  JDfm       : TJSONArray    ; { v167 DATAMOD-1 G1: .dfm properties that name the component }
  JImpact    : TJSONArray    ;

  procedure AddRefRow(AArr: TJSONArray; const AFile: string; ALine, ACol: Integer; const AResolution, AAccess, AResolvedBy: string);
  var
    O: TJSONObject;
  begin
    O:= TJSONObject.Create;
    O.AddPair('file', AFile);
    O.AddPair('line', TJSONNumber.Create(ALine));
    O.AddPair('col' , TJSONNumber.Create(ACol ));
    { v164 CLI-TAILS: a readwrite / var site sits in writes but is NOT a plain write -- say so (absent on a plain row and on a pre-1.63 index). }
    if MatchText(AAccess, [REF_ACCESS_READWRITE, REF_ACCESS_VAR, ACCESS_MAYBE_BY_REFERENCE]) then O.AddPair('access', AAccess);
    if AResolvedBy <> '' then O.AddPair('resolved_by', AResolvedBy); { 2.2 LSPS7P: lsp rows only }
    if AResolution <> '' then O.AddPair('resolution', AResolution); { XERJ item 3: LAST key }
    AArr.AddElement(O);
  end;

  { The bucket is DRagLint.Query.Callers.UsageBucketIn's, shared with the LSP.
    ADecls: the name's declarations in ARef's store (HARDCAST-CALL: a cast
    bound to a type declaration is a type use, not a call). }
  function GroupFor(const ARef: TReference; const ADecls: TArray<TSymbol>): TJSONArray;
  begin
    var Bucket: string:= UsageBucketIn(ARef, ADecls);
    if Bucket      = 'reads'      then Result:= JReads
    else if Bucket = 'writes'     then Result:= JWrites
    else if Bucket = 'types'      then Result:= JTypes
    else if Bucket = 'attributes' then Result:= JAttrs
    else if Bucket = 'events'     then Result:= JEvents
    else if Bucket = 'raises'     then Result:= JRaises
    else if Bucket = 'handles'    then Result:= JHandles
    else Result:= JCalls;
  end;

  { --limit N on one JSON group: its full count into ATotals, then its first N rows. }
  procedure CapGroup(const AKey: string; AArr: TJSONArray; ATotals: TJSONObject);
  begin
    ATotals.AddPair(AKey, TJSONNumber.Create(AArr.Count));
    while AArr.Count > AArgs.Limit do AArr.Remove(AArr.Count - 1).Free;
  end;

  { v156 IDX-U: one `  <group>: file:line:col` row per site of each non-empty group (--limit N caps each group). }
  procedure WriteUsageSites(const ANames: array of string; const AGroups: array of TJSONArray);
  begin
    for var G: Integer:= 0 to Min(High(AGroups), High(ANames)) do
      for var I: Integer:= 0 to AGroups[G].Count - 1 do
      begin
        if (AArgs.Limit > 0) and (I >= AArgs.Limit) then Break;
        var O: TJSONObject:= AGroups[G].Items[I] as TJSONObject;
        Writeln(Format('  %-10s %s:%s:%s%s%s%s', [ANames[G], O.GetValue<string>('file'), O.GetValue<string>('line'), O.GetValue<string>('col'),
          if O.GetValue('access') <> nil then '  [' + O.GetValue<string>('access') + ']' else '',
          if O.GetValue('resolution') <> nil then '  [' + O.GetValue<string>('resolution') + ']' else '',
          if O.GetValue('resolved_by') <> nil then LspSuffix(O.GetValue<string>('resolved_by')) else '']));
      end;
  end;

var
  S    : TSymbol     ;
  R    : TReference  ;
  L    : TImpactLevel;
  DeclO: TJSONObject ;
const
  USAGES_FALLBACK_DEPTH = 4;
begin
  if not ExplicitDbsExist(AArgs, 'usages') then Exit(2);
  { 1.52 FUSCOPE: a position (--in F --line L [--col C]) names the symbol as well as --name does. }
  var HasPosition: Boolean:= (AArgs.InFile <> '') and (AArgs.RefLine > 0);
  if (AArgs.Name = '') and not HasPosition then
  begin
    Writeln('Usage: drag-lint usages --name <X> | --in <file> --line <L> [--col <C>] [--scope ' + UsageScopeChoices + '] [--group <x.groupproj>] ' +
      '[--width narrow|wide|very-wide] [--db <path>] [--dl-only] [--depth N] [--format json|--json]');
    Exit(2);
  end;
  var Requested: TUsageScope:= USAGE_SCOPE_DEFAULT;
  if (AArgs.UsagesScope <> '') and not TryParseUsageScope(AArgs.UsagesScope, Requested) then
  begin
    Writeln(ErrOutput, Format('usages: unknown --scope "%s"; use %s', [AArgs.UsagesScope, UsageScopeChoices]));
    Exit(2);
  end;
  Width:= LowerCase(AArgs.Width);
  if Width = '' then Width:= 'narrow';

  Depth:= if Width = 'very-wide' then AArgs.Depth else 2;
  if Depth <= 0 then Depth:= USAGES_FALLBACK_DEPTH;

  PathsToScan:= AArgs.DbPaths;
  if Length(PathsToScan) = 0 then PathsToScan:= [AArgs.DbPath];

  { USAGES-PROJECT-CONTEXT: a file and no --db: the file's own project decides. }
  if (Length(AArgs.DbPaths) = 0) and (AArgs.DbPath = '') and (AArgs.InFile <> '') then
  begin
    var ContextDb: string;
    var ContextExit: Integer:= UsagesDbForFile(AArgs, ContextDb);
    if ContextExit <> 0 then Exit(ContextExit);
    PathsToScan:= [ContextDb];
  end;

  { NO DATABASE AT ALL is an error, not an empty answer (USAGES-NAME, 1.40): the loop below skips
    a missing file, so with nothing resolved it printed "calls: 0" and exited 0 -- while the same
    question to `query find-callers` said "database not found". Mirror that: exit 2. }
  var AnyDb: Boolean:= False;
  for DbPath in PathsToScan do
    if TFile.Exists(DbPath) then AnyDb:= True;
  if not AnyDb then
  begin
    Writeln('ERROR: database not found: ', AArgs.DbPath);
    Writeln('Run "drag-lint index <path>" first, or pass --db <file.sqlite>.');
    Writeln('usages does not read the manifest: without --db it has no database (find-callers does resolve one).');
    Writeln('Pass --db <file.sqlite>; resolve-dbs --project <x.dproj> prints the right one.');
    Writeln('Or name a unit with --in <file.pas>: its project and database are found from it.');
    Exit(2);
  end;

  if AArgs.UsagesRw then Exit(DoUsagesReadersWriters(AArgs, PathsToScan));

  { 1.52 FUSCOPE: the identifier, what it is bound to, and the scope actually answered.
    symbol (the default) = the declaration the position / a qualified name is bound to;
    a bare name with no position binds nothing and is answered as scope project, said so. }
  var QueryName: string:= AArgs.Name;
  if (QueryName = '') and HasPosition then QueryName:= IdentifierAtFilePosition(AArgs.InFile, AArgs.RefLine, AArgs.RefCol);
  if QueryName = '' then
  begin
    Writeln(ErrOutput, Format('usages: no identifier at %s:%d:%d', [AArgs.InFile, AArgs.RefLine, AArgs.RefCol]));
    Exit(2);
  end;
  var Scope: TUsageScope:= Requested;
  var ScopeNote: string:= '';
  var Binding: TUsageBinding:= Default(TUsageBinding);
  var BindDb: string:= '';
  if Scope = usSymbol then
  begin
    if HasPosition then
    begin
      for DbPath in WithoutLibraryDbs(PathsToScan) do { INT8: bind in this project's index, not a library's }
        if TFile.Exists(DbPath) then
        begin
          BindDb:= DbPath;
          Break;
        end;
      var BindOk: Boolean;
      var BindStore: ISymbolStore:= OpenReadOnlyStore(BindDb, BindOk);
      if BindOk and (BindStore <> nil) then
        Binding:= BindUsageAt(BindStore, ExpandFileName(AArgs.InFile), Copy(QueryName, LastDelimiter('.', QueryName) + 1, MaxInt), AArgs.RefLine, AArgs.RefCol);
      BindStore:= nil;
      if Binding.Bound and not Binding.HasDecl then QueryName:= Binding.QName { a library target: the qualified path below }
      else if not Binding.Bound then
      begin
        Scope:= usProject;
        ScopeNote:= Format('nothing is bound at %s:%d; answered scope project (every "%s")', [AArgs.InFile, AArgs.RefLine, QueryName]);
      end;
    end
    else if not QueryName.Contains('.') then
    begin
      Scope:= usProject;
      ScopeNote:= USAGE_NOTE_BARE_NAME;
    end;
  end;
  { The wider scopes match the NAME: a qualified --name keeps its last segment. }
  if Scope <> usSymbol then QueryName:= Copy(QueryName, LastDelimiter('.', QueryName) + 1, MaxInt);
  var GroupNote: string;
  var ScanDbs: TArray<string>:= UsageScopeDbs(Scope, PathsToScan, AArgs.UsagesGroup, AArgs.CheckPlatform, GroupNote);
  if GroupNote <> '' then
  begin
    Writeln(ErrOutput, 'usages: NOTE -- ', GroupNote);
    ScopeNote:= GroupNote; { a wide scope has no other note: the document says what it could not read, as the LSP does }
  end;
  { The bare-name answer is the historical one: its note goes in the document, not on stderr. }
  if (ScopeNote <> '') and HasPosition and (GroupNote = '') then Writeln(ErrOutput, 'usages: NOTE -- ', ScopeNote);

  JRoot:= TJSONObject.Create;
  JDecls := TJSONArray.Create;
  JReads := TJSONArray.Create;
  JWrites:= TJSONArray.Create;
  JCalls := TJSONArray.Create;
  JTypes := TJSONArray.Create;
  JAttrs := TJSONArray.Create;
  JEvents:= TJSONArray.Create;
  JImpact:= TJSONArray.Create;
  JRaises := TJSONArray.Create;
  JHandles:= TJSONArray.Create;
  JDfm    := TJSONArray.Create;
  { Attach the arrays to JRoot BEFORE the loop, not after it, so JRoot owns
    them on every path -- including the stale-db refusal below, which leaves
    the loop early. Attached-then-filled is fine: AddPair keeps the reference
    and AddElement on it afterwards lands in the document. Key order is the
    order of these AddPairs, unchanged from when they sat after the loop. }
  JRoot.AddPair('name', QueryName);
  JRoot.AddPair('width'       , Width  );
  JRoot.AddPair('scope'       , USAGE_SCOPE_NAMES[Scope]); { 1.52 FUSCOPE: the scope ANSWERED }
  if Scope <> Requested then JRoot.AddPair('scope_requested', USAGE_SCOPE_NAMES[Requested]);
  if ScopeNote <> '' then JRoot.AddPair('scope_note', ScopeNote);
  if Binding.Bound then JRoot.AddPair('bound', Binding.QName);
  JRoot.AddPair('declarations', JDecls );
  JRoot.AddPair('reads'       , JReads );
  JRoot.AddPair('writes'      , JWrites);
  JRoot.AddPair('calls'       , JCalls );
  JRoot.AddPair('types'       , JTypes );
  JRoot.AddPair('attributes'  , JAttrs );
  JRoot.AddPair('events'      , JEvents);
  JRoot.AddPair('raises'      , JRaises);
  JRoot.AddPair('handles'     , JHandles);
  JRoot.AddPair('dfm_bindings', JDfm   ); { v167 DATAMOD-1 G1 }
  var JNamed: TJSONArray:= TJSONArray.Create;
  var Named: TArray<TNamedInString>:= nil;
  JRoot.AddPair(NAMED_IN_STRINGS_KEY, JNamed);
  JRoot.AddPair('impact'      , JImpact);
  var JDbs: TJSONArray:= TJSONArray.Create;
  JRoot.AddPair('databases', JDbs); { 1.52 FUSCOPE: what the scope read }
  var Shadow: ICopyShadow:= LoadShadow(ScanDbs); { 1.67 COND-READ: group / everywhere merge a library with its project copy }
  try
    for DbPath in ScanDbs do
    begin
      if not TFile.Exists(DbPath) then Continue;
      { symbol ids are per store: a declaration bound at a position is looked up in its own store only }
      if (Scope = usSymbol) and Binding.HasDecl and not SameText(ExpandFileName(DbPath), ExpandFileName(BindDb)) then Continue;
      { OpenReadOnlyStore, NOT Create+Migrate. Until 2026-09-14 this loop opened
        every --db read-write and migrated it as a side effect of a read: a v12
        index handed to `usages` came back at the current schema, 31 tables and
        eleven times the size, exit 0, nothing said on either stream -- and the
        evidence that it had ever been stale was gone with it. The read-only
        open refuses a stale schema instead of repairing it; an explicit stale
        --db refuses the whole run, a manifest-resolved one is skipped
        (INBOX-read-verbs-migrate-the-db; pinned by run_explicit_db_strict T5d
        and run_migrate_site_guard). }
      var RoOk: Boolean;
      Store:= OpenReadOnlyStore(DbPath, RoOk);
      if (not RoOk) or (Store = nil) then
      begin
        if (not RoOk) and StaleDbRefusesRun(AArgs, 'usages', DbPath) then Exit(2);
        Continue;
      end;

      JDbs.Add(DbPath);
      var Decls: TArray<TSymbol>;
      var Refs : TArray<TReference>;
      if (Scope = usSymbol) and Binding.HasDecl then Refs:= BoundUsageRefs(Store, Binding, Decls)
      else
      begin
        Decls:= Store.FindSymbolsByExactName(QueryName);
        Refs := UsageRefsForName(Store, QueryName, Decls);
      end;
      Refs:= WithArgumentUse(Store, Refs, Decls);
      for S in KeepSymbols(Shadow, DbPath, Store, Decls) do
      begin
        DeclO:= TJSONObject.Create;
        DeclO.AddPair('kind', S.Kind.ToText);
        DeclO.AddPair('qname', S.QualifiedName);
        DeclO.AddPair('file', Store      .GetFilePath(S.FileId   ));
        DeclO.AddPair('line', TJSONNumber.Create     (S.StartLine));
        DeclO.AddPair('signature', S.Signature);
        JDecls.AddElement(DeclO);
      end;

      for R in KeepRefs(Shadow, DbPath, Store, Refs) do AddRefRow(GroupFor(R, Decls), Store.GetFilePath(R.FileId), R.StartLine, R.StartCol, R.Resolution, R.AccessMode, R.ResolvedBy);

      { v167 DATAMOD-1 G1: the .dfm properties that name the component (DataSet = dmMain.qryCust). Scope symbol
        keeps the components the bound declarations declare; a symbol scope that bound nothing adds none. }
      if (Scope <> usSymbol) or (Length(Decls) > 0) then
      begin
        var DfmScope: TArray<string>:= nil;
        if Scope = usSymbol then
          for S in Decls do DfmScope:= DfmScope + [Store.GetFilePath(S.FileId)];
        for var B: TDfmBinding in DfmBindingsOf((Store as TSQLiteSymbolStore).GetConnection, QueryName, DfmScope) do  // dl:ok query-in-loop@1719 -- REVIEWED 2026-12-05 DATAMOD-1: one call per database of the scope (a handful), each a DIFFERENT store; the refs lookups beside it run per database the same way
          JDfm.AddElement(DfmBindingJson(B));
        Named:= Named + NamedInStringsOf((Store as TSQLiteSymbolStore).GetConnection, QueryName, DfmScope);
      end;

      { GitHub #14 follow-up (1.52): a routine walks its RESOLVED callers, as impact does; a type or
        variable keeps the by-name walk. }
      var WideLevels: TArray<TImpactLevel>:= nil;
      if ((Width = 'wide') or (Width = 'very-wide'))
        and not ResolvedImpactLevels(Store, Decls, Depth, WideLevels) then WideLevels:= Store.FindTransitiveCallers(QueryName, Depth);
      if (Width = 'wide') or (Width = 'very-wide') then
        for L in WideLevels do
        begin
          { TImpactLevel is an aggregate per transitive depth: how many distinct
            callers / units reference the symbol at that level. }
          var IO: TJSONObject:= TJSONObject.Create;
          IO.AddPair('depth'  , TJSONNumber.Create(L.Depth      ));
          IO.AddPair('callers', TJSONNumber.Create(L.CallerCount));
          IO.AddPair('units'  , TJSONNumber.Create(L.UnitCount  ));
          JImpact.AddElement(IO);
        end;

      Store:= nil;
    end; // for

    for var Place in Named do
      JNamed.AddElement(Place.ToJson);

    { `--json` is a GLOBAL flag (parsed at the top of ParseArgs into AArgs.AsJson),
      so testing only AArgs.Format made `usages --json` print the human summary and
      exit 0. The converter team reported it 2026-09-16: an accepted-but-ignored
      flag reads as a deliberate answer, and they concluded from it that "usages
      has no JSON detail, only counts" -- which is false, and cost them a round
      trip. A CLI must not answer a question it was not asked. The idiom used by
      the majority of verbs is `AsJson or Format='json'`; this is that. }
    if AArgs.AsJson or SameText(AArgs.Format, 'json') then
    begin
      { --limit N (Gitea #38): the first N rows of each group, and the full
        counts beside them -- a much-used type answered 144,000 characters.
        Without --limit the document is exactly what it was. }
      if AArgs.Limit > 0 then
      begin
        var JTotals: TJSONObject:= TJSONObject.Create;
        JRoot.AddPair('limit' , TJSONNumber.Create(AArgs.Limit));
        JRoot.AddPair('totals', JTotals);
        CapGroup('declarations' , JDecls , JTotals);
        CapGroup('reads'        , JReads , JTotals);
        CapGroup('writes'       , JWrites, JTotals);
        CapGroup('calls'        , JCalls , JTotals);
        CapGroup('types'        , JTypes , JTotals);
        CapGroup('attributes'   , JAttrs , JTotals);
        CapGroup('events'       , JEvents, JTotals);
        CapGroup('dfm_bindings' , JDfm   , JTotals);
        CapGroup(NAMED_IN_STRINGS_KEY, JNamed, JTotals);
      end;
      Writeln(JsonDocText(JRoot));
    end
    else
    begin
      Writeln(Format('usages of "%s" (width=%s)', [QueryName, Width]));
      Writeln('  scope: ' + USAGE_SCOPE_NAMES[Scope] + (if Binding.Bound then ' (' + Binding.QName + ')' else '') +
        (if Scope <> Requested then ' -- asked ' + USAGE_SCOPE_NAMES[Requested] + ': ' + ScopeNote else ''));
      Writeln(Format('  declarations: %d', [JDecls.Count]));
      Writeln(Format(
          '  reads: %d  writes: %d  calls: %d  types: %d  attributes: %d  events: %d  raises: %d  handles: %d',
          [JReads.Count, JWrites.Count, JCalls.Count, JTypes.Count, JAttrs.Count, JEvents.Count, JRaises.Count, JHandles.Count]));
      { v167 DATAMOD-1 G1: its own line, so the counts line above keeps its shape }
      if JDfm.Count > 0 then Writeln(Format('  dfm bindings: %d', [JDfm.Count]));
      for var Row in NamedInStringsText(Named, '  ', AArgs.Limit) do Writeln(Row);
      if JImpact.Count > 0 then Writeln(Format('  impact (transitive): %d', [JImpact.Count]));
      { v156 IDX-U: wide / very-wide name every site (file:line:col), as --json does; narrow keeps the counts-only summary. }
      if (Width = 'wide') or (Width = 'very-wide') then
        WriteUsageSites(['reads', 'writes', 'calls', 'types', 'attributes', 'events', 'raises', 'handles', 'dfm'],
          [JReads, JWrites, JCalls, JTypes, JAttrs, JEvents, JRaises, JHandles, JDfm]);
    end;
    Result:= 0;
  finally
    JRoot.Free; { owns the arrays once AddPair'd; arrays added are freed with root }
  end; // try
end; // begin

/// <summary>B9 F1: the stored static type of the reference at a position, from
/// ref_types in the store that owns the file.</summary>
/// <param name="AStores">The open stores.</param>
/// <param name="AFile">The file, as given to typeat.</param>
/// <param name="ALine">1-based line.</param>
/// <param name="ACol">1-based column: refs.start_col is 1-based, end_col exclusive.</param>
/// <param name="AToken">The word at the cursor: a ref of another name means the
/// file moved since it was indexed, and is no answer.</param>
/// <param name="AQName">Out: type_qname.</param>
/// <param name="AVia">Out: via.</param>
/// <returns>True when a row answers; False with no table (an index older than
/// 1.44) or no row, and the caller then has only the live resolve.</returns>
function ReadRefTypeFact(const AStores: TArray<ISymbolStore>; const AFile: string; ALine, ACol: Integer;
  const AToken: string; out AQName, AVia: string): Boolean;
var
  Q: TFDQuery;
begin
  Result:= False;
  AQName:= '';
  AVia  := '';
  if AToken = '' then Exit;
  for var S: ISymbolStore in AStores do
  begin
    var FileId: Int64:= S.FindFileIdByPath(AFile);
    if (FileId <= 0) or (S is not TSQLiteSymbolStore) then Continue;
    Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= (S as TSQLiteSymbolStore).GetConnection;
      Q.SQL.Text  := 'SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = ''ref_types''';
      Q.Open;
      if Q.Eof then Exit;
      Q.Close;
      Q.SQL.Text:= 'SELECT t.type_qname, t.via FROM refs r JOIN ref_types t ON t.ref_id = r.id ' +
                   'WHERE r.file_id = :f AND r.start_line = :l AND r.start_col <= :c AND r.end_col >= :c ' +
                   'AND r.name_text = :n COLLATE NOCASE ORDER BY r.id LIMIT 1';
      Q.ParamByName('f').AsLargeInt:= FileId;
      Q.ParamByName('l').AsInteger := ALine;
      Q.ParamByName('c').AsInteger := ACol;
      Q.ParamByName('n').AsWideString:= AToken;
      Q.Open;
      if not Q.Eof then
      begin
        AQName:= Q.Fields[0].AsString;
        AVia  := Q.Fields[1].AsString;
        Result:= True;
      end;
    finally
      Q.Free;
    end;
    Exit;
  end;
end;

// v0.19: drag-lint typeat <file>:<line>:<col> [--db <path>] [--format text|json]
// Resolves the identifier at the given position to a symbol in the index.
// The position argument has the form: C:\path\to\File.pas:17:8
// (Windows paths may contain a drive letter colon, so we parse the LAST
// two colon-delimited segments as line and column.)
function DoTypeAt(const AArgs: TArgs): Integer;
var
  Pos     : string                ;
  FilePart: string                ;
  Parts   : TArray<string>        ;
  Line    : Integer               ;
  Col     : Integer               ;
  Stores  : TArray<ISymbolStore>  ;
  TAResult: TTypeAtResult         ;
  Fmt     : string                ;
  Dbs     : TArray<string>        ;
begin
  if not ExplicitDbsExist(AArgs, 'typeat') then Exit(2);
  Pos:= AArgs.Position;
  if Pos = '' then
  begin
    Writeln('Usage: drag-lint typeat <file>:<line>:<col> [--db <path> ...] ' + '[--format text|json]');
    Exit(2);
  end;

  // Parse last two colon segments as line:col.
  // e.g. "C:\foo\bar.pas:17:8" -> Parts=[..,"17","8"]
  Parts:= Pos.Split([':']);
  if Length(Parts) < 3 then
  begin
    Writeln('ERROR: position must be <file>:<line>:<col>, got: ', Pos);
    Exit(2);
  end;
  Col:= StrToIntDef(Parts[High(Parts)], 0);
  Line:= StrToIntDef(Parts[High(Parts) - 1], 0);
  // Everything before the last two segments is the file path.
  // Re-join first (n-2) parts with ':' to handle drive letters.
  var PartCount:= Length(Parts) - 2;
  FilePart:= string.Join(':', System.Copy(Parts, 0, PartCount));

  if (Line <= 0) or (Col <= 0) then
  begin
    Writeln('ERROR: line and col must be positive integers');
    Exit (2 );
  end;

  // Multi-store: a member may live in a different DB than the hovered file (e.g. a
  // generic base in a platform-library index). Open EVERY resolved --db so the
  // resolver can search cross-DB; the store owning the file becomes primary.
  Dbs:= ResolveConsumerDbs(AArgs);
  if Length(Dbs) = 0 then
  begin
    Writeln('ERROR: no drag-lint index found. Pass --db <file.sqlite> or build the index first.');
    Exit(2);
  end;
  SetLength(Stores, 0);
  for var D in Dbs do
  begin
    if not TFile.Exists(D) then Continue;
    { Read-only, never Migrate -- resolving a position is a read. Same repair
      and same reason as DoUsages (INBOX-read-verbs-migrate-the-db). }
    var SOk: Boolean;
    var S: ISymbolStore:= OpenReadOnlyStore(D, SOk);
    if (not SOk) or (S = nil) then
    begin
      if (not SOk) and StaleDbRefusesRun(AArgs, 'typeat', D) then Exit(2);
      Continue;
    end;
    SetLength(Stores, Length(Stores) + 1);
    Stores[High(Stores)]:= S;
  end;
  if Length(Stores) = 0 then
  begin
    Writeln('ERROR: no usable database (checked ', Length(Dbs), ' path(s)).');
    Exit(2);
  end;

  TAResult:= TTypeAtResolver.Resolve(Stores, FilePart, Line, Col);

  { B9 F1: what the resolve pass stored about this reference, beside the live answer. }
  var StaticType, StaticVia: string;
  var HasStatic: Boolean:= ReadRefTypeFact(Stores, FilePart, Line, Col, TAResult.Token, StaticType, StaticVia);

  Fmt:= LowerCase(AArgs.Format);
  if Fmt = 'json' then
  begin
    var Json: string:= TTypeAtResolver.RenderJson(TAResult);
    { 1.69 RENAME-FIX: `resolved` may be a TYPE (hover wants one) or a lookup by name; Rename reads this pair instead. }
    var ForRename: TRenameTargetAt:= TTypeAtResolver.ResolveRenameTarget(Stores, FilePart, Line, Col);
    var JTarget: TJSONString:= TJSONString.Create(ForRename.Target.QualifiedName);
    var JReason: TJSONString:= TJSONString.Create(ForRename.Reason);
    try
      Json:= Json.Substring(0, Json.LastIndexOf('}')) + ',"rename_target":' + JTarget.ToJSON + ',"rename_refusal":' + JReason.ToJSON + '}';
    finally
      JTarget.Free;
      JReason.Free;
    end;
    if HasStatic then
    begin
      var JType: TJSONString:= TJSONString.Create(StaticType);
      var JVia : TJSONString:= TJSONString.Create(StaticVia);
      try
        Json:= Json.Substring(0, Json.LastIndexOf('}')) + ',"static_type":' + JType.ToJSON + ',"static_type_via":' + JVia.ToJSON + '}';
      finally
        JType.Free;
        JVia.Free;
      end;
    end;
    Write(Json);
  end
  else
  begin
    Write(TTypeAtResolver.RenderText(TAResult));
    if HasStatic then Writeln('StaticType:   ', StaticType, ' (via ', StaticVia, ')');
  end;

  Result:= if TAResult.HasResolved or HasStatic then 0 else 1;
end; // function

{ INBOX converter-editor-phase-g 2.5, product half. The ONE project index whose
  `uses` clauses may speak for this run -- '' when the run names no single
  project, which is the common case and must stay the silent one.

  Why this exists. `query --name TEdit` against library-Win64 returns two equally
  type-like rows, FMX.Edit.TEdit and Vcl.StdCtrls.TEdit, and the FMX one wins on
  `ORDER BY qualified_name` alone. Measured, the tie is LIBRARY-ONLY: the same
  query against DataCopy.sqlite returns 0 rows, because a project index holds
  only the project's own code and neither TEdit is in it. So the ambiguity
  arises exactly when a consumer asks the library a bare-name question with no
  project in hand -- and when it DOES have one, that project already states its
  framework: DataCopy writes 25 `Vcl.*` uses and 0 `FMX.*`; YADF, 18 and 0.

  Hence no --framework flag. The note asked for one; the owner's question
  retired it. Context is DERIVED where it exists and ABSENT where it does not,
  and there is no default to rule on.

  Three ways a run can name one project, each of them "unique or nothing" --
  a GUESSED project is worse than none, because it would silently reorder
  results on the strength of an unrelated project's uses:

    1. --project <x.dproj>, via the same ResolveProjectDb the IDE's Rebuild
       Index and `resolve-dbs --project` use, and only on pdmUnique.
    2. --in <file>, the unique NON-LIBRARY index that actually contains it.
    3. otherwise the unique NON-LIBRARY entry in the scan set -- which is how
       an explicit `--db <project> --db library-*` pair is understood, and
       which correctly yields '' for the manifest-wide default list (~28
       project indexes) and for a bare `--db library-Win64.sqlite`.

  A library index is never the context even when it is the only one: it carries
  both frameworks by construction, so its own uses describe the RTL, not a
  consumer. Identified by the manifest's library SECTION databases
  (IsLibrarySectionDb, the same test ResolveLibraryDb uses) -- NOT by a
  `library-` file-name prefix: a library section may name its DB anything, and
  a project DB may start with that prefix (RQ-6b, lane 150). }
function ResolveFrameworkContextDb(const AArgs: TArgs; const APathsToScan: TArray<string>): string;
var
  LibDbs      : TArray<string>;
  LibDbsLoaded: Boolean       ;

  { RQ-6b: a library is a manifest library SECTION's database (IsLibrarySectionDb), not a
    `library-` file-name prefix; the section list is read once per call. }
  function IsLibraryDb(const ADb: string): Boolean;
  begin
    if not LibDbsLoaded then
    begin
      LibDbsLoaded:= True;
      LibDbs:= ManifestLibraryDbs; // an unreadable manifest names no library: every DB is then a candidate project
    end;
    Result:= IsLibrarySectionDb(LibDbs, ADb);
  end;

  { The unique member of APathsToScan that is not a library index and satisfies
    AExtra; '' when none or several do. }
  function TheOnlyProjectDb(const AFilePath: string): string;
  var
    D    : string ;
    Found: string ;
    Count: Integer;
  begin
    Found:= '';
    Count:= 0;
    for D in APathsToScan do
    begin
      if IsLibraryDb(D) then Continue;
      if not TFile.Exists(D) then Continue;
      if (AFilePath <> '') and not DbContainsFile(D, AFilePath) then Continue;
      Inc(Count);
      Found:= D;
    end;
    Result:= if Count = 1 then Found else '';
  end;

var
  Manifest : TIndexManifest ;
  ProjDb   : string         ;
  Claimants: TArray<string> ;
begin
  Result:= '';
  LibDbs:= nil;
  LibDbsLoaded:= False;

  if AArgs.ProjectPath <> '' then
  begin
    try
      Manifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
      if (ResolveProjectDb(Manifest, AArgs.ProjectPath, ProjDb, Claimants) = pdmUnique) and ((ProjDb <> '') and TFile.Exists(ProjDb)) then Exit(ProjDb);
    except
      { A manifest that will not load leaves the run with no project context,
        which is the same answer as "no project named" and needs no report --
        every caller of this function degrades to today's behaviour on ''. }
    end;
    { --project was given and did not resolve uniquely. Do NOT fall through to
      the weaker rules: they would answer for a DIFFERENT project than the one
      the caller named, which is worse than not answering. }
    Exit('');
  end;

  if AArgs.InFile <> '' then Exit(TheOnlyProjectDb(AArgs.InFile));

  Result:= TheOnlyProjectDb('');
end; // function

end.
