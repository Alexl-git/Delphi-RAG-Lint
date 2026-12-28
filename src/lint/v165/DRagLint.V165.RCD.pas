unit DRagLint.V165.RCD;

{ Wave v165 (1.65.0-alpha) lane RC-D -- the two coded rules of PLAN-RULES-166 section 5 (the other two, shift-count-out-of-range
  and sizeof-managed-type, are .scm rules). Both read one unit's parse tree plus the masked text of the node they look at
  (comments and string literals blanked).
  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism; INT adds the RuleCatalog row and HelpText).

  loop-index-exceeds-static-array (CWE-129, bug-patterns, default ON): `for I := A to B do` where B is an integer literal or a
    same-unit const with an integer value, and the body indexes `X[I]` (index exactly the counter) where X is declared in the
    unit as a one-dimensional static `array [lo .. hi] of ..` with literal or const bounds and B > hi (or A < lo). Silent:
    an index that is more than the bare counter, a non-constant bound, the counter assigned in the body, a name declared
    more than once with different shapes (another type, a dynamic array, other bounds), an access through `.`.
  setfocus-in-formcreate (ui, default ON): a routine the sibling .dfm binds as the root form's OnCreate (symbol_facts
    dfm_event `<root>.OnCreate`) whose body calls `X.SetFocus` or `SetFocus` -- the form is not visible yet, so the call
    raises EInvalidOperation. Silent: no index (Store nil), a call after an anonymous method / Queue / ForceQueue /
    Synchronize in the routine, a routine that mentions CanFocus before the call. }
interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a for-loop that indexes a static array past its declared upper bound (or below its lower bound).</summary>
  RULE_LOOP_INDEX_EXCEEDS_ARRAY = 'loop-index-exceeds-static-array';
  /// <summary>Rule id: SetFocus called from the handler the DFM binds as the form's OnCreate.</summary>
  RULE_SETFOCUS_IN_FORMCREATE = 'setfocus-in-formcreate';

type
  /// <summary>The RC-D rules over one parsed unit.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V165.RCD.TV165RCDRules.CheckFile (DRagLint.V165.RCD.pas)</para>
  /// <para>Used in units: DRagLint.V165.RCD</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcdChecks = class
  public
    /// <summary>Runs loop-index-exceeds-static-array over one unit.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>Findings in source order; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V165.RCD.TV165RCDRules.CheckFile (DRagLint.V165.RCD.pas)</para>
    /// <para>Calls: DRagLint.V165.RCD.TRcdRun.Create, DRagLint.V165.RCD.TRcdRun.RunLoopIndex</para>
    /// <para>Returns: LRun.RunLoopIndex</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V165.RCD.TRcdRun.Create"/>
    /// <seealso cref="DRagLint.V165.RCD.TRcdRun.RunLoopIndex"/>
    /// <seealso cref="DRagLint.V165.RCD.TRcdChecks.CheckSetFocus"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckLoopIndex(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
    /// <summary>Runs setfocus-in-formcreate over one unit.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <param name="ACreateHandlers">Lower-case `Class.Method` names the DFM binds as the root OnCreate.</param>
    /// <returns>Findings in source order; nil when none or when ACreateHandlers is empty.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V165.RCD.TV165RCDRules.CheckFile (DRagLint.V165.RCD.pas)</para>
    /// <para>Calls: DRagLint.V165.RCD.TRcdRun.Create, DRagLint.V165.RCD.TRcdRun.RunSetFocus</para>
    /// <para>Returns: nil; LRun.RunSetFocus(ACreateHandlers)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V165.RCD.TRcdRun.Create"/>
    /// <seealso cref="DRagLint.V165.RCD.TRcdRun.RunSetFocus"/>
    /// <seealso cref="DRagLint.V165.RCD.TRcdChecks.CheckLoopIndex"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckSetFocus(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode;
      const ACreateHandlers: TArray<string>): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v165 lane RC-D; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV165RCDRules = class
  public
    /// <summary>Declares every rule id this lane may emit (both are warnings, ON).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V165.RCD.TV165RCDRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.RCD.TV165RCDRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.RCD.TV165RCDRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: the RC-D rules this run enabled.</summary>
    /// <param name="ACtx">The file being linted; Store is used by setfocus-in-formcreate only (nil = silent).</param>
    /// <returns>Findings; nil when none, when no RC-D rule is enabled or the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V165.RCD.CreateHandlers, DRagLint.V165.RCD.TRcdChecks.CheckLoopIndex, DRagLint.V165.RCD.TRcdChecks.CheckSetFocus, DRagLint.V165.RCD.TV165RCDRules.CheckFile.Enabled, SameText, System.SysUtils.TEncoding.GetANSI, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TStringHelper.Contains/2, TreeSitter.TTSTree.RootNode</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V165.RCD.CreateHandlers"/>
    /// <seealso cref="DRagLint.V165.RCD.TRcdChecks.CheckLoopIndex"/>
    /// <seealso cref="DRagLint.V165.RCD.TRcdChecks.CheckSetFocus"/>
    /// <seealso cref="DRagLint.V165.RCD.TV165RCDRules.CheckFile.Enabled"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling form file; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V165.RCD.TV165RCDRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.RCD.TV165RCDRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.RCD.TV165RCDRules.CheckProject"/>
    /// <seealso cref="DRagLint.V165.RCD.TV165RCDRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V165.RCD.TV165RCDRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.RCD.TV165RCDRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.RCD.TV165RCDRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.RCD.TV165RCDRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; the lane has none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V165.RCD.TV165RCDRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.RCD.TV165RCDRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.RCD.TV165RCDRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.RCD.TV165RCDRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.Classes
  , System.IOUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  , DRagLint.V165.RCA
  ;

