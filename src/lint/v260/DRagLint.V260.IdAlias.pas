unit DRagLint.V260.IdAlias;

{ Rule type-alias-not-distinct. `TPlanID = TSystID;` over an integer or string type: values of the two ids mix without a
  message from the compiler, `TPlanID = type TSystID;` keeps them apart for var parameters, overloads and RTTI. The alias is
  followed to its base through the unit, then the project index, then the library index. An alias of a record, class, enum,
  set or pointer stays silent: there is nothing to mix up, and `type X` would break the assignments it is written for. So
  does a re-export under the same name (`TPrePlan = MSCTYPES.TPrePlan`), a direct name for a built-in type (`TID = Integer`)
  and an alias whose base is not known. }

interface

uses
  System.SysUtils
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a plain alias of another integer or string type.</summary>
  RULE_TYPE_ALIAS_NOT_DISTINCT = 'type-alias-not-distinct';

/// <summary>Finds type declarations that are a plain second name of a named type whose base is an integer or string type.</summary>
/// <param name="ACtx">File context; its two stores are asked for the types the unit does not declare. Both may be nil.</param>
/// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
/// <param name="ARoot">Root node of the unit's parse tree.</param>
/// <returns>One finding per declaration, on the declaration; nil when none. Without an index only aliases of types of the
/// same unit are followed.</returns>
function CheckTypeAlias(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;

implementation

uses
  DRagLint.Lint.InReach,
  System.StrUtils
  , System.Generics.Collections
  , DRagLint.Core.Interfaces
  , DRagLint.V151.CMP.Support
  ;

const
  { an alias chain longer than this is a cycle in a broken source }
  MAX_ALIAS_STEPS = 8;
  DISTINCT_PREFIX = 'type ';
  ID_BASES: array[0..18] of string = ('integer', 'cardinal', 'int64', 'uint64', 'nativeint', 'nativeuint', 'byte', 'word',
    'smallint', 'shortint', 'longint', 'longword', 'fixedint', 'fixeduint', 'string', 'ansistring', 'widestring',
    'unicodestring', 'rawbytestring');
  OTHER_BASES: array[0..13] of string = ('single', 'double', 'extended', 'currency', 'boolean', 'char', 'ansichar', 'widechar',
    'pointer', 'tdatetime', 'tdate', 'ttime', 'variant', 'olevariant');
  MSG_ALIAS = 'This type is only an alias of the other type, so the two are interchangeable; write = type X for a distinct type.';

type
  { Follows a type name to the built-in type under it. }
  TAliasBase = record
  strict private
    FCtx  : TV151FileCtx;
    FLocal: TDictionary<string, string>;
    class function StoredTarget(const AStore: ISymbolStore; AFileId: Int64; const AName: string; out ATarget: string): Boolean; static;
  public
    constructor Create(const ACtx: TV151FileCtx; ALocal: TDictionary<string, string>);
    function IsIdType(const AName: string): Boolean;
  end;

constructor TAliasBase.Create(const ACtx: TV151FileCtx; ALocal: TDictionary<string, string>);
begin
  FCtx:= ACtx;
  FLocal:= ALocal;
end;

{ The target of the alias AName in one index. False when the index has no type of that name; '' when a type of that name is
  something else than an alias, or two aliases of that name differ. }
class function TAliasBase.StoredTarget(const AStore: ISymbolStore; AFileId: Int64; const AName: string; out ATarget: string): Boolean;
begin
  Result:= False;
  ATarget:= '';
  if not Assigned(AStore) then Exit;
  for var LSymbol: TSymbol in TypesMeant(AStore, AFileId, AName) do
  begin
    if LSymbol.Kind in [skClass, skRecord, skInterface, skEnum, skForm] then
    begin
      ATarget:= '';
      Exit(True);
    end;
    if LSymbol.Kind <> skTypeAlias then Continue;
    var LTarget: string:= LSymbol.Signature.Trim.ToLower;
    if LTarget.StartsWith(DISTINCT_PREFIX) then LTarget:= LTarget.Substring(DISTINCT_PREFIX.Length).Trim;
    LTarget:= CmpLeaf(LTarget);
    { `TId = uIds.TId` says nothing: the declaration it repeats is another row }
    if LTarget = AName then Continue;
    if Result and (LTarget <> ATarget) then
    begin
      ATarget:= '';
      Exit;
    end;
    ATarget:= LTarget;
    Result:= True;
  end;
end;

function TAliasBase.IsIdType(const AName: string): Boolean;
begin
  var LName: string:= AName;
  for var LStep: Integer:= 1 to MAX_ALIAS_STEPS do
  begin
    if MatchStr(LName, ID_BASES) then Exit(True);
    if (LName = '') or MatchStr(LName, OTHER_BASES) then Exit(False);
    var LNext: string;
    if not FLocal.TryGetValue(LName, LNext) and not StoredTarget(FCtx.Store, FCtx.FileId, LName, LNext)
        and not StoredTarget(FCtx.LibStore, 0, LName, LNext) then Exit(False);
    LName:= LNext;
  end;
  Result:= False;
end;

{ The lowercase leaf name a declaration is an alias of, also through `type X`; '' for every other type. }
function TargetOf(const ASrc: TBytes; const ADecl: TTSNode; out ADistinct: Boolean): string;
begin
  Result:= '';
  ADistinct:= False;
  { in `TA = type TB` both the keyword and the type node carry the field name `type` }
  var LType: TTSNode:= Default(TTSNode);
  for var I: Integer:= 0 to ADecl.ChildCount - 1 do
    if ADecl.Child(I).NodeType = 'kType' then ADistinct:= True
    else if ADecl.Child(I).NodeType = 'type' then LType:= ADecl.Child(I);
  if LType.IsNull or (LType.NamedChildCount = 0) then Exit;
  var LRef: TTSNode:= LType.NamedChild(LType.NamedChildCount - 1);
  if LRef.NodeType = 'declString' then Exit('string');
  if (LRef.NodeType <> 'typeref') or (LRef.NamedChildCount <> 1) then Exit;
  if not MatchStr(LRef.NamedChild(0).NodeType, ['identifier', 'typerefDot']) then Exit;
  Result:= CmpLeaf(CmpLow(ASrc, LRef));
end;

function CheckTypeAlias(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
var
  LDistinct: Boolean;
begin
  Result:= nil;
  var LLocal: TDictionary<string, string>:= TDictionary<string, string>.Create;
  var LDecls: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CmpCollect(ARoot, 'declType', LDecls);
    for var LDecl: TTSNode in LDecls do
    begin
      { a re-export under the same name is answered by the unit it comes from }
      var LName: string:= CmpLow(ASrc, LDecl.ChildByField('name'));
      var LTarget: string:= TargetOf(ASrc, LDecl, LDistinct);
      if LTarget <> LName then LLocal.AddOrSetValue(LName, LTarget);
    end;
    var LBase: TAliasBase:= TAliasBase.Create(ACtx, LLocal);
    for var LDecl: TTSNode in LDecls do
    begin
      var LTarget: string:= TargetOf(ASrc, LDecl, LDistinct);
      if LDistinct or (LTarget = '') or (LTarget = CmpLow(ASrc, LDecl.ChildByField('name'))) then Continue;
      if MatchStr(LTarget, ID_BASES) or not LBase.IsIdType(LTarget) then Continue;
      Result:= Result + [CmpFinding(ACtx.Path, RULE_TYPE_ALIAS_NOT_DISTINCT, 'hint', MSG_ALIAS, LDecl, LDecl)];
    end;
  finally
    LLocal.Free;
    LDecls.Free;
  end;
end;

end.
