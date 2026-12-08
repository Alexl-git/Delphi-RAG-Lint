unit DLT.T4e10.V167Rcf1;

/// <summary>Twin of run_v167_RCF1.ps1: lane RC-F1 (1.67, PLAN-RULES-167 P1.1), six new rules each with a `lint --fix` fixer routed through the compile gate (tests\fixtures\v167\autofix): A catalog row, B fires / silent without --enable, C fix through the gate (proof line, byte-identical to after.pas, no dlgp left), D reindex silent + idempotent, E every decline*.pas untouched, F the gate REFUSES through a sibling's project, G (free-then-nil-to-freeandnil) a compile-error refusal with its --no-compile-gate positive control.</summary>
/// <remarks>ENGDCC: every `lint --fix --apply` spawns msbuild, so each engine call holds one TT4eDcc.Slot (TGate.Fix); scratch copies only. rsvars missing -> the runner's SKIP (all checks pass as SKIP). 6 rules x 12 + 1 extra decline variant + 4 G = 77 checks -> 77 tests. The runner's -Only switch is not twinned (battery runs all). Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_RCF1.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V167Rcf1Test = class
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
    procedure TT4e10Rcf1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e10.Gate,  // dl:ok uses-global-census@cd23 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e10.Common;

const
  FX = 'tests\fixtures\v167\autofix\';
  RULES: array[0..5] of string = ('contains-before-remove', 'empty-argument-list', 'explicit-tobject-inheritance',
    'free-then-nil-to-freeandnil', 'pascal-style-result', 'use-last-element');
  ON_NOW: array[0..3] of string = ('explicit-tobject-inheritance', 'free-then-nil-to-freeandnil', 'pascal-style-result',
    'use-last-element');
  FREE_RULE = 'free-then-nil-to-freeandnil';
  G_IDS: array[0..3] of string = (' G refuse.pas fires', ' G gate refuses: exit 1, REFUSED (compile-error)',
    ' G unit byte-identical after the refusal', ' G positive control: --no-compile-gate writes the breaking fix');

function IsOn(const pRule: string): Boolean;
begin
  Result:= False;
  for var R: string in ON_NOW do
    if R = pRule then
      Result:= True;
end;

function Declines(const pRule: string): TArray<string>;
begin
  if pRule = FREE_RULE then  // dl:ok ifthen-to-if-expression@d00e -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin keeps the runner IfThen shape one-to-one
    Result:= ['decline-property', 'decline']
  else
    Result:= ['decline'];
end;

function Ids: TArray<string>;
begin
  Result:= [];
  for var R: string in RULES do
  begin
    Result:= Result + [R + ' A rules --json fixable=true, default_enabled=' + LowerCase(BoolToStr(IsOn(R), True)),
      R + ' B fires on before.pas', R + ' B without --enable: ON by default same findings / OFF silent', R + ' C exit 0',
      R + ' C proof line', R + ' C unit byte-identical to after.pas', R + ' C no proof line left',
      R + ' D rule silent on the fixed unit', R + ' D second --fix: exit 0, no byte changed'];
    for var V: string in Declines(R) do
      Result:= Result + [R + ' E ' + V + '.pas: no byte changed, no gate run'];
    Result:= Result + [R + ' F gate refuses: exit 1, REFUSED (not-compiled)', R + ' F unit byte-identical after the refusal'];
  end;
  for var S: string in G_IDS do
    Result:= Result + [FREE_RULE + S];
end;

function NewC(pG: TGate; const pRule, pVariant: string): TGateCase;
begin
  Result:= pG.NewCopy([FX + 'RcfOneDemo.dpr', FX + 'RcfOneDemo.dproj'], FX + pRule + '\' + pVariant + '.pas', 'RcfUnit.pas',
    'RcfOneDemo.dproj');
end;