const
  SEVERITY = 'warning';
  N_ROUTINE = 'defProc';
  N_FOR = 'for';
  F_BODY = 'body';
  F_HEADER = 'header';
  RX_OPTS = [roIgnoreCase];
  UTF8_BOM_LEN = 3;
  BOM_B0 = $EF;
  BOM_B1 = $BB;
  BOM_B2 = $BF;
  UNKNOWN_SHAPE = 'X';
  BOUNDS_GROUP = 3;
  MSG_LOOP = 'The loop counter runs %s but %s is declared [%d .. %d]: the index leaves the array (range error or memory overwrite, CWE-129)';
  MSG_FOCUS = 'SetFocus in the form''s OnCreate handler: the form is not visible yet, so this raises EInvalidOperation -- set ActiveControl instead';

type
  { One run over one unit. }
  TRcdRun = class
  private
    FFile: string;
    FSrc: TBytes;
    FRoot: TTSNode;
    FOut: TList<TLintFinding>;
    FConsts: TDictionary<string, Int64>;
    FArrays: TDictionary<string, string>;
    procedure Report(const ANode: TTSNode; const AMasked: string; AOffset: Integer; const ARule, AMsg: string);
    function Eval(const AText: string; out AValue: Int64): Boolean;
    procedure LoadConsts(const AUnitText: string);
    procedure LoadArrays(const AUnitText: string);
    procedure CheckFor(const AFor: TTSNode);
  public
    constructor Create(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode);
    destructor Destroy; override;
    function RunLoopIndex: TArray<TLintFinding>;
    function RunSetFocus(const AHandlers: TArray<string>): TArray<TLintFinding>;
  end;

constructor TRcdRun.Create(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode);
begin
  inherited Create;
  FFile:= AFile;
  FSrc:= ASrc;
  FRoot:= ARoot;
  FOut:= TList<TLintFinding>.Create;
  FConsts:= TDictionary<string, Int64>.Create;
  FArrays:= TDictionary<string, string>.Create;
