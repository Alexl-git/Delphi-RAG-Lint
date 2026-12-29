unit DRagLint.V169.ConstStr;

{ Wave v169 (1.69) lane CONSTSTR-RULE -- the coded rule const-string-param-mutated (bug-patterns, warning).

  The shape (docs\INBOX-t4e10-hang.md, fixed in 7914ff3f8): a routine takes `const pText: string` and calls
  `pText.Insert(...)`. TStringHelper.Insert is `System.Insert(Value, Self, StartIndex + 1); Result:= Self`: Self is the
  CALLER's string, reached through the const slot, so the RTL reallocates it in place, the caller is left with a
  dangling pointer and the heap free lists are corrupted (an AV or a hang in the memory manager much later). The
  compiler does not refuse it: a helper's Self is not checked against `const`.

  Flagged, per routine (nested routines included, each with ITS OWN const-string parameters), on a `const` parameter of
  type string / AnsiString / UnicodeString / RawByteString / WideString / UTF8String:
    * `P.Insert(...)`                            the helper call above (the only TStringHelper method that writes Self;
                                                 Remove and Replace copy first -- RTL source System.SysUtils, 37.0)
    * `Insert(Src, P, ...)`, `System.Insert(..)` P as the in-place target (2nd argument)
    * `Delete(P, ..)`, `SetLength(P, ..)`, `UniqueString(P)`   P as the 1st argument (var parameter of the intrinsic)
    * `PChar(P)[i]:= ..` (also PWideChar / PAnsiChar)          a write through a cast of the parameter
  Not flagged: a non-const parameter (value copy, var, out), a local copy (`Result:= P; Insert(.., Result, ..)` or
  `Result:= P; Result.Insert(..)`), `P.Remove(..)`, `P.Replace(..)`, any call that only READS P.

  Reads ONE unit's parse tree: no index, no library, no extractor fact. Called only by DRagLint.V151.Dispatch (the ONE
  provider mechanism). Default ON: the measurement is in the rule text of featuregen entry const-string-param-mutated. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a const string parameter mutated in place.</summary>
  RULE_CONST_STRING_PARAM_MUTATED = 'const-string-param-mutated';

type
  /// <summary>The const-string-param-mutated check over one unit.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V169.ConstStr.TV169ConstStrRules.CheckFile (DRagLint.V169.ConstStr.pas)</para>
  /// <para>Used in units: DRagLint.V169.ConstStr</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TConstStrChecks = class
  public
    /// <summary>Finds the in-place mutations of const string parameters in one unit.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One finding per mutating call / write, on the call or assignment, in source order; nil when none.</returns>
    /// <remarks>
    /// See the unit header for the flagged and the accepted shapes.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V169.ConstStr.TV169ConstStrRules.CheckFile (DRagLint.V169.ConstStr.pas)</para>
    /// <para>Calls: DRagLint.V169.ConstStr.TScan.Create, DRagLint.V169.ConstStr.TScan.Findings, DRagLint.V169.ConstStr.TScan.FindOwn, DRagLint.V169.ConstStr.TScan.Walk, System.Generics.Collections.TArray.Sort/2</para>
    /// <para>Returns: LScan.Findings</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V169.ConstStr.TScan.Create"/>
    /// <seealso cref="DRagLint.V169.ConstStr.TScan.Findings"/>
    /// <seealso cref="DRagLint.V169.ConstStr.TScan.FindOwn"/>
    /// <seealso cref="DRagLint.V169.ConstStr.TScan.Walk"/>
    /// <seealso cref="System.Generics.Collections.TArray.Sort"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Mutations(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
  end;

  /// <summary>Provider entry points of lane CONSTSTR; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV169ConstStrRules = class
  public
    /// <summary>Declares the rule id (bug-patterns / warning, default ON).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V169.ConstStr.TV169ConstStrRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V169.ConstStr.TV169ConstStrRules.CheckFile"/>
    /// <seealso cref="DRagLint.V169.ConstStr.TV169ConstStrRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas, from the parse tree.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when the rule is not enabled or the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling form file; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Always nil.</returns>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Always nil.</returns>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; the lane has none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.StrUtils
  , System.Generics.Defaults
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  ;

