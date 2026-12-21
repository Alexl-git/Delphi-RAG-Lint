unit DRagLint.V169.RcH1;

{ Wave v169 (1.69) lane RC-H-1 -- rules #27 and #28 of docs\research\lint-rule-sources-2026-12\CANDIDATES.md, the narrow first
  cut the 1.69 coordinator set. Both read ONE unit's parse tree plus that unit's rows of the project index (declared types of
  locals, parameters, fields, unit variables and routine results); nothing is inferred. Both ship OFF.

  implicit-ansi-string-conversion (#27, bug-patterns, warning): a bare identifier whose DECLARED type is string / UnicodeString
    assigned to a name declared AnsiString / RawByteString / ShortString (string[N], AnsiString(CP) too), or passed as a value /
    const argument to a routine of the same unit whose parameter is declared so. The compiler converts to the ANSI code page and
    a character that page lacks becomes '?'. An explicit cast (AnsiString(S)) is not reported here: that is #18
    unicode-to-ansi-cast. Not reported: an expression other than a bare identifier on the right, a name the index does not type,
    a call target that is overloaded or a method of another class, anything inside `with`.
  inconsistent-lock-protection (#28, bug-patterns, warning): per class, per file. A field written inside a lock region in one
    method and written outside any lock region in ANOTHER method of the same class. A lock region runs from X.Enter / X.Acquire
    (X declared TCriticalSection) to the next X.Leave / X.Release of the same X, or from TMonitor.Enter(O) to TMonitor.Exit(O), in
    source order within one method body (the routine's end when never left). A write is `F := ..`, `Self.F := ..`, or the first
    argument of Inc / Dec / Include / Exclude. Constructors, destructors, AfterConstruction and BeforeDestruction are not counted
    (the object is not shared yet / any more). A method every one of whose call sites in the unit (bare or Self.) lies inside
    a lock region is treated as running with the lock held: its writes are not reported (they never make it a locked writer
    either). One finding per (field, method), on that method's first unlocked write.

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
  /// <summary>Rule id #27: a string / UnicodeString variable converted implicitly to an ANSI string type.</summary>
  RULE_IMPLICIT_ANSI = 'implicit-ansi-string-conversion';
  /// <summary>Rule id #28: a field written under a lock in one method and without one in another.</summary>
  RULE_INCONSISTENT_LOCK = 'inconsistent-lock-protection';

type
  /// <summary>One routine of the unit, as the index declares it.</summary>
  TRcH1Routine = record
    /// <summary>Symbol id.</summary>
    Id: Int64;
    /// <summary>Lower-case name.</summary>
    Name: string;
    /// <summary>First line of the implementation (1-based; the declaration when there is none).</summary>
    LineFrom: Integer;
    /// <summary>Last line of the implementation.</summary>
    LineTo: Integer;
    /// <summary>Lower-case short name of the class or record the routine (or the routine it is nested in) belongs to; '' for a
    /// unit-level routine.</summary>
    ClassKey: string;
    /// <summary>Normalised declared result type; '' for a procedure or an unknown result.</summary>
    ResultType: string;
    /// <summary>Normalised declared type of each parameter in order; '' for a var / out / untyped parameter.</summary>
    ParamTypes: TArray<string>;
    /// <summary>False when the parameter list could not be read (an attribute, an unbalanced bracket).</summary>
    ParamsKnown: Boolean;
  end;

  /// <summary>The index rows of one unit that the two rules read: declared types by scope.</summary>
  /// <remarks>
  /// Built once per file from ISymbolStore.FindSymbolsByFile; read-only afterwards. Types are normalised (lower case, blanks
  /// removed, a leading `system.` dropped). A name declared twice in one scope reads as unknown. Not thread-safe.
  /// </remarks>
  TRcH1Scope = class
  strict private
    FRoutines: TList<TRcH1Routine>;
    FLocals: TObjectDictionary<Int64, TDictionary<string, string>>;
    FFields: TObjectDictionary<string, TDictionary<string, string>>;
    FGlobals: TDictionary<string, string>;
    function Chain(ALine: Integer): TArray<Integer>;
  public
    /// <summary>Reads the unit's symbols.</summary>
    /// <param name="ASymbols">Every symbol the index holds for the unit (FindSymbolsByFile).</param>
    constructor Create(const ASymbols: TArray<TSymbol>);
    /// <summary>Frees the maps.</summary>
    destructor Destroy; override;
    /// <summary>The declared type of a name used at a line: a local or parameter of the routines around the line (innermost
    /// first; `Result` is the routine's result type), then a field of their class, then a unit variable.</summary>
    /// <param name="AName">The identifier as written; case is ignored.</param>
    /// <param name="ALine">1-based line of the use.</param>
    /// <returns>The normalised declared type; '' when the index declares no such name there or declares it twice.</returns>
    function TypeAt(const AName: string; ALine: Integer): string;
    /// <summary>True when a name used at a line is a field of AClassKey and no local or parameter around the line hides it.</summary>
    /// <param name="AName">The identifier; case is ignored.</param>
    /// <param name="ALine">1-based line of the use.</param>
    /// <param name="AClassKey">Lower-case short class name.</param>
    /// <returns>True for a field the index declares on that class.</returns>
    function IsFieldAt(const AName: string; ALine: Integer; const AClassKey: string): Boolean;
    /// <summary>The class key of the innermost routine around a line.</summary>
    /// <param name="ALine">1-based line.</param>
    /// <returns>Lower-case short class name; '' outside a method.</returns>
    function ClassAt(ALine: Integer): string;
    /// <summary>The one routine of the unit with this name.</summary>
    /// <param name="AName">Routine name; case is ignored.</param>
    /// <param name="ARoutine">Out: the routine when found.</param>
    /// <returns>False when the unit declares none, or more than one (overloads, same name in two classes).</returns>
    function UniqueRoutine(const AName: string; out ARoutine: TRcH1Routine): Boolean;
  end;

  /// <summary>The two RC-H-1 checks over one unit.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V169.RcH1.ReadSignature (DRagLint.V169.RcH1.pas), DRagLint.V169.RcH1.TRcH1Scope.Create (DRagLint.V169.RcH1.pas), DRagLint.V169.RcH1.TV169RcH1Rules.CheckFile (DRagLint.V169.RcH1.pas)</para>
  /// <para>Used in units: DRagLint.V169.RcH1</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcH1Checks = class
  public
    /// <summary>True for a normalised type the compiler converts to an ANSI code page: AnsiString (with or without a code
    /// page), RawByteString, ShortString, string[N].</summary>
    /// <param name="AType">Normalised type text.</param>
    /// <returns>True for an ANSI string type.</returns>
    class function IsAnsiType(const AType: string): Boolean; static;
    /// <summary>True for a normalised type that is UTF-16: string, UnicodeString.</summary>
    /// <param name="AType">Normalised type text.</param>
    /// <returns>True for a Unicode string type.</returns>
    class function IsUnicodeType(const AType: string): Boolean; static;
    /// <summary>Normalises a declared type text: lower case, blanks removed, a trailing `;` and a default value (`= ..`)
    /// dropped, a leading `system.` dropped.</summary>
    /// <param name="AText">Type text as the index stores it.</param>
    /// <returns>The normalised text.</returns>
    class function NormType(const AText: string): string; static;
    /// <summary>#27: implicit string to ANSI string conversions of bare identifiers with declared types.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from.</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <param name="AScope">The unit's index rows.</param>
    /// <returns>Findings on the converted identifier, in source order; nil when none.</returns>
    class function ImplicitAnsi(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode; AScope: TRcH1Scope): TArray<TLintFinding>; static;
    /// <summary>#28: fields written under a lock in one method and without one in another method of the same class.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from.</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <param name="AScope">The unit's index rows.</param>
    /// <returns>One finding per (field, unlocked method), on its first unlocked write; nil when none.</returns>
    class function InconsistentLock(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode; AScope: TRcH1Scope): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v169 lane RC-H-1; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV169RcH1Rules = class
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
    /// <seealso cref="DRagLint.V169.RcH1.TV169RcH1Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V169.RcH1.TV169RcH1Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V169.RcH1.TV169RcH1Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: the rules this run enabled, from the parse tree and the project index.</summary>
    /// <param name="ACtx">The file being linted; Store must be set (a run without --db reports nothing).</param>
    /// <returns>Findings; nil when none, when no RC-H-1 rule is enabled, there is no index or the unit does not parse.</returns>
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
  N_WITH = 'with';
  N_ROUTINE = 'defProc';
  N_VAR_ASSIGN_DEF = 'varAssignDef';
  N_GENERIC_DOT = 'genericDot';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_ENTITY = 'entity';
  F_ARGS = 'args';
  F_HEADER = 'header';
  F_NAME = 'name';
  F_BODY = 'body';
  NAME_RESULT = 'result';
  NAME_SELF = 'self';
  TYPE_UNICODE: array[0..1] of string = ('string', 'unicodestring');
  TYPE_ANSI: array[0..1] of string = ('rawbytestring', 'shortstring');
  TYPE_ANSI_STRING = 'ansistring';
  TYPE_SHORT_PREFIX = 'string[';
  TYPE_ANSI_CP_PREFIX = 'ansistring(';
  TYPE_CRITICAL_SECTION: array[0..1] of string = ('tcriticalsection', 'syncobjs.tcriticalsection');
  LOCK_OPEN: array[0..1] of string = ('enter', 'acquire');
  LOCK_CLOSE: array[0..1] of string = ('leave', 'release');
  MONITOR_NAMES: array[0..1] of string = ('tmonitor', 'system.tmonitor');
  MONITOR_ENTER = 'enter';
  MONITOR_EXIT = 'exit';
  MONITOR_KEY = 'tmonitor:';
  WRITE_CALLS: array[0..3] of string = ('inc', 'dec', 'include', 'exclude');
  SHARED_LIFECYCLE: array[0..1] of string = ('afterconstruction', 'beforedestruction');
  HEADER_CTOR = 'constructor';
  HEADER_DTOR = 'destructor';
  NEEDLE_CS = 'tcriticalsection';
  NEEDLE_MONITOR = 'tmonitor';
  PARAM_MODES: array[0..3] of string = ('const', 'var', 'out', 'constref');
  MODE_VAR = 'var';
  MODE_OUT = 'out';

{ ---------- helpers ---------- }

function InList(const AText: string; const AList: array of string): Boolean;
begin
  Result:= False;
  for var S: string in AList do
    if S = AText then Exit(True);
end;

{ A name without generic arguments, lower-cased. }
function ShortKey(const AName: string): string;
begin
  var LPos: Integer:= Pos('<', AName);
  Result:= LowerCase(Trim(if LPos > 0 then Copy(AName, 1, LPos - 1) else AName));
end;

{ Adds AName -> AType to ADict; a second, different declaration makes the name ambiguous. }
procedure Note(const ADict: TDictionary<string, string>; const AName, AType: string);
begin
  var LOld: string;
  if ADict.TryGetValue(AName, LOld) then
  begin
    if LOld <> AType then ADict[AName]:= AMBIGUOUS;
  end
  else ADict.Add(AName, AType);
end;

{ The position just behind the bracket that closes the one at AOpen; 0 when unbalanced. }
function CloseOf(const AText: string; AOpen: Integer): Integer;
begin
  Result:= 0;
  var LDepth: Integer:= 0;
  for var I: Integer:= AOpen to Length(AText) do
  begin
    if CharInSet(AText[I], ['(', '[']) then Inc(LDepth)
    else if CharInSet(AText[I], [')', ']']) then
    begin
      Dec(LDepth);
      if LDepth = 0 then Exit(I + 1);
    end;
  end;
end;

{ Splits AText at ASep outside brackets. }
function SplitTop(const AText: string; ASep: Char): TArray<string>;
begin
  Result:= nil;
  var LDepth: Integer:= 0;
  var LStart: Integer:= 1;
  for var I: Integer:= 1 to Length(AText) do
    if CharInSet(AText[I], ['(', '[']) then Inc(LDepth)
    else if CharInSet(AText[I], [')', ']']) then Dec(LDepth)
    else if (AText[I] = ASep) and (LDepth = 0) then
    begin
      Result:= Result + [Copy(AText, LStart, I - LStart)];
      LStart:= I + 1;
    end;
  Result:= Result + [Copy(AText, LStart, MaxInt)];
end;

{ Reads a routine signature `(params): Result` into parameter types and the result type. }
procedure ReadSignature(const ASig: string; var ARoutine: TRcH1Routine);
begin
  ARoutine.ParamTypes:= nil;
  ARoutine.ParamsKnown:= True;
  ARoutine.ResultType:= '';
  var LSig: string:= Trim(ASig);
  var LRest: string:= LSig;
  if LSig.StartsWith('(') then
  begin
    var LClose: Integer:= CloseOf(LSig, 1);
    if LClose = 0 then
    begin
      ARoutine.ParamsKnown:= False;
      Exit;
    end;
    var LCloseAt: Integer:= LClose - 1;
    var LInner: string:= Copy(LSig, 2, LCloseAt - 2);
    LRest:= Trim(Copy(LSig, LClose, MaxInt));
    if Trim(LInner) <> '' then
      for var LGroup: string in SplitTop(LInner, ';') do
      begin
        var LText: string:= Trim(LGroup);
        if LText.StartsWith('[') then
        begin
          ARoutine.ParamsKnown:= False;
          Exit;
        end;
        var LMode: string:= '';
        var LSpace: Integer:= Pos(' ', LText);
        if (LSpace > 0) and InList(LowerCase(Copy(LText, 1, LSpace - 1)), PARAM_MODES) then
        begin
          LMode:= LowerCase(Copy(LText, 1, LSpace - 1));
          LText:= Trim(Copy(LText, LSpace + 1, MaxInt));
        end;
        var LColon: Integer:= Pos(':', LText);
        var LNames: string:= if LColon > 0 then Copy(LText, 1, LColon - 1) else LText;
        var LType: string:= if LColon > 0 then TRcH1Checks.NormType(Copy(LText, LColon + 1, MaxInt)) else '';
        if (LMode = MODE_VAR) or (LMode = MODE_OUT) then LType:= '';
        for var I: Integer:= 1 to Length(SplitTop(LNames, ',')) do
          ARoutine.ParamTypes:= ARoutine.ParamTypes + [LType];
      end;
  end;
  if LRest.StartsWith(':') then ARoutine.ResultType:= TRcH1Checks.NormType(Copy(LRest, 2, MaxInt));
end;

{ The node with exprParens wrappers removed. }
function Unwrap(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  while (not Result.IsNull) and (Result.NodeType = N_PARENS) and (Result.NamedChildCount = 1) do
    Result:= Result.NamedChild(0);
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

{ The field name an assignment target or Inc argument writes: `F` or `Self.F`; '' otherwise. }
function WrittenName(const ASrc: TBytes; const ANode: TTSNode): string;
begin
  var LNode: TTSNode:= Unwrap(ANode);
  if LNode.IsNull then Exit('');
  if LNode.NodeType = N_IDENT then Exit(CmpLow(ASrc, LNode));
  Result:= '';
  if (LNode.NodeType = N_DOT) and (IdentOf(ASrc, LNode.ChildByField(F_LHS)) = NAME_SELF) then
    Result:= IdentOf(ASrc, LNode.ChildByField(F_RHS));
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

{ ---------- TRcH1Scope ---------- }

constructor TRcH1Scope.Create(const ASymbols: TArray<TSymbol>);
begin
  inherited Create;
  FRoutines:= TList<TRcH1Routine>.Create;
  FLocals:= TObjectDictionary<Int64, TDictionary<string, string>>.Create([doOwnsValues]);
  FFields:= TObjectDictionary<string, TDictionary<string, string>>.Create([doOwnsValues]);
  FGlobals:= TDictionary<string, string>.Create;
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
            var R: TRcH1Routine:= Default(TRcH1Routine);
            R.Id:= S.Id;
            R.Name:= LowerCase(S.Name);
            R.LineFrom:= if S.ImplStartLine > 0 then S.ImplStartLine else S.StartLine;
            R.LineTo:= if S.ImplEndLine > 0 then S.ImplEndLine else S.EndLine;
            ReadSignature(S.Signature, R);
            { the class: the first class / record up the parent chain }
            var LUp: TSymbol:= S;
            while LById.TryGetValue(LUp.ParentId, LUp) do
              if LUp.Kind in [skClass, skRecord] then
              begin
                R.ClassKey:= ShortKey(LUp.Name);
                Break;
              end;
            FRoutines.Add(R);
          end;
        skLocalVar, skParam:
          begin
            var LDict: TDictionary<string, string>;
            if not FLocals.TryGetValue(S.ParentId, LDict) then
            begin
              LDict:= TDictionary<string, string>.Create;
              FLocals.Add(S.ParentId, LDict);
            end;
            Note(LDict, LowerCase(S.Name), TRcH1Checks.NormType(S.Signature));
          end;
        skField:
          if LHasParent and (LParent.Kind in [skClass, skRecord]) then
          begin
            var LKey: string:= ShortKey(LParent.Name);
            var LDict: TDictionary<string, string>;
            if not FFields.TryGetValue(LKey, LDict) then
            begin
              LDict:= TDictionary<string, string>.Create;
              FFields.Add(LKey, LDict);
            end;
            Note(LDict, LowerCase(S.Name), TRcH1Checks.NormType(S.Signature));
          end;
        skVarDecl:
          if (not LHasParent) or (LParent.Kind in [skUnit, skProgram, skPackage]) then
            Note(FGlobals, LowerCase(S.Name), TRcH1Checks.NormType(S.Signature));
      end;
    end;
  finally
    LById.Free;
  end;
end;

destructor TRcH1Scope.Destroy;
begin
  FGlobals.Free;
  FFields.Free;
  FLocals.Free;
  FRoutines.Free;
  inherited;
end;

{ Indexes of the routines whose implementation spans ALine, innermost (shortest) first. }
function TRcH1Scope.Chain(ALine: Integer): TArray<Integer>;
begin
  Result:= nil;
  for var I: Integer:= 0 to FRoutines.Count - 1 do
    if InRange(ALine, FRoutines[I].LineFrom, FRoutines[I].LineTo) then
    begin
      var LPos: Integer:= Length(Result);
      var LSpan: Integer:= FRoutines[I].LineTo - FRoutines[I].LineFrom;
      while (LPos > 0) and (FRoutines[Result[LPos - 1]].LineTo - FRoutines[Result[LPos - 1]].LineFrom > LSpan) do Dec(LPos);
      Insert(I, Result, LPos);
    end;
end;

function TRcH1Scope.TypeAt(const AName: string; ALine: Integer): string;
begin
  Result:= '';
  var LName: string:= LowerCase(AName);
  var LChain: TArray<Integer>:= Chain(ALine);
  for var I: Integer in LChain do
  begin
    var LDict: TDictionary<string, string>;
    if FLocals.TryGetValue(FRoutines[I].Id, LDict) and LDict.TryGetValue(LName, Result) then
      Exit(if Result = AMBIGUOUS then '' else Result);
    if (LName = NAME_RESULT) and (FRoutines[I].ResultType <> '') then Exit(FRoutines[I].ResultType);
  end;
  if Length(LChain) > 0 then
  begin
    var LDict: TDictionary<string, string>;
    if FFields.TryGetValue(FRoutines[LChain[0]].ClassKey, LDict) and LDict.TryGetValue(LName, Result) then
      Exit(if Result = AMBIGUOUS then '' else Result);
  end;
  if FGlobals.TryGetValue(LName, Result) and (Result = AMBIGUOUS) then Result:= '';
end;

function TRcH1Scope.IsFieldAt(const AName: string; ALine: Integer; const AClassKey: string): Boolean;
begin
  Result:= False;
  var LName: string:= LowerCase(AName);
  for var I: Integer in Chain(ALine) do
  begin
    var LDict: TDictionary<string, string>;
    if FLocals.TryGetValue(FRoutines[I].Id, LDict) and LDict.ContainsKey(LName) then Exit;
  end;
  var LFields: TDictionary<string, string>;
  Result:= FFields.TryGetValue(AClassKey, LFields) and LFields.ContainsKey(LName);
end;

function TRcH1Scope.ClassAt(ALine: Integer): string;
begin
  var LChain: TArray<Integer>:= Chain(ALine);
  Result:= if Length(LChain) > 0 then FRoutines[LChain[0]].ClassKey else '';
end;

function TRcH1Scope.UniqueRoutine(const AName: string; out ARoutine: TRcH1Routine): Boolean;
begin
  ARoutine:= Default(TRcH1Routine);
  var LName: string:= LowerCase(AName);
  var LCount: Integer:= 0;
  for var R: TRcH1Routine in FRoutines do
    if R.Name = LName then
    begin
      Inc(LCount);
      ARoutine:= R;
    end;
  Result:= LCount = 1;
end;

{ ---------- TRcH1Checks ---------- }

class function TRcH1Checks.NormType(const AText: string): string;
begin
  var LText: string:= AText;
  var LEq: Integer:= Pos('=', LText);
  if LEq > 0 then LText:= Copy(LText, 1, LEq - 1);
  Result:= LowerCase(StringReplace(StringReplace(Trim(LText), ' ', '', [rfReplaceAll]), ';', '', [rfReplaceAll]));
  if Result.StartsWith(SYSTEM_PREFIX) then Result:= Copy(Result, Length(SYSTEM_PREFIX) + 1, MaxInt);
end;

class function TRcH1Checks.IsAnsiType(const AType: string): Boolean;
begin
  Result:= (AType = TYPE_ANSI_STRING) or InList(AType, TYPE_ANSI) or AType.StartsWith(TYPE_SHORT_PREFIX) or
    AType.StartsWith(TYPE_ANSI_CP_PREFIX);
end;

class function TRcH1Checks.IsUnicodeType(const AType: string): Boolean;
begin
  Result:= InList(AType, TYPE_UNICODE);
end;

class function TRcH1Checks.ImplicitAnsi(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode; AScope: TRcH1Scope): TArray<TLintFinding>;
var
  LOut: TList<TLintFinding>;

  procedure Report(const ASource: TTSNode; const AFrom, ATo, AToType, AWhat: string);
  begin
    LOut.Add(CmpFinding(AFile, RULE_IMPLICIT_ANSI, SEV_WARNING,
      Format('%s (string) %s %s (%s): the implicit conversion to the ANSI code page turns every character the page lacks ' +
        'into ''?''; convert explicitly (UTF8Encode, TEncoding) or declare both sides with the same string type',
        [AFrom, AWhat, ATo, AToType]), ASource, ASource));
  end;

  procedure CheckAssign(const N: TTSNode);
  begin
    var LLhs: TTSNode:= N.ChildByField(F_LHS);
    if LLhs.IsNull then Exit;
    var LTarget: string:= '';
    var LTargetNode: TTSNode:= LLhs;
    if LLhs.NodeType = N_VAR_ASSIGN_DEF then
    begin
      for var I: Integer:= 0 to LLhs.NamedChildCount - 1 do
        if (LTarget = '') and (LLhs.NamedChild(I).NodeType = N_IDENT) then
        begin
          LTargetNode:= LLhs.NamedChild(I);
          LTarget:= CmpLow(ASrc, LTargetNode);
        end;
    end
    else LTarget:= IdentOf(ASrc, LLhs);
    var LRhs: TTSNode:= Unwrap(N.ChildByField(F_RHS));
    var LSource: string:= IdentOf(ASrc, LRhs);
    if (LTarget = '') or (LSource = '') then Exit;
    var LLine: Integer:= LineOf(N);
    var LToType: string:= AScope.TypeAt(LTarget, LLine);
    if IsAnsiType(LToType) and IsUnicodeType(AScope.TypeAt(LSource, LLine)) then
      Report(LRhs, CmpText(ASrc, LRhs), CmpText(ASrc, LTargetNode), LToType, 'assigned to');
  end;

  procedure CheckCall(const N: TTSNode);
  begin
    var LName: string:= IdentOf(ASrc, N.ChildByField(F_ENTITY));
    var LRoutine: TRcH1Routine;
    if (LName = '') or not AScope.UniqueRoutine(LName, LRoutine) or not LRoutine.ParamsKnown then Exit;
    var LLine: Integer:= LineOf(N);
    if (LRoutine.ClassKey <> '') and (LRoutine.ClassKey <> AScope.ClassAt(LLine)) then Exit;
    var LArgs: TArray<TTSNode>:= ArgsOf(N);
    if Length(LArgs) > Length(LRoutine.ParamTypes) then Exit;
    for var I: Integer:= 0 to High(LArgs) do
    begin
      var LSource: string:= IdentOf(ASrc, LArgs[I]);
      if (LSource <> '') and IsAnsiType(LRoutine.ParamTypes[I]) and IsUnicodeType(AScope.TypeAt(LSource, LLine)) then
        Report(Unwrap(LArgs[I]), CmpText(ASrc, Unwrap(LArgs[I])), Format('parameter %d of %s', [I + 1, CmpText(ASrc, N.ChildByField(F_ENTITY))]),
          LRoutine.ParamTypes[I], 'passed as');
    end;
  end;

  procedure Walk(const N: TTSNode);
  begin
    if N.IsNull or (N.NodeType = N_WITH) then Exit;
    if N.NodeType = N_ASSIGN then CheckAssign(N)
    else if N.NodeType = N_CALL then CheckCall(N);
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
  { One write of a field inside a method, or (IsCall) one mention of a method of the same class: Field = the callee. }
  TRcH1Write = record
    IsCall: Boolean;
    ByCaller: Boolean;  { not locked here, but every caller holds a lock: never reported, never a locked writer }
    Field: string;
    Method: string;
    Locked: Boolean;
    Node: TTSNode;
  end;

  { One lock event: an Enter (AOpen) or a Leave of a lock key, at a byte offset. }
  TRcH1LockEvent = record
    Key: string;
    Open: Boolean;
    Offset: UInt32;
  end;

  { One lock region in bytes. }
  TRcH1Region = record
    FromByte: UInt32;
    ToByte: UInt32;
  end;

class function TRcH1Checks.InconsistentLock(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode; AScope: TRcH1Scope): TArray<TLintFinding>;
var
  LWrites: TObjectDictionary<string, TList<TRcH1Write>>;   // class key -> writes in source order
  LMethodNames: TDictionary<string, string>;               // class key + '.' + method -> as written

  { The lock event a node is, if any. }
  function LockEvent(const N: TTSNode; out AEvent: TRcH1LockEvent): Boolean;  // dl:ok too-many-exit-points@dee2 -- REVIEWED 2026-12-11 v169 RC-H-1: guard clauses of a two-shape matcher (critical section / TMonitor); each Exit rejects one shape condition
  begin
    Result:= False;
    AEvent:= Default(TRcH1LockEvent);
    if N.NodeType = N_DOT then
    begin
      var LRecv: string:= WrittenName(ASrc, N.ChildByField(F_LHS));
      var LVerb: string:= IdentOf(ASrc, N.ChildByField(F_RHS));
      if (LRecv = '') or not (InList(LVerb, LOCK_OPEN) or InList(LVerb, LOCK_CLOSE)) then Exit;
      if not InList(AScope.TypeAt(LRecv, LineOf(N)), TYPE_CRITICAL_SECTION) then Exit;
      AEvent.Key:= LRecv;
      AEvent.Open:= InList(LVerb, LOCK_OPEN);
      AEvent.Offset:= if AEvent.Open then N.EndByte else N.StartByte;
      Exit(True);
    end;
    if N.NodeType <> N_CALL then Exit;
    var LEntity: TTSNode:= N.ChildByField(F_ENTITY);
    if LEntity.IsNull or (LEntity.NodeType <> N_DOT) or not InList(CmpLow(ASrc, LEntity.ChildByField(F_LHS)), MONITOR_NAMES) then Exit;
    var LVerb: string:= IdentOf(ASrc, LEntity.ChildByField(F_RHS));
    var LArgs: TArray<TTSNode>:= ArgsOf(N);
    if (Length(LArgs) = 0) or not ((LVerb = MONITOR_ENTER) or (LVerb = MONITOR_EXIT)) then Exit;
    AEvent.Key:= MONITOR_KEY + CmpLow(ASrc, LArgs[0]);
    AEvent.Open:= LVerb = MONITOR_ENTER;
    AEvent.Offset:= if AEvent.Open then N.EndByte else N.StartByte;
    Result:= True;
  end;

  procedure ScanMethod(const ADef: TTSNode; const AClassKey, AMethod: string);
  var
    LEvents: TList<TRcH1LockEvent>;
    LCands: TList<TRcH1Write>;

    { a bare or Self. mention of another method of this class: a call site whose lock state the callee inherits }
    procedure NoteCall(const N: TTSNode);
    begin
      var LCallee: string:= CmpLow(ASrc, N);
      if (LCallee = AMethod) or not LMethodNames.ContainsKey(AClassKey + '.' + LCallee) then Exit;
      var LParent: TTSNode:= N.Parent;
      if (not LParent.IsNull) and (LParent.NodeType = N_DOT) and
        (LParent.ChildByField(F_RHS).StartByte = N.StartByte) and (IdentOf(ASrc, LParent.ChildByField(F_LHS)) <> NAME_SELF) then Exit;
      var W: TRcH1Write;
      W.IsCall:= True;
      W.ByCaller:= False;
      W.Field:= LCallee;
      W.Method:= AMethod;
      W.Locked:= False;
      W.Node:= N;
      LCands.Add(W);
    end;

    { one pass: lock events, candidate writes and call sites in source order }
    procedure Visit(const N: TTSNode);
    begin
      if N.IsNull or (N.NodeType = N_WITH) then Exit;
      var LEvent: TRcH1LockEvent;
      if LockEvent(N, LEvent) then LEvents.Add(LEvent);
      var LTarget: TTSNode:= Default(TTSNode);
      if N.NodeType = N_ASSIGN then LTarget:= N.ChildByField(F_LHS)
      else if (N.NodeType = N_CALL) and InList(IdentOf(ASrc, N.ChildByField(F_ENTITY)), WRITE_CALLS) then
      begin
        var LArgs: TArray<TTSNode>:= ArgsOf(N);
        if Length(LArgs) > 0 then LTarget:= LArgs[0];
      end;
      if N.NodeType = N_IDENT then NoteCall(N);
      var LName: string:= if LTarget.IsNull then '' else WrittenName(ASrc, LTarget);
      if (LName <> '') and AScope.IsFieldAt(LName, LineOf(N), AClassKey) then
      begin
        var W: TRcH1Write;
        W.IsCall:= False;
        W.ByCaller:= False;
        W.Field:= LName;
        W.Method:= AMethod;
        W.Locked:= False;
        W.Node:= Unwrap(LTarget);
        if W.Node.NodeType = N_DOT then W.Node:= W.Node.ChildByField(F_RHS);
        LCands.Add(W);
      end;
      for var I: Integer:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
    end;

  begin
    LEvents:= TList<TRcH1LockEvent>.Create;
    LCands:= TList<TRcH1Write>.Create;
    var LRegions: TList<TRcH1Region>:= TList<TRcH1Region>.Create;
    try
      Visit(ADef.ChildByField(F_BODY));
      { pair each open with the next close of the same key; an open never closed runs to the routine's end }
      var LOpen: TDictionary<string, TList<UInt32>>:= TDictionary<string, TList<UInt32>>.Create;
      try
        for var E: TRcH1LockEvent in LEvents do
        begin
          var LStack: TList<UInt32>;
          if not LOpen.TryGetValue(E.Key, LStack) then
          begin
            LStack:= TList<UInt32>.Create;
            LOpen.Add(E.Key, LStack);
          end;
          if E.Open then LStack.Add(E.Offset)
          else if LStack.Count > 0 then
          begin
            var R: TRcH1Region;
            R.FromByte:= LStack.Last;
            R.ToByte:= E.Offset;
            LStack.Delete(LStack.Count - 1);
            LRegions.Add(R);
          end;
        end;
        for var LStack: TList<UInt32> in LOpen.Values do
        begin
          for var LFrom: UInt32 in LStack do
          begin
            var R: TRcH1Region;
            R.FromByte:= LFrom;
            R.ToByte:= ADef.EndByte;
            LRegions.Add(R);
          end;
          LStack.Free;
        end;
      finally
        LOpen.Free;
      end;
      var LList: TList<TRcH1Write>;
      if not LWrites.TryGetValue(AClassKey, LList) then
      begin
        LList:= TList<TRcH1Write>.Create;
        LWrites.Add(AClassKey, LList);
      end;
      for var W: TRcH1Write in LCands do
      begin
        var LW: TRcH1Write:= W;
        for var R: TRcH1Region in LRegions do
          if (R.FromByte <= W.Node.StartByte) and (W.Node.StartByte < R.ToByte) then LW.Locked:= True;
        LList.Add(LW);
      end;
    finally
      LRegions.Free;
      LCands.Free;
      LEvents.Free;
    end;
  end;

  { AScan False: only collect the method names (pre-pass, so a call to a method implemented further down is seen). }
  procedure Walk(const N: TTSNode; AScan: Boolean);
  begin
    if N.IsNull then Exit;
    if N.NodeType = N_ROUTINE then
    begin
      var LHdr: TTSNode:= N.ChildByField(F_HEADER);
      var LName: TTSNode:= if LHdr.IsNull then Default(TTSNode) else LHdr.ChildByField(F_NAME);
      if (not LName.IsNull) and (LName.NodeType = N_GENERIC_DOT) then
      begin
        var LClassPath: string:= CmpLow(ASrc, LName.ChildByField(F_LHS));
        var LDot: Integer:= LastDelimiter('.', LClassPath);
        var LClassKey: string:= ShortKey(Copy(LClassPath, LDot + 1, MaxInt));
        var LMethod: string:= CmpLow(ASrc, LName.ChildByField(F_RHS));
        var LHead: string:= CmpLow(ASrc, LHdr);
        var LShared: Boolean:= not (LHead.StartsWith(HEADER_CTOR) or LHead.StartsWith(HEADER_DTOR) or
          LHead.StartsWith('class' + HEADER_CTOR) or LHead.StartsWith('class' + HEADER_DTOR) or InList(LMethod, SHARED_LIFECYCLE));
        if LShared and (LClassKey <> '') then
        begin
          LMethodNames.AddOrSetValue(LClassKey + '.' + LMethod, Trim(CmpText(ASrc, LName)));
          if AScan then ScanMethod(N, LClassKey, LMethod);
        end;
      end;
      Exit;  { a nested routine is scanned with its method }
    end;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I), AScan);
  end;

  { Methods every one of whose call sites in the unit lies in a lock region: the caller holds the lock. }
  function CallerLocked(const AList: TList<TRcH1Write>): TDictionary<string, Boolean>;
  begin
    Result:= TDictionary<string, Boolean>.Create;
    for var W: TRcH1Write in AList do
      if W.IsCall then
        Result.AddOrSetValue(W.Field, W.Locked and (not Result.ContainsKey(W.Field) or Result[W.Field]));
  end;

begin
  LWrites:= TObjectDictionary<string, TList<TRcH1Write>>.Create([doOwnsValues]);
  LMethodNames:= TDictionary<string, string>.Create;
  var LOut: TList<TLintFinding>:= TList<TLintFinding>.Create;
  try
    Walk(ARoot, False);
    Walk(ARoot, True);
    for var LPair: TPair<string, TList<TRcH1Write>> in LWrites do
    begin
      { a write in a method only ever called under a lock is not reported }
      var LByCaller: TDictionary<string, Boolean>:= CallerLocked(LPair.Value);
      try
        for var I: Integer:= 0 to LPair.Value.Count - 1 do
        begin
          var W: TRcH1Write:= LPair.Value[I];
          var LHeld: Boolean;
          if (not W.IsCall) and (not W.Locked) and LByCaller.TryGetValue(W.Method, LHeld) and LHeld then
          begin
            W.ByCaller:= True;
            LPair.Value[I]:= W;
          end;
        end;
      finally
        LByCaller.Free;
      end;
      { field -> the methods that write it under a lock }
      var LLockedIn: TDictionary<string, TList<string>>:= TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
      var LDone: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
      try
        for var W: TRcH1Write in LPair.Value do
          if W.Locked and not W.IsCall then  { a caller-held write never makes a method a locked writer }
          begin
            var LMethods: TList<string>;
            if not LLockedIn.TryGetValue(W.Field, LMethods) then
            begin
              LMethods:= TList<string>.Create;
              LLockedIn.Add(W.Field, LMethods);
            end;
            if not LMethods.Contains(W.Method) then LMethods.Add(W.Method);
          end;
        for var W: TRcH1Write in LPair.Value do
        begin
          var LMethods: TList<string>;
          if W.IsCall or W.Locked or W.ByCaller or not LLockedIn.TryGetValue(W.Field, LMethods) or LDone.ContainsKey(W.Field + '.' + W.Method) then Continue;
          var LOther: string:= '';
          for var M: string in LMethods do
            if (LOther = '') and (M <> W.Method) then LOther:= M;
          if LOther = '' then Continue;
          LDone.Add(W.Field + '.' + W.Method, True);
          LOut.Add(CmpFinding(AFile, RULE_INCONSISTENT_LOCK, SEV_WARNING,
            Format('Field %s is written under a lock in %s but without one here, in %s: another thread can see a half-done ' +
              'update or lose this write; take the same lock here, or make the field thread-safe another way',
              [CmpText(ASrc, W.Node), LMethodNames[LPair.Key + '.' + LOther], LMethodNames[LPair.Key + '.' + W.Method]]),
            W.Node, W.Node));
        end;
      finally
        LDone.Free;
        LLockedIn.Free;
      end;
    end;
    Result:= LOut.ToArray;
  finally
    LOut.Free;
    LMethodNames.Free;
    LWrites.Free;
  end;
end;

{ ---------- TV169RcH1Rules ---------- }

class procedure TV169RcH1Rules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_IMPLICIT_ANSI, CATEGORY, SEV_WARNING, 'A variable declared string / UnicodeString assigned to a ' +
    'name declared AnsiString / RawByteString / ShortString, or passed to such a value / const parameter of a routine of the ' +
    'same unit: the compiler converts to the ANSI code page and every character the page lacks becomes ''?''. Needs --db; ' +
    'declared types only (bare identifiers, no inference); explicit casts are unicode-to-ansi-cast. Convert explicitly ' +
    '(UTF8Encode, TEncoding) or use one string type', False));
  ADecls.Add(V151Rule(RULE_INCONSISTENT_LOCK, CATEGORY, SEV_WARNING, 'A field written inside a TCriticalSection Enter / ' +
    'Leave (Acquire / Release) or TMonitor.Enter / Exit region in one method and written outside any such region in another ' +
    'method of the same class (per unit; constructors, destructors, AfterConstruction and BeforeDestruction not counted). ' +
    'Needs --db. Take the same lock on every write', False));
end;

class function TV169RcH1Rules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  if ACtx.Store = nil then Exit;
  var LAnsi: Boolean:= Enabled(RULE_IMPLICIT_ANSI);
  var LLock: Boolean:= Enabled(RULE_INCONSISTENT_LOCK);
  if not (LAnsi or LLock) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  if LLock then
  begin
    var LText: string:= LowerCase(TEncoding.UTF8.GetString(LParsed.Src));
    LLock:= ContainsStr(LText, NEEDLE_CS) or ContainsStr(LText, NEEDLE_MONITOR);
  end;
  if not (LAnsi or LLock) then Exit;
  var LScope: TRcH1Scope:= TRcH1Scope.Create(ACtx.Store.FindSymbolsByFile(ACtx.Path));
  try
    if LAnsi then
      Result:= Result + TRcH1Checks.ImplicitAnsi(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, LScope);
    if LLock then
      Result:= Result + TRcH1Checks.InconsistentLock(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, LScope);
  finally
    LScope.Free;
  end;
end;

class function TV169RcH1Rules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@716a -- REVIEWED 2026-12-11 v169 RC-H-1: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV169RcH1Rules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@819e -- REVIEWED 2026-12-11 v169 RC-H-1: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV169RcH1Rules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@1d9f -- REVIEWED 2026-12-11 v169 RC-H-1: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
