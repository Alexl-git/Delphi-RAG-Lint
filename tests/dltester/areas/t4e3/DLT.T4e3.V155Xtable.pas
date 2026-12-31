unit DLT.T4e3.V155Xtable;

/// <summary>Twin of run_v155_XTABLE.ps1 : CrossTableTests.exe and RelationGraphTests.exe (built gated) plus the engine on the cross-table repository fixtures (schema 4 init / check / migrate, repo paths, read-dfm with join conditions and memtable links, the generators' refusals, the MICRONITEV6A path counts); 58 checks -> 58 tests.</summary>
/// <remarks>Port of run_v155_XTABLE.ps1 (DTEST4E slice 3): every compile goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a check after a fatal red step ("exit" in the runner) is red with "not reached". The engine is the lane's private copy (TDLPaths.EngineExe), always on scratch files. The runner never stops on a red check (only a missing engine aborts it): the twin mirrors that, a red build of a test exe is one red check and the run goes on. D11 / D12 (MICRONITEV6A, read-only seed of C:\Projects\DB\SQL\MICRONITEV6A.FDB into a scratch repository) are recorded as PASS with a SKIP detail when that database is not reachable, exactly the runner's "[SKIP]" (which does not fail it). An exception inside a step is the runner's "ABORT": it is recorded red and ends the sequence. Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v155_XTABLE.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3V155XtableTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e3V155XtableCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.JSON,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
 System.Generics.Collections,
  DLT.T4e3.Common;

const
  CHECKS: array[0..57] of string = (
    'A0 CrossTableTests build',
    'A1 CrossTableTests SUMMARY fail=0',
    'B0 engine exe exists',
    'B1 repo init creates a current-schema (10) file with the three cross-table tables',
    'B2 restore of the clean fixture',
    'B3 positive control: the IPCHART -> INSPRSLT -> MSCLIST fixture checks clean',
    'B4 backup of the restored #DLREPO 4 fixture differs only by the schema number and the empty trailers',
    'B5 the planted copy differs from the fixture (positive control of the plant)',
    'B6 the planted copy: exit 1, input-path-broken and input-alias-undeclared named',
    'B7 repo check --json lists both codes',
    'B8 a #DLREPO 3 backup into a missing file creates schema 3',
    'B9 v3 -> v15 dry run: the schema-5, -6 and -7 columns, four CREATEs, nothing else, no byte changed',
    'B10 v3 -> v15 apply: schema 15, the backup is the schema-3 text, check clean',
    'B11 a second migrate says already at schema 15',
    'C0 RelationGraphTests build',
    'C1 RelationGraphTests SUMMARY fail=0',
    'D1 two paths IPCHART -> MSCLIST: listed with aliases MSCLIST / MSCLIST_2, ambiguous, exit 0',
    'D2 one path is taken: choice single',
    'D3 an FK onto a parent with no key is no edge: 0 paths, exit 1',
    'D4 roles: the stored IS_DEFAULT (renamed FOLDERS_CLOSER) decides',
    'D5 a confirmed FORM relation is an edge (XQ6)',
    'D6 depth limit: --depth 1 finds no 2-step path',
    'D7 --json: paths with alias, path and steps; choice ambiguous, chosen 0',
    'D8 --stats on the fixture: 7 edges, 2 not edges, depth 2 = 7 pairs / 2 ambiguous',
    'D9 usage: --from without --to exits 2',
    'D10 usage: --depth 0 exits 2',
    'E0 the X3 fixture schema seeds (FKs, keys, a keyless table, a 1:1 pair)',
    'E1 calc over IPCHART + MSCLIST: home IPCHART (the child end), foreign input as {{MSCLIST.DECIMALS}}',
    'E2 the ON conditions choose the path through INSPRSLT (rule 2, form); checked',
    'E3 WHERE equalities between two FROM tables choose the path through IINSP',
    'E4 a WHERE with OR gives no condition: two paths, unresolved, never picked',
    'E5 an input that is a calc field of the home table stays {{DOUBLED}}; NOTATION is {{MSCLIST.NOTATION}}',
    'E6 a join on a parent key with no FK is OFFERED as a FORM relation (unchecked, XQ6); its input is unchecked',
    'E7 a join onto a keyless table: no child end, unresolved with the reason',
    'E8 a 1:1 pair: two child ends, unresolved (asked)',
    'E9 a table joined twice: unresolved, not merged',
    'E10 the FK steps the bindings use are inserted once each (2.3: created when a binding first uses the step)',
    'E11 summary line of the cross-table calc fields',
    'E12 AttachedTo (DFM) gives the source''s table; a calc field of the memtable is read into it',
    'E13 AttachedTo chain of two memtables',
    'E14 an AttachedTo cycle is guarded and unresolved',
    'E15 literal AttachTable followed; the array form is a dataset HOME since 1.67 TT-1',
    'E16 CopyDataSet with a comment in the argument; a field written after the copy keeps no origin',
    'E17 CloneCursor of a join: the memtable is that join',
    'E18 Data :=, CopyData, AppendData, Self.CloneCursor',
    'E19 two different sources for one target: reported, never picked',
    'E20 links summary line per source kind',
    'E21 --json: via of a dataset, totals.crossTable and totals.links',
    'E22 apply the checked changes: repo check is clean (inputs, FK relations, field rows agree)',
    'E23 three inputs and four FK relations stored; the offered FORM relation is not',
    'E24 a second read proposes no input or FK relation again (the stored binding, rule 1)',
    'E25 gen-handlers: a body with {{MSCLIST.DECIMALS}} is BLOCKED with the reason, no exception',
    'E26 write-dfm: inserting that field is BLOCKED with the reason, no macro exception',
    'E27 read-dfm and gen-handlers refuse schema 3 (run repo migrate)',
    'E28a control: the over-long field insert is blocked or unchecked, so its input is too',
    'E28b plain --apply of a plan with an unchecked field insert does not abort on its input',
    'D11 MICRONITEV6A: 297 relations; pairs 274 / 1089 / 1653; more than one path 10 / 332 / 1165',
    'D12 the original repository is unchanged (size + mtime)');

