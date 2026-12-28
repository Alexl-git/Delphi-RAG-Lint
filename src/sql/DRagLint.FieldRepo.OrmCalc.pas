unit DRagLint.FieldRepo.OrmCalc;

{ drag-lint 2.9 -- lane FEV29-B: the part of a generated row object (u<TABLE>.PAS, i<TABLE>.PAS) that runs stored code.

  A calculated field marked server or both becomes a method on a dataset, so the form and the server run the same text:
  an OnCalcFields handler of the form calls Tmc<TABLE>.CalcFields, and the row object calls it for its own values. The
  methods run in the order their fields depend on each other.
  EventRow gives the values of the object as one row with real fields; TakeEventRow takes changed columns back. }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.OrmGen,
  DRagLint.FieldRepo.EventRow,
  DRagLint.FieldRepo.EventRegions, // dl:unit DRagLint.FieldRepo.EventRegions accepted -- the names of the event regions have one source
  DRagLint.FieldRepo.EventSide; // dl:unit DRagLint.FieldRepo.EventSide accepted -- the scope words are those of the repository reader

type
  /// <summary>One stored event of a table with its code.</summary>
  /// <remarks>A value type; no ownership.</remarks>
  TFevEvent = record
    /// <summary>Owner, field, event, side and warning.</summary>
    Side: TFrEventSide;
    /// <summary>The stored code.</summary>
    Body: string;
    /// <summary>FIELD.Event, for messages.</summary>
    /// <returns>e.g. QTY.OnValidate.</returns>
    function Name: string;
  end;

  /// <summary>A stored event the generated units do not get.</summary>
  /// <remarks>A value type; no ownership.</remarks>
  TFevRefusal = record
    Event: TFevEvent;
    /// <summary>Why not.</summary>
    Reason: string;
  end;

  /// <summary>What the event code of one table needs to know.</summary>
  /// <remarks>A value type; no ownership. Filled by LoadEventTable.</remarks>
  TFevTable = record
    /// <summary>TABLE_NAME.</summary>
    Table: string;
    /// <summary>The name in Imc&lt;TABLE&gt;.</summary>
    Ident: string;
    /// <summary>The columns of the row.</summary>
    Columns: TArray<TFevField>;
    /// <summary>The calculated fields of the row, each after the ones it reads.</summary>
    Calcs: TArray<TFevField>;
    /// <summary>The code of each of Calcs.</summary>
    CalcEvents: TArray<TFevEvent>;
    /// <summary>The other events marked server or both.</summary>
    Events: TArray<TFevEvent>;
    /// <summary>`FIELD=why` for every field the row does not have.</summary>
    Absent: TArray<string>;
    /// <summary>The calculated fields that are not generated.</summary>
    Refused: TArray<TFevRefusal>;
    /// <summary>Whether anything of the table runs on the server.</summary>
    /// <returns>False = the units get no event code.</returns>
    function HasCode: Boolean;
    /// <summary>A field of the row.</summary>
    /// <param name="pName">FIELD_NAME.</param>
    /// <param name="pField">Receives it.</param>
    /// <returns>False when the row does not have it.</returns>
    function Find(const pName: string; out pField: TFevField): Boolean;
    /// <summary>Why the row does not have a field.</summary>
    /// <param name="pName">FIELD_NAME.</param>
    /// <returns>e.g. `COLOR is a lookup field`.</returns>
    function WhyAbsent(const pName: string): string;
    /// <summary>Stored code as it stands in a generated method.</summary>
    /// <param name="pBody">The stored code.</param>
    /// <param name="pDataSet">The expression for the dataset, e.g. `Sender.DataSet`.</param>
    /// <param name="pLines">Receives the lines `begin` to `end;`.</param>
    /// <returns>'' or why the code cannot be generated.</returns>
    function Expand(const pBody, pDataSet: string; out pLines: TArray<string>): string;
  end;