const
  SEV_WARNING = 'warning';
  CATEGORY = 'bug-patterns';
  N_ROUTINE = 'defProc';
  N_ARG = 'declArg';
  N_CALL = 'exprCall';
  N_ASSIGN = 'assignment';
  N_DOT = 'exprDot';
  N_IDENT = 'identifier';
  N_KW_CONST = 'kConst';
  F_HEADER = 'header';
  F_ARGS = 'args';
  F_BODY = 'body';
  F_TYPE = 'type';
  F_ENTITY = 'entity';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  STRING_TYPES: array[0..6] of string = ('string', 'ansistring', 'unicodestring', 'rawbytestring', 'widestring', 'utf8string', 'system.string');
  CAST_PREFIXES: array[0..2] of string = ('pchar(', 'pwidechar(', 'pansichar(');
  HELPER_INSERT = 'insert';
  PROC_INSERT = 'insert';
  PROC_DELETE = 'delete';
  INTRINSIC_LAST_ARG = 2; { index of the last argument of System.Insert(Src, Dest, Index) and System.Delete(S, Index, Count) }
  IN_PLACE_FIRST: array[0..2] of string = ('delete', 'setlength', 'uniquestring');
  SYSTEM_PREFIX = 'system';
  INSERT_TARGET_ARG = 1;
  N_HEADER = 'declProc';
  MSG_HELPER = 'The const string parameter %s is mutated in place: %s.Insert writes through the caller''s string ' +
    '(TStringHelper.Insert is System.Insert(Value, Self, ..)), which reallocates it under the caller and corrupts the heap. ' +
    'Copy it first: Result:= %s; System.Insert(.., Result, ..)';
  MSG_INTRINSIC = 'The const string parameter %s is mutated in place by %s: the call writes through the caller''s string. ' +
    'Work on a local copy (Result:= %s) instead';
  MSG_PCHAR = 'The const string parameter %s is written through a PChar cast: the write changes the caller''s string. ' +
    'Work on a local copy instead';

type
  { One scan of a unit: the const string parameters of the routine being walked, the findings, the nodes already reported. }
  TScan = class
  strict private
    FFile: string;
    FSrc: TBytes;
    FOut: TList<TLintFinding>;
    FSeen: TDictionary<Integer, Boolean>;
    FRoutine: string; { name of the routine being walked, lower case: tprops.insert }
    FOwn: TDictionary<string, Boolean>; { insert / delete declared in this unit (True: as a plain routine): a bare call means that one }
    function ConstStringParams(const ARoutine: TTSNode): TDictionary<string, Boolean>;
    class function ArgAt(const ACall: TTSNode; AIndex: Integer): TTSNode; static;
    procedure Report(const ANode: TTSNode; const AMessage: string);
    procedure CheckCall(const ACall: TTSNode; AParams: TDictionary<string, Boolean>);
    procedure CheckAssign(const AAssign: TTSNode; AParams: TDictionary<string, Boolean>);
    procedure ScanRoutine(const ARoutine: TTSNode);
  public
    constructor Create(const AFile: string; const ASrc: TBytes);
    destructor Destroy; override;
    procedure FindOwn(const ARoot: TTSNode);
    procedure Walk(const ANode: TTSNode);
    function Findings: TArray<TLintFinding>;
  end;

constructor TScan.Create(const AFile: string; const ASrc: TBytes);
begin
  inherited Create;
  FFile:= AFile;
  FSrc:= ASrc;
  FOut:= TList<TLintFinding>.Create;
  FSeen:= TDictionary<Integer, Boolean>.Create;
  FOwn:= TDictionary<string, Boolean>.Create;
end;

destructor TScan.Destroy;
begin
  FOwn.Free;
  FSeen.Free;
  FOut.Free;
  inherited Destroy;
end;

function TScan.Findings: TArray<TLintFinding>;
begin
  Result:= FOut.ToArray;
end;

procedure TScan.Report(const ANode: TTSNode; const AMessage: string);
begin
  if FSeen.ContainsKey(Integer(ANode.StartByte)) then Exit;
  FSeen.Add(Integer(ANode.StartByte), True);
  FOut.Add(CmpFinding(FFile, RULE_CONST_STRING_PARAM_MUTATED, SEV_WARNING, AMessage, ANode, ANode));
end;

