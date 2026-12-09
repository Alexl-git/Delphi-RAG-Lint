unit DLT.T4e7.NamingFixGate;

/// <summary>Twin of run_naming_fix_gate.ps1: a naming rename by `lint --fix --apply` goes through the compile gate whenever
/// --project names a .dproj, with or without --compile-gate and even with --no-compile-gate: a broken baseline refuses it,
/// a clean one writes it and builds; without --project it writes (positive control), and a non-naming fix with
/// --no-compile-gate stays ungated.</summary>
/// <remarks>ENGDCC: every `lint --fix ... --rsvars` (the engine compiles) runs through TT4eDcc.GatedRun on TDLPaths.EngineExe
/// with DRAGLINT_RENAME_TEST_UNGATED=1 set for the child, as the runner sets it; index on the process route (TT4e7Fx); the g2
/// msbuild through TT4e7.GatedBat. rsvars.bat missing -> the runner's SKIP text for every id. 11 checks -> 11 tests.
/// Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_naming_fix_gate.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7NamingFixGateTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7NamingFixGateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e7.Common;

type
  /// <summary>New-Case's result.</summary>
  TNfCase = record
    Dir, Db, Proj, UnitPath: string;
  end;

const
  TAIL_LINES = 4;
  FIXTURE = 'tests\fixtures\refactor\gatefix';
  NAMING = 'local-var-casing';
  ENV_UNGATED = 'DRAGLINT_RENAME_TEST_UNGATED';
  CRLF = #13#10;
  EXTRA = 'procedure Counted;' + CRLF + 'var' + CRLF + '  my_count: Integer;' + CRLF + 'begin' + CRLF + '  my_count:= 1;' + CRLF +
    '  Inc(my_count);' + CRLF + 'end;' + CRLF;
  BROKEN = 'unit GfBroken;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'implementation' + CRLF + CRLF + 'procedure X;' + CRLF +
    'begin' + CRLF + '  NoSuchRoutine(;' + CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF;
  C_G1A = 'g1 broken baseline + --project: exit 1';
  C_G1B = 'g1 REFUSED named';
  C_G1C = 'g1 bytes identical';
  C_G2A = 'g2 clean baseline: exit 0';
  C_G2B = 'g2 local renamed';
  C_G2C = 'g2 written project builds';
  C_C1 = 'c1 POSITIVE CONTROL: no --project writes the rename (exit 0)';
  C_C2 = 'c2 CONTROL: a non-naming fix with --project --no-compile-gate is ungated (writes)';
  C_G3A = 'g3 naming fix + --no-compile-gate stays gated: exit 1';
  C_G3B = 'g3 bytes identical';
  C_G3C = 'g3 note names the rename gate';
  LINE27 = 27;

function Ids: TArray<string>;
begin
  Result:= [C_G1A, C_G1B, C_G1C, C_G2A, C_G2B, C_G2C, C_C1, C_C2, C_G3A, C_G3B, C_G3C];
end;

function NewCase(pFx: TT4e7Fx; const pTag: string; pBroken: Boolean): TNfCase;  // dl:ok boolean-flag-parameter@c2c6 -- REVIEWED 2026-12-06 DTEST4E t4e7: the switch mirrors New-Case's own [bool]$Broken
begin
  pFx.CopyFixture(FIXTURE, pTag);
  Result.Dir:= pFx.P(pTag);
  Result.UnitPath:= TPath.Combine(Result.Dir, 'GfUnit.pas');
  var T: string:= TFile.ReadAllText(Result.UnitPath);
  T:= T.Replace('procedure RunAll;' + CRLF + 'begin', EXTRA + CRLF + 'procedure RunAll;' + CRLF + 'begin').Replace(
    '  UseGood;' + CRLF + 'end;', '  UseGood;' + CRLF + '  Counted;' + CRLF + 'end;');
  TFile.WriteAllText(Result.UnitPath, T, TEncoding.ASCII);
  if pBroken then
  begin
    TFile.WriteAllText(TPath.Combine(Result.Dir, 'GfBroken.pas'), BROKEN, TEncoding.ASCII);
    var Dpr: string:= TPath.Combine(Result.Dir, 'GfDemo.dpr');
    TFile.WriteAllText(Dpr, TFile.ReadAllText(Dpr).Replace('GfUnit in ''GfUnit.pas'';', 'GfUnit in ''GfUnit.pas'',' + CRLF +
      '  GfBroken in ''GfBroken.pas'';'), TEncoding.ASCII);
  end;
  Result.Db:= TPath.Combine(Result.Dir, 'p.sqlite');
  Result.Proj:= TPath.Combine(Result.Dir, 'GfDemo.dproj');
  pFx.IndexProj(Result.Proj, Result.Db, ['--library-db', 'none']);
