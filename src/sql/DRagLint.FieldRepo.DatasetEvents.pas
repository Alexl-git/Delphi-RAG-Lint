unit DRagLint.FieldRepo.DatasetEvents;

{ drag-lint 2.9 -- lane FEV29-C: the events of a DATASET (BeforePost, OnNewRecord, OnFilterRecord, ...) that the field
  repository keeps, one DL_DATASET_EVENTS row (schema 14) per table and event. They hold much of the checking and calculating
  code of a form and belong to the table, not to a field.

  The code is the handler body as `repo read-dfm` reads a field event, a macro for each field component of the dataset, and
  FIELD_NAMES lists the fields it touches. A dataset without one table (no table, or a query over several) keeps its events
  too: the owner is then its dataset home name, `@form.dataset`, NOTE says why, and a macro names the FIELD of the dataset
  instead of the column of the table.

  Reader: DRagLint.FieldRepo.DfmReadPlan (`repo read-dfm`). Writers of the handlers: DRagLint.FieldRepo.DfmWritePlan and
  DRagLint.FieldRepo.Handlers. Tests: tests\dltester\areas\v290fev29c. }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.ChangeSet;

type
  /// <summary>One dataset event: a DL_DATASET_EVENTS row, and where a form read found it.</summary>
  TFrDatasetEvent = record
    /// <summary>OWNER_NAME: the table, or `@form.dataset` for a dataset without one table.</summary>
    Owner: string;
    /// <summary>EVENT_NAME, e.g. BeforePost.</summary>
    Event: string;
    /// <summary>EVENT_CODE: Pascal statements with macros (CRLF between lines).</summary>
    Code: string;
    /// <summary>FIELD_NAMES: the fields the code reads or writes, `QTY, CODE`; '' = none.</summary>
    Fields: string;
    /// <summary>NOTE: why the owner is no table; '' = it is one.</summary>
    Note: string;
    /// <summary>Of a read only: the dataset component.</summary>
    Dataset: string;
    /// <summary>Of a read only: `<form.dfm> <dataset>`.</summary>
    Source: string;
    /// <summary>Of a read only: why the code cannot be stored; '' = it can.</summary>
    Blocked: string;
  end;

  /// <summary>One change of DL_DATASET_EVENTS a form read plans.</summary>
  TFrDatasetEventChange = record
    /// <summary>fcoInsert or fcoUpdate; a form read never deletes a row.</summary>
    Op: TFrChangeOp;
    /// <summary>The row as it will be.</summary>
    Row: TFrDatasetEvent;
    /// <summary>The stored cells that change; '' for an insert.</summary>
    OldValue: string;
    /// <summary>The new cells.</summary>
    NewValue: string;
    /// <summary>True when two datasets of the read have different code for the event: each is one change, a person selects.</summary>
    IsAlternative: Boolean;
    /// <summary>`OWNER|EVENT`.</summary>
    function Key: string;
  end;

/// <summary>The parameter list of a dataset event.</summary>
/// <param name="pEvent">The event, any case.</param>
/// <returns>`DataSet: TDataSet`, ...; '' for an event the repository does not keep.</returns>
function DatasetEventParams(const pEvent: string): string;

/// <summary>The stored events of an owner, in name order.</summary>
/// <param name="pConn">An open repository of any schema; not owned.</param>
/// <param name="pOwner">Table or dataset home name.</param>
/// <returns>The rows with code; nil below schema 14.</returns>
function LoadDatasetEvents(pConn: TFDConnection; const pOwner: string): TArray<TFrDatasetEvent>;

/// <summary>Compares the events of a read with the repository.</summary>
/// <param name="pConn">A repository of schema 14; not owned, read only.</param>
/// <param name="pRead">The events with code, blocked ones too.</param>
/// <returns>One change per event that is new or differs. Different codes for one event give one change each
/// (IsAlternative), unless one of them is what the repository has.</returns>
function PlanDatasetEvents(pConn: TFDConnection; const pRead: TArray<TFrDatasetEvent>): TArray<TFrDatasetEventChange>;

/// <summary>Writes the row of a change.</summary>
/// <param name="pConn">A repository of schema 14 in a transaction of the caller.</param>
/// <param name="pChange">A change of PlanDatasetEvents.</param>
procedure ApplyDatasetEventChange(pConn: TFDConnection; const pChange: TFrDatasetEventChange);

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils,
  Data.DB,
  FireDAC.Stan.Param,
  DRagLint.FieldRepo.Kinds, // dl:unit DRagLint.FieldRepo.Kinds accepted -- the list of the events is shared with the DFM reader
  DRagLint.FieldRepo.Schema; // dl:unit DRagLint.FieldRepo.Schema accepted -- the rows are a table of that schema

const
  SQL_ROWS = 'SELECT "OWNER_NAME", "EVENT_NAME", "EVENT_CODE", "FIELD_NAMES", "NOTE" FROM "DL_DATASET_EVENTS" ' +
    'WHERE UPPER("OWNER_NAME") = UPPER(:O) ORDER BY "EVENT_NAME"';
  SQL_DELETE = 'DELETE FROM "DL_DATASET_EVENTS" WHERE UPPER("OWNER_NAME") = UPPER(:O) AND UPPER("EVENT_NAME") = UPPER(:E)';
  SQL_INSERT = 'INSERT INTO "DL_DATASET_EVENTS" ("OWNER_NAME", "EVENT_NAME", "EVENT_CODE", "FIELD_NAMES", "NOTE") ' +
    'VALUES (:O, :E, :C, :F, :N)';
  ROW_OWNER = 0;
  ROW_EVENT = 1;
  ROW_CODE = 2;
  ROW_FIELDS = 3;
  ROW_NOTE = 4;

