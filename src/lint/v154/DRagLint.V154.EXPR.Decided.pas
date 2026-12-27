unit DRagLint.V154.EXPR.Decided;

{ contradictory-condition, 2.7 RULEFIX27 -- the part that looks beyond one `and` chain.

  WHY THE RULE WAS SILENT ON THE TEXTBOOK CASES: CheckLogicalChains handed it `and` chains only, so `(X <> 1) or (X <> 2)`
  never reached it; it judged one expression at a time, so nothing an outer `if` had already settled was known; and a bound
  needed a number literal, so an enumeration, a Boolean or a text never became one.

  Two checks:
    chains   two operands of an `or` that cover everything (always True); two operands of an `and` over enumeration values,
             Booleans or texts that exclude each other (numbers: CheckContradictions in the Support unit)
    decided  an if / while test whose result an outer or earlier condition fixed: the walk of Analysis.StructWalk carries the
             comparisons known to hold, drops those a statement may have changed, and compares each new test with them.
  Only a comparison of one name with one constant value counts, and only = and <> for values without an order here. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

/// <summary>contradictory-condition: always-true `or` chains, value contradictions, tests decided earlier.</summary>
/// <param name="ACtx">The file; the rule is checked with Wants.</param>
/// <returns>Findings in document order; nil when none or the file does not parse.</returns>
/// <remarks>
/// A test decided earlier is reported only for a name whose value cannot have changed in between: a local or value
/// parameter not written, passed on or taken by address since; a field or variable of this unit with no call and no
/// property access since. A property, a function without brackets and a name inside a with are never tracked. A last
/// `else if` that is always True and has no else of its own only spells out the remaining case: no finding.
/// The numbers of an and chain are CheckLogicalChains'; TV154EXPRRules.CheckFile drops a second finding at one place.
/// </remarks>
function CheckDecidedConditions(const ACtx: TV151FileCtx): TArray<TLintFinding>;

implementation

uses
  DRagLint.Lint.InReach,
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Interfaces
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Diagnostics.FlowChecks
  , DRagLint.Analysis.Flow.Lattices
  , DRagLint.Analysis.StructWalk
  , DRagLint.Analysis.UnitNames
  , DRagLint.V154.EXPR.Support  // dl:unit DRagLint.V154.EXPR.Support accepted -- the lane's Support unit holds the rule ids
  ;

const
  { calls that cannot change a field, a unit variable or an argument }
  QUIET_CALLS: array[0..20] of string = ('Length', 'Ord', 'Chr', 'High', 'Low', 'Assigned', 'Succ', 'Pred', 'Abs', 'Round', 'Trunc',
    'IntToStr', 'Copy', 'Pos', 'Trim', 'SameText', 'UpperCase', 'LowerCase', 'SizeOf', 'Writeln', 'Odd');
  KEY_TRUE = 'true';
  KEY_FALSE = 'false';

type
  TSymbolKinds = set of TSymbolKind;

  TValueKind = (vkNumber, vkText, vkEnum, vkBool);

  { Path Op value, e.g. X kGt 5. Text and enumeration values: Key; Boolean: Op is always kEq }
  TFact = record
    Path : string;    { lower case, no blanks }
    Op   : string;
    Kind : TValueKind;
    Num  : Double;
    Key  : string;
    Text : string;    { the condition it comes from, as written }
    Whole: string;    { the whole condition of that if }
    Line : Integer;
    Held : Boolean;   { the condition was True there }
    Local: Boolean;   { only this routine can write it }
  end;

  TFacts = TArray<TFact>;

  { what the source says about names; shared by both checks }
  TReader = class
  strict private
    FStore : ISymbolStore;
    FLib   : ISymbolStore;
    FFileId: Int64;
    function Meant(const AStore: ISymbolStore; const AName: string): TArray<TSymbol>;
    function StoreSays(const AStore: ISymbolStore; const AName: string; AKinds: TSymbolKinds; out ASeen: Boolean): Boolean;
    function IsEnumName(const ANode: TTSNode; ALocals: TNameTypes; out AName: string): Boolean;
  public
    Names   : TUnitNames;
    SharedOf: Int64;          { start of the outermost routine Shared belongs to; -1 = none yet }
    Shared  : TArray<string>; { the names written anywhere in it }
    procedure KeepShared(AStart: Cardinal; ANames: TNameTypes);
    constructor Create(const ACtx: TV151FileCtx; ANames: TUnitNames);
    function PathOf(const ANode: TTSNode; out APath: string): Boolean;
    function ReadValue(const ANode: TTSNode; ALocals: TNameTypes; var AFact: TFact): Boolean;
    function ReadAtom(const ANode: TTSNode; ALocals: TNameTypes; out AFact: TFact): Boolean;
    function MayBeCall(const APath: string; ALocals: TNameTypes): Boolean;
  end;

  TDecidedWalk = class(TStructWalk<TFacts>)  // dl:ok instability@11df, high-response@11df -- REVIEWED 2026-12-24 RULEFIX27: a private walk of this unit; its base does the tree reading
  strict private
    FPath   : string;
    FReader : TReader;
    FMode   : TParamModeLookup;
    FFound  : TList<TLintFinding>;
    FLocals : TNameTypes;
    FShared : TNameTypes;   { locals a nested routine or an anonymous method writes, or whose address is taken }
    function Trackable(var AFact: TFact; AAt: Cardinal): Boolean;
    procedure Decide(const ANode, AWhole: TTSNode; AElseIf, AHasElse: Boolean; const AState: TFacts);
    procedure Learn(const ANode, AWhole: TTSNode; ATruth: Boolean; var AState: TFacts);
    procedure DropRoot(const AName: string; var AState: TFacts);
    procedure DropShared(var AState: TFacts);
    procedure DropArgs(const ACall: TTSNode; const ACallee: string; var AState: TFacts);
    procedure NoteShared(const ANode: TTSNode; AInner: Boolean);
  strict protected
    procedure Leaf(const ANode: TTSNode; var AState: TFacts); override;
    procedure Condition(const ACond: TTSNode; AElseIf, AHasElse: Boolean; var AState: TFacts); override;
    procedure Assume(const ACond: TTSNode; ATruth: Boolean; var AState: TFacts); override;
    procedure AssumeLabel(const ASelector, ALabels: TTSNode; var AState: TFacts); override;
    function Join(const A, B: TFacts): TFacts; override;
    procedure ForgetWrites(const ANode: TTSNode; var AState: TFacts); override;
    procedure Reset(var AState: TFacts); override;
    procedure EnterWith(const ANode: TTSNode; var AState: TFacts); override;
    procedure LeaveWith(const ANode: TTSNode; const ABefore: TFacts; var AState: TFacts); override;
  public
    constructor Create(const APath: string; const ASrc: TBytes; AReader: TReader; const AMode: TParamModeLookup;
      AFound: TList<TLintFinding>; const ARoutine: TTSNode);
    destructor Destroy; override;
  end;

{ ---- facts ---- }

function Negated(const AFact: TFact): TFact;
const
  OPS   : array[0..5] of string = ('kEq', 'kNeq', 'kLt', 'kGte', 'kGt', 'kLte');
  TURNED: array[0..5] of string = ('kNeq', 'kEq', 'kGte', 'kLt', 'kLte', 'kGt');
begin
  Result:= AFact;
  Result.Held:= not AFact.Held;
  if AFact.Kind = vkBool then Result.Key:= if AFact.Key = KEY_TRUE then KEY_FALSE else KEY_TRUE
  else Result.Op:= TURNED[IndexStr(AFact.Op, OPS)];
end;

{ the number A satisfies `? AOp ABound` }
function Satisfies(A: Double; const AOp: string; ABound: Double): Boolean;
begin
  case IndexStr(AOp, ['kLt', 'kLte', 'kGt', 'kGte', 'kNeq']) of
    0: Result:= A < ABound;
    1: Result:= A <= ABound;
    2: Result:= A > ABound;
    3: Result:= A >= ABound;  // dl:ok case-magic-numbers@e0eb -- REVIEWED 2026-12-24 RULEFIX27: index into the list in the case head
    4: Result:= (A < ABound) or (A > ABound);  // dl:ok case-magic-numbers@9ff3 -- REVIEWED 2026-12-24 RULEFIX27: index into the list in the case head
  else
    Result:= not ((A < ABound) or (A > ABound));
  end;
end;

{ A and B are about one path and cannot both hold }
function AreExclusive(const A, B: TFact): Boolean;
var
  Lower: TFact;
  Upper: TFact;
begin
  Result:= False;
  if (A.Path <> B.Path) or (A.Kind <> B.Kind) then Exit;
  if A.Kind <> vkNumber then
    Exit((if A.Op = B.Op then (A.Op = 'kEq') and (A.Key <> B.Key) else A.Key = B.Key));  // dl:ok string-equality-comparison@b3a3 -- REVIEWED 2026-12-24 RULEFIX27: node kinds; a text value differs by case
  if A.Op = 'kEq' then Exit(not Satisfies(A.Num, B.Op, B.Num));
  if B.Op = 'kEq' then Exit(not Satisfies(B.Num, A.Op, A.Num));
  if MatchStr(A.Op, ['kGt', 'kGte']) and MatchStr(B.Op, ['kLt', 'kLte']) then
  begin
    Lower:= A;
    Upper:= B;
  end
  else if MatchStr(B.Op, ['kGt', 'kGte']) and MatchStr(A.Op, ['kLt', 'kLte']) then
  begin
    Lower:= B;
    Upper:= A;
  end
  else Exit;
  Result:= if (Lower.Op = 'kGte') and (Upper.Op = 'kLte') then Lower.Num > Upper.Num else Lower.Num >= Upper.Num;
end;

function RootOf(const APath: string): string;
begin
  Result:= if APath.Contains('.') then APath.Substring(0, APath.IndexOf('.')) else APath;
end;

function LeafOf(const APath: string): string;
begin
  Result:= APath.Substring(APath.LastIndexOf('.') + 1);
end;

{ ---- TReader ---- }

procedure TReader.KeepShared(AStart: Cardinal; ANames: TNameTypes);
begin
  SharedOf:= AStart;
  Shared  := ANames.Keys.ToArray;
end;

constructor TReader.Create(const ACtx: TV151FileCtx; ANames: TUnitNames);
begin
  inherited Create;
  SharedOf:= -1;
  FStore := ACtx.Store;
  FLib   := ACtx.LibStore;
  FFileId:= ACtx.FileId;
  Names  := ANames;
end;

{ identifier or dotted identifiers }
function TReader.PathOf(const ANode: TTSNode; out APath: string): Boolean;
var
  N: TTSNode;
  Left: string;
begin
  Result:= False;
  APath:= '';
  N:= InsideParens(ANode);
  if N.IsNull then Exit;
  if N.NodeType = 'identifier' then
  begin
    APath:= LowerCase(Names.TextOf(N));
    Exit(APath <> '');
  end;
  if N.NodeType <> 'exprDot' then Exit;
  var R: TTSNode:= N.ChildByField('rhs');
  if R.IsNull or (R.NodeType <> 'identifier') or not PathOf(N.ChildByField('lhs'), Left) then Exit;
  APath:= Left + '.' + LowerCase(Names.TextOf(R));
  if APath.StartsWith('self.') then APath:= APath.Substring(5);  // dl:ok magic-literal@b6be -- REVIEWED 2026-12-24 RULEFIX27: the length of 'self.' beside the literal
  Result:= True;
end;

{ The symbols of the project that a name of this file can mean, or every symbol of the library }
function TReader.Meant(const AStore: ISymbolStore; const AName: string): TArray<TSymbol>;
begin
  if not Assigned(AStore) then Exit(nil);
  Result:= AStore.FindSymbolsByExactName(AName);
  if AStore = FStore then Result:= BareInReach(AStore, FFileId, Result);
end;

{ AStore declares AName with one of AKinds and with no other kind; ASeen: it declares the name at all }
function TReader.StoreSays(const AStore: ISymbolStore; const AName: string; AKinds: TSymbolKinds; out ASeen: Boolean): Boolean;
begin
  Result:= False;
  ASeen := False;
  for var Sy: TSymbol in Meant(AStore, AName) do
  begin
    ASeen:= True;
    if Sy.Kind not in AKinds then Exit(False);
    Result:= True;
  end;
end;

function TReader.IsEnumName(const ANode: TTSNode; ALocals: TNameTypes; out AName: string): Boolean;
var
  Path    : string;
  Distinct: Boolean;
  Seen    : Boolean;
begin
  Result:= False;
  if not PathOf(ANode, Path) then Exit;
  AName:= LeafOf(Path);
  if ALocals.ContainsKey(AName) then Exit;
  if Names.IsEnumValue(AName, Distinct) then Exit(Distinct);
  if Names.UnitVars.ContainsKey(AName) or Names.RunsCode(AName) then Exit;
  Result:= StoreSays(FStore, AName, [skEnumValue], Seen);
  if not Seen then Result:= StoreSays(FLib, AName, [skEnumValue], Seen);
end;

function TReader.ReadValue(const ANode: TTSNode; ALocals: TNameTypes; var AFact: TFact): Boolean;
var
  N: TTSNode;
begin
  Result:= True;
  N:= InsideParens(ANode);
  if N.IsNull then Exit(False);
  if LiteralValue(N, Names.Source, AFact.Num) then AFact.Kind:= vkNumber
  else if N.NodeType = 'literalString' then
  begin
    AFact.Kind:= vkText;
    AFact.Key := Names.TextOf(N);
    { only a plain quoted text, not the empty one: '#13' or 'a'#10 has other spellings }
    Result:= (Length(AFact.Key) > 2) and AFact.Key.StartsWith('''') and not AFact.Key.Contains('#') and not AFact.Key.Contains('^');
  end
  else if (N.NodeType = 'kTrue') or (N.NodeType = 'kFalse') then
  begin
    AFact.Kind:= vkBool;
    AFact.Key := if N.NodeType = 'kTrue' then KEY_TRUE else KEY_FALSE;
  end
  else if IsEnumName(N, ALocals, AFact.Key) then AFact.Kind:= vkEnum
  else Result:= False;
end;

{ `Path op value`, `value op Path`, `Path` and `not Path` }
function TReader.ReadAtom(const ANode: TTSNode; ALocals: TNameTypes; out AFact: TFact): Boolean;  // dl:ok too-many-exit-points@2888 -- REVIEWED 2026-12-24 RULEFIX27: guard clauses, one per form that is no test
var
  N: TTSNode;
  L: TTSNode;
  R: TTSNode;
begin
  Result:= False;
  AFact:= Default(TFact);
  N:= InsideParens(ANode);
  if N.IsNull then Exit;
  AFact.Text:= Names.TextOf(N);
  AFact.Line:= Integer(N.StartPoint.Row) + 1;
  AFact.Held:= True;
  if (N.NodeType = 'exprUnary') and (N.ChildByField('operator').NodeType = 'kNot') then
  begin
    { only `not Flag`: the walk handles the rest of a not }
    if not PathOf(N.ChildByField('operand'), AFact.Path) then Exit;
    AFact.Op  := 'kEq';  // dl:ok used-as-enum@0070 -- REVIEWED 2026-12-24 RULEFIX27: a node type of the grammar
    AFact.Kind:= vkBool;
    AFact.Key := KEY_FALSE;
    Exit(True);
  end;
  if PathOf(N, AFact.Path) then
  begin
    AFact.Op  := 'kEq';
    AFact.Kind:= vkBool;
    AFact.Key := KEY_TRUE;
    Exit(True);
  end;
  if N.NodeType <> 'exprBinary' then Exit;
  AFact.Op:= N.ChildByField('operator').NodeType;
  if not MatchStr(AFact.Op, ['kEq', 'kNeq', 'kLt', 'kLte', 'kGt', 'kGte']) then Exit;
  L:= N.ChildByField('lhs');
  R:= N.ChildByField('rhs');
  if not (ReadValue(R, ALocals, AFact) and PathOf(L, AFact.Path)) then
  begin
    if not (ReadValue(L, ALocals, AFact) and PathOf(R, AFact.Path)) then Exit;
    AFact.Op:= Flip(AFact.Op);
  end;
  if AFact.Kind = vkNumber then Exit(True);
  if not MatchStr(AFact.Op, ['kEq', 'kNeq']) then Exit;
  if (AFact.Kind = vkBool) and (AFact.Op = 'kNeq') then
  begin
    AFact.Op := 'kEq';
    AFact.Key:= if AFact.Key = KEY_TRUE then KEY_FALSE else KEY_TRUE;
  end;
  Result:= True;
end;

{ Two reads of APath may give two values: its last name is a routine or a property here, or a routine in the index. }
function TReader.MayBeCall(const APath: string; ALocals: TNameTypes): Boolean;
var
  Name: string;
begin
  Name:= LeafOf(APath);
  if (Name = APath) and ALocals.ContainsKey(Name) then Exit(False);  // dl:ok string-equality-comparison@8778 -- REVIEWED 2026-12-24 RULEFIX27: both sides are lower case
  if Names.RunsCode(Name) then Exit(True);
  if Names.IsPlainField(Name) or Names.UnitVars.ContainsKey(Name) then Exit(False);
  Result:= False;
  for var St: ISymbolStore in [FStore, FLib] do
  begin
    var Named: TArray<TSymbol>:= Meant(St, Name);
    if (Name <> APath) and (St = FStore) then Named:= InReach(St, FFileId, St.FindSymbolsByExactName(Name)); { any receiver }
    for var Sy: TSymbol in Named do
      if Sy.Kind in [skFunction, skMethod] then Exit(True);
  end;
end;

{ ---- TDecidedWalk ---- }

constructor TDecidedWalk.Create(const APath: string; const ASrc: TBytes; AReader: TReader; const AMode: TParamModeLookup;
  AFound: TList<TLintFinding>; const ARoutine: TTSNode);
begin
  inherited Create;
  FPath  := APath;
  FSrc   := ASrc;
  FReader:= AReader;
  FMode  := AMode;
  FFound := AFound;
  FLocals:= TNameTypes.Create;
  FShared:= TNameTypes.Create;
  AReader.Names.AddLocals(ARoutine, FLocals);
  { an inner routine sees the names of the outer ones, which any other inner routine may write: all writes in the outermost
    one count, and those in the routines between are among them }
  var Outermost: TTSNode:= ARoutine;
  var Top: TTSNode:= ARoutine.Parent;
  while not Top.IsNull do
  begin
    if MatchStr(Top.NodeType, ['defProc', 'lambda']) then Outermost:= Top;
    Top:= Top.Parent;
  end;
  if Outermost.StartByte = ARoutine.StartByte then NoteShared(ARoutine, False)
  else
  begin
    if AReader.SharedOf <> Int64(Outermost.StartByte) then
    begin
      NoteShared(Outermost, True);
      AReader.KeepShared(Outermost.StartByte, FShared);
    end
    else for var Name: string in AReader.Shared do FShared.AddOrSetValue(Name, '');
  end;
end;

destructor TDecidedWalk.Destroy;
begin
  FShared.Free;
  FLocals.Free;
  inherited;
end;

{ Names written inside an inner routine (AInner: from an outer routine all writes count), var parameters, @X. }
procedure TDecidedWalk.NoteShared(const ANode: TTSNode; AInner: Boolean);  // dl:ok boolean-flag-parameter@af58 -- REVIEWED 2026-12-24 RULEFIX27: where the walk is, not a mode
begin
  if ANode.IsNull then Exit;
  if AInner and (ANode.NodeType = 'assignment') then FShared.AddOrSetValue(LowerCase(TextOf(ANode.ChildByField('lhs'))), '')
  else if (ANode.NodeType = 'exprUnary') and (ANode.ChildByField('operator').NodeType = 'kAt') then
    FShared.AddOrSetValue(LowerCase(TextOf(InsideParens(ANode.ChildByField('operand')))), '')
  else if AInner and (ANode.NodeType = 'exprArgs') then
  begin
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
      if ANode.NamedChild(I).NodeType = 'identifier' then FShared.AddOrSetValue(LowerCase(TextOf(ANode.NamedChild(I))), '');
  end
  else if (ANode.NodeType = 'declArg') and MatchText(TextOf(ANode).Split([' '])[0], ['var', 'out']) then
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
      if ANode.NamedChild(I).NodeType = 'identifier' then FShared.AddOrSetValue(LowerCase(TextOf(ANode.NamedChild(I))), '');
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var Kid: TTSNode:= ANode.NamedChild(I);
    NoteShared(Kid, AInner or MatchStr(Kid.NodeType, ['defProc', 'lambda']));
  end;
end;

{ The value of AFact.Path stays put until a write this walk can see. }
function TDecidedWalk.Trackable(var AFact: TFact; AAt: Cardinal): Boolean;
var
  Name: string;
begin
  Name:= LeafOf(AFact.Path);
  if Name = AFact.Path then  // dl:ok string-equality-comparison@25a1 -- REVIEWED 2026-12-24 RULEFIX27: both sides are lower case
  begin
    if FLocals.ContainsKey(Name) or (Name = 'result') then  // dl:ok string-equality-comparison@98fc -- REVIEWED 2026-12-24 RULEFIX27: both sides are lower case
    begin
      AFact.Local:= not FShared.ContainsKey(Name);
      Exit(True);
    end;
    Exit(FReader.Names.IsPlainField(Name) or (FReader.Names.IsUnitVar(Name, AAt) and not FReader.Names.RunsCode(Name)));
  end;
  Result:= FReader.Names.IsPlainField(Name);
  if not Result then Exit;
  { every step on the way must be a plain name too }
  for var Part: string in AFact.Path.Split(['.']) do
    if FReader.Names.RunsCode(Part) and not FLocals.ContainsKey(Part) then Exit(False);
end;

procedure TDecidedWalk.Decide(const ANode, AWhole: TTSNode; AElseIf, AHasElse: Boolean; const AState: TFacts);  // dl:ok boolean-flag-parameter@bf37 -- REVIEWED 2026-12-24 RULEFIX27: facts about the if the condition belongs to
var
  N    : TTSNode;
  Atom : TFact;
  Known: TFact;
  AlwaysFalse: Boolean;
begin
  N:= InsideParens(ANode);
  if N.IsNull then Exit;
  if (N.NodeType = 'exprBinary') and MatchStr(N.ChildByField('operator').NodeType, ['kAnd', 'kOr']) then
  begin
    Decide(N.ChildByField('lhs'), AWhole, AElseIf, AHasElse, AState);
    { Read(X) and (X = 1): the first operand may write what the second one reads }
    var Rest: TFacts:= AState;
    ForgetWrites(N.ChildByField('lhs'), Rest);
    Decide(N.ChildByField('rhs'), AWhole, AElseIf, AHasElse, Rest);
    Exit;
  end;
  if not FReader.ReadAtom(N, FLocals, Atom) then
  begin
    if (N.NodeType = 'exprUnary') and (N.ChildByField('operator').NodeType = 'kNot') then Decide(N.ChildByField('operand'), AWhole, AElseIf, True, AState);
    Exit;
  end;
  for Known in AState do
  begin
    AlwaysFalse:= AreExclusive(Known, Atom);
    if not (AlwaysFalse or AreExclusive(Known, Negated(Atom))) then Continue;
    var IsWhole: Boolean:= SameNode(N, InsideParens(AWhole));
    { `else if` with the very condition of an earlier one is repeated-else-if-condition's; a last, always True one is documentation }
    if AElseIf and IsWhole and (SameText(Known.Whole, Squash(TextOf(N))) or not (AlwaysFalse or AHasElse)) then Exit;  // dl:ok side-effect-in-short-circuit@eeb8 -- REVIEWED 2026-12-24 RULEFIX27: Squash only builds a string
    FFound.Add(NodeFinding(FPath, RULE_CONTRADICTION, 'warning', Format('''%s'' is always %s here: ''%s'' on line %d is already known to be %s',
      [Squash(TextOf(N)), if AlwaysFalse then 'False' else 'True', Squash(Known.Text), Known.Line, BoolToStr(Known.Held, True)]), N));
    Exit;
  end;
