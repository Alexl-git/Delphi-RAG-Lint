unit DRagLint.FieldRepo.EventWrites;

{ drag-lint 2.9 -- lane FEV29-C: server code that assigns a field whose OnValidate or OnChange is marked to run in the client
  only. The rule is not applied to that write. The write sites are facts of the project index (ds_field_accesses, and the
  written properties of an ORM class named after the table); the table of a dataset is the one its form states. Report only. }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.EventSide; // dl:unit DRagLint.FieldRepo.EventSide accepted -- the sides belong to the event sides

type
  /// <summary>One write that a client-only event does not see.</summary>
  TFrEventWrite = record
    /// <summary>Unit (full path) and line.</summary>
    FileName: string;
    Line: Integer;
    /// <summary>What the code writes to, e.g. `pQuery.FieldByName('QTY')`, `Query1QTY` or `TOrder.QTY`.</summary>
    Code: string;
    /// <summary>The event.</summary>
    Owner: string;
    Item: string;
    Event: string;
    /// <summary>False: the index does not tell which table the dataset is on, only the field name fits.</summary>
    TableKnown: Boolean;
    /// <summary>The report line.</summary>
    /// <returns>`Unit.pas:12: ... sets TABLE.FIELD, OnValidate runs in the client only`.</returns>
    function Text: string;
  end;

/// <summary>The writes in a server project that an event of side client does not see.</summary>
/// <param name="pRepo">Open repository; used to resolve the tables of the datasets, read only.</param>
/// <param name="pIndexFile">The index of the server project; opened read-only.</param>
/// <param name="pEvents">Events with their sides; only OnValidate and OnChange of side client count, as the VCL runs no other
/// field event when code assigns a value.</param>
/// <returns>In file and line order. A dataset on another table gives none.</returns>
/// <exception cref="Exception">The index cannot be read or is older than the field access facts.</exception>
function ClientOnlyWrites(pRepo: TFDConnection; const pIndexFile: string; const pEvents: TArray<TFrEventSide>): TArray<TFrEventWrite>;

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Data.DB,
  FireDAC.Stan.Param,
  DRagLint.FieldRepo.Schema, // dl:unit DRagLint.FieldRepo.Schema accepted -- the scope of a field event is a word of the schema
  DRagLint.FieldRepo.DfmRead,
  DRagLint.FieldRepo.DfmReadPlan,
  DRagLint.Storage.FileMembership;

const
  INDEX_BUSY_MS = 5000;
  DFM_EXT = '.dfm';
  { the VCL runs these when code assigns a value }
  WRITE_EVENTS: array [0..1] of string = ('OnValidate', 'OnChange');
  { an ORM class of a table is TABLE, or TABLE behind one of these }
  CLASS_FRONTS: array [0..4] of string = ('', 'T', 'I', 'Tmc', 'Imc');
  SQL_ACCESS = 'SELECT F."path" "PATH", A."line" "LINE", A."dataset_text" "DATASET", A."field_text" "FIELD", A."field_name" "NAME" ' +
    'FROM "ds_field_accesses" A JOIN "files" F ON F."id" = A."file_id" WHERE A."mode" = ''write'' ORDER BY 1, 2';
  SQL_PROPERTY = 'SELECT F."path" "PATH", R."start_line" "LINE", C."name" "CLASS", S."name" "NAME" FROM "refs" R ' +
    'JOIN "symbols" S ON S."id" = R."symbol_id" JOIN "symbols" C ON C."id" = S."parent_id" JOIN "files" F ON F."id" = R."file_id" ' +
    'WHERE R."access_mode" = ''write'' AND S."kind" = ''property'' AND S."name" = :N COLLATE NOCASE';
  SQL_FORMS = 'SELECT DISTINCT F."path" FROM "dfm_objects" O JOIN "files" F ON F."id" = O."file_id" WHERE O."name" = :N COLLATE NOCASE';

type
  { Finds the table and column behind the components of the forms in the index. }
  TFormTables = class
  strict private
    FRepo, FIndex: TFDConnection;
    FForms: TDictionary<string, TArray<TDfmrDatasetReport>>;
    function Reports(const pDfm: string): TArray<TDfmrDatasetReport>;
    function FormsWith(const pName, pUnit: string): TArray<string>;
  public
    constructor Create(pRepo, pIndex: TFDConnection);
    destructor Destroy; override;
    function DatasetTable(const pName, pUnit: string): string;
    function FieldColumn(const pName, pUnit: string; out pTable, pColumn: string): Boolean;
  end;

