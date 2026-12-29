unit DRagLint.V312.StyleProof;  // dl:ok cycle-participant-unit@4398 -- REVIEWED 2026-12-28 STYLEFIX312: Autofix, FixProof and the proofs of single rules are one group; every way back is an implementation-section uses

{ STYLEFIX312: what the fixes of explicit-default-property-reference and negated-condition-with-else rest on.
  `X.Items[I]` is `X[I]` only when the nearest default array property of the type of X is Items. Measured with dcc32 and
  dcc64 37.0: a descendant with a default property of its own and a class helper with one take the short form over without
  a message; behind a pointer and in a type parameter it does not compile (E2016). A function result, a procedural
  variable, an array element, an interface, a record and an overloaded default property read the same.
  `if not C then A else B` is `if C then B else A` when C is a Boolean: of a Variant with 5 both C and `not C` are true. }

interface

uses
  TreeSitter
  , DRagLint.Core.Interfaces
  , DRagLint.Core.Model
  , DRagLint.Lint.FixProof  // dl:ok circular-uses@ef83 -- REVIEWED 2026-12-28 STYLEFIX312: FixProof asks this unit from its implementation section, as one rule of its list
  ;

type
  /// <summary>What is known about a place.</summary>
  TStyleVerdict = (svSame, svNotProved, svOther);

/// <summary>Reads `X[I]` the same property as `X.Items[I]`?</summary>
/// <param name="AProof">The opened unit; its Why gets the reason.</param>
/// <param name="AFinding">A finding of explicit-default-property-reference.</param>
/// <returns>svSame when proved; svOther when the short form is known to mean something else or not to compile; svNotProved when a
/// type is not known.</returns>
/// <remarks>Reads AutofixStore and the libraries of SetFixProofLibraries.</remarks>
function DefaultIndexVerdict(var AProof: TProof; const AFinding: TLintFinding): TStyleVerdict;

/// <summary>Is the negated condition a Boolean, so that its opposite is the condition without the `not`?</summary>
/// <param name="AProof">The opened unit; its Why gets the reason.</param>
/// <param name="AFinding">A finding of negated-condition-with-else.</param>
/// <returns>True when proved, and where the `not` does not cover the whole condition: there the fixer says why it stays.</returns>
function NegationIsBoolean(var AProof: TProof; const AFinding: TLintFinding): Boolean;

/// <summary>The indexes a proof may ask: that of the project, then the platform libraries.</summary>
/// <param name="AProof">The opened unit.</param>
/// <returns>Without an index of the project only the libraries.</returns>
function StoresOf(const AProof: TProof): TArray<ISymbolStore>;

/// <summary>The type of a value.</summary>
/// <param name="AProof">The opened unit.</param>
/// <param name="AExpr">A name, a path, a call, an array element or P^.</param>
/// <param name="AType">Out: the type (NormType).</param>
/// <returns>False when it is not known.</returns>
function TypeOfValue(var AProof: TProof; const AExpr: TTSNode; out AType: string): Boolean;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , DRagLint.Core.DelphiName
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.FixScope
  , DRagLint.Lint.InReach
  , DRagLint.V312.SwapBranches
  ;

const
  OWNER_KINDS = [skClass, skInterface, skRecord];
  TYPE_KINDS  = OWNER_KINDS + [skTypeAlias, skEnum, skClassRef];
  MAX_DEPTH = 16;
  WORD_INDEXED = 'indexed';
  WORD_DEFAULT = 'default';
  BOOLEAN_TYPES: array[0..3] of string = ('boolean', 'bytebool', 'wordbool', 'longbool');

type
  { the default array property nearest to a type }
  TNearest = record
    Verdict: TStyleVerdict;
    ItemType: string;   { of svSame: its type, '' when two candidates differ }
    Foreign : Boolean;  { the types of the name are known, and none has the wanted owner }
  end;

  { the property that is asked for }
  TWanted = record
    Name : string;   { '' = any }
    Owner: string;   { the full name of the class the index bound it to, in lower case; '' when it is not bound }
  end;