{ The lower-case names of the `const` parameters of ARoutine whose declared type is a string type (caller frees). }
function TScan.ConstStringParams(const ARoutine: TTSNode): TDictionary<string, Boolean>;
begin
  Result:= TDictionary<string, Boolean>.Create;
  var LHeader: TTSNode:= ARoutine.ChildByField(F_HEADER);
  if LHeader.IsNull then Exit;
  var LArgs: TTSNode:= LHeader.ChildByField(F_ARGS);
  if LArgs.IsNull then Exit;
  for var I: Integer:= 0 to LArgs.NamedChildCount - 1 do
  begin
    var LArg: TTSNode:= LArgs.NamedChild(I);
    if LArg.NodeType <> N_ARG then Continue;
    var LConst: Boolean:= False;
    for var J: Integer:= 0 to LArg.ChildCount - 1 do
      if LArg.Child(J).NodeType = N_KW_CONST then LConst:= True;
    var LType: TTSNode:= LArg.ChildByField(F_TYPE);
    if (not LConst) or LType.IsNull or (not MatchText(CmpLow(FSrc, LType), STRING_TYPES)) then Continue;
    for var J: Integer:= 0 to LArg.NamedChildCount - 1 do
    begin
      var LName: TTSNode:= LArg.NamedChild(J);
      if (LName.NodeType = N_IDENT) and (LName.StartByte < LType.StartByte) then Result.AddOrSetValue(CmpLow(FSrc, LName), True);
    end;
  end;
end;

{ The AIndex-th argument of a call (named children of its `args` node), a null node when there is none. }
class function TScan.ArgAt(const ACall: TTSNode; AIndex: Integer): TTSNode;
begin
  Result:= Default(TTSNode);
  var LArgs: TTSNode:= ACall.ChildByField(F_ARGS);
  if (not LArgs.IsNull) and (AIndex < Integer(LArgs.NamedChildCount)) then Result:= LArgs.NamedChild(AIndex);
end;

procedure TScan.CheckCall(const ACall: TTSNode; AParams: TDictionary<string, Boolean>);
var
  LProc: string;
begin
  var LEntity: TTSNode:= ACall.ChildByField(F_ENTITY);
  if LEntity.IsNull then Exit;
  if LEntity.NodeType = N_DOT then
  begin
    var LLhs: string:= CmpLow(FSrc, LEntity.ChildByField(F_LHS));
    var LMember: string:= CmpLow(FSrc, LEntity.ChildByField(F_RHS));
    if (LEntity.ChildByField(F_LHS).NodeType = N_IDENT) and (LMember = HELPER_INSERT) and AParams.ContainsKey(LLhs) then
    begin
      Report(ACall, Format(MSG_HELPER, [CmpText(FSrc, LEntity.ChildByField(F_LHS)), CmpText(FSrc, LEntity.ChildByField(F_LHS)),
        CmpText(FSrc, LEntity.ChildByField(F_LHS))]));
      Exit;
    end;
    if LLhs <> SYSTEM_PREFIX then Exit;
    LProc:= LMember;
  end
  else if LEntity.NodeType = N_IDENT then LProc:= CmpLow(FSrc, LEntity)
  else Exit;
  { 2.8: inside TProps.Insert the call Insert(Index, Name, Text) means the method of the class }
  { 2.9: and so it does in every other method when the unit declares an Insert of its own; a plain routine sees only an own
    Insert that is no method }
  var LPlain: Boolean;
  if (LEntity.NodeType = N_IDENT)
    and (EndsStr('.' + LProc, FRoutine) or (FOwn.TryGetValue(LProc, LPlain) and (LPlain or FRoutine.Contains('.')))) then Exit;
  { 2.8: Insert(Index, S) or Delete(Path) is a method of the class, not the intrinsic with its three arguments }
  if MatchText(LProc, [PROC_INSERT, PROC_DELETE]) and ArgAt(ACall, INTRINSIC_LAST_ARG).IsNull then Exit;
  var LTarget: TTSNode:= if LProc = PROC_INSERT then ArgAt(ACall, INSERT_TARGET_ARG)
    else if MatchText(LProc, IN_PLACE_FIRST) then ArgAt(ACall, 0)
    else Default(TTSNode);
  if LTarget.IsNull or (LTarget.NodeType <> N_IDENT) or (not AParams.ContainsKey(CmpLow(FSrc, LTarget))) then Exit;
  Report(ACall, Format(MSG_INTRINSIC, [CmpText(FSrc, LTarget), CmpText(FSrc, LEntity), CmpText(FSrc, LTarget)]));
end;

