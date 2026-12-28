unit DRagLint.Lint.ClassMetrics;

{ v0.78 CK class metrics (#6): DIT, NOC, CBO, RFC, LCOM4. v0.80 refactoring
  signal: middle-man. v0.81 coupling metrics: fan-out (Ce, aliases CBO) and
  fan-in (Ca, whole-project reverse aggregation). Store-backed, project-wide --
  runs in lint-all, and in `lint <file> --db` scoped to that file's classes (not
  lint-project, not the per-file LSP). Complements the
  coarse god-class rule with individually-tunable metrics. Stateless; reads an
  open store; never raises. }

interface

uses
  System.SysUtils
  , System.Classes
  , System.Diagnostics { TStopwatch -- the phase-attribution counters below }
  , System.Generics.Collections
  , System.Generics.Defaults { TComparer -- the deterministic emit order below }
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.Config
  ;

type
  /// <summary>Computes per-class design metrics over an indexed symbol store and
  /// returns 'info' findings for classes exceeding the configured threshold: the
  /// Chidamber-Kemerer suite (DIT/NOC/CBO/RFC/LCOM4), the coupling pair
  /// fan-out (Ce) / fan-in (Ca), and the middle-man delegation signal.</summary>
  /// <remarks>
  /// Stateless; project-wide -- invoke from the lint-all store path only
  /// (not lint-project or the per-file LSP). Reads the store read-only; never raises.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TClassMetrics = class
  public
    /// <summary>Computes the per-class metrics (CK: DIT/NOC/CBO/RFC/LCOM4; the
    /// coupling pair fan-out/fan-in; and middle-man) over AStore and returns
    /// findings for classes exceeding each rule's configured threshold. A nil
    /// store yields no findings. ARuleId, when non-empty, restricts evaluation
    /// to that one rule id.</summary>
    /// <param name="AStore">An open, migrated symbol store; nil -> empty result.</param>
    /// <param name="ACfg">Active lint config (supplies per-rule thresholds).</param>
    /// <param name="ARuleId">Single-rule filter for --rule; '' evaluates every metric.</param>
    /// <param name="AOnlyFileId">0 (the default): findings for every class in AStore. &gt; 0:
    /// metrics are computed and emitted only for the classes declared in that file. The
    /// inventory, parent links, NOC, DIT and fan-in stay whole-store (they are relational:
    /// a class's children or referrers may live in any unit), so a class's answer is the
    /// same as in an unscoped run.</param>
    /// <param name="ARuleKept">nil (the default): every metric ARuleId allows is computed.
    /// Otherwise a metric is computed only when ARuleKept(id) is True. Callers pass the
    /// predicate their own final filter applies, so a metric that would be dropped anyway
    /// -- fan-in and instability ship OFF, and ComputeAllFanIn is the costliest pass --
    /// is never computed. Must not answer False for a rule the caller's filter keeps.</param>
    /// <returns>'info' findings anchored at each offending class declaration.</returns>
    /// <remarks>
    /// Project-wide relations; `lint-all` passes AOnlyFileId = 0, `lint &lt;file&gt;` passes
    /// the file. Never raises.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?</para>
    /// <para>Calls: Ancestors, ARuleKept, CallsWithoutParenthesesInFile, CharInSet, CollectDefProcNodes, CollectIdentifiers, CompareText, CompareValue, Copy, CreatesIt (+73 more)</para>
    /// <para>Returns: TFileProcs.Create; Roots.Count; Default(TMiddleManResult); nil; Findings.ToArray</para>
    /// <para>Complexity: 44 (cyclomatic, outer body), 1453 lines (full implementation)</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear"/>
    /// <seealso cref="DRagLint.Lint.ClassMetrics.TClassMetrics.Run.BuildInventory"/>
    /// <seealso cref="DRagLint.Lint.ClassMetrics.TClassMetrics.Run.ClassesToEmit"/>
    /// <seealso cref="DRagLint.Lint.ClassMetrics.TClassMetrics.Run.ComputeAllFanIn"/>
    /// <seealso cref="DRagLint.Lint.ClassMetrics.TClassMetrics.Run.ComputeCBO"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Run(const AStore: ISymbolStore; const ACfg: TLintConfig;
      const ARuleId: string = ''; const AOnlyFileId: Int64 = 0;
      const ARuleKept: TFunc<string, Boolean> = nil): TArray<TLintFinding>;
  end;

implementation