end;

procedure TDecidedWalk.Learn(const ANode, AWhole: TTSNode; ATruth: Boolean; var AState: TFacts);  // dl:ok boolean-flag-parameter@6e77 -- REVIEWED 2026-12-24 RULEFIX27: the branch that is entered, True or False
var
  N: TTSNode;
  Atom: TFact;
begin
  N:= InsideParens(ANode);
  if N.IsNull then Exit;
  if N.NodeType = 'exprBinary' then
  begin
    var Op: string:= N.ChildByField('operator').NodeType;
    if MatchStr(Op, ['kAnd', 'kOr']) then
    begin
      { a True `and` and a False `or` settle both sides }
      if (Op = 'kAnd') <> ATruth then Exit;
      Learn(N.ChildByField('lhs'), AWhole, ATruth, AState);
      Learn(N.ChildByField('rhs'), AWhole, ATruth, AState);
      Exit;
    end;
  end;
  if FReader.ReadAtom(N, FLocals, Atom) then
  begin
    if not Trackable(Atom, N.StartByte) then Exit;
    if not ATruth then Atom:= Negated(Atom);
    Atom.Whole:= Squash(TextOf(InsideParens(AWhole)));
    AState:= AState + [Atom];
  end
  else if (N.NodeType = 'exprUnary') and (N.ChildByField('operator').NodeType = 'kNot') then
    Learn(N.ChildByField('operand'), AWhole, not ATruth, AState);
