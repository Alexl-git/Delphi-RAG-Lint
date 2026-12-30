unit DRagLint.FieldRepoEd.ReconcileModel;

{ drag-lint 1.69 -- lane TT-RECON-VIEW: the data half of the editor's "Reconcile" view (spec SPEC-TT-RECON section 7).

  Holds one `repo reconcile --json` report (contract reconcile/1) in two memory tables: one row per field x property
  (master) and one row per alternative of that row (detail, linked by KEY). The owner's picks live in the master row's
  CHOICE column, spelled exactly as the picks file wants it (`<id>`, `=<value>`, `keep`, `preselect`), so PicksText is
  a plain dump. No SQL of its own: the report and the write both go through the engine verb (RunReconcileEngine). }

interface

uses
  System.Classes,
  System.SysUtils,
  Data.DB,
  FireDAC.Comp.Client;

type
  /// <summary>The report text is not a reconcile/1 report, or the engine verb failed.</summary>
  EReconcileError = class(Exception);

  /// <summary>One reconcile report and the owner's picks against it.</summary>
  /// <remarks>
  /// Rows: KEY, TBL, FIELD, PROPERTY, CLASS, STATUS, CURRENT, WINNER, CHOICE, NALT, NSRC, SILENT, PROVENANCE, WHY,
  /// PICKABLE, PRESELECT_ID (0 = none). Alternatives: KEY, ID, VALUE, VOTES, DATASET_VOTES, GRID_VOTES, PRESELECTED,
  /// IS_CURRENT, IS_FIELDNAME, IS_DEFAULT, SOURCES; filtered to the current row (master-detail on KEY).
  /// WINNER is the preselect until a pick, then the picked value; nothing is written until the picks are applied.
  /// Owns both tables and their data sources. Main thread only.
  /// </remarks>
  TReconcileModel = class(TComponent)  // dl:ok high-response@b3e6 -- REVIEWED 2026-12-12 TT-RECON-VIEW: the model's calls are TDataSet / TJSON accessors; splitting the class would only spread them
  private
    FRows: TFDMemTable;
    FAlts: TFDMemTable;
    FRowsSource: TDataSource;
    FAltsSource: TDataSource;
    FPlan: string;
    FAllRows: Integer;
    FValues: TStringList;
    procedure DefineTables;
    procedure AddRow(const pTable, pField: string; pRow: TObject);
    function AltValue(const pKey: string; pId: Integer): string;
    procedure SetChoice(const pChoice, pWinner: string);
    function AcceptPreselects(const pStatus: string): Integer;
    function RowKey: string;
  public
    /// <summary>Creates the two empty tables.</summary>
    /// <param name="pOwner">Owner component (the view); may be nil.</param>
    constructor Create(pOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Replaces the tables with a report; every pick is dropped.</summary>
    /// <param name="pJson">stdout of `repo reconcile --json` (schema reconcile/1).</param>
    /// <exception cref="EReconcileError">Not JSON, not an object, or another schema than reconcile/1.</exception>
    procedure LoadReport(const pJson: string);
    /// <summary>Picks the current alternative (detail cursor) for the current row.</summary>
    /// <returns>False when the row is not pickable or has no alternative; nothing changes then.</returns>
    function PickCurrentAlternative: Boolean;
    /// <summary>Picks a value the owner typed for the current row (picks-file choice `=value`).</summary>
    /// <param name="pValue">The value as it should be stored; line breaks are kept.</param>
    /// <returns>False when the row is not pickable.</returns>
    function PickTypedValue(const pValue: string): Boolean;
    /// <summary>Marks the current row reconciled with its current repository value (choice `keep`).</summary>
    /// <returns>False when the row is not pickable.</returns>
    function KeepCurrent: Boolean;
    /// <summary>Drops the pick of the current row; WINNER goes back to the preselect.</summary>
    procedure ClearPick;
    /// <summary>Sets choice `preselect` on every pickable row that has a preselect and no pick yet.</summary>
    /// <returns>Number of rows changed.</returns>
    /// <remarks>The engine records decided_by preselect (single for a one-alternative row).</remarks>
    function AcceptAllPreselected: Integer;
    /// <summary>Sets choice `preselect` on every `fill` row without a pick (decided_by single / preselect).</summary>
    /// <returns>Number of rows changed.</returns>
    function AcceptAllFill: Integer;
    /// <summary>The picks file for `repo reconcile --apply --select`.</summary>
    /// <returns>`# plan &lt;plan&gt;` then one `KEY&lt;TAB&gt;choice` line per picked row, CRLF; '' when nothing is picked.</returns>
    function PicksText: string;
    /// <summary>Listed rows of the report.</summary>
    /// <returns>Record count of the master table.</returns>
    function RowCount: Integer;
    /// <summary>Rows with a pick.</summary>
    /// <returns>Rows whose CHOICE is not empty.</returns>
    function PickCount: Integer;
    /// <summary>Rows still to decide: pickable, status tie / conflict / drift / fill, no pick yet.</summary>
    /// <returns>The count shown in the banner.</returns>
    function DecideCount: Integer;
    /// <summary>The report's plan hash ('' before LoadReport).</summary>
    property Plan: string read FPlan;
    /// <summary>Every row of the report (listed or not), from totals.allRows.</summary>
    property AllRows: Integer read FAllRows;
    /// <summary>The master table (one row per field x property).</summary>
    property Rows: TFDMemTable read FRows;
    /// <summary>The detail table (alternatives of the current row).</summary>
    property Alts: TFDMemTable read FAlts;
    /// <summary>Data source of the master table.</summary>
    property RowsSource: TDataSource read FRowsSource;
    /// <summary>Data source of the detail table.</summary>
    property AltsSource: TDataSource read FAltsSource;
  end;

/// <summary>Runs the engine and captures its output; the GUI stays painted while it runs.</summary>
/// <param name="pExe">drag-lint.exe to run.</param>
/// <param name="pArgs">Arguments (quoted here when they hold blanks).</param>
/// <param name="pIdle">Called about every 50 ms while the process runs (e.g. Application.ProcessMessages); may be nil.</param>
/// <param name="pStdErr">Receives stderr (UTF-8 decoded).</param>
/// <returns>stdout (UTF-8 decoded).</returns>
/// <exception cref="EReconcileError">The process could not start, or it exited with a code other than 0 (the message
/// is its stderr).</exception>
function RunReconcileEngine(const pExe: string; const pArgs: TArray<string>; pIdle: TProc;
  out pStdErr: string): string;

/// <summary>A value as one display line: line breaks become `\n`, past 400 characters it is cut with `...`.</summary>
/// <param name="pValue">Any value.</param>
/// <returns>The display text.</returns>
function ReconcileDisplayText(const pValue: string): string;

implementation

uses
  System.Generics.Collections,
  System.JSON,
  System.IOUtils,
  System.StrUtils,
  Winapi.Windows;

const
  SCHEMA_RECONCILE = 'reconcile/1';
  KEY_SIZE = 400;
  NAME_SIZE = 128;
  TEXT_SIZE = 1000;
  WORD_SIZE = 32;
  { field positions of the master table (DefineTables order) }
  KEY_INDEX = 0;
  STATUS_INDEX = 5;
  CHOICE_INDEX = 8;
  PICKABLE_INDEX = 14;
  DISPLAY_MAX = 400;
  IDLE_MS = 50;
  CHOICE_KEEP = 'keep';
  CHOICE_PRESELECT = 'preselect';
  CHOICE_TYPED = '=';
  STATUS_FILL = 'fill';
  DEFAULT_TEXT = '(class default)';
  DECIDE_STATUSES: array[0..3] of string = ('tie', 'conflict', 'drift', STATUS_FILL);

function ReconcileDisplayText(const pValue: string): string;
begin
  Result := pValue.Replace(#13#10, #10).Replace(#10, '\n');
  if Length(Result) > DISPLAY_MAX then
    Result := Copy(Result, 1, DISPLAY_MAX) + '...';
end;

function JStr(pObj: TJSONObject; const pName: string): string;
var
  V: TJSONValue;
begin
  V := pObj.GetValue(pName);
  Result := if (V = nil) or (V is TJSONNull) then '' else V.Value;
end;

function JInt(pObj: TJSONObject; const pName: string): Integer;
var
  V: TJSONValue;
begin
  V := pObj.GetValue(pName);
  Result := if V is TJSONNumber then TJSONNumber(V).AsInt else 0;
end;

function JBool(pObj: TJSONObject; const pName: string): Boolean;
var
  V: TJSONValue;
begin
  V := pObj.GetValue(pName);
  Result := (V is TJSONBool) and TJSONBool(V).AsBoolean;
end;

function JArr(pObj: TJSONObject; const pName: string): TJSONArray;
var
  V: TJSONValue;
begin
  V := pObj.GetValue(pName);
  Result := if V is TJSONArray then TJSONArray(V) else nil;
end;

{ "D uRc1.dfm frmRc1 tblT.tblTA:7; G uRc1.dfm frmRc1 view.column:52" }
function SourcesText(pSources: TJSONArray): string;
var
  Item: TJSONValue;
  S: TJSONObject;
  Part: string;
begin
  Result := '';
  if pSources = nil then
    Exit;
  for Item in pSources do
  begin
    S := Item as TJSONObject;
    Part := if not SameText(JStr(S, 'kind'), 'dataset') then
      Format('%s %s %s %s.%s:%d', [if SameText(JStr(S, 'kind'), 'grid') then 'G' else 'C', ExtractFileName(JStr(S, 'dfm')), JStr(S, 'form'), JStr(S, 'view'),
        JStr(S, 'column'), JInt(S, 'line')])
    else
      Format('D %s %s %s.%s:%d', [ExtractFileName(JStr(S, 'dfm')), JStr(S, 'form'), JStr(S, 'dataset'),
        JStr(S, 'component'), JInt(S, 'line')]);
    Result := if Result = '' then Part else Result + '; ' + Part;
  end;
end;

{ TReconcileModel }

constructor TReconcileModel.Create(pOwner: TComponent);
begin
  inherited Create(pOwner);
  FValues := TStringList.Create;
  FRows := TFDMemTable.Create(Self);
  FAlts := TFDMemTable.Create(Self);
  FRowsSource := TDataSource.Create(Self);
  FRowsSource.DataSet := FRows;
  FAltsSource := TDataSource.Create(Self);
  FAltsSource.DataSet := FAlts;
  DefineTables;
end;

destructor TReconcileModel.Destroy;
begin
  FValues.Free;
  inherited;
end;

procedure TReconcileModel.DefineTables;
begin
  FRows.FieldDefs.Add('KEY', ftWideString, KEY_SIZE);
  FRows.FieldDefs.Add('TBL', ftWideString, NAME_SIZE);
  FRows.FieldDefs.Add('FIELD', ftWideString, NAME_SIZE);
  FRows.FieldDefs.Add('PROPERTY', ftWideString, NAME_SIZE);
  FRows.FieldDefs.Add('CLASS', ftWideString, WORD_SIZE);
  FRows.FieldDefs.Add('STATUS', ftWideString, WORD_SIZE);
  FRows.FieldDefs.Add('CURRENT', ftWideString, TEXT_SIZE);
  FRows.FieldDefs.Add('WINNER', ftWideString, TEXT_SIZE);
  FRows.FieldDefs.Add('CHOICE', ftWideString, WORD_SIZE);
  FRows.FieldDefs.Add('NALT', ftInteger);
  FRows.FieldDefs.Add('NSRC', ftInteger);
  FRows.FieldDefs.Add('SILENT', ftInteger);
  FRows.FieldDefs.Add('PROVENANCE', ftWideString, TEXT_SIZE);
  FRows.FieldDefs.Add('WHY', ftWideString, TEXT_SIZE);
  FRows.FieldDefs.Add('PICKABLE', ftBoolean);
  FRows.FieldDefs.Add('PRESELECT_ID', ftInteger);
  FRows.CreateDataSet;
  FAlts.FieldDefs.Add('KEY', ftWideString, KEY_SIZE);
  FAlts.FieldDefs.Add('ID', ftInteger);
  FAlts.FieldDefs.Add('VALUE', ftWideString, TEXT_SIZE);
  FAlts.FieldDefs.Add('VOTES', ftInteger);
  FAlts.FieldDefs.Add('DATASET_VOTES', ftInteger);
  FAlts.FieldDefs.Add('GRID_VOTES', ftInteger);
  FAlts.FieldDefs.Add('PRESELECTED', ftBoolean);
  FAlts.FieldDefs.Add('IS_CURRENT', ftBoolean);
  FAlts.FieldDefs.Add('IS_FIELDNAME', ftBoolean);
  FAlts.FieldDefs.Add('IS_DEFAULT', ftBoolean);
  FAlts.FieldDefs.Add('SOURCES', ftWideString, TEXT_SIZE);
  FAlts.IndexFieldNames := 'KEY;ID';
  FAlts.CreateDataSet;
  FAlts.MasterSource := FRowsSource;
  FAlts.MasterFields := 'KEY';
end;

{ The full (uncut) value of an alternative; the table holds the display text only. }
function TReconcileModel.AltValue(const pKey: string; pId: Integer): string;
begin
  Result := FValues.Values[pKey + '#' + IntToStr(pId)];
end;

procedure TReconcileModel.AddRow(const pTable, pField: string; pRow: TObject);
var
  Row, Alt: TJSONObject;
  Alts: TJSONArray;
  Item: TJSONValue;
  Sources, PreId: Integer;
  Key, Value: string;
begin
  Row := pRow as TJSONObject;
  Key := JStr(Row, 'key');
  Alts := JArr(Row, 'alternatives');
  PreId := JInt(Row, 'preselectId');
  Sources := 0;
  if Alts <> nil then
    for Item in Alts do
    begin
      Alt := Item as TJSONObject;
      Value := if JBool(Alt, 'isDefault') then DEFAULT_TEXT else JStr(Alt, 'value');
      FValues.AddPair(Key + '#' + IntToStr(JInt(Alt, 'id')), Value.Replace(#13#10, #10));
      Inc(Sources, JInt(Alt, 'votes'));
      FAlts.AppendRecord([Key, JInt(Alt, 'id'), ReconcileDisplayText(Value), JInt(Alt, 'votes'),
        JInt(Alt, 'datasetVotes'), JInt(Alt, 'gridVotes'), JInt(Alt, 'id') = PreId, JBool(Alt, 'isCurrent'),
        JBool(Alt, 'isFieldName'), JBool(Alt, 'isDefault'), ReconcileDisplayText(SourcesText(JArr(Alt, 'sources')))]);
    end;
  FRows.AppendRecord([Key, pTable, pField, JStr(Row, 'property'), JStr(Row, 'class'), JStr(Row, 'status'),
    ReconcileDisplayText(JStr(Row, 'current')), ReconcileDisplayText(JStr(Row, 'preselect')), '',
    if Alts = nil then 0 else Alts.Count, Sources, JInt(Row, 'silent'), JStr(Row, 'currentProvenance'),
    JStr(Row, 'why'), JBool(Row, 'pickable'), PreId]);
end;

procedure TReconcileModel.LoadReport(const pJson: string);
var
  Root: TJSONValue;
  Obj, Field, Totals: TJSONObject;
  Fields, Rows: TJSONArray;
  FieldItem, RowItem: TJSONValue;
begin
  Root := TJSONObject.ParseJSONValue(pJson);
  try
    if Root is not TJSONObject then
      raise EReconcileError.Create('the engine output is not a JSON object');
    Obj := TJSONObject(Root);
    if JStr(Obj, 'schema') <> SCHEMA_RECONCILE then
      raise EReconcileError.CreateFmt('report schema "%s", expected %s', [JStr(Obj, 'schema'), SCHEMA_RECONCILE]);
    FPlan := JStr(Obj, 'plan');
    Totals := Obj.GetValue('totals') as TJSONObject;
    FAllRows := if Totals = nil then 0 else JInt(Totals, 'allRows');
    FValues.Clear;
    FAlts.DisableControls;
    FRows.DisableControls;
    try
      FAlts.EmptyDataSet;
      FRows.EmptyDataSet;
      Fields := JArr(Obj, 'fields');
      if Fields <> nil then
        for FieldItem in Fields do
        begin
          Field := FieldItem as TJSONObject;
          Rows := JArr(Field, 'rows');
          if Rows <> nil then
            for RowItem in Rows do
              AddRow(JStr(Field, 'table'), JStr(Field, 'field'), RowItem);
        end;
      FRows.First;
    finally
      FRows.EnableControls;
      FAlts.EnableControls;
    end;
  finally
    Root.Free;
  end;
end;

function TReconcileModel.RowKey: string;
begin
  Result := FRows.FieldByName('KEY').AsString;
end;

procedure TReconcileModel.SetChoice(const pChoice, pWinner: string);
begin
  FRows.Edit;
  FRows.FieldByName('CHOICE').AsString := pChoice;
  FRows.FieldByName('WINNER').AsString := ReconcileDisplayText(pWinner);
  FRows.Post;
end;

function TReconcileModel.PickCurrentAlternative: Boolean;
var
  Id: Integer;
begin
  Result := (not FRows.IsEmpty) and FRows.FieldByName('PICKABLE').AsBoolean and (not FAlts.IsEmpty);
  if not Result then
    Exit;
  Id := FAlts.FieldByName('ID').AsInteger;
  SetChoice(IntToStr(Id), AltValue(RowKey, Id));
end;

function TReconcileModel.PickTypedValue(const pValue: string): Boolean;
begin
  Result := (not FRows.IsEmpty) and FRows.FieldByName('PICKABLE').AsBoolean;
  if Result then
    SetChoice(CHOICE_TYPED + pValue.Replace(#13#10, #10).Replace('\', '\\').Replace(#10, '\n'), pValue);
end;

function TReconcileModel.KeepCurrent: Boolean;
begin
  Result := (not FRows.IsEmpty) and FRows.FieldByName('PICKABLE').AsBoolean;
  if Result then
    SetChoice(CHOICE_KEEP, FRows.FieldByName('CURRENT').AsString);
end;

procedure TReconcileModel.ClearPick;
var
  PreId: Integer;
begin
  if FRows.IsEmpty then
    Exit;
  PreId := FRows.FieldByName('PRESELECT_ID').AsInteger;
  SetChoice('', if PreId = 0 then '' else AltValue(RowKey, PreId));
end;

function TReconcileModel.AcceptPreselects(const pStatus: string): Integer;
var
  Mark: TBookmark;
  LPickable, LPre, LChoice, LStatus: TField;
begin
  Result := 0;
  LPickable := FRows.FieldByName('PICKABLE');
  LPre := FRows.FieldByName('PRESELECT_ID');
  LChoice := FRows.FieldByName('CHOICE');
  LStatus := FRows.FieldByName('STATUS');
  Mark := FRows.GetBookmark;
  FRows.DisableControls;
  try
    FRows.First;
    while not FRows.Eof do
    begin
      if LPickable.AsBoolean and (LPre.AsInteger > 0) and (LChoice.AsString = '')
        and ((pStatus = '') or (LStatus.AsString = pStatus)) then
      begin
        SetChoice(CHOICE_PRESELECT, AltValue(RowKey, LPre.AsInteger));
        Inc(Result);
      end;
      FRows.Next;
    end;
    FRows.GotoBookmark(Mark);
  finally
    FRows.FreeBookmark(Mark);
    FRows.EnableControls;
  end;
end;

function TReconcileModel.AcceptAllPreselected: Integer;
begin
  Result := AcceptPreselects('');
end;

function TReconcileModel.AcceptAllFill: Integer;
begin
  Result := AcceptPreselects(STATUS_FILL);
end;

function TReconcileModel.PicksText: string;
var
  Lines: TStringList;
  Clone: TFDMemTable;
begin
  Result := '';
  Lines := TStringList.Create;
  Clone := TFDMemTable.Create(nil);
  try
    Lines.LineBreak := #13#10;
    Clone.CloneCursor(FRows, True);
    Clone.First;
    while not Clone.Eof do
    begin
      if Clone.Fields[CHOICE_INDEX].AsString <> '' then
        Lines.Add(Clone.Fields[KEY_INDEX].AsString + #9 + Clone.Fields[CHOICE_INDEX].AsString);
      Clone.Next;
    end;
    if Lines.Count > 0 then
    begin
      Lines.Insert(0, '# plan ' + FPlan);
      Result := Lines.Text;
    end;
  finally
    Clone.Free;
    Lines.Free;
  end;
end;

function TReconcileModel.RowCount: Integer;
begin
  Result := FRows.RecordCount;
end;

function TReconcileModel.PickCount: Integer;
var
  Clone: TFDMemTable;
begin
  Result := 0;
  Clone := TFDMemTable.Create(nil);
  try
    Clone.CloneCursor(FRows, True);
    Clone.First;
    while not Clone.Eof do
    begin
      if Clone.Fields[CHOICE_INDEX].AsString <> '' then
        Inc(Result);
      Clone.Next;
    end;
  finally
    Clone.Free;
  end;
end;

function TReconcileModel.DecideCount: Integer;
var
  Clone: TFDMemTable;
  Status: string;
begin
  Result := 0;
  Clone := TFDMemTable.Create(nil);
  try
    Clone.CloneCursor(FRows, True);
    Clone.First;
    while not Clone.Eof do
    begin
      Status := Clone.Fields[STATUS_INDEX].AsString;
      if Clone.Fields[PICKABLE_INDEX].AsBoolean and (Clone.Fields[CHOICE_INDEX].AsString = '')
        and MatchStr(Status, DECIDE_STATUSES) then
        Inc(Result);
      Clone.Next;
    end;
  finally
    Clone.Free;
  end;
end;

{ Engine runner: stdout and stderr go to two temp files (no pipe can fill up and block the child). }

function QuoteArg(const pArg: string): string;
begin
  Result := if (pArg = '') or (pArg.IndexOfAny([' ', #9]) >= 0) then '"' + pArg + '"' else pArg;
end;

function InheritableFile(const pPath: string): THandle;
var
  Sa: TSecurityAttributes;
begin
  Sa := Default(TSecurityAttributes);
  Sa.nLength := SizeOf(Sa);
  Sa.bInheritHandle := True;
  Result := CreateFile(PChar(pPath), GENERIC_WRITE, FILE_SHARE_READ, @Sa, CREATE_ALWAYS, FILE_ATTRIBUTE_TEMPORARY, 0);
  if Result = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
end;

function ReadUtf8(const pPath: string): string;
begin
  Result := if TFile.Exists(pPath) then TFile.ReadAllText(pPath, TEncoding.UTF8) else '';
end;

function RunReconcileEngine(const pExe: string; const pArgs: TArray<string>; pIdle: TProc;
  out pStdErr: string): string;
var
  Base, OutPath, ErrPath, Cmd: string;
  OutH, ErrH: THandle;
  Si: TStartupInfo;
  Pi: TProcessInformation;
  Arg: string;
  Code: DWORD;
begin
  if not TFile.Exists(pExe) then
    raise EReconcileError.CreateFmt('engine not found: %s', [pExe]);
  Base := TPath.Combine(TPath.GetTempPath, Format('dl-field-repo-reconcile-%d-%d', [GetCurrentProcessId, GetTickCount]));
  OutPath := Base + '.out';
  ErrPath := Base + '.err';
  Cmd := QuoteArg(pExe);
  for Arg in pArgs do
    Cmd := Cmd + ' ' + QuoteArg(Arg);
  OutH := InheritableFile(OutPath);
  try
    ErrH := InheritableFile(ErrPath);
    try
      Si := Default(TStartupInfo);
      Si.cb := SizeOf(Si);
      Si.dwFlags := STARTF_USESTDHANDLES or STARTF_USESHOWWINDOW;
      Si.wShowWindow := SW_HIDE;
      Si.hStdInput := 0;
      Si.hStdOutput := OutH;
      Si.hStdError := ErrH;
      UniqueString(Cmd);
      if not CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, nil, Si, Pi) then  // dl:ok taint-command-injection@6d72 -- REVIEWED 2026-12-12 TT-RECON-VIEW: the engine path is the user's own choice (--engine / file dialog), passed as lpApplicationName, never parsed out of the command line
        raise EReconcileError.CreateFmt('cannot start %s: %s', [pExe, SysErrorMessage(GetLastError)]);
    finally
      CloseHandle(ErrH);
    end;
  finally
    CloseHandle(OutH);
  end;
  try
    CloseHandle(Pi.hThread);
    while WaitForSingleObject(Pi.hProcess, IDLE_MS) = WAIT_TIMEOUT do
      if Assigned(pIdle) then
        pIdle();
    GetExitCodeProcess(Pi.hProcess, Code);
  finally
    CloseHandle(Pi.hProcess);
  end;
  try
    Result := ReadUtf8(OutPath);
    pStdErr := ReadUtf8(ErrPath).Trim;
  finally
    DeleteFile(PChar(OutPath));  // dl:ok ignored-must-use-result@afb1 -- REVIEWED 2026-12-12 TT-RECON-VIEW: best-effort temp cleanup; a left-over file in TEMP is harmless
    DeleteFile(PChar(ErrPath));  // dl:ok ignored-must-use-result@178e -- REVIEWED 2026-12-12 TT-RECON-VIEW: best-effort temp cleanup; a left-over file in TEMP is harmless
  end;
  if Code <> 0 then
    raise EReconcileError.CreateFmt('engine exit %d: %s', [Code, pStdErr]);
end;

end.