end;

destructor TRcdRun.Destroy;
begin
  FArrays.Free;
  FConsts.Free;
  FOut.Free;
  inherited Destroy;
end;

{ AOffset is 1-based into the masked text of ANode, which starts where the node starts. }
procedure TRcdRun.Report(const ANode: TTSNode; const AMasked: string; AOffset: Integer; const ARule, AMsg: string);
begin
  var LLine: Integer:= 0;  // dl:ok duplicate-code@a210 -- REVIEWED 2026-12-03 INT-165: sibling rule-lane scaffolding (per-lane provider pattern); merging lanes is a refactor of its own, not part of the 1.65 integration
  var LLineStart: Integer:= 1;
  for var I: Integer:= 1 to AOffset - 1 do
    if AMasked[I] = #10 then
    begin
      Inc(LLine);
      LLineStart:= I + 1;
    end;
  var LCol: Integer:= AOffset - LLineStart + 1;
  if LLine = 0 then LCol:= LCol + TAstParseCache.CharCol(FFile, ANode.StartPoint) - 1;
  var F: TLintFinding:= Default(TLintFinding);
  F.RuleId:= ARule;
  F.Severity:= SEVERITY;
  F.Message:= AMsg;
  F.FilePath:= FFile;
  F.StartLine:= Integer(ANode.StartPoint.Row) + 1 + LLine;
  F.StartCol:= LCol;
  F.EndLine:= F.StartLine;
  F.EndCol:= LCol + 1;
  FOut.Add(F);
end;

{ An integer literal (decimal, $hex, optional leading minus) or a same-unit const with an integer value. }
function TRcdRun.Eval(const AText: string; out AValue: Int64): Boolean;
begin
  var LText: string:= Trim(AText);
  AValue:= 0;
  Result:= False;
  if TRegEx.IsMatch(LText, '^-?\d+$') then Result:= TryStrToInt64(LText, AValue)
  else if TRegEx.IsMatch(LText, '^\$[0-9A-Fa-f]+$') then Result:= TryStrToInt64(LText, AValue)
  else if TRegEx.IsMatch(LText, '^[A-Za-z_]\w*$') then Result:= FConsts.TryGetValue(LowerCase(LText), AValue);
end;

{ `Name = 123;` / `Name: Integer = 123;`; a name defined twice with different values is dropped. }
procedure TRcdRun.LoadConsts(const AUnitText: string);
begin
  var LBad: THashSet<string>:= THashSet<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(AUnitText, '\b([A-Za-z_]\w*)\s*(?::\s*[\w.]+\s*)?=\s*(\$[0-9A-Fa-f]+|\d+)\s*;') do
    begin
      var LName: string:= LowerCase(M.Groups[1].Value);
      var LValue: Int64;
      if not TryStrToInt64(M.Groups[2].Value, LValue) then Continue;
      if FConsts.ContainsKey(LName) and (FConsts[LName] <> LValue) then LBad.Add(LName);
      FConsts.AddOrSetValue(LName, LValue);
    end;
    for var N: string in LBad do FConsts.Remove(N);
  finally
    LBad.Free;
  end;
end;

{ Every `Name: <type>` declaration: the value is `lo..hi` for a one-dimensional static array with evaluable bounds,
  UNKNOWN_SHAPE for anything else. A name seen with two different shapes becomes UNKNOWN_SHAPE. }