const  // dl:ok consecutive-declaration-section@f75c -- REVIEWED 2026-12-08 DTEST4E-LINT: test unit: const/type blocks grouped per runner scenario
  ERR_RX = '\[dcc\w*\] Error|: error ';
  ERR_RX2 = '\[dcc\w*\] Error|: error | Error: ';
  V6A_CONN = 'Database=C:\Projects\DB\SQL\MICRONITEV6A.FDB;User_Name=SYSDBA;Password=masterkey;DriverID=FB;Server=localhost'; // dl:ok hardcoded-connection-string@5f58 -- REVIEWED 2026-12-06 DTEST4E: the runner's own default -V6aConnection (read-only seed into a scratch repository); REVIEWED 2026-12-08 DTEST4E-LINT: fixture text for the engine under test, never opened as a connection

var
  GWork: string;
  GO: string;
  GX3Repo: string;
  GDfms: string;

function Eng(const pArgs: array of string): TDLProcResult;
begin
  Result:= TT4e3.Eng(pArgs, GWork);
end;

function Ch(const pPattern: string): Boolean;
begin
  Result:= TT4e3.Cs(GO, pPattern);
end;

function X3(const pMore: array of string; const pRepo: string): TDLProcResult;
begin
  var A: TArray<string>:= ['repo', 'read-dfm', '--repo', pRepo, '--dfm', GDfms, '--direction', 'dfm-to-repo'];
  for var S: string in pMore do
    A:= A + [S];
  Result:= Eng(A);
end;

function BuildFresh(pSeq: TT4e3Seq; const pBatRel, pExeRel, pErrRx: string): string;
begin
  Result:= TDLPaths.Repo(pExeRel);
  var Bat: string:= TDLPaths.Repo(pBatRel);
  if TFile.Exists(Bat) and TT4eDcc.Fresh(Result, Bat, [TDLPaths.Repo('src'), TPath.GetDirectoryName(Result)]) then
    pSeq.Add(True, 'reused: the exe is newer than its bat and every source')
  else
    TT4e3.BuildSoft(pSeq, pBatRel, [], pErrRx);
end;

procedure UnitRun(pSeq: TT4e3Seq; const pExe: string);
begin
  var Sum: string:= '';
  var Code: Integer:= -1;
  if TFile.Exists(pExe) then
  begin
    var R: TDLProcResult:= TT4e3.RunExe(pExe, [], GWork);
    Code:= R.ExitCode;
    Sum:= TT4e3.LastLine(R.StdOut, '^SUMMARY ');
  end;
  pSeq.Add((Code = 0) and (Sum <> '') and TT4e3.Rx(Sum, 'fail=0\b'), 'exit=' + IntToStr(Code) + ' ' + Sum);
end;

function JsonFrom(const pText: string; const pFirstChar: Char): TJSONObject;
begin
  Result:= nil;
  var P: Integer:= Pos(pFirstChar, pText);
  if P = 0 then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Copy(pText, P, MaxInt));
  if V is TJSONObject then
    Result:= TJSONObject(V)
  else
    V.Free;
end;

function JsonLine(const pText: string): TJSONObject;
begin
  Result:= nil;
  for var L: string in TT4e3.Lines(pText) do
    if L.StartsWith('{') then
    begin
      Result:= JsonFrom(L, '{');
      Exit;
    end;
end;

function ArrCount(pObj: TJSONObject; const pPath: string): Integer;
begin
  Result:= -1;
  if pObj = nil then
    Exit;
  var V: TJSONValue:= pObj.FindValue(pPath);
  if V is TJSONArray then
    Result:= TJSONArray(V).Count;
end;

