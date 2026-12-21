unit DLT.T210c19.LibraryPlatformTokens;

/// <summary>Twin of run_library_platform_tokens.ps1: builds tests\LibraryPlatformTests.dpr (a non-Windows dproj / fingerprint platform is honoured by LibraryReady.ChooseLibraryPlatform instead of silently falling to the Win32 manifest default, L-C20) with dcc64
/// and runs it. The runner's verdict is the compile (BUILD_EXITCODE=0) and the exe's exit code 0.</summary>
/// <remarks>Built through TT4e8.BuildRun (gated, scratch). Without rsvars.bat the tests pass with a SKIP text.
/// 2 runner outcomes (compile, exit code) -> 2 tests. Category t210c19 (2.1 CONV19).</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_library_platform_tokens.ps1 twin (2 checks).</summary>
  [TestFixture]
  [Category('t210c19')]
  TDLT210c19LibraryPlatformTokensTest = class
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
    procedure T210c19LibraryPlatformTokensCheck(const pId: string);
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
  C_BUILD = 'LibraryPlatformTests.dpr compiled and produced its exe';
  C_EXIT = 'LibraryPlatformTests.exe exit 0';

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_EXIT];
end;

procedure TDLT210c19LibraryPlatformTokensTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('c19libplat');
  try
    try
      var B, R: TDLProcResult;
      var Ok: Boolean:= TT4e8.BuildRun(Fx, TDLPaths.Repo('tests'), 'LibraryPlatformTests.dpr', '-B ' + TT4e8.CliDccArgs + ' -U"' + TDLPaths.Repo('src\cli') + '"', True, [], B, R);
      FRec.Add(C_BUILD, Ok, TT4e8.Tail(B.StdOut, TAIL_LINES));
      if not Ok then
      begin
        TT4e8.NotReached(FRec, Ids, FRec.Count, 'compile failed');
        Exit;
      end;
      FRec.Add(C_EXIT, R.ExitCode = 0, 'exit=' + R.ExitCode.ToString + ' ' + TT4e8.Tail(R.Both, TAIL_LINES));
    except
      on E: Exception do
        TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT210c19LibraryPlatformTokensTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210c19LibraryPlatformTokensTest.T210c19LibraryPlatformTokensCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T210c19LibraryPlatformTokensCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT210c19LibraryPlatformTokensTest);

end.