end;

procedure TDecidedWalk.Condition(const ACond: TTSNode; AElseIf, AHasElse: Boolean; var AState: TFacts);
begin
  if Length(AState) > 0 then Decide(ACond, ACond, AElseIf, AHasElse, AState);
  ForgetWrites(ACond, AState);
end;

procedure TDecidedWalk.Assume(const ACond: TTSNode; ATruth: Boolean; var AState: TFacts);
begin
  Learn(ACond, ACond, ATruth, AState);
  ForgetWrites(ACond, AState);   { a call in the condition may have changed what an earlier part of it read }
end;

procedure TDecidedWalk.AssumeLabel(const ASelector, ALabels: TTSNode; var AState: TFacts);
var
  Atom: TFact;
begin
  if ASelector.IsNull or ALabels.IsNull or (ALabels.NamedChildCount <> 1) then Exit;
  Atom:= Default(TFact);
  if not FReader.PathOf(ASelector, Atom.Path) or not FReader.ReadValue(ALabels.NamedChild(0), FLocals, Atom) then Exit;
  if not Trackable(Atom, ASelector.StartByte) then Exit;
  Atom.Op  := 'kEq';
  Atom.Held:= True;
  Atom.Text:= Format('%s = %s', [TextOf(ASelector), TextOf(ALabels.NamedChild(0))]);
  Atom.Line:= Integer(ALabels.StartPoint.Row) + 1;
  AState:= AState + [Atom];
