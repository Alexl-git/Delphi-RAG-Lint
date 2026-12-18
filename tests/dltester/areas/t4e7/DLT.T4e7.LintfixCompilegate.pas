unit DLT.T4e7.LintfixCompilegate;

/// <summary>Twin of run_lintfix_compilegate.ps1: `lint --fix --apply --project &lt;X.dproj&gt; --compile-gate` writes through
/// the compile gate on tests\fixtures\refactor\gatefix: a breaking fix is refused and rolled back (also under --json), a good
/// fix lands and the project builds, --no-compile-gate writes the break (positive control), and --compile-gate without
/// --project / --fix is a usage error, also for lint-all, lint-project and check-ast.</summary>
/// <remarks>ENGDCC: every `lint --fix ... --rsvars` that compiles runs through TT4eDcc.GatedRun on TDLPaths.EngineExe (the c control,
/// --no-compile-gate, and the e usage error compile nothing and run ungated);
/// index and the usage-error calls run on the process route (TT4e7Fx); the b4 msbuild runs through TT4e7.GatedBat. Every case
/// is a scratch copy with its own DB. rsvars.bat missing -> the runner's SKIP text for every id. 18 checks -> 18 tests.
/// Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lintfix_compilegate.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7LintfixCompilegateTest = class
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
    procedure TT4e7LintfixCompilegateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e7.Common;

type
  /// <summary>New-Case's result.</summary>
  TGfCase = record
    Dir, Db, Proj, UnitPath: string;
  end;

const
  TAIL_LINES = 4;
  RULE = 'redundant-as-tobject';
  FIXTURE = 'tests\fixtures\refactor\gatefix';
  GOOD_LINE = 27;
  BAD_LINE = 35;
  C_A1 = 'a1 exit 1';
  C_A2 = 'a2 REFUSED named';
  C_A3 = 'a3 bytes identical';
  C_D1 = 'd1 json exit 1';
  C_D2 = 'd2 json bytes identical';
  C_B1 = 'b1 exit 0';
  C_B2 = 'b2 line 27 rewritten';
  C_B3 = 'b3 line 35 untouched';
  C_B4 = 'b4 written project builds';
  C_C1 = 'c1 control exit 0';
  C_C2 = 'c2 control wrote the breaking fix';
  C_E1 = 'e1 no --project exit 2';
  C_E2 = 'e2 no --fix exit 2';
  C_E3 = 'e3 nothing written';
  C_FCTL = 'f control: lint-all without the flag is not exit 2';
  F_VERBS: array[0..2] of string = ('lint-all', 'lint-project', 'check-ast');

function FId(const pVerb: string): string;
begin
  Result:= 'f ' + pVerb + ' --compile-gate without --fix exit 2';
end;

function Ids: TArray<string>;
begin
  Result:= [C_A1, C_A2, C_A3, C_D1, C_D2, C_B1, C_B2, C_B3, C_B4, C_C1, C_C2, C_E1, C_E2, C_E3];
  for var V: string in F_VERBS do
    Result:= Result + [FId(V)];
  Result:= Result + [C_FCTL];
end;

function NewCase(pFx: TT4e7Fx; const pTag: string): TGfCase;
begin
  pFx.CopyFixture(FIXTURE, pTag);
  Result.Dir:= pFx.P(pTag);
  Result.Db:= TPath.Combine(Result.Dir, 'p.sqlite');
  Result.Proj:= TPath.Combine(Result.Dir, 'GfDemo.dproj');
  Result.UnitPath:= TPath.Combine(Result.Dir, 'GfUnit.pas');
  var R: TC4Res:= pFx.IndexProj(Result.Proj, Result.Db, ['--library-db', 'none']);
  if R.Code <> 0 then
    raise ET4e7.CreateFmt('index %s exit %d', [pTag, R.Code]);
end;

{ pGated: False for a run that cannot start a compiler (--no-compile-gate, or a usage error before any work): it takes no dcc slot (DCCGATE 1.71). }
function Fix(const pC: TGfCase; pLine: Integer; const pExtra: array of string; const pWork: string; pGated: Boolean = True): TDLProcResult;  // dl:ok boolean-flag-parameter, default-parameter -- REVIEWED 2026-12-18 DCCGATE: test helper: the flag only routes a non-compiling run around the dcc gate, all callers are in this unit
begin
  var A: TArray<string>:= ['lint', '--in', pC.UnitPath, '--db', pC.Db, '--enable', RULE, '--fix', '--fix-rule', RULE,
    '--fix-line', pLine.ToString, '--apply', '--no-backup', '--rsvars', T4E_RSVARS];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= (if pGated then TT4eDcc.GatedRun(TDLPaths.EngineExe, A, pWork) else TDLProcess.Run(TDLPaths.EngineExe, A, pWork));
