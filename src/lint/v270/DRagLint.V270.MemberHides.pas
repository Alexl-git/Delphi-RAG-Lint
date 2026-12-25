unit DRagLint.V270.MemberHides;

{ A field, class variable, constant, method or property that has the name of a member of an ancestor, or of the class a helper extends. Code that sees the
  ancestor type reaches the one, code that sees the descendant the other: two states where the author sees one.

  hides-ancestor-virtual owns the method that hides a VIRTUAL method; this rule leaves that shape to it. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a member that hides a visible member of an ancestor or of the class a helper extends.</summary>
  RULE_MEMBER_HIDES = 'member-hides-ancestor-member';

/// <summary>Finds members of the classes and helpers of a unit that hide a member of the same name.</summary>
/// <param name="AUnit">The parsed unit; needs a project index, silent without one.</param>
/// <returns>One finding per member, on its name; the message names the class that declares the hidden member. Silent for a member
/// marked reintroduce, override, overload, message or abstract (a new slot on purpose), a constructor or destructor, a property written without a type (it only
/// raises the visibility), a hidden member that is private in another unit or strict private, a hidden virtual method
/// (hides-ancestor-virtual) or overload, a function or property of another type or a method with other parameter types than
/// the hidden one (a typed Items or Add over a base collection), a property that only names inherited or overridden
/// accessors, a constant that repeats the hidden one (Limit = TBase.Limit), a field, variable, constant or property over a class method (UnitName), a method that implements a member of an interface of the
/// class (also of an interface no index knows), a published event handler (FormCreate(Sender: TObject) of an inherited form),
/// and an interposer class (TEdit = class(TEdit)).</returns>
/// <remarks>The ancestors come from the project index and the platform library (TClassChain). An ancestor name that stands for several
/// classes ends the chain.</remarks>
function CheckMemberHides(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.Core.Interfaces
  , DRagLint.V151.CMP.Support
  , DRagLint.V270.ClassChain
  ;

const
  N_PROC = 'declProc';
  N_PROP = 'declProp';
  N_FIELD = 'declField';
  N_CONST = 'declConst';
  { one declaration line of a class var or class const part: class var A, B: Integer; }
  STATIC_NODES: array[0..1] of string = ('declVar', N_CONST);
  N_IDENT = 'identifier';
  F_TYPE = 'type';
  F_NAME = 'name';
  COM_MEMBERS: array[0..2] of string = ('queryinterface', '_addref', '_release');
  EXEMPT_DIRECTIVES: array[0..4] of string = ('kOverride', 'kReintroduce', 'kOverload', 'kMessage', 'kAbstract');
  MEMBER_KINDS = [skField, skMethod, skProperty, skVarDecl, skConstDecl];
  MSG_HIDES = '%0:s %1:s hides the %2:s of the same name of %3:s: which one runs depends on the type of the reference';

type
  { One member as this unit writes it. }
  TMember = record
    Name: TTSNode;
    Decl: TTSNode;
    Kind: string;
  end;

function HasDirective(const AProc: TTSNode; const AKinds: array of string): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to AProc.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= AProc.NamedChild(I);
    if (LChild.NodeType = 'procAttribute') and (LChild.NamedChildCount > 0) and MatchStr(LChild.NamedChild(0).NodeType, AKinds) then Exit(True);
  end;
end;

function NewMember(const AName, ADecl: TTSNode; const AKind: string): TMember;
begin
  Result.Name:= AName;
  Result.Decl:= ADecl;
  Result.Kind:= AKind;
end;

{ `procedure FormCreate(Sender: TObject);` in the published part: the form designer writes the handler of an inherited form
  under the name the ancestor uses, and the form file binds each class to its own. }
function IsEventHandler(AUnit: TBugShapeUnit; const AProc: TTSNode): Boolean;
begin
  var LSection: TTSNode:= AProc.Parent;
  if (LSection.NodeType = 'declSection') and ShapeChild(LSection, 'kPublished').IsNull then Exit(False);
  var LArgs: TTSNode:= AProc.ChildByField('args');
  Result:= (not LArgs.IsNull) and StartsStr('(sender:tobject', AUnit.Key(LArgs));
end;

{ A method that may hide: no constructor, destructor, resolution clause (`function IFoo.Go = Go`) or exempt directive. }
function IsPlainMethod(const AProc: TTSNode): Boolean;
begin
  Result:= (AProc.ChildByField(F_NAME).NodeType = N_IDENT) and ShapeChild(AProc, 'kConstructor').IsNull
    and ShapeChild(AProc, 'kDestructor').IsNull and not HasDirective(AProc, EXEMPT_DIRECTIVES);
end;

{ The members of one class body that may hide another one; nested types are not entered. }
function MembersOf(const AScope: TTSNode): TArray<TMember>;
begin
  Result:= nil;
  for var I: Integer:= 0 to AScope.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= AScope.NamedChild(I);
    var LKind: string:= LChild.NodeType;
    if MatchStr(LKind, ['declSection', 'declVars', 'declConsts']) then Result:= Result + MembersOf(LChild)
    else if (LKind = N_FIELD) or MatchStr(LKind, STATIC_NODES) then
    begin
      { an attribute stands before the names ([Weak] FOwner), the type and the value, which can name another constant, after them }
      var LFirst: Integer:= 0;
      while (LFirst < LChild.NamedChildCount) and (LChild.NamedChild(LFirst).NodeType <> N_IDENT) do Inc(LFirst);
      for var J: Integer:= LFirst to LChild.NamedChildCount - 1 do
        if LChild.NamedChild(J).NodeType <> N_IDENT then Break
        else Result:= Result + [NewMember(LChild.NamedChild(J), LChild, if LKind = N_FIELD then 'Field' else if LKind = 'declVar' then 'Variable' else 'Constant')];
    end
    else if (LKind = N_PROC) and IsPlainMethod(LChild) then Result:= Result + [NewMember(LChild.ChildByField(F_NAME), LChild, 'Method')]
    else if (LKind = N_PROP) and not LChild.ChildByField(F_TYPE).IsNull then
      Result:= Result + [NewMember(LChild.ChildByField(F_NAME), LChild, 'Property')];
  end;
end;

{ The type behind the last colon of an index signature: `(I: Integer): string` -> string; '' for a procedure. }
function SignatureType(const ASymbol: TSymbol): string;
begin
  Result:= ASymbol.Signature.Trim;
  var LEnd: Integer:= LastDelimiter(')]', Result);
  if (ASymbol.Kind = skProperty) and (LEnd = 0) then Exit(Result.TrimLeft([':', ' ']));
  Result:= Copy(Result, LEnd + 1, MaxInt).Trim;
  Result:= if Result.StartsWith(':') then Copy(Result, 2, MaxInt).Trim else '';
end;

{ The parameter types of `(const A, B: T; C: U = 1)`, one per parameter: `t;t;u;`. }
function ParamTypes(const AText: string): string;
begin
  Result:= '';
  var LText: string:= AText.ToLower;
  var LFrom: Integer:= Pos('(', LText);
  var LTo: Integer:= LastDelimiter(')', LText);
  if (LFrom = 0) or (LTo < LFrom) then Exit;
  var LTypes: TArray<string>:= [];
  for var LGroup: string in Copy(LText, LFrom + 1, LTo - LFrom - 1).Split([';']) do
  begin
    var LColon: Integer:= Pos(':', LGroup + ':');
    var LType: string:= Copy(LGroup, LColon + 1, MaxInt);
    LType:= Copy(LType, 1, Pos('=', LType + '=') - 1).Replace(' ', '');
    LTypes:= LTypes + [LType + ';'];
    for var LChar: Char in Copy(LGroup, 1, LColon - 1) do
      if LChar = ',' then LTypes:= LTypes + [LType + ';'];
  end;
  Result:= string.Join('', LTypes);
end;

{ A function or a property of another type, or a method with other parameters, is a typed view of the hidden one and meant to be. }
function IsTypedView(AUnit: TBugShapeUnit; const AMember: TMember; const AHidden: TSymbol): Boolean;
begin
  if (AMember.Decl.NodeType = N_FIELD) or MatchStr(AMember.Decl.NodeType, STATIC_NODES) or (AHidden.Kind in [skField, skVarDecl, skConstDecl]) then Exit(False);
  if not SameText(AUnit.Key(AMember.Decl.ChildByField(F_TYPE)), SignatureType(AHidden).Replace(' ', '')) then Exit(True);
  if (AMember.Decl.NodeType = N_PROP) and (AHidden.Kind = skProperty) and (AMember.Decl.ChildByField('args').IsNull = ContainsText(AHidden.Directives, 'indexed')) then Exit(True);
  Result:= (AMember.Decl.NodeType = N_PROC) and (AHidden.Kind = skMethod)
    and (ParamTypes(AUnit.Text(AMember.Decl.ChildByField('args'))) <> ParamTypes(AHidden.Signature));
end;

{ True when a property reads or writes something this class declares itself. One that only names inherited accessors, or accessors
  this class overrides, is the inherited property again. }
function HasOwnAccessor(AUnit: TBugShapeUnit; const ABody, AProp: TTSNode): Boolean;

  function Declares(const AScope: TTSNode; const AName: string): Boolean;
  begin
    for var I: Integer:= 0 to AScope.NamedChildCount - 1 do
    begin
      var LChild: TTSNode:= AScope.NamedChild(I);
      if MatchStr(LChild.NodeType, ['declSection', 'declVars']) and Declares(LChild, AName) then Exit(True);
      if (LChild.NodeType = N_PROC) and (AUnit.Key(LChild.ChildByField(F_NAME)) = AName) then Exit(not HasDirective(LChild, ['kOverride']));
      if MatchStr(LChild.NodeType, [N_FIELD, 'declVar']) then
        for var J: Integer:= 0 to LChild.NamedChildCount - 1 do
          if (LChild.NamedChild(J).NodeType = N_IDENT) and (AUnit.Key(LChild.NamedChild(J)) = AName) then Exit(True);
    end;
    Result:= False;
  end;

begin
  Result:= False;
  for var LField: string in ['getter', 'setter'] do
  begin
    var LAccessor: TTSNode:= AProp.ChildByField(LField);
    if not LAccessor.IsNull and Declares(ABody, AUnit.Key(LAccessor)) then Exit(True);
  end;
end;

{ Limit = TBase.Limit: the constant hands the inherited value on. }
function RepeatsConstant(AUnit: TBugShapeUnit; const AMember: TMember): Boolean;
begin
  Result:= (AMember.Decl.NodeType = N_CONST) and EndsStr('.' + AUnit.Key(AMember.Name), AUnit.Key(AMember.Decl).TrimRight([';']));
end;

{ True when code in the unit of AUnit can name AHidden. }
function IsVisible(AUnit: TBugShapeUnit; const AClass: TChainClass; const AHidden: TSymbol): Boolean;
begin
  if not ContainsText(AHidden.Modifiers, 'private') then Exit(True);
  Result:= (AClass.Store = AUnit.Ctx.Store) and (AHidden.FileId = AUnit.Ctx.FileId) and not ContainsText(AHidden.Modifiers, 'strict');
end;

{ The nearest visible member of the chain that AMember hides; Id 0 when there is none or it is none of this rule's business. }
function HiddenBy(AUnit: TBugShapeUnit; const AMember: TMember; const AChain: TArray<TChainClass>; AInHelper: Boolean; out AOwner: string): TSymbol;
begin
  Result:= Default(TSymbol);
  AOwner:= '';
  var LName: string:= AUnit.Text(AMember.Name);
  for var LClass: TChainClass in AChain do
  begin
    var LHidden: TSymbol:= TClassChain.Member(LClass, LName);
    if (LHidden.Id = 0) or (LHidden.Kind not in MEMBER_KINDS) or not IsVisible(AUnit, LClass, LHidden) then Continue;
    if ContainsText(LHidden.Directives, 'overload') or ContainsText(LHidden.Modifiers, 'message') then Exit;
    if LHidden.IsVirtual and (AMember.Decl.NodeType = N_PROC) and not AInHelper then Exit;  { hides-ancestor-virtual does not read helpers }
    if LHidden.IsClassMethod and (AMember.Decl.NodeType <> N_PROC) then Exit; { a UnitName of its own beside TObject.UnitName }
    if IsTypedView(AUnit, AMember, LHidden) then Exit;
    AOwner:= LClass.Symbol.Name;
    Exit(LHidden);
  end;
end;

{ IFoo: the name of an interface by convention, for an ancestor no index resolved. }
function LooksLikeInterface(const AName: string): Boolean;
begin
  var LLeaf: string:= CmpLeaf(AName);
  Result:= (Length(LLeaf) > 1) and (LLeaf[1] = 'I') and CharInSet(LLeaf[2], ['A'..'Z']);
end;

{ True when an interface of the library declares the member, itself or through an ancestor; True also for an unknown interface. }
function LibraryInterfaceHas(const ALib: ISymbolStore; const AInterface, AName: string): Boolean;
begin
  if ALib = nil then Exit(True);
  var LKnown: Boolean:= False;
  for var LSymbol: TSymbol in ALib.FindSymbolsByNameAnyCase(CmpLeaf(AInterface)) do
  begin
    if LSymbol.Kind <> skInterface then Continue;
    LKnown:= True;
    if ALib.FindChildSymbolByName(LSymbol.Id, AName).Id > 0 then Exit(True);
    for var LAncestor: TTypeAncestor in ALib.GetTransitiveAncestors(LSymbol.Id) do
      if (LAncestor.SymbolId > 0) and (ALib.FindChildSymbolByName(LAncestor.SymbolId, AName).Id > 0) then Exit(True);
  end;
  Result:= not LKnown;
end;

{ True when an interface of the class declares the method: the class implements it again on purpose. An interface no index
  knows may declare it. }
function ImplementsInterface(AUnit: TBugShapeUnit; const AClass: TSymbol; const AName: string): Boolean;
begin
  if MatchText(AName, COM_MEMBERS) then Exit(True);
  var LStore: ISymbolStore:= AUnit.Ctx.Store;
  for var LAncestor: TTypeAncestor in LStore.GetTransitiveAncestors(AClass.Id) do
    if LAncestor.SymbolId > 0 then
    begin
      if SameText(LAncestor.Kind, 'interface') and (LStore.FindChildSymbolByName(LAncestor.SymbolId, AName).Id > 0) then Exit(True);
    end
    else if LooksLikeInterface(LAncestor.Name) and LibraryInterfaceHas(AUnit.Ctx.LibStore, LAncestor.Name, AName) then Exit(True);
  Result:= False;
end;

{ True for `TEdit = class(TEdit)`: the index cannot tell the class from the one it extends. }
function IsInterposer(const AClass: TSymbol; const AChain: TArray<TChainClass>): Boolean;
begin
  if SameText(CmpLeaf(Copy(AClass.Heritage, 1, Pos(',', AClass.Heritage + ',') - 1)), AClass.Name) then Exit(True);
  for var LClass: TChainClass in AChain do
    if SameText(LClass.Symbol.Name, AClass.Name) then Exit(True);
  Result:= False;
end;

{ The one class of that name this file declares; Id 0 for none or several. }
function OwnClass(AUnit: TBugShapeUnit; const AName: string): TSymbol;
begin
  Result:= Default(TSymbol);
  for var LSymbol: TSymbol in AUnit.Ctx.Store.FindSymbolsByNameAnyCase(AName) do
  begin
    if (LSymbol.Kind <> skClass) or (LSymbol.FileId <> AUnit.Ctx.FileId) or (LSymbol.EndLine <= LSymbol.StartLine) then Continue;
    if Result.Id > 0 then Exit(Default(TSymbol));
    Result:= LSymbol;
  end;
end;

{ Compares the members of one body with a chain; AClass has Id 0 for a helper. }
function CheckBody(AUnit: TBugShapeUnit; const ABody: TTSNode; const AClass: TSymbol; const AChain: TArray<TChainClass>): TArray<TLintFinding>;
var
  LOwner: string;
begin
  Result:= nil;
  if (AChain = nil) or ((AClass.Id > 0) and IsInterposer(AClass, AChain)) then Exit;
  for var LMember: TMember in MembersOf(ABody) do
  begin
    var LHidden: TSymbol:= HiddenBy(AUnit, LMember, AChain, AClass.Id = 0, LOwner);
    if (LHidden.Id = 0) or RepeatsConstant(AUnit, LMember) then Continue;
    var LName: string:= AUnit.Text(LMember.Name);
    if (LMember.Decl.NodeType = N_PROC) and (AClass.Id > 0)
      and (IsEventHandler(AUnit, LMember.Decl) or ImplementsInterface(AUnit, AClass, LName)) then Continue;
    if (LMember.Decl.NodeType = N_PROP) and not HasOwnAccessor(AUnit, ABody, LMember.Decl) then Continue;
    Result:= Result + [AUnit.Finding(RULE_MEMBER_HIDES, LMember.Name,
      Format(MSG_HIDES, [LMember.Kind, LName, LHidden.Kind.ToText, LOwner]))];
  end;
end;

{ The class a helper extends: the type reference after 'for' (a parent helper stands before it). }
function LastTypeRef(const AHelper: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  for var I: Integer:= 0 to AHelper.NamedChildCount - 1 do
    if AHelper.NamedChild(I).NodeType = 'typeref' then Result:= AHelper.NamedChild(I);
end;

function CheckMemberHides(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  if (AUnit.Ctx.Store = nil) or (AUnit.Ctx.FileId <= 0) then Exit;
  var LChains: TClassChain:= TClassChain.Make(AUnit.Ctx.Store, AUnit.Ctx.LibStore);
  for var LType: TTSNode in AUnit.Nodes('declType') do
  begin
    var LBody: TTSNode:= LType.ChildByField(F_TYPE);
    if LBody.IsNull then Continue;
    if LBody.NodeType = 'declHelper' then
      Result:= Result + CheckBody(AUnit, LBody, Default(TSymbol), LChains.Classes(AUnit.Text(LastTypeRef(LBody)), AUnit.Ctx.FileId))
    else
    begin
      LBody:= ShapeChild(LBody, 'declClass');
      if LBody.IsNull or ShapeChild(LBody, 'kClass').IsNull then Continue;
      var LClass: TSymbol:= OwnClass(AUnit, AUnit.ClassKey(LBody));
      if LClass.Id > 0 then Result:= Result + CheckBody(AUnit, LBody, LClass, LChains.Ancestors(LClass));
    end;
  end;
end;

end.