end;

function TDecidedWalk.Join(const A, B: TFacts): TFacts;
begin
  Result:= nil;
  for var Item: TFact in A do
    for var Other: TFact in B do
      if (Item.Path = Other.Path) and (Item.Op = Other.Op) and (Item.Kind = Other.Kind) and (Item.Key = Other.Key)  // dl:ok boolean-expression-complexity@7420, string-equality-comparison@7420 -- REVIEWED 2026-12-24 RULEFIX27: equality of two facts, one field each; REVIEWED 2026-12-24 RULEFIX27: node kinds and lower-cased names; a text value differs by case
        and not ((Item.Num < Other.Num) or (Item.Num > Other.Num)) then
      begin
        Result:= Result + [Item];
        Break;
      end;
end;

procedure TDecidedWalk.DropRoot(const AName: string; var AState: TFacts);
begin
  var Kept: TFacts:= nil;
  for var Item: TFact in AState do
    if (RootOf(Item.Path) <> AName) and (LeafOf(Item.Path) <> AName) then Kept:= Kept + [Item];
  AState:= Kept;
end;

procedure TDecidedWalk.DropShared(var AState: TFacts);
begin
  var Kept: TFacts:= nil;
  for var Item: TFact in AState do
    if Item.Local then Kept:= Kept + [Item];
  AState:= Kept;