/// <summary>Reads the fields and the stored events of a table.</summary>
/// <param name="pRepo">An open repository.</param>
/// <param name="pGen">The generator; its table is loaded by this call.</param>
/// <param name="pTable">TABLE_NAME.</param>
/// <returns>The table.</returns>
function LoadEventTable(pRepo: TFDConnection; pGen: TOrmGenerator; const pTable: string): TFevTable;

/// <summary>The event regions of u&lt;TABLE&gt;.PAS.</summary>
/// <param name="pTable">The table.</param>
/// <returns>The regions; nil when the table has no code for the server.</returns>
function OrmClassRegions(const pTable: TFevTable): TArray<TFevRegion>;

/// <summary>The event region of i&lt;TABLE&gt;.PAS.</summary>
/// <param name="pTable">The table.</param>
/// <returns>The declarations; nil when the table has no code for the server.</returns>
function OrmInterfaceRegions(const pTable: TFevTable): TArray<TFevRegion>;

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils,
  System.StrUtils,
  DRagLint.FieldRepo.Schema, // dl:unit DRagLint.FieldRepo.Schema accepted -- the scope of a field event is a value of that schema
  DRagLint.FieldRepo.Kinds,
  DRagLint.FieldRepo.HandlersRegions, // dl:unit DRagLint.FieldRepo.HandlersRegions accepted -- the line end of a region belongs to the unit that writes regions
  DRagLint.FieldRepo.Handlers,
  DRagLint.FieldRepo.OrmNames;

const
  KIND_DATA = 1;
  KIND_CALC = 2;
  KIND_LOOKUP = 3;
  KIND_INTERNAL_CALC = 4;
  FC_NAME = 0;
  FC_KIND = 1;
  FC_VAR_TYPE = 2;
  FC_AS_TYPE = 3;
  FC_TYPE = 4;
  FC_SIZE = 5;
  SQL_ROW = 'SELECT "FIELD_NAME", "FIELD_KIND", "VAR_TYPE", "FIELD_AS_TYPE", "FIELD_TYPE", "FIELD_SIZE" FROM "DL_FIELDS_INFO" ' +
    'WHERE "TABLE_NAME" = :T ORDER BY "FIELD_NAME"';
  NAME_EVENT_ROW = 'EventRow';
  NAME_TAKE_ROW = 'TakeEventRow';
  NAME_CALC_FIELDS = 'CalcFields';
  DOC_EVENT_ROW = 'The values of this object as one row, with the calculated fields. The caller frees it.';
  DOC_TAKE_ROW = 'Takes back the columns that event code has changed in a row of EventRow.';
  DOC_CALC_FIELD = 'The calculated field ';

function TFevEvent.Name: string;
begin
  Result := (if Side.Item = '' then '' else Side.Item + '.') + Side.Event;
end;

function TFevTable.HasCode: Boolean;
begin
  Result := (Calcs <> nil) or (Events <> nil);
end;

function TFevTable.Find(const pName: string; out pField: TFevField): Boolean;
var
  VField: TFevField;
begin
  Result := False;
  for VField in Columns + Calcs do
    if SameText(VField.Column, pName) then
    begin
      pField := VField;
      Exit(True);
    end;
end;

function TFevTable.WhyAbsent(const pName: string): string;
var
  VLine: string;
begin
  for VLine in Absent do
    if StartsText(pName + '=', VLine) then
      Exit(pName + ' ' + VLine.Substring(pName.Length + 1));
  Result := pName + ' is no field of ' + Table;
end;

function TFevTable.Expand(const pBody, pDataSet: string; out pLines: TArray<string>): string;
var
  VMacro: TFrMacro;
  VField: TFevField;
  VFields: TArray<TFrhField>;
  VHandler: TFrhField;
  VText: string;
