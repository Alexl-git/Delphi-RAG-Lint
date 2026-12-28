unit DRagLint.V171.HeldFlow;

{ Wave v171 lane RULERES -- the "what does this variable hold" analysis behind field-object-overwritten and
  guarded-variable-reassigned (DRagLint.V171.RuleRes).

  ONE variable (a local or a field of the routine's own object) per solve. The value is a bit set of everything the variable may
  hold on the paths that reach a point: nil, whatever it held when the routine started, an object already released, something
  unknown, or the value of one particular assignment (a "site"). Join is union, so "every path" questions are subset tests and
  "some path" questions are intersection tests.

  ANY use of the variable other than as the receiver of a member access turns the value into "unknown": passed to a call, copied,
  compared, tested, captured by an anonymous method. Such a use may free the object, keep it or prove it nil, and the rules must
  not guess which. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Analysis.Cfg
  , DRagLint.Analysis.DataFlow
  ;

const
  /// <summary>The variable is nil, or never held an object on this path.</summary>
  HELD_NIL: UInt64 = 1;
  /// <summary>The variable still holds what it held when the routine started (a field).</summary>
  HELD_ENTRY: UInt64 = 2;
  /// <summary>An object one of the sites stored was released on this path.</summary>
  HELD_RELEASED: UInt64 = 4;
  /// <summary>The variable was used in a way that may have freed, kept or tested its object.</summary>
  HELD_UNKNOWN: UInt64 = 8;
  /// <summary>Every bit that stands for an assignment site.</summary>
  HELD_SITES: UInt64 = UInt64($FFFFFFFFFFFFFFF0);
  /// <summary>How many sites one solve can tell apart.</summary>
  HELD_MAX_SITES = 60;

type
  /// <summary>What a piece of code does with the variable, whatever the path.</summary>
  /// <remarks>
  /// htRelease also covers a member access or a call whose name says the object's life ends or moves there (Release,
  /// Parent, ReleaseAll(X), Extract(X)); htEscape is every other use of the bare variable.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V171.HeldFlow.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  THeldTouch = (htRelease, htStore, htNil, htEscape);
  /// <summary>A set of THeldTouch.</summary>
  THeldTouches = set of THeldTouch;

  /// <summary>The variable one solve follows.</summary>
  /// <remarks>
  /// Names are lower case. Sites maps the start byte of an assignment node to its site number (0-based); an
  /// assignment to the variable that is not listed there stores something unknown.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V171.HeldFlow.pas) ?, DRagLint.V171.HeldFlow.THeldFlow.Create (DRagLint.V171.HeldFlow.pas) ?, DRagLint.V171.RuleRes.TResScan.CheckGuarded (DRagLint.V171.RuleRes.pas), DRagLint.V171.RuleRes.TResScan.FieldSubject (DRagLint.V171.RuleRes.pas), DRagLint.V171.RuleRes.TResScan.ParamReplaced (DRagLint.V171.RuleRes.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.V171.HeldFlow, DRagLint.V171.RuleRes</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  THeldSubject = record
    Name: string;
    /// <summary>Properties that read the field directly; '' entries never match.</summary>
    Aliases: TArray<string>;
    /// <summary>True for a field: `Self.Name` is the variable too.</summary>
    IsField: Boolean;
    /// <summary>Methods of the same object that may change the field; a call to one makes the value unknown.</summary>
    KillCalls: TArray<string>;
    Sites: TDictionary<UInt32, Integer>;
  end;

  /// <summary>Forward may-hold analysis of one variable (see the unit comment).</summary>
  /// <remarks>
  /// Not thread-safe. Does not own THeldSubject.Sites, which must outlive the solve. Bottom is 0: a block no path
  /// reaches keeps it, and a question about it answers "nothing known".
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V171.RuleRes.TResScan.CheckField (DRagLint.V171.RuleRes.pas), DRagLint.V171.RuleRes.TResScan.CheckGuarded (DRagLint.V171.RuleRes.pas), DRagLint.V171.RuleRes.TResScan.CheckVarArguments (DRagLint.V171.RuleRes.pas), DRagLint.V171.RuleRes.TResScan.OwnedAtExit (DRagLint.V171.RuleRes.pas), DRagLint.V171.RuleRes.TResScan.ParamReplaced (DRagLint.V171.RuleRes.pas) (+4 more)</para>
  /// <para>Used in units: DRagLint.V171.RuleRes</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  THeldFlow = class(TInterfacedObject, IDataFlowAnalysis<UInt64>)
  strict private
    FSrc: TBytes;
    FSubject: THeldSubject;
    FEntry: UInt64;
    function IsTarget(const ALhs: TTSNode): Boolean;
    function IsRelease(const ANode: TTSNode): Boolean;
    function Mentions(const ANode: TTSNode): Boolean;
    function Escapes(const ANode: TTSNode): Boolean;
    function DotEscapes(const ANode: TTSNode): Boolean;
  public
    /// <summary>Creates the analysis of one variable in one routine.</summary>
    /// <param name="ASrc">The bytes the routine was parsed from.</param>
    /// <param name="ASubject">The variable.</param>
    /// <param name="AEntry">What it holds when the routine starts: HELD_ENTRY for a field, HELD_NIL for a local.</param>
    constructor Create(const ASrc: TBytes; const ASubject: THeldSubject; AEntry: UInt64);
    /// <summary>Forward.</summary>
    /// <returns>fdForward.</returns>
    function Direction: TFlowDir;
    /// <summary>The value of a block no path reaches.</summary>
    /// <returns>0.</returns>
    function Bottom: UInt64;
    /// <summary>The value at the routine's start.</summary>
    /// <returns>The AEntry of Create.</returns>
    function Boundary: UInt64;
    /// <summary>Union of two paths.</summary>
    /// <param name="A">One path.</param>
    /// <param name="B">The other path.</param>
    /// <returns>A or B.</returns>
    function Join(const A, B: UInt64): UInt64; reintroduce;
    /// <summary>The value after a whole block.</summary>
    /// <param name="ABlock">The block.</param>
    /// <param name="AIn">The value before it.</param>
    /// <returns>The value after its last item.</returns>
    function Transfer(const ABlock: TCfgBlock; const AIn: UInt64): UInt64;
    /// <summary>Equality of two values.</summary>
    /// <param name="A">One value.</param>
    /// <param name="B">The other value.</param>
    /// <returns>True when they are the same set.</returns>
    function Equals(const A, B: UInt64): Boolean; reintroduce;
    /// <summary>The value at the start of a block's items (a `for X in` over the variable makes it unknown).</summary>
    /// <param name="ABlock">The block.</param>
    /// <param name="AIn">The solver's IN value.</param>
    /// <returns>The value before the first item.</returns>
    function EnterBlock(const ABlock: TCfgBlock; const AIn: UInt64): UInt64;
    /// <summary>The value after one item of a block.</summary>
    /// <param name="AItem">The item.</param>
    /// <param name="AIn">The value before it.</param>
    /// <returns>The value after it.</returns>
    function Step(const AItem: TCfgItem; const AIn: UInt64): UInt64;
    /// <summary>True when an assignment stores into the variable itself and its right side does not name the variable.</summary>
    /// <param name="AAssign">An `assignment` node.</param>
    /// <returns>False for another target, a member or element store, and `X := X.Next`.</returns>
    function StoresFresh(const AAssign: TTSNode): Boolean;
    /// <summary>Everything the code at or below a node does with the variable, paths ignored.</summary>
    /// <param name="ANode">Usually a routine body.</param>
    /// <returns>The union over the subtree. A nil test (`Assigned(X)`, `X = nil`) counts as nothing.</returns>
    function TouchesOf(const ANode: TTSNode): THeldTouches;
  end;

/// <summary>The bit of one assignment site.</summary>
/// <param name="ASite">Site number, 0 .. HELD_MAX_SITES - 1.</param>
/// <returns>One bit of HELD_SITES.</returns>
function HeldSiteBit(ASite: Integer): UInt64;

/// <summary>The node inside a `statement` wrapper.</summary>
/// <param name="ANode">Any node.</param>
/// <returns>The wrapped node, or ANode itself.</returns>
function HeldCore(const ANode: TTSNode): TTSNode;

/// <summary>Lower-case source text of a node without blanks or line breaks.</summary>
/// <param name="ASrc">The bytes the tree was parsed from.</param>
/// <param name="ANode">Any node; a null node gives ''.</param>
/// <returns>The text.</returns>
function HeldText(const ASrc: TBytes; const ANode: TTSNode): string;

implementation

uses
  System.StrUtils
  , DRagLint.Analysis.Flow.Lattices
  , DRagLint.V151.CMP.Support
  ;

const
  SITE_SHIFT = 4;
  N_ASSIGN = 'assignment';
  N_CALL = 'exprCall';
  N_DOT = 'exprDot';
  N_IDENT = 'identifier';
  N_LAMBDA = 'lambda';
  N_ROUTINE = 'defProc';
  N_SUBSCRIPT = 'exprSubscript';
  N_STATEMENT = 'statement';
  N_BINARY = 'exprBinary';
  N_ARG_NAMED = 'exprArgNamed';
  N_INLINE_VAR = 'varAssignDef';
  N_INHERITED = 'kInherited';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_ENTITY = 'entity';
  F_ARGS = 'args';
  NAME_SELF = 'self';
  NAME_NIL = 'nil';
  NAME_ASSIGNED = 'assigned';
  FREE_METHODS: array[0..2] of string = ('free', 'destroy', 'disposeof');
  FREE_PROCS: array[0..1] of string = ('freeandnil', 'system.sysutils.freeandnil');
  { members that hand the object's life to somebody else, or end it }
  KILL_MEMBERS: array[0..6] of string = ('free', 'destroy', 'disposeof', 'release', 'freeonterminate', 'parent', 'setparent');

{ a routine of that name may end the object's life or take it over }
function NameTakesObject(const AName: string): Boolean;
const
  WORDS: array[0..6] of string = ('free', 'destroy', 'dispose', 'release', 'extract', 'exchange', 'swap');
begin
  Result:= False;
  for var LWord: string in WORDS do
    if AName.Contains(LWord) then Exit(True);
end;

function HeldSiteBit(ASite: Integer): UInt64;
begin
  Result:= UInt64(1) shl (ASite + SITE_SHIFT);
end;

function HeldCore(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  if (not Result.IsNull) and (Result.NodeType = N_STATEMENT) and (Result.NamedChildCount > 0) then Result:= Result.NamedChild(0);
end;

function HeldText(const ASrc: TBytes; const ANode: TTSNode): string;
begin
  if ANode.IsNull then Exit('');
  Result:= CmpLow(ASrc, ANode);
  if Result.IndexOfAny([' ', #9, #10, #13]) >= 0 then
    Result:= Result.Replace(' ', '').Replace(#9, '').Replace(#10, '').Replace(#13, '');
end;

{ ---------- THeldFlow ---------- }

constructor THeldFlow.Create(const ASrc: TBytes; const ASubject: THeldSubject; AEntry: UInt64);
begin
  inherited Create;
  FSrc:= ASrc;
  FSubject:= ASubject;
  FEntry:= AEntry;
end;

function THeldFlow.Direction: TFlowDir;
begin
  Result:= fdForward;
end;

function THeldFlow.Bottom: UInt64;
begin
  Result:= 0;
end;

function THeldFlow.Boundary: UInt64;
begin
  Result:= FEntry;
end;

function THeldFlow.Join(const A, B: UInt64): UInt64;
begin
  Result:= A or B;
end;

function THeldFlow.Equals(const A, B: UInt64): Boolean;
begin
  Result:= A = B;
end;

{ The variable itself, as an expression or as the left side of an assignment. }
function THeldFlow.IsTarget(const ALhs: TTSNode): Boolean;
begin
  Result:= False;
  if ALhs.IsNull then Exit;
  if ALhs.NodeType = N_INLINE_VAR then
  begin
    if FSubject.IsField then Exit;
    for var I: Integer:= 0 to ALhs.NamedChildCount - 1 do
      if ALhs.NamedChild(I).NodeType = N_IDENT then Exit(HeldText(FSrc, ALhs.NamedChild(I)) = FSubject.Name);
    Exit;
  end;
  var LName: TTSNode:= ALhs;
  if FSubject.IsField and (ALhs.NodeType = N_DOT) and (HeldText(FSrc, ALhs.ChildByField(F_LHS)) = NAME_SELF) then
    LName:= ALhs.ChildByField(F_RHS);
  if LName.IsNull or (LName.NodeType <> N_IDENT) then Exit;
  var LText: string:= HeldText(FSrc, LName);
  Result:= (LText = FSubject.Name) or MatchStr(LText, FSubject.Aliases);
end;

{ `X.Free`, `X.Free()`, `FreeAndNil(X)` in statement position. }
function THeldFlow.IsRelease(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  var LCore: TTSNode:= HeldCore(ANode);
  if LCore.IsNull then Exit;
  if LCore.NodeType = N_CALL then
  begin
    var LEntity: TTSNode:= LCore.ChildByField(F_ENTITY);
    if MatchStr(HeldText(FSrc, LEntity), FREE_PROCS) then
    begin
      var LArgs: TTSNode:= LCore.ChildByField(F_ARGS);
      Exit((not LArgs.IsNull) and (LArgs.NamedChildCount = 1) and IsTarget(LArgs.NamedChild(0)));
    end;
    LCore:= LEntity;
  end;
  if LCore.IsNull or (LCore.NodeType <> N_DOT) then Exit;
  Result:= IsTarget(LCore.ChildByField(F_LHS)) and MatchStr(HeldText(FSrc, LCore.ChildByField(F_RHS)), FREE_METHODS);
end;

{ The variable is named anywhere at or below ANode. }
function THeldFlow.Mentions(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  if ANode.IsNull then Exit;
  if ANode.NodeType = N_IDENT then
  begin
    var LText: string:= HeldText(FSrc, ANode);
    Exit((LText = FSubject.Name) or MatchStr(LText, FSubject.Aliases));
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if Mentions(ANode.NamedChild(I)) then Exit(True);
end;

{ `A.B`: the variable as the receiver is harmless unless B passes its life on. }
function THeldFlow.DotEscapes(const ANode: TTSNode): Boolean;
begin
  var LLeft: TTSNode:= ANode.ChildByField(F_LHS);
  var LRight: TTSNode:= ANode.ChildByField(F_RHS);
  if IsTarget(LLeft) then Exit(MatchStr(HeldText(FSrc, LRight), KILL_MEMBERS));
  if HeldText(FSrc, LLeft) = NAME_SELF then Exit(MatchStr(HeldText(FSrc, LRight), FSubject.KillCalls));
  { the same field of another object: it may be this one }
  if FSubject.IsField and (HeldText(FSrc, LRight) = FSubject.Name) then Exit(True);
  Result:= Escapes(LLeft);
end;

function THeldFlow.Escapes(const ANode: TTSNode): Boolean;  // dl:ok too-many-exit-points@9e85 -- REVIEWED 2026-12-20 v171 RULERES: one guard clause per node shape the routine decides
begin
  Result:= False;
  if ANode.IsNull then Exit;
  if IsTarget(ANode) then Exit(True);
  var LType: string:= ANode.NodeType;
  if (LType = N_LAMBDA) or (LType = N_ROUTINE) then Exit(Mentions(ANode));
  if LType = N_DOT then Exit(DotEscapes(ANode));
  if LType = N_IDENT then Exit(MatchStr(HeldText(FSrc, ANode), FSubject.KillCalls));
  if LType = N_INHERITED then Exit(Length(FSubject.KillCalls) > 0);
  if LType = N_ARG_NAMED then Exit(Escapes(ArgValueNode(ANode)));
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    { X[i] reads an element of the object }
    if (I = 0) and (LType = N_SUBSCRIPT) and IsTarget(ANode.NamedChild(0)) then Continue;
    if Escapes(ANode.NamedChild(I)) then Exit(True);
  end;
end;

function THeldFlow.StoresFresh(const AAssign: TTSNode): Boolean;
begin
  Result:= IsTarget(AAssign.ChildByField(F_LHS)) and not Mentions(AAssign.ChildByField(F_RHS));
end;

function THeldFlow.EnterBlock(const ABlock: TCfgBlock; const AIn: UInt64): UInt64;
begin
  Result:= AIn;
  if (AIn <> 0) and MatchStr(FSubject.Name, ABlock.EntryDefs) then Result:= HELD_UNKNOWN;
end;

function THeldFlow.Step(const AItem: TCfgItem; const AIn: UInt64): UInt64;  // dl:ok too-many-exit-points@6873 -- REVIEWED 2026-12-20 v171 RULERES: one guard clause per node shape the routine decides
begin
  { a block no path reaches stays at bottom }
  if AIn = 0 then Exit(0);
  Result:= AIn;
  if AItem.Opaque then
  begin
    if Mentions(AItem.Node) or (Length(FSubject.KillCalls) > 0) then Result:= HELD_UNKNOWN;
    Exit;
  end;
  if IsRelease(AItem.Node) then
    Exit(if AIn and (HELD_SITES or HELD_RELEASED) <> 0 then HELD_RELEASED else HELD_NIL);
  var LCore: TTSNode:= HeldCore(AItem.Node);
  if LCore.IsNull then Exit;
  if (LCore.NodeType = N_ASSIGN) and IsTarget(LCore.ChildByField(F_LHS)) then
  begin
    if HeldText(FSrc, LCore.ChildByField(F_RHS)) = NAME_NIL then Exit(HELD_NIL);
    var LSite: Integer;
    if StoresFresh(LCore) and (FSubject.Sites <> nil) and FSubject.Sites.TryGetValue(LCore.StartByte, LSite) then
      Exit(HeldSiteBit(LSite));
    Exit(HELD_UNKNOWN);
  end;
  if Escapes(LCore) then Result:= HELD_UNKNOWN;
end;

function THeldFlow.Transfer(const ABlock: TCfgBlock; const AIn: UInt64): UInt64;
begin
  Result:= EnterBlock(ABlock, AIn);
  for var LItem: TCfgItem in ABlock.Items do Result:= Step(LItem, Result);
end;

function THeldFlow.TouchesOf(const ANode: TTSNode): THeldTouches;  // dl:ok too-many-exit-points@3a14 -- REVIEWED 2026-12-20 v171 RULERES: one guard clause per node shape the routine decides

  { Assigned(X), X = nil, X <> nil }
  function IsNilTest(const N: TTSNode): Boolean;
  begin
    Result:= False;
    if N.NodeType = N_CALL then
    begin
      var LArgs: TTSNode:= N.ChildByField(F_ARGS);
      Exit((HeldText(FSrc, N.ChildByField(F_ENTITY)) = NAME_ASSIGNED) and (not LArgs.IsNull) and (LArgs.NamedChildCount = 1) and
        IsTarget(LArgs.NamedChild(0)));
    end;
    if N.NodeType <> N_BINARY then Exit;
    var LLeft: TTSNode:= N.ChildByField(F_LHS);
    var LRight: TTSNode:= N.ChildByField(F_RHS);
    Result:= (IsTarget(LLeft) and (HeldText(FSrc, LRight) = NAME_NIL)) or (IsTarget(LRight) and (HeldText(FSrc, LLeft) = NAME_NIL));
  end;

begin
  Result:= [];
  if ANode.IsNull then Exit;
  if IsRelease(ANode) then Exit([htRelease]);
  if IsNilTest(ANode) then Exit;
  if IsTarget(ANode) then Exit([htEscape]);
  if (ANode.NodeType = N_ASSIGN) and IsTarget(ANode.ChildByField(F_LHS)) then
  begin
    var LRight: TTSNode:= ANode.ChildByField(F_RHS);
    Exit((if HeldText(FSrc, LRight) = NAME_NIL then [htNil] else [htStore]) + TouchesOf(LRight));
  end;
  if ANode.NodeType = N_DOT then
  begin
    var LLeft: TTSNode:= ANode.ChildByField(F_LHS);
    if not IsTarget(LLeft) then Result:= TouchesOf(LLeft);
    if DotEscapes(ANode) then Include(Result, if IsTarget(LLeft) then htRelease else htEscape);
    Exit;
  end;
  if (ANode.NodeType = N_CALL) and NameTakesObject(CmpLeaf(HeldText(FSrc, ANode.ChildByField(F_ENTITY)))) and
    Escapes(ANode.ChildByField(F_ARGS)) then Include(Result, htRelease);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if not ((I = 0) and (ANode.NodeType = N_SUBSCRIPT) and IsTarget(ANode.NamedChild(0))) then
      Result:= Result + TouchesOf(ANode.NamedChild(I));
end;

end.