end;

procedure TDecidedWalk.DropArgs(const ACall: TTSNode; const ACallee: string; var AState: TFacts);
var
  Args: TTSNode;
  Path: string;
begin
  Args:= ACall.ChildByField('args');
  if Args.IsNull or MatchText(ACallee, QUIET_CALLS) then Exit;
  for var I: Integer:= 0 to Args.NamedChildCount - 1 do  // dl:ok multiple-loop-jumps@451a -- REVIEWED 2026-12-24 RULEFIX27: guards at the top of the loop
  begin
    var Arg: TTSNode:= Args.NamedChild(I);
    if Arg.NodeType = 'exprArgNamed' then Arg:= Arg.ChildByField('value');
    { X, X.F, X[I]: a var parameter could write it }
    while (not Arg.IsNull) and (Arg.NodeType = 'exprSubscript') do Arg:= Arg.ChildByField('entity');
    if Arg.IsNull or not FReader.PathOf(Arg, Path) then Continue;
    if (ACall.ChildByField('entity').NodeType = 'identifier') and (FMode(ACallee, I) in [pmValue, pmConst]) then Continue;
    DropRoot(RootOf(Path), AState);
    DropRoot(LeafOf(Path), AState);
  end;
end;

procedure TDecidedWalk.ForgetWrites(const ANode: TTSNode; var AState: TFacts);
var
  Kind: string;