function DatasetEventParams(const pEvent: string): string;
var
  VType: TFrDatasetEventType;
begin
  Result := '';
  for VType in FR_DATASET_EVENTS do
    if SameText(VType.Event, pEvent) then
      Exit(VType.Params);
end;

function LoadDatasetEvents(pConn: TFDConnection; const pOwner: string): TArray<TFrDatasetEvent>;
var
  VQuery: TFDQuery;
  VRow: TFrDatasetEvent;
begin
  Result := nil;
  if RepoSchemaVersion(pConn) < REPO_SCHEMA_VERSION_DATASET_EVENTS then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pConn;
    OpenWide(VQuery, SQL_ROWS, [pOwner]);
    VRow := Default(TFrDatasetEvent);
    while not VQuery.Eof do
    begin
      VRow.Owner := VQuery.Fields[ROW_OWNER].AsString;
      VRow.Event := VQuery.Fields[ROW_EVENT].AsString;
      VRow.Code := VQuery.Fields[ROW_CODE].AsString;
      VRow.Fields := VQuery.Fields[ROW_FIELDS].AsString;
      VRow.Note := VQuery.Fields[ROW_NOTE].AsString;
      if Trim(VRow.Code) <> '' then
        Result := Result + [VRow];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

{ TFrDatasetEventChange }

function TFrDatasetEventChange.Key: string;
begin
  Result := Row.Owner + '|' + Row.Event;
end;

function IsSameEvent(const pA, pB: TFrDatasetEvent): Boolean;
begin
  Result := SameText(pA.Owner, pB.Owner) and SameText(pA.Event, pB.Event);
end;

{ The cells of a row as a change shows them. }
function CellsText(const pRow: TFrDatasetEvent): string;
begin
  Result := (if pRow.Note = '' then '' else REPO_COL_NOTE + '=' + pRow.Note + '; ') +
    (if pRow.Fields = '' then '' else REPO_COL_FIELD_NAMES + '=' + pRow.Fields + '; ') + REPO_COL_EVENT_CODE + '=' + pRow.Code;
end;

{ The events of pRead that differ in code from every earlier one of the same key. }
function DistinctEvents(const pRead: TArray<TFrDatasetEvent>): TArray<TFrDatasetEvent>;
var
  VRow, VOther: TFrDatasetEvent;
  VKnown: Boolean;
begin
  Result := nil;
  for VRow in pRead do
  begin
    VKnown := False;
    for VOther in Result do
      VKnown := VKnown or (IsSameEvent(VRow, VOther) and (VRow.Code = VOther.Code));
    if not VKnown then
      Result := Result + [VRow];
  end;
end;

{ The stored row of an event; Default when there is none. }
function StoredEvent(pConn: TFDConnection; const pRow: TFrDatasetEvent): TFrDatasetEvent;
var
  VRow: TFrDatasetEvent;
begin
  Result := Default(TFrDatasetEvent);
  for VRow in LoadDatasetEvents(pConn, pRow.Owner) do
    if IsSameEvent(VRow, pRow) then
      Exit(VRow);
end;

function PlanDatasetEvents(pConn: TFDConnection; const pRead: TArray<TFrDatasetEvent>): TArray<TFrDatasetEventChange>;
var
  VRows: TArray<TFrDatasetEvent>;
  VRow, VOther, VStored: TFrDatasetEvent;
  VChange: TFrDatasetEventChange;
  VCodes: Integer;
  VHasStored: Boolean;
begin
  Result := nil;
  VRows := DistinctEvents(pRead);
  for VRow in VRows do
  begin
    VStored := StoredEvent(pConn, VRow);
    VCodes := 0;
    VHasStored := False;
    for VOther in VRows do
      if IsSameEvent(VRow, VOther) then
      begin
        Inc(VCodes);
        VHasStored := VHasStored or (VOther.Code = VStored.Code);
      end;
    if VHasStored and ((VRow.Code <> VStored.Code) or ((VRow.Fields = VStored.Fields) and (VRow.Note = VStored.Note))) then
      Continue;
    VChange := Default(TFrDatasetEventChange);
    VChange.Op := if VStored.Code = '' then fcoInsert else fcoUpdate;
    VChange.Row := VRow;
    VChange.OldValue := if VStored.Code = '' then '' else CellsText(VStored);
    VChange.NewValue := CellsText(VRow);
    VChange.IsAlternative := (VCodes > 1) and not VHasStored;
    Result := Result + [VChange];
  end;
end;

procedure ApplyDatasetEventChange(pConn: TFDConnection; const pChange: TFrDatasetEventChange);
var
  VRow: TFrDatasetEvent;
begin
  VRow := pChange.Row;
  ExecWide(pConn, SQL_DELETE, [VRow.Owner, VRow.Event]);
  pConn.ExecSQL(SQL_INSERT, [VRow.Owner, VRow.Event, VRow.Code, VRow.Fields, VRow.Note],
    [ftWideString, ftWideString, ftWideMemo, ftWideMemo, ftWideMemo]);
end;

end.