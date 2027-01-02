unit DLT.V320engine.Findings;

/// <summary>refresh-findings: the old compiler findings stay in the index until the new ones are complete.</summary>
/// <remarks>Category v320engine. Triggers in the database hold or break the write in the middle, so the engine needs no test seam.</remarks>

interface

uses
  DUnitX.TestFramework,
  FireDAC.Comp.Client;

type
  /// <summary>A run that is ended, breaks or does not compile keeps what was there.</summary>
  [TestFixture]
  [Category('v320engine')]
  TDLTV320FindingsTest = class
  strict private
    FWork: string;
    FDb  : string;
    function Open: TFDConnection;
    function Count(const pSql: string): Integer;
    procedure Execute(const pSql: array of string);
    function Locked: Boolean;
    function Words: TArray<string>;
    procedure CheckOldOnes(const pWhen: string);
  public
    /// <summary>A program of two units that give a hint each, indexed, with one old finding per unit.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Control: a run that ends puts the new findings in the place of the old ones and stamps the files.</summary>
    [Test] procedure FinishedRun_ReplacesAll;
    /// <summary>The run is killed while it writes: every old finding is there, no new one, no file counts as compiled.</summary>
    [Test] procedure KilledRun_KeepsTheOldOnes;
    /// <summary>The database refuses a row in the middle: the same.</summary>
    [Test] procedure BrokenWrite_KeepsTheOldOnes;
    /// <summary>The first unit does not compile: its error is stored, the unit the compiler did not come to keeps its old finding.</summary>
    [Test] procedure FailedCompile_KeepsTheOtherFiles;
    /// <summary>index --rebuild keeps the findings at their files, and the next compile replaces them.</summary>
    [Test] procedure Rebuild_KeepsThemAtTheirFiles;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  FireDAC.DApt,
  FireDAC.Phys.SQLite,
  FireDAC.Stan.Async,
  FireDAC.Stan.Def,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4e.Dcc,
  DLT.WorkDir;

const
  OLD_ONES  = 'SELECT count(*) FROM compiler_findings WHERE message = ''OLD''';
  NEW_ONES  = 'SELECT count(*) FROM compiler_findings WHERE message <> ''OLD''';
  STAMPED   = 'SELECT count(*) FROM files WHERE last_compiled_unix IS NOT NULL';
  ON_INSERT = 'CREATE TRIGGER planted AFTER INSERT ON compiler_findings WHEN NEW.message <> ''OLD'' %s BEGIN %s; END';
  UNIT_TEXT = 'unit %0:s;'#13#10'interface'#13#10'type'#13#10'  T%0:s = class'#13#10'  private'#13#10'    procedure Never;'#13#10 +
    '  end;'#13#10'implementation'#13#10'procedure T%0:s.Never; begin end;'#13#10'end.'#13#10;
  DPR_TEXT  = 'program Pair;'#13#10'uses UA in ''UA.pas'', UB in ''UB.pas'';'#13#10'begin'#13#10'end.'#13#10;
  POLL_MS   = 200;
  HELD_FOR  = 10;     { so many polls in a row without the write lock: the run is inside the slow insert }
  START_MS  = 300000;
  RUN_MS    = 300000;

function TDLTV320FindingsTest.Open: TFDConnection;
begin
  Result:= TFDConnection.Create(nil);
  try
    Result.DriverName:= 'SQLite';
    Result.Params.Values['Database']:= FDb;
    Result.Params.Values['LockingMode']:= 'Normal';
    Result.Params.Values['BusyTimeout']:= '50';
    Result.LoginPrompt:= False;
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

function TDLTV320FindingsTest.Count(const pSql: string): Integer;
begin
  var Conn: TFDConnection:= Open;
  try
    Result:= Conn.ExecSQLScalar(pSql);
  finally
    Conn.Free;
  end;
end;

procedure TDLTV320FindingsTest.Execute(const pSql: array of string);
begin
  var Conn: TFDConnection:= Open;
  try
    for var Sql: string in pSql do Conn.ExecSQL(Sql);
  finally
    Conn.Free;
  end;
end;

function TDLTV320FindingsTest.Words: TArray<string>;
begin
  Result:= ['refresh-findings', '--project', TPath.Combine(FWork, 'src\Pair.dpr'), '--db', FDb];
end;

procedure TDLTV320FindingsTest.Setup;
begin
  FWork:= TDLWorkDir.New('v320findings');
  FDb  := TPath.Combine(FWork, 'pair.sqlite');
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'src'));
  for var Name: string in TArray<string>.Create('UA', 'UB') do
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'src\' + Name + '.pas'), Format(UNIT_TEXT, [Name]));
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'src\Pair.dpr'), DPR_TEXT);
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', 'src', '--db', FDb, '--library-db', 'none', '--rule-cache-warm', 'off'], FWork, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.Both);
  Execute(['INSERT INTO compiler_findings (file_id, raw_path, code, severity, line_no, col_no, message, imported_at) ' +
    'SELECT id, path, ''H2164'', ''Hint'', 1, 1, ''OLD'', 1 FROM files WHERE path LIKE ''%.pas''']);
  Assert.AreEqual(2, Count(OLD_ONES), 'control');
end;