function IsDefaultArray(const ASymbol: TSymbol): Boolean;
begin
  var Words: TArray<string>:= LowerCase(ASymbol.Directives).Split([' ', ',', ';']);
  Result:= (ASymbol.Kind = skProperty) and MatchStr(WORD_INDEXED, Words) and MatchStr(WORD_DEFAULT, Words);
end;

function StoresOf(const AProof: TProof): TArray<ISymbolStore>;
begin
  Result:= FixProofLibraries;
  if AProof.Store <> nil then Result:= [AProof.Store] + Result;
end;

{ Has a helper of the type AName a default array property? }
function HelperTakesOver(const AProof: TProof; const AName: string): Boolean;
begin
  Result:= False;
  for var St: ISymbolStore in StoresOf(AProof) do
    for var Edge: THelperEdge in St.FindHelpersOfType(AName) do
      for var Child: TSymbol in St.FindAllChildSymbols(Edge.HelperSymbolId) do
        if IsDefaultArray(Child) then Exit(True);
end;

function NearestOf(var AProof: TProof; const AType: string; const AWanted: TWanted; ADepth: Integer = 0): TNearest; forward;

{ What ASymbol itself declares. False: nothing, ask its ancestors. A wanted name '' takes any name. }
function OwnDefault(var AProof: TProof; const AStore: ISymbolStore; const ASymbol: TSymbol; const AWanted: TWanted; out ANearest: TNearest): Boolean;
begin
  ANearest:= Default(TNearest);
  if HelperTakesOver(AProof, ASymbol.Name) then
  begin
    AProof.Fail(Format('a helper of %s has a default property of its own', [ASymbol.Name]));
    ANearest.Verdict:= svOther;
    Exit(True);
  end;
  Result:= False;
  for var Child: TSymbol in AStore.FindAllChildSymbols(ASymbol.Id) do
  begin
    if not IsDefaultArray(Child) then Continue;
    if (AWanted.Name <> '') and not SameText(Child.Name, AWanted.Name) then
    begin
      AProof.Fail(Format('the default property of %s is %s', [ASymbol.Name, Child.Name]));
      ANearest.Verdict:= svOther;
      Exit(True);
    end;
    var Item: string:= NormType(Child.Signature);
    ANearest.ItemType:= if Result and (ANearest.ItemType <> Item) then '' else Item;
    Result:= True;
  end;
end;

function IsInterfaceName(const AName: string): Boolean;
begin
  Result:= (Length(AName) > 1) and (AName[1] = 'I') and CharInSet(AName[2], ['A'..'Z']);
end;

{ The answer for one declaration of the type: its own properties, then those of its ancestors, the nearest first. }
function NearestIn(var AProof: TProof; const AStore: ISymbolStore; const ASymbol: TSymbol; const AWanted: TWanted; ADepth: Integer): TNearest;
begin
  if OwnDefault(AProof, AStore, ASymbol, AWanted, Result) then Exit;
  for var A: TTypeAncestor in AStore.GetTransitiveAncestors(ASymbol.Id) do
  begin
    if A.SymbolId = 0 then
    begin
      { an interface a class implements gives it no property }
      if (ASymbol.Kind = skClass) and IsInterfaceName(A.Name) then Continue;
      Exit(NearestOf(AProof, NormType(A.Name), AWanted, ADepth + 1));
    end;
    var Up: TSymbol:= AStore.GetSymbolById(A.SymbolId);
    if (Up.Kind = ASymbol.Kind) and OwnDefault(AProof, AStore, Up, AWanted, Result) then Exit;
  end;
  AProof.Fail(Format('no default property of %s is known', [ASymbol.Name]));
  Result.Verdict:= svNotProved;
end;

{ Can ASymbol be the type, when the property was bound to a class? It is that class, or it descends from it. }
function CanOwn(const AStore: ISymbolStore; const ASymbol: TSymbol; const AWanted: TWanted): Boolean;
begin
  if (AWanted.Owner = '') or SameText(ASymbol.QualifiedName, AWanted.Owner) then Exit(True);
  Result:= False;
  for var A: TTypeAncestor in AStore.GetTransitiveAncestors(ASymbol.Id) do
    if (A.SymbolId = 0) or SameText(AStore.GetSymbolById(A.SymbolId).QualifiedName, AWanted.Owner) then Exit(True);
