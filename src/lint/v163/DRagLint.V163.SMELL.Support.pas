unit DRagLint.V163.SMELL.Support;

{ drag-lint 1.63 lane Q2RULES2 -- the three G-60 smell rules, read from ONE unit's parse tree
  (no index, no library). All three are hints and OFF by default (owner ruling Q162-7: smells ship OFF).

  replace-temp-with-query (Fowler): a local of a METHOD that is written once, by an unconditional
    top-level `Temp := <expr>` (or an inline `var Temp := <expr>`), and read at least once, where
    <expr> is a computation (it holds a binary operator), calls nothing with arguments, reads no local,
    no parameter and no Result, and none of the names it reads is written anywhere in the routine.
    Such a temp is a query in disguise: a parameterless method of the class can return <expr>.
    Not reported: a temp that is also passed as a call argument, taken the address of (@), used as a
    loop variable or written twice; a routine that holds a `with` statement (names are ambiguous).

  primitive-obsession: a routine declaration with at least PRIMITIVE_MIN_PARAMS parameters, EVERY one
    of a built-in simple type (string, Integer, Double, Boolean, TDateTime ...), at least
    PRIMITIVE_MIN_SAME of them of the same type: a concept (an address, a size, a connection) is
    carried as loose primitives. Reported where the signature is decided: the declaration inside a
    type, the interface-section declaration, or an implementation-only routine; never on an
    `override` (the ancestor decided it) and never twice for one routine.

  derived-variable (Fowler, "replace derived variable with query"): a field of a class declared in
    the unit that the class's own methods write at DERIVED_MIN_SITES or more places, every time with
    the same expression (blanks and case ignored), which reads at least one other field of the class
    and not the field itself. A constructor or destructor assigning a literal (the zero value) is not
    counted as a site. Not reported: a field also passed as a call argument or taken the address of;
    a class with a method holding a `with` statement; a site whose expression reads a local or a
    parameter of its method. }

interface

uses
  System.SysUtils, System.Generics.Collections, TreeSitter, DRagLint.Core.Model;

const
  /// <summary>Rule id: a single-assignment temp that could be a query method.</summary>
  RULE_REPLACE_TEMP_WITH_QUERY = 'replace-temp-with-query';
  /// <summary>Rule id: a signature made of loose primitives.</summary>
  RULE_PRIMITIVE_OBSESSION = 'primitive-obsession';
  /// <summary>Rule id: a field that is always recomputed from other fields.</summary>
  RULE_DERIVED_VARIABLE = 'derived-variable';
  /// <summary>primitive-obsession: parameters a signature has at least.</summary>
  PRIMITIVE_MIN_PARAMS = 4;
  /// <summary>primitive-obsession: parameters of one primitive type the signature has at least.</summary>
  PRIMITIVE_MIN_SAME = 3;
  /// <summary>derived-variable: places the same expression is assigned at least.</summary>
  DERIVED_MIN_SITES = 2;

type
  /// <summary>Which of the three smell rules a run computes.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V163.SMELL.Support.pas), DRagLint.V163.SMELL.Support.TSmellChecks.Check (DRagLint.V163.SMELL.Support.pas), DRagLint.V163.SMELL.Support.TSmellRun.Run (DRagLint.V163.SMELL.Support.pas), DRagLint.V163.SMELL.TV163SmellRules.CheckFile (DRagLint.V163.SMELL.pas)</para>
  /// <para>Used in units: DRagLint.V163.SMELL, DRagLint.V163.SMELL.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSmellWants = record
    /// <summary>Compute replace-temp-with-query.</summary>
    TempWithQuery: Boolean;
    /// <summary>Compute primitive-obsession.</summary>
    PrimitiveObsession: Boolean;
    /// <summary>Compute derived-variable.</summary>
    DerivedVariable: Boolean;
  end;

  /// <summary>The G-60 smell checks over one parsed unit.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V163.SMELL.TV163SmellRules.CheckFile (DRagLint.V163.SMELL.pas)</para>
  /// <para>Used in units: DRagLint.V163.SMELL</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSmellChecks = class
  public
    /// <summary>Runs the wanted smell rules over one unit.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <param name="AWants">Which rules to compute.</param>
    /// <returns>Findings (severity hint), in source order per rule; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V163.SMELL.TV163SmellRules.CheckFile (DRagLint.V163.SMELL.pas)</para>
    /// <para>Calls: DRagLint.V163.SMELL.Support.TSmellRun.Create, DRagLint.V163.SMELL.Support.TSmellRun.Run, TreeSitter.TTSNodeHelper.IsNull</para>
    /// <para>Returns: nil; LRun.Run(AWants)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V163.SMELL.Support.TSmellRun.Create"/>
    /// <seealso cref="DRagLint.V163.SMELL.Support.TSmellRun.Run"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode;
      const AWants: TSmellWants): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.StrUtils, DRagLint.V151.CMP.Support;

