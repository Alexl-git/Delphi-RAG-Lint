unit DRagLint.V260.EqualsOverload;

{ `function Equals(const AOther: TFoo): Boolean;` in a class, without an override of Equals(TObject) beside it, is a
  new overload, not the override the author meant: TList.Contains, TDictionary, IndexOf and every other RTL caller go
  through Equals(TObject) and never reach it. A typed Equals marked reintroduce is a deliberate API method (the author named the hiding) and is not reported. A class that lists IEquatable<T> is exempt: the typed Equals is the
  interface method there and the generic comparers do call it. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a typed Equals(T) in a class with no override of Equals(TObject).</summary>
  RULE_EQUALS_OVERLOAD_NOT_OVERRIDE = 'equals-overload-not-override';

/// <summary>Finds a class method named Equals with one parameter whose type is a class other than TObject, in a class that declares no
/// `override` of Equals(TObject), does not list IEquatable and is not marked `reintroduce`.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per such declaration, on the method header. Needs an index: silent without one, and silent when the
/// parameter type is an interface, a record or a type the index cannot prove to be a class (an interface method of the same name
/// is implemented, not overloaded). Records, interfaces and class declarations that
/// list IEquatable<T> are not looked at; an `Equals` with two parameters (a static comparer) is silent.</returns>
/// <remarks>Sibling of equals-without-gethashcode. Default OFF.</remarks>
function CheckEqualsOverload(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.V151.CMP.Support
  , DRagLint.Lint.RefTypeRules
  ;

const
  N_IDENT = 'identifier';
  N_DECL_CLASS = 'declClass';
  N_DECL_SECTION = 'declSection';
  N_DECL_PROC = 'declProc';
  N_DECL_ARG = 'declArg';
  EQUALS_NAME = 'equals';
  ROOT_TYPE = 'tobject';
  ROOT_CLASS = 'TObject';
  EQUATABLE = 'iequatable';
  HEAD_CHARS = 40;
  MSG_OVERLOAD = '%0:s.Equals(%1:s) is a new overload, not an override: the RTL calls Equals(TObject) and never reaches it. ' +
    'Declare `function Equals(Obj: TObject): Boolean; override;`';

type
  TEqualsDecl = record
    Header: TTSNode;
    TypeName: string;   // the single parameter type as written, '' when the header has not exactly one parameter
    Overrides: Boolean;
    Reintroduced: Boolean;
  end;

{ True when AProc carries the directive AKind (kOverride, kReintroduce). }
function HasDirective(const AProc: TTSNode; const AKind: string): Boolean;
begin
  for var I: Integer:= 0 to AProc.NamedChildCount - 1 do
    if (AProc.NamedChild(I).NodeType = 'procAttribute') and (AProc.NamedChild(I).NamedChildCount > 0)
        and (AProc.NamedChild(I).NamedChild(0).NodeType = AKind) then Exit(True);
  Result:= False;
end;

{ The type text of the only parameter of AHeader, '' when there is none or more than one. }
function OnlyParamType(AUnit: TBugShapeUnit; const AHeader: TTSNode): string;
begin
  Result:= '';
  var LCount: Integer:= 0;
  var LArgs: TTSNode:= AHeader.ChildByField('args');
  if LArgs.IsNull then Exit;
  for var I: Integer:= 0 to LArgs.NamedChildCount - 1 do
  begin
    var LArg: TTSNode:= LArgs.NamedChild(I);
    if LArg.NodeType <> N_DECL_ARG then Continue;
    for var J: Integer:= 0 to LArg.NamedChildCount - 1 do
      if LArg.NamedChild(J).NodeType = N_IDENT then
      begin
        Inc(LCount);
        Result:= AUnit.Text(LArg.ChildByField('type'));
      end;
  end;
  if LCount <> 1 then Result:= '';
end;

{ Collects the Equals declarations written directly in AScope (a class or one of its sections). }
procedure CollectEquals(AUnit: TBugShapeUnit; const AScope: TTSNode; var ADecls: TArray<TEqualsDecl>);
begin
  for var I: Integer:= 0 to AScope.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= AScope.NamedChild(I);
    if LChild.NodeType = N_DECL_SECTION then CollectEquals(AUnit, LChild, ADecls)
    else if (LChild.NodeType = N_DECL_PROC) and (AUnit.Key(LChild.ChildByField('name')) = EQUALS_NAME) then
    begin
      var LDecl: TEqualsDecl;
      LDecl.Header:= LChild;
      LDecl.TypeName:= OnlyParamType(AUnit, LChild);
      LDecl.Overrides:= HasDirective(LChild, 'kOverride');
      LDecl.Reintroduced:= HasDirective(LChild, 'kReintroduce');
      ADecls:= ADecls + [LDecl];
    end;
  end;
end;

{ A declClass node also holds records and helpers; none of them inherits Equals(TObject) from a class chain. }
function IsRecord(AUnit: TBugShapeUnit; const AClass: TTSNode): Boolean;
begin
  var LHead: string:= LowerCase(Trim(Copy(AUnit.Text(AClass), 1, HEAD_CHARS)));
  Result:= StartsStr('record', LHead) or StartsStr('packed record', LHead) or StartsStr('class helper', LHead);
end;

function CheckEqualsOverload(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  if not AUnit.Reader.Ready then Exit;
  for var LClass: TTSNode in AUnit.Nodes(N_DECL_CLASS) do
  begin
    var LDecls: TArray<TEqualsDecl>:= nil;
    CollectEquals(AUnit, LClass, LDecls);
    if (Length(LDecls) = 0) or IsRecord(AUnit, LClass) or ContainsText(AUnit.Text(LClass), EQUATABLE) then Continue;
    var LHasOverride: Boolean:= False;
    for var LDecl: TEqualsDecl in LDecls do
      if LDecl.Overrides then LHasOverride:= True;
    for var LDecl: TEqualsDecl in LDecls do
      if (LDecl.TypeName <> '') and not LHasOverride and not LDecl.Reintroduced and (CmpLeaf(Trim(LDecl.TypeName)).ToLower <> ROOT_TYPE)
          and (AUnit.Reader.Descends(CmpLeaf(Trim(LDecl.TypeName)), ROOT_CLASS) = tdYes) then  // dl:ok side-effect-in-short-circuit@ca5f -- REVIEWED 2026-12-24 INTFP26: Reader is the unit's lazily created class reader and Ready was asked above, so a skipped call changes nothing
        Result:= Result + [AUnit.Finding(RULE_EQUALS_OVERLOAD_NOT_OVERRIDE, LDecl.Header,
          Format(MSG_OVERLOAD, [AUnit.ClassKey(LClass), Trim(LDecl.TypeName)]))];
  end;
end;

end.
