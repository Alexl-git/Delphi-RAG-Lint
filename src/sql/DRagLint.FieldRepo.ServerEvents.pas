unit DRagLint.FieldRepo.ServerEvents;

{ drag-lint 2.9 -- lane FEV29-B: the stored field events a generated server unit (u<TABLE>_SERVER.PAS) runs.

  Every event marked server or both becomes a method with the parameters its component gives it, so the stored code is unchanged.
  Beside it stands a method that takes a row object. ValidateRow runs all OnValidate events; Save calls it before anything is
  written. The other events have no moment of their own on a server: hand code calls them.
  No generated method keeps a value: the row belongs to the call, so threads do not meet. }

interface

uses
  DRagLint.FieldRepo.OrmCalc,
  DRagLint.FieldRepo.EventRegions; // dl:unit DRagLint.FieldRepo.EventRegions accepted -- the names of the event regions have one source

/// <summary>The event regions of u&lt;TABLE&gt;_SERVER.PAS.</summary>
/// <param name="pTable">The table, from LoadEventTable.</param>
/// <param name="pRefused">Receives the events that are not generated, with the reason.</param>
/// <param name="pUnits">Receives the units the parameters of grid events need.</param>
/// <returns>The regions; nil when no event of the table runs on the server.</returns>
function ServerEventRegions(const pTable: TFevTable; out pRefused: TArray<TFevRefusal>; out pUnits: TArray<string>): TArray<TFevRegion>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DRagLint.FieldRepo.EventRow,
  DRagLint.FieldRepo.GridViewEvents,
  DRagLint.FieldRepo.GridColumnEvents,
  DRagLint.FieldRepo.OrmNames;

type
  { How an event is called with a row object. }
  TFevCall = record
    Events: string; // ;-separated
    Params: string; // of the event itself
    DataSet: string; // the dataset, seen from the event
    Extra: string; // more parameters of the method on the object
    Args: string; // what it passes; %s = the field of the row
    IsFunction: Boolean; // it returns the text
    TakesBack: Boolean; // columns the code sets go into the object
  end;

const
  EVENT_VALIDATE = 'OnValidate';
  NAME_VALIDATE_ROW = 'ValidateRow';
  ROW_PARAM = 'pRow';
  CALLS: array[0..5] of TFevCall = (
    (Events: ';OnValidate;'; Params: 'Sender: TField'; DataSet: 'Sender.DataSet'; Args: '%s'),
    (Events: ';OnChange;'; Params: 'Sender: TField'; DataSet: 'Sender.DataSet'; Args: '%s'; TakesBack: True),
    (Events: ';OnGetText;'; Params: 'Sender: TField; var Text: string; DisplayText: Boolean'; DataSet: 'Sender.DataSet';
      Extra: '; DisplayText: Boolean'; Args: '%s, Result, DisplayText'; IsFunction: True),
    (Events: ';OnSetText;'; Params: 'Sender: TField; const Text: string'; DataSet: 'Sender.DataSet'; Extra: '; const Text: string';
      Args: '%s, Text'; TakesBack: True),
    (Events: ';OnFilterRecord;'; Params: 'DataSet: TDataSet; var Accept: Boolean'; DataSet: 'DataSet'; Extra: '; var Accept: Boolean';
      Args: 'Row, Accept'),
    (Events: ';BeforeOpen;AfterOpen;BeforeClose;AfterClose;BeforeInsert;AfterInsert;BeforeEdit;AfterEdit;BeforePost;AfterPost;' +
      'BeforeCancel;AfterCancel;BeforeDelete;AfterDelete;BeforeScroll;AfterScroll;BeforeRefresh;AfterRefresh;OnNewRecord;OnCalcFields;';
      Params: 'DataSet: TDataSet'; DataSet: 'DataSet'; Args: 'Row'; TakesBack: True));

{ OnValidate -> Validate, Properties.OnValidate -> PropertiesValidate, BeforePost -> BeforePost }
function EventWord(const pEvent: string): string;
var
  VParts: TArray<string>;
  VI: Integer;
begin
  VParts := pEvent.Split(['.']);
  for VI := 0 to High(VParts) do
    if VParts[VI].StartsWith('On') then
      VParts[VI] := VParts[VI].Substring(Length('On'));
  Result := string.Join('', VParts);
end;

function FindCall(const pEvent: string; out pCall: TFevCall): Boolean;
var
  VCall: TFevCall;
begin
  Result := False;
  for VCall in CALLS do
    if ContainsText(VCall.Events, ';' + pEvent + ';') then
    begin
      pCall := VCall;
      Exit(True);
    end;
end;

function ClassOf(const pTable: TFevTable): string;
begin
  Result := 'TDataService_' + pTable.Ident + '_SERVER';
end;

{ The lines that run pInside with a row of pObj. }
function WithRow(const pInside: TArray<string>): TArray<string>;
var
  VLine: string;
begin
  Result := ['var', '  Row: TMicEventRow;', 'begin', '  Row:= pObj.EventRow;', '  try'];
  for VLine in pInside do
    Result := Result + ['    ' + VLine];
  Result := Result + ['  finally', '    Row.Free;', '  end;', 'end;'];
end;

{ The method that runs one event on a row object. }
function ObjectMethod(const pTable: TFevTable; const pEvent: TFevEvent; const pCall: TFevCall; const pName, pTarget: string): TArray<string>;
var
  VField, VArgs: string;
  VInside: TArray<string>;
