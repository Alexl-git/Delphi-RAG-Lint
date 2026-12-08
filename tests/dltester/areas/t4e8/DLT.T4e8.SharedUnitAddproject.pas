unit DLT.T4e8.SharedUnitAddproject;

/// <summary>Twin of run_shared_unit_addproject.ps1: TSharedUnit.AddProject must return the edited text. The runner builds
/// tests\SharedUnitAddProjectTests.dpr (dcc64 -B over src\lint + src\core) and runs it; the exe's exit code is the verdict.</summary>
/// <remarks>FIXDCC: the build goes through TT4e8.HarnessBuild (gated, exe + dcu in a TC4Fx scratch folder). Without
/// rsvars.bat the tests pass with a SKIP text. 2 runner exits (compile failed, exe failed) -> 2 tests. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_shared_unit_addproject.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8SharedUnitAddprojectTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Builds and runs the harness once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e8SharedUnitAddprojectCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e8.Common;

const
  TAIL_LINES = 6;
  C_BUILD = 'compile of SharedUnitAddProjectTests.dpr passed';
  C_RUN = 'SharedUnitAddProjectTests.exe exit 0';

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_RUN];
end;

procedure TDLT4e8SharedUnitAddprojectTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4e8sharedadd');
  try
    try
      var B, R: TDLProcResult;
      var Ok: Boolean:= TT4e8.BuildRun(Fx, TDLPaths.Repo('tests'), 'SharedUnitAddProjectTests.dpr',
        '-B -Q -U"' + TDLPaths.Repo('src\lint') + ';' + TDLPaths.Repo('src\core') + '"', False, [], B, R);
      FRec.Add(C_BUILD, Ok, TT4e8.Tail(B.StdOut, TAIL_LINES));
      if Ok then
        FRec.Add(C_RUN, R.ExitCode = 0, 'exit=' + R.ExitCode.ToString + ' ' + TT4e8.Tail(R.Both, TAIL_LINES))
      else
        TT4e8.NotReached(FRec, Ids, FRec.Count, 'compile failed');
    except
      on E: Exception do
        TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8SharedUnitAddprojectTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8SharedUnitAddprojectTest.TT4e8SharedUnitAddprojectCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8SharedUnitAddprojectCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8SharedUnitAddprojectTest);

end.