const
  SEVERITY = 'hint';
  N_ROUTINE = 'defProc';
  N_HEADER = 'declProc';
  N_BLOCK = 'block';
  N_IDENT = 'identifier';
  N_ASSIGN = 'assignment';
  N_DOT = 'exprDot';
  N_GENERIC_DOT = 'genericDot';
  N_ARGS = 'exprArgs';
  N_CALL = 'exprCall';
  N_BINARY = 'exprBinary';
  N_INLINE_VAR = 'varAssignDef';
  N_INLINE_VAR_NOINIT = 'varDef';
  N_VARS = 'declVars';
  N_VAR = 'declVar';
  N_PARAM = 'declArg';
  N_FIELD = 'declField';
  N_CLASS = 'declClass';
  N_TYPE_DECL = 'declType';
  K_WITH = 'kWith';
  N_UNARY = 'exprUnary';
  N_FOREACH = 'foreach';
  K_AT = 'kAt';
  K_OVERRIDE = 'kOverride';
  K_CONSTRUCTOR = 'kConstructor';
  K_DESTRUCTOR = 'kDestructor';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_NAME = 'name';
  F_TYPE = 'type';
  F_BODY = 'body';
  F_HEADER = 'header';
  F_ARGS = 'args';
  NAME_RESULT = 'result';
  NAME_SELF = 'self';
  PRIMITIVE_TYPES: array[0..40] of string = ('string', 'ansistring', 'widestring', 'unicodestring',
    'shortstring', 'rawbytestring', 'utf8string', 'char', 'ansichar', 'widechar', 'integer', 'cardinal',
    'shortint', 'smallint', 'longint', 'int64', 'byte', 'word', 'longword', 'uint64', 'nativeint',
    'nativeuint', 'int8', 'int16', 'int32', 'uint8', 'uint16', 'uint32', 'single', 'double', 'extended',
    'real', 'currency', 'comp', 'boolean', 'bytebool', 'wordbool', 'longbool', 'tdatetime', 'tdate', 'ttime');
  /// <summary>primitive-obsession: RTL routines (lower case) a same-named routine mirrors; their loose-primitive signature is fixed by the RTL.</summary>
  RTL_SIGNATURES: array[0..11] of string = ('doencodedate', 'dodecodedate', 'encodedate', 'encodetime', 'encodedatetime',
    'decodedate', 'decodetime', 'tryencodedate', 'tryencodetime', 'tryencodedatetime', 'encodedateday', 'encodedateweek');
  MAX_SHOWN_EXPR = 60;

type
  { One assignment of a field inside a method of its class. }
  TFieldSite = record
    Rhs: TTSNode;
    Method: string;
  end;

  { One run over one unit; owns nothing but its lists. }
  TSmellRun = class  // dl:ok high-response@88bd -- REVIEWED 2026-12-01 v163 Q2RULES2: one private run object for three tree-walking rules that share the walk helpers; splitting it per rule would duplicate the helpers
  private
    FFile: string;
    FSrc: TBytes;
    FRoot: TTSNode;
    FOut: TList<TLintFinding>;
    function Low(const N: TTSNode): string;
    function Shown(const N: TTSNode): string;
    procedure Emit(const ARule, AMessage: string; const AFrom, ATo: TTSNode);
    class procedure Collect(const N: TTSNode; const AType: string; AOut: TList<TTSNode>); static;
    class function Contains(const N: TTSNode; const AType: string): Boolean; static;
    class function IsMemberName(const N: TTSNode): Boolean; static;
    class function SameNode(const A, B: TTSNode): Boolean; static;
    procedure ReadNames(const N: TTSNode; AOut: TList<string>);
    procedure ParamNames(const AHeader: TTSNode; AOut: TDictionary<string, Boolean>);
    procedure LocalNames(const ARoutine: TTSNode; AOut: TDictionary<string, Boolean>);
    procedure WrittenNames(const ABody: TTSNode; AOut: TDictionary<string, Boolean>);
    function IsPossibleWrite(const AIdent: TTSNode): Boolean;
    function IsRtlMirror(const AHeader: TTSNode): Boolean;
    function IsResultBuilder(const AHeader: TTSNode): Boolean;
    function MethodClass(const ARoutine: TTSNode; out AMethod: string): string;
    { replace-temp-with-query }
    class function TempOf(const AAssign: TTSNode): TTSNode; static;
    function TempReads(const ATarget: TTSNode; AIdents: TList<TTSNode>): Integer;
    function ReadsOnlyStable(const ARhs: TTSNode; ALocals, AParams, AWritten: TDictionary<string, Boolean>): Boolean;
    procedure CheckTemps(const ARoutine: TTSNode);
    { primitive-obsession }
    procedure CheckSignature(const AHeader: TTSNode);
    procedure CheckSignatures;
    { derived-variable }
    procedure ClassFields(const AClass: TTSNode; AFields: TDictionary<string, TTSNode>);
    class function IsLiteral(const N: TTSNode): Boolean; static;
    procedure CollectSites(const ARoutine: TTSNode; const AMethod: string; AFields: TDictionary<string, TTSNode>;
      ASites: TObjectDictionary<string, TList<TFieldSite>>; ABlocked: TDictionary<string, Boolean>);
    procedure ReportDerived(const AField: string; ASites: TList<TFieldSite>; AFields: TDictionary<string, TTSNode>);
    procedure CheckClass(const AClass: TTSNode; const AName: string; ARoutines: TList<TTSNode>);
    procedure CheckDerived;
  public
    constructor Create(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode);
    destructor Destroy; override;
    function Run(const AWants: TSmellWants): TArray<TLintFinding>;
  end;

