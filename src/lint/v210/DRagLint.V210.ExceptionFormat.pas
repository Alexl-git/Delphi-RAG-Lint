unit DRagLint.V210.ExceptionFormat;

{ Rule exception-create-format. `raise E.Create(Format(M, A))` is what E.CreateFmt(M, A) does. }

interface

uses
  DRagLint.V210.BugShape.Support
  , DRagLint.V210.Modern.Support // dl:unit DRagLint.V210.Modern.Support accepted -- the shared category / severity consts of this rule family are declared once there
  ;

const
  /// <summary>Rule id: an exception text built with Format inside Create.</summary>
  RULE_EXCEPTION_CREATE_FORMAT = 'exception-create-format';

/// <summary>Finds raised exceptions whose text is a Format call.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One hit per raise, always with a replacement. Silent when the class is not proven to take its Create from
/// Exception: a Create of its own would be skipped by CreateFmt. Also silent for Format with its own format settings.</returns>
function CheckExceptionFormat(AUnit: TBugShapeUnit): TArray<TModernHit>;

implementation

uses
  DRagLint.Lint.InReach,
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.RefTypeRules
  , DRagLint.V151.CMP.Support
  ;

const
  ROOT_CLASS = 'exception';
  CREATE_NAME = 'Create';
  F_ENTITY = 'entity';
  N_CALL = 'exprCall';
  FORMAT_ARGS = 2;
  MAX_CLASS_DEPTH = 16;
  { RTL classes that add no constructor to Exception }
  PLAIN_CLASSES: array[0..20] of string = (ROOT_CLASS, 'eargumentexception', 'eargumentoutofrangeexception', 'eargumentnilexception',
    'enotsupportedexception', 'elisterror', 'einvalidopexception', 'eabort', 'eoutofmemory', 'eintoverflow', 'erangeerror',
    'edivbyzero', 'einvalidop', 'einvalidcast', 'econverterror', 'eaccessviolation', 'eoserror', 'enotimplemented',
    'eassertionfailed', 'eabstracterror', 'eoperationcancelled');
  MSG = '%s.Create(Format(..)) is %0:s.CreateFmt(..)';

type
  TVerdict = (vUnknown, vOwnCreate, vPlain);

{ The class declaration ALowName in this unit; a null node when there is none. }
function ClassHere(AUnit: TBugShapeUnit; const ALowName: string): TTSNode;
begin
  for var LDecl: TTSNode in AUnit.Nodes('declType') do
    if AUnit.Key(LDecl.NamedChild(0)) = ALowName then
      for var LClass: TTSNode in AUnit.Nodes('declClass') do
        if (LClass.StartByte >= LDecl.StartByte) and (LClass.EndByte <= LDecl.EndByte) then Exit(LClass);
  Result:= Default(TTSNode);
end;

{ The first ancestor a class declaration names, lower case; '' when it names none. }
function AncestorOf(AUnit: TBugShapeUnit; const AClass: TTSNode): string;
begin
  for var LPart: TTSNode in TModern.Parts(AClass) do
    if LPart.NodeType = 'typeref' then Exit(CmpLeaf(AUnit.Key(LPart)));
  Result:= '';
end;

{ Reads the class from this unit, up to a known RTL class. }
function FromUnit(AUnit: TBugShapeUnit; const AClass: string): TVerdict;
begin
  var LName: string:= AClass;
  for var I: Integer:= 1 to MAX_CLASS_DEPTH do
  begin
    var LClass: TTSNode:= ClassHere(AUnit, LName);
    if LClass.IsNull then Exit(if MatchStr(LName, PLAIN_CLASSES) then vPlain else vUnknown);
    if TModern.HasNode(LClass, ['kConstructor', 'pp']) then Exit(vOwnCreate);
    LName:= AncestorOf(AUnit, LClass);
  end;
  Result:= vUnknown;
end;

{ Reads the class from the project index: no class between it and a known RTL class may declare a Create. }
function FromIndex(AUnit: TBugShapeUnit; const AClass: string): TVerdict;
begin
  Result:= vUnknown;
  var LStore: ISymbolStore:= AUnit.Ctx.Store;
  if (LStore = nil) or (AUnit.Reader.Descends(AClass, 'Exception') <> tdYes) then Exit;
  var LClassId: Int64:= ClassInReach(LStore, AClass, AUnit.Ctx.FileId).Id;
  if LClassId = 0 then Exit;
  var LOwnCreate: Boolean:= LStore.FindChildSymbolByName(LClassId, CREATE_NAME).Id <> 0;
  for var LAncestor: TTypeAncestor in LStore.GetTransitiveAncestors(LClassId) do
  begin
    if LOwnCreate then Exit(vOwnCreate);
    if MatchText(CmpLeaf(LAncestor.Name), PLAIN_CLASSES) then Exit(vPlain);
    if LAncestor.SymbolId = 0 then Exit;
    LOwnCreate:= LStore.FindChildSymbolByName(LAncestor.SymbolId, CREATE_NAME).Id <> 0;
  end;
end;

{ The Format call that is the only argument of ACreate; a null node for anything else. }
function FormatArgument(AUnit: TBugShapeUnit; const ACreate: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  if (ACreate.NodeType <> N_CALL) or not SameText(TModern.CalledName(AUnit, ACreate), CREATE_NAME) or (TBugShapeUnit.ArgCount(ACreate) <> 1)
      or (ACreate.ChildByField(F_ENTITY).NodeType <> 'exprDot') then Exit;
  var LFormat: TTSNode:= TBugShapeUnit.Arg(ACreate, 0);
  if (LFormat.NodeType = N_CALL) and (TBugShapeUnit.ArgCount(LFormat) = FORMAT_ARGS)
      and MatchStr(AUnit.Key(LFormat.ChildByField(F_ENTITY)), ['format', 'system.sysutils.format', 'sysutils.format']) then Result:= LFormat;
end;

function CheckExceptionFormat(AUnit: TBugShapeUnit): TArray<TModernHit>;
begin
  Result:= nil;
  for var LRaise: TTSNode in AUnit.Nodes('raise') do
  begin
    var LParts: TArray<TTSNode>:= TModern.Parts(LRaise);
    if Length(LParts) < 2 then Continue;
    var LCreate: TTSNode:= LParts[1];
    var LFormat: TTSNode:= FormatArgument(AUnit, LCreate);
    if LFormat.IsNull then Continue;
    var LClassText: string:= AUnit.Text(LCreate.ChildByField(F_ENTITY).ChildByField('lhs'));
    var LClass: string:= CmpLeaf(LClassText.ToLower);
    var LVerdict: TVerdict:= FromUnit(AUnit, LClass);
    if LVerdict = vUnknown then LVerdict:= FromIndex(AUnit, LClass);
    if LVerdict <> vPlain then Continue;
    var LHit: TModernHit:= TModern.Hit(AUnit, RULE_EXCEPTION_CREATE_FORMAT, MODERN_SEVERITY, LCreate, Format(MSG, [LClassText]));
    TModern.Replace(LHit, LCreate, Format('%s.CreateFmt(%s, %s)',
      [LClassText, AUnit.Text(TBugShapeUnit.Arg(LFormat, 0)), AUnit.Text(TBugShapeUnit.Arg(LFormat, 1))]));
    Result:= Result + [LHit];
  end;
end;

end.