begin
  pLines := nil;
  if Length(ForeignMacros(pBody)) = 0 then
    for VMacro in ParseMacros(pBody) do
      if not Find(VMacro.Name, VField) then
        Exit('the code reads ' + VMacro.Name + ': ' + WhyAbsent(VMacro.Name));
  VFields := nil;
  for VField in Columns + Calcs do
  begin
    VHandler := Default(TFrhField);
    VHandler.Column := VField.Column;
    VHandler.CompName := pDataSet + '.FieldByName(' + QuotedStr(VField.Column) + ')';
    VFields := VFields + [VHandler];
  end;
  if EventRegionContent(VFields, pBody, VText, Result) then
  begin
    Result := '';
    pLines := VText.TrimRight.Replace(DLFR_CRLF, #10).Split([#10]);
  end;
end;

{ Orders the calculated fields and drops the ones that cannot run; what reads a dropped one is dropped too. }
procedure SettleCalcs(var pTable: TFevTable);
var
  VI: Integer;
  VReason, VCycle: string;
  VLines: TArray<string>;
  VOrder, VFields: TArray<TFrhField>;
  VField: TFrhField;
  VCalcs: TArray<TFevField>;
  VEvents: TArray<TFevEvent>;
  VDropped: Boolean;

  procedure Drop(pIndex: Integer; const pWhy: string);
  var
    VRefusal: TFevRefusal;
  begin
    VRefusal.Event := pTable.CalcEvents[pIndex];
    VRefusal.Reason := pWhy;
    pTable.Refused := pTable.Refused + [VRefusal];
    pTable.Absent := pTable.Absent + [pTable.Calcs[pIndex].Column + '=is a calculated field that is not generated'];
    Delete(pTable.Calcs, pIndex, 1);
    Delete(pTable.CalcEvents, pIndex, 1);
    VDropped := True;
  end;

  function IsTaken(const pName: string; pSelf: Integer): Boolean;
  var
    VColumn: TFevField;
    VOther: Integer;
  begin
    Result := MatchText(pName, [NAME_EVENT_ROW, NAME_TAKE_ROW, NAME_CALC_FIELDS]);
    for VColumn in pTable.Columns do
      Result := Result or SameText(VColumn.Ident, pName);
    for VOther := 0 to pSelf - 1 do
      Result := Result or MatchText(pName, ['Calc' + pTable.Calcs[VOther].Ident, pTable.Calcs[VOther].Ident + 'Calc']);
  end;

begin
  repeat
    VDropped := False;
    for VI := High(pTable.Calcs) downto 0 do
    begin
      if pTable.Calcs[VI].FieldType = '' then
        VReason := 'the repository has no type for the field'
      else if IsTaken('Calc' + pTable.Calcs[VI].Ident, VI) or IsTaken(pTable.Calcs[VI].Ident + 'Calc', VI) then
        VReason := 'a method of its name is there already'
      else
        VReason := pTable.Expand(pTable.CalcEvents[VI].Body, 'DataSet', VLines);
      if VReason <> '' then
        Drop(VI, VReason);
    end;
  until not VDropped;
  VFields := nil;
  for VI := 0 to High(pTable.Calcs) do
  begin
    VField := Default(TFrhField);
    VField.Column := pTable.Calcs[VI].Column;
    VField.CompName := VField.Column;
    VField.IsCalc := True;
    VField.Body := pTable.CalcEvents[VI].Body;
    VFields := VFields + [VField];
  end;
  VOrder := CalcFieldOrder(VFields, VCycle);
  if VCycle <> '' then
  begin
    { no order: none of them can be trusted, as in gen-calc }
    for VI := High(pTable.Calcs) downto 0 do
      Drop(VI, 'calc cycle ' + VCycle);
    Exit;
  end;
  VCalcs := nil;
  VEvents := nil;
  for VField in VOrder do
    for VI := 0 to High(pTable.Calcs) do
      if SameText(pTable.Calcs[VI].Column, VField.Column) then
      begin
        VCalcs := VCalcs + [pTable.Calcs[VI]];
        VEvents := VEvents + [pTable.CalcEvents[VI]];
      end;
  pTable.Calcs := VCalcs;
  pTable.CalcEvents := VEvents;
end;

function LoadEventTable(pRepo: TFDConnection; pGen: TOrmGenerator; const pTable: string): TFevTable;
var
  VSides: TArray<TFrEventSide>;
  VBodies: TArray<string>;
  VCalcs: TArray<TFevEvent>;
  VEvent: TFevEvent;
  VBin: TArray<TOrmBinField>;
  VQuery: TFDQuery;
  VI: Integer;
  VName: string;

  procedure AddColumn;
  var
    VColumn: TOrmBinField;
    VField: TFevField;
  begin
    for VColumn in VBin do
      if SameText(VColumn.Column, VName) then
      begin
        VField := RowFieldOf(VColumn, VQuery.Fields[FC_AS_TYPE].AsString, VQuery.Fields[FC_TYPE].AsInteger, VQuery.Fields[FC_SIZE].AsInteger);
        if VField.FieldType <> '' then
          Result.Columns := Result.Columns + [VField]
        else
          Result.Absent := Result.Absent + [VName + '=is a ' + VColumn.VarType + ' column; event code cannot read it on a server'];
      end;
  end;

  procedure AddCalc;
  var
    VCalc: TFevEvent;
  begin
    for VCalc in VCalcs do
      if SameText(VCalc.Side.Item, VName) then
      begin
        Result.Calcs := Result.Calcs + [CalcFieldOf(VName, VQuery.Fields[FC_VAR_TYPE].AsString,
          VQuery.Fields[FC_AS_TYPE].AsString, VQuery.Fields[FC_TYPE].AsInteger, VQuery.Fields[FC_SIZE].AsInteger)];
        Result.CalcEvents := Result.CalcEvents + [VCalc];
        Exit;
      end;
    Result.Absent := Result.Absent + [VName + '=is a calculated field of the client only'];
  end;

begin
  Result := Default(TFevTable);
  Result.Table := pTable;
  Result.Ident := OrmIdentifier(pTable);
  VCalcs := nil;
  VSides := LoadEventCode(pRepo, pTable, VBodies);
  for VI := 0 to High(VSides) do
  begin
    if SameText(VSides[VI].Side, EVENT_SIDE_CLIENT) or (VSides[VI].Scope = EVENT_SCOPE_VIEW) then
      Continue;
    VEvent.Side := VSides[VI];
    VEvent.Body := VBodies[VI];
    if (VEvent.Side.Event = EVENT_CALC) and (VEvent.Side.Scope = REPO_LAYOUT_FIELD) then
      VCalcs := VCalcs + [VEvent]
    else
      Result.Events := Result.Events + [VEvent];
  end;
  if (VCalcs = nil) and (Result.Events = nil) then
    Exit;
  pGen.LoadTable(pTable);
  VBin := pGen.BinFields;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    OpenWide(VQuery, SQL_ROW, [pTable]);
    while not VQuery.Eof do
    begin
      VName := VQuery.Fields[FC_NAME].AsString.TrimRight;
      case VQuery.Fields[FC_KIND].AsInteger of
        KIND_DATA: AddColumn;
        KIND_CALC, KIND_INTERNAL_CALC: AddCalc;
        KIND_LOOKUP: Result.Absent := Result.Absent + [VName + '=is a lookup field'];
      end;
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
  SettleCalcs(Result);
end;

{ The method that fills the row. }
function RowRegion(const pTable: TFevTable): TFevRegion;
var
  VClass, VCell: string;
  VLines: TArray<string>;
  VField: TFevField;
begin
  VClass := 'Tmc' + pTable.Ident;
  VLines := ['// ' + DOC_EVENT_ROW, 'function ' + VClass + '.' + NAME_EVENT_ROW + ': TMicEventRow;', 'begin',
    '  Result:= TMicEventRow.Create(nil);', '  try'];
  for VField in pTable.Columns + pTable.Calcs do
    VLines := VLines + ['    Result.Add(' + QuotedStr(VField.Column) + ', ' + VField.FieldType + ');'];
  VLines := VLines + ['    Result.Start;'];
  for VField in pTable.Columns do
  begin
    VCell := 'Result.FieldByName(' + QuotedStr(VField.Column) + ')';
    VLines := VLines + ['    ' + VField.Load.Replace('%0:s', VCell).Replace('%1:s', 'Self')];
  end;
  if pTable.Calcs <> nil then
    VLines := VLines + ['    ' + NAME_CALC_FIELDS + '(Result);'];
  VLines := VLines + ['    Result.Keep;', '  except', '    Result.Free;', '    raise;', '  end;', 'end;', '',
    '// ' + DOC_TAKE_ROW, 'procedure ' + VClass + '.' + NAME_TAKE_ROW + '(pRow: TMicEventRow);', 'begin'];
  for VField in pTable.Columns do
  begin
    VCell := 'pRow.FieldByName(' + QuotedStr(VField.Column) + ')';
    VLines := VLines + ['  if pRow.Changed(' + QuotedStr(VField.Column) + ') then',
      '    ' + VField.Store.Replace('%0:s', VCell).Replace('%1:s', 'Self')];
  end;
  VLines := VLines + ['end;'];
  if pTable.Calcs <> nil then
  begin
    VLines := VLines + ['', '// Runs the calculated fields in the order they depend on each other; an OnCalcFields handler can call it.',
      'class procedure ' + VClass + '.' + NAME_CALC_FIELDS + '(DataSet: TDataSet);', 'begin'];
    for VField in pTable.Calcs do
      VLines := VLines + ['  ' + VField.Ident + 'Calc(DataSet);'];
    VLines := VLines + ['end;'];
  end;
  for VField in pTable.Calcs do
    VLines := VLines + ['', '// ' + DOC_CALC_FIELD + VField.Column + '.',
      'function ' + VClass + '.Calc' + VField.Ident + ': ' + VField.ValueType + ';', 'var', '  Row: TMicEventRow;', 'begin',
      '  Row:= ' + NAME_EVENT_ROW + ';', '  try', '    Result:= Row.FieldByName(' + QuotedStr(VField.Column) + ').' + VField.Accessor + ';',
      '  finally', '    Row.Free;', '  end;', 'end;'];
  Result := TFevRegion.Make(EVENT_REGION_ROW, VLines);
end;

function OrmClassRegions(const pTable: TFevTable): TArray<TFevRegion>;
var
  VI: Integer;
  VLines, VBody: TArray<string>;
  VField: TFevField;
begin
  Result := nil;
  if not pTable.HasCode then
    Exit;
  for VI := 0 to High(pTable.Calcs) do
  begin
    VField := pTable.Calcs[VI];
    if pTable.Expand(pTable.CalcEvents[VI].Body, 'DataSet', VBody) <> '' then
      Continue; // LoadEventTable has dropped these
    VLines := ['// The calculation of ' + VField.Column + ', stored in the field repository.'];
    if pTable.CalcEvents[VI].Side.Warning <> '' then
      VLines := VLines + ['// On a server: ' + pTable.CalcEvents[VI].Side.Warning + '.'];
    VLines := VLines + ['class procedure Tmc' + pTable.Ident + '.' + VField.Ident + 'Calc(DataSet: TDataSet);'];
    Result := Result + [TFevRegion.Make(VField.Ident + '.' + EVENT_CALC, VLines + VBody)];
  end;
  Result := Result + [RowRegion(pTable)];
end;

function OrmInterfaceRegions(const pTable: TFevTable): TArray<TFevRegion>;
const
  DOC = '    /// <summary>%s</summary>';
var
  VLines: TArray<string>;
  VField: TFevField;
begin
  Result := nil;
  if not pTable.HasCode then
    Exit;
  VLines := [Format(DOC, [DOC_EVENT_ROW]), '    function ' + NAME_EVENT_ROW + ': TMicEventRow;',
    Format(DOC, [DOC_TAKE_ROW]), '    procedure ' + NAME_TAKE_ROW + '(pRow: TMicEventRow);'];
  for VField in pTable.Calcs do
    VLines := VLines + [Format(DOC, [DOC_CALC_FIELD + VField.Column + '.']), '    function Calc' + VField.Ident + ': ' + VField.ValueType + ';'];
  Result := [TFevRegion.Make(EVENT_REGION_DECL, VLines)];
end;

end.