function CodeCount(pObj: TJSONObject; const pCode: string): Integer;
begin
  Result:= 0;
  if pObj = nil then
    Exit;
  var V: TJSONValue:= pObj.FindValue('findings');
  if V is TJSONArray then
    for var I: Integer:= 0 to TJSONArray(V).Count - 1 do
      if (TJSONArray(V).Items[I] is TJSONObject) and (TT4e3.JsonStr(TJSONObject(TJSONArray(V).Items[I]), 'code') = pCode) then
        Inc(Result);
end;

function DatasetVia(pObj: TJSONObject; const pName: string): string;  // dl:ok duplicate-code@5817 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  Result:= '';
  if pObj = nil then
    Exit;
  var V: TJSONValue:= pObj.FindValue('datasets');
  if V is TJSONArray then
    for var I: Integer:= 0 to TJSONArray(V).Count - 1 do
      if (TJSONArray(V).Items[I] is TJSONObject) and (TT4e3.JsonStr(TJSONObject(TJSONArray(V).Items[I]), 'dataset') = pName) then
        Exit(TT4e3.JsonStr(TJSONObject(TJSONArray(V).Items[I]), 'via'));
end;

procedure SectionB(pSeq: TT4e3Seq; const pFix: string);
begin
  var Clean: string:= TPath.Combine(pFix, 'xtable\xtable_v4.txt');
  var X: string:= TPath.Combine(GWork, 'x.dlrepo');
  var R: TDLProcResult:= Eng(['repo', 'init', '--repo', X]);
  var Info: string:= Eng(['repo', 'info', '--repo', X]).StdOut;
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(Info, 'schema_version: 15') and TT4e3.Rx(Info, 'DL_RELATIONS: 0 rows') and TT4e3.Rx(Info, 'DL_RELATION_COLUMNS: 0 rows')
    and TT4e3.Rx(Info, 'DL_FIELD_INPUTS: 0 rows'), Info);
  R:= Eng(['repo', 'restore', '--repo', X, '--in', Clean]);
  pSeq.Add(R.ExitCode = 0, R.StdOut);
  R:= Eng(['repo', 'check', '--repo', X]);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'check: clean'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdOut);
  var Bk: string:= TPath.Combine(GWork, 'x.txt');
  R:= Eng(['repo', 'backup', '--repo', X, '--output', Bk]);
  var CleanText: string:= TFile.ReadAllText(Clean, TEncoding.UTF8);
  var Want: string:= CleanText.Replace('#DLREPO 4', '#DLREPO 15').Replace('META_VALUE=4', 'META_VALUE=15') + '#end DL_GRID_CONTAINERS 0'#13#10 +
    '#end DL_TABLES_INFO 0'#13#10'#end DL_INDICES 0'#13#10'#end DL_INDEX_SEGMENTS 0'#13#10'#end DL_ENUM_TYPES 0'#13#10'#end DL_DATASET_HOMES 0'#13#10'#end DL_FIELD_PROVENANCE 0'#13#10 + '#end DL_GRID_VIEW_EVENTS 0'#13#10 + '#end DL_DATASET_ORIGINS 0'#13#10 + '#end DL_EVENT_SIDES 0'#13#10'#end DL_DATASET_EVENTS 0'#13#10;
  pSeq.Add((R.ExitCode = 0) and TFile.Exists(Bk) and (TFile.ReadAllText(Bk, TEncoding.UTF8) = Want) and CleanText.StartsWith('#DLREPO 4'), R.StdOut);
  var Planted: string:= CleanText.Replace('PATH=FK_IPCHART_INSP>FK_INSP_MSC', 'PATH=FK_INSP_MSC').Replace('{{MSC.DECIMALS}}', '{{X.DECIMALS}}');
  pSeq.Add(Planted <> CleanText);
  var Bad: string:= TPath.Combine(GWork, 'bad.txt');
  TFile.WriteAllText(Bad, Planted, TEncoding.ASCII);
  var Y: string:= TPath.Combine(GWork, 'y.dlrepo');
  Eng(['repo', 'restore', '--repo', Y, '--in', Bad]);
  R:= Eng(['repo', 'check', '--repo', Y]);
  pSeq.Add((R.ExitCode = 1) and TT4e3.Rx(R.StdOut, 'ERROR input-path-broken input IPCHART\.FTRNAME MSC') and TT4e3.Rx(R.StdOut, 'ERROR input-alias-undeclared IPCHART\.FTRNAME'),
    'exit=' + IntToStr(R.ExitCode) + #10 + R.StdOut);
  R:= Eng(['repo', 'check', '--repo', Y, '--json']);
  var J: TJSONObject:= JsonFrom(R.StdOut, '{');
  try
    pSeq.Add((R.ExitCode = 1) and (J <> nil) and (CodeCount(J, 'input-path-broken') = 1) and (CodeCount(J, 'input-alias-undeclared') = 1), 'exit=' + IntToStr(R.ExitCode));
  finally
    J.Free;
  end;
  var V3: string:= TPath.Combine(GWork, 'v3.dlrepo');
  var GoldenV3: string:= TPath.Combine(pFix, 'golden_v3.txt');
  R:= Eng(['repo', 'restore', '--repo', V3, '--in', GoldenV3]);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(Eng(['repo', 'info', '--repo', V3]).StdOut, 'schema_version: 3'), R.StdOut);
  var H3: string:= TT4e3.HashOf(V3);
  R:= Eng(['repo', 'migrate', '--repo', V3]);
  pSeq.Add((R.ExitCode = 0) and (H3 = TT4e3.HashOf(V3)) and TT4e3.Rx(R.StdOut,
    'v3 -> v15: add DL_FIELDS_INFO\.NOTES, DERIVED_KIND, UNBOUND_KIND, LOOKUP_DATASET, LOOKUP_CACHE, FIELD_PROPS, FIELD_POSITION, ' +
    'DEFAULT_SOURCE, COMPUTED_SOURCE, IDENTITY_TYPE, IDENTITY_START, IDENTITY_INCREMENT, FIELD_PRECISION, CHARSET, COLLATION, ' +
    'DB_DESCRIPTION, FIB_VERSION, LONG_LABEL, SENSITIVE, add DL_DATASETS_INFO\.FIB_VERSION, add DL_ENUMVALUES\.ORDINAL, LEGACY_CODE, CAPTION, IS_FILLER, ' +
    'add DL_ERROR_MESSAGES\.FIB_VERSION, add DL_DOMAINS\.COLLATION, DB_DESCRIPTION, add DL_CONSTRAINTS\.CHECK_SOURCE, INDEX_NAME, ' +
    'INDEX_DESCENDING, add DL_GENERATORS\.INITIAL_VALUE, INCREMENT_BY, DB_DESCRIPTION, add DL_GRID_COLUMNS\.PROPERTIES_CLASS_NAME, ' +
    'PROPERTIES, VIEW_CLASS, CAPTION, WIDTH, EVENT_NAMES, CONTAINER_NAME, ROW_INDEX, COL_INDEX, LAYOUT, widen DL_FIELDS_INFO.DESTTABLE 35 to 68, create DL_RELATIONS, ' +
    'DL_RELATION_COLUMNS, DL_FIELD_INPUTS, DL_GRID_CONTAINERS, DL_TABLES_INFO, DL_INDICES, DL_INDEX_SEGMENTS, DL_ENUM_TYPES, DL_DATASET_HOMES, ' +
    'DL_FIELD_PROVENANCE, DL_GRID_VIEW_EVENTS, DL_DATASET_ORIGINS, DL_EVENT_SIDES, DL_DATASET_EVENTS, ALIGNMENT -2 to NULL in 0 rows, derive the side of 5 events, user_version 15'), R.StdOut);
  R:= Eng(['repo', 'migrate', '--repo', V3, '--apply']);
  var B3: TArray<string>:= TDirectory.GetFiles(GWork, 'v3.dlrepo.before-migrate-*.txt');
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(Eng(['repo', 'info', '--repo', V3]).StdOut, 'schema_version: 15') and (Length(B3) = 1)
    and (TFile.ReadAllText(B3[0], TEncoding.UTF8) = TFile.ReadAllText(GoldenV3, TEncoding.UTF8))
    and TT4e3.Rx(Eng(['repo', 'check', '--repo', V3]).StdOut, 'check: clean'), R.StdOut);
  R:= Eng(['repo', 'migrate', '--repo', V3, '--apply']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'already at schema 15'), R.StdOut);