uses
  TreeSitter,
  System.StrUtils, { MatchText -- feature-envy's own-use ref kinds (FP-F2) }
  DRagLint.Diagnostics.ParseCache,
  System.Math,
  DRagLint.Core.ForwardStub, { PairForwardStubs -- BuildInventory }
  DRagLint.Lint.InReach,
  DRagLint.Index.CallSites,  { which refs are calls }
  DRagLint.Lint.RuleCatalog, { DEFAULT_HIGH_RESPONSE }
  DRagLint.Lint.AncestorNotInProject { IsDesignerFormClass -- high-response (NOISEFIX-167) }
  ;

const
  { FPFIX25-10B (feature-envy): path parts of shipped library source -- the RTL / VCL RAD Studio installs, and any vendor
    install under Program Files (DevExpress, EurekaLog); a class declared under one is a library class even when the
    project closure indexed its unit. A project's own sources never live there. }
  LIBRARY_SOURCE_MARKS: array[0..1] of string = ('\Embarcadero\Studio\', ':\Program Files');
  { FPFIX25-10B (too-many-children): the symbol kind of a `TFooClass = class of TFoo` metaclass declaration }
  KIND_CLASSREF = 'classref';

{ FPFIX25-10B: True when APath lies under one of LIBRARY_SOURCE_MARKS. }
function IsLibrarySource(const APath: string): Boolean;
begin
  Result:= False;
  for var Mark: string in LIBRARY_SOURCE_MARKS do
    if ContainsText(APath, Mark) then Exit(True);
end;

type
  { Result of the per-class middle-man delegation scan: how many body methods
    are pure one-line delegations to the dominant field, out of how many total,
    and that field's name. Flag = BestCount * 2 > Total (strict majority). }
  TMiddleManResult = record
    Total    : Integer; { body-bearing methods considered }
    BestCount: Integer; { methods delegating to the dominant field }
    BestField: string ; { the dominant delegate field's name }
  end;

  { What the passes read of a member. The whole symbol of every member of every class took a third of the memory of a run. }
  TMember = record
    Id           : Int64  ;
    Name         : string ;
    StartLine    : Integer;
    StartCol     : Integer;
    ImplStartLine: Integer;
    IsClassMethod: Boolean;
    constructor Create(const ASymbol: TSymbol);
  end;

  TClassInfo = record
    Id         : Int64          ;
    Name       : string         ;
    FileId     : Int64          ;
    Path       : string         ;
    DeclLine   : Integer        ;
    DeclCol    : Integer        ;
    DeclEndLine: Integer        ;
    Heritage   : string         ;
    Methods    : TArray<TMember>; { method-kind children }
    Fields     : TArray<TMember>; { skField children }
    Props      : TArray<TMember>; { skProperty children (FP-F2: feature-envy's own state) }
    MethodIds  : TArray<Int64>  ; { N25: the Ids of Methods, sorted -- EnclosedByOwnMethod's binary search }
  end;

  { N25 (2.1): one file's references, read once per run, with the two subsets the
    per-class passes scan pre-filtered. Before, ComputeRFC / ComputeCBO /
    ComputeAllFanIn walked EVERY reference of the file once per class of the file,
    copying each record (strings included) and re-testing its kind. The subsets
    keep the file's order, so every dictionary is filled in the same order. }
  TFileRefs = class
    Refs       : TArray<TReference>; { GetReferencesFromFile, unchanged }
    TypeUseIdx : TArray<Integer>   ; { indices of kind 'type_use' with a NameText }
    TypeUseLow : TArray<string>    ; { LowerCase(NameText) of each TypeUseIdx entry }
    CallIdx    : TArray<Integer>   ; { indices of the calls with a NameText: with and without parentheses }
    CallLow    : TArray<string>    ; { LowerCase(NameText) of each CallIdx entry }
  end;

  { N25 (2.1): the defProc nodes of one parsed file, collected by ONE tree walk.
    ComputeLCOM4 and ComputeMiddleMan each walked the whole tree once per class,
    so a unit with k classes was walked 2k times. Valid while the tree lives:
    TAstParseCache keeps every tree until Clear, which Run calls last. }
  TFileProcs = class
    ProcByLine: TDictionary<Integer, TTSNode>; { 1-based start row -> first defProc there }
    ProcNodes : TList<TTSNode>               ; { every defProc, depth-first order }
    constructor Create;
    destructor Destroy; override;
  end;

  { N25 (2.1): what one TClassMetrics.Run keeps between classes; freed at the end of
    the run (Procs before TAstParseCache.Clear frees the trees its keys name). }
  TRunCaches = class
    Refs : TObjectDictionary<Int64, TFileRefs>   ; { file id -> its refs + pre-filtered subsets }
    Procs: TObjectDictionary<TTSTree, TFileProcs>; { parsed tree -> its defProc nodes }
    Want : TDictionary<string, Boolean>          ; { rule id -> WantRule's answer }
    Cbo  : TDictionary<Int64, Integer>           ; { class id -> ComputeCBO's answer }
    Anc  : TDictionary<Int64, TArray<TTypeAncestor>>; { class id -> GetTransitiveAncestors }
    RefCount: Integer;                             { references in Refs }
    constructor Create;
    destructor Destroy; override;
    procedure EnterFile;
  end;

const
  MOST_KEPT_REFS = 300000; { some 100 MB }

constructor TMember.Create(const ASymbol: TSymbol);
begin
  Id           := ASymbol.Id;
  Name         := ASymbol.Name;
  StartLine    := ASymbol.StartLine;
  StartCol     := ASymbol.StartCol;
  ImplStartLine:= ASymbol.ImplStartLine;
  IsClassMethod:= ASymbol.IsClassMethod;
end;

constructor TFileProcs.Create;
begin
  inherited Create;
  ProcByLine:= TDictionary<Integer, TTSNode>.Create;
  ProcNodes := TList<TTSNode>.Create;
end;

destructor TFileProcs.Destroy;
begin
  ProcNodes.Free;
  ProcByLine.Free;
  inherited Destroy;
end;

constructor TRunCaches.Create;
begin
  inherited Create;
  Refs := TObjectDictionary<Int64, TFileRefs>.Create([doOwnsValues]);
  Procs:= TObjectDictionary<TTSTree, TFileProcs>.Create([doOwnsValues]);
  Want := TDictionary<string, Boolean>.Create;
  Cbo  := TDictionary<Int64, Integer>.Create;
  Anc  := TDictionary<Int64, TArray<TTypeAncestor>>.Create;
end;

{ The passes go file by file. A small index keeps the references of all its files, a large one starts again. }
procedure TRunCaches.EnterFile;
begin
  if RefCount <= MOST_KEPT_REFS then Exit;
  Refs.Clear;
  RefCount:= 0;
end;

destructor TRunCaches.Destroy;
begin
  Anc.Free;
  Cbo.Free;
  Want.Free;
  Procs.Free;
  Refs.Free;
  inherited Destroy;
end;

const
  { A class must have at least this many body-bearing methods before the
    middle-man ratio is meaningful (a 1-2 method wrapper is not a smell). }
  MIDDLE_MAN_MIN_METHODS = 3;
  { FP-F2 (1.67) feature-envy: the implicit receiver, the member-access ref kind, and the bare ref kinds that use
    a name of the class's own state (a call of an own method, a read / write of an own field). }
  SELF_RECEIVER   = 'Self';
  REF_KIND_MEMBER = 'member-access';
  REF_KIND_WRITE = 'write';
  OWN_USE_KINDS: array[0..3] of string = (REF_KIND_CALL, 'read', 'write', REF_KIND_WRITE_THROUGH);

function IsMethodKind(AKind: TSymbolKind): Boolean;
begin
  Result:= AKind in [skMethod, skFunction, skProcedure, skConstructor, skDestructor];
end;

{ Raw source text of a tree-sitter node (empty on a null/out-of-range node). }
function NodeText(const N: TTSNode; const Src: TBytes): string;  // dl:ok param-name-prefix@ee00 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
var
  S, E, L: Integer;
begin
  Result:= '';
  if N.IsNull then Exit;
  S:= Integer(N.StartByte);
  E:= Integer(N.EndByte);
  L:= E - S;
  if (L <= 0) or (S < 0) or (E > Length(Src)) then Exit;
  Result:= TEncoding.UTF8.GetString(Src, S, L);
end;

{ SESSION 25 B1: ATTRIBUTION ONLY -- no optimisation is made on the strength of
  these numbers until they exist.

  `class-metrics` is 56-58 s of ORM3's `lint-all` and has never been looked at.
  Two candidates were proposed from reading the code, and reading the code is
  exactly what has already been wrong four times on the neighbouring
  `unresolved-name` bucket:

    1. ResolveTypeCategory, called per type_use ref per class with no memo, and
       running FindSymbolsByExactName underneath -- materialising every symbol
       that shares the name. That anti-pattern has been fixed three times in
       this codebase already.
    2. ComputeLCOM4 / ComputeMiddleMan, which re-parse method bodies.

  So: a timer AND A CALL COUNT for each, because "expensive per call" and
  "called far more often than anyone thought" are different defects with
  different fixes, and a bucket with no count cannot tell them apart. That
  mistake cost three sessions.

  GRtcSeen counts DISTINCT (lowercase name, file id) keys. It is not part of any
  fix -- it measures what the proposed memo's hit rate WOULD be, before the memo
  is written. Rows >> distinct keys means a memo pays; rows ~= distinct keys
  means it is pure overhead and candidate 1 is dead. The file id is in the key
  because it is the tie-break ResolveTypeCategory itself uses. }
var
  GBRtc, GBAnc, GBLcom, GBMm, GBCbo, GBRfc, GBFanInAll: Int64;
  GCRtc, GCAnc, GCLcom, GCMm, GCCbo, GCRfc           : Int64;
  GRtcSeen: TDictionary<string, Boolean>;

{ Split a heritage list ('TBar, IBaz') into trimmed names. }
function SplitHeritage(const AHeritage: string): TArray<string>;
var
  Parts: TArray<string>;
  I    : Integer       ;
begin
  Result:= nil;
  if Trim(AHeritage) = '' then Exit;
  Parts:= AHeritage.Split([',']);
  for I:= 0 to High(Parts) do
    if Trim(Parts[I]) <> '' then Result:= Result + [Trim(Parts[I])];
end;

class function TClassMetrics.Run(const AStore: ISymbolStore; const ACfg: TLintConfig;  // dl:ok cyclomatic-complexity@01d6, routine-nesting-depth@2f46 -- REVIEWED 2026-12-26 SELFLZ29: grown to cyclomatic-complexity 43, the reason stands; REVIEWED 2026-12-21 SPECGEN23: re-measured 34 after the nested IsFormShapedClass leaf-form guard (2 loops, 2 ifs); REVIEWED 2026-11-21 SLZ-S05: measured 32 (max 30); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain); REVIEWED 2026-12-15 v169 INT-ROLL7: the single-file fan-in filter (PERF3.1) was added; deferral stands; REVIEWED 2026-12-16 v169 INT-ROLL9: design-level finding on a routine whose cyclomatic-complexity deferral stands; REVIEWED 2026-12-16 v169 INT-ROLL9: 22 nested rule routines of one pass over the same class table; same deferral
  const ARuleId: string; const AOnlyFileId: Int64;
  const ARuleKept: TFunc<string, Boolean>): TArray<TLintFinding>;
var
  Inv         : TDictionary<Int64, TClassInfo>   ;
  ByName      : TDictionary<string, TList<Int64>>;
  ParentOf    : TDictionary<Int64, Int64>        ;
  HasExtParent: TDictionary<Int64, Boolean>      ;
  NocCount    : TDictionary<Int64, Integer>      ;
  Caches      : TRunCaches                       ; { N25: this run's per-file refs, defProc nodes and WantRule answers }
  { MEASURED, then written -- see RTC. LOCAL to this call, not a unit global,
    because the key carries a FILE ID and file ids are numbered per database: a
    process-lifetime memo would answer one store's question with another's. }
  RtcMemo     : TDictionary<string, TTypeCategory>;
  FanIn       : TDictionary<Int64, Integer>      ; { v0.81: target class id -> distinct inbound source count (Ca) }
  Findings    : TList<TLintFinding>              ;
  TNOC        : Integer                          ;
  TDIT        : Integer                          ;
  TRFC        : Integer                          ;
  TCBO        : Integer                          ;
  TLCOM       : Integer                          ;  // dl:ok local-var-casing@04fd -- REVIEWED 2026-11-21 SLZ-S05: TLCOM is the acronym LCOM with a T count prefix; PascalCase would read as a type name
  TFanOut     : Integer                          ;
  TFanIn      : Integer                          ;
  TFEnvy      : Integer                          ; { v0.82 feature-envy: minAccess floor }
  TInstPct    : Integer                          ; { v0.82 instability: I=Ce/(Ca+Ce) threshold, as a percent }
  TInstFloor  : Integer                          ; { v0.82 instability: noise floor on Ca+Ce (also guards div-by-zero) }
  CI          : TClassInfo                       ;
  NeedAllMembers: Boolean                        ; { T-04: load Methods/Fields for every class, not only AOnlyFileId's }
  FanInSrcFiles : TDictionary<Int64, Boolean>    ; { PERF3.1: nil = every source class; else the files that can feed a read Ca }
  FanInSrcTotal  : Integer                       ; { PERF3.1: classes ComputeAllFanIn visited / scanned (DRAGLINT_PROFILE) }
  FanInSrcScanned: Integer                       ;

  { --rule narrows; ARuleKept drops what the caller's final filter would drop. }
  function WantRule(const AId: string): Boolean;
  begin
    { N25: asked about 11 times per class; ARuleKept (the caller's filter: marker
      list + ShouldKeep) answers the same for an id within one run, so ask it once. }
    if Caches.Want.TryGetValue(AId, Result) then Exit;
    Result:= ((ARuleId = '') or (ARuleId = AId)) and
             ((not Assigned(ARuleKept)) or ARuleKept(AId));
    Caches.Want.Add(AId, Result);
  end;

  procedure Emit(const AId, AMsg: string; const AInfo: TClassInfo);
  var
    F: TLintFinding;
  begin
    F:= Default(TLintFinding);
    F.RuleId  := AId;
    F.Severity:= 'info';
    F.Message := AMsg;
    F.FilePath:= AInfo.Path;
    F.StartLine:= AInfo.DeclLine;
    F.StartCol := AInfo.DeclCol;
    F.EndLine  := AInfo.DeclLine;
    F.EndCol   := AInfo.DeclCol + Length(AInfo.Name);
    Findings.Add(F);
  end;

  { The ONE place this phase asks the store to classify a type name. It had three
    call sites; they are routed through here so the cost is measured once and, if
    a memo turns out to be warranted, there is a single place to put it.
    The distinct-key insert sits OUTSIDE the timed window on purpose -- it is
    instrumentation and must not be charged to the thing it is measuring. }
  function RTC(const AName: string; AFileId: Int64): TTypeCategory;
  begin
    Inc(GCRtc);
    var Key: string:= LowerCase(AName) + '|' + IntToStr(AFileId);
    GRtcSeen.AddOrSetValue(Key, True);
    var T0: Int64:= TStopwatch.GetTimeStamp;
    { MEMOISED on the measurement above, not on the code reading that proposed
      it: 266,715 calls over 7,568 DISTINCT (name, file) keys -- 97% of the calls
      re-ask a question already answered -- and this one routine was 40.99 s of
      the phase's 58.49 s. The other candidate the plan named (ComputeLCOM4 +
      ComputeMiddleMan re-parsing method bodies) measured 4.05 s combined and is
      not worth touching.

      The key is (LOWERCASE name, file id), matching what
      ResolveTypeCategory itself does: Delphi identifiers are case-insensitive,
      and the file id is its tie-break when several symbols share a name.

      Underneath, each miss still runs FindSymbolsByExactName, which
      materialises EVERY symbol sharing the name -- the same anti-pattern this
      codebase has now fixed four times. The memo removes the repetition; it does
      not fix that, and a bounded store-side query would still be the better
      long-term shape. }
    if not RtcMemo.TryGetValue(Key, Result) then
    begin
      Result:= AStore.ResolveTypeCategory(AName, AFileId);
      RtcMemo.AddOrSetValue(Key, Result);
    end;
    Inc(GBRtc, TStopwatch.GetTimeStamp - T0);
  end;

  { N25: the file's refs, read once; the type_use and call subsets the per-class
    passes scan are filtered (and lower-cased) here, once per file. }
  function GetFileRefs(AFileId: Int64): TFileRefs;
  begin
    if Caches.Refs.TryGetValue(AFileId, Result) then Exit;
    Result:= TFileRefs.Create;
    Caches.Refs.Add(AFileId, Result);
    Result.Refs:= AStore.GetReferencesFromFile(AFileId);
    Inc(Caches.RefCount, Length(Result.Refs));
    var BareCalls: TArray<Int64>:= CallsWithoutParenthesesInFile(AStore, AFileId); { `N := FList.Count;` where Count is a method }
    var NT: Integer:= 0;
    var NC: Integer:= 0;
    SetLength(Result.TypeUseIdx, Length(Result.Refs));
    SetLength(Result.TypeUseLow, Length(Result.Refs));
    SetLength(Result.CallIdx, Length(Result.Refs));
    SetLength(Result.CallLow, Length(Result.Refs));
    for var I:= 0 to High(Result.Refs) do
    begin
      if Result.Refs[I].NameText = '' then Continue;
      if SameText(Result.Refs[I].Kind, 'type_use') then
      begin
        Result.TypeUseIdx[NT]:= I;
        Result.TypeUseLow[NT]:= LowerCase(Result.Refs[I].NameText);
        Inc(NT);
      end
      else if SameText(Result.Refs[I].Kind, REF_KIND_CALL) or HoldsRef(BareCalls, Result.Refs[I].Id) then
      begin
        Result.CallIdx[NC]:= I;
        Result.CallLow[NC]:= LowerCase(Result.Refs[I].NameText);
        Inc(NC);
      end;
    end;
    SetLength(Result.TypeUseIdx, NT);
    SetLength(Result.TypeUseLow, NT);
    SetLength(Result.CallIdx, NC);
    SetLength(Result.CallLow, NC);
  end;

  function GetRefs(AFileId: Int64): TArray<TReference>;
  begin
    Result:= GetFileRefs(AFileId).Refs;
  end;

  { v0.82: exact ref-attribution -- True if AEnclId (a ref's EnclosingSymbolId, the
    innermost enclosing routine) is one of AInfo's own methods. Replaces the
    line-range InAnyMethodBody span test with precise enclosing-symbol membership.
    N25: a binary search of the sorted MethodIds; the old for-in over Methods
    copied a whole TSymbol record per method per reference. }
  function EnclosedByOwnMethod(const AInfo: TClassInfo; AEnclId: Int64): Boolean;
  var
    Idx: Integer;
  begin
    Result:= (AEnclId > 0) and TArray.BinarySearch<Int64>(AInfo.MethodIds, AEnclId, Idx);
  end;

  { N25: the defProc nodes of PF's tree, from one walk per file (see TFileProcs). }
  function GetFileProcs(const pFile: TParsedFile): TFileProcs;

    procedure CollectDefProcNodes(const ANode: TTSNode);
    begin
      if ANode.IsNull then Exit;
      if ANode.NodeType = 'defProc' then
      begin
        var Ln: Integer:= Integer(ANode.StartPoint.row) + 1;
        if not Result.ProcByLine.ContainsKey(Ln) then Result.ProcByLine.Add(Ln, ANode);
        Result.ProcNodes.Add(ANode);
      end;
      for var C:= 0 to ANode.NamedChildCount - 1 do CollectDefProcNodes(ANode.NamedChild(C));
    end;

  begin
    if Caches.Procs.TryGetValue(pFile.Tree, Result) then Exit;
    Result:= TFileProcs.Create;
    Caches.Procs.Add(pFile.Tree, Result);
    CollectDefProcNodes(pFile.Tree.RootNode);
  end;

  function InDeclSpan(const AInfo: TClassInfo; ALine: Integer): Boolean;
  begin
    Result:= InRange(ALine, AInfo.DeclLine, AInfo.DeclEndLine);
  end;

  procedure BuildInventory;
  var
    Fid : Int64          ;
    Path: string         ;
    Syms: TArray<TSymbol>;
    Kids: TArray<TSymbol>;
    S, K: TSymbol        ;
    Info: TClassInfo     ;
    Low : string         ;
    Lst : TList<Int64>   ;
  begin
    { T-04: ONE by-kind query for every class row, grouped by file, instead of
      materialising every symbol of every file (FindSymbolsByFile per file id,
      locals and params included) -- 3.2 s of a 7.5 s warm `lint BASICS.PAS` on
      ORM3. Iteration order is kept exactly: files in GetAllFileIds order, rows
      by (start_line, start_col) as FindSymbolsByFile ordered them, because the
      first class registered under a name is the one ResolveParents picks. }
    var ByFile: TObjectDictionary<Int64, TList<TSymbol>>:=
      TObjectDictionary<Int64, TList<TSymbol>>.Create([doOwnsValues]);
    try
    for S in AStore.FindSymbolsByKind(skClass.ToText, False, MaxInt) do
    begin
      var FileRows: TList<TSymbol>;
      if not ByFile.TryGetValue(S.FileId, FileRows) then
      begin
        FileRows:= TList<TSymbol>.Create;
        ByFile.Add(S.FileId, FileRows);
      end;
      FileRows.Add(S);
    end;
    for Fid in AStore.GetAllFileIds do
    begin
      var FileRows: TList<TSymbol>;
      if not ByFile.TryGetValue(Fid, FileRows) then Continue;
      Path:= AStore.GetFilePath(Fid);
      Syms:= FileRows.ToArray;
      TArray.Sort<TSymbol>(Syms, TComparer<TSymbol>.Construct(
        function(const L, R: TSymbol): Integer
        begin
          Result:= L.StartLine - R.StartLine;
          if Result = 0 then Result:= L.StartCol - R.StartCol;
        end));
      { C2.5: a forward stub (`TFoo = class;` completed later in this unit) is
        NOT a class. Left in, it entered ByName FIRST (lower line) and
        ResolveParents parented every `class(TFoo)` to the stub, so the real
        TFoo measured NOC 0 and the finding pointed at the stub. Only class rows
        are in hand, so the children test asks the store -- PairForwardStubs
        asks it LAST, for a same-name later twin only, so it runs rarely. }
      var StubOf: TArray<Integer>:= PairForwardStubs(Syms,
        function(const ASym: TSymbol): Boolean
        begin
          Result:= Length(AStore.FindAllChildSymbols(ASym.Id)) > 0;
        end);
      for var Idx:= 0 to High(Syms) do
      begin
        S:= Syms[Idx];
        if StubOf[Idx] >= 0 then Continue;
        if S.Kind = skClass then
        begin
          Info:= Default(TClassInfo);
          Info.Id         := S.Id;
          Info.Name       := S.Name;
          Info.FileId     := Fid;
          Info.Path       := Path;
          Info.DeclLine   := S.StartLine;
          Info.DeclCol    := S.StartCol;
          Info.DeclEndLine:= S.EndLine;
          Info.Heritage   := S.Heritage;
          { T-04: members are read only for the classes being MEASURED (this
            file's, under `lint <file>`) and by the two whole-inventory passes,
            fan-in/instability and feature-envy. Everywhere else a class is just
            a name + heritage for NOC/DIT, so skip one store query per class. }
          if NeedAllMembers or (Fid = AOnlyFileId) then
          begin
            Kids:= AStore.FindAllChildSymbols(S.Id);
            for K in Kids do
              if IsMethodKind(K.Kind) then Info.Methods:= Info.Methods + [TMember.Create(K)]
              else if K.Kind = skField then Info.Fields:= Info.Fields + [TMember.Create(K)]
              else if K.Kind = skProperty then Info.Props:= Info.Props + [TMember.Create(K)];
            SetLength(Info.MethodIds, Length(Info.Methods));
            for var MI:= 0 to High(Info.Methods) do Info.MethodIds[MI]:= Info.Methods[MI].Id;
            TArray.Sort<Int64>(Info.MethodIds);
          end;
          if not Inv.ContainsKey(Info.Id) then
          begin
            Inv.Add(Info.Id, Info);
            Low:= LowerCase(Info.Name);
            if not ByName.TryGetValue(Low, Lst) then
            begin
              Lst:= TList<Int64>.Create;
              ByName.Add(Low, Lst);
            end;
            Lst.Add(Info.Id);
          end;
        end; // if skClass
      end; // for Idx
    end; // for Fid
    finally
      ByFile.Free;
    end;
  end;

  { N25: a class's transitive ancestors, read once per run -- ComputeCBO (up to three
    rules) and ComputeAllFanIn each asked the store for the same class. GCAnc / GBAnc
    now count the store reads, not the asks. }
  function Ancestors(AId: Int64): TArray<TTypeAncestor>;
  begin
    if Caches.Anc.TryGetValue(AId, Result) then Exit;
    Inc(GCAnc);
    var TAnc: Int64:= TStopwatch.GetTimeStamp;
    Result:= AStore.GetTransitiveAncestors(AId);
    Inc(GBAnc, TStopwatch.GetTimeStamp - TAnc);
    Caches.Anc.Add(AId, Result);
  end;

  { The class of ASame that the heritage entry AName of AId is bound to. False: the entry means a class outside the project.
    ASame holds every class of that name: the first of them was taken for the parent until 2.8. }
  function ParentAmong(AId: Int64; const AName: string; ASame: TList<Int64>; out AParent: Int64): Boolean;
  begin
    AParent:= 0;
    for var Anc: TTypeAncestor in Ancestors(AId) do
      if SameText(Anc.Name, AName) or SameText(Anc.ResolvedName, AName) then
      begin
        if Anc.Resolved and ASame.Contains(Anc.SymbolId) then AParent:= Anc.SymbolId;
        Break;
      end;
    Result:= AParent > 0;
  end;

  { Resolve each class's direct class-parent (first heritage entry that resolves
    to a class). Internal parent -> ParentOf; external (RTL) parent -> HasExtParent. }
  procedure ResolveParents;
  var
    Info : TClassInfo    ;
    Names: TArray<string>;
    Nm   : string        ;
    Lst  : TList<Int64>  ;
    Parent: Int64        ;
  begin
    for Info in Inv.Values do
    begin
      Names:= SplitHeritage(Info.Heritage);
      for Nm in Names do
      begin
        if RTC(Nm, Info.FileId) <> tcClass then Continue;
        { first class-kind heritage entry is the parent }
        if ByName.TryGetValue(LowerCase(Nm), Lst) and ParentAmong(Info.Id, Nm, Lst, Parent) then
          ParentOf.AddOrSetValue(Info.Id, Parent)
        else
          HasExtParent.AddOrSetValue(Info.Id, True);
        Break;
      end;
    end;
  end;

  procedure ComputeNOC;
  var
    Pair: TPair<Int64, Int64>;
    Cur : Integer            ;
  begin
    for Pair in ParentOf do
    begin
      Cur:= 0;
      NocCount.TryGetValue(Pair.Value, Cur);
      NocCount.AddOrSetValue(Pair.Value, Cur + 1);
    end;
  end;

  { Depth of inheritance: hops up the internal parent chain; a known-but-unindexed
    (external/RTL) parent adds one final hop. Cycle-guarded, hard-capped at 32. }
  function ComputeDIT(AId: Int64): Integer;
  var
    Cur    : Int64            ;
    Depth  : Integer          ;
    Visited: TDictionary<Int64, Boolean>;
    P      : Int64            ;
  begin
    Depth:= 0;
    Cur:= AId;
    Visited:= TDictionary<Int64, Boolean>.Create;
    try
      while True do
      begin
        if Visited.ContainsKey(Cur) then Break;
        Visited.Add(Cur, True);
        if ParentOf.TryGetValue(Cur, P) then
        begin
          Inc(Depth);
          Cur:= P;
          if Depth >= 32 then Break;
        end
        else
        begin
          if HasExtParent.ContainsKey(Cur) then Inc(Depth);
          Break;
        end;
      end;
    finally
      Visited.Free;
    end;
    Result:= Depth;
  end;

  { Response for a class: own method count + distinct callee names invoked from
    within the class's method bodies (case-insensitive). }
  function ComputeRFC(const AInfo: TClassInfo): Integer;
  var
    FileRefs    : TFileRefs                ;
    Called: TDictionary<string, Boolean>;
  begin
    Called:= TDictionary<string, Boolean>.Create;
    try
      FileRefs:= GetFileRefs(AInfo.FileId);
      { N25: CallIdx is the calls with a NameText, already filtered by GetFileRefs. A property read is none, also
        when a getter runs for it. }
      for var K:= 0 to High(FileRefs.CallIdx) do
        if EnclosedByOwnMethod(AInfo, FileRefs.Refs[FileRefs.CallIdx[K]].EnclosingSymbolId) then
          Called.AddOrSetValue(FileRefs.CallLow[K], True);
      Result:= Length(AInfo.Methods) + Called.Count;
    finally
      Called.Free;
    end;
  end;

  { Efferent coupling: distinct OTHER classes named (type_use) in the class's decl
    span or method bodies. Excludes self and the class's transitive ancestors. }
  function ComputeCBO(const AInfo: TClassInfo): Integer;
  var
    Coupled: TDictionary<string, Boolean>;
    Exclude: TDictionary<string, Boolean>;
    Anc    : TArray<TTypeAncestor>       ;
    A      : TTypeAncestor               ;
    FileRefs: TFileRefs                   ;
    Nm     : string                      ;
  begin
    { N25: high-coupling, fan-out and instability each ask for the same class }
    if Caches.Cbo.TryGetValue(AInfo.Id, Result) then Exit;
    Coupled:= TDictionary<string, Boolean>.Create;
    Exclude:= TDictionary<string, Boolean>.Create;
    try
      Exclude.AddOrSetValue(LowerCase(AInfo.Name), True);
      Anc:= Ancestors(AInfo.Id);
      for A in Anc do
      begin
        if A.Name         <> '' then Exclude.AddOrSetValue(LowerCase(A.Name        ), True);
        { A late-resolved TYPE ALIAS is ONE ancestor under TWO names. Excluding
          only the written alias left the target counted as efferent coupling,
          which is exactly what an ancestor is defined not to be. }
        if A.ResolvedName <> '' then Exclude.AddOrSetValue(LowerCase(A.ResolvedName), True);
      end;
      { N25: TypeUseIdx is the type_use refs with a NameText (GetFileRefs). }
      FileRefs:= GetFileRefs(AInfo.FileId);
      for var K:= 0 to High(FileRefs.TypeUseIdx) do
      begin
        var RI: Integer:= FileRefs.TypeUseIdx[K];
        if not (InDeclSpan(AInfo, FileRefs.Refs[RI].StartLine) or EnclosedByOwnMethod(AInfo, FileRefs.Refs[RI].EnclosingSymbolId)) then Continue;
        Nm:= FileRefs.TypeUseLow[K];
        if Exclude.ContainsKey(Nm) then Continue;
        if RTC(FileRefs.Refs[RI].NameText, AInfo.FileId) = tcClass then
          Coupled.AddOrSetValue(Nm, True);
      end;
      Result:= Coupled.Count;
      Caches.Cbo.Add(AInfo.Id, Result);
    finally
      Exclude.Free;
      Coupled.Free;
    end;
  end;

  { v0.81 -- afferent coupling (Ca / fan-in), whole-project reverse aggregation.
    Builds the FanIn dictionary ONCE (target class id -> count of distinct OTHER
    classes that reference it). Inverts ComputeCBO's efferent logic: for each
    source class Src, recompute its set of coupled class NAMES exactly as
    ComputeCBO does (type_use refs in Src's decl span or method bodies, excluding
    Src itself and Src's transitive ancestors, deduped into a name set); then for
    each coupled name resolve to target class id(s) via ByName and add +1. Because
    each source's names are deduped, a source contributes at most +1 per target,
    so FanIn[t] = the number of distinct OTHER classes referencing class t.
    Caveat (same as CBO): resolution is name-based, so a coupled name shared by
    two classes in different units increments BOTH -- a documented over-count the
    CK suite already tolerates. Adds no new store calls; reuses GetRefs + ByName. }
  procedure ComputeAllFanIn;
  var
    Src    : TClassInfo                  ;
    Coupled: TDictionary<string, Boolean>;
    Exclude: TDictionary<string, Boolean>;
    Anc    : TArray<TTypeAncestor>       ;
    A      : TTypeAncestor               ;
    FileRefs: TFileRefs                   ;
    Nm     : string                      ;
    Tgts   : TList<Int64>                ;
    Tid    : Int64                       ;
    Cur    : Integer                     ;
    LastFile: Int64                      ;
  begin
    var ByFile: TArray<TClassInfo>:= Inv.Values.ToArray;
    TArray.Sort<TClassInfo>(ByFile, TComparer<TClassInfo>.Construct(
      function(const L, R: TClassInfo): Integer
      begin
        Result:= CompareValue(L.FileId, R.FileId);
        if Result = 0 then Result:= CompareValue(L.Id, R.Id);
      end));
    LastFile:= 0;
    for Src in ByFile do
    begin
      if Src.FileId <> LastFile then Caches.EnterFile;
      LastFile:= Src.FileId;
      Inc(FanInSrcTotal);
      { PERF3.1: `lint <file>` -- only a class in a file that names one of the
        file's classes can add to a Ca this run reads (see FanInSourceFiles). }
      if (FanInSrcFiles <> nil) and not FanInSrcFiles.ContainsKey(Src.FileId) then Continue;
      Inc(FanInSrcScanned);
      Coupled:= TDictionary<string, Boolean>.Create;
      Exclude:= TDictionary<string, Boolean>.Create;
      try
        Exclude.AddOrSetValue(LowerCase(Src.Name), True);
        Anc:= Ancestors(Src.Id);
        for A in Anc do
        begin
          if A.Name         <> '' then Exclude.AddOrSetValue(LowerCase(A.Name        ), True);
          { Same alias rule as ComputeCBO -- the two exclusion sets must agree, or
            Ca and CBO would disagree about what counts as an ancestor. }
          if A.ResolvedName <> '' then Exclude.AddOrSetValue(LowerCase(A.ResolvedName), True);
        end;
        FileRefs:= GetFileRefs(Src.FileId);
        for var K:= 0 to High(FileRefs.TypeUseIdx) do
        begin
          var RI: Integer:= FileRefs.TypeUseIdx[K];
          if not (InDeclSpan(Src, FileRefs.Refs[RI].StartLine) or EnclosedByOwnMethod(Src, FileRefs.Refs[RI].EnclosingSymbolId)) then Continue;
          Nm:= FileRefs.TypeUseLow[K];
          if Exclude.ContainsKey(Nm) then Continue;
          if RTC(FileRefs.Refs[RI].NameText, Src.FileId) = tcClass then
            Coupled.AddOrSetValue(Nm, True);
        end;
        { each deduped coupled name contributes +1 to every class id it resolves to }
        for Nm in Coupled.Keys do
          if ByName.TryGetValue(Nm, Tgts) then
            for Tid in Tgts do
            begin
              Cur:= 0;
              FanIn.TryGetValue(Tid, Cur);
              FanIn.AddOrSetValue(Tid, Cur + 1);
            end;
      finally
        Exclude.Free;
        Coupled.Free;
      end;
    end;
  end;

  { PERF3.1 (1.62): the files whose classes can add to the Ca of AOnlyFileId's
    classes -- the only Ca values `lint <file>` reads. ComputeAllFanIn adds +1 to
    a target only through a type_use ref whose LowerCase(NameText) is a ByName
    key of that target, i.e. the target's own lower-case name; so a file without
    such a ref contributes nothing and need not be scanned. One store query
    (FindRefsNamingInFiles over every file) replaces GetReferencesFromFile +
    ResolveTypeCategory for every class of the project: measured 11-12 s of a
    single-file lint on ORM3 CLIENT, for a unit with no class at all. Leaves
    FanInSrcFiles nil (scan everything) for lint-all. }
  procedure FanInSourceFiles;
  begin
    if AOnlyFileId <= 0 then Exit;
    FanInSrcFiles:= TDictionary<Int64, Boolean>.Create;
    var Names: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      for var T in Inv.Values do
        if T.FileId = AOnlyFileId then Names.AddOrSetValue(LowerCase(T.Name), True);
      if Names.Count = 0 then Exit;
      for var R in AStore.FindRefsNamingInFiles(AStore.GetAllFileIds, Names.Keys.ToArray) do
        if SameText(R.Kind, 'type_use') and Names.ContainsKey(LowerCase(R.NameText)) then
          FanInSrcFiles.AddOrSetValue(R.FileId, True);
    finally
      Names.Free;
    end;
  end;

  { LCOM4: connected components of the method graph. Nodes = body-bearing methods.
    Edge when two methods share an accessed field OR one calls the other. Field/
    call access is read from a complete AST re-walk of each method body. }
  function ComputeLCOM4(const AInfo: TClassInfo): Integer;
  var
    PF        : TParsedFile               ;
    BodyM     : TArray<TMember>           ;
    M         : TMember                   ;
    FieldNames: TDictionary<string, Boolean>;
    ProcByLine: TDictionary<Integer, TTSNode>;
    ProcNodes : TList<TTSNode>            ;
    IdSets    : TArray<TDictionary<string, Boolean>>;
    N, I      : Integer                   ;
    UF        : TArray<Integer>           ;
    Roots     : TDictionary<Integer, Boolean>;

    { Collects identifiers under ARoot's own body, stopping at any NESTED
      defProc boundary (a local procedure/function) so its identifiers don't
      fold into the enclosing method's set -- same idiom as CloneChecks.
      CollectLeaves: recurse everywhere except into a non-root defProc. }
    procedure CollectIdentifiers(const ARoot, ANode: TTSNode; ADst: TDictionary<string, Boolean>);
    var
      C: Integer;
      T: string ;
    begin
      if ANode.IsNull then Exit;
      if (not (ANode = ARoot)) and (ANode.NodeType = 'defProc') then Exit; { nested routine excluded }  // dl:ok nonminimal-bool@5274 -- REVIEWED 2026-11-21 SLZ-S05: autofix declined: rewriting to <> needs an operator<> on the node record type, not provable here
      if ANode.NodeType = 'identifier' then
      begin
        T:= LowerCase(NodeText(ANode, PF.Src));
        if T <> '' then ADst.AddOrSetValue(T, True);
      end;
      for C:= 0 to ANode.NamedChildCount - 1 do CollectIdentifiers(ARoot, ANode.NamedChild(C), ADst);
    end;

    { Fallback when no defProc starts exactly on ImplStartLine (line-numbering
      skew between the store and the parser): pick the defProc whose row range
      contains the target line. }
    function FindProcContainingLine(ALine: Integer): TTSNode;
    var
      P: TTSNode;
      S, E: Integer;
    begin
      Result:= Default(TTSNode);
      for P in ProcNodes do
      begin
        S:= Integer(P.StartPoint.row) + 1;
        E:= Integer(P.EndPoint.row) + 1;
        if InRange(ALine, S, E) then Exit(P);
      end;
    end;

    function Find(X: Integer): Integer;
    begin
      while UF[X] <> X do
      begin
        UF[X]:= UF[UF[X]];
        X:= UF[X];
      end;
      Result:= X;
    end;

    procedure Union(X, Y: Integer);
    var
      Rx, Ry: Integer;
    begin
      Rx:= Find(X);
      Ry:= Find(Y);
      if Rx <> Ry then UF[Rx]:= Ry;
    end;

    { Joins the methods that share a field, and those of which one names the other. Each name is looked at once for each
      method that holds it: comparing every pair of methods took minutes on classes with thousands of them. }
    procedure JoinConnected;
    var
      ByField, ByName: TDictionary<string, Integer>;  { lower-case name -> the first method that holds the field / bears the name }
      Other: Integer;
    begin
      ByField:= TDictionary<string, Integer>.Create;
      ByName := TDictionary<string, Integer>.Create;
      var Next: TArray<Integer>; { the next method of the same name (overloads); -1 = none }
      SetLength(Next, N);
      try
        for var A: Integer:= 0 to N - 1 do
        begin
          var Nm: string:= LowerCase(BodyM[A].Name);
          if not ByName.TryGetValue(Nm, Next[A]) then Next[A]:= -1;
          ByName.AddOrSetValue(Nm, A);
        end;
        for var A: Integer:= 0 to N - 1 do
          for var K: string in IdSets[A].Keys do
          begin
            if FieldNames.ContainsKey(K) then
              if ByField.TryGetValue(K, Other) then Union(A, Other) else ByField.Add(K, A);
            if not ByName.TryGetValue(K, Other) then Continue;
            while Other >= 0 do
            begin
              Union(A, Other);
              Other:= Next[Other];
            end;
          end;
      finally
        ByName.Free;
        ByField.Free;
      end;
    end;
  begin
    BodyM:= nil;
    for M in AInfo.Methods do
      if M.ImplStartLine > 0 then BodyM:= BodyM + [M];
    N:= Length(BodyM);
    if N <= 1 then Exit(N); { 0 or 1 body-method -> 0 or 1 component }

    PF:= TAstParseCache.Get(AInfo.Path);
    if PF.Tree = nil then Exit(1); { unparseable -> treat as cohesive }

    FieldNames:= TDictionary<string, Boolean>.Create;
    { N25: the file's defProc nodes, shared by every class of the file (owned by Caches.Procs) }
    var FP: TFileProcs:= GetFileProcs(PF);
    ProcByLine:= FP.ProcByLine;
    ProcNodes := FP.ProcNodes;
    SetLength(IdSets, N);
    SetLength(UF, N);
    try
      for M in AInfo.Fields do FieldNames.AddOrSetValue(LowerCase(M.Name), True);

      for I:= 0 to N - 1 do
      begin
        IdSets[I]:= TDictionary<string, Boolean>.Create;
        UF[I]:= I;
        var Node: TTSNode;
        if not ProcByLine.TryGetValue(BodyM[I].ImplStartLine, Node) then
          Node:= FindProcContainingLine(BodyM[I].ImplStartLine); { fallback: range containment }
        if not Node.IsNull then
          CollectIdentifiers(Node, Node, IdSets[I]);
      end;

      JoinConnected;


      Roots:= TDictionary<Integer, Boolean>.Create;
      try
        for I:= 0 to N - 1 do Roots.AddOrSetValue(Find(I), True);
        Result:= Roots.Count;
      finally
        Roots.Free;
      end;
    finally
      for I:= 0 to N - 1 do
        if IdSets[I] <> nil then IdSets[I].Free;
      FieldNames.Free;
    end;
  end;

  { Middle-man delegation scan (Fowler "Remove Middle Man"). For each body
    method, decides whether its body is a PURE single-statement delegation to a
    base FIELD of the class and, if so, to which field; then groups by target
    field and reports the dominant group. A method delegates when its body's one
    real statement (skipping begin/end) is EITHER an assignment 'Result :=
    <field>.X[(...)]' (lhs = Result or the method's own name) OR a bare void call
    '<field>.X[(...)];'. The delegate root must be a declared field (CI.Fields,
    case-insensitive) -- this both groups by "same object" and cuts false
    positives (delegation to a local/param/global is not a middle-man). The
    caller flags the class when Total >= MIDDLE_MAN_MIN_METHODS and the dominant
    group is a strict majority (BestCount * 2 > Total). }
  function ComputeMiddleMan(const AInfo: TClassInfo): TMiddleManResult;
  var
    PF        : TParsedFile               ;
    BodyM     : TArray<TMember>           ;
    M         : TMember                   ;
    FieldNames: TDictionary<string, Boolean>;
    ProcByLine: TDictionary<Integer, TTSNode>;
    ProcNodes : TList<TTSNode>            ;
    Groups    : TDictionary<string, Integer>;
    Display   : TDictionary<string, string> ; { lowercase field -> original casing }
    I         : Integer                   ;
    Field, Lo : string                    ;
    Cnt, Best : Integer                   ;
    Pair      : TPair<string, Integer>    ;

    function FindProcContainingLine(ALine: Integer): TTSNode;
    var
      P: TTSNode;
      S, E: Integer;
    begin
      Result:= Default(TTSNode);
      for P in ProcNodes do
      begin
        S:= Integer(P.StartPoint.row) + 1;
        E:= Integer(P.EndPoint.row) + 1;
        if InRange(ALine, S, E) then Exit(P);
      end;
    end;

    { The base (leftmost-rooted) identifier text of a delegate expression, or ''.
      Unwraps exprCall (entity: field), then walks the exprDot lhs: chain down to
      the deepest single identifier -- 'FImpl.X' -> 'FImpl', 'FA.FB.X' -> 'FA'. }
    function DelegateBaseField(ANode: TTSNode): string;
    var
      Cur, Lhs: TTSNode;
      Guard   : Integer;
    begin
      Result:= '';
      if ANode.IsNull then Exit;
      if ANode.NodeType = 'exprCall' then
        ANode:= ANode.ChildByField('entity');
      if ANode.IsNull then Exit;
      if ANode.NodeType <> 'exprDot' then Exit; { not a member access -> not a delegation }
      Cur:= ANode;
      Guard:= 0;
      while (not Cur.IsNull) and (Cur.NodeType = 'exprDot') and (Guard < 64) do
      begin
        Lhs:= Cur.ChildByField('lhs');
        if Lhs.IsNull then Exit;
        Cur:= Lhs;
        Inc(Guard);
      end;
      if (not Cur.IsNull) and (Cur.NodeType = 'identifier') then
        Result:= NodeText(Cur, PF.Src);
    end;

    { The single real statement of a block body (skips begin/end keyword nodes),
      or a null node when the body has zero or more than one real statement. }
    function SoleStatement(const ABlock: TTSNode): TTSNode;
    var
      C, RealN: Integer;
      Kid     : TTSNode;
    begin
      Result:= Default(TTSNode);
      RealN:= 0;
      for C:= 0 to ABlock.NamedChildCount - 1 do
      begin
        Kid:= ABlock.NamedChild(C);
        if Kid.IsNull then Continue;
        if Copy(Kid.NodeType, 1, 1) = 'k' then Continue; { kBegin / kEnd / kComment-ish keyword tokens }
        Inc(RealN);
        if RealN > 1 then Exit(Default(TTSNode)); { more than one statement -> not a delegation }
        Result:= Kid;
      end;
      if RealN <> 1 then Result:= Default(TTSNode);
    end;

    { The delegate field a defProc body forwards to, or '' if not a pure
      single-statement delegation. Recognises 'Result := <field>.X' assignments
      and bare '<field>.X;' void calls. AMethodName lets 'FnName := ...' (the
      old-style function-result assignment) count as a Result assignment. }
    function DelegationField(const ADefProc: TTSNode; const AMethodName: string): string;  // dl:ok too-many-exit-points@9645 -- REVIEWED 2026-11-21 SLZ-S05: 10 Exit statements; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    var
      Body, Stmt, Lhs, Rhs, Delegate: TTSNode;
      LhsTxt                        : string ;
    begin
      Result:= '';
      if ADefProc.IsNull then Exit;
      Body:= ADefProc.ChildByField('body');
      if Body.IsNull or (Body.NodeType <> 'block') then Exit;
      Stmt:= SoleStatement(Body);
      if Stmt.IsNull then Exit;

      Delegate:= Default(TTSNode);
      if Stmt.NodeType = 'assignment' then
      begin
        Lhs:= Stmt.ChildByField('lhs');
        if Lhs.IsNull or (Lhs.NodeType <> 'identifier') then Exit;
        LhsTxt:= NodeText(Lhs, PF.Src);
        if not (SameText(LhsTxt, 'Result') or SameText(LhsTxt, AMethodName)) then Exit;
        Rhs:= Stmt.ChildByField('rhs');
        if Rhs.IsNull then Exit;
        Delegate:= Rhs;
      end
      else if Stmt.NodeType = 'statement' then
      begin
        { bare void call is wrapped in a 'statement' node with one named child }
        if Stmt.NamedChildCount <> 1 then Exit;
        Delegate:= Stmt.NamedChild(0);
      end
      else if (Stmt.NodeType = 'exprCall') or (Stmt.NodeType = 'exprDot') then
        Delegate:= Stmt { defensive: an unwrapped bare expression }
      else
        Exit;

      if Delegate.IsNull then Exit;
      if not ((Delegate.NodeType = 'exprDot') or (Delegate.NodeType = 'exprCall')) then Exit;
      Result:= DelegateBaseField(Delegate);
    end;

  begin
    Result:= Default(TMiddleManResult);
    BodyM:= nil;
    for M in AInfo.Methods do
      if M.ImplStartLine > 0 then BodyM:= BodyM + [M];
    Result.Total:= Length(BodyM);
    if Result.Total < MIDDLE_MAN_MIN_METHODS then Exit;

    PF:= TAstParseCache.Get(AInfo.Path);
    if PF.Tree = nil then Exit; { unparseable -> no delegation signal }

    FieldNames:= TDictionary<string, Boolean>.Create;
    { N25: the file's defProc nodes, shared by every class of the file (owned by Caches.Procs) }
    var FP: TFileProcs:= GetFileProcs(PF);
    ProcByLine:= FP.ProcByLine;
    ProcNodes := FP.ProcNodes;
    Groups    := TDictionary<string, Integer>.Create;
    Display   := TDictionary<string, string>.Create;
    try
      for M in AInfo.Fields do FieldNames.AddOrSetValue(LowerCase(M.Name), True);

      for I:= 0 to High(BodyM) do
      begin
        var Node: TTSNode;
        if not ProcByLine.TryGetValue(BodyM[I].ImplStartLine, Node) then
          Node:= FindProcContainingLine(BodyM[I].ImplStartLine);
        if Node.IsNull then Continue;
        Field:= DelegationField(Node, BodyM[I].Name);
        if Field = '' then Continue;
        Lo:= LowerCase(Field);
        if not FieldNames.ContainsKey(Lo) then Continue; { delegate to a real field only }
        Groups.TryGetValue(Lo, Cnt);
        Groups.AddOrSetValue(Lo, Cnt + 1);
        if not Display.ContainsKey(Lo) then Display.Add(Lo, Field);
      end;

      Best:= 0;
      for Pair in Groups do
        if Pair.Value > Best then
        begin
          Best:= Pair.Value;
          if not Display.TryGetValue(Pair.Key, Result.BestField) then
            Result.BestField:= Pair.Key;
        end;
      Result.BestCount:= Best;
    finally
      Display.Free;
      Groups.Free;
      FieldNames.Free;
    end;
  end;

  { v0.82 feature-envy (#14, category refactoring, info, OFF-by-default), receivers bound by type in FP-F2 (1.67).
    For class C, group C's refs by their enclosing method M (EnclosingSymbolId, one of C's own methods) and split
    them: a bare (or Self.) use of one of C's own fields or methods -- C's or a project ancestor's -- is an 'own'
    access, and so is a call or member access through one of C's own fields (delegation to a collaborator the
    class holds is its own state); a call or member access on a parameter or local whose DECLARED type is exactly
    one indexed class X is a 'foreign' access to X (or own when X = C). Everything else is skipped: a bare name C
    does not declare (an RTL Format, a global routine), an untyped or library-typed receiver, an ambiguous type
    name. Flag M when the most-envied class X's foreign count strictly exceeds M's own count AND meets the
    minAccess floor. Emits at M's DECLARATION line so two envious methods of one class produce distinct
    findings. Measured before FP-F2 (MEASURE-ON 2026-12-04): 0 TP of 36 samples -- receivers were bound by bare
    member name (FieldByName / Add / Format matched an unrelated project class) and own fields were not counted. }
  function IsPlainIdent(const AText: string): Boolean;
  begin
    Result:= AText <> '';
    for var Ch in AText do
      if not CharInSet(Ch, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then Exit(False);
  end;

  function SpotKey(const ARef: TReference): string;
  begin
    Result:= Format('%d:%d:%s', [ARef.StartLine, ARef.StartCol, LowerCase(ARef.NameText)]);
  end;

  function ReceiverClass(AEnclId: Int64; const AHead: string): Int64;
  var
    Lst: TList<Int64>;
  begin
    Result:= 0;
    if (AHead = '') or (AHead.IndexOfAny(['(', '[', '^']) >= 0) then Exit;
    var Decl: TSymbol:= AStore.FindChildSymbolByName(AEnclId, AHead);
    if (Decl.Id <= 0) or (Decl.Kind not in [skParam, skLocalVar]) then Exit;
    var Leaf: string:= Trim(Decl.Signature);
    var P: Integer:= Pos('<', Leaf);
    if P > 0 then Leaf:= Copy(Leaf, 1, P - 1);
    P:= LastDelimiter('.', Leaf);
    if P > 0 then Leaf:= Copy(Leaf, P + 1, MaxInt);
    if not ByName.TryGetValue(LowerCase(Trim(Leaf)), Lst) then Exit;
    var Same: TArray<TSymbol>:= nil;
    for var Id: Int64 in Lst do Same:= Same + [AStore.GetSymbolById(Id)];
    { of two classes of one name, the one the method's unit can see }
    if Length(Same) > 1 then Same:= InReach(AStore, Decl.FileId, Same);
    if Length(Same) = 1 then Result:= Same[0].Id;
  end;

  { FPHARV27-A: the project class of a local AHead whose object the routine itself creates (S:= TShard.Create, or the
    same in its inline declaration): a method that makes and fills an object is its creator, and no method of an object
    that does not exist yet can take over its work. ACreated holds SpotKey-like keys 'routine:line:class' of the Create
    calls, AWritten 'routine:line:name' of the writes. }
  function CreatesIt(AEnclId: Int64; const AHead: string; const ACreated, AWritten: TDictionary<string, Boolean>): Boolean;
  begin
    Result:= False;
    var Decl: TSymbol:= AStore.FindChildSymbolByName(AEnclId, AHead);
    if (Decl.Id <= 0) or (Decl.Kind <> skLocalVar) then Exit;
    var Leaf: string:= LowerCase(Trim(Decl.Signature));
    Leaf:= Copy(Leaf, LastDelimiter('.', Leaf) + 1, MaxInt);
    for var Key: string in ACreated.Keys do
    begin
      var Part: TArray<string>:= Key.Split([':']); { routine, line, class }
      if (Part[0] <> AEnclId.ToString) or (Part[2] <> Leaf) then Continue;
      if (Part[1] = Decl.StartLine.ToString) or AWritten.ContainsKey(Part[0] + ':' + Part[1] + ':' + LowerCase(AHead)) then Exit(True);
    end;
  end;

  { FPHARV27-A: the DUnitX attributes of a method that exists to drive another class: a test, or the set-up and clean-up
    around it. }
  function IsTestMethodAttribute(const AAttribute: string): Boolean;
  const
    NAMES: array[0..5] of string = ('Test', 'TestCase', 'Setup', 'SetupFixture', 'TearDown', 'TearDownFixture');
  begin
    Result:= False;
    for var N: string in NAMES do
      if SameText(AAttribute, N) or SameText(AAttribute, N + 'Attribute') then Exit(True);
  end;

  procedure ComputeFeatureEnvy(const AInfo: TClassInfo; AMinAccess: Integer);
  const
    ENVY_MIN_LEAD = 4; { accesses the other class must be ahead when the method also uses its own }
  var
    Refs   : TArray<TReference>              ;
    R      : TReference                      ;
    OwnNames: TDictionary<string, Boolean>   ; { FP-F2: lower names of the class's own fields and methods }
    CallSpots: TDictionary<string, Boolean>  ; { FP-F2: line:col:name of every call ref of the file }
    Tgt    : Int64                           ;
    Own    : TDictionary<Int64, Integer>     ; { method id -> own-class call count }
    Foreign: TDictionary<Int64, TDictionary<Int64, Integer>>; { method id -> (foreign class id -> count) }
    ForByX : TDictionary<Int64, Integer>     ;
    Cur    : Integer                         ;
    M      : TMember                          ;
    OwnC, MaxF: Integer                       ;
    EnviedX: Int64                           ;
    Pair   : TPair<Int64, Integer>           ;
    XInfo  : TClassInfo                      ;
    XName  : string                          ;
  begin
    Own    := TDictionary<Int64, Integer>.Create;
    Foreign:= TDictionary<Int64, TDictionary<Int64, Integer>>.Create;
    try
      OwnNames:= TDictionary<string, Boolean>.Create;
      CallSpots:= nil;
      var Created: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
      var Written: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
      try
        { the class's own state: its fields and methods and those of its project ancestors }
        var Cls: Int64:= AInfo.Id;
        var Seen: Integer:= 0;
        var Walk: TClassInfo;
        while (Cls <> 0) and Inv.TryGetValue(Cls, Walk) and (Seen <= Inv.Count) do
        begin
          for M in Walk.Fields do OwnNames.AddOrSetValue(LowerCase(M.Name), True);
          for M in Walk.Props do OwnNames.AddOrSetValue(LowerCase(M.Name), True);
          for M in Walk.Methods do OwnNames.AddOrSetValue(LowerCase(M.Name), True);
          Inc(Seen);
          if not ParentOf.TryGetValue(Cls, Cls) then Cls:= 0;
        end;
        Refs:= GetRefs(AInfo.FileId);
        { a call `X.Foo(..)` is recorded twice, as a call and as a member access at the same spot: count it once }
        CallSpots:= TDictionary<string, Boolean>.Create;
        for R in Refs do
          if SameText(R.Kind, REF_KIND_CALL) then CallSpots.AddOrSetValue(SpotKey(R), True);
        for R in Refs do
        begin
          var Spot: string:= Format('%d:%d:', [R.EnclosingSymbolId, R.StartLine]);
          if SameText(R.Kind, REF_KIND_WRITE) then Written.AddOrSetValue(Spot + LowerCase(R.NameText), True)
          else if StartsText('Create', R.NameText) and (R.ReceiverText <> '') then
            Created.AddOrSetValue(Spot + LowerCase(Copy(R.ReceiverText, LastDelimiter('.', R.ReceiverText) + 1, MaxInt)), True);
        end;
        for R in Refs do
        begin
          if R.NameText = '' then Continue;
          if SameText(R.Kind, REF_KIND_MEMBER) and CallSpots.ContainsKey(SpotKey(R)) then Continue;
          if not EnclosedByOwnMethod(AInfo, R.EnclosingSymbolId) then Continue;
          var Recv: string:= Trim(R.ReceiverText);
          { only a receiver that IS one identifier binds to a declared type: `P.Coll.Add` is a member of whatever Coll is,
            and the GetEnumerator / MoveNext a for-in over `P.Coll` records ride on such chains }
          if (Recv <> '') and not IsPlainIdent(Recv) then Continue;
          var Head: string:= Recv;
          if Head.IndexOf('.') > 0 then Head:= Head.Substring(0, Head.IndexOf('.'));
          if (Recv = '') or SameText(Head, SELF_RECEIVER) then
          begin
            if not MatchText(R.Kind, OWN_USE_KINDS) then Continue;
            { a bare (or Self.) use of a name: own when the class declares it -- an RTL Format or a global routine is
              never another class's method, whatever a project class happens to call its own members }
            if OwnNames.ContainsKey(LowerCase(R.NameText)) then Tgt:= AInfo.Id else Continue;
          end
          else if not (SameText(R.Kind, REF_KIND_CALL) or SameText(R.Kind, REF_KIND_MEMBER)) then Continue
          else if OwnNames.ContainsKey(LowerCase(Head)) then
            Tgt:= AInfo.Id  { delegation through an own field is the class's own state }
          else
          begin
            Tgt:= ReceiverClass(R.EnclosingSymbolId, Head);
            if Tgt = 0 then Continue;  { untyped, library or ambiguous receiver: neither own nor foreign }
            { FPFIX25-10B: a class of the shipped RTL / VCL source (indexed when the project closure reaches it) is a
              library class like any other -- nothing can be moved into TStrings or Exception }
            var TgtInfo: TClassInfo;
            if Inv.TryGetValue(Tgt, TgtInfo) and IsLibrarySource(TgtInfo.Path) then Continue;
          end;
          if Tgt = AInfo.Id then
          begin
            if not Own.TryGetValue(R.EnclosingSymbolId, Cur) then Cur:= 0;
            Own.AddOrSetValue(R.EnclosingSymbolId, Cur + 1);
          end
          else if not CreatesIt(R.EnclosingSymbolId, Head, Created, Written) then
          begin
            if not Foreign.TryGetValue(R.EnclosingSymbolId, ForByX) then
            begin
              ForByX:= TDictionary<Int64, Integer>.Create;
              Foreign.Add(R.EnclosingSymbolId, ForByX);
            end;
            if not ForByX.TryGetValue(Tgt, Cur) then Cur:= 0;
            ForByX.AddOrSetValue(Tgt, Cur + 1);
          end;
        end;
      finally
        Written.Free;
        Created.Free;
        CallSpots.Free;
        OwnNames.Free;
      end;

      { FPFIX25-10: a DUnitX [Test] / [TestCase] method exists to exercise another class: envy is its job }
      var TestIds: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
      try
      if AStore.HasAttributes then
        for var Atr: TAttributeRow in AStore.GetAttributes(AInfo.FileId) do
        begin
          var AName: string:= Copy(Atr.Name, LastDelimiter('.', Atr.Name) + 1, MaxInt);
          if IsTestMethodAttribute(AName) then TestIds.AddOrSetValue(Atr.SymbolId, True);
          { FPHARV27-A: a helper of a [TestFixture] class drives the class under test for its tests }
          if (Atr.SymbolId = AInfo.Id) and (SameText(AName, 'TestFixture') or SameText(AName, 'TestFixtureAttribute')) then
            for M in AInfo.Methods do TestIds.AddOrSetValue(M.Id, True);
        end;
      { evaluate each method M of C against its most-envied foreign class }
      for M in AInfo.Methods do
      begin
        if not Foreign.TryGetValue(M.Id, ForByX) then Continue; { no foreign access -> not envious }
        if TestIds.ContainsKey(M.Id) then Continue;
        MaxF:= 0;
        EnviedX:= 0;
        for Pair in ForByX do
          if Pair.Value > MaxF then
          begin
            MaxF:= Pair.Value;
            EnviedX:= Pair.Key;
          end;
        OwnC:= 0;
        Own.TryGetValue(M.Id, OwnC);
        { FPFIX26-6: a class method has no instance whose data it could prefer; and a method that also uses its own class
          belongs elsewhere only when the other class is ahead by more than a few accesses (13 to 10 is no preference) }
        if M.IsClassMethod then Continue;
        if (OwnC > 0) and (MaxF - OwnC < ENVY_MIN_LEAD) then Continue;
        if (MaxF > OwnC) and (MaxF >= AMinAccess) then
        begin
          XName:= '?';
          if Inv.TryGetValue(EnviedX, XInfo) then XName:= XInfo.Name;
          var F: TLintFinding:= Default(TLintFinding);
          F.RuleId   := 'feature-envy';
          F.Severity := 'info';
          F.Message  := Format('Feature envy: %s.%s accesses %s %d times vs %d on its own class -- consider moving it there',
            [AInfo.Name, M.Name, XName, MaxF, OwnC]);
          F.FilePath := AInfo.Path;
          F.StartLine:= M.StartLine;
          F.StartCol := M.StartCol;
          F.EndLine  := M.StartLine;
          F.EndCol   := M.StartCol + Length(M.Name);
          Findings.Add(F);
        end;
      end;
      finally
        TestIds.Free;
      end;
    finally
      for var D in Foreign.Values do D.Free;
      Foreign.Free;
      Own.Free;
    end;
  end;

  { FPFIX25-10B (too-many-children): a base the project declares a metaclass for (`TFooClass = class of TFoo`) is a
    command / plugin registry: heirs are registered and created through the class reference, so a wide family is the
    design. Asked only for a base already over the limit (rare), one by-kind query each. }
  function HasMetaclass(const ACI: TClassInfo): Boolean;
  begin
    Result:= False;
    for var S: TSymbol in AStore.FindSymbolsByKind(KIND_CLASSREF, False, MaxInt) do
    begin
      var Target: string:= S.Heritage.Trim;
      if Target.LastDelimiter('.') >= 0 then Target:= Target.Substring(Target.LastDelimiter('.') + 1);
      if SameText(Target, ACI.Name) then Exit(True);
    end;
  end;

  { FPFIX25-10 (middle-man): a class that lists an interface (I + capital) in its heritage is an adapter or decorator;
    forwarding to the wrapped object is its contract, not a smell. }
  function ImplementsInterface(const ACI: TClassInfo): Boolean;
  begin
    Result:= False;
    for var Entry in ACI.Heritage.Split([',']) do
    begin
      var Leaf: string:= Entry.Trim([' ', '(', ')']);
      if Leaf.LastDelimiter('.') >= 0 then Leaf:= Leaf.Substring(Leaf.LastDelimiter('.') + 1);
      if (Length(Leaf) > 1) and (Leaf[1] = 'I') and CharInSet(Leaf[2], ['A'..'Z']) then Exit(True);
    end;
  end;

  { True when the class carries DUnitX's [TestFixture]. }
  function IsTestFixtureClass(const ACI: TClassInfo): Boolean;
  begin
    Result:= False;
    if not AStore.HasAttributes then Exit;
    for var Atr: TAttributeRow in AStore.GetAttributes(ACI.FileId) do
      if Atr.SymbolId = ACI.Id then
      begin
        var AName: string:= Copy(Atr.Name, LastDelimiter('.', Atr.Name) + 1, MaxInt);
        if SameText(AName, 'TestFixture') or SameText(AName, 'TestFixtureAttribute') then Exit(True);
      end;
  end;

  { 2.8 PREC28-B: EReadError, not Edge: the name of an exception class }
  function IsExceptionName(const AName: string): Boolean;
  begin
    Result:= (Length(AName) > 1) and (AName[1] = 'E') and CharInSet(AName[2], ['A'..'Z']);
  end;

  { NOISEFIX-167 (high-response): a class whose response set the FRAMEWORK sizes -- a
    DUnitX [TestFixture] (one method per test case, each calling the code under test) or a
    designer-owned form (the root class of the .dfm beside its unit). DL noise audit:
    5 of 7 FPs were fixtures; ORM3: designer forms. }
  function IsFrameworkShapedClass(const ACI: TClassInfo): Boolean;
  begin
    Result:= IsDesignerFormClass(ACI.Path, ACI.Name) or IsTestFixtureClass(ACI);
  end;

  { SPECGEN23 (instability): a TForm / TFrame / TDataModule descendant is a leaf by definition -- the VCL
    instantiates it by name from the DFM, so nothing in the code depends on it and I is always near 100 %. }
  function IsFormShapedClass(const ACI: TClassInfo): Boolean;
  const
    FORM_ROOTS: array[0..4] of string = ('TForm', 'TCustomForm', 'TFrame', 'TCustomFrame', 'TDataModule');
  begin
    Result:= IsDesignerFormClass(ACI.Path, ACI.Name);
    if Result then Exit;
    for var Anc in Ancestors(ACI.Id) do
    begin
      var Short: string:= Copy(Anc.Name, LastDelimiter('.', Anc.Name) + 1, MaxInt);
      for var Root in FORM_ROOTS do
        if SameText(Short, Root) then Exit(True);
    end;
  end;

  { The classes the emit loop visits, in report order. }
  function ClassesToEmit: TArray<TClassInfo>;
  begin
    { DETERMINISTIC EMIT ORDER, and it is a correctness property of the REPORT
      rather than a cosmetic one.

      This loop used to walk Inv.Values directly. Inv is a
      TDictionary<Int64, TClassInfo> keyed by SYMBOL ID, and dictionary
      enumeration follows the hash layout -- so the order depends on the ids,
      and a reindex reassigns ids. Measured 2026-08-17 on ORM3: reindexing the
      SAME sources moved 61 findings (58 high-response, 2 low-cohesion, 1
      too-many-children) to different positions. Same 14,764 findings, same
      2,161,951 bytes, identical line multiset when sorted -- a different file.

      Why that matters more than it looks: byte-identity of `lint-all` stdout is
      this project's primary verification gate for every performance change. An
      output order that moves when the index is rebuilt makes that gate valid
      only WITHIN one index state, silently, and makes any report-to-report diff
      across a reindex show churn that is not there.

      Sorted by (path, decl line, decl col, name): the file and position a
      reader is sent to, which is stable across reindexes because it comes from
      the SOURCE, not from the index's internal numbering. }
    Result:= nil;
    { `lint <file>`: only this file's classes. Every finding below is emitted at
      its class (or, feature-envy, its class's method), so no finding of this
      file is lost; the relations they read (Inv, ParentOf, NocCount, FanIn)
      were all built from the whole store above. }
    for var CIv in Inv.Values do
      if (AOnlyFileId <= 0) or (CIv.FileId = AOnlyFileId) then
        Result:= Result + [CIv];
    TArray.Sort<TClassInfo>(Result, TComparer<TClassInfo>.Construct(
      function(const L, R: TClassInfo): Integer
      begin
        Result:= CompareText(L.Path, R.Path);
        if Result = 0 then Result:= L.DeclLine - R.DeclLine;
        if Result = 0 then Result:= L.DeclCol  - R.DeclCol ;
        if Result = 0 then Result:= CompareText(L.Name, R.Name);
      end));
  end;

begin
  Result:= nil;
  if AStore = nil then Exit;

  Inv         := TDictionary<Int64, TClassInfo>.Create;
  ByName      := TDictionary<string, TList<Int64>>.Create;
  ParentOf    := TDictionary<Int64, Int64>.Create;
  HasExtParent:= TDictionary<Int64, Boolean>.Create;
  NocCount    := TDictionary<Int64, Integer>.Create;
  Caches      := TRunCaches.Create;
  RtcMemo     := TDictionary<string, TTypeCategory>.Create;
  FanIn       := TDictionary<Int64, Integer>.Create;
  Findings    := TList<TLintFinding>.Create;
  FanInSrcFiles:= nil;
  try
    TNOC:= ACfg.ThresholdFor('too-many-children', 10);
    TDIT:= ACfg.ThresholdFor('deep-inheritance', 6);
    TRFC:= ACfg.ThresholdFor('high-response', DEFAULT_HIGH_RESPONSE);
    TCBO:= ACfg.ThresholdFor('high-coupling', 20);
    TLCOM:= ACfg.ThresholdFor('low-cohesion', 26);  // dl:ok large-magic-number@2258 -- REVIEWED 2026-11-21 SLZ-S05: literal 26,2258,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    TFanOut:= ACfg.ThresholdFor('fan-out', 20); { aliases CBO; field-tune }
    TFanIn := ACfg.ThresholdFor('fan-in', 20);  { field-tune }
    TFEnvy := ACfg.ThresholdFor('feature-envy', 3); { min foreign accesses to flag }
    TInstPct  := ACfg.ThresholdFor('instability', 80);       { percent form of I threshold (default 0.8) }
    TInstFloor:= ACfg.ThresholdFor('instability-floor', 5);  { noise floor on Ca+Ce; keeps Total > 0 }

    NeedAllMembers:= (AOnlyFileId <= 0) or WantRule('fan-in') or WantRule('instability')
                     or WantRule('feature-envy');
    var TInv: Int64:= TStopwatch.GetTimeStamp;
    BuildInventory;
    TInv:= TStopwatch.GetTimeStamp - TInv;
    var TPar: Int64:= TStopwatch.GetTimeStamp;
    ResolveParents;
    TPar:= TStopwatch.GetTimeStamp - TPar;
    ComputeNOC;
    { FanIn feeds exactly two rules, both OFF by default; it is the costliest pass
      here (6.3 s of a single-file lint on ORM3), and with ARuleKept supplied the
      final filter would have dropped everything it led to. }
    var FanInWanted: Boolean:= WantRule('fan-in') or WantRule('instability');
    var TFI: Int64:= TStopwatch.GetTimeStamp;
    FanInSrcTotal  := 0;
    FanInSrcScanned:= 0;
    if FanInWanted then
    begin
      FanInSourceFiles;
      ComputeAllFanIn;
    end;
    Inc(GBFanInAll, TStopwatch.GetTimeStamp - TFI);

    var Ordered: TArray<TClassInfo>:= ClassesToEmit;

    var LastFile: Int64:= 0;
    for CI in Ordered do  { file by file }
    begin
      if CI.FileId <> LastFile then
      begin
        Caches.EnterFile;
        Caches.Procs.Clear;
        TAstParseCache.Clear;  { else the trees of all files stay until the end: 2 GB on the RTL }
      end;
      LastFile:= CI.FileId;
      if WantRule('too-many-children') then
      begin
        var N: Integer:= 0;
        NocCount.TryGetValue(CI.Id, N);
        { 2.8 PREC28-B: one exception class per kind of error is how a library is written }
        if (N > TNOC) and not IsExceptionName(CI.Name) and not IsFrameworkShapedClass(CI) and not IsFormShapedClass(CI) and not HasMetaclass(CI) then
          Emit('too-many-children',
            Format('High NOC: %s has %d direct subclasses (>%d) -- a wide, fragile base class', [CI.Name, N, TNOC]),
            CI);
      end;

      if WantRule('deep-inheritance') then
      begin
        var D: Integer:= ComputeDIT(CI.Id);
        if D > TDIT then
          Emit('deep-inheritance',
            Format('Deep inheritance: %s is %d levels deep (>%d) -- deep hierarchies are hard to follow', [CI.Name, D, TDIT]),
            CI);
      end;

      if WantRule('high-response') then
      begin
        Inc(GCRfc);
        var TR: Int64:= TStopwatch.GetTimeStamp;
        var Rfc: Integer:= ComputeRFC(CI);
        Inc(GBRfc, TStopwatch.GetTimeStamp - TR);
        if (Rfc > TRFC) and not IsFrameworkShapedClass(CI) then
          Emit('high-response',
            Format('High RFC: %s has a response set of %d (>%d) -- many methods and calls to test/understand', [CI.Name, Rfc, TRFC]),
            CI);
      end;

      if WantRule('high-coupling') then
      begin
        Inc(GCCbo);
        var TC: Int64:= TStopwatch.GetTimeStamp;
        var Cbo: Integer:= ComputeCBO(CI);
        Inc(GBCbo, TStopwatch.GetTimeStamp - TC);
        if Cbo > TCBO then
          Emit('high-coupling',
            Format('High CBO: %s is coupled to %d other classes (>%d) -- consider reducing dependencies', [CI.Name, Cbo, TCBO]),
            CI);
      end;

      if WantRule('low-cohesion') then
      begin
        Inc(GCLcom);
        var TL: Int64:= TStopwatch.GetTimeStamp;
        var Lc: Integer:= ComputeLCOM4(CI);
        Inc(GBLcom, TStopwatch.GetTimeStamp - TL);
        if (Lc > TLCOM) and not IsFrameworkShapedClass(CI) and not IsFormShapedClass(CI) then
          Emit('low-cohesion',
            Format('Low cohesion: %s has LCOM4=%d (>%d) -- the class may combine unrelated responsibilities; consider splitting', [CI.Name, Lc, TLCOM]),
            CI);
      end;

      if WantRule('middle-man') then
      begin
        Inc(GCMm);
        var TM: Int64:= TStopwatch.GetTimeStamp;
        var MM: TMiddleManResult:= ComputeMiddleMan(CI);
        Inc(GBMm, TStopwatch.GetTimeStamp - TM);
        { FPHARV27-B: each test of a DUnitX fixture hands its case to the recorder or rig the fixture owns; that is its shape }
        if (MM.Total >= MIDDLE_MAN_MIN_METHODS) and (MM.BestCount * 2 > MM.Total) and not ImplementsInterface(CI)
          and not IsTestFixtureClass(CI) then
          Emit('middle-man',
            Format('Middle man: %s forwards %d of %d methods to field ''%s'' -- consider removing the middle man (inline the delegate or expose it).', [CI.Name, MM.BestCount, MM.Total, MM.BestField]),
            CI);
      end;

      if WantRule('fan-out') then
      begin
        { efferent coupling (Ce); intentionally aliases high-coupling/CBO -- ships
          OFF by default so it does not double-fire with the ON high-coupling rule }
        var Ce: Integer:= ComputeCBO(CI);
        if Ce > TFanOut then
          Emit('fan-out',
            Format('High fan-out: %s depends on %d other classes (>%d) -- high efferent coupling; this class is fragile to changes in its dependencies', [CI.Name, Ce, TFanOut]),
            CI);
      end;

      if WantRule('fan-in') then
      begin
        { afferent coupling (Ca): distinct OTHER classes that reference this one }
        var Ca: Integer:= 0;
        FanIn.TryGetValue(CI.Id, Ca);
        if Ca > TFanIn then
          Emit('fan-in',
            Format('High fan-in: %s is referenced by %d other classes (>%d) -- a widely-depended-on hub; changes here ripple widely', [CI.Name, Ca, TFanIn]),
            CI);
      end;

      if WantRule('instability') then
      begin
        { v0.82 (#11): I = Ce/(Ca+Ce) as an integer percent, cross-multiplied to
          avoid floats/div-by-zero. Flag only near the unstable extreme (high Ce,
          low Ca) and only above the noise floor -- ignore trivially-coupled classes. }
        var Ce: Integer:= ComputeCBO(CI);
        var Ca: Integer:= 0;
        FanIn.TryGetValue(CI.Id, Ca);
        var Total: Integer:= Ca + Ce;
        if (Total >= TInstFloor) and not IsFormShapedClass(CI) and (Ce * 100 >= TInstPct * Total) then
          Emit('instability',
            Format('Unstable: %s has instability I=%d%% (Ce=%d efferent, Ca=%d afferent, >=%d%%) -- depends on many, %s; a change in any of them can force a change here, so keep stable code from depending on it',
                   [CI.Name, (Ce * 100) div Total, Ce, Ca, TInstPct, (if Ca = 0 then 'nothing depends on it' else 'few depend on it')]),
            CI);
      end;

      if WantRule('feature-envy') then
        { OFF-by-default (#14): emits at the envious method's decl line, not CI's }
        ComputeFeatureEnvy(CI, TFEnvy);
    end;

    { SESSION 25 B1 attribution. Printed only under DRAGLINT_PROFILE, on stderr,
      beside the phase total the CLI already prints -- so the parts and the whole
      are read together and a large remainder is visible as a remainder. }
    if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then
    begin
      Writeln(ErrOutput, Format('  CLASS-METRICS BREAKDOWN (%d class(es))', [Inv.Count]));
      Writeln(ErrOutput, Format('    %-26s %8.2f s (members loaded: %s)', ['BuildInventory', TInv / TStopwatch.Frequency,
        if NeedAllMembers then 'every class' else 'this file''s classes']));
      Writeln(ErrOutput, Format('    %-26s %8.2f s', ['ResolveParents', TPar / TStopwatch.Frequency]));
      Writeln(ErrOutput, Format('    %-26s %8.2f s (%d call(s), %d distinct (name,file) key(s))',
        ['ResolveTypeCategory', GBRtc / TStopwatch.Frequency, GCRtc, GRtcSeen.Count]));
      Writeln(ErrOutput, Format('    %-26s %8.2f s (%d call(s))', ['GetTransitiveAncestors', GBAnc  / TStopwatch.Frequency, GCAnc ]));
      Writeln(ErrOutput, Format('    %-26s %8.2f s (%d call(s))', ['ComputeCBO'            , GBCbo  / TStopwatch.Frequency, GCCbo ]));
      Writeln(ErrOutput, Format('    %-26s %8.2f s (%d call(s))', ['ComputeRFC'            , GBRfc  / TStopwatch.Frequency, GCRfc ]));
      Writeln(ErrOutput, Format('    %-26s %8.2f s (%d call(s))', ['ComputeLCOM4'          , GBLcom / TStopwatch.Frequency, GCLcom]));
      Writeln(ErrOutput, Format('    %-26s %8.2f s (%d call(s))', ['ComputeMiddleMan'      , GBMm   / TStopwatch.Frequency, GCMm  ]));
      Writeln(ErrOutput, Format('    %-26s %s', ['ComputeAllFanIn',
        if FanInWanted then Format('%8.2f s', [GBFanInAll / TStopwatch.Frequency])  // dl:ok locale-sensitive-conversion@b29a -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
        else 'skipped (fan-in, instability not kept)']));
      if FanInWanted then
        Writeln(ErrOutput, Format('    %-26s %d of %d class(es) scanned', ['fan-in sources', FanInSrcScanned, FanInSrcTotal]));
      Writeln(ErrOutput, Format('    %-26s %8d class(es)', ['per-class loop', Length(Ordered)]));
      Writeln(ErrOutput, '    (ResolveTypeCategory is called from INSIDE ComputeCBO/ComputeAllFanIn,');
      Writeln(ErrOutput, '     so its time is also counted in theirs -- the rows are not disjoint.)');
      Flush(ErrOutput);
    end;
    Result:= Findings.ToArray;
  finally
    for var L in ByName.Values do L.Free;
    ByName.Free;
    Inv.Free;
    ParentOf.Free;
    HasExtParent.Free;
    NocCount.Free;
    Caches.Free; { before TAstParseCache.Clear frees the trees its Procs keys name }
    RtcMemo.Free;
    FanInSrcFiles.Free;
    FanIn.Free;
    Findings.Free;
    TAstParseCache.Clear;
  end;
end;

initialization
  { Instrumentation only (see the counters' own note). Created once for the
    process; class-metrics runs once per lint-all, so there is nothing to reset
    between phases. }
  GRtcSeen:= TDictionary<string, Boolean>.Create;

finalization
  GRtcSeen.Free;

end.
