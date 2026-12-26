unit DRagLint.Charts.FieldEvents;

{ drag-lint 2.9 -- lane FEVDESC29: the events of one database column for the facts of `ask field-journey`: event, side
  (client, server, both), source of the side (derived, set) and the names the code calls. Deterministic: field repository and
  index only, no model.

  Two sources, one entry per event. The field repository holds the events of the column and of the datasets of its table; the
  forms in the index hold the handlers. An event in both takes side and callees from the repository and the chart nodes from the
  forms. An event of the forms alone gets the side of rule D1 (DRagLint.FieldRepo.EventSide) and the calls the index has.
  A dataset event of the repository counts when its code touches the column or its handler is on the chart.

  Callees are names (`CheckStock`, `Exception.Create`): never an argument, a string or a comment. }

interface

uses
  DRagLint.Charts.Index,
  DRagLint.Charts.Question;

type
  /// <summary>One event handler the forms of the index assign.</summary>
  /// <remarks>A value type; no ownership.</remarks>
  TFieldEventHandler = record
    /// <summary>True for an event of the dataset, False for one of its field.</summary>
    IsOfDataset: Boolean;
    /// <summary>The event, e.g. OnValidate.</summary>
    Event: string;
    /// <summary>The dataset as the repository names one without a table: `@form.dataset`.</summary>
    DatasetHome: string;
    /// <summary>The handler method, without its class.</summary>
    Name: string;
    /// <summary>File and line of the chart row.</summary>
    Spot: TChartSpot;
  end;

/// <summary>The events of one column.</summary>
/// <param name="pIndex">The project index; not owned.</param>
/// <param name="pRepoFile">The field repository of the project; '' = it has none.</param>
/// <param name="pTable">The table.</param>
/// <param name="pField">The column.</param>
/// <param name="pHandlers">The handlers on the chart.</param>
/// <param name="pNote">Receives what the reader must know: that the repository could not be read; '' otherwise.</param>
/// <returns>The events of the repository (fields, layouts, datasets; each by name), then those of the forms alone in the order of
/// pHandlers.</returns>
/// <remarks>Reads only. A repository that is missing, damaged or in use never stops the question.</remarks>
function ReadFieldEvents(pIndex: TChartsIndex; const pRepoFile, pTable, pField: string; const pHandlers: TArray<TFieldEventHandler>;
  out pNote: string): TArray<TChartEvent>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  FireDAC.Stan.Error,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Parser.Delphi13,
  DRagLint.FieldRepo.Schema, // dl:unit DRagLint.FieldRepo.Schema accepted -- the names of the repository are declared there once
  DRagLint.FieldRepo.EventSide; // dl:unit DRagLint.FieldRepo.EventSide accepted -- the side rule and the names of its results

