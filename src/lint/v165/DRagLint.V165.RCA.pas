unit DRagLint.V165.RCA;

{ Wave v165 (1.65.0-alpha) lane RC-A -- the two coded rules of PLAN-RULES-166 section 2:
  RC-A.3 sql-add-without-clear and RC-A.4 memory-op-count-exceeds-buffer. Both read ONE unit's parse tree plus
  the masked text of each routine (comments and string literals blanked): no index, no library, no extractor fact.
  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism; INT adds the RuleCatalog rows and HelpText).

  sql-add-without-clear (CWE none, default OFF): inside one routine, `<R>.SQL.Add(..)` followed later by
    `<R>.Open / ExecSQL / Execute / Prepare / Active := True`, with no `<R>.SQL.Clear / Assign / SetText /
    Text := / := ` before the FIRST Add of R. Reported on that first Add line. Silent when R is a parameter of
    the routine, a local that is assigned `T..Create(` before the Add (fresh, empty SQL), or when a `with`
    precedes the Add (receiver unknown). R is compared case-insensitively with a leading `Self.` removed.

  memory-op-count-exceeds-buffer (CWE-787 / CWE-805, default ON): Move(Src, Dst, N), CopyMemory / MoveMemory(Dst,
    Src, N) and FillChar(Dst, N, V) where Dst (and Src) are plain identifiers of KNOWN size and N is either
    SizeOf(X) with X a different known-size variable larger than Dst, or an integer literal larger than Dst.
    Known size: the one-byte, two-byte, four-byte and eight-byte scalar types and `array[lo..hi] of E` with
    literal bounds and a known E. Declared types come from the routine's locals and parameters, then from the
    unit's own global variables (a name declared twice with different types is unknown). Every other operand
    (records, pointers, `P^`, subscripts, open or dynamic arrays, strings, a type declared in another unit) is
    unknown and the call stays silent. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: SQL.Add on a query whose SQL was never cleared before the first Add.</summary>
  RULE_SQL_ADD_WITHOUT_CLEAR = 'sql-add-without-clear';
  /// <summary>Rule id: a Move / CopyMemory / MoveMemory / FillChar count larger than the destination.</summary>
  RULE_MEMORY_OP_COUNT = 'memory-op-count-exceeds-buffer';

/// <summary>The text with comments and string-literal contents blanked; line breaks and length are kept.</summary>
/// <param name="AText">Source text.</param>
/// <returns>Text of the same length where an offset is an offset in AText.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V165.RCA.TRcaRun.Run (DRagLint.V165.RCA.pas), DRagLint.V165.RCC.TRccRun.Run (DRagLint.V165.RCC.pas), DRagLint.V165.RCD.TRcdRun.CheckFor (DRagLint.V165.RCD.pas), DRagLint.V165.RCD.TRcdRun.RunLoopIndex (DRagLint.V165.RCD.pas), DRagLint.V165.RCD.TRcdRun.RunSetFocus (DRagLint.V165.RCD.pas) (+8 more)</para>
/// <para>Calls: DRagLint.Core.TextBlocks.HideTextBlocks, DRagLint.V165.RCA.MaskCode.Blank, Min</para>
/// <para>Returns: HideTextBlocks(AText)</para>
/// <para>Complexity: 21 (cyclomatic, outer body), 55 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.TextBlocks.HideTextBlocks"/>
/// <seealso cref="DRagLint.V165.RCA.MaskCode.Blank"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MaskCode(const AText: string): string;