procedure TDLT4e10V167Rcf1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var G: TGate:= TGate.Create('t4e10rcf1');
  try
    try
      if not TT4eDcc.Available then
      begin
        for var S: string in Ids do
          FRec.Add(S, True, 'SKIP: no rsvars');
        Exit;
      end;
      var Id: TArray<string>:= Ids;
      var N: Integer:= 0;
      for var Rule: string in RULES do
      begin
        var Cnt: Integer;
        var Row: TJSONObject:= G.RuleRow(Rule, Cnt);
        var On_: Boolean:= IsOn(Rule);
        FRec.Add(Id[N], (Cnt = 1) and GateBool(Row, 'fixable') and (GateBool(Row, 'default_enabled') = On_));
        Inc(N);
        var After: string:= TDLPaths.Repo(FX + Rule + '\after.pas');
        var C: TGateCase:= NewC(G, Rule, 'before');
        var F1: Integer:= G.Found(C, Rule, True);
        FRec.Add(Id[N], F1 >= 1, 'findings=' + F1.ToString);
        Inc(N);
        var F2: Integer:= G.Found(C, Rule, False);
        FRec.Add(Id[N], (if On_ then (F2 >= 1) and (F2 = F1) else F2 = 0), 'findings=' + F2.ToString + ' opt-in=' + F1.ToString);
        Inc(N);
        var R: TGateRes:= G.Fix(C, Rule, C.Proj, [], True);
        FRec.Add(Id[N], R.Code = 0, 'exit ' + R.Code.ToString + ' ' + R.Out);
        Inc(N);
        FRec.Add(Id[N], C4Rx(R.Out, GATE_PROOF_RX), R.Out);
        Inc(N);
        FRec.Add(Id[N], GateHash(C.UnitPath) = GateHash(After));
        Inc(N);
        FRec.Add(Id[N], GateNoMarker(C.Dir));
        Inc(N);
        G.IndexCopy(C);
        var F3: Integer:= G.Found(C, Rule, True);
        FRec.Add(Id[N], F3 = 0, 'findings=' + F3.ToString);
        Inc(N);
        var H1: string:= GateHash(C.UnitPath);
        var R2: TGateRes:= G.Fix(C, Rule, C.Proj, [], True);
        FRec.Add(Id[N], (R2.Code = 0) and (GateHash(C.UnitPath) = H1), 'exit ' + R2.Code.ToString + ' ' + R2.Out);
        Inc(N);
        for var V: string in Declines(Rule) do
        begin
          var D: TGateCase:= NewC(G, Rule, V);
          var HD: string:= GateHash(D.UnitPath);
          R:= G.Fix(D, Rule, D.Proj, [], True);
          FRec.Add(Id[N], (GateHash(D.UnitPath) = HD) and not C4Rx(R.Out, 'compile gate: build 1'), 'exit ' + R.Code.ToString + ' ' + R.Out);
          Inc(N);
        end;
        var A: TGateCase:= NewC(G, Rule, 'before');
        var B: TGateCase:= NewC(G, Rule, 'before');
        var HA: string:= GateHash(A.UnitPath);
        R:= G.Fix(A, Rule, B.Proj, [], True);
        FRec.Add(Id[N], (R.Code = 1) and C4Rx(R.Out, 'REFUSED \(not-compiled\)'), 'exit ' + R.Code.ToString + ' ' + R.Out);
        Inc(N);
        FRec.Add(Id[N], GateHash(A.UnitPath) = HA);
        Inc(N);
      end;
      { G: the compile-error refusal }
      var GC: TGateCase:= NewC(G, FREE_RULE, 'refuse');
      FRec.Add(Id[N], G.Found(GC, FREE_RULE, True) = 1);
      Inc(N);
      var HG: string:= GateHash(GC.UnitPath);
      var RG: TGateRes:= G.Fix(GC, FREE_RULE, GC.Proj, [], True);  // dl:ok duplicate-code@19a4 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
      FRec.Add(Id[N], (RG.Code = 1) and C4Rx(RG.Out, 'REFUSED \(compile-error\)'), 'exit ' + RG.Code.ToString + ' ' + RG.Out);
      Inc(N);
      FRec.Add(Id[N], GateHash(GC.UnitPath) = HG);
      Inc(N);
      RG:= G.Fix(GC, FREE_RULE, GC.Proj, ['--no-compile-gate'], True);
      FRec.Add(Id[N], C4Rx(TFile.ReadAllText(GC.UnitPath), 'FreeAndNil\(T\);'), 'exit ' + RG.Code.ToString + ' ' + RG.Out);
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    G.Free;
  end;
end;

procedure TDLT4e10V167Rcf1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V167Rcf1Test.TT4e10Rcf1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10Rcf1Check', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10V167Rcf1Test);

end.
