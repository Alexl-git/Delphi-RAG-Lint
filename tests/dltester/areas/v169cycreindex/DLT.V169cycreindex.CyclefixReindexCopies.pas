unit DLT.V169cycreindex.CyclefixReindexCopies;

/// <summary>Tests of lane CYC-REINDEX (1.69): the re-index inside `cycles --fix --apply` must keep the conditional library copies (1.67 COND-SEL) the original `index --project --library-db` made, so the verification compares the prediction with `cycles` over the SAME unit set.</summary>
/// <remarks>Up to 1.68.3 the child re-index ran `index --project P --db D` without the run's --library-db; with no library to resolve against, cond-select evicted every copy (Loader2025: 249 -> 168 files) and the run ended "Not verified" (exit 1). The fixture is tests\fixtures\cyclefix\memberwrite without its member write (a cut that works), indexed with a COPY of the platform library (TT3s5bLib) by a SPAWNED hermetic engine -- the re-index child is the engine's own ParamStr(0), so an in-process run cannot test it. The apply builds the copy with msbuild. Without the library or RAD Studio the tests pass vacuously, as the t3s5b and v169cyc twins do. Category v169cycreindex.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>`cycles --fix --apply` with its re-index on an index that holds conditional library copies.</summary>
  [TestFixture]
  [Category('v169cycreindex')]
  TDLV169CyclefixReindexCopiesTest = class
  strict private
    FFx: TC4Fx;
    FRan: Boolean;
    FFilesBefore: Integer;
    FFilesAfter: Integer;
    FCopiesBefore: Integer;
    FCopiesAfter: Integer;
    FCode: Integer;
    FOut: string;
    /// <summary>One integer column of a one-row `sql` query on pDb; -1 when the output has no number.</summary>
    function Count(const pDb, pQuery: string): Integer;
  public
    /// <summary>Copies the fixture, indexes it with the library copy, counts, applies the fix (re-index on), counts again.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Positive control: the index built with --library-db holds at least one conditional copy, else the other tests prove nothing.</summary>
    [Test] procedure CopiesExistBeforeApply;
    /// <summary>The apply exits 0 and prints that the re-indexed `cycles` output matches the prediction.</summary>
    [Test] procedure ApplyIsVerified;
    /// <summary>The re-index keeps every file: the files count after the apply equals the count before (the cut adds a leaf unit, so after = before + 1).</summary>
    [Test] procedure FileCountKeptByReindex;
    /// <summary>The re-index keeps every conditional copy: project_copies has the same row count before and after.</summary>
    [Test] procedure CopyCountKeptByReindex;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s5b.Common;

const
  FIXTURE  = 'tests\fixtures\cyclefix\memberwrite';
  TAG      = 'reidx';
  DPROJ    = 'MemberWrite.dproj';
  CONN     = 'DemoUIConnect.pas';
  WRITE_LN = '    LastGage := 0; // <-- a WRITE through the with: an interface of reads cannot carry it'#13#10;
  VERIFIED = 'Verified: the re-indexed `cycles` output matches the prediction';
  Q_FILES  = 'select count(*) as n from files';
  Q_COPIES = 'select count(*) as n from project_copies';
  NEW_LEAF = 1;  { the cut writes one new unit, DemoGagePort.Untangle.pas }
  RUN_MS   = 3_600_000;  { one hour cap per spawn: a library-resolved index of the fixture takes ~14 min, the apply two msbuilds plus a re-index }
  RSVARS   = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-14 CYC-REINDEX: the RAD Studio 37.0 install path is fixed on every build box (as in DLT.V169cyc.CyclefixWithBody)

function TDLV169CyclefixReindexCopiesTest.Count(const pDb, pQuery: string): Integer;
begin
  var R: TDLProcResult:= TT3.Go(FFx, ['sql', '--query', pQuery, '--db', pDb], True);
  var M: TMatch:= TRegEx.Match(R.StdOut, '^\s*(\d+)\s*$', [roMultiLine]);
  Result:= if M.Success then StrToInt(M.Groups[1].Value) else -1;
end;

procedure TDLV169CyclefixReindexCopiesTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169cycreindex');
  FRan:= TT3s5bLib.Available and TFile.Exists(RSVARS);
  if not FRan then
    Exit;
  var Lib: string:= TT3s5bLib.Path;
  FFx.CopyFixture(FIXTURE, TAG);
  var ConnName: string:= TPath.Combine(TAG, CONN);
  var Text: string:= FFx.Text(ConnName);
  Assert.IsTrue(Text.Contains(WRITE_LN), 'fixture anchor: the member write of ' + CONN);
  FFx.Put(ConnName, Text.Replace(WRITE_LN, ''));
  var Db: string:= FFx.P(TAG + '.sqlite');
  var Proj: string:= FFx.P(TPath.Combine(TAG, DPROJ));
  var Ix: TDLProcResult:= TT3.Go(FFx, ['index', '--project', Proj, '--db', Db, '--library-db', Lib], True, RUN_MS);
  Assert.AreEqual(0, Ix.ExitCode, 'index --library-db: ' + Ix.StdOut + Ix.StdErr);
  FFilesBefore := Count(Db, Q_FILES);
  FCopiesBefore:= Count(Db, Q_COPIES);
  var R: TDLProcResult:= TT3.Go(FFx, ['cycles', '--fix', '--apply', '--project', Proj, '--db', Db, '--library-db', Lib,
    '--unit', 'DemoGagePort', '--build-timeout', '1800', '--format', 'text'], True, RUN_MS);
  FCode:= R.ExitCode;
  FOut := R.StdOut;
  FFilesAfter := Count(Db, Q_FILES);
  FCopiesAfter:= Count(Db, Q_COPIES);
end;

procedure TDLV169CyclefixReindexCopiesTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV169CyclefixReindexCopiesTest.CopiesExistBeforeApply;
begin
  if not FRan then
    Exit;
  Assert.IsTrue(FCopiesBefore > 0, Format('project_copies rows before the apply: %d (files %d)', [FCopiesBefore, FFilesBefore]));
end;

procedure TDLV169CyclefixReindexCopiesTest.ApplyIsVerified;
begin
  if not FRan then
    Exit;
  Assert.AreEqual(0, FCode, 'cycles --fix --apply exit: ' + FOut);
  Assert.IsTrue(FOut.Contains(VERIFIED), 'the re-index verifies the prediction: ' + FOut);
end;

procedure TDLV169CyclefixReindexCopiesTest.FileCountKeptByReindex;
begin
  if not FRan then
    Exit;
  Assert.AreEqual(FFilesBefore + NEW_LEAF, FFilesAfter, Format('files before %d, after %d (copies %d -> %d)',
    [FFilesBefore, FFilesAfter, FCopiesBefore, FCopiesAfter]));
end;

procedure TDLV169CyclefixReindexCopiesTest.CopyCountKeptByReindex;
begin
  if not FRan then
    Exit;
  Assert.AreEqual(FCopiesBefore, FCopiesAfter, 'project_copies rows before / after the apply');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169CyclefixReindexCopiesTest);

end.