type
  /// <summary>The two RC-A rules over one parsed unit.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V165.RCA.TRcaRun.CheckMemOps.SizeOfVar (DRagLint.V165.RCA.pas), DRagLint.V165.RCA.TV165RCARules.CheckFile (DRagLint.V165.RCA.pas)</para>
  /// <para>Used in units: DRagLint.V165.RCA</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcaChecks = class
  public
    /// <summary>Byte size of a declared type text, when it is one of the known shapes.</summary>
    /// <param name="ATypeText">Type text; blanks and case are ignored (array [0 .. 9] of Byte).</param>
    /// <param name="ASize">The size in bytes when known.</param>
    /// <returns>True when ASize is known; False for records, pointers, strings, dynamic arrays and the like.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V165.RCA.TRcaChecks.KnownSize (DRagLint.V165.RCA.pas), DRagLint.V165.RCA.TRcaRun.CheckMemOps.SizeOfVar (DRagLint.V165.RCA.pas)</para>
    /// <para>Calls: Copy, DRagLint.Core.DelphiName.TNameRegEx.Match/3, DRagLint.V165.RCA.Squeeze, DRagLint.V165.RCA.TRcaChecks.KnownSize, Int64, System.StrUtils.MatchStr, System.SysUtils.TryStrToInt, System.SysUtils.TStringHelper.StartsWith/1</para>
    /// <para>Returns: True; M.Success and TryStrToInt(M.Groups[1].Value, LLow) and TryStrToInt(M.Groups[2].Value, LHigh) and KnownSize(M.Groups[3].Value, LElem); (LCount &gt; 0) and (LElem &lt;= High(Int64) div LCount)</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 23 lines (full implementation)</para>
    /// <para>Recursive</para>
    /// <para>Mutates: ASize (out)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Match"/>
    /// <seealso cref="DRagLint.V165.RCA.Squeeze"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="System.SysUtils.TryStrToInt"/>
    /// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function KnownSize(const ATypeText: string; out ASize: Int64): Boolean; static;
    /// <summary>Runs the wanted RC-A rules over one unit.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <param name="ASqlAdd">Compute sql-add-without-clear.</param>
    /// <param name="AMemOp">Compute memory-op-count-exceeds-buffer.</param>
    /// <returns>Findings in source order per routine; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V165.RCA.TV165RCARules.CheckFile (DRagLint.V165.RCA.pas)</para>
    /// <para>Calls: DRagLint.V165.RCA.TRcaRun.Create, DRagLint.V165.RCA.TRcaRun.Run</para>
    /// <para>Returns: LRun.Run(ASqlAdd, AMemOp)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V165.RCA.TRcaRun.Create"/>
    /// <seealso cref="DRagLint.V165.RCA.TRcaRun.Run"/>
    /// <seealso cref="DRagLint.V165.RCA.TRcaChecks.KnownSize"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode;
      ASqlAdd, AMemOp: Boolean): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v165 lane RC-A; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV165RCARules = class
  public
    /// <summary>Declares every rule id this lane may emit (sql-add-without-clear OFF, the other ON; both warnings).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V165.RCA.TV165RCARules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.RCA.TV165RCARules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.RCA.TV165RCARules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: the RC-A rules this run enabled, from the parse tree.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when no RC-A rule is enabled or the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V165.RCA.TRcaChecks.Check, DRagLint.V165.RCA.TV165RCARules.CheckFile.Enabled, SameText, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; TRcaChecks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, LSql, LMem)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V165.RCA.TRcaChecks.Check"/>
    /// <seealso cref="DRagLint.V165.RCA.TV165RCARules.CheckFile.Enabled"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <seealso cref="DRagLint.V165.RCA.TV165RCARules.Catalog"/>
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
    /// <seealso cref="DRagLint.V165.RCA.TV165RCARules.Catalog"/>
    /// <seealso cref="DRagLint.V165.RCA.TV165RCARules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.RCA.TV165RCARules.CheckProject"/>
    /// <seealso cref="DRagLint.V165.RCA.TV165RCARules.CheckRawBytes"/>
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
    /// <seealso cref="DRagLint.V165.RCA.TV165RCARules.Catalog"/>
    /// <seealso cref="DRagLint.V165.RCA.TV165RCARules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.RCA.TV165RCARules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.RCA.TV165RCARules.CheckProject"/>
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
    /// <seealso cref="DRagLint.V165.RCA.TV165RCARules.Catalog"/>
    /// <seealso cref="DRagLint.V165.RCA.TV165RCARules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.RCA.TV165RCARules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.RCA.TV165RCARules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Core.TextBlocks
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.StrUtils
  , System.Math
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  ;

