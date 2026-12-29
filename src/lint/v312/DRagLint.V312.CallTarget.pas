unit DRagLint.V312.CallTarget;  // dl:ok cycle-participant-unit@6170 -- REVIEWED 2026-12-29 EMPTYARGS312: Autofix, FixProof and the proofs of single rules are one group; every way back is an implementation-section uses

{ EMPTYARGS312: where the value of a call goes, for the fix of empty-argument-list.
  `CreateTask(TWorker.Create(), 'x')` with one overload for a method reference and one for an interface compiles; without the `()` the
  compiler also reads the constructor as a method, and finds no overload (E2250, dcc32 37.0). So the `()` goes only where no
  declaration that can receive the value takes a routine. }

interface

uses
  TreeSitter
  , DRagLint.Lint.FixProof
  ;

/// <summary>Does a call without arguments keep its meaning when its `()` goes?</summary>
/// <param name="AProof">The opened unit; its Why gets the reason.</param>
/// <param name="ACall">The call, an exprCall with an empty argument list.</param>
/// <returns>True for a statement, a raise, the object before a dot, and a value whose target or parameter is known to take no
/// routine in any overload; also for a call that is neither inherited nor Create: it has no fix.</returns>
/// <remarks>Reads AutofixStore and the libraries of SetFixProofLibraries. A target that is not known gives False.</remarks>
function EmptyListMayGo(var AProof: TProof; const ACall: TTSNode): Boolean;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , DRagLint.Core.DelphiName
  , DRagLint.Core.Interfaces
  , DRagLint.Core.Model
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V312.StyleProof  // dl:ok circular-uses@0592 -- REVIEWED 2026-12-29 EMPTYARGS312: FixProof asks this unit from its implementation section, as one rule of its list
  ;

const
  OWNER_KINDS   = [skClass, skInterface, skRecord];
  TYPE_KINDS    = OWNER_KINDS + [skTypeAlias, skEnum, skClassRef];
  CALLEE_KINDS  = [skProcedure, skFunction, skMethod, skConstructor];
  MAX_DEPTH     = 16;
  { what BaseOf answers for a type that can hold, or be made from, a routine; '' = not known }
  ROUTINE_BASES: array[0..6] of string = ('', 'routine', 'array', 'record', 'set', 'variant', 'olevariant');

type
  TRoutineUse = (ruNever, ruTakes, ruUnknown);

  { a declaration the call can mean, and the class it stands in (Id 0 for a plain routine) }
  TCandidate = record
    Routine: TSymbol;
    Owner  : TSymbol;
  end;

{ Can a value of the type be a routine? Every declaration of the name counts: the type may be written in another unit. }
function UseOfType(var AProof: TProof; const AType: string; ADepth: Integer = 0): TRoutineUse;
begin
  var Base: string:= BaseOf(AProof, AType);
  if Base = 'routine' then Exit(ruTakes);
  if (ADepth > MAX_DEPTH) or MatchStr(Base, ROUTINE_BASES) then Exit(ruUnknown);
  Result:= ruNever;
  if (Base = AType) or AType.StartsWith('^') then Exit;
  for var St: ISymbolStore in StoresOf(AProof) do
    for var S: TSymbol in St.FindSymbolsByNameOfKinds(LeafOf(AType), TYPE_KINDS) do
    begin
      if S.Kind = skRecord then Exit(ruUnknown);
      if (S.Kind <> skTypeAlias) or SameText(LeafOf(NormType(S.Signature)), LeafOf(AType)) then Continue;
      Result:= UseOfType(AProof, NormType(S.Signature), ADepth + 1);
      if Result <> ruNever then Exit;
    end;
end;

