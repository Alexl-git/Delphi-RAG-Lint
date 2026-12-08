unit DLT.T4e6.Coherence;

/// <summary>Twin of run_coherence.ps1: builds tests\autotest\fixtures\coherence\CoherenceHarness.dpr (dcc64, CLI search path) and
/// checks every PASS/FAIL line of the harness (DRagLint.Project.Coherence: fresh / compile-stale / never-indexed members).</summary>
/// <remarks>FIXDCC: the harness compile goes through TT4e6.GatedBat (one TT4eDcc slot) in a TT4e6Fx scratch copy of the fixture,
/// never in the tree. The runner turns each harness line into a Check; the twin names the 11 lines the harness prints, so
/// 13 checks -> 13 tests (build, 11 harness lines, exit 0). A harness line that is missing FAILS here ("never ran") where the runner
/// would not notice it. Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_coherence.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6CoherenceTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds (gated) and runs the harness once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6CoherenceCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e6.Common;

const
  BUILD = 'CoherenceHarness.dpr builds (Win64 Debug)';
  EXITOK = 'harness overall exit code 0';
  HARNESS: array[0..10] of string = ('3 results returned', 'fresh member Indexed', 'fresh member IndexFresh',
    'fresh member CompiledFresh', 'fresh member NOT incoherent', 'stale-compile member Indexed', 'stale-compile member IndexFresh',
    'stale-compile member CompiledFresh=False', 'stale-compile member IS incoherent', 'absent member NOT Indexed',
    'absent member IS incoherent');
  LOG_LINES = 12;

function Ids: TArray<string>;
begin
  Result:= [BUILD];
  for var H: string in HARNESS do
    Result:= Result + [H];
  Result:= Result + [EXITOK];
end;

procedure TDLT4e6CoherenceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6coherence');
  try
    Fx.CopyFixture('tests\autotest\fixtures\coherence', 'fx');
    var Out: string:= Fx.P('fx\Win64\Debug');
    TDirectory.CreateDirectory(Out);
    var B: TDLProcResult:= TT4e6.GatedBat(Fx.Work, ['cd /d "' + Fx.P('fx') + '"',
      'dcc64 -CC ' + TT4e6.CliDccArgs + ' -E"' + Out + '" -N0"' + Out + '" CoherenceHarness.dpr']);
    var Log: string:= B.Both;
    var Ok: Boolean:= Log.Contains('BUILD_EXITCODE=0') and not Log.Contains('Error:');
    FRec.Add(BUILD, Ok, TT4e6.Tail(Log, LOG_LINES));
    var Exe: string:= TPath.Combine(Out, 'CoherenceHarness.exe');
    if not (Ok and TFile.Exists(Exe)) then
    begin
      TT4e6.NotReached(FRec, Ids, 1, 'FATAL: harness exe not found at ' + Exe);
      Exit;
    end;
    TT4e6.CopyTreeSitterDlls(Out);
    var R: TDLProcResult:= TDLProcess.Run(Exe, [Fx.P('coherence.sqlite'), TDLPaths.Repo('tests\autotest\fixtures\members\uWithForm.pas'),
      TDLPaths.Repo('tests\autotest\fixtures\members\uNoForm.pas'), Fx.P('does-not-exist\uGhost.pas')], Fx.Work);
    for var L: string in TT4e6.Lines(R.Both) do
    begin
      var M: TMatch:= TRegEx.Match(L, '^\s*(PASS|FAIL)\s+(.*?)(\s{2}.*)?$');
      if M.Success then
        FRec.Add(M.Groups[2].Value.Trim, M.Groups[1].Value = 'PASS', L.Trim);
    end;
    FRec.Add(EXITOK, R.ExitCode = 0, 'exit=' + R.ExitCode.ToString + ' out=' + R.Both.Trim);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e6CoherenceTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6CoherenceTest.TT4e6CoherenceCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6CoherenceCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e6CoherenceTest);

end.