end;

function Fix(const pC: TNfCase; const pRule: string; const pMore: array of string; const pWork: string): TDLProcResult;
begin
  var A: TArray<string>:= ['lint', '--in', pC.UnitPath, '--db', pC.Db, '--enable', pRule, '--fix', '--fix-rule', pRule,
    '--apply', '--no-backup', '--rsvars', T4E_RSVARS];
  for var X: string in pMore do
    A:= A + [X];
  Result:= TT4eDcc.GatedRun(TDLPaths.EngineExe, A, pWork);
end;

procedure TDLT4e7NamingFixGateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var OldEnv: string:= System.SysUtils.GetEnvironmentVariable(ENV_UNGATED);
  SetEnvironmentVariable(PChar(ENV_UNGATED), '1');
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7nfgate');
  try
    try
      var G1: TNfCase:= NewCase(Fx, 'g1', True);
      var H1: string:= TT4e7.Sha1(G1.UnitPath);
      var R: TDLProcResult:= Fix(G1, NAMING, ['--project', G1.Proj], Fx.Work);
      FRec.Add(C_G1A, R.ExitCode = 1, Format('exit %d %s', [R.ExitCode, R.Both]));
      FRec.Add(C_G1B, C4Rx(R.Both, 'REFUSED'), R.Both);
      FRec.Add(C_G1C, TT4e7.Sha1(G1.UnitPath) = H1, TFile.ReadAllText(G1.UnitPath));

      var G2: TNfCase:= NewCase(Fx, 'g2', False);
      R:= Fix(G2, NAMING, ['--project', G2.Proj], Fx.Work);
      var T2: string:= TFile.ReadAllText(G2.UnitPath);
      FRec.Add(C_G2A, R.ExitCode = 0, Format('exit %d %s', [R.ExitCode, R.Both]));
      FRec.Add(C_G2B, not T2.Contains('my_count') and C4Rx(T2, 'Inc\(\w+\)'), T2);
      var Bb: TDLProcResult:= TT4e7.GatedBat(Fx.Work, 'b.bat', ['cd /D "' + G2.Dir + '"',
        'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal GfDemo.dproj']);
      FRec.Add(C_G2C, C4Rx(Bb.StdOut, 'BUILD_EXITCODE=0'), TT4e7.Tail(Bb.StdOut, TAIL_LINES));

      var C1: TNfCase:= NewCase(Fx, 'c1', True);
      R:= Fix(C1, NAMING, [], Fx.Work);
      FRec.Add(C_C1, (R.ExitCode = 0) and not TFile.ReadAllText(C1.UnitPath).Contains('my_count'),
        Format('exit %d %s', [R.ExitCode, R.Both]));

      var C2: TNfCase:= NewCase(Fx, 'c2', True);
      R:= Fix(C2, 'redundant-as-tobject', ['--project', C2.Proj, '--fix-line', LINE27.ToString, '--no-compile-gate'], Fx.Work);
      var L: TArray<string>:= TFile.ReadAllLines(C2.UnitPath);
      FRec.Add(C_C2, (R.ExitCode = 0) and (Length(L) >= LINE27) and SameText(L[LINE27 - 1].Trim, 'Take(P);'),
        Format('exit %d %s', [R.ExitCode, R.Both]));

      var G3: TNfCase:= NewCase(Fx, 'g3', True);
      var H3: string:= TT4e7.Sha1(G3.UnitPath);
      R:= Fix(G3, NAMING, ['--project', G3.Proj, '--no-compile-gate'], Fx.Work);
      FRec.Add(C_G3A, R.ExitCode = 1, Format('exit %d %s', [R.ExitCode, R.Both]));
      FRec.Add(C_G3B, TT4e7.Sha1(G3.UnitPath) = H3);
      FRec.Add(C_G3C, C4Rx(R.Both, 'naming renames are written through the compile gate'), R.Both);
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
    SetEnvironmentVariable(PChar(ENV_UNGATED), (if OldEnv = '' then nil else PChar(OldEnv)));
  end;
end;

procedure TDLT4e7NamingFixGateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7NamingFixGateTest.TT4e7NamingFixGateCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7NamingFixGateCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7NamingFixGateTest);

end.
