unit DLT.T4e10.V166GateAProof;

/// <summary>Twin of run_v166_GATE_A_proof.ps1: lane GATE-A (1.66), the compile gate PROVES that build 2 compiled the rewritten units (fixture tests\fixtures\refactor\gatefix): N1 the breaking fix in copy A gated by the SIBLING copy B is REFUSED (not-compiled), P1 the good fix gated by A's own project is proved, P2 hints hidden in the project still prove, P3 a UTF-8 BOM unit keeps its BOM.</summary>
/// <remarks>ENGDCC: every `lint --fix --apply` spawns msbuild, so each engine call holds one TT4eDcc.Slot (TGate.Fix); scratch copies only. rsvars missing -> the runner's SKIP (all checks pass as SKIP). 20 checks (N1a-e, P1a-f, P2a-d, P3a-e) -> 20 tests. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_GATE_A_proof.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V166GateAProofTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10GateACheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.DateUtils,
  DLT.T4e.Dcc,
  DLT.T4e10.Gate,  // dl:ok uses-global-census@cd23 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e10.Common;

const
  RULE = 'redundant-as-tobject';
  FIXTURE = 'tests\fixtures\refactor\gatefix';
  BAD_LINE = 35;
  GOOD_LINE = 27;
  MAX_MTIME_DRIFT_MS = 2;
  CK: array[0..19] of string = ('N1a exit 1', 'N1b REFUSED (not-compiled) names the unit', 'N1c A\GfUnit.pas byte-identical',
    'N1d B\GfDemo.dpr byte-identical', 'N1e B\GfDemo.dpr last-write time kept (ms)', 'P1a exit 0', 'P1b proof line',
    'P1c line 27 rewritten', 'P1d no proof line left', 'P1e dpr byte-identical', 'P1f build 2 counts no proof hint', 'P2a exit 0',
    'P2b proved despite DCC_Hints=false', 'P2c line 27 rewritten', 'P2d no proof line left', 'P3a exit 0', 'P3b proved',
    'P3c BOM kept first', 'P3d no proof line left', 'P3e line 27 rewritten');

function Ids: TArray<string>;
begin
  Result:= [];
  for var S: string in CK do
    Result:= Result + [S];
end;

function LineOf(const pPath: string; pN: Integer): string;
begin
  Result:= TFile.ReadAllLines(pPath, TEncoding.UTF8)[pN - 1].Trim;
end;

procedure TDLT4e10V166GateAProofTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var G: TGate:= TGate.Create('t4e10gatea');
  try
    try
      if not TT4eDcc.Available then
      begin
        for var Id: string in Ids do
          FRec.Add(Id, True, 'SKIP: no rsvars');
        Exit;
      end;
      { N1: the edit is in A, the gate builds B }
      var A: TGateCase:= G.NewCopyDir(FIXTURE, 'GfUnit.pas', 'GfDemo.dproj');
      var B: TGateCase:= G.NewCopyDir(FIXTURE, 'GfUnit.pas', 'GfDemo.dproj');
      var HA: string:= GateHash(A.UnitPath);
      var BDpr: string:= TPath.Combine(B.Dir, 'GfDemo.dpr');
      var HB: string:= GateHash(BDpr);
      var MB: TDateTime:= TFile.GetLastWriteTimeUtc(BDpr);
      var R: TGateRes:= G.Fix(A, RULE, B.Proj, [], True, BAD_LINE);
      FRec.Add(CK[0], R.Code = 1, 'exit ' + R.Code.ToString + ' ' + R.Out);
      FRec.Add(CK[1], C4Rx(R.Out, 'REFUSED \(not-compiled\)') and C4Rx(R.Out, 'GfUnit\.pas'), R.Out);
      FRec.Add(CK[2], GateHash(A.UnitPath) = HA, LineOf(A.UnitPath, BAD_LINE));
      FRec.Add(CK[3], GateHash(BDpr) = HB);
      FRec.Add(CK[4], MilliSecondsBetween(TFile.GetLastWriteTimeUtc(BDpr), MB) < MAX_MTIME_DRIFT_MS);
      { P1: positive control }
      var P: TGateCase:= G.NewCopyDir(FIXTURE, 'GfUnit.pas', 'GfDemo.dproj');
      var PDpr: string:= TPath.Combine(P.Dir, 'GfDemo.dpr');
      var HP: string:= GateHash(PDpr);
      R:= G.Fix(P, RULE, P.Proj, [], True, GOOD_LINE);
      FRec.Add(CK[5], R.Code = 0, 'exit ' + R.Code.ToString + ' ' + R.Out);
      FRec.Add(CK[6], C4Rx(R.Out, GATE_PROOF_RX), R.Out);
      FRec.Add(CK[7], LineOf(P.UnitPath, GOOD_LINE) = 'Take(P);', LineOf(P.UnitPath, GOOD_LINE));
      FRec.Add(CK[8], GateNoMarker(P.Dir));
      FRec.Add(CK[9], GateHash(PDpr) = HP);
      FRec.Add(CK[10], C4Rx(R.Out, 'build 2 \(after the write\): 0 error\(s\), \d+ warning\(s\), 0 hint\(s\)'), R.Out);
      { P2: hints hidden in the project }
      var H: TGateCase:= G.NewCopyDir(FIXTURE, 'GfUnit.pas', 'GfDemo.dproj');
      var Grp: string:= '<PropertyGroup Condition="''$(Base)''!=''''">';
      TFile.WriteAllText(H.Proj, TFile.ReadAllText(H.Proj).Replace(Grp, Grp + #13#10'<DCC_Hints>false</DCC_Hints>'), TEncoding.ASCII);
      G.IndexCopy(H);
      R:= G.Fix(H, RULE, H.Proj, [], True, GOOD_LINE);
      FRec.Add(CK[11], R.Code = 0, 'exit ' + R.Code.ToString + ' ' + R.Out);
      FRec.Add(CK[12], C4Rx(R.Out, GATE_PROOF_RX), R.Out);
      FRec.Add(CK[13], LineOf(H.UnitPath, GOOD_LINE) = 'Take(P);', LineOf(H.UnitPath, GOOD_LINE));
      FRec.Add(CK[14], GateNoMarker(H.Dir));
      { P3: UTF-8 BOM unit }
      var U: TGateCase:= G.NewCopyDir(FIXTURE, 'GfUnit.pas', 'GfDemo.dproj');
      var Bytes: TBytes:= TFile.ReadAllBytes(U.UnitPath);
      TFile.WriteAllBytes(U.UnitPath, TBytes.Create($EF, $BB, $BF) + Bytes);  // dl:ok magic-literal@bdf6 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      G.IndexCopy(U);
      R:= G.Fix(U, RULE, U.Proj, [], True, GOOD_LINE);
      FRec.Add(CK[15], R.Code = 0, 'exit ' + R.Code.ToString + ' ' + R.Out);
      FRec.Add(CK[16], C4Rx(R.Out, GATE_PROOF_RX), R.Out);
      var After: TBytes:= TFile.ReadAllBytes(U.UnitPath);
      FRec.Add(CK[17], (Length(After) > 2) and (After[0] = $EF) and (After[1] = $BB) and (After[2] = $BF));  // dl:ok magic-literal@0a3c -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add(CK[18], GateNoMarker(U.Dir));
      FRec.Add(CK[19], LineOf(U.UnitPath, GOOD_LINE) = 'Take(P);', LineOf(U.UnitPath, GOOD_LINE));
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    G.Free;
  end;
end;

procedure TDLT4e10V166GateAProofTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V166GateAProofTest.TT4e10GateACheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10GateACheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10V166GateAProofTest);

end.
