unit DLT.T4fs14.IndexResumePerFile;

/// <summary>Twin of run_index_resume_per_file.ps1: an interrupted engine-change reindex RESUMES -- the next run re-parses only the files the killed run never reached (files.indexed_at_fingerprint, stamped inside the per-file transaction). The interrupted state is built explicitly: one file re-indexed with --no-preprocess, then the DATABASE-level fingerprint rolled back to a stale value by SQL; the resuming run must still announce the indexer change, skip exactly the already-current file and re-parse the other; --force-reparse must ignore the stamps.</summary>
/// <remarks>Twin of run_index_resume_per_file.ps1. 12 checks as the runner, same order and conditions. The runner's DlSqlite probe / INSERT OR REPLACE is TT4fSqlite on the scratch index. The killed run is SIMULATED, exactly as in the runner (the resume logic is verified over the database state such a kill leaves behind). Every engine call is a spawned private engine on a scratch index. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_resume_per_file.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14IndexResumePerFileTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1IndexResumeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Sqlite;

const
  UnitTemplate = '''
unit %0:s;

interface

type
  T%0:s = class(TObject)
  public
    procedure Run;
  end;

implementation

procedure T%0:s.Run;
begin
end;

end.
''';

procedure TDLT4fs14IndexResumePerFileTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-resume');
  try
    for var N: string in ['AlphaUnit', 'BetaUnit'] do
      Fx.Put('src\' + N + '.pas', Format(UnitTemplate, [N]));
    var Src: string:= Fx.P('src');
    var Db: string:= TT4fDb.Guard(Fx.P('resume.sqlite'));

    // Step 1: a normal, complete index.
    var R: TDLProcResult:= TT3.Go(Fx, ['index', Src, '--db', Db, '--quiet']);
    FRec.Add('step 1 exits 0', R.ExitCode = 0, R.Both);
    var Stamped: string:= TT4fSqlite.Scalar(Db, 'SELECT COUNT(*) FROM files WHERE indexed_at_fingerprint IS NOT NULL');
    FRec.Add('precondition: both files carry a per-file fingerprint stamp', Stamped = '2', 'stamped=' + Stamped);

    // Step 2: re-index ONE file under a DIFFERENT engine fingerprint (pp=0).
    R:= TT3.Go(Fx, ['index', TPath.Combine(Src, 'AlphaUnit.pas'), '--db', Db, '--no-preprocess', '--quiet']);
    FRec.Add('step 2 exits 0', R.ExitCode = 0, R.Both);
    var Distinct: string:= TT4fSqlite.Scalar(Db, 'SELECT COUNT(DISTINCT indexed_at_fingerprint) FROM files');
    FRec.Add('precondition: the two files now carry DIFFERENT stamps', Distinct = '2', 'distinct stamps=' + Distinct);

    // Step 3: roll the DATABASE-level stamp back, i.e. "the run never finished".
    TT4fSqlite.Exec(Db, 'INSERT OR REPLACE INTO schema_meta(key, value) VALUES (''indexer_fingerprint'', ''v=0.0.0-interrupted;schema=1;pp=1;plat=win64'')');
    var Fp: string:= TT4fSqlite.Scalar(Db, 'SELECT value FROM schema_meta WHERE key=''indexer_fingerprint''');
    FRec.Add('precondition: the DB-level fingerprint now reads stale', Fp.StartsWith('v=0.0.0-interrupted', True), 'fp=' + Fp);

    // Step 4: the resuming run.
    R:= TT3.Go(Fx, ['index', Src, '--db', Db, '--no-preprocess', '--quiet']);
    var O4: string:= R.Both;
    FRec.Add('step 4 exits 0', R.ExitCode = 0, O4);
    FRec.Add('POSITIVE CONTROL: step 4 still announces the indexer change', TRegEx.IsMatch(O4, 'Indexer changed since this DB was built'), O4);
    FRec.Add('ASSERT: exactly ONE file was skipped as up-to-date', TRegEx.IsMatch(O4, 'skipped 1 up-to-date'), O4);
    FRec.Add('ASSERT: the file NOT stamped with the current engine was re-parsed', TRegEx.IsMatch(O4, 'BetaUnit\.pas ->'), O4);
    FRec.Add('ASSERT: the already-current file was NOT re-parsed', not TRegEx.IsMatch(O4, 'AlphaUnit\.pas ->'), O4);

    // Step 5: --force-reparse must NOT resume.
    var O5: string:= TT3.Go(Fx, ['index', Src, '--db', Db, '--no-preprocess', '--force-reparse', '--quiet']).Both;
    FRec.Add('ASSERT: --force-reparse skips NOTHING', TRegEx.IsMatch(O5, 'skipped 0 up-to-date') or not TRegEx.IsMatch(O5, 'skipped [1-9]'), O5);
    FRec.Add('ASSERT: --force-reparse re-parsed BOTH files', TRegEx.IsMatch(O5, 'AlphaUnit\.pas ->') and TRegEx.IsMatch(O5, 'BetaUnit\.pas ->'), O5);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs14IndexResumePerFileTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14IndexResumePerFileTest.T1IndexResumeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexResumeCheck', ['step 1 exits 0', 'precondition: both files carry a per-file fingerprint stamp', 'step 2 exits 0',
    'precondition: the two files now carry DIFFERENT stamps', 'precondition: the DB-level fingerprint now reads stale', 'step 4 exits 0',
    'POSITIVE CONTROL: step 4 still announces the indexer change', 'ASSERT: exactly ONE file was skipped as up-to-date',
    'ASSERT: the file NOT stamped with the current engine was re-parsed', 'ASSERT: the already-current file was NOT re-parsed',
    'ASSERT: --force-reparse skips NOTHING', 'ASSERT: --force-reparse re-parsed BOTH files']);
  TDUnitX.RegisterTestFixture(TDLT4fs14IndexResumePerFileTest);

end.
