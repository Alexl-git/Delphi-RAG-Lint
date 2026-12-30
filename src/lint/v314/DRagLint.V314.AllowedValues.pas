unit DRagLint.V314.AllowedValues;

{ drag-lint 2.14, rule schema-value-not-in-check: what a CHECK or a value list of the field repository lets into a column, and
  the literals and combo box items that are not among it. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Interfaces
  , DRagLint.Core.Model
  , DRagLint.FieldRepo.SchemaFactsEx
  , DRagLint.V314.ColumnWrites
  ;

const
  RULE_NOT_IN_CHECK = 'schema-value-not-in-check';

/// <summary>The literals that the CHECK or the value list of their column does not allow.</summary>
/// <param name="AFacts">The repository facts.</param>
/// <param name="AWrites">What the unit or its form stores.</param>
/// <param name="AOut">Receives the findings.</param>
procedure CheckStoredValues(const AFacts: ISchemaFacts; const AWrites: TArray<TColumnWrite>; const AOut: TList<TLintFinding>);

/// <summary>The combo boxes of all forms that offer a value their column does not allow.</summary>
/// <param name="AStore">The project index.</param>
/// <param name="AFacts">The repository facts.</param>
/// <param name="AOut">Receives one finding per combo box or grid column.</param>
procedure CheckComboItems(const AStore: ISymbolStore; const AFacts: ISchemaFacts; const AOut: TList<TLintFinding>);

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Math
  , System.RegularExpressions
  , DRagLint.Core.NameRegEx
  , FireDAC.Comp.Client
  , DRagLint.Storage.SQLite
  , DRagLint.V154.SCHEMA.Support
  , DRagLint.V164.RepoFacts
  , DRagLint.V314.SqlLiterals
  ;

const
  DOMAIN_VALUE = 'VALUE';
  CASELESS_MARK = '_CI';
  MOST_SHOWN = 6;
  LIST_SEP = ', ';
  { enum-ord-out-of-domain looks at these }
  ORDINAL_ACCESSORS: array[0..2] of string = ('asinteger', 'aslargeint', 'aslongword');
  PROP_ITEMS = 'Items.Strings';
  PROP_CX_ITEMS = 'Properties.Items.Strings';
  PROP_CX_IMAGE_ITEMS = 'Properties.Items';
  CX_COMBO = 'TcxComboBoxProperties';
  CX_IMAGE_COMBO = 'TcxImageComboBoxProperties';
  IMAGE_COMBO_MARK = 'ImageComboBox';
  COMBO_CLASS = '^T\w*DB\w*ComboBox$';
  KIND_TEXT = 'string';
  VALUE_TRUE = 'True';
  SQL_ITEMS = 'SELECT i.value_text, i.value_kind, i.start_line, i.start_col, i.end_line, i.end_col FROM dfm_properties p JOIN dfm_properties i ON i.file_id = p.file_id AND i.parent = p.ordinal ' +
    'WHERE p.file_id = %d AND p.start_line = %d AND p.start_col = %d AND p.name = ''%s'' COLLATE NOCASE ORDER BY i.ordinal';
  SQL_IMAGE_ITEMS = 'SELECT v.value_text, v.value_kind, v.start_line, v.start_col, v.end_line, v.end_col FROM dfm_properties p JOIN dfm_properties i ON i.file_id = p.file_id AND i.parent = p.ordinal ' +
    'JOIN dfm_properties v ON v.file_id = i.file_id AND v.parent = i.ordinal AND v.name = ''Value'' ' +
    'WHERE p.file_id = %d AND p.start_line = %d AND p.start_col = %d AND p.name = ''%s'' COLLATE NOCASE ORDER BY v.ordinal';

  { columns of both queries }
  C_TEXT = 0;
  C_KIND = 1;
  C_LINE = 2;
  C_COL = 3;
  C_END_LINE = 4;
  C_END_COL = 5;

type
  { The values one CHECK or value list allows. }
  TAllowed = record
    Values: TArray<TSqlLiteral>;
    Origin: string;
  end;

{ ---- the allowed values ---- }

function EnumList(const AFacts: ISchemaFacts; const AFact: TSchemaColumn): TArray<TAllowed>;
begin
  Result:= nil;
  if (AFact.EnumType = '') or (AFact.Group <> scgNumber) then Exit;
  var LAllowed: TAllowed:= Default(TAllowed);
  LAllowed.Origin:= 'the value list of ' + AFact.EnumType;
  for var LCode: Integer in AFacts.EnumCodesOf(AFact.EnumType) do LAllowed.Values:= LAllowed.Values + [SqlLiteral(slkNumber, LCode.ToString)];
  if LAllowed.Values <> nil then Result:= [LAllowed];
end;

{ Every list that restricts the column; a value must be in all of them. AEnums: the value list of an enumeration counts, too. }
function ListsOf(const AFacts: ISchemaFacts; const AFact: TSchemaColumn; AEnums: Boolean): TArray<TAllowed>;
begin
  Result:= nil;
  var LAllowed: TAllowed;
  if CheckValues(AFact.DomainCheck, DOMAIN_VALUE, LAllowed.Values) then
  begin
    LAllowed.Origin:= 'the CHECK of domain ' + AFact.DomainName;
    Result:= [LAllowed];
  end;
  for var LCheck: string in AFacts.ChecksOf(AFact.Table) do
  begin
    if not CheckValues(LCheck, AFact.Column, LAllowed.Values) then Continue;
    LAllowed.Origin:= 'a CHECK of ' + AFact.Table;
    Result:= Result + [LAllowed];
  end;
  if AEnums and (Result = nil) then Result:= EnumList(AFacts, AFact);
end;

{ Text as Firebird compares it: blanks at the end do not count. }
function SameTexts(const AFact: TSchemaColumn; const AOne, ATwo: string): Boolean;
begin
  Result:= if AFact.Collation.Contains(CASELESS_MARK) then SameText(AOne.TrimRight, ATwo.TrimRight) else AOne.TrimRight = ATwo.TrimRight;
end;

{ The value is certainly none of the list; False also when the two cannot be compared. }
function IsMissing(const AFact: TSchemaColumn; const AValue: TSqlLiteral; const AList: TArray<TSqlLiteral>): Boolean;
begin
  Result:= False;
  var LNumber: Double:= 0;
  if not (AValue.Kind in [slkText, slkNumber]) or not (AFact.Group in [scgText, scgNumber]) then Exit;
  if (AFact.Group = scgNumber) and not LiteralNumber(AValue, LNumber) then Exit;
  for var LItem: TSqlLiteral in AList do
  begin
    var LAllowed: Double;
    if AFact.Group = scgText then
    begin
      if (LItem.Kind <> slkText) or SameTexts(AFact, LItem.Text, AValue.Text) then Exit;
    end
    else if not LiteralNumber(LItem, LAllowed) or SameValue(LAllowed, LNumber) then Exit;
  end;
  Result:= True;
end;

function ShownList(const AValues: TArray<TSqlLiteral>): string;
begin
  var LParts: TArray<string>:= nil;
  for var LValue: TSqlLiteral in AValues do
  begin
    if Length(LParts) < MOST_SHOWN then LParts:= LParts + [LValue.Shown];
  end;
  Result:= string.Join(LIST_SEP, LParts);
  if Length(AValues) > MOST_SHOWN then Result:= Format('%s and %d more', [Result, Length(AValues) - MOST_SHOWN]);
end;

{ What lists the allowed values and which they are; '' when the value is allowed or nothing certain is known. }
function RefusedBecause(const AFacts: ISchemaFacts; const AFact: TSchemaColumn; const AValue: TSqlLiteral; AEnums: Boolean): string;
begin
  Result:= '';
  for var LList: TAllowed in ListsOf(AFacts, AFact, AEnums) do
  begin
    if IsMissing(AFact, AValue, LList.Values) then Exit(Format('%s allows %s', [LList.Origin, ShownList(LList.Values)]));
  end;
end;

{ ---- literals ---- }

procedure CheckStoredValues(const AFacts: ISchemaFacts; const AWrites: TArray<TColumnWrite>; const AOut: TList<TLintFinding>);
begin
  for var LWrite: TColumnWrite in AWrites do
  begin
    var LInCode: Boolean:= LWrite.Way in [cwField, cwParam];
    { FireDAC can store '' as NULL, and that is allowed }
    if LInCode and (LWrite.Value.Text = '') then Continue;
    var LEnums: Boolean:= True;
    if LInCode then LEnums:= not MatchStr(LWrite.Field.Accessor, ORDINAL_ACCESSORS);
    var LWhy: string:= RefusedBecause(AFacts, LWrite.Fact, LWrite.Value, LEnums);
    if (LWhy = '') or Excepted(AFacts, RULE_NOT_IN_CHECK, LWrite.Dataset, LWrite.Fact.Table, LWrite.Fact.Column) or not LWrite.IsSure then Continue;
    AOut.Add(FindingAt(RULE_NOT_IN_CHECK, Format('%s gets %s, but %s (field repository): the database refuses the row',
      [LWrite.Name, LWrite.Value.Shown, LWhy]), LWrite.Path, LWrite.Line, LWrite.Col, LWrite.EndCol));
  end;
end;

{ ---- combo boxes ---- }

type
  { A combo box or a combo box column, and what it is bound to. }
  TCombo = record
    Form   : IRepoForm;
    Comp   : TRepoDfmComponent;
    Items  : TRepoDfmProp;
    Image  : Boolean;     // the items carry a value of their own
    Dataset: string;
    Field  : string;
    Table  : string;
  end;

function FirstValue(const AComp: TRepoDfmComponent; const ANames: array of string): string;
begin
  Result:= '';
  for var LName: string in ANames do
  begin
    if Result = '' then Result:= AComp.Value(LName);
  end;
end;

{ The persistent field behind the combo box is read-only, or code checks or translates what it gets. }
function FieldTakesOver(const ACombo: TCombo): Boolean;
begin
  Result:= False;
  for var LField: TRepoDfmComponent in ACombo.Form.Components do
  begin
    if (LField.Role <> rdrField) or not SameText(LField.ParentName, ACombo.Dataset) then Continue;
    if SameText(LField.Value('FieldName'), ACombo.Field) then
      Exit((FirstValue(LField, ['OnSetText', 'OnValidate']) <> '') or SameText(LField.Value('ReadOnly'), VALUE_TRUE));
  end;
end;

{ The user cannot pick a value here, or code checks or translates it. }
function IsNoInput(const ACombo: TCombo): Boolean;
begin
  Result:= SameText(FirstValue(ACombo.Comp, ['ReadOnly', 'Properties.ReadOnly']), VALUE_TRUE) or
    SameText(ACombo.Comp.Value('Options.Editing'), 'False') or
    (FirstValue(ACombo.Comp, ['OnValidate', 'Properties.OnValidate']) <> '') or FieldTakesOver(ACombo);
end;

{ A grid column with a combo box editor. }
function BindColumn(var ACombo: TCombo): Boolean;
begin
  var LEditor: string:= ACombo.Comp.Value('PropertiesClassName');
  ACombo.Image:= SameText(LEditor, CX_IMAGE_COMBO);
  if not (ACombo.Image or SameText(LEditor, CX_COMBO)) then Exit(False);
  var LKey: TRepoKey;
  Result:= ACombo.Form.RepoKeyOf(ACombo.Comp.Name, LKey);
  ACombo.Dataset:= LKey.Dataset;
  ACombo.Field:= LKey.Field;
  ACombo.Table:= LKey.Table;
end;

{ A combo box control bound to a data source of its own form. }
function BindControl(var ACombo: TCombo): Boolean;
begin
  if not TRegEx.IsMatch(ACombo.Comp.ClassName, COMBO_CLASS, [roIgnoreCase]) then Exit(False);
  ACombo.Image:= ContainsText(ACombo.Comp.ClassName, IMAGE_COMBO_MARK);
  ACombo.Field:= FirstValue(ACombo.Comp, ['DataField', 'DataBinding.DataField']);
  var LSource: TRepoDfmComponent;
  if (ACombo.Field = '') or not ACombo.Form.FindComponent(FirstValue(ACombo.Comp, ['DataSource', 'DataBinding.DataSource']), LSource) then Exit(False);
  ACombo.Dataset:= LSource.Value('DataSet');
  Result:= (ACombo.Dataset <> '') and (ACombo.Form.DatasetTable(ACombo.Dataset, ACombo.Table) in [rtsGridRows, rtsLookupRows, rtsDfmTable]);
end;

function HasItems(var ACombo: TCombo): Boolean;
begin
  Result:= if ACombo.Image then ACombo.Comp.Prop(PROP_CX_IMAGE_ITEMS, ACombo.Items)
    else ACombo.Comp.Prop(PROP_CX_ITEMS, ACombo.Items) or ACombo.Comp.Prop(PROP_ITEMS, ACombo.Items);
end;

{ The values the items stand for. The index splits a string at every #39 ('a'#39'b' = three rows); rows that touch are one item. }
function ItemValues(const AStore: ISymbolStore; const ACombo: TCombo): TArray<TSqlLiteral>;
begin
  Result:= nil;
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= (AStore as TSQLiteSymbolStore).GetConnection;
    LQuery.Open(Format(if ACombo.Image then SQL_IMAGE_ITEMS else SQL_ITEMS, [ACombo.Form.FileId, ACombo.Items.Line, ACombo.Items.Col, ACombo.Items.Name]));
    var LEndLine: Integer:= 0;
    var LEndCol: Integer:= 0;
    while not LQuery.Eof do
    begin
      var LText: string:= LQuery.Fields[C_TEXT].AsString;
      var LIsText: Boolean:= SameText(LQuery.Fields[C_KIND].AsString, KIND_TEXT);
      if (LQuery.Fields[C_LINE].AsInteger = LEndLine) and (LQuery.Fields[C_COL].AsInteger = LEndCol) then
        Result[High(Result)].Text:= Result[High(Result)].Text + LText
      else Result:= Result + [SqlLiteral(if LIsText then slkText else slkNumber, LText)];
      LEndLine:= LQuery.Fields[C_END_LINE].AsInteger;
      LEndCol:= LQuery.Fields[C_END_COL].AsInteger;
      LQuery.Next;
    end;
  finally
    LQuery.Free;
  end;
end;

procedure CheckCombo(const AStore: ISymbolStore; const AFacts: ISchemaFacts; const ACombo: TCombo; const AOut: TList<TLintFinding>);
begin
  var LFact: TSchemaColumn;
  if not AFacts.FindColumn(ACombo.Table, ACombo.Field, LFact) or LFact.Calculated or (ListsOf(AFacts, LFact, ACombo.Image) = nil) or IsNoInput(ACombo) then Exit;
  var LRefused: TArray<TSqlLiteral>:= nil;
  var LWhy: string:= '';
  for var LItem: TSqlLiteral in ItemValues(AStore, ACombo) do
  begin
    { an empty item clears the field }
    if LItem.Text.Trim = '' then Continue;
    var LReason: string:= RefusedBecause(AFacts, LFact, LItem, ACombo.Image);
    if LReason = '' then Continue;
    LRefused:= LRefused + [LItem];
    LWhy:= LReason;
  end;
  if (LRefused = nil) or Excepted(AFacts, RULE_NOT_IN_CHECK, ACombo.Form.DatasetKey(ACombo.Dataset), LFact.Table, LFact.Column) then Exit;
  AOut.Add(FindingAt(RULE_NOT_IN_CHECK, Format('%s offers %s for %s.%s, but %s (field repository): the database refuses the row',
    [ACombo.Comp.Name, ShownList(LRefused), LFact.Table, LFact.Column, LWhy]), ACombo.Form.DfmPath, ACombo.Items.Line, ACombo.Items.Col, ACombo.Items.Col));
end;

procedure CheckComboItems(const AStore: ISymbolStore; const AFacts: ISchemaFacts; const AOut: TList<TLintFinding>);
begin
  var LRepo: ILintRepoFacts:= LintRepoFactsOf(AStore);
  if (LRepo = nil) or (AStore is not TSQLiteSymbolStore) then Exit;
  for var LForm: IRepoForm in RepoFormsOf(AStore, LRepo) do
  begin
    for var LComp: TRepoDfmComponent in LForm.Components do
    begin
      var LCombo: TCombo:= Default(TCombo);
      LCombo.Form:= LForm;
      LCombo.Comp:= LComp;
      var LBound: Boolean:= if LComp.Role = rdrGridColumn then BindColumn(LCombo) else BindControl(LCombo);
      if LBound and HasItems(LCombo) then CheckCombo(AStore, AFacts, LCombo, AOut);
    end;
  end;
end;

end.