end;

function LineOf(const pPath: string; pN: Integer): string;
begin
  var L: TArray<string>:= TFile.ReadAllLines(pPath);
  Result:= (if pN <= Length(L) then L[pN - 1].Trim else '');
end;

procedure TDLT4e7LintfixCompilegateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7lfgate');
  TT4eDcc.BeginTwinBudget; { TWINTIMEOUT 1.71: every gated call of this twin shares ONE gate budget }
  try
    try
      var A: TGfCase:= NewCase(Fx, 'a');
      var H0: string:= TT4e7.Sha1(A.UnitPath);
      var R: TDLProcResult:= Fix(A, BAD_LINE, ['--project', A.Proj, '--compile-gate'], Fx.Work);
      FRec.Add(C_A1, R.ExitCode = 1, Format('exit %d %s', [R.ExitCode, R.Both]));
      FRec.Add(C_A2, C4Rx(R.Both, 'REFUSED \('), R.Both);
      FRec.Add(C_A3, TT4e7.Sha1(A.UnitPath) = H0, LineOf(A.UnitPath, BAD_LINE));

      var D: TGfCase:= NewCase(Fx, 'd');
      var Hd: string:= TT4e7.Sha1(D.UnitPath);
      R:= Fix(D, BAD_LINE, ['--project', D.Proj, '--compile-gate', '--json'], Fx.Work);
      FRec.Add(C_D1, R.ExitCode = 1, 'exit ' + R.ExitCode.ToString);
      FRec.Add(C_D2, TT4e7.Sha1(D.UnitPath) = Hd, LineOf(D.UnitPath, BAD_LINE));

      var B: TGfCase:= NewCase(Fx, 'b');
      R:= Fix(B, GOOD_LINE, ['--project', B.Proj, '--compile-gate'], Fx.Work);
      FRec.Add(C_B1, R.ExitCode = 0, Format('exit %d %s', [R.ExitCode, R.Both]));
      FRec.Add(C_B2, SameText(LineOf(B.UnitPath, GOOD_LINE), 'Take(P);'), LineOf(B.UnitPath, GOOD_LINE));
      FRec.Add(C_B3, SameText(LineOf(B.UnitPath, BAD_LINE), 'Take(AWalk as TObject);'), LineOf(B.UnitPath, BAD_LINE));
      var Bb: TDLProcResult:= TT4e7.GatedBat(Fx.Work, 'b.bat', ['cd /D "' + B.Dir + '"',
        'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal GfDemo.dproj']);
      FRec.Add(C_B4, C4Rx(Bb.StdOut, 'BUILD_EXITCODE=0'), TT4e7.Tail(Bb.StdOut, TAIL_LINES));

      var Cc: TGfCase:= NewCase(Fx, 'c');
      R:= Fix(Cc, BAD_LINE, ['--project', Cc.Proj, '--no-compile-gate'], Fx.Work, False);
      FRec.Add(C_C1, R.ExitCode = 0, Format('exit %d %s', [R.ExitCode, R.Both]));
      FRec.Add(C_C2, SameText(LineOf(Cc.UnitPath, BAD_LINE), 'Take(AWalk);'), LineOf(Cc.UnitPath, BAD_LINE));

      var E: TGfCase:= NewCase(Fx, 'e');
      var He: string:= TT4e7.Sha1(E.UnitPath);
      R:= Fix(E, GOOD_LINE, ['--compile-gate'], Fx.Work, False);
      FRec.Add(C_E1, R.ExitCode = 2, Format('exit %d %s', [R.ExitCode, R.Both]));
      var U: TC4Res:= Fx.Run(['lint', '--in', E.UnitPath, '--db', E.Db, '--enable', RULE, '--project', E.Proj,
        '--compile-gate']);
      FRec.Add(C_E2, U.Code = 2, 'exit ' + U.Code.ToString);
      FRec.Add(C_E3, TT4e7.Sha1(E.UnitPath) = He);
      for var V: string in F_VERBS do
      begin
        U:= Fx.Run([V, '--db', E.Db, '--compile-gate']);
        FRec.Add(FId(V), (U.Code = 2) and C4Rx(U.Out, 'needs --fix'), 'exit ' + U.Code.ToString);
      end;
      U:= Fx.Run(['lint-all', '--output', Fx.P('lintall.txt'), '--db', E.Db]);
      FRec.Add(C_FCTL, U.Code <> 2, 'exit ' + U.Code.ToString);
    except
      on Ex: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    TT4eDcc.EndTwinBudget;
    Fx.Free;
  end;
end;

procedure TDLT4e7LintfixCompilegateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7LintfixCompilegateTest.TT4e7LintfixCompilegateCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7LintfixCompilegateCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7LintfixCompilegateTest);

end.