const
  NOTE_UNREADABLE = 'the field repository could not be read: the events are those of the forms, with the sides of the rule';
  REF_CALL = 'call';
  MACRO_NAME = 'DL_FIELD_MACRO';
  PAT_MACRO = '\{\{[^{}]*\}\}';
  PAT_PLAIN_NAME = '^[A-Za-z_]\w*(\.[A-Za-z_]\w*)*$';
  SNIPPET = 'unit U;'#10'interface'#10'implementation'#10'procedure H;'#10'begin'#10'%s'#10'end;'#10'end.'#10;
  SQL_CALLS = 'SELECT r.name_text AS name, r.receiver_text AS receiver FROM refs r JOIN symbols s ON s.id = r.enclosing_symbol_id ' +
    'JOIN files f ON f.id = s.file_id WHERE r.kind = ''' + REF_CALL + ''' AND f.path = ''%s'' AND s.impl_start_line = %d ' +
    'AND UPPER(s.name) = UPPER(''%s'') ORDER BY r.start_line, r.start_col, r.id';

type
  TEntry = record
    Side: TFrEventSide;
    IsStored, IsWanted: Boolean;
    Handlers: TArray<TFieldEventHandler>;
  end;

procedure AddCall(var pCalls: TArray<string>; const pName, pReceiver: string);
var
  VCall: string;
begin
  VCall := pName;
  { an expression in front of the dot could hold text of the source }
  if TRegEx.IsMatch(pReceiver, PAT_PLAIN_NAME) and not ContainsText(pReceiver, MACRO_NAME) then
    VCall := pReceiver + '.' + pName;
  if not MatchText(VCall, pCalls) then
    pCalls := pCalls + [VCall];
end;

{ The names stored event code calls. The parser of the index decides what a call is, so stored code and a handler in the index give
  the same names. }
function CallsOfEventCode(const pCode: string): TArray<string>;
var
  VParser: IParser;
  VReference: TReference;
begin
  Result := nil;
  VParser := TDelphi13Parser.Create;
  for VReference in VParser.Parse(TEncoding.UTF8.GetBytes(Format(SNIPPET, [TRegEx.Replace(pCode, PAT_MACRO, MACRO_NAME)])), 'U.pas').References do
    if VReference.Kind = REF_CALL then
      AddCall(Result, VReference.NameText, VReference.ReceiverText);
end;

procedure AddCallsOfHandler(pIndex: TChartsIndex; const pHandler: TFieldEventHandler; var pCalls: TArray<string>);
begin
  var Rows := pIndex.Query(Format(SQL_CALLS, [TChartsIndex.SqlText(pHandler.Spot.Path), pHandler.Spot.Line, TChartsIndex.SqlText(pHandler.Name)]));
  try
    for var Row in Rows do
      AddCall(pCalls, Row.S('name'), Row.S('receiver'));
  finally
    Rows.Free;
  end;
end;

{ The events of the column and of the datasets, stored under the table or under a dataset of the chart. }
function StoredEntries(const pRepoFile, pTable, pField: string; const pHandlers: TArray<TFieldEventHandler>): TArray<TEntry>;
var
  VRepo: TFDConnection;
  VOwners: TArray<string>;
  VOwner: string;
  VHandler: TFieldEventHandler;
  VSide: TFrEventSide;
  VEntry: TEntry;
begin
  Result := nil;
  VOwners := [pTable];
  for VHandler in pHandlers do
    if not MatchText(VHandler.DatasetHome, VOwners) then
      VOwners := VOwners + [VHandler.DatasetHome];
  VRepo := OpenRepository(pRepoFile, True);
  try
    for VOwner in VOwners do
      for VSide in LoadEventSides(VRepo, VOwner) do
      begin
        if not VSide.IsOfDataset and not SameText(VSide.Item, pField) then
          Continue;
        VEntry := Default(TEntry);
        VEntry.Side := VSide;
        VEntry.IsStored := True;
        VEntry.IsWanted := not VSide.IsOfDataset or MatchText(pField, VSide.Fields.Replace(' ', '').Split([',']));
        Result := Result + [VEntry];
      end;
  finally
    VRepo.Free;
  end;
end;

function IndexOfHandler(const pEntries: TArray<TEntry>; const pHandler: TFieldEventHandler; const pTable: string): Integer;
var
  VOwner, VScope: string;
begin
  VScope := if pHandler.IsOfDataset then EVENT_SCOPE_DATASET else REPO_LAYOUT_FIELD;
  for VOwner in [pHandler.DatasetHome, pTable] do
    for Result := 0 to High(pEntries) do
      if SameText(pEntries[Result].Side.Owner, VOwner) and SameText(pEntries[Result].Side.Scope, VScope) and
        SameText(pEntries[Result].Side.Event, pHandler.Event) then
        Exit;
  Result := -1;
end;

{ An event of the forms that the repository does not have. }
function FormEntry(const pHandler: TFieldEventHandler; const pTable, pField: string): TEntry;
begin
  Result := Default(TEntry);
  Result.IsWanted := True;
  Result.Side.Event := pHandler.Event;
  Result.Side.Owner := if pHandler.IsOfDataset then pHandler.DatasetHome else pTable;
  Result.Side.Item := if pHandler.IsOfDataset then '' else pField;
  Result.Side.Scope := if pHandler.IsOfDataset then EVENT_SCOPE_DATASET else REPO_LAYOUT_FIELD;
  Result.Side.Source := EVENT_SIDE_DERIVED;
  Result.Side.Side := DeriveEventSide(Result.Side.Scope, Result.Side.Event, Result.Side.Reason);
end;

function ChartEventOf(pIndex: TChartsIndex; const pEntry: TEntry): TChartEvent;
var
  VHandler: TFieldEventHandler;
begin
  Result := Default(TChartEvent);
  Result.Event := pEntry.Side.Event;
  Result.Subject := pEntry.Side.Owner + (if pEntry.Side.IsOfDataset then '' else '.' + pEntry.Side.Item);
  Result.Scope := pEntry.Side.Scope;
  Result.Side := pEntry.Side.Side;
  Result.Source := pEntry.Side.Source;
  if pEntry.IsStored then
    Result.Calls := CallsOfEventCode(pEntry.Side.Code);
  for VHandler in pEntry.Handlers do
  begin
    Result.Handlers := Result.Handlers + [VHandler.Spot];
    if not pEntry.IsStored then
      AddCallsOfHandler(pIndex, VHandler, Result.Calls);
  end;
end;

function ReadFieldEvents(pIndex: TChartsIndex; const pRepoFile, pTable, pField: string; const pHandlers: TArray<TFieldEventHandler>;
  out pNote: string): TArray<TChartEvent>;
var
  VEntries: TArray<TEntry>;
  VEntry: TEntry;
  VHandler: TFieldEventHandler;
  VAt: Integer;
begin
  Result := nil;
  pNote := '';
  VEntries := nil;
  if pRepoFile <> '' then
    try
      VEntries := StoredEntries(pRepoFile, pTable, pField, pHandlers);
    except
      on ERepoError do
        pNote := NOTE_UNREADABLE;
      on EFDException do
        pNote := NOTE_UNREADABLE;
    end;
  for VHandler in pHandlers do
  begin
    VAt := IndexOfHandler(VEntries, VHandler, pTable);
    if VAt < 0 then
    begin
      VEntries := VEntries + [FormEntry(VHandler, pTable, pField)];
      VAt := High(VEntries);
    end;
    VEntries[VAt].IsWanted := True;
    VEntries[VAt].Handlers := VEntries[VAt].Handlers + [VHandler];
  end;
  for VEntry in VEntries do
    if VEntry.IsWanted then
      Result := Result + [ChartEventOf(pIndex, VEntry)];
end;

end.