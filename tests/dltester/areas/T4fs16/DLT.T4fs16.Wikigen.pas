unit DLT.T4fs16.Wikigen;

/// <summary>Twin of run_v156_WIKIGEN.ps1: `repo gen-wiki` (lane WIKIGEN, CC-3): pages per table / per field, determinism, stale pages, ASCII + CRLF, project sections from a hand-filled index fixture, --dry-run, usage exit.</summary>
/// <remarks>Twin of run_v156_WIKIGEN.ps1, check for check (A0..A9, B1..B5, C1, C2, D1..D4; the older partial twin DLT.T2n1.Wikigen lacked D1, D2, D4). The runner's mkdb.ps1 fixture (formerly mkdb.py) is rebuilt natively with the same SQL through TT4fSqlite (the staged sqlite3.dll) on a scratch DB. The runner's A5 ASCII arm decodes the page as ASCII first, which can never show a non-ASCII char; the twin tests the page BYTES (same intent, stricter). The engine is TDLEngine; scratch from TC4Fx. Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_WIKIGEN.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16WikigenTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S16WikigenCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.T4fs1.Sqlite,
  DLT.T4fs16.Common;

const
  AsciiMax = $7F;
  MkDbSql =
    'CREATE TABLE files(id INTEGER PRIMARY KEY, path TEXT);' +
    'CREATE TABLE symbols(id INTEGER PRIMARY KEY, name TEXT);' +
    'CREATE TABLE repo_copy(id INTEGER PRIMARY KEY, state TEXT, repo_sha256 TEXT, copied_at_unix INTEGER);' +
    'CREATE TABLE concept_texts(id INTEGER PRIMARY KEY, place TEXT, text_kind TEXT, table_name TEXT, field_name TEXT, text TEXT);' +
    'CREATE TABLE concept_links(id INTEGER PRIMARY KEY, link_kind TEXT, confidence TEXT, table_name TEXT, field_name TEXT, ' +
    'file_id INTEGER, line INTEGER, col INTEGER, form_name TEXT, form_class TEXT, component_name TEXT, dataset_name TEXT, ' +
    'symbol_id INTEGER, enclosing_symbol_id INTEGER, via TEXT, caption TEXT);' +
    'INSERT INTO files VALUES (1, ''C:\P\uMain.dfm''), (2, ''C:\P\uMain.pas''), (3, ''C:\P\uTools.pas'');' +
    'INSERT INTO symbols VALUES (1, ''CityChanged''), (2, ''CopyCity'');' +
    'INSERT INTO repo_copy VALUES (1, ''copied'', ''deadbeef'', 1700000000);' +
    'INSERT INTO concept_texts VALUES (1, ''project'', ''display-label'', ''CUSTOMER'', ''CITY'', ''Town'');' +
    'INSERT INTO concept_links VALUES ' +
    '(1, ''grid-column'', ''resolved'', ''CUSTOMER'', ''CITY'', 1, 12, 1, ''frmMain'', ''TfrmMain'', ''colCity'', ''qryCust'', NULL, NULL, ''sql'', ''''), ' +
    '(2, ''edit-control'', ''resolved'', ''CUSTOMER'', ''CITY'', 1, 30, 1, ''frmMain'', ''TfrmMain'', ''edCity'', ''qryCust'', NULL, NULL, ''sql'', ''''), ' +
    '(3, ''code'', ''resolved'', ''CUSTOMER'', ''CITY'', 2, 57, 1, '''', '''', '''', ''qryCust'', NULL, 1, ''sql'', ''''), ' +
    '(4, ''code'', ''by-name-only'', '''', ''CITY'', 3, 9, 1, '''', '''', '''', '''', NULL, 2, '''', '''');';

/// <summary>Reads a file as ASCII text (the runner's [Text.Encoding]::ASCII.GetString).</summary>
function Asc(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.ASCII);
end;

procedure TDLT4fs16WikigenTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t16wikigen');
  try
    var Src: string:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\fieldrepo\golden_v2.txt')).Replace('DISPLAY_LABEL=City', 'DISPLAY_LABEL=Stadt'#$5C'u00E4');
    var Txt: string:= Fx.P('in.txt');
    TFile.WriteAllText(Txt, Src, TEncoding.ASCII);
    var Repo: string:= Fx.P('r.dlrepo');
    var R: TDLRunResult:= TDLEngine.Run(['repo', 'restore', '--repo', Repo, '--in', Txt], Fx.Work);
    FRec.Add('A0 restore the fixture repository', R.ExitCode = 0, R.Both);

    R:= TDLEngine.Run(['repo', 'gen-wiki', '--repo', Repo], Fx.Work);
    FRec.Add('A1 no --out = exit 2', R.ExitCode = 2, IntToStr(R.ExitCode) + ' ' + R.Both);
    var O1: string:= Fx.P('o1');
    var O0: string:= Fx.P('o0');
    R:= TDLEngine.Run(['repo', 'gen-wiki', '--repo', Repo, '--output', O0], Fx.Work);
    FRec.Add('A1b the canonical --output spelling works as --out does', (R.ExitCode = 0) and TT16.Rx(R.Both, '2 written'), R.Both);
    R:= TDLEngine.Run(['repo', 'gen-wiki', '--repo', Repo, '--out', O1], Fx.Work);
    FRec.Add('A2 run exits 0, 2 written', (R.ExitCode = 0) and TT16.Rx(R.Both, '2 written, 0 unchanged'), R.Both);
    FRec.Add('A3 note: no project index', TT16.Rx(R.Both, 'note: no project index'), R.Both);
    var Cust: string:= TPath.Combine(O1, 'CUSTOMER.md');
    var TxtC: string:= (if TFile.Exists(Cust) then Asc(Cust) else '');
    FRec.Add('A4 pages: CUSTOMER.md and ORDERS.md', TFile.Exists(Cust) and TFile.Exists(TPath.Combine(O1, 'ORDERS.md')));
    var NonAscii: Boolean:= False;
    if TFile.Exists(Cust) then
      for var B: Byte in TFile.ReadAllBytes(Cust) do
        if B > AsciiMax then
          NonAscii:= True;
    FRec.Add('A5 caption heading, anchor and entity', TT16.Rx(TxtC, '(?m)^## Stadt&#228;\r$') and TT16.Rx(TxtC, '<a id="city"></a>') and not NonAscii);
    FRec.Add('A6 CRLF only (no bare LF)', (TT16.CountRx(TxtC, '(?<!\r)\n') = 0) and TxtC.Contains(#13#10));
    FRec.Add('A7 dl:wiki block with TABLE.FIELD alias', TT16.Rx(TxtC, '/// dl:wiki Stadt&#228;') and TT16.Rx(TxtC, '/// Aliases: .*CUSTOMER\.CITY'));
    FRec.Add('A8 fields sorted: CITY before ID before NAME', (TxtC.IndexOf('id="city"') < TxtC.IndexOf('id="id"')) and (TxtC.IndexOf('id="id"') < TxtC.IndexOf('id="name"')));
    FRec.Add('A9 summary prose printed', TT16.Rx(TxtC, 'City of the customer'));

    R:= TDLEngine.Run(['repo', 'gen-wiki', '--repo', Repo, '--out', O1], Fx.Work);
    FRec.Add('B1 second run: 0 written, 2 unchanged', TT16.Rx(R.Both, '0 written, 2 unchanged'), R.Both);
    var O2: string:= Fx.P('o2');
    TDLEngine.Run(['repo', 'gen-wiki', '--repo', Repo, '--out', O2, '--per-field'], Fx.Work);
    var Tp: string:= (if TFile.Exists(TPath.Combine(O2, 'CUSTOMER.md')) then Asc(TPath.Combine(O2, 'CUSTOMER.md')) else '');
    FRec.Add('B2 --per-field: CUSTOMER.CITY.md exists, table page links it', TFile.Exists(TPath.Combine(O2, 'CUSTOMER.CITY.md')) and TT16.Rx(Tp, 'CUSTOMER\.CITY\.md'));
    FRec.Add('B3 --per-field: table page has no field section (positive control: default page has)', not TT16.Rx(Tp, 'Kind: data') and TT16.Rx(TxtC, 'Kind: data'));
    var O3: string:= Fx.P('o3');
    TDLEngine.Run(['repo', 'gen-wiki', '--repo', Repo, '--out', O3, '--table', 'orders'], Fx.Work);
    FRec.Add('B4 --table narrows to ORDERS.md only', TFile.Exists(TPath.Combine(O3, 'ORDERS.md')) and not TFile.Exists(TPath.Combine(O3, 'CUSTOMER.md')));
    var O4: string:= Fx.P('o4');
    R:= TDLEngine.Run(['repo', 'gen-wiki', '--repo', Repo, '--out', O4, '--dry-run'], Fx.Work);
    FRec.Add('B5 --dry-run writes nothing, reports 2', (R.ExitCode = 0) and not TDirectory.Exists(O4) and TT16.Rx(R.Both, '2 would be written'), R.Both);
    TFile.WriteAllText(TPath.Combine(O1, 'GONE.md'), '<!-- dl:wikigen table GONE -->'#13#10'# GONE'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(O1, 'README.md'), 'hand written'#13#10, TEncoding.ASCII);
    R:= TDLEngine.Run(['repo', 'gen-wiki', '--repo', Repo, '--out', O1], Fx.Work);
    FRec.Add('C1 stale generated page listed, never deleted', TT16.Rx(R.Both, 'stale page: GONE\.md') and TFile.Exists(TPath.Combine(O1, 'GONE.md')), R.Both);
    FRec.Add('C2 hand-written page and live pages are not stale (positive control: C1)', not TT16.Rx(R.Both, 'stale page: README') and not TT16.Rx(R.Both, 'stale page: CUSTOMER'), R.Both);

    var Db: string:= Fx.P('p.sqlite');
    TT4fSqlite.Exec(Db, MkDbSql);
    var O5: string:= Fx.P('o5');
    R:= TDLEngine.Run(['repo', 'gen-wiki', '--repo', Repo, '--out', O5, '--db', Db], Fx.Work);
    var P5: string:= Asc(TPath.Combine(O5, 'CUSTOMER.md'));
    var Shown: Boolean:= TT16.Rx(P5, '(?m)^### Shown in') and TT16.Rx(P5, 'grid column colCity in frmMain \(dataset qryCust\) \(uMain\.dfm:12\)') and TT16.Rx(P5, 'form frmMain \(uMain\.dfm\)') and
      (TT16.CountRx(P5, 'form frmMain') = 1);
    var Edited: Boolean:= TT16.Rx(P5, '### Edited in') and TT16.Rx(P5, 'code CityChanged \(uMain\.pas:57\)');
    var ByName: Boolean:= TT16.Rx(P5, '### By name only') and TT16.Rx(P5, 'code CopyCity \(uTools\.pas:9\)');
    FRec.Add('D1 shown / edited / code / by-name sections', Shown and Edited and ByName, R.Both);
    FRec.Add('D2 also shown as (project text) and older-copy note', TT16.Rx(P5, 'Also shown as: Town') and TT16.Rx(R.Both, 'note: the index copy is older than the repository'), R.Both);
    FRec.Add('D3 no project sections without --db (positive control: D1)', not TT16.Rx(TxtC, '### Shown in'));
    FRec.Add('D4 file names only, no folder', not TT16.Rx(P5, 'C:\\P'));  // dl:ok hardcoded-absolute-path@6683 -- REVIEWED 2026-12-09 DTEST4F: a regex over the generated page text (the runner's literal folder in the index fixture), not a path any code opens
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs16WikigenTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16WikigenTest.T1S16WikigenCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S16WikigenCheck', ['A0 restore the fixture repository', 'A1 no --out = exit 2', 'A1b the canonical --output spelling works as --out does', 'A2 run exits 0, 2 written',
    'A3 note: no project index', 'A4 pages: CUSTOMER.md and ORDERS.md', 'A5 caption heading, anchor and entity', 'A6 CRLF only (no bare LF)', 'A7 dl:wiki block with TABLE.FIELD alias',
    'A8 fields sorted: CITY before ID before NAME', 'A9 summary prose printed', 'B1 second run: 0 written, 2 unchanged', 'B2 --per-field: CUSTOMER.CITY.md exists, table page links it',
    'B3 --per-field: table page has no field section (positive control: default page has)', 'B4 --table narrows to ORDERS.md only', 'B5 --dry-run writes nothing, reports 2',
    'C1 stale generated page listed, never deleted', 'C2 hand-written page and live pages are not stale (positive control: C1)', 'D1 shown / edited / code / by-name sections',
    'D2 also shown as (project text) and older-copy note', 'D3 no project sections without --db (positive control: D1)', 'D4 file names only, no folder']);
  TDUnitX.RegisterTestFixture(TDLT4fs16WikigenTest);

end.