begin
  if ANode.IsNull or (Length(AState) = 0) then Exit;
  Kind:= ANode.NodeType;
  if Kind = 'assignment' then
  begin
    var Lhs: TTSNode:= InsideParens(ANode.ChildByField('lhs'));
    while Lhs.NodeType = 'exprSubscript' do Lhs:= Lhs.ChildByField('entity');
    var Path: string;
    if FReader.PathOf(Lhs, Path) then
    begin
      DropRoot(LeafOf(Path), AState);
      { a property setter or a name of another unit: anything may happen }
      if not (FLocals.ContainsKey(Path) or FReader.Names.IsPlainField(LeafOf(Path)) or FReader.Names.UnitVars.ContainsKey(Path)) then DropShared(AState);
    end
    else if Lhs.NodeType <> 'varAssignDef' then Reset(AState);   { P^ := .., a cast on the left }
  end
  else if (Kind = 'varAssignDef') or (Kind = 'varDef') then
  begin
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
      if ANode.NamedChild(I).NodeType = 'identifier' then DropRoot(LowerCase(TextOf(ANode.NamedChild(I))), AState);
    Exit;
  end
  else if Kind = 'foreach' then DropRoot(LowerCase(TextOf(ANode.ChildByField('iterator'))), AState)
  else if Kind = 'exprCall' then
  begin
    var Callee: string:= TextOf(ANode.ChildByField('entity'));
    Callee:= Callee.Substring(Callee.LastIndexOf('.') + 1);
    if not MatchText(Callee, QUIET_CALLS) then DropShared(AState);
    DropArgs(ANode, Callee, AState);
  end
  else if Kind = 'inherited' then DropShared(AState)
  else if (Kind = 'statement') and (ANode.NamedChildCount > 0) and MatchStr(ANode.NamedChild(0).NodeType, ['identifier', 'exprDot']) then DropShared(AState)
  else if (Kind = 'identifier') and not FLocals.ContainsKey(LowerCase(TextOf(ANode))) then
  begin
    { a name read in an expression: a property or a function without brackets may change the shared ones }
    var Name: string:= LowerCase(TextOf(ANode));
    var Distinct: Boolean;
    if not (FReader.Names.IsPlainField(Name) or FReader.Names.UnitVars.ContainsKey(Name) or FReader.Names.IsEnumValue(Name, Distinct)
      or MatchText(Name, ['Result', 'Self', 'nil', 'MaxInt'])) then DropShared(AState);
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do ForgetWrites(ANode.NamedChild(I), AState);
end;