procedure TRcdRun.LoadArrays(const AUnitText: string);
begin
  for var M: TMatch in TRegEx.Matches(AUnitText,
    '(\b[A-Za-z_]\w*(?:\s*,\s*[A-Za-z_]\w*)*)\s*:\s*(?:packed\s+)?(array\s*\[([^\]]*)\]\s*of\b|array\s+of\b|[A-Za-z_][\w.]*)', RX_OPTS) do
  begin
    var LShape: string:= UNKNOWN_SHAPE;
    // Delphi's TGroupCollection ends at the last group that took part in the match
    if (M.Groups.Count > BOUNDS_GROUP) and M.Groups[BOUNDS_GROUP].Success then
    begin
      var LParts: TArray<string>:= M.Groups[BOUNDS_GROUP].Value.Split(['..']);
      var LLo, LHi: Int64;
      if (Length(LParts) = 2) and Eval(LParts[0], LLo) and Eval(LParts[1], LHi) then
        LShape:= IntToStr(LLo) + '..' + IntToStr(LHi);
    end;
    for var LName: string in M.Groups[1].Value.Split([',']) do
    begin
      var LKey: string:= LowerCase(Trim(LName));
      var LOld: string;
      if FArrays.TryGetValue(LKey, LOld) and (LOld <> LShape) then LShape:= UNKNOWN_SHAPE;
      FArrays.AddOrSetValue(LKey, LShape);
    end;
  end;
end;

{ True when the loop body tests the counter against the array's own bounds (if I <= High(A), if Length(A) > I): the indexed access is guarded.
  2.12: so does an if that compares the counter with a number or tests it with in: if (X >= 32) and (X <= 254), if Row <> 0. }
function IsGuarded(const ABody, ACounter, AArray: string): Boolean;
begin
  var LC: string:= TRegEx.Escape(ACounter);
  var LA: string:= TRegEx.Escape(AArray);
  var LBound: string:= '\b(?:High|Low|Length)\s*\(\s*' + LA + '\b';
  Result:= TRegEx.IsMatch(ABody, '\bif\b[^;]*(?:\b' + LC + '\b[^;]*' + LBound + '|' + LBound + '[^;]*\b' + LC + '\b)', RX_OPTS)
    or TRegEx.IsMatch(ABody, '\bif\b(?:(?!\bthen\b)[^;])*(?<![\w.\[])' + LC + '\s*(?:<>|[<>]=?|\bin\b)', RX_OPTS);
end;

{ The DFM text as ANSI, a UTF-8 BOM stripped (an IDE-saved text DFM may carry one; left in, it hides the root object line). }
function ReadDfmText(const APath: string): string;
begin
  var LBytes: TBytes:= TSourceFile.ReadAllBytes(APath);
  var LSkip: Integer:= 0;
  if (Length(LBytes) >= UTF8_BOM_LEN) and (LBytes[0] = BOM_B0) and (LBytes[1] = BOM_B1) and (LBytes[2] = BOM_B2) then LSkip:= UTF8_BOM_LEN;
  Result:= TEncoding.ANSI.GetString(LBytes, LSkip, Length(LBytes) - LSkip);
end;

