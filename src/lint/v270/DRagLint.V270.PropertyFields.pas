unit DRagLint.V270.PropertyFields;

{ `property Width: Integer read FWidth write FHeight;`: what is written is never what is read. Both accessors must be
  fields of the class; the finding needs evidence that the pair is a slip and not a design (a pending value, a cached
  one): the field of the other direction belongs to another property. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a property that reads one field and writes another.</summary>
  RULE_PROPERTY_FIELD_MISMATCH = 'property-reads-other-field';

/// <summary>Finds properties whose read and write fields differ where one of the two belongs to another property.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per property, on the property. A field belongs to another property when that property of the same
/// class reads it or is named after it (FHeight and Height). Silent when an accessor is a method, when a field is not
/// declared in the class itself, when no other property owns either field, and when two properties share the same pair.</returns>
/// <remarks>Needs no index.</remarks>
function CheckPropertyFields(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  ;

const
  FIELD_PREFIX = 'f';
  MSG_MISMATCH = 'Property %0:s reads %1:s but writes %2:s, and %3:s belongs to property %4:s: a value written to %0:s is never read back';

type
  TPropFields = record
    Node  : TTSNode;
    Name  : string;
    Getter: string;
    Setter: string;
  end;

{ Collects the field names and the field-backed properties of one class; nested types are not entered. }
procedure Collect(AUnit: TBugShapeUnit; const AScope: TTSNode; AFields: TDictionary<string, Boolean>; var AProps: TArray<TPropFields>);
var
  LProp: TPropFields;
begin
  for var I: Integer:= 0 to AScope.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= AScope.NamedChild(I);
    var LKind: string:= LChild.NodeType;
    if (LKind = 'declSection') or (LKind = 'declVars') or (LKind = 'declClassVars') then Collect(AUnit, LChild, AFields, AProps)
    else if (LKind = 'declField') or (LKind = 'declVar') then
    begin
      for var J: Integer:= 0 to LChild.NamedChildCount - 1 do
        if LChild.NamedChild(J).NodeType = 'identifier' then AFields.AddOrSetValue(AUnit.Key(LChild.NamedChild(J)), True);
    end
    else if LKind = 'declProp' then
    begin
      LProp.Node:= LChild;
      LProp.Name:= AUnit.Key(LChild.ChildByField('name'));
      LProp.Getter:= AUnit.Key(LChild.ChildByField('getter'));
      LProp.Setter:= AUnit.Key(LChild.ChildByField('setter'));
      AProps:= AProps + [LProp];
    end;
  end;
end;

{ The other property AField belongs to; '' when there is none. }
function OwnerOf(AUnit: TBugShapeUnit; const AProps: TArray<TPropFields>; const ASelf: TPropFields; const AField: string): string;
begin
  Result:= '';
  if AField = FIELD_PREFIX + ASelf.Name then Exit;
  for var LProp: TPropFields in AProps do
  begin
    if LProp.Name = ASelf.Name then Continue;
    { the same crossed pair twice is a decision, not a slip }
    if (LProp.Getter = ASelf.Getter) and (LProp.Setter = ASelf.Setter) then Exit('');
    if (LProp.Getter = AField) or (AField = FIELD_PREFIX + LProp.Name) then Result:= AUnit.Text(LProp.Node.ChildByField('name'));
  end;
end;

function CheckPropertyFields(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LClass: TTSNode in AUnit.Nodes('declClass') do
  begin
    var LProps: TArray<TPropFields>:= nil;
    var LFields: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      Collect(AUnit, LClass, LFields, LProps);
      for var LProp: TPropFields in LProps do
      begin
        if (LProp.Getter = LProp.Setter) or not LFields.ContainsKey(LProp.Getter) or not LFields.ContainsKey(LProp.Setter) then Continue;
        var LField: string:= 'setter';
        var LOwner: string:= OwnerOf(AUnit, LProps, LProp, LProp.Setter);
        if LOwner = '' then
        begin
          LField:= 'getter';
          LOwner:= OwnerOf(AUnit, LProps, LProp, LProp.Getter);
        end;
        if LOwner <> '' then
          Result:= Result + [AUnit.Finding(RULE_PROPERTY_FIELD_MISMATCH, LProp.Node, Format(MSG_MISMATCH,
            [AUnit.Text(LProp.Node.ChildByField('name')), AUnit.Text(LProp.Node.ChildByField('getter')),
             AUnit.Text(LProp.Node.ChildByField('setter')), AUnit.Text(LProp.Node.ChildByField(LField)), LOwner]))];
      end;
    finally
      LFields.Free;
    end;
  end;
end;

end.