const
  CATEGORY = 'bug-patterns';
  SEVERITY = 'warning';
  N_ROUTINE = 'defProc';
  N_VAR = 'declVar';
  N_PARAM = 'declArg';
  N_IDENT = 'identifier';
  F_BODY = 'body';
  F_LOCAL = 'local';
  F_HEADER = 'header';
  F_ARGS = 'args';
  F_TYPE = 'type';
  SIZE_1 = 1;
  SIZE_2 = 2;
  SIZE_4 = 4;
  SIZE_8 = 8;
  RX_OPTS = [roIgnoreCase];
  CALL_ARGS = 3;

{ Comments and string-literal contents blanked, line breaks and length kept, so an offset in the result is an
  offset in the original. }
function MaskCode(const AText: string): string;

  procedure Blank(AFrom, ATo: Integer);
  begin
    for var K: Integer:= AFrom to Min(ATo, Length(Result)) do
      if (Result[K] <> #10) and (Result[K] <> #13) then Result[K]:= ' ';
  end;

begin
  Result:= HideTextBlocks(AText);
  var I: Integer:= 1;
  var LLen: Integer:= Length(Result);
  while I <= LLen do
  begin
    var C: Char:= Result[I];
    var J: Integer:= I + 1;
    if (C = '/') and (J <= LLen) and (Result[J] = '/') then
    begin
      while (J <= LLen) and (Result[J] <> #10) do Inc(J);
      Blank(I, J - 1);
    end
    else if C = '{' then
    begin
      while (J <= LLen) and (Result[J] <> '}') do Inc(J);
      Blank(I, J);
      Inc(J);
    end
    else if (C = '(') and (J <= LLen) and (Result[J] = '*') then
    begin
      Inc(J);
      while (J < LLen) and not ((Result[J] = '*') and (Result[J + 1] = ')')) do Inc(J);
      Inc(J);
      Blank(I, J);
      Inc(J);
    end
    else if C = '''' then
    begin
      while J <= LLen do
      begin
        if Result[J] = '''' then
        begin
          if (J < LLen) and (Result[J + 1] = '''') then
          begin
            Inc(J, 2);
            Continue;
          end;
          Break;
        end;
        Inc(J);
      end;
      Blank(I + 1, J - 1);
      Inc(J);
    end;
    I:= J;
  end;
end;

{ Lower-case text with every blank removed. }
function Squeeze(const AText: string): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  try
    for var Ch: Char in LowerCase(AText) do
      if Ch > ' ' then B.Append(Ch);
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;

{ Receiver as compared: lower case, blanks gone, a leading Self. dropped. }
function NormRecv(const AText: string): string;
begin
  Result:= Squeeze(AText);
  if Result.StartsWith('self.') then Result:= Copy(Result, Length('self.') + 1, MaxInt);
end;

{ Top-level arguments of the call whose '(' sits at AOpen (1-based) in AText; AClose receives the ')' position,
  0 when the call is not closed. }
function SplitArgs(const AText: string; AOpen: Integer; out AClose: Integer): TArray<string>;
begin
  var LList: TList<string>:= TList<string>.Create;
  try
    var LDepth: Integer:= 0;
    var LStart: Integer:= AOpen + 1;
    AClose:= 0;
    for var I: Integer:= AOpen to Length(AText) do
    begin
      var C: Char:= AText[I];
      if (C = '(') or (C = '[') then Inc(LDepth)
      else if (C = ')') or (C = ']') then
      begin
        Dec(LDepth);
        if LDepth = 0 then
        begin
          LList.Add(Trim(Copy(AText, LStart, I - LStart)));
          AClose:= I;
          Break;
        end;
      end
      else if (C = ',') and (LDepth = 1) then
      begin
        LList.Add(Trim(Copy(AText, LStart, I - LStart)));
        LStart:= I + 1;
      end;
    end;
    Result:= LList.ToArray;
  finally
    LList.Free;
  end;
end;

class function TRcaChecks.KnownSize(const ATypeText: string; out ASize: Int64): Boolean;
begin
  var T: string:= Squeeze(ATypeText);
  if T.StartsWith('system.') then T:= Copy(T, Length('system.') + 1, MaxInt);
  ASize:= 0;
  Result:= True;
  if MatchStr(T, ['byte', 'shortint', 'ansichar', 'boolean', 'uint8', 'int8']) then ASize:= SIZE_1
  else if MatchStr(T, ['word', 'smallint', 'char', 'widechar']) then ASize:= SIZE_2
  else if MatchStr(T, ['integer', 'cardinal', 'longint', 'longword', 'single', 'uint32', 'int32']) then ASize:= SIZE_4
  else if MatchStr(T, ['int64', 'uint64', 'double']) then ASize:= SIZE_8
  else
  begin
    var M: TMatch:= TRegEx.Match(T, '^array\[(-?\d+)\.\.(-?\d+)\]of(.+)$');
    var LElem: Int64;
    var LLow, LHigh: Integer;
    Result:= M.Success and TryStrToInt(M.Groups[1].Value, LLow) and TryStrToInt(M.Groups[2].Value, LHigh) and KnownSize(M.Groups[3].Value, LElem);
    if Result then
    begin
      var LCount: Int64:= Int64(LHigh) - LLow + 1;
      Result:= (LCount > 0) and (LElem <= High(Int64) div LCount);
      if Result then ASize:= LCount * LElem;
    end;
  end;
end;

type
  { One run over one unit. }
  TRcaRun = class
  private
    FFile: string;
    FSrc: TBytes;
    FRoot: TTSNode;
    FOut: TList<TLintFinding>;
    FGlobals: TDictionary<string, string>;
    class function EnclosingDef(const N: TTSNode): TTSNode; static;
    procedure CollectGlobals;
    procedure DeclsOf(const ADef: TTSNode; ATypes: TDictionary<string, string>; AParams: THashSet<string>);
    procedure Report(const ADef: TTSNode; const AMasked: string; AOffset: Integer; const AMsg, ARule: string);
    procedure CheckSqlAdd(const ADef: TTSNode; const AMasked: string; AParams, ALocals: THashSet<string>);
    procedure CheckMemOps(const ADef: TTSNode; const AMasked: string; ATypes: TDictionary<string, string>);
  public
    constructor Create(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode);
    destructor Destroy; override;
    function Run(ASqlAdd, AMemOp: Boolean): TArray<TLintFinding>;
  end;

constructor TRcaRun.Create(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode);
begin
  inherited Create;
  FFile:= AFile;
  FSrc:= ASrc;
  FRoot:= ARoot;
  FOut:= TList<TLintFinding>.Create;
  FGlobals:= TDictionary<string, string>.Create;
end;

destructor TRcaRun.Destroy;
begin
  FGlobals.Free;
  FOut.Free;
  inherited Destroy;
end;

class function TRcaRun.EnclosingDef(const N: TTSNode): TTSNode;
begin
  Result:= N.Parent;
  while (not Result.IsNull) and (Result.NodeType <> N_ROUTINE) do Result:= Result.Parent;
end;

{ name -> type text of one declVar / declArg node (every identifier before the type). A name met twice with
  different types becomes '' (unknown). }
procedure AddDecl(const ASrc: TBytes; const ADecl: TTSNode; ATypes: TDictionary<string, string>);
begin
  var LType: TTSNode:= ADecl.ChildByField(F_TYPE);
  if LType.IsNull then Exit;
  var LText: string:= Squeeze(CmpText(ASrc, LType));
  for var J: Integer:= 0 to ADecl.NamedChildCount - 1 do
  begin
    var C: TTSNode:= ADecl.NamedChild(J);
    if (C.NodeType <> N_IDENT) or (C.StartByte >= LType.StartByte) then Continue;
    var LName: string:= LowerCase(CmpText(ASrc, C));
    var LOld: string;
    if ATypes.TryGetValue(LName, LOld) and (LOld <> LText) then ATypes.AddOrSetValue(LName, '')
    else ATypes.AddOrSetValue(LName, LText);
  end;
end;

procedure TRcaRun.CollectGlobals;
begin
  var L: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CmpCollect(FRoot, N_VAR, L);
    for var V: TTSNode in L do
      if EnclosingDef(V).IsNull then AddDecl(FSrc, V, FGlobals);
  finally
    L.Free;
  end;
end;

procedure TRcaRun.DeclsOf(const ADef: TTSNode; ATypes: TDictionary<string, string>; AParams: THashSet<string>);
begin
  var L: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    var LLocal: TTSNode:= ADef.ChildByField(F_LOCAL);
    if not LLocal.IsNull then
    begin
      CmpCollect(LLocal, N_VAR, L);
      for var V: TTSNode in L do
        if EnclosingDef(V).StartByte = ADef.StartByte then AddDecl(FSrc, V, ATypes);
    end;
    var LHeader: TTSNode:= ADef.ChildByField(F_HEADER);
    if not LHeader.IsNull then
    begin
      L.Clear;
      CmpCollect(LHeader.ChildByField(F_ARGS), N_PARAM, L);
      for var A: TTSNode in L do
      begin
        var LTmp: TDictionary<string, string>:= TDictionary<string, string>.Create;
        try
          AddDecl(FSrc, A, LTmp);
          for var P: TPair<string, string> in LTmp do
          begin
            AParams.Add(P.Key);
            // a var/out param is the CALLER's storage, not a buffer of its declared type: unknown size (and it shadows a global)
            if TRegEx.IsMatch(CmpText(FSrc, A), '^\s*(var|out)\b', RX_OPTS) then ATypes.AddOrSetValue(P.Key, '')
            else ATypes.AddOrSetValue(P.Key, P.Value);
          end;
        finally
          LTmp.Free;
        end;
      end;
    end;
  finally
    L.Free;
  end;
end;

procedure TRcaRun.Report(const ADef: TTSNode; const AMasked: string; AOffset: Integer; const AMsg, ARule: string);
begin
  // AOffset is 1-based into the masked body text, which starts where the body node starts.
  var LBody: TTSNode:= ADef.ChildByField(F_BODY);
  var LLine: Integer:= 0;
  var LLineStart: Integer:= 1;
  for var I: Integer:= 1 to AOffset - 1 do
    if AMasked[I] = #10 then
    begin
      Inc(LLine);
      LLineStart:= I + 1;
    end;
  var LCol: Integer:= AOffset - LLineStart + 1;
  if LLine = 0 then LCol:= LCol + TAstParseCache.CharCol(FFile, LBody.StartPoint) - 1;
  var F: TLintFinding:= Default(TLintFinding);
  F.RuleId:= ARule;
  F.Severity:= SEVERITY;
  F.Message:= AMsg;
  F.FilePath:= FFile;
  F.StartLine:= Integer(LBody.StartPoint.Row) + 1 + LLine;
  F.StartCol:= LCol;
  F.EndLine:= F.StartLine;
  F.EndCol:= LCol + 1;
  FOut.Add(F);
end;

procedure TRcaRun.CheckSqlAdd(const ADef: TTSNode; const AMasked: string; AParams, ALocals: THashSet<string>);
const
  MSG = 'SQL.Add on a query whose SQL is never cleared before the first Add: the new text is appended to what the query held before (Clear first, or assign SQL.Text)';
begin
  var LSeen: THashSet<string>:= THashSet<string>.Create;
  try
    var LAdds: TMatchCollection:= TRegEx.Matches(AMasked, '\b([A-Za-z_][\w.]*?)\s*\.\s*SQL\s*\.\s*Add\s*\(', RX_OPTS);
    for var M: TMatch in LAdds do
    begin
      var LRecv: string:= NormRecv(M.Groups[1].Value);
      if not LSeen.Add(LRecv) then Continue;       // only the FIRST Add of a receiver
      if AParams.Contains(LRecv) then Continue;
      var LPos: Integer:= M.Index;  // TMatch.Index is 1-based
      var LBefore: string:= Copy(AMasked, 1, LPos - 1);
      if TRegEx.IsMatch(LBefore, '\bwith\b', RX_OPTS) then Continue;
      var LRx: string:= '\b(self\s*\.\s*)?' + TRegEx.Escape(LRecv).Replace('\.', '\s*\.\s*');
      if TRegEx.IsMatch(LBefore, LRx + '\s*\.\s*SQL\s*\.\s*(Clear|Assign|SetText|Delete)\b', RX_OPTS)
        or TRegEx.IsMatch(LBefore, LRx + '\s*\.\s*SQL\s*(\.\s*Text\s*)?:=', RX_OPTS) then Continue;
      if ALocals.Contains(LRecv) and TRegEx.IsMatch(LBefore, '\b' + TRegEx.Escape(LRecv) + '\s*:=\s*T\w*\s*\.\s*Create\s*\(', RX_OPTS) then Continue;
      var LAfter: string:= Copy(AMasked, LPos, MaxInt);
      if TRegEx.IsMatch(LAfter, LRx + '\s*\.\s*(Open|ExecSQL|Execute|Prepare)\b', RX_OPTS)
        or TRegEx.IsMatch(LAfter, LRx + '\s*\.\s*Active\s*:=\s*True\b', RX_OPTS) then
        Report(ADef, AMasked, M.Groups[1].Index, MSG, RULE_SQL_ADD_WITHOUT_CLEAR);
    end;
  finally
    LSeen.Free;
  end;
end;

procedure TRcaRun.CheckMemOps(const ADef: TTSNode; const AMasked: string; ATypes: TDictionary<string, string>);
const
  MSG = 'The byte count is larger than the destination buffer: the operation writes past the end of it';

  function SizeOfVar(const AName: string; out ASize: Int64): Boolean;
  begin
    var LType: string;
    Result:= (ATypes.TryGetValue(AName, LType) or FGlobals.TryGetValue(AName, LType)) and (LType <> '')
      and TRcaChecks.KnownSize(LType, ASize);
  end;

  function IsIdent(const AText: string): Boolean;
  begin
    Result:= TRegEx.IsMatch(AText, '^[A-Za-z_]\w*$');
  end;

begin
  var LCalls: TMatchCollection:= TRegEx.Matches(AMasked, '\b(Move|CopyMemory|MoveMemory|FillChar)\s*\(', RX_OPTS);
  for var M: TMatch in LCalls do
  begin
    var LClose: Integer;
    var LArgs: TArray<string>:= SplitArgs(AMasked, M.Index + M.Length - 1, LClose);
    if LClose = 0 then Continue;
    var LFn: string:= LowerCase(M.Groups[1].Value);
    var LDst, LCnt: string;
    if (LFn = 'fillchar') and (Length(LArgs) = CALL_ARGS) then
    begin
      LDst:= LArgs[0];
      LCnt:= LArgs[1];
    end
    else if (LFn = 'move') and (Length(LArgs) = CALL_ARGS) then
    begin
      LDst:= LArgs[1];
      LCnt:= LArgs[2];
    end
    else if (Length(LArgs) = CALL_ARGS) and (LFn <> 'fillchar') then
    begin
      LDst:= LArgs[0];
      LCnt:= LArgs[2];
    end
    else Continue;
    // The destination must be a plain identifier; a leading @ , ^ , subscript or call is unknown. The source does not matter:
    // more bytes than the destination holds are too many whatever they come from.
    if not IsIdent(LDst) then Continue;
    var LDstSize: Int64;
    if not SizeOfVar(LowerCase(LDst), LDstSize) then Continue;
    var LCount: Int64:= -1;
    var LMatch: TMatch:= TRegEx.Match(LCnt, '^SizeOf\s*\(\s*([A-Za-z_]\w*)\s*\)$', RX_OPTS);
    if LMatch.Success then
    begin
      if SameText(LMatch.Groups[1].Value, LDst) or not SizeOfVar(LowerCase(LMatch.Groups[1].Value), LCount) then Continue;
    end
    else if TRegEx.IsMatch(LCnt, '^\d+$') then LCount:= StrToInt64Def(LCnt, -1)
    else if TRegEx.IsMatch(LCnt, '^\$[0-9A-Fa-f]+$') then LCount:= StrToInt64Def(LCnt, -1)
    else Continue;
    if LCount > LDstSize then
      Report(ADef, AMasked, M.Index, MSG, RULE_MEMORY_OP_COUNT);
  end;
end;

function TRcaRun.Run(ASqlAdd, AMemOp: Boolean): TArray<TLintFinding>;
begin
  CollectGlobals;
  var LDefs: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CmpCollect(FRoot, N_ROUTINE, LDefs);
    for var D: TTSNode in LDefs do
    begin
      if D.ChildByField(F_BODY).IsNull then Continue;
      var LMasked: string:= MaskCode(CmpText(FSrc, D.ChildByField(F_BODY)));
      var LTypes: TDictionary<string, string>:= TDictionary<string, string>.Create;
      var LParams: THashSet<string>:= THashSet<string>.Create;
      try
        DeclsOf(D, LTypes, LParams);
        if ASqlAdd then
        begin
          var LLocals: THashSet<string>:= THashSet<string>.Create(LTypes.Keys);
          try
            for var P: string in LParams do LLocals.Remove(P);
            CheckSqlAdd(D, LMasked, LParams, LLocals);
          finally
            LLocals.Free;
          end;
        end;
        if AMemOp then CheckMemOps(D, LMasked, LTypes);
      finally
        LParams.Free;
        LTypes.Free;
      end;
    end;
  finally
    LDefs.Free;
  end;
  Result:= FOut.ToArray;
end;

class function TRcaChecks.Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode;
  ASqlAdd, AMemOp: Boolean): TArray<TLintFinding>;
begin
  var LRun: TRcaRun:= TRcaRun.Create(AFile, ASrc, ARoot);
  try
    Result:= LRun.Run(ASqlAdd, AMemOp);
  finally
    LRun.Free;
  end;
end;

class procedure TV165RCARules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_SQL_ADD_WITHOUT_CLEAR, CATEGORY, SEVERITY, 'SQL.Add on a query whose SQL is not cleared ' +
    'before the first Add of the routine, followed by Open / ExecSQL / Execute / Prepare: the text is appended to the ' +
    'previous statement. Not reported for a parameter, a freshly created local or inside a with block', False));
  ADecls.Add(V151Rule(RULE_MEMORY_OP_COUNT, CATEGORY, SEVERITY, 'Move / CopyMemory / MoveMemory / FillChar with a byte ' +
    'count (a literal or SizeOf of a larger variable) larger than the destination buffer. Only variables of known size ' +
    'are judged: scalars and arrays with literal bounds', True));
end;

class function TV165RCARules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  var LSql: Boolean:= Enabled(RULE_SQL_ADD_WITHOUT_CLEAR);
  var LMem: Boolean:= Enabled(RULE_MEMORY_OP_COUNT);
  if not (LSql or LMem) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  Result:= TRcaChecks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, LSql, LMem);
end;

class function TV165RCARules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@3923 -- REVIEWED 2026-12-02 v165 RC-A: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV165RCARules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@23fe -- REVIEWED 2026-12-02 v165 RC-A: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV165RCARules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@efc7 -- REVIEWED 2026-12-02 v165 RC-A: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