{ The last name of `VDm.Query1`. }
function LastName(const pText: string): string;
begin
  Result := pText.Substring(pText.LastIndexOf('.') + 1).Trim;
end;

{ TFrEventWrite }

function TFrEventWrite.Text: string;
begin
  Result := Format('%s:%d: %s sets %s.%s, %s runs in the client only%s', [ExtractFileName(FileName), Line, Code, Owner, Item, Event,
    if TableKnown then '' else ' (the table of the dataset is not known, only the field name fits)']);
end;

{ TFormTables }

constructor TFormTables.Create(pRepo, pIndex: TFDConnection);
begin
  inherited Create;
  FRepo := pRepo;
  FIndex := pIndex;
  FForms := TDictionary<string, TArray<TDfmrDatasetReport>>.Create;
end;

destructor TFormTables.Destroy;
begin
  FForms.Free;
  inherited;
end;

function TFormTables.Reports(const pDfm: string): TArray<TDfmrDatasetReport>;
begin
  if FForms.TryGetValue(pDfm, Result) then
    Exit;
  Result := nil;
  if TFile.Exists(pDfm) then
    try
      Result := PlanDfmRead(FRepo, [pDfm], '').Datasets;
    except
      on E: EDfmReadError do
        Result := nil; // the table stays unknown and the report says so
    end;
  FForms.Add(pDfm, Result);
end;

{ The form of the unit itself when it has the component, else every form that has one of that name. }
function TFormTables.FormsWith(const pName, pUnit: string): TArray<string>;
var
  VQuery: TFDQuery;
begin
  Result := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := FIndex;
    OpenWide(VQuery, SQL_FORMS, [pName]);
    while not VQuery.Eof do
    begin
      if SameText(VQuery.Fields[0].AsString, ChangeFileExt(pUnit, DFM_EXT)) then
      begin
        Result := [VQuery.Fields[0].AsString];
        Exit;
      end;
      Result := Result + [VQuery.Fields[0].AsString];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

{ '' = unknown, or forms that do not agree. }
function TFormTables.DatasetTable(const pName, pUnit: string): string;
var
  VForm: string;
  VReport: TDfmrDatasetReport;
begin
  Result := '';
  for VForm in FormsWith(pName, pUnit) do
    for VReport in Reports(VForm) do
      if SameText(VReport.Dataset, pName) then
      begin
        if (VReport.TableName = '') or ((Result <> '') and not SameText(Result, VReport.TableName)) then
          Exit('');
        Result := VReport.TableName;
      end;
end;

function TFormTables.FieldColumn(const pName, pUnit: string; out pTable, pColumn: string): Boolean;
var
  VForm: string;
  VReport: TDfmrDatasetReport;
  VField: TDfmrFieldRef;
begin
  pTable := '';
  pColumn := '';
  for VForm in FormsWith(pName, pUnit) do
    for VReport in Reports(VForm) do
      for VField in VReport.Fields do
        if SameText(VField.CompName, pName) then
        begin
          if (pColumn <> '') and not (SameText(pTable, VField.TableName) and SameText(pColumn, VField.Column)) then
            Exit(False);
          pTable := VField.TableName;
          pColumn := VField.Column;
        end;
  Result := pColumn <> '';
end;

{ ---- the report ---- }

function IsClientRule(const pEvent: TFrEventSide): Boolean;
begin
  Result := (pEvent.Side = EVENT_SIDE_CLIENT) and SameText(pEvent.Scope, REPO_LAYOUT_FIELD) and MatchText(pEvent.Event, WRITE_EVENTS);
end;

procedure AddAccesses(pRepo, pIndex: TFDConnection; const pRules: TArray<TFrEventSide>; pFound: TList<TFrEventWrite>);
var
  VQuery: TFDQuery;
  VTables: TFormTables;
  VRule: TFrEventSide;
  VWrite: TFrEventWrite;
  VTable, VColumn, VDataset: string;
  VPath, VLine, VDatasetText, VFieldText, VFieldName: TField;
