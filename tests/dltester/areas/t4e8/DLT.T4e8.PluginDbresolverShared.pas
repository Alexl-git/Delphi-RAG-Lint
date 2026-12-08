unit DLT.T4e8.PluginDbresolverShared;

/// <summary>Twin of run_plugin_dbresolver_shared.ps1: pins the live lint's --db choice for a unit shared by several projects
/// (ChooseLiveLintDbs, ParseResolveDbsJson). The runner builds tests\autotest\fixtures\livedbchoice\LiveDbChoiceHarness.dpr
/// (dcc64 -CC, no switches) and turns each 'PASS name' / 'FAIL name' line of the exe into one check.</summary>
/// <remarks>FIXDCC: build through TT4e8.BuildRun (gated, scratch). Without rsvars.bat the tests pass with a SKIP text.
/// 13 checks (build, 10 cases, count, exit code) -> 13 tests. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_plugin_dbresolver_shared.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8PluginDbresolverSharedTest = class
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
    procedure TT4e8PluginDbresolverSharedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e8.Common;

const
  TAIL_LINES = 4;
  EXPECTED = 10;
  C_BUILD = 'LiveDbChoiceHarness.dpr builds (Win64)';
  C_ALL = 'all 10 cases ran and passed';
  C_EXIT = 'harness exit code 0';
  CASES: array[0..9] of string = (
    'single-owner file -> that DB',
    'shared unit, active project among candidates -> active DB',
    'active DB matches case-insensitively',
    'active not a candidate, declared owner is -> owner',
    'shared unit, no tiebreak -> ALL candidates, not empty',
    'no candidates, declared owner known -> owner',
    'nothing known -> empty',
    'parse: stderr note before the array',
    'parse: empty array spliced into a note -> empty',
    'parse: no JSON at all -> empty');

function Ids: TArray<string>;
begin
  Result:= [C_BUILD];
  for var C: string in CASES do
    Result:= Result + [C];
  Result:= Result + [C_ALL, C_EXIT];
end;

procedure TDLT4e8PluginDbresolverSharedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4e8dbres');
  try
    try
      var B, R: TDLProcResult;
      var Ok: Boolean:= TT4e8.BuildRun(Fx, TDLPaths.Repo('tests\autotest\fixtures\livedbchoice'), 'LiveDbChoiceHarness.dpr', '',
        False, [], B, R);
      FRec.Add(C_BUILD, Ok, TT4e8.Tail(B.StdOut, TAIL_LINES));
      if not Ok then
      begin
        TT4e8.NotReached(FRec, Ids, FRec.Count, 'harness did not build');
        Exit;
      end;
      var Lines: TArray<string>:= TT4e8.Lines(R.Both);
      var Pass: Integer:= 0;
      for var L: string in Lines do
        if L.StartsWith('PASS ') then
          Inc(Pass);
      for var C: string in CASES do
      begin
        var Seen: Boolean:= False;
        var Bad: Boolean:= False;
        for var L: string in Lines do
        begin
          if L = 'PASS ' + C then
            Seen:= True;
          if L.StartsWith('FAIL ' + C) then
            Bad:= True;
        end;
        FRec.Add(C, Seen and not Bad, TT4e8.Tail(R.Both, TAIL_LINES));
      end;
      FRec.Add(C_ALL, Pass = EXPECTED, 'got ' + Pass.ToString);
      FRec.Add(C_EXIT, R.ExitCode = 0, 'exit=' + R.ExitCode.ToString);
    except
      on E: Exception do
        TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8PluginDbresolverSharedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8PluginDbresolverSharedTest.TT4e8PluginDbresolverSharedCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8PluginDbresolverSharedCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8PluginDbresolverSharedTest);

end.