{ The parameter list of a signature, one text for each group: `A, B: Integer`. }
function ParamGroups(const ASignature: string): TArray<string>;
begin
  Result:= nil;
  if not ASignature.StartsWith('(') then Exit;
  var Depth: Integer:= 0;
  var From: Integer:= 1;
  var Quoted: Boolean:= False;
  for var I: Integer:= 1 to Length(ASignature) do
  begin
    if ASignature[I] = '''' then Quoted:= not Quoted;
    if Quoted then Continue;
    if CharInSet(ASignature[I], ['(', '[']) then Inc(Depth)
    else if CharInSet(ASignature[I], [')', ']']) then Dec(Depth);
    if (Depth = 0) or ((Depth = 1) and (ASignature[I] = ';')) then
    begin
      Result:= Result + [Copy(ASignature, From + 1, I - From - 1)];
      From:= I;
    end;
    if Depth = 0 then Exit;
  end;
end;

{ The type of the parameter AIndex, 0-based, as written. False: the routine has no such parameter. '' for one without a type. }
function ParamType(const ASignature: string; AIndex: Integer; out AType: string): Boolean;
begin
  AType:= '';
  var Left: Integer:= AIndex;
  for var Group: string in ParamGroups(ASignature) do
  begin
    var Colon: Integer:= Group.IndexOf(':');
    var Names: string:= if Colon < 0 then Group else Group.Substring(0, Colon);
    if Names.Trim = '' then Continue;
    Dec(Left, Length(Names.Split([','])));
    if Left >= 0 then Continue;
    if Colon >= 0 then AType:= Group.Substring(Colon + 1).Split(['='])[0].Trim;
    Exit(True);
  end;
  Result:= False;
end;

{ Adds AName and every ancestor to ANames, through all indexes. False when an ancestor is in none of them. }
function AddFamily(const AProof: TProof; const AName: string; var ANames: TArray<string>; ADepth: Integer = 0): Boolean;
begin
  if MatchText(AName, ANames) then Exit(True);
  if ADepth > MAX_DEPTH then Exit(False);
  ANames:= ANames + [AName];
  Result:= MatchText(AName, ['TObject', 'IInterface', 'IUnknown']);
  for var St: ISymbolStore in StoresOf(AProof) do
    for var S: TSymbol in St.FindSymbolsByNameOfKinds(AName, OWNER_KINDS) do
    begin
      Result:= True;
      for var A: TTypeAncestor in St.GetTransitiveAncestors(S.Id) do
      begin
        var Up: string:= LeafOf(if A.ResolvedName <> '' then A.ResolvedName else A.Name);
        { an interface that a class implements gives it no method }
        if not AddFamily(AProof, Up, ANames, ADepth + 1) and not ((S.Kind = skClass) and (A.Ordinal > 0)) then Exit(False);
      end;
    end;
end;

function DescendsFrom(const AStore: ISymbolStore; const AClass: TSymbol; const AName: string): Boolean;
begin
  Result:= False;
  for var A: TTypeAncestor in AStore.GetTransitiveAncestors(AClass.Id) do
    if SameText(LeafOf(A.Name), AName) or A.MatchesName(AName) then Exit(True);
end;

{ The routine the index binds the called name to. False: not bound. }
function BoundTo(const AProof: TProof; const AName: TTSNode; out ACallee: TCandidate): Boolean;
begin
  ACallee:= Default(TCandidate);
  if AProof.Symbol(AName, ACallee.Routine) then
  begin
    ACallee.Owner:= AProof.Store.GetSymbolById(ACallee.Routine.ParentId);
    Exit(True);
  end;
  if (AProof.Store = nil) or (AProof.FileId = 0) then Exit(False);
  var R: TReference:= AProof.Store.FindReferenceAt(AProof.FileId, Integer(AName.StartPoint.Row) + 1, TAstParseCache.CharCol(AProof.Path, AName.StartPoint));
  if not SameText(R.NameText, AProof.Txt(AName)) or (R.ExternalTarget = '') then Exit(False);
  for var Lib: ISymbolStore in FixProofLibraries do
    for var S: TSymbol in Lib.FindSymbolsByQualifiedName(R.ExternalTarget) do
    begin
      ACallee.Routine:= S;
      ACallee.Owner  := Lib.GetSymbolById(S.ParentId);
      Exit(True);
    end;
  Result:= False;
end;

{ Every declaration the call can choose from: of a method those of its class, the ancestors, the descendants and their helpers; of a plain
  routine all of the name. False: a class of the family is not indexed. }
function Overloads(const AProof: TProof; const ACallee: TCandidate; out AAll: TArray<TCandidate>): Boolean;
var
  Family: TArray<string>;
  One   : TCandidate;
begin
  AAll:= nil;
  Family:= nil;
  var IsMember: Boolean:= ACallee.Owner.Kind in OWNER_KINDS;
  if IsMember and not AddFamily(AProof, ACallee.Owner.Name, Family) then Exit(False);
  for var St: ISymbolStore in StoresOf(AProof) do
  begin
    var Helpers: TArray<Int64>:= nil;
    for var Name: string in Family do
      for var Edge: THelperEdge in St.FindHelpersOfType(Name) do Helpers:= Helpers + [Edge.HelperSymbolId];
    for var S: TSymbol in St.FindSymbolsByNameOfKinds(ACallee.Routine.Name, CALLEE_KINDS) do
    begin
      One.Routine:= S;
      One.Owner  := St.GetSymbolById(S.ParentId);
      if (One.Owner.Kind in OWNER_KINDS) <> IsMember then Continue;
      var Fits: Boolean:= not IsMember or MatchText(One.Owner.Name, Family) or DescendsFrom(St, One.Owner, ACallee.Owner.Name);
      for var Id: Int64 in Helpers do Fits:= Fits or (Id = One.Owner.Id);
      if Fits then AAll:= AAll + [One];
    end;
  end;
  Result:= AAll <> nil;
end;

{ Is AType a type parameter of the routine or of its class? }
function IsTypeParam(const ACandidate: TCandidate; const AType: string): Boolean;
begin
  Result:= TNameRegEx.IsMatch(AType, '^\w+$')
    and TNameRegEx.IsMatch(ACandidate.Routine.GenericParams + ';' + ACandidate.Owner.GenericParams, '\b' + AType + '\b', [roIgnoreCase]);
end;

{ Is no overload of AName ready to take a routine as its argument AIndex? }
function ArgumentIsValue(var AProof: TProof; const AName: TTSNode; AIndex: Integer): Boolean;
var
  Callee: TCandidate;
  All   : TArray<TCandidate>;
  Ty    : string;
begin
  var Text: string:= AProof.Txt(AName);
  if InWithBody(AName) or not BoundTo(AProof, AName, Callee) or not Overloads(AProof, Callee, All) then
    Exit(AProof.Fail(Format('the parameters of %s are not known', [Text])));
  Result:= False;
  for var One: TCandidate in All do
  begin
    if not ParamType(One.Routine.Signature, AIndex, Ty) then Continue;
    var Use: TRoutineUse:= if IsTypeParam(One, Ty) then ruUnknown else UseOfType(AProof, NormType(Ty));
    if Use = ruTakes then Exit(AProof.Fail(Format('%s can take a method reference (%s)', [Text, Ty])));
    if Use = ruUnknown then Exit(AProof.Fail(Format('the type of a parameter of %s is not known (%s)', [Text, Ty])));
    Result:= True;
  end;
  if not Result then AProof.Fail(Format('the parameters of %s are not known', [Text]));
end;

{ Is AType, of the target AName, no type for a routine? }
function TargetIsValue(var AProof: TProof; const AName, AType: string): Boolean;
begin
  var Use: TRoutineUse:= UseOfType(AProof, AType);
  Result:= Use = ruNever;
  if Use = ruTakes then AProof.Fail(AName + ' can take a method reference');
  if Use = ruUnknown then AProof.Fail(Format('the type of %s is not known', [AName]));
end;

function AssignedIsValue(var AProof: TProof; const ATarget: TTSNode): Boolean;
var
  Ty: string;
begin
  if ATarget.NodeType = 'varAssignDef' then
  begin
    var Kind: TTSNode:= ATarget.ChildByField('type');
    { without a type the variable gets the one of the object }
    Exit(Kind.IsNull or TargetIsValue(AProof, 'the variable', NormType(AProof.Txt(Kind))));
  end;
  if InWithBody(ATarget) or not TypeOfValue(AProof, ATarget, Ty) then
    Exit(AProof.Fail(Format('the type of %s is not known', [AProof.Txt(ATarget)])));
  Result:= TargetIsValue(AProof, AProof.Txt(ATarget), Ty);
end;

function EmptyListMayGo(var AProof: TProof; const ACall: TTSNode): Boolean;  // dl:ok too-many-exit-points@230d -- REVIEWED 2026-12-29 EMPTYARGS312: one guard clause per place a value can go
var
  Ty: string;
begin
  if ACall.IsNull then Exit(AProof.Fail('the call is not readable'));
  var Named: TTSNode:= ACall.ChildByField('entity');
  if Named.NodeType = 'exprDot' then Named:= Named.ChildByField('rhs');
  if not SameText(AProof.Txt(Named), 'Create') and (Named.NodeType <> 'inherited') then Exit(True);
  var N: TTSNode:= ACall;
  while N.Parent.NodeType = 'exprParens' do N:= N.Parent;
  var Up: TTSNode:= N.Parent;
  if MatchStr(Up.NodeType, ['statement', 'raise', 'exprDot']) then Exit(True);
  if (Up.NodeType = 'exprBinary') and MatchStr(Up.ChildByField('operator').NodeType, ['kAs', 'kIs']) then Exit(True);
  if Up.NodeType = 'assignment' then Exit(AssignedIsValue(AProof, Up.ChildByField('lhs')));
  if (Up.NodeType <> 'exprArgs') or (Up.Parent.NodeType <> 'exprCall') then Exit(AProof.Fail('it is not known what takes the value of the call'));
  var Callee: TTSNode:= Up.Parent.ChildByField('entity');
  if (Callee.NodeType = 'identifier') and SameText(AProof.Txt(Callee), 'Exit') then
    Exit((AProof.ResultType(N, Ty) and TargetIsValue(AProof, 'the result', Ty)) or AProof.Fail('the type of the result is not known'));
  if Callee.NodeType = 'exprDot' then Callee:= Callee.ChildByField('rhs');
  if Callee.NodeType <> 'identifier' then Exit(AProof.Fail('it is not known what takes the value of the call'));
  var Index: Integer:= 0;
  for var I: Integer:= 0 to Up.NamedChildCount - 1 do
    if (Up.NamedChild(I).EndByte <= N.StartByte) and (Up.NamedChild(I).NodeType <> 'comment') then Inc(Index);
  Result:= ArgumentIsValue(AProof, Callee, Index);
end;

end.