begin
  VField := 'Row.FieldByName(' + QuotedStr(pEvent.Side.Item) + ')';
  VArgs := pCall.Args.Replace('%s', VField);
  VInside := nil;
  if pCall.IsFunction then
    VInside := ['Result:= ' + VField + '.AsString;'];
  VInside := VInside + [pTarget + '(' + VArgs + ');'];
  if pCall.TakesBack then
    VInside := VInside + ['pObj.TakeEventRow(Row);'];
  Result := ['', '// Runs ' + pEvent.Name + ' with the values of a row object.',
    'class ' + (if pCall.IsFunction then 'function ' else 'procedure ') + ClassOf(pTable) + '.' + pName + '(const pObj: Imc' + pTable.Ident +
    pCall.Extra + ')' + (if pCall.IsFunction then ': string' else '') + ';'] + WithRow(VInside);
end;

{ The first unit of every group: 'a;b|c' -> a, b. }
function UnitsOf(const pUnits: string): TArray<string>;
var
  VGroup: string;
begin
  Result := nil;
  for VGroup in pUnits.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    Result := Result + [VGroup.Split(['|'])[0]];
end;

function ServerEventRegions(const pTable: TFevTable; out pRefused: TArray<TFevRefusal>; out pUnits: TArray<string>): TArray<TFevRegion>;
var
  VEvent: TFevEvent;
  VCall: TFevCall;
  VGrid: TFrViewEventType;
  VLines, VBody, VRow, VChecks, VNames: TArray<string>;
  VField: TFevField;
  VIdent, VTarget, VName, VReason: string;
  VHasRow: Boolean;

  procedure Refuse(const pReason: string);
  var
    VRefusal: TFevRefusal;
  begin
    VRefusal.Event := VEvent;
    VRefusal.Reason := pReason;
    pRefused := pRefused + [VRefusal];
  end;

begin
  Result := nil;
  pRefused := nil;
  pUnits := nil;
  VRow := nil;
  VChecks := nil;
  VNames := [NAME_VALIDATE_ROW];
  for VEvent in pTable.Events do
  begin
    VHasRow := FindCall(VEvent.Side.Event, VCall);
    if not VHasRow then
    begin
      { a grid or editor event: its parameters hold no dataset, so the row comes in front of them }
      if not FindColumnEventType(VEvent.Side.Event, VGrid) then
      begin
        Refuse('the parameters of ' + VEvent.Side.Event + ' are not known');
        Continue;
      end;
      VCall := Default(TFevCall);
      VCall.Params := ROW_PARAM + ': TDataSet; ' + VGrid.Params;
      VCall.DataSet := ROW_PARAM;
    end;
    if ContainsStr(VCall.Args, '%s') and not pTable.Find(VEvent.Side.Item, VField) then
    begin
      Refuse(pTable.WhyAbsent(VEvent.Side.Item));
      Continue;
    end;
    VReason := pTable.Expand(VEvent.Body, VCall.DataSet, VBody);
    if VReason <> '' then
    begin
      Refuse(VReason);
      Continue;
    end;
    VIdent := if VEvent.Side.Item = '' then '' else OrmIdentifier(VEvent.Side.Item); // '' = an event of the dataset; the identifier of '' is '_'
    VTarget := VIdent + EventWord(VEvent.Side.Event);
    VName := EventWord(VEvent.Side.Event) + VIdent;
    { the same event stored for several layouts }
    if MatchText(VTarget, VNames) or MatchText(VName, VNames) or SameText(VTarget, VName) then
    begin
      VTarget := VTarget + 'Event' + OrmIdentifier(VEvent.Side.Scope);
      VName := VName + 'Of' + OrmIdentifier(VEvent.Side.Scope);
    end;
    if MatchText(VTarget, VNames) or MatchText(VName, VNames) then
    begin
      Refuse('a method of its name is there already');
      Continue;
    end;
    VNames := VNames + [VTarget, VName];
    if not VHasRow then
      pUnits := pUnits + UnitsOf(VGrid.Units);
    VLines := ['// ' + VEvent.Name + ', stored in the field repository.'];
    if VEvent.Side.Warning <> '' then
      VLines := VLines + ['// On a server: ' + VEvent.Side.Warning + '.'];
    VLines := VLines + ['class procedure ' + ClassOf(pTable) + '.' + VTarget + '(' + VCall.Params + ');'];
    Result := Result + [TFevRegion.Make((if VIdent = '' then 'DataSet' else VIdent) + '.' + VEvent.Side.Scope + '.' + VEvent.Side.Event, VLines + VBody)];
    if VHasRow then
      VRow := VRow + ObjectMethod(pTable, VEvent, VCall, VName, VTarget);
    if VEvent.Side.Event = EVENT_VALIDATE then
      VChecks := VChecks + [VTarget + '(Row.FieldByName(' + QuotedStr(VEvent.Side.Item) + '));'];
  end;
  if Result = nil then
    Exit;
  if VChecks <> nil then
  begin
    VRow := ['', '// Runs every OnValidate event with the values of a row object. The first one that fails raises its own message.',
      'class procedure ' + ClassOf(pTable) + '.' + NAME_VALIDATE_ROW + '(const pObj: Imc' + pTable.Ident + ');'] + WithRow(VChecks) + VRow;
    Result := Result + [TFevRegion.Make(EVENT_REGION_CALL, ['  ' + NAME_VALIDATE_ROW + '(pObj);'])];
  end;
  if VRow <> nil then
  begin
    Delete(VRow, 0, 1); // the blank line in front
    Result := Result + [TFevRegion.Make(EVENT_REGION_ROW, VRow)];
  end;
  Result := Result + [TFevRegion.Make(EVENT_REGION_HEADER, [
    '{ Field events from the field repository (drag-lint --field-events on). Several threads can run them at once: the generated',
    '  methods keep their data in parameters and locals. Stored code must do the same: no variable of a unit, no field outside',
    '  the record it is given. }'])];
end;

end.
