unit DLT.T4e9.GateCompileGate;

/// <summary>Twin of run_v151_GATE_compile_gate.ps1: wave v151 lane GATE (P14): the compile gate of `lint --fix --apply` is on by default whenever --project names a .dproj: a breaking fix is REFUSED (compile-error), build-1 errors stop the run (dirty-baseline, every error line), success reports the new warnings / hints of build 2, --no-compile-gate writes unbuilt (positive control), both flags together is a usage error.</summary>
/// <remarks>ENGDCC: every `lint --fix ... --rsvars` (the engine compiles) runs through TT4eDcc.GatedRun on TDLPaths.EngineExe; index on the process route (TT4e9Fx); every case is a scratch copy with its own DB. rsvars.bat missing -> the runner SKIP for every id. 23 checks -> 23 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_GATE_compile_gate.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9GateCompileGateTest = class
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
    procedure TT4e9GateCompileGateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  System.DateUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e9.Common;

const
  FX_GT = 'tests\autotest\fixtures\v151-GATE\gtdemo';
  FX_GF = 'tests\fixtures\refactor\gatefix';
  RULE_AS = 'redundant-as-tobject';
  RULE_SELF = 'self-assignment';
  C_A1 = 'a1 default gate: exit 1';
  C_A2 = 'a2 REFUSED (compile-error)';
  C_A3 = 'a3 bytes identical';
  C_A4 = 'a4 build-2 error line named';
  C_B1 = 'b1 dirty baseline: exit 1';
  C_B2 = 'b2 REFUSED (dirty-baseline)';
  C_B3 = 'b3 first error listed';
  C_B4 = 'b4 second error listed';
  C_B5 = 'b5 build-1 counts line';
  C_B7 = 'b7 fatal F2063 listed too';
  C_B6 = 'b6 bytes identical';
  C_C1 = 'c1 exit 0';
  C_C2 = 'c2 self-assignment removed';
  C_C3 = 'c3 build-1 counts';
  C_C4 = 'c4 new-message header';
  C_C5 = 'c5 H2164 for LCount is new';
  C_C6 = 'c6 LOld (both builds) is not new';
  C_C7 = 'c7 gone count';
  C_D1 = 'd1 opt-out exit 0';
  C_D2 = 'd2 opt-out wrote the breaking fix';
  C_D3 = 'd3 opt-out did not build';
  C_E1 = 'e1 both flags exit 2';
  C_E2 = 'e2 nothing written';

type
  /// <summary>New-Case's result.</summary>
  TGtCase = record
    Dir, Db, Proj, UnitPath: string;
  end;

function Ids: TArray<string>;
begin
  Result:= [C_A1, C_A2, C_A3, C_A4, C_B1, C_B2, C_B3, C_B4, C_B5, C_B7, C_B6, C_C1, C_C2, C_C3, C_C4, C_C5, C_C6, C_C7, C_D1, C_D2,
    C_D3, C_E1, C_E2];
end;

function NewCase(pFx: TT4e9Fx; const pTag, pFixture, pProj, pUnit: string): TGtCase;  // dl:ok parameter-type-too-wide@c7a3 -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  pFx.CopyFixture(pFixture, pTag);
  Result.Dir:= pFx.P(pTag);
  Result.UnitPath:= TPath.Combine(Result.Dir, pUnit);
  Result.Proj:= TPath.Combine(Result.Dir, pProj);
  Result.Db:= TPath.Combine(Result.Dir, 'p.sqlite');
end;

procedure IndexCase(pFx: TT4e9Fx; const pC: TGtCase; const pTag: string);
begin
  var R: TC4Res:= pFx.IndexProj(pC.Proj, pC.Db, ['--library-db', 'none']);
  if R.Code <> 0 then
    raise ET4e9.CreateFmt('index %s exit %d', [pTag, R.Code]);
end;

function Fix(pFx: TT4e9Fx; const pC: TGtCase; const pRule: string; pLine: Integer; const pExtra: array of string): TDLProcResult;  // dl:ok parameter-type-too-wide@7b5a -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  var A: TArray<string>:= ['lint', '--in', pC.UnitPath, '--db', pC.Db, '--enable', pRule, '--fix', '--fix-rule', pRule, '--fix-line',
    pLine.ToString, '--apply', '--no-backup', '--rsvars', T4E_RSVARS];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= TT4eDcc.GatedRun(TDLPaths.EngineExe, A, pFx.Work);
end;

function LineOf(const pPath: string; pN: Integer): string;
begin
  var L: TArray<string>:= TFile.ReadAllLines(pPath);
  Result:= (if pN <= Length(L) then L[pN - 1].Trim else '');
end;