end;

procedure SectionD(pSeq: TT4e3Seq; const pFix: string);
begin
  var P: string:= TPath.Combine(GWork, 'p.dlrepo');
  Eng(['repo', 'restore', '--repo', P, '--in', TPath.Combine(pFix, 'xtable\xtable_paths_v4.txt')]);
  var R: TDLProcResult:= Eng(['repo', 'paths', '--repo', P, '--from', 'IPCHART', '--to', 'MSCLIST']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, '\(depth 3\): 2 path\(s\)')
    and TT4e3.Rx(R.StdOut, '(?m)^  1 MSCLIST: IPCHART -\(FK_IPCHART_IINSP FK IINSPID=ID\)-> IINSP')
    and TT4e3.Rx(R.StdOut, '(?m)^  2 MSCLIST_2: IPCHART -\(FK_IPCHART_INSP ') and TT4e3.Rx(R.StdOut, 'choice: ambiguous'), 'exit=' + IntToStr(R.ExitCode) + #10 + R.StdOut);
  R:= Eng(['repo', 'paths', '--repo', P, '--from', 'IPCHART', '--to', 'INSPRSLT']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, ': 1 path\(s\)') and TT4e3.Rx(R.StdOut, 'choice: single, path 1'), R.StdOut);
  R:= Eng(['repo', 'paths', '--repo', P, '--from', 'IPCHART', '--to', 'NOKEY']);
  pSeq.Add((R.ExitCode = 1) and TT4e3.Rx(R.StdOut, ': 0 path\(s\)') and TT4e3.Rx(R.StdOut, 'choice: none'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdOut);
  R:= Eng(['repo', 'paths', '--repo', P, '--from', 'FOLDERS', '--to', 'OPTRLIST']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'FOLDERS_CLOSER FK CLOSEDBY=ID default') and TT4e3.Rx(R.StdOut, 'choice: default, path 2'), R.StdOut);
  R:= Eng(['repo', 'paths', '--repo', P, '--from', 'IPCHART', '--to', 'OPTRLIST']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'IPCHART_OPTRLIST FORM OPERID=ID'), R.StdOut);
  R:= Eng(['repo', 'paths', '--repo', P, '--from', 'IPCHART', '--to', 'MSCLIST', '--depth', '1']);
  pSeq.Add((R.ExitCode = 1) and TT4e3.Rx(R.StdOut, '\(depth 1\): 0 path\(s\)'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdOut);
  R:= Eng(['repo', 'paths', '--repo', P, '--from', 'IPCHART', '--to', 'MSCLIST', '--json']);
  var J: TJSONObject:= JsonLine(R.StdOut);
  try
    pSeq.Add((R.ExitCode = 0) and (J <> nil) and (ArrCount(J, 'paths') = 2) and (TT4e3.JsonStr(J, 'paths[1].alias') = 'MSCLIST_2')  // dl:ok boolean-expression-complexity@8b73 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
      and (TT4e3.JsonStr(J, 'paths[1].path') = 'FK_IPCHART_INSP>FK_INSP_MSC') and (TT4e3.JsonStr(J, 'paths[1].steps[0].parent_key') = 'PK_INSPRSLT')
      and (TT4e3.JsonStr(J, 'choice') = 'ambiguous') and (TT4e3.JsonStr(J, 'chosen') = '0'), R.StdOut);
  finally
    J.Free;
  end;
  R:= Eng(['repo', 'paths', '--repo', P, '--stats']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'relations=7 not-edges=2') and TT4e3.Rx(R.StdOut, 'depth 2: pairs 7, more than one path 2'), R.StdOut);
  R:= Eng(['repo', 'paths', '--repo', P, '--from', 'IPCHART']);
  pSeq.Add(R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdOut);
  R:= Eng(['repo', 'paths', '--repo', P, '--stats', '--depth', '0']);
  pSeq.Add(R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdOut);