end;

{ the property the index binds the name AName to }
function WantedAt(var AProof: TProof; const AName: TTSNode): TWanted;
var
  S: TSymbol;
begin
  Result.Name := AProof.Txt(AName);
  Result.Owner:= '';
  if AProof.Symbol(AName, S) then Result.Owner:= S.QualifiedName
  else if AProof.FileId <> 0 then
  begin
    var R: TReference:= AProof.Store.FindReferenceAt(AProof.FileId, Integer(AName.StartPoint.Row) + 1, TAstParseCache.CharCol(AProof.Path, AName.StartPoint));
    if SameText(R.NameText, Result.Name) then Result.Owner:= R.ExternalTarget;
  end;
  Result.Owner:= LowerCase(Copy(Result.Owner, 1, Result.Owner.LastIndexOf('.')));
end;

{ The answer for a type name: of every declaration the unit can mean; they must agree. }
function NearestOf(var AProof: TProof; const AType: string; const AWanted: TWanted; ADepth: Integer): TNearest;
begin
  Result:= Default(TNearest);
  Result.Verdict:= svNotProved;
  if ADepth > MAX_DEPTH then Exit;
  var Known: Boolean:= False;
  for var St: ISymbolStore in StoresOf(AProof) do
  begin
    var Hits: TArray<TSymbol>:= St.FindSymbolsByNameOfKinds(LeafOf(AType), TYPE_KINDS);
    for var S: TSymbol in Hits do
    begin
      var One: TNearest:= Default(TNearest);
      One.Verdict:= svNotProved;
      if S.Kind = skTypeAlias then
      begin
        if SameText(S.Name, LeafOf(NormType(S.Signature))) then Continue;  { it stands for another type of this name, asked itself }
        One:= NearestOf(AProof, NormType(S.Signature), AWanted, ADepth + 1);
        if One.Foreign then Continue;  { an alias of the name for a type without the property }
      end
      else if S.Kind in OWNER_KINDS then
      begin
        { `TFoo = class;` ahead of the declaration has no members }
        if (S.EndLine <= S.StartLine) and (Length(Hits) > 1) and (St.FindAllChildSymbols(S.Id) = nil) then Continue;
        if not CanOwn(St, S, AWanted) then
        begin
          Result.Foreign:= not Known;
          Continue;
        end;
        { TList and TList<T> are two types }
        if (S.GenericParams <> '') and not AType.Contains('<') then Continue;
        One:= NearestIn(AProof, St, S, AWanted, ADepth);
      end;
      if (One.Verdict = svOther) and Known then
      begin
        AProof.Why:= Format('two types are named %s', [S.Name]);
        One.Verdict:= svNotProved;
      end;
      if One.Verdict <> svSame then Exit(One);
      if Known and (One.ItemType <> Result.ItemType) then One.ItemType:= '';
      Result:= One;
      Known:= True;
    end;
    if Known and ((St <> AProof.Store) or (InReach(St, AProof.FileId, Hits) <> nil)) then Exit;
  end;
end;

{ The pointer type of that name, `^` and its target; '' when two declarations differ or there is none. The name can come from a
  declaration in another unit, so the uses clause of the file cannot choose between them. }
function PointerNamed(const AProof: TProof; const AType: string): string;
begin
  Result:= '';
  for var St: ISymbolStore in StoresOf(AProof) do
    for var Alias: TSymbol in St.FindSymbolsByNameOfKinds(LeafOf(AType), [skTypeAlias]) do
    begin
      var Target: string:= NormType(Alias.Signature);
      if SameText(LeafOf(Target), LeafOf(AType)) then Continue;  { it stands for another type of this name, asked itself }
      if (Result <> '') and not SameText(Result, Target) then Exit('');
      Result:= Target;
    end;
end;

{ The type of the value N. False: not known. }
function TypeOfValue(var AProof: TProof; const AExpr: TTSNode; out AType: string): Boolean;  // dl:ok too-many-exit-points@6bcf -- REVIEWED 2026-12-28 STYLEFIX312: one guard clause per node kind
var
  S   : TSymbol    ;
  Kind: TSymbolKind;
