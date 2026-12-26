unit DRagLint.V210.EmptyMessage;

{ raise EFoo.Create(''): the user, the log and the handler get an exception that says nothing. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: an exception raised with an empty message.</summary>
  RULE_EXCEPTION_EMPTY_MESSAGE = 'exception-empty-message';

/// <summary>Finds `raise EFoo.Create('')` and `raise EFoo.CreateFmt('', ..)`.</summary>
/// <param name="AUnit">The parsed unit; an index proves more exception classes, it is not required.</param>
/// <returns>One finding per raise. Silent for EAbort and its descendants (silent on purpose), for a class with a
/// constructor of its own, and for a class whose ancestry is unknown.</returns>
function CheckEmptyMessage(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  DRagLint.Lint.InReach,
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.RefTypeRules
  , DRagLint.V151.CMP.Support
  ;

const
  ROOT_EXCEPTION = 'Exception';
  SILENT_EXCEPTION = 'EAbort';
  CTOR_NAME = 'Create';
  MAX_DEPTH = 20;
  { Exception classes of the RTL that inherit Create(Msg) unchanged. }
  PLAIN_CLASSES: array[0..18] of string = ('exception', 'eargumentexception', 'eargumentnilexception', 'eargumentoutofrangeexception',
    'einvalidop', 'einvalidopexception', 'einvalidoperation', 'enotsupportedexception', 'enotimplemented', 'econverterror',
    'elisterror', 'einvalidcast', 'erangeerror', 'edatabaseerror', 'estreamerror', 'ecomponenterror', 'eparsererror',
    'eassertionfailed', 'eoserror');
  MSG_NO_TEXT = '%s is raised without a message: whoever sees or logs it learns nothing. Say what went wrong';

{ The declClass node of a class declared in this unit; a null node when there is none, or more than one. }
function ClassInUnit(AUnit: TBugShapeUnit; const AClass: string): TTSNode;
begin
  Result:= Default(TTSNode);
  for var LClass: TTSNode in AUnit.Nodes('declClass') do
  begin
    if AUnit.ClassKey(LClass) <> AClass then Continue;
    if not Result.IsNull then Exit(Default(TTSNode));
    Result:= LClass;
  end;
end;

function DeclaresConstructor(const AScope: TTSNode): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to AScope.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= AScope.NamedChild(I);
    if (LChild.NodeType = 'kConstructor') or (MatchStr(LChild.NodeType, ['declSection', 'declProc']) and DeclaresConstructor(LChild)) then
      Exit(True);
  end;
end;

{ First ancestor written in a class heading, lower case; '' for a plain `class`. }
function ParentOf(AUnit: TBugShapeUnit; const AClass: TTSNode): string;
begin
  Result:= '';
  for var I: Integer:= 0 to AClass.NamedChildCount - 1 do
    if AClass.NamedChild(I).NodeType = 'typeref' then Exit(CmpLeaf(AUnit.Key(AClass.NamedChild(I))));
end;

{ The index's answer: a descendant of Exception, not of EAbort, without a constructor of its own on the way up. }
function IsPlainInIndex(AUnit: TBugShapeUnit; const AClass: string): Boolean;
begin
  Result:= False;
  var LStore: ISymbolStore:= AUnit.Ctx.Store;
  if (LStore = nil) or (not AUnit.Reader.Ready) or (AUnit.Reader.Descends(AClass, ROOT_EXCEPTION) <> tdYes)
    or (AUnit.Reader.Descends(AClass, SILENT_EXCEPTION) <> tdNo) then Exit;
  var LFound: TArray<TSymbol>:= InReach(LStore, AUnit.Ctx.FileId, LStore.FindSymbolsByNameOfKinds(AClass, [skClass]));
  if (Length(LFound) <> 1) or (LStore.FindChildSymbolByName(LFound[0].Id, CTOR_NAME).Id <> 0) then Exit;
  for var LAncestor: TTypeAncestor in LStore.GetTransitiveAncestors(LFound[0].Id) do
  begin
    if MatchText(CmpLeaf(LAncestor.Name), PLAIN_CLASSES) then Exit(True);
    if (LAncestor.SymbolId = 0) or (LStore.FindChildSymbolByName(LAncestor.SymbolId, CTOR_NAME).Id <> 0) then Exit;
  end;
end;

{ True when AClass.Create('') is proven to be Exception.Create with an empty message. }
function IsPlainException(AUnit: TBugShapeUnit; const AClass: string): Boolean;
begin
  var LName: string:= AClass;
  for var I: Integer:= 1 to MAX_DEPTH do
  begin
    if MatchStr(LName, PLAIN_CLASSES) then Exit(True);
    var LClass: TTSNode:= ClassInUnit(AUnit, LName);
    if LClass.IsNull then Break;
    if DeclaresConstructor(LClass) then Exit(False);
    LName:= ParentOf(AUnit, LClass);
  end;
  Result:= (LName <> '') and IsPlainInIndex(AUnit, LName);
end;

function CheckEmptyMessage(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LRaise: TTSNode in AUnit.Nodes('raise') do
  begin
    var LCall: TTSNode:= TBugShapeUnit.RaisedCall(LRaise);
    if LCall.IsNull then Continue;
    var LEntity: TTSNode:= LCall.ChildByField('entity');
    var LCtor: string:= AUnit.Key(LEntity.ChildByField('rhs'));
    if not (((LCtor = 'create') and (TBugShapeUnit.ArgCount(LCall) = 1)) or (LCtor = 'createfmt')) then Continue;
    if AUnit.Text(TBugShapeUnit.Strip(TBugShapeUnit.Arg(LCall, 0))) <> '''''' then Continue;
    var LClass: TTSNode:= LEntity.ChildByField('lhs');
    if IsPlainException(AUnit, CmpLeaf(AUnit.Key(LClass))) then
      Result:= Result + [AUnit.Finding(RULE_EXCEPTION_EMPTY_MESSAGE, LRaise, Format(MSG_NO_TEXT, [AUnit.Text(LClass)]))];
  end;
end;

end.