procedure TDLTV320FindingsTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV320FindingsTest.CheckOldOnes(const pWhen: string);
begin
  Assert.AreEqual(2, Count(OLD_ONES), 'old findings ' + pWhen);
  Assert.AreEqual(0, Count(NEW_ONES), 'a part of the new ones ' + pWhen);
  Assert.AreEqual(0, Count(STAMPED), 'files that count as compiled ' + pWhen);
end;

procedure TDLTV320FindingsTest.FinishedRun_ReplacesAll;
begin
  var Ran: TDLProcResult:= TT4eDcc.GatedRun(TT3.Exe, Words, FWork);
  Assert.AreEqual(0, Ran.ExitCode, Ran.Both);
  Assert.AreEqual(0, Count(OLD_ONES), 'the old ones are gone');
  Assert.IsTrue(Count(NEW_ONES) >= 2, 'a hint for each unit: ' + Ran.Both);
  Assert.AreEqual(3, Count(STAMPED), 'two units and the program');
end;

function TDLTV320FindingsTest.Locked: Boolean;
begin
  Result:= False;
  try
    Execute(['BEGIN IMMEDIATE', 'ROLLBACK']);
  except
    on Exception do Result:= True; { the engine writes }
  end;
end;

procedure TDLTV320FindingsTest.KilledRun_KeepsTheOldOnes;
begin
  { 3000 rows joined four times: the first insert does not come to its end }
  Execute(['CREATE TABLE many (n INTEGER PRIMARY KEY)',
    'WITH RECURSIVE c(n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM c WHERE n < 3000) INSERT INTO many SELECT n FROM c',
    Format(ON_INSERT, ['', 'SELECT count(*) FROM many a, many b, many c, many d WHERE a.n + b.n + c.n + d.n < 0'])]);
  var Run: TDLAsyncProcess:= TDLAsyncProcess.Start(TT3.Exe, Words, FWork);
  try
    var Held: Integer:= 0;
    while Run.Running and (Held < HELD_FOR) and (Run.ElapsedMs < START_MS) do
    begin
      Sleep(POLL_MS);
      Held:= if Locked then Held + 1 else 0;
    end;
    Assert.IsTrue(Run.Running and (Held = HELD_FOR), 'the run was not met inside its write: ' + Run.StdOutSoFar + Run.StdErrSoFar);
    Run.Kill;
  finally
    Run.Free;
  end;
  CheckOldOnes('after the kill');
end;

procedure TDLTV320FindingsTest.BrokenWrite_KeepsTheOldOnes;
begin
  { the second new row breaks }
  Execute([Format(ON_INSERT, ['AND (SELECT count(*) FROM compiler_findings WHERE message <> ''OLD'') > 1', 'SELECT RAISE(ABORT, ''planted'')'])]);
  var Ran: TDLProcResult:= TT4eDcc.GatedRun(TT3.Exe, Words, FWork);
  Assert.Contains(Ran.Both, 'planted');
  Assert.IsTrue(Ran.ExitCode > 1, 'exit code ' + Ran.ExitCode.ToString);
  CheckOldOnes('after the error');
end;

procedure TDLTV320FindingsTest.FailedCompile_KeepsTheOtherFiles;
begin
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'src\UA.pas'), Format(UNIT_TEXT, ['UA']).Replace('begin end;', 'begin Nowhere; end;'));
  var Ran: TDLProcResult:= TT4eDcc.GatedRun(TT3.Exe, Words, FWork);
  Assert.AreEqual(1, Ran.ExitCode, Ran.Both);
  Assert.AreEqual(1, Count('SELECT count(*) FROM compiler_findings c JOIN files f ON f.id = c.file_id WHERE f.path LIKE ''%UA.pas'' AND c.code = ''E2003'''), 'the error is stored');
  Assert.AreEqual(0, Count(OLD_ONES + ' AND raw_path LIKE ''%UA.pas'''), 'the unit with the error has only its new findings');
  Assert.AreEqual(0, Count(STAMPED), 'stays stale');
  Assert.AreEqual(1, Count(OLD_ONES + ' AND raw_path LIKE ''%UB.pas'''), 'the other unit keeps its old finding');
end;

procedure TDLTV320FindingsTest.Rebuild_KeepsThemAtTheirFiles;
const
  AT_A_FILE = 'SELECT count(*) FROM compiler_findings c JOIN files f ON f.id = c.file_id WHERE f.path = c.raw_path';
begin
  Assert.AreEqual(0, TT4eDcc.GatedRun(TT3.Exe, Words, FWork).ExitCode, 'the first compile');
  var Before: Integer:= Count(AT_A_FILE);
  Assert.IsTrue(Before >= 2, 'control');
  for var Round: Integer:= 1 to 2 do
  begin
    var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', 'src', '--db', FDb, '--library-db', 'none', '--rule-cache-warm', 'off', '--rebuild'], FWork, RUN_MS);
    Assert.AreEqual(0, Ran.ExitCode, Ran.Both);
    Assert.AreEqual(Before, Count(AT_A_FILE), 'after the rebuild');
    Assert.AreEqual(0, TT4eDcc.GatedRun(TT3.Exe, Words, FWork).ExitCode, 'the next compile');
    Assert.AreEqual(Before, Count(AT_A_FILE), 'after the next compile');
    Assert.AreEqual(Before, Count('SELECT count(*) FROM compiler_findings'), 'each of them once');
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV320FindingsTest);

end.