begin
  AType:= '';
  var N: TTSNode:= Inner(AExpr);
  if N.IsNull then Exit(False);
  if MatchStr(N.NodeType, ['identifier', 'exprDot']) then
  begin
    var Leaf: TTSNode:= if N.NodeType = 'exprDot' then N.ChildByField('rhs') else N;
    if AProof.Symbol(Leaf, S) and (S.Kind in OWNER_KINDS) then { a class property }
    begin
      AType:= LowerCase(S.Name);
      Exit(True);
    end;
    Exit(Declared(AProof, N, AType, Kind));
  end;
  if N.NodeType = 'exprCall' then Exit(ValueType(AProof, N, AType));
  if (N.NodeType = 'exprUnary') and (N.ChildByField('operator').NodeType = 'kHat') then
  begin
    if not TypeOfValue(AProof, N.ChildByField('operand'), AType) then Exit(False);
    if not AType.StartsWith('^') then AType:= PointerNamed(AProof, AType);
    Result:= AType.StartsWith('^');
    AType:= Copy(AType, 2, MaxInt);
    Exit;
  end;
  if N.NodeType <> 'exprSubscript' then Exit(False);
  var Entity: TTSNode:= N.ChildByField('entity');
  if Entity.IsNull then Exit(False);
  var Named: TTSNode:= if Entity.NodeType = 'exprDot' then Entity.ChildByField('rhs') else Entity;
  { an array property: the index holds the type of one item }
  if (Named.NodeType = 'identifier') and AProof.Symbol(Named, S) and (S.Kind = skProperty) and ContainsText(S.Directives, WORD_INDEXED) then
  begin
    AType:= NormType(S.Signature);
    Exit(AType <> '');
  end;
  if not TypeOfValue(AProof, Entity, AType) then Exit(False);
  if BaseOf(AProof, AType) = 'array' then
  begin
    var Dims: Integer:= 0;
    var Args: TTSNode:= N.ChildByField('args');
    for var I: Integer:= 0 to Args.NamedChildCount - 1 do
      if Args.NamedChild(I).NodeType <> 'comment' then Inc(Dims);
    AType:= ElementType(AType, Dims);
    Exit(AType <> '');
  end;
  var Of_: TNearest:= NearestOf(AProof, AType, Default(TWanted));
  AType:= Of_.ItemType;
  Result:= (Of_.Verdict = svSame) and (AType <> '');
end;

function DefaultIndexVerdict(var AProof: TProof; const AFinding: TLintFinding): TStyleVerdict;  // dl:ok too-many-exit-points@d0d4 -- REVIEWED 2026-12-28 STYLEFIX312: each guard ends with its own reason
var
  Ty: string;
begin
  var Name: TTSNode:= NodeOfFinding(AProof, AFinding, 'identifier');
  if Name.IsNull or (Name.Parent.NodeType <> 'exprDot') then
  begin
    AProof.Fail('no object stands before the property, so there is nothing the index could follow (`inherited` needs the name)');
    Exit(svOther);
  end;
  if AProof.Store = nil then
  begin
    AProof.Fail('no index');
    Exit(svNotProved);
  end;
  var Receiver: TTSNode:= Name.Parent.ChildByField('lhs');
  if InWithBody(Name) then
  begin
    AProof.Fail(Format('%s stands inside a with statement', [AProof.Txt(Receiver)]));
    Exit(svNotProved);
  end;
  if not TypeOfValue(AProof, Receiver, Ty) then
  begin
    AProof.Fail(Format('the type of %s is not known', [AProof.Txt(Receiver)]));
    Exit(svNotProved);
  end;
  var Base: string:= BaseOf(AProof, Ty);
  if Base = 'pointer' then
  begin
    AProof.Fail(Format('%s is a pointer: `%0:s[...]` does not compile', [AProof.Txt(Receiver)]));
    Exit(svOther);
  end;
  if not MatchStr(Base, ['class', 'interface', 'record']) then
  begin
    AProof.Fail(Format('the type of %s (%s) is not known to be a class, an interface or a record', [AProof.Txt(Receiver), Ty]));
    Exit(svNotProved);
  end;
  Result:= NearestOf(AProof, Ty, WantedAt(AProof, Name)).Verdict;
  if Result = svNotProved then AProof.Fail(Format('the default property of %s is not known', [AProof.Txt(Receiver)]));