procedure TDLT4e9GateCompileGateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9gate');
  try
    try
      var A: TGtCase:= NewCase(Fx, 'a', FX_GF, 'GfDemo.dproj', 'GfUnit.pas');
      IndexCase(Fx, A, 'a');
      var Ha: string:= TT4e9.Sha1(A.UnitPath);
      var R: TDLProcResult:= Fix(Fx, A, RULE_AS, 35, ['--project', A.Proj]);  // dl:ok magic-literal@fdbe, large-magic-number@fdbe -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add(C_A1, R.ExitCode = 1, Format('exit %d %s', [R.ExitCode, R.Both]));
      FRec.Add(C_A2, C4Rx(R.Both, 'REFUSED \(compile-error\)'), R.Both);
      FRec.Add(C_A3, TT4e9.Sha1(A.UnitPath) = Ha, LineOf(A.UnitPath, 35));  // dl:ok magic-literal@1b1c, large-magic-number@1b1c -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add(C_A4, C4Rx(R.Both, 'compile gate: build 2 error: .*E2010'), R.Both);

      var B: TGtCase:= NewCase(Fx, 'b', FX_GT, 'GtDemo.dproj', 'GtUnit.pas');
      TFile.WriteAllText(B.UnitPath, TFile.ReadAllText(B.UnitPath).Replace('LOld:= 0;', 'LOld:= GateMissingOne + GateMissingTwo;'),
        TEncoding.ASCII);
      IndexCase(Fx, B, 'b');
      var Hb: string:= TT4e9.Sha1(B.UnitPath);
      R:= Fix(Fx, B, RULE_SELF, 20, ['--project', B.Proj]);  // dl:ok magic-literal@2a15 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add(C_B1, R.ExitCode = 1, Format('exit %d %s', [R.ExitCode, R.Both]));
      FRec.Add(C_B2, C4Rx(R.Both, 'REFUSED \(dirty-baseline\)'), R.Both);
      FRec.Add(C_B3, C4Rx(R.Both, 'compile gate: build 1 error: .*GateMissingOne'), R.Both);
      FRec.Add(C_B4, C4Rx(R.Both, 'compile gate: build 1 error: .*GateMissingTwo'), R.Both);
      FRec.Add(C_B5, C4Rx(R.Both, 'compile gate: build 1 \(before the write\): 3 error\(s\), 0 warning\(s\), 0 hint\(s\)'), R.Both);
      FRec.Add(C_B7, C4Rx(R.Both, 'compile gate: build 1 error: .*F2063'), R.Both);
      FRec.Add(C_B6, TT4e9.Sha1(B.UnitPath) = Hb);

      var C: TGtCase:= NewCase(Fx, 'c', FX_GT, 'GtDemo.dproj', 'GtUnit.pas');
      IndexCase(Fx, C, 'c');
      R:= Fix(Fx, C, RULE_SELF, 20, ['--project', C.Proj]);  // dl:ok magic-literal@bcd0 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add(C_C1, R.ExitCode = 0, Format('exit %d %s', [R.ExitCode, R.Both]));
      FRec.Add(C_C2, not C4Rx(TFile.ReadAllText(C.UnitPath), 'LCount:= LCount'), LineOf(C.UnitPath, 20));  // dl:ok magic-literal@9465 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add(C_C3, C4Rx(R.Both, 'compile gate: build 1 \(before the write\): 0 error\(s\), 1 warning\(s\), 2 hint\(s\)'), R.Both);
      FRec.Add(C_C4, C4Rx(R.Both, 'compile gate: 1 new warning\(s\)/hint\(s\) after the write'), R.Both);
      FRec.Add(C_C5, C4Rx(R.Both, 'compile gate: new: .*H2164.*LCount'), R.Both);
      FRec.Add(C_C6, not C4Rx(R.Both, 'compile gate: new: .*LOld'), R.Both);
      FRec.Add(C_C7, C4Rx(R.Both, 'compile gate: 2 warning\(s\)/hint\(s\) of build 1 are gone'), R.Both);

      var D: TGtCase:= NewCase(Fx, 'd', FX_GF, 'GfDemo.dproj', 'GfUnit.pas');
      IndexCase(Fx, D, 'd');
      R:= Fix(Fx, D, RULE_AS, 35, ['--project', D.Proj, '--no-compile-gate']);  // dl:ok magic-literal@e67f, large-magic-number@e67f -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add(C_D1, R.ExitCode = 0, Format('exit %d %s', [R.ExitCode, R.Both]));
      FRec.Add(C_D2, LineOf(D.UnitPath, 35) = 'Take(AWalk);', LineOf(D.UnitPath, 35));  // dl:ok magic-literal@1fc3, large-magic-number@1fc3 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add(C_D3, not C4Rx(R.Both, 'compile gate: build 1'), R.Both);

      var E: TGtCase:= NewCase(Fx, 'e', FX_GF, 'GfDemo.dproj', 'GfUnit.pas');
      IndexCase(Fx, E, 'e');
      var He: string:= TT4e9.Sha1(E.UnitPath);
      R:= Fix(Fx, E, RULE_AS, 27, ['--project', E.Proj, '--compile-gate', '--no-compile-gate']);  // dl:ok magic-literal@b948, large-magic-number@b948 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add(C_E1, R.ExitCode = 2, Format('exit %d %s', [R.ExitCode, R.Both]));
      FRec.Add(C_E2, TT4e9.Sha1(E.UnitPath) = He);
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9GateCompileGateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9GateCompileGateTest.TT4e9GateCompileGateCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9GateCompileGateCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9GateCompileGateTest);

end.