procedure TDecidedWalk.Leaf(const ANode: TTSNode; var AState: TFacts);
begin
  ForgetWrites(ANode, AState);
end;

procedure TDecidedWalk.Reset(var AState: TFacts);
begin
  AState:= nil;
end;

{ inside a with a bare name may be a member of the target }
procedure TDecidedWalk.EnterWith(const ANode: TTSNode; var AState: TFacts);
begin
  AState:= nil;
end;

procedure TDecidedWalk.LeaveWith(const ANode: TTSNode; const ABefore: TFacts; var AState: TFacts);
begin
  AState:= ABefore;
  ForgetWrites(ANode, AState);
end;

{ ---- chains ---- }

type
  TChainCheck = record
    Path  : string;
    Reader: TReader;
    Found : TList<TLintFinding>;
    function PassesOn(const ANode: TTSNode; const AFacts: TFacts): Boolean;
    procedure Judge(const ARoot: TTSNode; ALocals: TNameTypes);
  end;

{ A call in ANode gets the variable of one of the facts as an argument, so it may change it. }
function TChainCheck.PassesOn(const ANode: TTSNode; const AFacts: TFacts): Boolean;
begin
  Result:= False;
  if ANode.IsNull then Exit;
  if ANode.NodeType = 'exprArgs' then
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
      for var Known: TFact in AFacts do
        if SameText(Reader.Names.TextOf(ANode.NamedChild(I)), Known.Path) then Exit(True);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if PassesOn(ANode.NamedChild(I), AFacts) then Exit(True);