end;

procedure SectionE1(pSeq: TT4e3Seq; const pFix: string; const pXf: string);
begin
  var S: TDLProcResult:= Eng(['repo', 'seed-fb', '--ddl', TPath.Combine(pFix, 'xtable\xtable_schema.sql'), '--repo', GX3Repo, '--apply']);
  pSeq.Add(S.ExitCode = 0, S.StdOut);
  GDfms:= TPath.Combine(pXf, 'uXJoin.dfm') + ';' + TPath.Combine(pXf, 'uXMem.dfm');
  GO:= X3([], GX3Repo).StdOut;
  pSeq.Add(Ch('(?m)^\[\d+\] insert DL_FIELDS_INFO IPCHART\|FTRNAME: [^\n]*CALC_BODY=\{\{FTRNAME\}\}\.AsString := FloatToStr\(\{\{RVAL\}\}\.AsFloat\) \+ IntToStr\(\{\{MSCLIST\.DECIMALS\}\}\.AsInteger\);'), GO);
  pSeq.Add(Ch('(?m)^\[\d+\] insert DL_FIELD_INPUTS IPCHART\|FTRNAME\|\|MSCLIST:  -> PATH=FK_IPCHART_INSP>FK_INSP_MSC; TARGET_TABLE=MSCLIST \(rule form\)\r?\n\['), GO);
  pSeq.Add(Ch('(?m)^\[\d+\] insert DL_FIELD_INPUTS IPCHART\|ALTNAME\|\|MSCLIST:  -> PATH=FK_IPCHART_IINSP>FK_IINSP_MSC; TARGET_TABLE=MSCLIST \(rule form\)'), GO);
  pSeq.Add(Ch('no table: ORNAME: the calc code reads 2 tables: IPCHART MSCLIST; home IPCHART; 2 paths to MSCLIST, none chosen \(asked once\)') and not Ch('DL_FIELD_INPUTS IPCHART\|ORNAME'), GO);
  pSeq.Add(Ch('insert DL_FIELDS_INFO IPCHART\|LABELX: [^\n]*CALC_BODY=\{\{LABELX\}\}\.AsString := \{\{DOUBLED\}\}\.AsString \+ \{\{MSCLIST\.NOTATION\}\}\.AsString;'), GO);
  pSeq.Add(Ch('(?m)^\[\d+\] insert DL_RELATIONS IPCHART_TOOLGR:  -> IPCHART > TOOLGR; SOURCE=FORM; PARENT_KEY=PK_TOOLGR; IS_DEFAULT=False; COLUMNS=GRID=GRID\r?\n  \(unchecked\)')
    and Ch('(?m)^\[\d+\] insert DL_FIELD_INPUTS IPCHART\|GRTXT\|\|TOOLGR:  -> PATH=IPCHART_TOOLGR; TARGET_TABLE=TOOLGR \(rule form\)\r?\n  \(unchecked\)')
    and Ch('(?m)^\[\d+\] insert DL_FIELDS_INFO IPCHART\|GRTXT: [^\n]*\{\{TOOLGR\.GRNAME\}\}[^\n]*\r?\n  \(unchecked\)'), GO);
  pSeq.Add(Ch('no table: NKTXT: the calc code reads 2 tables: IPCHART NOKEY; no table of IPCHART NOKEY reaches all the others'), GO);
  pSeq.Add(Ch('no table: PAIRTXT: the calc code reads 2 tables: PAIRA PAIRB; PAIRA PAIRB each reach all the others \(a 1:1 pair\)'), GO);
  pSeq.Add(Ch('no table: TWOMSC: the calc code reads 2 tables: IPCHART MSCLIST; MSCLIST is in the FROM 2 times'), GO);
  var Fk: TArray<string>:= [];
  for var M: TMatch in TRegEx.Matches(GO, '(?m)^\[\d+\] insert DL_RELATIONS (FK_\w+):  -> [^\n]*SOURCE=FK; CONSTRAINT_NAME=') do
    Fk:= Fk + [M.Groups[1].Value];
  TArray.Sort<string>(Fk);
  var FkText: string:= string.Join(',', Fk);
  pSeq.Add(FkText = 'FK_IINSP_MSC,FK_INSP_MSC,FK_IPCHART_IINSP,FK_IPCHART_INSP', FkText);
  pSeq.Add(Ch('(?m)^cross-table calc: 4 placed, 4 unresolved; 4 inputs; relations: 4 FK used, 1 offered'), GO);
  pSeq.Add(Ch('dataset uXMem\.dfm memA \(TkbmMemTable\) -> IPCHART \(via AttachedTo tblChart\): 2 data, 1 calc')
    and Ch('insert DL_FIELDS_INFO IPCHART\|HALF: [^\n]*CALC_BODY=\{\{HALF\}\}\.AsFloat := \{\{RVAL\}\}\.AsFloat / 2;'), GO);
  pSeq.Add(Ch('memB \(TkbmMemTable\) -> IPCHART \(via AttachedTo memA > AttachedTo tblChart\)'), GO);
  pSeq.Add(Ch('memC1 \(TkbmMemTable\) -> UNRESOLVED \(the links memC1 > memC2 > memC1 are a cycle\)'), GO);
  pSeq.Add(Ch('memD \(TkbmMemTable\) -> IPCHART \(via AttachTable tblChart\)') and Ch('memE \(TkbmMemTable\) -> HOME @frmXMem\.memE: 1 data') and Ch('\[\d+\] insert DL_DATASET_HOMES @frmXMem\.memE:') and not Ch('memE \(TkbmMemTable\) -> UNRESOLVED'), GO);
  pSeq.Add(Ch('memF \(TFDMemTable\) -> IPCHART \(via CopyDataSet tblChart\): 2 data[^\n]*\n  no table column: RVAL')
    and Ch('warning: uXMem\.dfm memF RVAL: no table: written in code after the copy \(uXMem\.pas:51\)'), GO);
  pSeq.Add(Ch('memG \(TFDMemTable\) -> JOIN IPCHART INSPRSLT MSCLIST \(via CloneCursor qryJ\)'), GO);
  pSeq.Add(Ch('memH \(TFDMemTable\) -> IPCHART \(via Data tblChart\)') and Ch('memI \(TFDMemTable\) -> IPCHART \(via CopyData tblChart\)')
    and Ch('memJ \(TFDMemTable\) -> IPCHART \(via AppendData tblChart\)') and Ch('memL \(TFDMemTable\) -> IPCHART \(via CloneCursor tblChart\)'), GO);
  pSeq.Add(Ch('memK \(TFDMemTable\) -> UNRESOLVED \(linked to 2 sources: CopyDataSet tblChart \(uXMem\.pas:56\), CopyDataSet qryJ \(uXMem\.pas:57\)\)'), GO);
  pSeq.Add(Ch('(?m)^links: 9 datasets got a source: AttachedTo 2, AttachTable 1, CloneCursor 2, CopyDataSet 1, CopyData 1, AppendData 1, Data 1; 3 unresolved'), GO);
  var J: TDLProcResult:= X3(['--json'], GX3Repo);
  var Jo: TJSONObject:= JsonFrom(J.StdOut, '{');
  try
    pSeq.Add((Jo <> nil) and (DatasetVia(Jo, 'memB') = 'AttachedTo memA > AttachedTo tblChart') and (TT4e3.JsonStr(Jo, 'totals.crossTable.placed') = '4')  // dl:ok boolean-expression-complexity@3d08 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
      and (TT4e3.JsonStr(Jo, 'totals.crossTable.inputs') = '4') and (TT4e3.JsonStr(Jo, 'totals.links.AttachedTo') = '2')
      and (TT4e3.JsonStr(Jo, 'totals.links.unresolved') = '3'), J.StdOut);
  finally
    Jo.Free;
  end;