procedure TRcdRun.CheckFor(const AFor: TTSNode);
begin
  var LMasked: string:= MaskCode(CmpText(FSrc, AFor));
  var LHead: TMatch:= TRegEx.Match(LMasked,
    '^\s*for\s+(?:var\s+)?([A-Za-z_]\w*)\s*(?::\s*[\w.]+)?\s*:=\s*(.+?)\s+(to|downto)\s+(.+?)\s+do\b', RX_OPTS + [roSingleLine]);
  if not LHead.Success then Exit;
  var LCounter: string:= LHead.Groups[1].Value;
  var LDown: Boolean:= SameText(LHead.Groups[3].Value, 'downto');
  var LA, LB: Int64;
  var LHaveA: Boolean:= Eval(LHead.Groups[2].Value, LA);
  var LHaveB: Boolean:= Eval(LHead.Groups[4].Value, LB);
  var LLoopHi, LLoopLo: Int64;
  var LHaveLo: Boolean;
  if LDown then
  begin
    if not LHaveA then Exit;
    LLoopHi:= LA;
    LLoopLo:= LB;
    LHaveLo:= LHaveB;
  end
  else
  begin
    if not LHaveB then Exit;
    LLoopHi:= LB;
    LLoopLo:= LA;
    LHaveLo:= LHaveA;
  end;
  var LBodyAt: Integer:= LHead.Index + LHead.Length;
  var LBody: string:= Copy(LMasked, LBodyAt, MaxInt);
  var LEsc: string:= TRegEx.Escape(LCounter);
  if TRegEx.IsMatch(LBody, '\b' + LEsc + '\s*:=', RX_OPTS) then Exit;
  var LRange: string:= Format('%d .. %d', [LLoopLo, LLoopHi]);
  if not LHaveLo then LRange:= 'to ' + IntToStr(LLoopHi);
  for var S: TMatch in TRegEx.Matches(LBody, '(?<![\w.])([A-Za-z_]\w*)\s*\[\s*' + LEsc + '\s*\]', RX_OPTS) do
  begin
    var LShape: string;
    if not (FArrays.TryGetValue(LowerCase(S.Groups[1].Value), LShape) and (LShape <> UNKNOWN_SHAPE)) then Continue;
    var LParts: TArray<string>:= LShape.Split(['..']);
    var LDeclLo: Int64:= StrToInt64(LParts[0]);
    var LDeclHi: Int64:= StrToInt64(LParts[1]);
    if IsGuarded(LBody, LCounter, S.Groups[1].Value) then Continue;
    if (LLoopHi > LDeclHi) or (LHaveLo and (LLoopLo < LDeclLo)) then
      Report(AFor, LMasked, LBodyAt + S.Index - 1, RULE_LOOP_INDEX_EXCEEDS_ARRAY,
        Format(MSG_LOOP, [LRange, S.Groups[1].Value, LDeclLo, LDeclHi]));
  end;
end;

function TRcdRun.RunLoopIndex: TArray<TLintFinding>;
begin
  var LFors: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    var LUnit: string:= MaskCode(CmpText(FSrc, FRoot));
    LoadConsts(LUnit);
    LoadArrays(LUnit);
    CmpCollect(FRoot, N_FOR, LFors);
    for var F: TTSNode in LFors do CheckFor(F);
  finally
    LFors.Free;
  end;
  Result:= FOut.ToArray;
end;

function TRcdRun.RunSetFocus(const AHandlers: TArray<string>): TArray<TLintFinding>;
begin
  var LDefs: TList<TTSNode>:= TList<TTSNode>.Create;
  var LSet: THashSet<string>:= THashSet<string>.Create(AHandlers);
  try
    CmpCollect(FRoot, N_ROUTINE, LDefs);
    for var D: TTSNode in LDefs do
    begin
      var LHeader: TTSNode:= D.ChildByField(F_HEADER);
      var LBodyNode: TTSNode:= D.ChildByField(F_BODY);
      if LHeader.IsNull or LBodyNode.IsNull then Continue;
      var LName: TMatch:= TRegEx.Match(CmpText(FSrc, LHeader), '\b(\w+)\s*\.\s*(\w+)\s*(?:\(|;|:)');
      if (not LName.Success) or not LSet.Contains(LowerCase(LName.Groups[1].Value + '.' + LName.Groups[2].Value)) then Continue;
      var LMasked: string:= MaskCode(CmpText(FSrc, LBodyNode));
      var LStop: TMatch:= TRegEx.Match(LMasked, '\b(ForceQueue|Queue|Synchronize|procedure|function|CanFocus)\b', RX_OPTS);
      for var M: TMatch in TRegEx.Matches(LMasked, '(?<![\w.])(?:[A-Za-z_]\w*\s*\.\s*)*SetFocus\s*(?:;|\bend\b)', RX_OPTS) do
      begin
        if LStop.Success and (LStop.Index < M.Index) then Continue;
        Report(LBodyNode, LMasked, M.Index, RULE_SETFOCUS_IN_FORMCREATE, MSG_FOCUS);
      end;
    end;
  finally
    LSet.Free;
    LDefs.Free;
  end;
  Result:= FOut.ToArray;