end;

{ One and / or chain: a pair of operands that settles it. }
procedure TChainCheck.Judge(const ARoot: TTSNode; ALocals: TNameTypes);
var
  Items: TList<TTSNode>;
  Atoms: TFacts;
  IsOr: Boolean;
  Atom: TFact;
begin
  IsOr:= OpOf(ARoot) = 'kOr';
  Items:= TList<TTSNode>.Create;
  try
    Flatten(ARoot, OpOf(ARoot), Items);
    Atoms:= nil;
    for var Item: TTSNode in Items do
    begin
      var Part: TTSNode:= InsideParens(Item);
      if not Reader.ReadAtom(Part, ALocals, Atom) then
      begin
        if PassesOn(Part, Atoms) then Atoms:= nil;   { (X = kA) and Next(X) and (X = kB) }
        Continue;
      end;
      if IsOr then Atom:= Negated(Atom);
      for var Other: TFact in Atoms do
      begin
        { numbers in an and chain are CheckContradictions' }
        if ((not IsOr) and (Atom.Kind = vkNumber)) or (not AreExclusive(Atom, Other)) or Reader.MayBeCall(Atom.Path, ALocals) then Continue;
        Found.Add(NodeFinding(Path, RULE_CONTRADICTION, 'warning', if IsOr
          then Format('''%s'' or ''%s'' holds for every value of ''%s'': the chain is always True (and meant?)', [Squash(Other.Text), Squash(Atom.Text), Atom.Path])
          else Format('''%s'' contradicts an earlier condition on ''%s'' in the same and chain: the chain is always False', [Squash(Atom.Text), Atom.Path]), Part));
        Exit;
      end;
      Atoms:= Atoms + [Atom];
    end;
  finally
    Items.Free;
  end;
end;

function CheckDecidedConditions(const ACtx: TV151FileCtx): TArray<TLintFinding>;
var
  Parsed: TParsedFile;
  Names : TUnitNames;
  Reader: TReader;
  Mode  : TParamModeLookup;
  Found : TList<TLintFinding>;
  Chains: TChainCheck;

  procedure Visit(const ANode: TTSNode; ALocals: TNameTypes);
  var
    Own: TNameTypes;
  begin
    if ANode.IsNull then Exit;
    if MatchStr(ANode.NodeType, ['defProc', 'lambda']) then
    begin
      Own:= TNameTypes.Create;
      var Facts: TFacts:= nil;
      var Walk: TDecidedWalk:= TDecidedWalk.Create(ACtx.Path, Parsed.Src, Reader, Mode, Found, ANode);
      try
        Names.AddLocals(ANode, Own);
        Walk.Exec(ANode.ChildByField('body'), Facts);
        for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Visit(ANode.NamedChild(I), Own);
      finally
        Walk.Free;
        Own.Free;
      end;
      Exit;
    end;
    if (ANode.NodeType = 'exprBinary') and MatchStr(OpOf(ANode), ['kAnd', 'kOr']) and IsChainRoot(ANode) then Chains.Judge(ANode, ALocals);
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Visit(ANode.NamedChild(I), ALocals);
  end;

begin
  Result:= nil;
  if not ACtx.Wants(RULE_CONTRADICTION) then Exit;
  Parsed:= TAstParseCache.Get(ACtx.Path);
  if not Assigned(Parsed.Tree) then Exit;
  Mode  := MakeParamModeLookup(ACtx.Store, ACtx.LibStore, ACtx.FileId, Parsed.Src);
  Names := TUnitNames.Create(Parsed.Tree.RootNode, Parsed.Src);
  Reader:= TReader.Create(ACtx, Names);
  Found := TList<TLintFinding>.Create;
  var NoLocals: TNameTypes:= TNameTypes.Create;
  try
    Chains.Path  := ACtx.Path;
    Chains.Reader:= Reader;
    Chains.Found := Found;
    Visit(Parsed.Tree.RootNode, NoLocals);
    Result:= Found.ToArray;
  finally
    NoLocals.Free;
    Found.Free;
    Reader.Free;
    Names.Free;
    Mode:= nil;   { the lookup's closures hold the store }
  end;
end;

end.