constructor TSmellRun.Create(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode);
begin
  inherited Create;
  FFile:= AFile;
  FSrc:= ASrc;
  FRoot:= ARoot;
  FOut:= TList<TLintFinding>.Create;
end;

destructor TSmellRun.Destroy;
begin
  FOut.Free;
  inherited Destroy;
end;

function TSmellRun.Low(const N: TTSNode): string;
begin
  Result:= CmpLow(FSrc, N);
end;

{ Source text with runs of blanks folded, cut for a message. }
function TSmellRun.Shown(const N: TTSNode): string;
begin
  Result:= Trim(CmpText(FSrc, N));
  while Result.Contains('  ') do
    Result:= StringReplace(Result, '  ', ' ', [rfReplaceAll]);
  Result:= StringReplace(StringReplace(Result, #13, '', [rfReplaceAll]), #10, ' ', [rfReplaceAll]);
  if Length(Result) > MAX_SHOWN_EXPR then
    Result:= Copy(Result, 1, MAX_SHOWN_EXPR) + '...';
end;

procedure TSmellRun.Emit(const ARule, AMessage: string; const AFrom, ATo: TTSNode);
begin
  FOut.Add(CmpFinding(FFile, ARule, SEVERITY, AMessage, AFrom, ATo));
end;

class procedure TSmellRun.Collect(const N: TTSNode; const AType: string; AOut: TList<TTSNode>);
begin
  if N.IsNull then Exit;
  if N.NodeType = AType then AOut.Add(N);
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    Collect(N.NamedChild(I), AType, AOut);
end;

class function TSmellRun.Contains(const N: TTSNode; const AType: string): Boolean;
begin
  if N.IsNull then Exit(False);
  if N.NodeType = AType then Exit(True);
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if Contains(N.NamedChild(I), AType) then Exit(True);
  Result:= False;
end;

class function TSmellRun.SameNode(const A, B: TTSNode): Boolean;
begin
  Result:= (not A.IsNull) and (not B.IsNull) and (A.StartByte = B.StartByte) and (A.EndByte = B.EndByte);
end;

{ The `Name` of `Obj.Name`: a member, not a variable of the routine. }
class function TSmellRun.IsMemberName(const N: TTSNode): Boolean;
begin
  var P: TTSNode:= N.Parent;
  Result:= (not P.IsNull) and (P.NodeType = N_DOT) and SameNode(P.ChildByField(F_RHS), N);
end;

{ Every identifier read under N that names a variable (members after a dot left out), lower case. }
procedure TSmellRun.ReadNames(const N: TTSNode; AOut: TList<string>);
var
  LIdents: TList<TTSNode>;
begin
  LIdents:= TList<TTSNode>.Create;
  try
    Collect(N, N_IDENT, LIdents);
    for var LIdent: TTSNode in LIdents do
      if not IsMemberName(LIdent) then AOut.Add(Low(LIdent));
  finally
    LIdents.Free;
  end;
end;

procedure TSmellRun.ParamNames(const AHeader: TTSNode; AOut: TDictionary<string, Boolean>);
begin
  var LArgs: TTSNode:= AHeader.ChildByField(F_ARGS);
  if LArgs.IsNull then Exit;
  for var I: Integer:= 0 to LArgs.NamedChildCount - 1 do
  begin
    var LArg: TTSNode:= LArgs.NamedChild(I);
    if LArg.NodeType <> N_PARAM then Continue;
    for var J: Integer:= 0 to LArg.NamedChildCount - 1 do
      if LArg.NamedChild(J).NodeType = N_IDENT then AOut.AddOrSetValue(Low(LArg.NamedChild(J)), True);
  end;
end;

{ Locals of the var sections and the inline vars of the body. }
procedure TSmellRun.LocalNames(const ARoutine: TTSNode; AOut: TDictionary<string, Boolean>);
var
  LNodes: TList<TTSNode>;
begin
  for var I: Integer:= 0 to ARoutine.NamedChildCount - 1 do
  begin
    var LSection: TTSNode:= ARoutine.NamedChild(I);
    if LSection.NodeType <> N_VARS then Continue;
    for var J: Integer:= 0 to LSection.NamedChildCount - 1 do
    begin
      var LVar: TTSNode:= LSection.NamedChild(J);
      if LVar.NodeType <> N_VAR then Continue;
      for var K: Integer:= 0 to LVar.NamedChildCount - 1 do
        if LVar.NamedChild(K).NodeType = N_IDENT then AOut.AddOrSetValue(Low(LVar.NamedChild(K)), True);
    end;
  end;
  LNodes:= TList<TTSNode>.Create;
  try
    Collect(ARoutine.ChildByField(F_BODY), N_INLINE_VAR, LNodes);
    Collect(ARoutine.ChildByField(F_BODY), N_INLINE_VAR_NOINIT, LNodes);
    for var LDef: TTSNode in LNodes do
      for var K: Integer:= 0 to LDef.NamedChildCount - 1 do
        if LDef.NamedChild(K).NodeType = N_IDENT then AOut.AddOrSetValue(Low(LDef.NamedChild(K)), True);
  finally
    LNodes.Free;
  end;
end;

{ An occurrence that may change the variable without an assignment: a call argument (var / out),
  the operand of @, the variable of a for-in loop. }
function TSmellRun.IsPossibleWrite(const AIdent: TTSNode): Boolean;
begin
  var P: TTSNode:= AIdent.Parent;
  if P.IsNull then Exit(False);
  Result:= (P.NodeType = N_ARGS) or P.NodeType.StartsWith(N_FOREACH) or
    ((P.NodeType = N_UNARY) and Contains(P, K_AT));
end;

{ Names written in a body: the root of every assignment target (Self.X counts as X) and every
  name that may be written without one (IsPossibleWrite). }
procedure TSmellRun.WrittenNames(const ABody: TTSNode; AOut: TDictionary<string, Boolean>);
var
  LNodes: TList<TTSNode>;
begin
  LNodes:= TList<TTSNode>.Create;
  try
    Collect(ABody, N_ASSIGN, LNodes);
    for var LAssign: TTSNode in LNodes do
    begin
      var LTarget: TTSNode:= LAssign.ChildByField(F_LHS);
      while (not LTarget.IsNull) and (LTarget.NodeType = N_DOT) do
      begin
        var LLeft: TTSNode:= LTarget.ChildByField(F_LHS);
        LTarget:= if (not LLeft.IsNull) and (LLeft.NodeType = N_IDENT) and (Low(LLeft) = NAME_SELF) then
          LTarget.ChildByField(F_RHS) else LLeft;
      end;
      if (not LTarget.IsNull) and (LTarget.NodeType = N_IDENT) then AOut.AddOrSetValue(Low(LTarget), True);
    end;
    LNodes.Clear;
    Collect(ABody, N_IDENT, LNodes);
    for var LIdent: TTSNode in LNodes do
      if IsPossibleWrite(LIdent) then AOut.AddOrSetValue(Low(LIdent), True);
  finally
    LNodes.Free;
  end;
end;

{ AText with every <...> generic argument list cut out: `touter.tfoo<t>.bar` -> `touter.tfoo.bar`. }
function WithoutGenericArgs(const AText: string): string;
begin
  var LDepth: Integer:= 0;
  var LPlain: TStringBuilder:= TStringBuilder.Create;
  try
    for var C: Char in AText do
      if C = '<' then Inc(LDepth)
      else if C = '>' then Dec(LDepth)
      else if LDepth = 0 then LPlain.Append(C);
    Result:= LPlain.ToString;
  finally
    LPlain.Free;
  end;
end;

{ The class of a method implementation `TFoo.Bar` / `TOuter.TFoo<T>.Bar` (lower case, generic
  arguments cut), '' for a plain routine. AMethod gets the method name. }
function TSmellRun.MethodClass(const ARoutine: TTSNode; out AMethod: string): string;
begin
  Result:= '';
  AMethod:= '';
  var LName: TTSNode:= ARoutine.ChildByField(F_HEADER).ChildByField(F_NAME);
  if LName.IsNull then Exit;
  AMethod:= Trim(CmpText(FSrc, LName));
  if LName.NodeType <> N_GENERIC_DOT then Exit;
  var LParts: TArray<string>:= WithoutGenericArgs(Low(LName)).Split(['.']);
  if Length(LParts) < 2 then Exit;
  Result:= LParts[High(LParts) - 1];
  AMethod:= Trim(CmpText(FSrc, LName.ChildByField(F_RHS)));
end;

{ ---- replace-temp-with-query ---- }

{ The temp a top-level statement assigns (`T := ...` or `var T := ...`); a null node otherwise. }
class function TSmellRun.TempOf(const AAssign: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  if AAssign.NodeType <> N_ASSIGN then Exit;
  var LTarget: TTSNode:= AAssign.ChildByField(F_LHS);
  if LTarget.NodeType = N_INLINE_VAR then
    for var K: Integer:= 0 to LTarget.NamedChildCount - 1 do
      if LTarget.NamedChild(K).NodeType = N_IDENT then Exit(LTarget.NamedChild(K));
  if LTarget.NodeType = N_IDENT then Result:= LTarget;
end;

{ How often the temp ATarget assigns is read elsewhere in the body; -1 when it is written again,
  passed as a call argument, taken the address of or used as a loop variable. }
function TSmellRun.TempReads(const ATarget: TTSNode; AIdents: TList<TTSNode>): Integer;
begin
  Result:= 0;
  var LTemp: string:= Low(ATarget);
  for var LIdent: TTSNode in AIdents do
  begin
    if IsMemberName(LIdent) or (Low(LIdent) <> LTemp) or SameNode(LIdent, ATarget) then Continue;
    var P: TTSNode:= LIdent.Parent;
    if (P.NodeType = N_INLINE_VAR) or (P.NodeType = N_INLINE_VAR_NOINIT) or
      ((P.NodeType = N_ASSIGN) and SameNode(P.ChildByField(F_LHS), LIdent)) or IsPossibleWrite(LIdent) then Exit(-1);
    Inc(Result);
  end;
end;

{ True when ARhs reads at least one name and every name it reads is neither a local, a parameter,
  Result nor written anywhere in the routine (AWritten). }
function TSmellRun.ReadsOnlyStable(const ARhs: TTSNode; ALocals, AParams, AWritten: TDictionary<string, Boolean>): Boolean;
var
  LNames: TList<string>;
begin
  LNames:= TList<string>.Create;
  try
    ReadNames(ARhs, LNames);
    Result:= LNames.Count > 0;
    for var LName: string in LNames do
      if ALocals.ContainsKey(LName) or AParams.ContainsKey(LName) or (LName = NAME_RESULT) or
        AWritten.ContainsKey(LName) then Exit(False);
  finally
    LNames.Free;
  end;
end;

procedure TSmellRun.CheckTemps(const ARoutine: TTSNode);
var
  LLocals, LParams, LWritten: TDictionary<string, Boolean>;
  LIdents: TList<TTSNode>;
  LMethod: string;
begin
  if MethodClass(ARoutine, LMethod) = '' then Exit;
  var LBody: TTSNode:= ARoutine.ChildByField(F_BODY);
  if LBody.IsNull or (LBody.NodeType <> N_BLOCK) or Contains(LBody, K_WITH) then Exit;
  LLocals:= TDictionary<string, Boolean>.Create;
  LParams:= TDictionary<string, Boolean>.Create;
  LWritten:= TDictionary<string, Boolean>.Create;
  LIdents:= TList<TTSNode>.Create;
  try
    LocalNames(ARoutine, LLocals);
    if LLocals.Count = 0 then Exit;
    ParamNames(ARoutine.ChildByField(F_HEADER), LParams);
    WrittenNames(LBody, LWritten);
    Collect(LBody, N_IDENT, LIdents);
    { the candidates: top-level (unconditional) assignments of a local }
    for var I: Integer:= 0 to LBody.NamedChildCount - 1 do
    begin
      var LAssign: TTSNode:= LBody.NamedChild(I);
      var LTarget: TTSNode:= TempOf(LAssign);
      if LTarget.IsNull or not LLocals.ContainsKey(Low(LTarget)) then Continue;
      var LRhs: TTSNode:= LAssign.ChildByField(F_RHS);
      if LRhs.IsNull or not Contains(LRhs, N_BINARY) or Contains(LRhs, N_CALL) then Continue;
      var LReads: Integer:= TempReads(LTarget, LIdents);
      if (LReads <= 0) or not ReadsOnlyStable(LRhs, LLocals, LParams, LWritten) then Continue;
      Emit(RULE_REPLACE_TEMP_WITH_QUERY, Format('Local "%s" holds "%s" (no local, parameter or call in it), ' +
        'is assigned once and read %d time(s) in %s: replace the temp with a query -- a parameterless method ' +
        'of the class returning the expression', [Trim(CmpText(FSrc, LTarget)), Shown(LRhs), LReads, LMethod]),
        LAssign, LAssign);
    end;
  finally
    LIdents.Free;
    LWritten.Free;
    LParams.Free;
    LLocals.Free;
  end;
end;

{ ---- primitive-obsession ---- }

{ True when the routine carries the name of an RTL routine whose primitive signature is fixed (DoEncodeDate(Y, M, D)). }
function TSmellRun.IsRtlMirror(const AHeader: TTSNode): Boolean;
begin
  var LName: string:= Low(AHeader.ChildByField(F_NAME));
  Result:= MatchText(Copy(LName, LastDelimiter('.', LName) + 1, MaxInt), RTL_SIGNATURES);
end;

{ True when the routine is a plain builder: every statement of its body assigns Result or a member of Result (
  Result:= TFoo.Create(...) forwarding to a constructor, or filling a record). Its parameter list mirrors the thing built. }
function TSmellRun.IsResultBuilder(const AHeader: TTSNode): Boolean;
begin
  Result:= False;
  if AHeader.Parent.NodeType <> N_ROUTINE then Exit;
  var LBody: TTSNode:= AHeader.Parent.ChildByField(F_BODY);
  if LBody.IsNull then Exit;
  var LText: string:= Low(LBody);
  if LText.StartsWith('begin') then Delete(LText, 1, Length('begin'));
  LText:= Trim(LText);
  if LText.EndsWith('end') then SetLength(LText, Length(LText) - Length('end'));
  var LParts: TArray<string>:= LText.Split([';']);
  var LCount: Integer:= 0;
  for var LPart: string in LParts do
  begin
    var LStmt: string:= Trim(LPart);
    if LStmt = '' then Continue;
    if not (LStmt.StartsWith('result') and LStmt.Contains(':=')) then Exit;
    Inc(LCount);
  end;
  Result:= LCount > 0;
end;

procedure TSmellRun.CheckSignature(const AHeader: TTSNode);
var
  LNames: TObjectDictionary<string, TList<string>>;
  LList: TList<string>;
begin
  var LArgs: TTSNode:= AHeader.ChildByField(F_ARGS);
  if LArgs.IsNull or Contains(AHeader, K_OVERRIDE) or IsRtlMirror(AHeader) or IsResultBuilder(AHeader) then Exit;
  LNames:= TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  try
    var LTotal: Integer:= 0;
    for var I: Integer:= 0 to LArgs.NamedChildCount - 1 do
    begin
      var LArg: TTSNode:= LArgs.NamedChild(I);
      if LArg.NodeType <> N_PARAM then Continue;
      var LType: string:= Low(LArg.ChildByField(F_TYPE));
      if not MatchText(LType, PRIMITIVE_TYPES) then Exit;  { an untyped or non-primitive parameter }
      if not LNames.TryGetValue(LType, LList) then
      begin
        LList:= TList<string>.Create;
        LNames.Add(LType, LList);
      end;
      for var J: Integer:= 0 to LArg.NamedChildCount - 1 do
        if LArg.NamedChild(J).NodeType = N_IDENT then
        begin
          Inc(LTotal);
          LList.Add(Trim(CmpText(FSrc, LArg.NamedChild(J))));
        end;
    end;
    if LTotal < PRIMITIVE_MIN_PARAMS then Exit;
    var LBest: string:= '';
    for var LPair: TPair<string, TList<string>> in LNames do
      if (LBest = '') or (LPair.Value.Count > LNames[LBest].Count) or
        ((LPair.Value.Count = LNames[LBest].Count) and (LPair.Key < LBest)) then LBest:= LPair.Key;
    if LNames[LBest].Count < PRIMITIVE_MIN_SAME then Exit;
    var LName: TTSNode:= AHeader.ChildByField(F_NAME);
    Emit(RULE_PRIMITIVE_OBSESSION, Format('%s takes %d parameters, all primitive; %d are %s (%s): the concept ' +
      'they carry wants its own type -- a record or a small class passed as one parameter',
      [Trim(CmpText(FSrc, LName)), LTotal, LNames[LBest].Count, LBest, string.Join(', ', LNames[LBest].ToArray)]),
      if LName.IsNull then AHeader else LName, LArgs);
  finally
    LNames.Free;
  end;
end;

procedure TSmellRun.CheckSignatures;
var
  LHeaders: TList<TTSNode>;
  LDeclared: TDictionary<string, Boolean>;
  LMethod: string;
begin
  LHeaders:= TList<TTSNode>.Create;
  LDeclared:= TDictionary<string, Boolean>.Create;
  try
    Collect(FRoot, N_HEADER, LHeaders);
    { pass 1: declarations (in a type, the interface section, a forward); remember standalone names }
    for var LHeader: TTSNode in LHeaders do
    begin
      if LHeader.Parent.NodeType = N_ROUTINE then Continue;
      CheckSignature(LHeader);
      if LHeader.ChildByField(F_NAME).NodeType = N_IDENT then
        LDeclared.AddOrSetValue(Low(LHeader.ChildByField(F_NAME)), True);
    end;
    { pass 2: a plain routine with no declaration elsewhere decides its own signature }
    for var LHeader: TTSNode in LHeaders do
      if (LHeader.Parent.NodeType = N_ROUTINE) and (MethodClass(LHeader.Parent, LMethod) = '') and
        (LHeader.ChildByField(F_NAME).NodeType = N_IDENT) and not LDeclared.ContainsKey(Low(LHeader.ChildByField(F_NAME))) then
        CheckSignature(LHeader);
  finally
    LDeclared.Free;
    LHeaders.Free;
  end;
end;

{ ---- derived-variable ---- }

{ The fields AClass declares itself (a nested class keeps its own), by lower-case name. }
procedure TSmellRun.ClassFields(const AClass: TTSNode; AFields: TDictionary<string, TTSNode>);
var
  LFieldNodes: TList<TTSNode>;
begin
  LFieldNodes:= TList<TTSNode>.Create;
  try
    Collect(AClass, N_FIELD, LFieldNodes);
    for var LField: TTSNode in LFieldNodes do
    begin
      var P: TTSNode:= LField.Parent;
      while (not P.IsNull) and (P.NodeType <> N_CLASS) do P:= P.Parent;
      if not SameNode(P, AClass) then Continue;
      for var J: Integer:= 0 to LField.NamedChildCount - 1 do
        if LField.NamedChild(J).NodeType = N_IDENT then
          AFields.AddOrSetValue(Low(LField.NamedChild(J)), LField.NamedChild(J));
    end;
  finally
    LFieldNodes.Free;
  end;
end;

{ True for the zero value a constructor or destructor may assign: a literal, nil, True, False. }
class function TSmellRun.IsLiteral(const N: TTSNode): Boolean;
begin
  Result:= N.NodeType.StartsWith('literal') or MatchStr(N.NodeType, ['kNil', 'kTrue', 'kFalse']);
end;

{ Adds every field assignment of one method to ASites; a field passed as a call argument, taken
  the address of, or assigned from a local / parameter / Result goes to ABlocked. }
procedure TSmellRun.CollectSites(const ARoutine: TTSNode; const AMethod: string; AFields: TDictionary<string, TTSNode>;
  ASites: TObjectDictionary<string, TList<TFieldSite>>; ABlocked: TDictionary<string, Boolean>);
var
  LNodes: TList<TTSNode>;
  LLocals: TDictionary<string, Boolean>;
  LNames: TList<string>;
  LList: TList<TFieldSite>;
begin
  var LBody: TTSNode:= ARoutine.ChildByField(F_BODY);
  var LHeader: TTSNode:= ARoutine.ChildByField(F_HEADER);
  var LLifecycle: Boolean:= Contains(LHeader, K_CONSTRUCTOR) or Contains(LHeader, K_DESTRUCTOR);
  LNodes:= TList<TTSNode>.Create;
  LLocals:= TDictionary<string, Boolean>.Create;
  LNames:= TList<string>.Create;
  try
    LocalNames(ARoutine, LLocals);
    ParamNames(LHeader, LLocals);
    Collect(LBody, N_IDENT, LNodes);
    for var LIdent: TTSNode in LNodes do
      if IsPossibleWrite(LIdent) then ABlocked.AddOrSetValue(Low(LIdent), True);
    LNodes.Clear;
    Collect(LBody, N_ASSIGN, LNodes);
    for var LAssign: TTSNode in LNodes do
    begin
      var LTarget: TTSNode:= LAssign.ChildByField(F_LHS);
      if (LTarget.NodeType = N_DOT) and (Low(LTarget.ChildByField(F_LHS)) = NAME_SELF) then
        LTarget:= LTarget.ChildByField(F_RHS);
      var LField: string:= Low(LTarget);
      if (LTarget.NodeType <> N_IDENT) or not AFields.ContainsKey(LField) or LLocals.ContainsKey(LField) then Continue;
      var LSite: TFieldSite;
      LSite.Rhs:= LAssign.ChildByField(F_RHS);
      LSite.Method:= AMethod;
      if LSite.Rhs.IsNull or (LLifecycle and IsLiteral(LSite.Rhs)) then Continue;
      LNames.Clear;
      ReadNames(LSite.Rhs, LNames);
      for var LName: string in LNames do
        if LLocals.ContainsKey(LName) or (LName = NAME_RESULT) then ABlocked.AddOrSetValue(LField, True);
      if not ASites.TryGetValue(LField, LList) then
      begin
        LList:= TList<TFieldSite>.Create;
        ASites.Add(LField, LList);
      end;
      LList.Add(LSite);
    end;
  finally
    LNames.Free;
    LLocals.Free;
    LNodes.Free;
  end;
end;

{ Reports AField when all its sites assign one expression that reads another field and not AField. }
procedure TSmellRun.ReportDerived(const AField: string; ASites: TList<TFieldSite>; AFields: TDictionary<string, TTSNode>);
var
  LNames, LMethods: TList<string>;
begin
  if ASites.Count < DERIVED_MIN_SITES then Exit;
  { FPFIX25-10: a bare identifier on the right is a COPY (a drag start, a saved value, a state flag), not a computation }
  if ASites[0].Rhs.NodeType = N_IDENT then Exit;
  var LExpr: string:= Low(ASites[0].Rhs);
  for var LSite: TFieldSite in ASites do
    if Low(LSite.Rhs) <> LExpr then Exit;
  LNames:= TList<string>.Create;
  LMethods:= TList<string>.Create;
  try
    ReadNames(ASites[0].Rhs, LNames);
    if LNames.Contains(AField) then Exit;
    var LOthers: Integer:= 0;
    for var LName: string in LNames do
      if AFields.ContainsKey(LName) then Inc(LOthers);
    if LOthers = 0 then Exit;
    for var LSite: TFieldSite in ASites do
      if not LMethods.Contains(LSite.Method) then LMethods.Add(LSite.Method);
    var LNode: TTSNode:= AFields[AField];
    Emit(RULE_DERIVED_VARIABLE, Format('Field "%s" is always recomputed as "%s" from other fields (%d sites: %s): ' +
      'replace the derived variable with a query -- a function or a read-only property computing it on demand',
      [Trim(CmpText(FSrc, LNode)), Shown(ASites[0].Rhs), ASites.Count, string.Join(', ', LMethods.ToArray)]),
      LNode, LNode);
  finally
    LMethods.Free;
    LNames.Free;
  end;
end;

procedure TSmellRun.CheckClass(const AClass: TTSNode; const AName: string; ARoutines: TList<TTSNode>);
var
  LFields: TDictionary<string, TTSNode>;
  LSites: TObjectDictionary<string, TList<TFieldSite>>;
  LBlocked: TDictionary<string, Boolean>;
  LMethods: TList<TTSNode>;
  LMethod: string;
begin
  LFields:= TDictionary<string, TTSNode>.Create;
  LSites:= TObjectDictionary<string, TList<TFieldSite>>.Create([doOwnsValues]);
  LBlocked:= TDictionary<string, Boolean>.Create;
  LMethods:= TList<TTSNode>.Create;
  try
    ClassFields(AClass, LFields);
    if LFields.Count < 2 then Exit;
    for var LRoutine: TTSNode in ARoutines do
      if MethodClass(LRoutine, LMethod) = AName then
      begin
        if Contains(LRoutine.ChildByField(F_BODY), K_WITH) then Exit;
        LMethods.Add(LRoutine);
      end;
    for var LRoutine: TTSNode in LMethods do
    begin
      MethodClass(LRoutine, LMethod);
      CollectSites(LRoutine, LMethod, LFields, LSites, LBlocked);
    end;
    for var LPair: TPair<string, TList<TFieldSite>> in LSites do
      if not LBlocked.ContainsKey(LPair.Key) then ReportDerived(LPair.Key, LPair.Value, LFields);
  finally
    LMethods.Free;
    LBlocked.Free;
    LSites.Free;
    LFields.Free;
  end;
end;

procedure TSmellRun.CheckDerived;
var
  LClasses, LRoutines: TList<TTSNode>;
begin
  LClasses:= TList<TTSNode>.Create;
  LRoutines:= TList<TTSNode>.Create;
  try
    Collect(FRoot, N_CLASS, LClasses);
    Collect(FRoot, N_ROUTINE, LRoutines);
    for var LClass: TTSNode in LClasses do
    begin
      var P: TTSNode:= LClass.Parent;
      while (not P.IsNull) and (P.NodeType <> N_TYPE_DECL) and (P.NodeType <> N_CLASS) do P:= P.Parent;
      if P.IsNull or (P.NodeType <> N_TYPE_DECL) then Continue;
      var LName: string:= WithoutGenericArgs(Low(P.ChildByField(F_NAME)));
      if LName <> '' then CheckClass(LClass, LName, LRoutines);
    end;
  finally
    LRoutines.Free;
    LClasses.Free;
  end;
end;

function TSmellRun.Run(const AWants: TSmellWants): TArray<TLintFinding>;
var
  LRoutines: TList<TTSNode>;
begin
  if AWants.TempWithQuery then
  begin
    LRoutines:= TList<TTSNode>.Create;
    try
      Collect(FRoot, N_ROUTINE, LRoutines);
      for var LRoutine: TTSNode in LRoutines do
        CheckTemps(LRoutine);
    finally
      LRoutines.Free;
    end;
  end;
  if AWants.PrimitiveObsession then CheckSignatures;
  if AWants.DerivedVariable then CheckDerived;
  Result:= FOut.ToArray;
end;

class function TSmellChecks.Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode;
  const AWants: TSmellWants): TArray<TLintFinding>;
begin
  Result:= nil;
  if ARoot.IsNull then Exit;
  var LRun: TSmellRun:= TSmellRun.Create(AFile, ASrc, ARoot);
  try
    Result:= LRun.Run(AWants);
  finally
    LRun.Free;
  end;
end;

end.
