unit DRagLint.V169.RcH2;

{ Wave v169 (1.69) lane RC-H-2 -- rules #31 and #33 of docs\research\lint-rule-sources-2026-12\CANDIDATES.md, the narrow first
  cut the 1.69 coordinator set (#32 taint-ssrf shipped with lane SONAR-3). Both need the project index (--db) and ship OFF.

  setlength-uninitialized-read (#31, bug-patterns, warning, CWE-908): SetLength(S, N) on a LOCAL variable the index declares
    string / UnicodeString / AnsiString (with or without a code page) / RawByteString / UTF8String / WideString, where that
    SetLength is the first mention of S in the routine body, followed in the SAME statement list by a statement that reads S
    whole before anything else mentions S: `X := S` or `Exit(S)`. The RTL does not clear the characters a string SetLength adds
    (only the terminator), so the value read is heap garbage. Not reported: a dynamic array (DynArraySetLength zero-fills every
    new element), a short string, a parameter / field / global / Result, a length written as the literal 0, a routine with a
    nested routine or an anonymous method (either could write S), a `with` or `goto` between the two statements, and a read in
    any other shape (an argument, a concatenation, a read inside a nested statement).
  thread-writes-global-unlocked (#33, bug-patterns, warning, CWE-362): a plain write (`G := ..`, SetLength / Delete / Include /
    Exclude of G) of a unit-level variable of the same unit (the index lists it, the unit declares it with `var`, not
    `threadvar`) in TX.Execute of a class the index proves descends from TThread, or in a routine of the same unit Execute
    reaches over bare-name or Self. calls (methods of the same class, unit-level routines; an overloaded name is not followed),
    where neither that routine nor a routine on the path to it holds a lock at that place (2.7: a lock a routine takes
    AFTER the call, or gave back before it, guards nothing). Inc / Dec / `G := G + e` are thread-unsafe-increment;
    writes inside an anonymous method (Synchronize / Queue / task bodies), under `with`, of a name a local, parameter or field
    hides, and under a lock are not reported. One finding per write; the call path is in the message.

  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism). }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id #31: a local string read right after SetLength gave it uninitialised characters.</summary>
  RULE_SETLENGTH_READ = 'setlength-uninitialized-read';
  /// <summary>Rule id #33: thread code writes a unit-level variable with no lock.</summary>
  RULE_THREAD_GLOBAL = 'thread-writes-global-unlocked';

type
  /// <summary>The local variables of one unit's routines, as the index declares them.</summary>
  /// <remarks>
  /// Built once per file from ISymbolStore.FindSymbolsByFile; read-only afterwards. Not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V169.RcH2.pas) ?, DRagLint.V169.RcH2.TRcH2Checks.SetLengthRead (DRagLint.V169.RcH2.pas) ?, DRagLint.V169.RcH2.TV169RcH2Rules.CheckFile (DRagLint.V169.RcH2.pas), DRagLint.V171.LocalTime.TLocalTimeScan.Create (DRagLint.V171.LocalTime.pas), DRagLint.V171.RuleRes.TResScan.Create (DRagLint.V171.RuleRes.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.V169.RcH2, DRagLint.V171.LocalTime, DRagLint.V171.RuleRes</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcH2Locals = class
  strict private
    type
      TSpan = record
        Id: Int64;
        LineFrom: Integer;
        LineTo: Integer;
      end;
    var
      FSpans: TList<TSpan>;
      FLocals: TObjectDictionary<Int64, TDictionary<string, string>>;
      FUnitVars: TDictionary<string, Boolean>;
  public
    /// <summary>Reads the unit's symbols.</summary>
    /// <param name="ASymbols">Every symbol the index holds for the unit (FindSymbolsByFile).</param>
    constructor Create(const ASymbols: TArray<TSymbol>);
    /// <summary>Frees the maps.</summary>
    destructor Destroy; override;
    /// <summary>The declared type of a LOCAL variable of the innermost routine whose implementation spans a line.</summary>
    /// <param name="AName">The identifier; case is ignored.</param>
    /// <param name="ALine">1-based line of the use.</param>
    /// <returns>The declared type, lower case, blanks removed; '' for a parameter, a name that routine does not declare as a
    /// local, or a name it declares twice.</returns>
    function LocalTypeAt(const AName: string; ALine: Integer): string;
    /// <summary>True when the index lists a unit-level variable of this name in the unit.</summary>
    /// <param name="AName">The identifier; case is ignored.</param>
    /// <returns>True for a unit-level `var` (interface or implementation section).</returns>
    function IsUnitVar(const AName: string): Boolean;
  end;

  /// <summary>The two RC-H-2 checks over one unit.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V169.RcH2.TV169RcH2Rules.CheckFile (DRagLint.V169.RcH2.pas)</para>
  /// <para>Used in units: DRagLint.V169.RcH2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcH2Checks = class
  public
    /// <summary>True for a declared type whose SetLength leaves the added characters uninitialised: string,
    /// UnicodeString, AnsiString, AnsiString(CP), RawByteString, UTF8String, WideString.</summary>
    /// <param name="AType">Declared type, lower case, blanks removed (a leading `system.` allowed).</param>
    /// <returns>True for such a string type; False for a short string, an array or anything else.</returns>
    class function IsUninitString(const AType: string): Boolean; static;
    /// <summary>#31: a local string read whole right after SetLength.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from.</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <param name="ALocals">The unit's index rows.</param>
    /// <returns>One finding per read, on the read identifier; nil when none.</returns>
    class function SetLengthRead(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode; ALocals: TRcH2Locals): TArray<TLintFinding>; static;
    /// <summary>#33: unit-level variables written by thread code with no lock.</summary>
    /// <param name="ACtx">The file being linted; Store must be set.</param>
    /// <param name="ALocals">The unit's index rows.</param>
    /// <returns>One finding per write, on the written identifier; nil when none or when the unit does not parse.</returns>
    class function ThreadGlobals(const ACtx: TV151FileCtx; ALocals: TRcH2Locals): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v169 lane RC-H-2; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV169RcH2Rules = class
  public
    /// <summary>Declares the two rule ids (bug-patterns / warning, default OFF).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V169.RcH2.TV169RcH2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V169.RcH2.TV169RcH2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V169.RcH2.TV169RcH2Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: the rules this run enabled, from the parse tree and the project index.</summary>
    /// <param name="ACtx">The file being linted; Store must be set (a run without --db reports nothing).</param>
    /// <returns>Findings; nil when none, when no RC-H-2 rule is enabled, there is no index or the unit does not parse.</returns>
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
  , System.Math
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  , DRagLint.V151.THRB.Support
  , DRagLint.Lint.RefTypeRules
  ;

const
  SEV_WARNING = 'warning';
  CATEGORY = 'bug-patterns';
  AMBIGUOUS = '?';
  SYSTEM_PREFIX = 'system.';
  N_ASSIGN = 'assignment';
  N_CALL = 'exprCall';
  N_DOT = 'exprDot';
  N_PARENS = 'exprParens';
  N_IDENT = 'identifier';
  N_ARGS = 'exprArgs';
  N_STATEMENT = 'statement';
  N_WITH = 'with';
  N_GOTO = 'goto';
  N_ROUTINE = 'defProc';
  N_LAMBDA = 'lambda';
  N_GENERIC_DOT = 'genericDot';
  DECL_NODES: array[0..2] of string = ('declVar', 'declVars', 'varDef');
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_ENTITY = 'entity';
  F_ARGS = 'args';
  F_HEADER = 'header';
  F_NAME = 'name';
  F_BODY = 'body';
  NAME_SETLENGTH = 'setlength';
  NAME_EXIT = 'exit';
  NAME_SELF = 'self';
  NAME_EXECUTE = 'execute';
  ANCESTOR_THREAD = 'tthread';
  LITERAL_ZERO = '0';
  STRING_TYPES: array[0..5] of string = ('string', 'unicodestring', 'ansistring', 'rawbytestring', 'utf8string', 'widestring');
  ANSI_CP_PREFIX = 'ansistring(';
  MAX_CALL_DEPTH = 8;
  PATH_SEP = ' -> ';
  NEEDLE_SETLENGTH = 'setlength';
  NEEDLE_EXECUTE = 'execute';

{ ---------- helpers ---------- }

function InList(const AText: string; const AList: array of string): Boolean;
begin
  Result:= False;
  for var S: string in AList do
    if S = AText then Exit(True);
end;

{ Lower case, blanks and `;` removed, a default value dropped, a leading `system.` dropped. }
function NormType(const AText: string): string;
begin
  var LText: string:= AText;
  var LEq: Integer:= Pos('=', LText);
  if LEq > 0 then LText:= Copy(LText, 1, LEq - 1);
  Result:= LowerCase(StringReplace(StringReplace(Trim(LText), ' ', '', [rfReplaceAll]), ';', '', [rfReplaceAll]));
  if Result.StartsWith(SYSTEM_PREFIX) then Result:= Copy(Result, Length(SYSTEM_PREFIX) + 1, MaxInt);
end;

{ The node with exprParens wrappers removed. }
function Unwrap(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  while (not Result.IsNull) and (Result.NodeType = N_PARENS) and (Result.NamedChildCount = 1) do
    Result:= Result.NamedChild(0);
end;

{ The node inside a `statement` wrapper. }
function Core(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  if (not Result.IsNull) and (Result.NodeType = N_STATEMENT) and (Result.NamedChildCount > 0) then Result:= Result.NamedChild(0);
end;

{ 1-based line of a node. }
function LineOf(const ANode: TTSNode): Integer;
begin
  Result:= Integer(ANode.StartPoint.Row) + 1;
end;

{ The identifier text of a bare identifier node, lower-cased; '' for anything else. }
function IdentOf(const ASrc: TBytes; const ANode: TTSNode): string;
begin
  var LNode: TTSNode:= Unwrap(ANode);
  if LNode.IsNull or (LNode.NodeType <> N_IDENT) then Exit('');
  Result:= CmpLow(ASrc, LNode);
end;

{ The argument nodes of a call; nil when it has none. }
function ArgsOf(const ACall: TTSNode): TArray<TTSNode>;
begin
  Result:= nil;
  var LArgs: TTSNode:= ACall.ChildByField(F_ARGS);
  if LArgs.IsNull or (LArgs.NodeType <> N_ARGS) then Exit;
  for var I: Integer:= 0 to LArgs.NamedChildCount - 1 do
    Result:= Result + [LArgs.NamedChild(I)];
end;

{ True when a node of type AType is ANode or below it. }
function Contains(const ANode: TTSNode; const AType: string): Boolean;
begin
  Result:= False;
  if ANode.IsNull then Exit;
  if ANode.NodeType = AType then Exit(True);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if Contains(ANode.NamedChild(I), AType) then Exit(True);
end;

{ True when ANode lies inside a variable declaration (the name being declared, not a use). }
function InDecl(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  var LUp: TTSNode:= ANode.Parent;
  while not LUp.IsNull do
  begin
    if InList(LUp.NodeType, DECL_NODES) then Exit(True);
    LUp:= LUp.Parent;
  end;
end;

{ Appends every use (not declaration) of the identifier AName at or below ANode. }
procedure Mentions(const ASrc: TBytes; const ANode: TTSNode; const AName: string; const AOut: TList<TTSNode>);
begin
  if ANode.IsNull then Exit;
  if (ANode.NodeType = N_IDENT) and (CmpLow(ASrc, ANode) = AName) and not InDecl(ANode) then AOut.Add(ANode);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Mentions(ASrc, ANode.NamedChild(I), AName, AOut);
end;

{ The defProc a node lies in; a null node outside any routine. }
function EnclosingRoutine(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode.Parent;
  while (not Result.IsNull) and (Result.NodeType <> N_ROUTINE) do Result:= Result.Parent;
end;

{ ---------- TRcH2Locals ---------- }

constructor TRcH2Locals.Create(const ASymbols: TArray<TSymbol>);
begin
  inherited Create;
  FSpans:= TList<TSpan>.Create;
  FLocals:= TObjectDictionary<Int64, TDictionary<string, string>>.Create([doOwnsValues]);
  FUnitVars:= TDictionary<string, Boolean>.Create;
  var LById: TDictionary<Int64, TSymbol>:= TDictionary<Int64, TSymbol>.Create;
  try
    for var S: TSymbol in ASymbols do LById.AddOrSetValue(S.Id, S);
    for var S: TSymbol in ASymbols do
    begin
      var LParent: TSymbol;
      var LHasParent: Boolean:= LById.TryGetValue(S.ParentId, LParent);
      case S.Kind of
        skProcedure, skFunction, skMethod, skConstructor, skDestructor:
          begin
            var LSpan: TSpan;
            LSpan.Id:= S.Id;
            LSpan.LineFrom:= if S.ImplStartLine > 0 then S.ImplStartLine else S.StartLine;
            LSpan.LineTo:= if S.ImplEndLine > 0 then S.ImplEndLine else S.EndLine;
            FSpans.Add(LSpan);
          end;
        skLocalVar, skParam:
          begin
            var LDict: TDictionary<string, string>;
            if not FLocals.TryGetValue(S.ParentId, LDict) then
            begin
              LDict:= TDictionary<string, string>.Create;
              FLocals.Add(S.ParentId, LDict);
            end;
            { a parameter is recorded as ambiguous: it is never a fresh local }
            var LType: string:= if S.Kind = skParam then AMBIGUOUS else NormType(S.Signature);
            var LOld: string;
            if LDict.TryGetValue(LowerCase(S.Name), LOld) then
            begin
              if LOld <> LType then LDict[LowerCase(S.Name)]:= AMBIGUOUS;
            end
            else LDict.Add(LowerCase(S.Name), LType);
          end;
        skVarDecl:
          if (not LHasParent) or (LParent.Kind in [skUnit, skProgram, skPackage]) then
            FUnitVars.AddOrSetValue(LowerCase(S.Name), True);
      end;
    end;
  finally
    LById.Free;
  end;
end;

destructor TRcH2Locals.Destroy;
begin
  FUnitVars.Free;
  FLocals.Free;
  FSpans.Free;
  inherited;
end;

function TRcH2Locals.LocalTypeAt(const AName: string; ALine: Integer): string;
begin
  Result:= '';
  var LBest: Integer:= -1;
  for var I: Integer:= 0 to FSpans.Count - 1 do
    if InRange(ALine, FSpans[I].LineFrom, FSpans[I].LineTo) and
      ((LBest < 0) or (FSpans[I].LineTo - FSpans[I].LineFrom < FSpans[LBest].LineTo - FSpans[LBest].LineFrom)) then
      LBest:= I;
  if LBest < 0 then Exit;
  var LDict: TDictionary<string, string>;
  if FLocals.TryGetValue(FSpans[LBest].Id, LDict) and LDict.TryGetValue(LowerCase(AName), Result) and (Result = AMBIGUOUS) then
    Result:= '';
end;

function TRcH2Locals.IsUnitVar(const AName: string): Boolean;
begin
  Result:= FUnitVars.ContainsKey(LowerCase(AName));
end;

{ ---------- TRcH2Checks ---------- }

class function TRcH2Checks.IsUninitString(const AType: string): Boolean;
begin
  var LType: string:= NormType(AType);
  Result:= InList(LType, STRING_TYPES) or LType.StartsWith(ANSI_CP_PREFIX);
end;

class function TRcH2Checks.SetLengthRead(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode; ALocals: TRcH2Locals): TArray<TLintFinding>;
var
  LOut: TList<TLintFinding>;

  { The read of AName a statement is, when it is `X := AName` or `Exit(AName)` and mentions AName exactly once. }
  function WholeRead(const AStmt: TTSNode; const AName: string; ACount: Integer; out ARead: TTSNode): Boolean;
  begin
    Result:= False;
    ARead:= Default(TTSNode);
    if ACount <> 1 then Exit;
    var LCore: TTSNode:= Core(AStmt);
    if LCore.NodeType = N_ASSIGN then
    begin
      ARead:= Unwrap(LCore.ChildByField(F_RHS));
      Exit(IdentOf(ASrc, ARead) = AName);
    end;
    if (LCore.NodeType = N_CALL) and (IdentOf(ASrc, LCore.ChildByField(F_ENTITY)) = NAME_EXIT) then
    begin
      var LArgs: TArray<TTSNode>:= ArgsOf(LCore);
      if Length(LArgs) <> 1 then Exit;
      ARead:= Unwrap(LArgs[0]);
      Result:= IdentOf(ASrc, ARead) = AName;
    end;
  end;

  procedure CheckSetLength(const ACall: TTSNode);  // dl:ok too-many-exit-points@3091 -- REVIEWED 2026-12-13 v169 RC-H-2: one guard clause per narrow-cut condition the doc comment lists
  begin
    var LArgs: TArray<TTSNode>:= ArgsOf(ACall);
    if Length(LArgs) <> 2 then Exit;
    var LName: string:= IdentOf(ASrc, LArgs[0]);
    if (LName = '') or (Trim(CmpText(ASrc, Unwrap(LArgs[1]))) = LITERAL_ZERO) then Exit;
    if not IsUninitString(ALocals.LocalTypeAt(LName, LineOf(ACall))) then Exit;
    { the statement holding the call must be a direct member of a statement list }
    var LStmt: TTSNode:= ACall;
    if (not LStmt.Parent.IsNull) and (LStmt.Parent.NodeType = N_STATEMENT) then LStmt:= LStmt.Parent;
    var LList: TTSNode:= LStmt.Parent;
    var LRoutine: TTSNode:= EnclosingRoutine(ACall);
    if LList.IsNull or LRoutine.IsNull then Exit;
    var LBody: TTSNode:= LRoutine.ChildByField(F_BODY);
    if LBody.IsNull or Contains(LBody, N_LAMBDA) then Exit;
    { a nested routine of this one could write the local }
    for var I: Integer:= 0 to LRoutine.NamedChildCount - 1 do
      if Contains(LRoutine.NamedChild(I), N_ROUTINE) then Exit;
    var LUses: TList<TTSNode>:= TList<TTSNode>.Create;
    try
      { SetLength must be the first use of the local in the body }
      Mentions(ASrc, LBody, LName, LUses);
      for var U: TTSNode in LUses do
        if U.StartByte < LArgs[0].StartByte then Exit;
      var LAfter: Boolean:= False;
      for var I: Integer:= 0 to LList.NamedChildCount - 1 do
      begin
        var LSib: TTSNode:= LList.NamedChild(I);
        if not LAfter then
        begin
          LAfter:= (LSib.StartByte = LStmt.StartByte) and (LSib.EndByte = LStmt.EndByte);
          Continue;
        end;
        LUses.Clear;
        Mentions(ASrc, LSib, LName, LUses);
        if LUses.Count = 0 then
        begin
          if Contains(LSib, N_WITH) or Contains(LSib, N_GOTO) then Exit;
          Continue;
        end;
        var LRead: TTSNode;
        if WholeRead(LSib, LName, Integer(LUses.Count), LRead) then
          LOut.Add(CmpFinding(AFile, RULE_SETLENGTH_READ, SEV_WARNING,
            Format('%s is read here right after SetLength(%s, %s) gave it uninitialised characters (CWE-908): the RTL does ' +
              'not clear the characters SetLength adds to a string, so the value is whatever was on the heap; fill it first ' +
              '(StringOfChar, FillChar, a loop over every character) or build the value directly',
              [CmpText(ASrc, LRead), CmpText(ASrc, Unwrap(LArgs[0])), Trim(CmpText(ASrc, Unwrap(LArgs[1])))]), LRead, LRead));
        Exit;
      end;
    finally
      LUses.Free;
    end;
  end;

  procedure Walk(const N: TTSNode);
  begin
    if N.IsNull then Exit;
    if (N.NodeType = N_CALL) and (IdentOf(ASrc, N.ChildByField(F_ENTITY)) = NAME_SETLENGTH) then CheckSetLength(N);
    for var I: Integer:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;

begin
  LOut:= TList<TLintFinding>.Create;
  try
    Walk(ARoot);
    Result:= LOut.ToArray;
  finally
    LOut.Free;
  end;
end;

type
  { One routine to scan for #33: its node, the class key its fields belong to, the call path to it. }
  TRcH2Visit = record
    Routine: TTSNode;
    ClassKey: string;
    Path: string;
    Depth: Integer;
  end;

class function TRcH2Checks.ThreadGlobals(const ACtx: TV151FileCtx; ALocals: TRcH2Locals): TArray<TLintFinding>;
var
  LFile: TThrbFile;
  LRoutines: TObjectDictionary<string, TList<TTSNode>>;  // 'cls.meth' or 'name' -> defProc nodes
  LReported: TDictionary<UInt32, Boolean>;
  LOut: TList<TLintFinding>;

  { True when AName is declared by a routine or anonymous method around ANode. }
  function Shadowed(const ANode: TTSNode; const AName: string): Boolean;
  begin
    Result:= False;
    var LNames: TList<string>:= TList<string>.Create;
    try
      var LScope: TTSNode:= ANode.Parent;
      while not LScope.IsNull do
      begin
        if (LScope.NodeType = N_ROUTINE) or (LScope.NodeType = N_LAMBDA) then
        begin
          LNames.Clear;
          ThrbDeclaredNames(LFile, LScope, LNames);
          if LNames.IndexOf(AName) >= 0 then Exit(True);
        end;
        LScope:= LScope.Parent;
      end;
    finally
      LNames.Free;
    end;
  end;

  { The routine key of a defProc and its class key ('' for a unit-level routine). }
  function RoutineKey(const ADef: TTSNode; out AClassKey: string): string;
  begin
    Result:= '';
    AClassKey:= '';
    var LHdr: TTSNode:= ADef.ChildByField(F_HEADER);
    var LName: TTSNode:= if LHdr.IsNull then Default(TTSNode) else LHdr.ChildByField(F_NAME);
    if LName.IsNull then Exit;
    if LName.NodeType = N_GENERIC_DOT then
    begin
      AClassKey:= ThrbLeaf(LFile.Canon(LName.ChildByField(F_LHS)));
      Result:= AClassKey + '.' + LFile.Canon(LName.ChildByField(F_RHS));
    end
    else if LName.NodeType = N_IDENT then Result:= LFile.Canon(LName);
  end;

  { The one defProc a bare / Self. call from a routine of AClassKey names; False when none or several. }
  function Callee(const AName, AClassKey: string; out ADef: TTSNode): Boolean;
  begin
    ADef:= Default(TTSNode);
    var LList: TList<TTSNode>;
    Result:= False;
    if (AClassKey <> '') and LRoutines.TryGetValue(AClassKey + '.' + AName, LList) then
      Result:= LList.Count = 1
    else if LRoutines.TryGetValue(AName, LList) then
      Result:= LList.Count = 1;
    if Result then ADef:= LList[0];
  end;

  procedure Scan(const AVisit: TRcH2Visit; const AQueue: TQueue<TRcH2Visit>);
  var
    LHeld: TArray<TThrbLockSpan>;

    { True when the routine holds a lock where ANode stands. }
    function LockHeld(const ANode: TTSNode): Boolean;
    begin
      Result:= False;
      for var LSpan: TThrbLockSpan in LHeld do
        if (ANode.StartByte >= LSpan.FromByte) and (ANode.StartByte < LSpan.ToByte) then Exit(True);
    end;

    procedure Visit(const N: TTSNode);
    begin
      if N.IsNull or (N.NodeType = N_LAMBDA) or (N.NodeType = N_ROUTINE) or (N.NodeType = N_WITH) then Exit;
      var LIsInc: Boolean;
      var LTarget: TTSNode:= ThrbWrittenName(LFile, N, LIsInc);
      if (not LTarget.IsNull) and not LIsInc then
      begin
        var LName: string:= LFile.Canon(LTarget);
        if ALocals.IsUnitVar(LName) and LFile.IsGlobal(LName) and not LFile.IsFieldOf(AVisit.ClassKey, LName) and
          not LockHeld(N) and not Shadowed(N, LName) and not LReported.ContainsKey(LTarget.StartByte) then
        begin
          LReported.Add(LTarget.StartByte, True);
          LOut.Add(CmpFinding(ACtx.Path, RULE_THREAD_GLOBAL, SEV_WARNING,
            Format('Unit-level variable %s is written by thread code (%s) with no lock: the main thread and every other ' +
              'thread read and write it at the same time (CWE-362); guard every access with one lock (TCriticalSection, ' +
              'TMonitor), hand the value over with Synchronize / Queue, or make it a threadvar or a field',
              [LFile.Text(LTarget), AVisit.Path]), LTarget, LTarget));
        end;
      end;
      { follow calls: a bare identifier statement, the entity of a call, or Self.X }
      if (AVisit.Depth < MAX_CALL_DEPTH) and not LockHeld(N) then
      begin
        var LCallName: TTSNode:= Default(TTSNode);
        if (N.NodeType = N_STATEMENT) and (N.NamedChildCount > 0) and (N.NamedChild(0).NodeType = N_IDENT) then
          LCallName:= N.NamedChild(0)
        else if N.NodeType = N_CALL then LCallName:= N.ChildByField(F_ENTITY);
        if (not LCallName.IsNull) and (LCallName.NodeType = N_DOT) and
          (LFile.Canon(LCallName.ChildByField(F_LHS)) = NAME_SELF) then
          LCallName:= LCallName.ChildByField(F_RHS);
        if (not LCallName.IsNull) and (LCallName.NodeType = N_IDENT) then
        begin
          var LDef: TTSNode;
          var LName: string:= LFile.Canon(LCallName);
          if Callee(LName, AVisit.ClassKey, LDef) then
          begin
            var LNext: TRcH2Visit;
            LNext.Routine:= LDef;
            RoutineKey(LDef, LNext.ClassKey);
            LNext.Path:= AVisit.Path + PATH_SEP + Trim(LFile.Text(LCallName));
            LNext.Depth:= AVisit.Depth + 1;
            AQueue.Enqueue(LNext);
          end;
        end;
      end;
      for var I: Integer:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
    end;
  begin
    var LBody: TTSNode:= AVisit.Routine.ChildByField(F_BODY);
    if LBody.IsNull then Exit;
    LHeld:= ThrbLockSpans(LFile, LBody); { a write or a call inside one of them counts as guarded }
    for var I: Integer:= 0 to LBody.NamedChildCount - 1 do Visit(LBody.NamedChild(I));
  end;

begin
  Result:= nil;
  LFile:= TThrbFile.Create(ACtx.Path, ACtx.Store, ACtx.FileId, ACtx.LibStore);
  LRoutines:= TObjectDictionary<string, TList<TTSNode>>.Create([doOwnsValues]);
  LReported:= TDictionary<UInt32, Boolean>.Create;
  LOut:= TList<TLintFinding>.Create;
  var LReader: TExprTypeReader:= nil;
  try
    if not LFile.Ok then Exit;
    LReader:= TExprTypeReader.Create(ACtx.Store, ACtx.LibStore, ACtx.FileId, TAstParseCache.Get(ACtx.Path).Src);
    if not LReader.Ready then Exit;
    for var N: TTSNode in LFile.Nodes do
      if N.NodeType = N_ROUTINE then
      begin
        var LClassKey: string;
        var LKey: string:= RoutineKey(N, LClassKey);
        if LKey = '' then Continue;
        var LList: TList<TTSNode>;
        if not LRoutines.TryGetValue(LKey, LList) then
        begin
          LList:= TList<TTSNode>.Create;
          LRoutines.Add(LKey, LList);
        end;
        LList.Add(N);
      end;
    for var LPair: TPair<string, TList<TTSNode>> in LRoutines do
    begin
      var LDot: Integer:= Pos('.', LPair.Key);
      if (LDot = 0) or (Copy(LPair.Key, LDot + 1, MaxInt) <> NAME_EXECUTE) or (LPair.Value.Count <> 1) then Continue;
      var LClassKey: string:= Copy(LPair.Key, 1, LDot - 1);
      if LReader.Descends(LClassKey, ANCESTOR_THREAD) <> tdYes then Continue;
      var LQueue: TQueue<TRcH2Visit>:= TQueue<TRcH2Visit>.Create;
      var LSeen: TDictionary<UInt32, Boolean>:= TDictionary<UInt32, Boolean>.Create;
      try
        var LStart: TRcH2Visit;
        LStart.Routine:= LPair.Value[0];
        LStart.ClassKey:= LClassKey;
        LStart.Path:= Trim(LFile.Text(LPair.Value[0].ChildByField(F_HEADER).ChildByField(F_NAME)));
        LStart.Depth:= 0;
        LQueue.Enqueue(LStart);
        while LQueue.Count > 0 do
        begin
          var LVisit: TRcH2Visit:= LQueue.Dequeue;
          if LSeen.ContainsKey(LVisit.Routine.StartByte) then Continue;
          LSeen.Add(LVisit.Routine.StartByte, True);
          Scan(LVisit, LQueue);
        end;
      finally
        LSeen.Free;
        LQueue.Free;
      end;
    end;
    Result:= LOut.ToArray;
  finally
    LReader.Free;
    LOut.Free;
    LReported.Free;
    LRoutines.Free;
    LFile.Free;
  end;
end;

{ ---------- TV169RcH2Rules ---------- }

class procedure TV169RcH2Rules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_SETLENGTH_READ, CATEGORY, SEV_WARNING, 'A local string (string, AnsiString, RawByteString, ' +
    'UTF8String, WideString) read whole (X := S, Exit(S)) by the statement right after the SetLength(S, N) that first ' +
    'sized it: SetLength does not clear the characters it adds, so the value is heap garbage (CWE-908). Needs --db; declared ' +
    'types only; dynamic arrays are zero-filled by the RTL and not reported. Fill the string first or build it directly', False));
  ADecls.Add(V151Rule(RULE_THREAD_GLOBAL, CATEGORY, SEV_WARNING, 'A unit-level variable written (G := .., SetLength, ' +
    'Include, ..) in Execute of a class the index proves descends from TThread, or in a routine of the same unit Execute ' +
    'reaches over bare-name or Self. calls, with no lock on the path: the threads race on it (CWE-362). Inc / Dec / ' +
    'G := G + e are thread-unsafe-increment; anonymous-method (Synchronize / Queue) bodies are not followed. Needs --db', False));
end;

class function TV169RcH2Rules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  if ACtx.Store = nil then Exit;
  var LSetLength: Boolean:= Enabled(RULE_SETLENGTH_READ);
  var LThread: Boolean:= Enabled(RULE_THREAD_GLOBAL);
  if not (LSetLength or LThread) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LText: string:= LowerCase(TEncoding.UTF8.GetString(LParsed.Src));
  LSetLength:= LSetLength and ContainsStr(LText, NEEDLE_SETLENGTH);
  LThread:= LThread and ContainsStr(LText, NEEDLE_EXECUTE);
  if not (LSetLength or LThread) then Exit;
  var LLocals: TRcH2Locals:= TRcH2Locals.Create(ACtx.Store.FindSymbolsByFile(ACtx.Path));
  try
    if LSetLength then
      Result:= Result + TRcH2Checks.SetLengthRead(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, LLocals);
    if LThread then
      Result:= Result + TRcH2Checks.ThreadGlobals(ACtx, LLocals);
  finally
    LLocals.Free;
  end;
end;

class function TV169RcH2Rules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@15b0 -- REVIEWED 2026-12-13 v169 RC-H-2: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV169RcH2Rules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@ef77 -- REVIEWED 2026-12-13 v169 RC-H-2: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV169RcH2Rules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@ecff -- REVIEWED 2026-12-13 v169 RC-H-2: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
