unit DLT.T210psf14.LintOutputParseTests;

/// <summary>Twin of run_lintoutputparse_tests.ps1: the live-lint output parser unit tests (LintOutputParseTests.dpr): every PASS line the harness prints is one test, and it exits 0.</summary>
/// <remarks>Build-and-run runner: the harness .dpr is compiled with dcc64 through the machine-wide gate (TT4eDcc.Dcc64) in a scratch folder (the units' relative paths rewritten to absolute), run, and each PASS line of its output is one test (a missing PASS line is a failed test). One test per Check of the runner (same names); the scenario runs once in SetupFixture. The engine is SPAWNED (TT3.Go). Category t210psf14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lintoutputparse_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t210psf14')]
  TDLT210psf14LintOutputParseTestsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LintOutputParseTestsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4fs16.H2Common,
  DLT.T5bs2.Common,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T210psf14.Common;

function CheckIds: TArray<string>;
begin
  Result:= [
    'the harness compiles (dcc64)',
    'GOOD parses',
    'GOOD line=147',
    'GOOD col=9',
    'GOOD tag=info',
    'GOOD rest starts with rule',
    'SPLICED still parses',
    'SPLICED line=147 (not 1)',
    'SPLICED col=9',
    'BRACKETY parses past the note bracket',
    'BRACKETY line=12',
    'BRACKETY tag=warning',
    'a genuine line-1 finding still parses',
    'and reports line 1',
    'NOTE rejected',
    'and leaves L=0',
    'SUMMARY rejected',
    'DEFAULTS rejected',
    'TAILWORD rejected',
    'NOCOLON rejected',
    'BADNUM rejected',
    'BADCOL rejected',
    'BADCOL leaves L=0 (no half-set out-param)',
    'UNCLOSED rejected',
    'empty rejected',
    'counts every parseable finding, not just the posted ones',
    'respects the cap',
    'the RARE rule survives a cap smaller than the noise (the actual bug)',
    'so does the error',
    'every distinct rule got a row',
    'worst severity is presented first',
    'no row is posted twice',
    'positive control: a cap above the total returns everything',
    'positive control: unparseable lines are still rejected',
    'error -> 1',
    'warning -> 2',
    'warn -> 2',
    'info -> 3',
    'hint -> 4',
    'unknown -> 3 (info, the least alarming)',
    'the harness exits 0'];
end;

procedure TDLT210psf14LintOutputParseTestsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t210psf14lop');
  try
    var Dir: string:= Fx.P('build');
    TDirectory.CreateDirectory(Dir);
    var Text: string:= TFile.ReadAllText(TDLPaths.Repo('tests\lintoutputparse\LintOutputParseTests.dpr'), TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'LintOutputParseTests.dpr'), Text.Replace('''..\..\src\', '''' + TDLPaths.Repo('src') + '\'), TEncoding.ASCII);
    var B: TDLProcResult:= TT4eDcc.Dcc64(Dir, 'LintOutputParseTests.dpr', '');
    var Built: Boolean:= B.StdOut.Contains('BUILD_EXITCODE=0');
    FRec.Add('the harness compiles (dcc64)', Built, TrimRight(Copy(B.StdOut, 1, 400)));
    var Out: string:= '';
    var Code: Integer:= -1;
    if Built then
    begin
      var R: TDLProcResult:= TDLProcess.Run(TPath.Combine(Dir, 'bin\LintOutputParseTests.exe'), [], Dir, 120000);
      Out:= R.StdOut;
      Code:= R.ExitCode;
    end;
    for var Id: string in CheckIds do
      if (Id <> 'the harness compiles (dcc64)') and (Id <> 'the harness exits 0') then
        FRec.Add(Id, TRegEx.IsMatch(Out, '(?m)^PASS\s+' + TRegEx.Escape(Id) + '\s*$'));
    FRec.Add('the harness exits 0', Code = 0, 'exit=' + IntToStr(Code));
  finally
    Fx.Free;
  end;
end;

procedure TDLT210psf14LintOutputParseTestsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210psf14LintOutputParseTestsTest.T1LintOutputParseTestsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LintOutputParseTestsCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT210psf14LintOutputParseTestsTest);

end.