begin
  VTables := TFormTables.Create(pRepo, pIndex);
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pIndex;
    VQuery.Open(SQL_ACCESS);
    VPath := VQuery.FieldByName('PATH');
    VLine := VQuery.FieldByName('LINE');
    VDatasetText := VQuery.FieldByName('DATASET');
    VFieldText := VQuery.FieldByName('FIELD');
    VFieldName := VQuery.FieldByName('NAME');
    while not VQuery.Eof do
    begin
      VWrite := Default(TFrEventWrite);
      VWrite.FileName := VPath.AsString;
      VWrite.Line := VLine.AsInteger;
      VDataset := VDatasetText.AsString;
      VColumn := VFieldName.AsString;
      VTable := '';
      if VColumn = '' then
      begin
        VWrite.Code := VFieldText.AsString;
        VTables.FieldColumn(LastName(VWrite.Code), VWrite.FileName, VTable, VColumn);
      end
      else
      begin
        VWrite.Code := (if VDataset = '' then '' else VDataset + '.') + 'FieldByName(' + QuotedStr(VColumn) + ')';
        for VRule in pRules do
          if (VTable = '') and (VDataset <> '') and SameText(VRule.Item, VColumn) then
            VTable := VTables.DatasetTable(LastName(VDataset), VWrite.FileName);
      end;
      VWrite.TableKnown := VTable <> '';
      for VRule in pRules do
        if (VColumn <> '') and SameText(VRule.Item, VColumn) and ((VTable = '') or SameText(VRule.Owner, VTable)) then
        begin
          VWrite.Owner := VRule.Owner;
          VWrite.Item := VRule.Item;
          VWrite.Event := VRule.Event;
          pFound.Add(VWrite);
        end;
      VQuery.Next;
    end;
  finally
    VQuery.Free;
    VTables.Free;
  end;
end;

procedure AddProperties(pIndex: TFDConnection; const pRule: TFrEventSide; pFound: TList<TFrEventWrite>);
var
  VQuery: TFDQuery;
  VWrite: TFrEventWrite;
  VClass, VFront: string;
  VPath, VLine, VClassName, VProperty: TField;
begin
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pIndex;
    OpenWide(VQuery, SQL_PROPERTY, [pRule.Item]);
    VPath := VQuery.FieldByName('PATH');
    VLine := VQuery.FieldByName('LINE');
    VClassName := VQuery.FieldByName('CLASS');
    VProperty := VQuery.FieldByName('NAME');
    while not VQuery.Eof do
    begin
      VClass := VClassName.AsString;
      for VFront in CLASS_FRONTS do
        if SameText(VClass, VFront + pRule.Owner) then
        begin
          VWrite.FileName := VPath.AsString;
          VWrite.Line := VLine.AsInteger;
          VWrite.Code := VClass + '.' + VProperty.AsString;
          VWrite.Owner := pRule.Owner;
          VWrite.Item := pRule.Item;
          VWrite.Event := pRule.Event;
          VWrite.TableKnown := True;
          pFound.Add(VWrite);
        end;
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function ClientOnlyWrites(pRepo: TFDConnection; const pIndexFile: string; const pEvents: TArray<TFrEventSide>): TArray<TFrEventWrite>;
var
  VEvent: TFrEventSide;
  VRules: TArray<TFrEventSide>;
  VIndex: TFDConnection;
  VFound: TList<TFrEventWrite>;
begin
  VRules := nil;
  for VEvent in pEvents do
    if IsClientRule(VEvent) then
      VRules := VRules + [VEvent];
  if VRules = nil then
    Exit(nil);
  VFound := TList<TFrEventWrite>.Create;
  VIndex := TFDConnection.Create(nil);
  try
    ConnectReadOnly(VIndex, pIndexFile, INDEX_BUSY_MS);
    AddAccesses(pRepo, VIndex, VRules, VFound);
    for VEvent in VRules do
      AddProperties(VIndex, VEvent, VFound);
    VFound.Sort(TComparer<TFrEventWrite>.Construct(
      function(const pLeft, pRight: TFrEventWrite): Integer
      begin
        Result := CompareText(pLeft.FileName, pRight.FileName);
        if Result = 0 then
          Result := pLeft.Line - pRight.Line;
        if Result = 0 then
          Result := CompareText(pLeft.Owner + pLeft.Event, pRight.Owner + pRight.Event);
      end));
    Result := VFound.ToArray;
  finally
    VIndex.Free;
    VFound.Free;
  end;
end;

end.