unit DRagLint.V210.KeyRules;

{ Rules record-key-compared-as-bytes and mutable-dictionary-key: a TDictionary or THashSet made without a comparer. The RTL
  compares and hashes a record key byte by byte, even when the record declares Equal and GetHashCode; and it files an object
  under the hash the object had when it was added. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  , DRagLint.V210.RecordFacts
  ;

const
  /// <summary>Rule id: record key with a string, a ShortString or alignment holes, default comparer.</summary>
  RULE_RECORD_KEY = 'record-key-compared-as-bytes';
  /// <summary>Rule id: object key whose GetHashCode reads a field that can change.</summary>
  RULE_MUTABLE_KEY = 'mutable-dictionary-key';

/// <summary>Finds `TDictionary&lt;TRec, V&gt;.Create` (also TObjectDictionary, THashSet) where equal records have different
/// bytes.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <param name="ATypes">The type reader.</param>
/// <returns>One finding per constructor call. Silent when an argument may be a comparer, when the record type is not declared
/// in the project, and when the project installs GetRecCompareAddrs and the record has both Equal and GetHashCode.</returns>
function CheckRecordKey(AUnit: TBugShapeUnit; ATypes: TTypeFactReader): TArray<TLintFinding>;

/// <summary>Finds the same constructors with a class key whose GetHashCode reads a field assigned after construction.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <param name="ATypes">The type reader.</param>
/// <returns>One finding per constructor call. Silent when only constructors set the fields the hash reads.</returns>
function CheckMutableKey(AUnit: TBugShapeUnit; ATypes: TTypeFactReader): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.V151.CMP.Support
  ;

const
  CONTAINERS: array[0..2] of string = ('tdictionary', 'tobjectdictionary', 'thashset');
  ADVICE = '. Pass an IEqualityComparer<%s> to Create';
  MSG_TEXT = 'Keys of type %s are compared byte by byte, and %s holds only a pointer: a key with the same text is not found' + ADVICE;
  MSG_SHORT = 'Keys of type %s are compared byte by byte, including the unused characters of %s: an equal key may not be found' + ADVICE;
  MSG_HOLE = 'Keys of type %s are compared byte by byte, including %s: an equal key may not be found' + ADVICE;
  MSG_MUTABLE = '%s.GetHashCode reads %s, which can change while the object is a key: the entry is then not found again' + ADVICE;

type
  TKeyCheck = reference to function(const AType: string): string;

{ True when no argument can be a comparer or another collection: none, numbers, an ownership set. }
function DefaultComparer(AUnit: TBugShapeUnit; const ACall: TTSNode): Boolean;
begin
  Result:= True;
  for var I: Integer:= 0 to TBugShapeUnit.ArgCount(ACall) - 1 do
  begin
    var LArg: TTSNode:= TBugShapeUnit.Arg(ACall, I);
    Result:= Result and (MatchStr(LArg.NodeType, ['literalNumber', 'exprBrackets', 'kNil']) or AUnit.IsNumber(LArg));
  end;
end;

{ Key type of `TDictionary<K, V>.Create`; '' for any other expression. }
function KeyType(AUnit: TBugShapeUnit; const ADot: TTSNode): string;
begin
  Result:= '';
  if AUnit.Key(ADot.ChildByField('rhs')) <> 'create' then Exit;
  var LType: TTSNode:= ADot.ChildByField('lhs');
  if LType.IsNull or (LType.NodeType <> 'exprTpl') then Exit;
  var LText: string:= AUnit.Key(LType);
  if not MatchStr(CmpLeaf(LText.Substring(0, LText.IndexOf('<'))), CONTAINERS) then Exit;
  for var I: Integer:= 0 to LType.NamedChildCount - 1 do
    if LType.NamedChild(I).NodeType = 'typeref' then Exit(CmpLeaf(AUnit.Text(LType.NamedChild(I))));
end;

function CheckSites(AUnit: TBugShapeUnit; ATypes: TTypeFactReader; const ARule: string; const ACheck: TKeyCheck): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LSite: TTSNode in NodesBelow(ATypes.Root, 'exprDot') do
  begin
    var LKey: string:= KeyType(AUnit, LSite);
    if (LKey = '') or ((LSite.Parent.NodeType = 'exprCall') and not DefaultComparer(AUnit, LSite.Parent)) then Continue;
    var LMessage: string:= ACheck(LKey);
    if LMessage <> '' then Result:= Result + [AUnit.Finding(ARule, LSite, LMessage)];
  end;
end;

{ True when the program may have switched the RTL to the record's own operators. }
function OperatorsMayBeUsed(AUnit: TBugShapeUnit): Boolean;
begin
  Result:= (AUnit.Ctx.Store = nil) or MatchStr('getreccompareaddrs', AUnit.Ctx.Store.GetReferencedNamesLower);
end;

function CheckRecordKey(AUnit: TBugShapeUnit; ATypes: TTypeFactReader): TArray<TLintFinding>;
begin
  Result:= CheckSites(AUnit, ATypes, RULE_RECORD_KEY,
    function(const AType: string): string
    begin
      var LFacts: TRecordFacts:= ATypes.RecordOf(AType);
      Result:= '';
      if (not LFacts.Found) or (LFacts.HasEquality and OperatorsMayBeUsed(AUnit)) then Exit;
      if LFacts.TextField <> '' then Result:= Format(MSG_TEXT, [AType, LFacts.TextField, AType])
      else if LFacts.ShortField <> '' then Result:= Format(MSG_SHORT, [AType, LFacts.ShortField, AType])
      else if LFacts.Hole <> '' then Result:= Format(MSG_HOLE, [AType, LFacts.Hole, AType]);
    end);
end;

function CheckMutableKey(AUnit: TBugShapeUnit; ATypes: TTypeFactReader): TArray<TLintFinding>;
begin
  Result:= CheckSites(AUnit, ATypes, RULE_MUTABLE_KEY,
    function(const AType: string): string
    begin
      var LField: string:= ATypes.MutableHashField(AType);
      Result:= if LField = '' then '' else Format(MSG_MUTABLE, [AType, LField, AType]);
    end);
end;

end.
