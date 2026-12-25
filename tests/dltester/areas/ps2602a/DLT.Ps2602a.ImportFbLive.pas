unit DLT.Ps2602a.ImportFbLive;

/// <summary>Twin of run_repo_cli_import_fb_live.ps1: `repo import-fb` against a live Firebird 4 that holds the FIB$ registry tables. I1 every table line has copied = source = `repo info` count, I2 a second import without --replace is refused and changes nothing, I3 --replace writes one before-import backup that restores into a third repository with the same counts.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1. The runner only ran with DL_TEST_FB_CONNECTION set and was a SKIP in every battery; the twin always makes its own scratch database from tests\fieldrepo\v163\rg-fib\fib-import.sql (DLT.FbScratch) and never reads that variable. SKIP only without an installed Firebird 4. Category ps2602a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_repo_cli_import_fb_live.ps1 twin.</summary>
  [TestFixture]  // dl:ok middle-man@a1db -- REVIEWED 2026-12-23 PS26-02A: DLTester twin house shape (TC4Rec recorder + TestCaseProvider): the fixture forwards to the recorder by design
  [Category('ps2602a')]
  TDLPs2602aImportFbLiveTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    /// <exception cref="EDLFbScratch">Firebird 4 is installed but the scratch database could not be created.</exception>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check name, as the runner prints it.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2602aImportFbLiveCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Ps2602a.Common;

const
  T_FIELDS = 'DL_FIELDS_INFO';
  T_DATASETS = 'DL_DATASETS_INFO';
  TABLES: array[0..3] of string = (T_FIELDS, T_DATASETS, 'DL_ENUMVALUES', 'DL_ERROR_MESSAGES');
  ID_IMPORT = 'I1 import exit 0 and DL_FIELDS_INFO > 0';
  ID_RERUN = 'I2 re-run without --replace -> exit 1';
  ID_REPLACE = 'I3 --replace -> exit 0 and a before-import backup exists';
  ID_RESTORE = 'I3 the backup restores into a third repo with the same counts';
  CHECKS: array[0..7] of string = ('I1 DL_FIELDS_INFO verb line n = m = info', 'I1 DL_DATASETS_INFO verb line n = m = info',
    'I1 DL_ENUMVALUES verb line n = m = info', 'I1 DL_ERROR_MESSAGES verb line n = m = info', ID_IMPORT, ID_RERUN, ID_REPLACE, ID_RESTORE);

/// <summary>I1: every "table: n rows (source m)" line has n = m = the count of `repo info`.</summary>
/// <returns>True when all four tables agree.</returns>
function CheckTables(pRec: TC4Rec; pLive: TFbLive; const pRepo, pOut: string): Boolean;
begin
  Result:= True;
  for var I: Integer:= 0 to High(TABLES) do
  begin
    var M: TMatch:= TRegEx.Match(pOut, '^' + TABLES[I] + ': (\d+) rows \(source (\d+)\)', [roMultiLine]);
    var Count: Integer:= pLive.Rows(pRepo, TABLES[I]);
    var Good: Boolean:= M.Success and (M.Groups[1].Value = M.Groups[2].Value) and (M.Groups[1].Value.ToInteger = Count);
    pRec.Add(CHECKS[I], Good, pOut);
    Result:= Result and Good;
  end;
end;

procedure Script(pRec: TC4Rec);
begin
  var L: TFbLive:= TFbLive.Create('ps2602aimport', 'tests\fieldrepo\v163\rg-fib\fib-import.sql');
  try
    var Path: string:= L.P('imp.dlrepo');
    var R: TDLProcResult:= L.Repo(['import-fb', '--connection', L.Connection, '--repo', Path]);
    var TablesOk: Boolean:= CheckTables(pRec, L, Path, R.StdOut);
    var Fields: Integer:= L.Rows(Path, T_FIELDS);
    var Datasets: Integer:= L.Rows(Path, T_DATASETS);
    pRec.Add(ID_IMPORT, (R.ExitCode = 0) and TablesOk and (Fields > 0), R.ExitCode.ToString + ': ' + R.Both);
    R:= L.Repo(['import-fb', '--connection', L.Connection, '--repo', Path]);
    var Cur: Integer:= L.Rows(Path, T_FIELDS);
    pRec.Add(ID_RERUN, (R.ExitCode = 1) and (Cur = Fields), R.ExitCode.ToString + ': ' + R.Both);
    R:= L.Repo(['import-fb', '--connection', L.Connection, '--repo', Path, '--replace']);
    var Backups: TArray<string>:= TDirectory.GetFiles(L.Work, 'imp.dlrepo.before-import-*.txt');
    pRec.Add(ID_REPLACE, (R.ExitCode = 0) and (Length(Backups) = 1), Format('exit=%d backups=%d: %s', [R.ExitCode, Length(Backups), R.Both]));
    if Length(Backups) <> 1 then
    begin
      pRec.Add(ID_RESTORE, False, 'not reached: no single before-import backup');
      Exit;
    end;
    var Third: string:= L.P('third.dlrepo');
    R:= L.Repo(['restore', '--in', Backups[0], '--repo', Third]);
    var ThirdFields: Integer:= L.Rows(Third, T_FIELDS);
    var ThirdDatasets: Integer:= L.Rows(Third, T_DATASETS);
    pRec.Add(ID_RESTORE, (R.ExitCode = 0) and (ThirdFields = Fields) and (ThirdDatasets = Datasets),
      R.ExitCode.ToString + ': ' + R.Both);
  finally
    L.Free;
  end;
end;

procedure TDLPs2602aImportFbLiveTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  RunFbLive(FRec, CHECKS, Script);
end;

procedure TDLPs2602aImportFbLiveTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2602aImportFbLiveTest.TPs2602aImportFbLiveCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2602aImportFbLiveCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLPs2602aImportFbLiveTest);

end.