{ `PChar(P)[I]:= ..` -- a write through a cast of a const string parameter. }
procedure TScan.CheckAssign(const AAssign: TTSNode; AParams: TDictionary<string, Boolean>);
begin
  var LLhs: string:= CmpLow(FSrc, AAssign.ChildByField(F_LHS));
  for var LPrefix: string in CAST_PREFIXES do
    if StartsStr(LPrefix, LLhs) then
    begin
      var LClose: Integer:= Pos(')', LLhs);
      var LName: string:= Copy(LLhs, Length(LPrefix) + 1, LClose - Length(LPrefix) - 1);
      if (LClose > 0) and (LClose < Length(LLhs)) and (LLhs[LClose + 1] = '[') and AParams.ContainsKey(LName) then
        Report(AAssign, Format(MSG_PCHAR, [LName]));
    end;
end;

procedure TScan.ScanRoutine(const ARoutine: TTSNode);
begin
  var LParams: TDictionary<string, Boolean>:= ConstStringParams(ARoutine);
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    if LParams.Count = 0 then Exit;
    FRoutine:= CmpLow(FSrc, ARoutine.ChildByField(F_HEADER).ChildByField('name'));
    var LBody: TTSNode:= ARoutine.ChildByField(F_BODY);
    CmpCollect(LBody, N_CALL, LNodes);
    for var LCall: TTSNode in LNodes do CheckCall(LCall, LParams);
    LNodes.Clear;
    CmpCollect(LBody, N_ASSIGN, LNodes);
    for var LAssign: TTSNode in LNodes do CheckAssign(LAssign, LParams);
  finally
    LNodes.Free;
    LParams.Free;
  end;
end;

procedure TScan.FindOwn(const ARoot: TTSNode);
begin
  var LHeads: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CmpCollect(ARoot, N_HEADER, LHeads);
    for var LHead: TTSNode in LHeads do
    begin
      var LName: string:= CmpLow(FSrc, LHead.ChildByField('name'));
      var LPlain: Boolean:= (LHead.Parent.NodeType = N_ROUTINE) and not LName.Contains('.');
      LName:= LName.Substring(LName.LastIndexOf('.') + 1);
      if MatchText(LName, [PROC_INSERT, PROC_DELETE]) and (LPlain or not FOwn.ContainsKey(LName)) then FOwn.AddOrSetValue(LName, LPlain);
    end;
  finally
    LHeads.Free;
  end;
end;

procedure TScan.Walk(const ANode: TTSNode);
begin
  if ANode.IsNull then Exit;
  if ANode.NodeType = N_ROUTINE then ScanRoutine(ANode);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(I));
end;

class function TConstStrChecks.Mutations(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
begin
  var LScan: TScan:= TScan.Create(AFile, ASrc);
  try
    LScan.FindOwn(ARoot);
    LScan.Walk(ARoot);
    Result:= LScan.Findings;
  finally
    LScan.Free;
  end;
  TArray.Sort<TLintFinding>(Result, TComparer<TLintFinding>.Construct(
    function(const A, B: TLintFinding): Integer
    begin
      Result:= A.StartLine - B.StartLine;
      if Result = 0 then Result:= A.StartCol - B.StartCol;
    end));
end;

class procedure TV169ConstStrRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_CONST_STRING_PARAM_MUTATED, CATEGORY, SEV_WARNING, 'A routine mutates a const string parameter ' +
    'in place: P.Insert(..) (TStringHelper.Insert is System.Insert(Value, Self, ..) and writes through the caller''s string, ' +
    'which corrupts the heap), Insert(.., P, ..), Delete(P, ..), SetLength(P, ..), UniqueString(P) or a write through ' +
    'PChar(P)[I]. A non-const parameter, a local copy, P.Remove and P.Replace are not flagged. Copy first: ' +
    'Result:= P; System.Insert(.., Result, ..)', True));
end;

class function TV169ConstStrRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not ((SameText(ACtx.NarrowRule, RULE_CONST_STRING_PARAM_MUTATED) or ACtx.Cfg.IsEnabled(RULE_CONST_STRING_PARAM_MUTATED))
      and ACtx.Wants(RULE_CONST_STRING_PARAM_MUTATED)) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  Result:= TConstStrChecks.Mutations(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode);
end;

class function TV169ConstStrRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@2c84 -- REVIEWED 2026-12-11 v169 CONSTSTR-RULE: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV169ConstStrRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@37f4 -- REVIEWED 2026-12-11 v169 CONSTSTR-RULE: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV169ConstStrRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@8579 -- REVIEWED 2026-12-11 v169 CONSTSTR-RULE: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
