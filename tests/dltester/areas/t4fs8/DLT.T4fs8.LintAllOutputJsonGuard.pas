unit DLT.T4fs8.LintAllOutputJsonGuard;

/// <summary>Twin of run_lint_all_output_json_guard.ps1: `lint-all --json --output <file>` writes the JSON array to the file and leaves stdout empty, `--output` without --json still writes the text report, and `--json` alone prints the array on stdout and creates no file.</summary>
/// <remarks>All 6 checks of the runner. The runner reads the repo's own src\cli index; the twin runs the same verbs on a private copy of a scratch index of the worktree's src\cli (TS8Cli), never the real DB. Every engine call is a spawned process with the scratch folder as working directory. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_lint_all_output_json_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8LintAllOutputJsonGuardTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LintAllOutputCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

procedure TDLT4fs8LintAllOutputJsonGuardTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1LintAllOutputCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-lintallout');
  try
    var Db: string:= TS8Cli.Copy(Fx.P('db'));
    var Run: TFunc<TArray<string>, TDLProcResult>:= function(pExtra: TArray<string>): TDLProcResult
      begin
        var A: TArray<string>:= ['lint-all', '--db', Db, '--rule', 'unit-not-in-dpr'];
        A:= A + pExtra;
        Result:= TT3.Go(Fx, A);
      end;
    var F1: string:= Fx.P('report.json');
    var R1: TDLProcResult:= Run(['--json', '--output', F1]);
    FRec.Add('--json --output creates the file', TFile.Exists(F1), 'exit=' + IntToStr(R1.ExitCode));
    var IsArr: Boolean:= False;
    if TFile.Exists(F1) then
    begin
      var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(F1));
      try
        IsArr:= J is TJSONArray;
      finally
        J.Free;
      end;
    end;
    FRec.Add('the file holds a parseable JSON document', IsArr);
    FRec.Add('stdout is empty when --output is given', R1.StdOut.Trim = '', 'stdout chars=' + IntToStr(R1.StdOut.Length));

    var F2: string:= Fx.P('report.txt');
    Run(['--output', F2]);
    FRec.Add('text mode --output still writes the report file', TFile.Exists(F2));

    var F3: string:= Fx.P('never.json');
    var R3: TDLProcResult:= Run(['--json']);
    FRec.Add('POSITIVE CONTROL: --json alone prints the array on stdout', R3.StdOut.TrimLeft.StartsWith('['));
    FRec.Add('POSITIVE CONTROL: --json alone creates no file', not TFile.Exists(F3));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8LintAllOutputJsonGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8LintAllOutputJsonGuardTest.T1LintAllOutputCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LintAllOutputCheck', ['--json --output creates the file', 'the file holds a parseable JSON document', 'stdout is empty when --output is given',
    'text mode --output still writes the report file', 'POSITIVE CONTROL: --json alone prints the array on stdout', 'POSITIVE CONTROL: --json alone creates no file']);
  TDUnitX.RegisterTestFixture(TDLT4fs8LintAllOutputJsonGuardTest);

end.