end;

{ Do all functions of the RTL and the Windows API with the name of this call give a Boolean, and can the name mean nothing else here? }
function RtlCallIsBoolean(const AProof: TProof; const AExpr: TTSNode): Boolean;
begin
  var Name: TTSNode:= if AExpr.NodeType = 'exprCall' then AExpr.ChildByField('entity') else AExpr;
  if Name.IsNull or (Name.NodeType <> 'identifier') or InWithBody(AExpr) then Exit(False);
  Result:= False;
  var OfResult: TNameRegEx:= TNameRegEx.Create('^(?:\(.*\))?\s*:\s*([^;()]+)');
  for var Lib: ISymbolStore in FixProofLibraries do
    for var S: TSymbol in Lib.FindSymbolsByNameOfKinds(AProof.Txt(Name), [skFunction]) do
    begin
      if S.Signature = '' then Continue;  { `function X; external ..` in the implementation: the declaration has a row of its own }
      var M: TMatch:= OfResult.Match(S.Signature);
      if not M.Success or not MatchStr(BaseOf(AProof, NormType(M.Groups[1].Value)), BOOLEAN_TYPES) then Exit(False);
      Result:= True;
    end;
  Result:= Result and IsRtlName(AProof.Store, AProof.FileId, FixProofLibraries, AProof.Txt(Name), [skFunction, skProcedure, skMethod, skVarDecl, skConstDecl]);
end;

{ Has AExpr a type with two values, of which `not` gives the other one? No Variant, and no operator of a record. }
function HasTwoValues(var AProof: TProof; const AExpr: TTSNode): Boolean;  // dl:ok too-many-exit-points@1c7f -- REVIEWED 2026-12-28 STYLEFIX312: one guard clause per node kind
var
  Ty: string;
begin
  var N: TTSNode:= Inner(AExpr);
  if N.IsNull then Exit(False);
  if (N.NodeType = 'exprUnary') and (N.ChildByField('operator').NodeType = 'kNot') then Exit(HasTwoValues(AProof, N.ChildByField('operand')));
  if N.NodeType = 'exprBinary' then
  begin
    if MatchStr(N.ChildByField('operator').NodeType, ['kAnd', 'kOr', 'kXor']) then
      Exit(HasTwoValues(AProof, N.ChildByField('lhs')) and HasTwoValues(AProof, N.ChildByField('rhs')));
    for var Side: string in ['lhs', 'rhs'] do
      if TypeOfValue(AProof, N.ChildByField(Side), Ty) and (BaseOf(AProof, Ty) = 'record') then
      begin
        AProof.Why:= Format('%s calls an operator of a record', [AProof.Txt(N)]);
        Exit(False);
      end;
    if IsBoolean(AProof, N) then Exit(True);
  end
  else if IsBoolean(AProof, N) or (TypeOfValue(AProof, N, Ty) and MatchStr(BaseOf(AProof, Ty), BOOLEAN_TYPES)) or RtlCallIsBoolean(AProof, N) then Exit(True);
  AProof.Why:= Format('the type of %s is not known to be a Boolean; of a Variant both the value and its negation can count as True', [AProof.Txt(N)]);
  Result:= False;
end;

function NegationIsBoolean(var AProof: TProof; const AFinding: TLintFinding): Boolean;
var
  Nots: Integer;
begin
  var Stmt: TTSNode:= NodeOfFinding(AProof, AFinding, 'ifElse');
  if Stmt.IsNull then Exit(AProof.Fail('the statement is not readable'));
  var Bare: TTSNode:= BehindNots(Stmt.ChildByField('condition'), Nots);
  Result:= (Nots = 0) or HasTwoValues(AProof, Bare);
end;

end.