end;

class function TRcdChecks.CheckLoopIndex(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
begin
  var LRun: TRcdRun:= TRcdRun.Create(AFile, ASrc, ARoot);
  try
    Result:= LRun.RunLoopIndex;
  finally
    LRun.Free;
  end;
end;

class function TRcdChecks.CheckSetFocus(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode;
  const ACreateHandlers: TArray<string>): TArray<TLintFinding>;
begin
  Result:= nil;
  if Length(ACreateHandlers) = 0 then Exit;
  var LRun: TRcdRun:= TRcdRun.Create(AFile, ASrc, ARoot);
  try
    Result:= LRun.RunSetFocus(ACreateHandlers);
  finally
    LRun.Free;
  end;
end;

class procedure TV165RCDRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_LOOP_INDEX_EXCEEDS_ARRAY, 'bug-patterns', SEVERITY, 'A for loop whose constant bound runs past the ' +
    'declared bounds of a static array it indexes with the bare counter (X[I])', True));
  ADecls.Add(V151Rule(RULE_SETFOCUS_IN_FORMCREATE, 'ui', SEVERITY, 'SetFocus called from the handler the DFM binds as the ' +
    'form''s OnCreate: the form is not visible yet and the call raises EInvalidOperation', True));
end;

{ Lower-case `Class.Method` of every routine in the file the sibling DFM binds as `<root>.OnCreate` (the class is the root form's class). }
function CreateHandlers(const ACtx: TV151FileCtx): TArray<string>;
begin
  Result:= nil;
  if (ACtx.Store = nil) or (ACtx.DfmPath = '') or not TFile.Exists(ACtx.DfmPath) then Exit;
  var LRoot: TMatch:= TRegEx.Match(ReadDfmText(ACtx.DfmPath), '^\s*(?:object|inherited|inline)\s+(\w+)\s*:\s*(\w+)', [roIgnoreCase]);
  if not LRoot.Success then Exit;
  var LEvent: string:= LowerCase(LRoot.Groups[1].Value) + '.oncreate';
  var LList: TList<string>:= TList<string>.Create;
  try
    for var S: TSymbol in ACtx.Store.FindSymbolsByFile(ACtx.Path) do
      if SameText(ACtx.Store.GetSymbolFacts(S.Id).DfmEvent, LEvent) then
      begin
        // the qualified name ends in Class.Method; keep the last two segments
        var LParts: TArray<string>:= S.QualifiedName.Split(['.']);
        // the index tags a same-named method of ANOTHER class too: keep only the root form's own class
        if (Length(LParts) >= 2) and SameText(LParts[High(LParts) - 1], LRoot.Groups[2].Value) then LList.Add(LowerCase(LParts[High(LParts) - 1] + '.' + LParts[High(LParts)]));
      end;
    Result:= LList.ToArray;
  finally
    LList.Free;
  end;
end;

class function TV165RCDRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  var LLoop: Boolean:= Enabled(RULE_LOOP_INDEX_EXCEEDS_ARRAY);
  var LFocus: Boolean:= Enabled(RULE_SETFOCUS_IN_FORMCREATE);
  if not (LLoop or LFocus) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  if LLoop then Result:= TRcdChecks.CheckLoopIndex(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode);
  { 2.10: the handlers cost one read of the facts for each routine of the file; a file without the name has nothing to report }
  if LFocus and TEncoding.ANSI.GetString(LParsed.Src).Contains('SetFocus', True) then Result:= Result + TRcdChecks.CheckSetFocus(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, CreateHandlers(ACtx));
end;

class function TV165RCDRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@6b6a -- REVIEWED 2026-12-02 v165 RC-D: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV165RCDRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@1df0 -- REVIEWED 2026-12-02 v165 RC-D: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV165RCDRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@164f -- REVIEWED 2026-12-02 v165 RC-D: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
