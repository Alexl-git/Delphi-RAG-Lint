program GridRepoModelTests;

{ Console test runner (no DUnitX) of DragLint.Plugin.GridRepoModel (drag-lint 1.60, lane FR-MENU): the command lines of
  `repo read-grid` / `repo write-grid` and the reading of the views of their --json output. One PASS/FAIL line per
  case, a summary line, exit code 1 on any failure.

  GridRepoModelTests                 the unit cases
  GridRepoModelTests --views FILE    the views of a `repo read-grid --json` output, one `name|class|table` line each }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.FieldRepo.Kinds in '..\..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.DfmReadSelection in '..\..\..\src\sql\DRagLint.FieldRepo.DfmReadSelection.pas',
  DragLint.Plugin.FieldSelectModel in '..\..\..\src\delphi-plugin\DragLint.Plugin.FieldSelectModel.pas',
  DragLint.Plugin.GridRepoModel in '..\..\..\src\delphi-plugin\DragLint.Plugin.GridRepoModel.pas';

const
  VIEWS_JSON = '{"verb":"read-grid","mode":"dry-run","plan":"AB12","form":"frmX","dfm":"C:\\x.dfm","views":[' +
    '{"view":"tvOrders","class":"TcxGridDBTableView","dataset":"qOrders","table":"ORDERS","columns":[]},' +
    '{"view":"gridLines","class":"TDBGrid","dataset":"qLines","table":"","columns":[]}],' +
    '"changeSet":{"changes":[]},"applied":0,"written":false,"backups":[]}';

  WRITE_PLAN_JSON = '{"verb":"write-grid","plan":"CD34","view":"tvOrders","columns":[' +
    '{"column":"tvOrdersID","index":0,"field":"ID","new":false},' +
    '{"column":"tvOrdersQTY","index":1,"field":"QTY","new":false},' +
    '{"column":"tvOrdersNOTE","index":2,"field":"NOTE","new":true}],"changeSet":{"changes":[]}}';

var
  GPass, GFail: Integer;

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  if pOk then
  begin
    Inc(GPass);
    WriteLn('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    WriteLn('FAIL ', pName, ' ', pDetail);
  end;
end;

procedure Cases;
var
  Views: TArray<TFsDataset>;
  Error: string;
  Existing: TArray<string>;
begin
  Check('A1 read all grids', GridArgs(SUB_READ_GRID, 'C:\f\u.dfm', '', True) = '--dfm "C:\f\u.dfm" --json', GridArgs(SUB_READ_GRID, 'C:\f\u.dfm', '', True));
  Check('A2 read one view', GridArgs(SUB_READ_GRID, 'C:\f\u.dfm', 'tvA', True) = '--dfm "C:\f\u.dfm" --from tvA --json', GridArgs(SUB_READ_GRID, 'C:\f\u.dfm', 'tvA', True));
  Check('A3 write into a view', GridArgs(SUB_WRITE_GRID, 'C:\f\u.dfm', 'tvA', True) = '--dfm "C:\f\u.dfm" --to tvA --json', GridArgs(SUB_WRITE_GRID, 'C:\f\u.dfm', 'tvA', True));
  Check('A5 apply run has no --json (read)', GridArgs(SUB_READ_GRID, 'C:\f\u.dfm', 'tvA', False) = '--dfm "C:\f\u.dfm" --from tvA', GridArgs(SUB_READ_GRID, 'C:\f\u.dfm', 'tvA', False));
  Check('A6 apply run has no --json (write)', GridArgs(SUB_WRITE_GRID, 'C:\f\u.dfm', 'tvA', False) = '--dfm "C:\f\u.dfm" --to tvA', GridArgs(SUB_WRITE_GRID, 'C:\f\u.dfm', 'tvA', False));
  Check('A7 GridArgs picks the verb', (GridArgs(SUB_READ_GRID, 'C:\f\u.dfm', 'tvA', False) = '--dfm "C:\f\u.dfm" --from tvA')
    and (GridArgs(SUB_WRITE_GRID, 'C:\f\u.dfm', 'tvA', True) = '--dfm "C:\f\u.dfm" --to tvA --json'));
  Check('A4 sub-verbs', (SUB_READ_GRID = 'read-grid') and (SUB_WRITE_GRID = 'write-grid'));
  Check('B1 views parse', ParseGridViews(VIEWS_JSON, Views, Error) and (Error = '') and (Length(Views) = 2), Error);
  Check('B2 first view', (Length(Views) = 2) and (Views[0].Name = 'tvOrders') and (Views[0].DatasetClass = 'TcxGridDBTableView') and (Views[0].TableName = 'ORDERS'));
  Check('B3 TDBGrid without table', (Length(Views) = 2) and (Views[1].Name = 'gridLines') and (Views[1].DatasetClass = 'TDBGrid') and (Views[1].TableName = ''));
  Check('B4 caption reads name (class)', (Length(Views) = 2) and (Views[1].Caption = 'gridLines (TDBGrid)'));
  Check('B5 no views = ok and empty', ParseGridViews('{"views":[]}', Views, Error) and (Length(Views) = 0));
  Check('B6 not JSON = error', not ParseGridViews('exit 1: boom', Views, Error) and (Pos('boom', Error) > 0), Error);
  Check('B7 JSON without views = error', not ParseGridViews('{"verb":"read-grid"}', Views, Error) and (Error <> ''));
  Check('B8 empty output = error', not ParseGridViews('', Views, Error) and (Error <> ''));
  Existing:= GridExistingColumns(WRITE_PLAN_JSON);
  Check('C1 existing columns skip the new one', (Length(Existing) = 2) and (Existing[0] = 'tvOrdersID') and (Existing[1] = 'tvOrdersQTY'));
  Check('C2 no JSON = no columns', Length(GridExistingColumns('exit 1: boom')) = 0);
  Check('C3 selection keeps only existing columns, in designer order, any case',
    string.Join(',', GridColumnsOfSelection(['tvOrdersQTY', 'Button1', 'TVORDERSID', 'tvOrdersNOTE'], Existing)) = 'tvOrdersQTY,tvOrdersID');
  Check('C4 nothing selected = nothing', Length(GridColumnsOfSelection(nil, Existing)) = 0);
  Check('C5 --columns argument', GridColumnsArg(['a', 'b']) = ' --columns "a,b"');
  Check('C6 no columns = no argument (plan id stays the 1.61 one)', GridColumnsArg(nil) = '');
end;

procedure ViewsOf(const pFile: string);
var
  Views: TArray<TFsDataset>;
  Error: string;
  View: TFsDataset;
begin
  if not ParseGridViews(TFile.ReadAllText(pFile), Views, Error) then
  begin
    WriteLn('ERROR ', Error);
    Halt(1);
  end;
  for View in Views do WriteLn(View.Name, '|', View.DatasetClass, '|', View.TableName);
end;

begin
  if (ParamCount = 2) and SameText(ParamStr(1), '--views') then
  begin
    ViewsOf(ParamStr(2));
    Exit;
  end;
  Cases;
  WriteLn('Summary: pass=', GPass, ' fail=', GFail);
  if GFail > 0 then Halt(1);
end.