end;

procedure SectionE2(pSeq: TT4e3Seq; const pFix: string; const pXf: string);
begin
  var R: TDLProcResult:= X3(['--apply'], GX3Repo);
  var C: TDLProcResult:= Eng(['repo', 'check', '--repo', GX3Repo]);
  pSeq.Add((R.ExitCode = 0) and (C.ExitCode = 0) and TT4e3.Rx(C.StdOut, 'check: clean'), R.StdOut + #10 + C.StdOut);
  var Info: string:= Eng(['repo', 'info', '--repo', GX3Repo]).StdOut;
  pSeq.Add(TT4e3.Rx(Info, 'DL_FIELD_INPUTS: 3 rows') and TT4e3.Rx(Info, 'DL_RELATIONS: 4 rows') and TT4e3.Rx(Info, 'DL_RELATION_COLUMNS: 4 rows'), Info);
  R:= X3([], GX3Repo);
  pSeq.Add(not TT4e3.Rx(R.StdOut, 'insert DL_FIELD_INPUTS IPCHART\|(FTRNAME|ALTNAME|LABELX)') and not TT4e3.Rx(R.StdOut, 'insert DL_RELATIONS FK_')
    and TT4e3.Rx(R.StdOut, 'insert DL_RELATIONS IPCHART_TOOLGR'), R.StdOut);
  var G: TDLProcResult:= Eng(['repo', 'gen-handlers', '--repo', GX3Repo, '--dfm', TPath.Combine(pXf, 'uXMem.dfm'), '--dataset', 'tblCalc']);
  pSeq.Add(TT4e3.Rx(G.StdOut, 'FTRNAME: the code reads fields of other tables \(\{\{MSCLIST\.DECIMALS\}\}\): not generated before repo compose-sql')
    and not TT4e3.Rx(G.StdOut, 'Exception|reserved'), 'exit=' + IntToStr(G.ExitCode) + #10 + G.StdOut);
  var W: TDLProcResult:= Eng(['repo', 'write-dfm', '--repo', GX3Repo, '--dfm', TPath.Combine(pXf, 'uXMem.dfm'), '--direction', 'repo-to-dfm',
    '--dataset', 'tblChart', '--names', 'FTRNAME']);
  pSeq.Add((W.ExitCode = 0) and TT4e3.Rx(W.StdOut, 'BLOCKED: the code reads fields of other tables \(\{\{MSCLIST\.DECIMALS\}\}\): not written before repo compose-sql')
    and not TT4e3.Rx(W.StdOut, 'reserved'), 'exit=' + IntToStr(W.ExitCode) + #10 + W.StdOut);
  var V3x: string:= TPath.Combine(GWork, 'v3x.dlrepo');
  Eng(['repo', 'restore', '--repo', V3x, '--in', TPath.Combine(pFix, 'golden_v3.txt')]);
  R:= X3([], V3x);
  G:= Eng(['repo', 'gen-handlers', '--repo', V3x, '--dfm', TPath.Combine(pXf, 'uXMem.dfm')]);
  pSeq.Add((R.ExitCode = 1) and TT4e3.Rx(R.StdOut, 'the repository is schema 3: run repo migrate first') and (G.ExitCode <> 0)
    and TT4e3.Rx(G.StdOut, 'schema 3: run repo migrate first'), R.StdOut + #10 + G.StdOut);
end;

procedure SectionPre(pSeq: TT4e3Seq; const pFix: string);
begin
  var Pf: string:= TPath.Combine(GWork, 'xpre');
  TDirectory.CreateDirectory(Pf);
  for var N: string in ['uXPre.dfm', 'uXPre.pas'] do
    TFile.Copy(TPath.Combine(pFix, 'xtable\' + N), TPath.Combine(Pf, N));
  var Pr: string:= TPath.Combine(GWork, 'xpre.dlrepo');
  Eng(['repo', 'init', '--repo', Pr]);
  Eng(['repo', 'seed-fb', '--ddl', TPath.Combine(pFix, 'xtable\xtable_schema.sql'), '--repo', Pr, '--apply']);
  var Pd: TDLProcResult:= Eng(['repo', 'read-dfm', '--repo', Pr, '--dfm', TPath.Combine(Pf, 'uXPre.dfm'), '--direction', 'dfm-to-repo']);
  pSeq.Add(TT4e3.Cs(Pd.StdOut, '(?m)^\[\d+\] insert DL_FIELDS_INFO IPCHART\|L{70}:[^\n]*\r?\n  (\(unchecked\)|BLOCKED)')
    and TT4e3.Cs(Pd.StdOut, '(?m)^\[\d+\] insert DL_FIELD_INPUTS IPCHART\|L{70}\|\|MSCLIST:[^\n]*\r?\n  \(unchecked\)'), Pd.StdOut);
  var Pa: TDLProcResult:= Eng(['repo', 'read-dfm', '--repo', Pr, '--dfm', TPath.Combine(Pf, 'uXPre.dfm'), '--direction', 'dfm-to-repo', '--apply']);
  pSeq.Add(Pa.ExitCode = 0, 'exit=' + IntToStr(Pa.ExitCode) + ' ' + Pa.StdOut);
end;

function FileStamp(const pFile: string): string;
begin
  Result:= IntToStr(TFile.GetSize(pFile)) + ' ' + FloatToStr(TFile.GetLastWriteTimeUtc(pFile));  // dl:ok locale-sensitive-conversion@110a -- REVIEWED 2026-12-08 DTEST4E-LINT: test fixture value is culture-neutral digits
end;

procedure SectionV6a(pSeq: TT4e3Seq);
begin
  var Orig: string:= '';
  var Fdb: string:= TRegEx.Match(V6A_CONN, 'Database=([^;]+)').Groups[1].Value;
  if (Fdb <> '') and TFile.Exists(Fdb) then
  begin
    Orig:= TPath.Combine(GWork, 'v6a.dlrepo');
    Eng(['repo', 'init', '--repo', Orig]);
    var S: TDLProcResult:= Eng(['repo', 'seed-fb', '--connection', V6A_CONN, '--repo', Orig, '--apply']);
    if S.ExitCode <> 0 then
      Orig:= '';
  end;
  if Orig = '' then
  begin
    pSeq.Add(True, 'SKIP D11 MICRONITEV6A counts: no -V6aRepo and the database is not reachable (the runner prints [SKIP] and does not fail)');
    pSeq.Add(True, 'SKIP D12 (same: the runner skips both)');
    Exit;
  end;
  var Before: string:= FileStamp(Orig);
  var Copy_: string:= TPath.Combine(GWork, 'v6a-copy.dlrepo');
  TFile.Copy(Orig, Copy_);
  var R: TDLProcResult:= Eng(['repo', 'paths', '--repo', Copy_, '--stats']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'relations=297 not-edges=0') and TT4e3.Rx(R.StdOut, 'depth 1: pairs 274, more than one path 10\b')
    and TT4e3.Rx(R.StdOut, 'depth 2: pairs 1089, more than one path 332\b') and TT4e3.Rx(R.StdOut, 'depth 3: pairs 1653, more than one path 1165\b'), R.StdOut);
  var After: string:= FileStamp(Orig);
  pSeq.Add(Before = After, Before + ' / ' + After);
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);
begin
  GWork:= pWork;
  var Fix: string:= TDLPaths.Repo('tests\fixtures\fieldrepo');
  try
    UnitRun(pSeq, BuildFresh(pSeq, 'build\_build_fieldrepo_xtable_tests_local.bat', 'tests\fieldrepo\CrossTableTests.exe', ERR_RX));
    if not pSeq.Add((TDLPaths.EngineExe <> '') and TFile.Exists(TDLPaths.EngineExe), 'engine exe not found: ' + TDLPaths.EngineExe, True) then
      Exit;
    SectionB(pSeq, Fix);
    UnitRun(pSeq, BuildFresh(pSeq, 'build\_build_fieldrepo_relgraph_tests_local.bat', 'tests\fieldrepo\RelationGraphTests.exe', ERR_RX2));
    SectionD(pSeq, Fix);
    var Xf: string:= TPath.Combine(pWork, 'xforms');
    TDirectory.CreateDirectory(Xf);
    for var N: string in ['uXJoin.dfm', 'uXJoin.pas', 'uXMem.dfm', 'uXMem.pas'] do
      TFile.Copy(TPath.Combine(Fix, 'xtable\' + N), TPath.Combine(Xf, N));
    GX3Repo:= TPath.Combine(pWork, 'x3.dlrepo');
    Eng(['repo', 'init', '--repo', GX3Repo]);
    SectionE1(pSeq, Fix, Xf);
    SectionE2(pSeq, Fix, Xf);
    SectionPre(pSeq, Fix);
    SectionV6a(pSeq);
  except
    on E: Exception do
      pSeq.Add(False, 'ABORT: ' + E.Message, True);
  end;
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3v155xtable');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3V155XtableTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3V155XtableTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3V155XtableTest.T4e3V155XtableCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3V155XtableCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3V155XtableTest);

end.