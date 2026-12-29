unit DLT.T4e10.V167Rcf3;

/// <summary>Twin of run_v167_RCF3.ps1: lane RC-F3 (1.67, PLAN-RULES-167 P1.3), four declaration-section rules each with a `lint --fix` fixer routed through the compile gate. R: rule fixtures (finding lines equal the expected set per file and id; a plain lint reports only the three ON-by-default ids); A catalog row (+ fix_manual_only), B fires / silent without --enable, C fix through the gate (proof line, byte-identical to after*.pas), D reindex + idempotent, E every decline*.pas still fires and stays untouched, F the gate REFUSES through a sibling's project, G (uses-not-alphabetical) silent with the index on refuse.pas (an order-dependent pair, 1.70.1), fires without one, compile-error refusal + --no-compile-gate control, H manual-only batch fix writes nothing.</summary>
/// <remarks>R is compile-free; A-H run `lint --fix --apply` through the compile gate, so each such engine call holds one TT4eDcc.Slot (TGate.Fix); scratch copies only. rsvars missing -> the runner's "SKIP A-H" (R still runs; A-H checks pass as SKIP here). The runner copies rules\*.scm and *.json beside the engine exe; the twin does the same into the lane-private engine folder. -Only and -RulesOnly are not twinned. 60 R + 8 A + 48 B-D + 10 E + 8 F + 5 G/H = 139 checks -> 139 tests. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_RCF3.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V167Rcf3Test = class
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
    procedure TT4e10Rcf3Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Generics.Collections,
  System.StrUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e10.Gate,  // dl:ok uses-global-census@cd23 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e10.Common;

type
  TFixCase = record
    Rule: string;
    Before: TArray<string>;
    BeforeN: TArray<Integer>;
    Decline: TArray<string>;
    DeclineN: TArray<Integer>;
  end;

  TRuleCase = record
    FileRel: string;
    Hits: TArray<string>; { 'id=11,34' }
    Gate: Boolean; { linted without the strict config: the default intent gate (1.70.1 USESALPHA) }
  end;

const
  RX = 'tests\fixtures\v167\rcf3\';
  LINT = 'tests\lint\';
  FX = 'tests\fixtures\v167\autofix\';
  { the strict uses-not-alphabetical policy (threshold 0) the RC-F3 fixtures were written for, copied beside each copy }
  STRICT_CFG = FX + 'strict\drag-lint-lint.json';
  // positive-control: consecutive-declaration-section
  // positive-control: uses-not-alphabetical
  RULE_IDS: array[0..3] of string = ('consecutive-declaration-section', 'empty-declaration-section', 'legacy-initialization-section',
    'uses-not-alphabetical');
  ON_NOW: array[0..1] of string = ('empty-declaration-section', 'legacy-initialization-section');
  MANUAL = 'uses-not-alphabetical';

function RC(const pFile: string; const pHits: TArray<string>; pGate: Boolean = False): TRuleCase;  // dl:ok boolean-flag-parameter -- REVIEWED 2026-12-18 USESALPHA: test twin row helper mirrors the runner's Gate key
begin
  Result.FileRel:= pFile;
  Result.Hits:= pHits;
  Result.Gate:= pGate;
end;

function FC(const pRule: string; const pBefore: TArray<string>; const pBeforeN: TArray<Integer>; const pDecline: TArray<string>;
  const pDeclineN: TArray<Integer>): TFixCase;
begin
  Result.Rule:= pRule;
  Result.Before:= pBefore;
  Result.BeforeN:= pBeforeN;
  Result.Decline:= pDecline;
  Result.DeclineN:= pDeclineN;
end;

function RuleCases: TArray<TRuleCase>;
begin
  Result:= [
    RC(RX + 'Sections.pas', ['consecutive-declaration-section=11,34,60,68']),
    RC(RX + 'EmptyUnit.pas', ['empty-declaration-section=1']),
    RC(RX + 'EmptyUnitInit.pas', []),
    RC(RX + 'EmptyUnitInclude.pas', []),
    RC(RX + 'EmptyUnitAggregator.pas', []),
    RC(RX + 'UsesOrder.pas', ['uses-not-alphabetical=9,17']),
    RC(RX + 'UsesSorted.pas', []),
    RC(RX + 'UsesGroups.pas', ['uses-not-alphabetical=20,25']),
    RC(RX + 'UsesUnsorted.pas', ['uses-not-alphabetical=10,10,11']),
    RC(RX + 'UsesSlip.pas', ['uses-not-alphabetical=16'], True),
    RC(RX + 'UsesUnsorted.pas', [], True),
    RC(RX + 'UsesProgram.dpr', []),
    RC(LINT + 'empty-declaration-section.pas', ['empty-declaration-section=9,16,28,53,57']),
    RC(LINT + 'legacy-initialization-section.pas', ['legacy-initialization-section=15']),
    RC(LINT + 'legacy-initialization-section-empty.pas', ['legacy-initialization-section=7']),
    RC(LINT + 'legacy-initialization-section-good.pas', [])];
end;

function FixCases: TArray<TFixCase>;
begin
  Result:= [
    FC('consecutive-declaration-section', ['before'], [6], ['decline'], [3]),  // dl:ok magic-literal@3e86 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    FC('empty-declaration-section', ['before'], [2], ['decline'], [3]),  // dl:ok magic-literal@a697 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    FC('legacy-initialization-section', ['before', 'before-empty'], [1, 1], ['decline', 'decline-oneline'], [1, 1]),
    FC('uses-not-alphabetical', ['before', 'before-oneline'], [2, 1], ['decline'], [2])];
end;

function InSet(const pItem: string; const pSet: array of string): Boolean;
begin
  Result:= MatchText(pItem, pSet);
end;

function WantLines(const pCase: TRuleCase; const pId: string): string;
begin
  Result:= '';
  for var H: string in pCase.Hits do
    if H.StartsWith(pId + '=') then
      Result:= H.Substring(Length(pId) + 1);
end;

/// The finding lines of one rule in a `lint --json` answer: ascending, comma-joined.
function GotLines(const pJson, pRule: string): string;
begin
  Result:= '';
  var I: Integer:= pJson.IndexOf('[');
  if I < 0 then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson.Substring(I));
  try
    if V is TJSONArray then
    begin
      var Ls: TList<Integer>:= TList<Integer>.Create;
      try
        for var E: TJSONValue in TJSONArray(V) do
          if (E is TJSONObject) and (C4Str(E, 'rule') = pRule) then
            Ls.Add(C4Int(E, 'start_line'));
        Ls.Sort;
        for var L: Integer in Ls do
          Result:= Result + (if Result = '' then '' else ',') + L.ToString;
      finally
        Ls.Free;
      end;
    end;
  finally
    V.Free;
  end;
end;

function LintJson(const pWork: string; const pArgs: array of string): string;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, pWork).StdOut;
end;

function Ids: TArray<string>;
begin
  Result:= [];
  for var C: TRuleCase in RuleCases do
  begin
    var Name: string:= TPath.GetFileName(C.FileRel) + (if C.Gate then ' (default threshold)' else '');
    for var Id: string in RULE_IDS do
      Result:= Result + ['R ' + Name + ' ' + Id + ': lines [' + WantLines(C, Id) + ']'];
    Result:= Result + ['R ' + Name + ' plain lint: the two ON-by-default ids on exactly their lines, the two OFF ids silent (since 2.12)'];
  end;
  for var F: TFixCase in FixCases do
  begin
    var Manual: Boolean:= F.Rule = MANUAL;  // dl:ok identifier-case-mismatch@58a8 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin line mirrors the runner; reviewed 1:1 against it
    var On_: Boolean:= InSet(F.Rule, ON_NOW);
    Result:= Result + [F.Rule + ' A rules --json fixable=true, default_enabled=' + LowerCase(BoolToStr(On_, True)),
      F.Rule + ' A fix_manual_only=' + LowerCase(BoolToStr(Manual, True))];
    for var V: string in F.Before do
      Result:= Result + [F.Rule + ' B ' + V + '.pas fires', F.Rule + ' B ' + V + '.pas without --enable (ON: same count / OFF: silent)',
        F.Rule + ' C ' + V + '.pas exit 0', F.Rule + ' C ' + V + '.pas proof line', F.Rule + ' C ' + V + '.pas unit byte-identical to after',
        F.Rule + ' C ' + V + '.pas no proof line left', F.Rule + ' D ' + V + '.pas rule silent on the fixed unit',
        F.Rule + ' D ' + V + '.pas second --fix: exit 0, no byte changed'];
    for var V: string in F.Decline do
      Result:= Result + [F.Rule + ' E ' + V + '.pas still fires', F.Rule + ' E ' + V + '.pas: no byte changed, no gate run'];
    Result:= Result + [F.Rule + ' F gate refuses: exit 1, REFUSED (not-compiled)', F.Rule + ' F unit byte-identical after the refusal'];
    if Manual then
      Result:= Result + [F.Rule + ' G refuse.pas silent with the index (both used units declare TThing)',
        F.Rule + ' G positive control: refuse.pas linted without an index fires 1', F.Rule + ' G gate refuses: exit 1, REFUSED (compile-error)',
        F.Rule + ' G unit byte-identical after the refusal', F.Rule + ' G positive control: --no-compile-gate writes the sort',
        F.Rule + ' H manual-only: a batch --fix without --fix-rule changes no byte'];
  end;
end;

function NewC(pG: TGate; const pRule, pVariant: string): TGateCase;
begin
  Result:= pG.NewCopy([FX + 'RcfThreeDemo.dpr', FX + 'RcfThreeDemo.dproj', FX + 'rcf3-support\RcfAlpha.pas', FX + 'rcf3-support\RcfZeta.pas', STRICT_CFG],
    FX + pRule + '\' + pVariant + '.pas', 'RcfUnit.pas', 'RcfThreeDemo.dproj');
end;

procedure CopyRules;
begin
  var Dst: string:= TPath.Combine(TPath.GetDirectoryName(TDLPaths.EngineExe), 'rules');
  TDirectory.CreateDirectory(Dst);
  for var Pat: string in ['*.scm', '*.json'] do
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('rules'), Pat) do
      TFile.Copy(F, TPath.Combine(Dst, TPath.GetFileName(F)), True);
end;

procedure TDLT4e10V167Rcf3Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var G: TGate:= TGate.Create('t4e10rcf3');
  var AllIds: TArray<string>:= Ids;
  var N: Integer:= 0;
  try
    try
      CopyRules;
      var IdList: string:= string.Join(',', RULE_IDS);
      var RWork: string:= TPath.Combine(G.Work, 'r');
      var GWork: string:= TPath.Combine(G.Work, 'rg');
      TDirectory.CreateDirectory(RWork);
      TDirectory.CreateDirectory(GWork);
      TFile.Copy(TDLPaths.Repo(STRICT_CFG), TPath.Combine(RWork, 'drag-lint-lint.json'), True);
      for var C: TRuleCase in RuleCases do
      begin
        var Name: string:= TPath.GetFileName(C.FileRel);
        var Copy_: string:= TPath.Combine(if C.Gate then GWork else RWork, Name);
        TFile.Copy(TDLPaths.Repo(C.FileRel), Copy_, True);
        var Found: string:= LintJson(G.Work, ['lint', Copy_, '--enable', IdList, '--json']);
        for var Id: string in RULE_IDS do
        begin
          var Got: string:= GotLines(Found, Id);
          FRec.Add(AllIds[N], WantLines(C, Id) = Got, 'got [' + Got + ']');
          Inc(N);
        end;
        TDLProcess.PlainDefaults:= True;
        var Plain: string:= LintJson(G.Work, ['lint', Copy_, '--json']);
        TDLProcess.PlainDefaults:= False;
        var Bad: string:= '';
        for var Id: string in RULE_IDS do
        begin
          var WantP: string:= (if InSet(Id, ON_NOW) then WantLines(C, Id) else '');
          var GotP: string:= GotLines(Plain, Id);
          if WantP <> GotP then
            Bad:= Bad + Id + ' want [' + WantP + '] got [' + GotP + ']; ';
        end;
        FRec.Add(AllIds[N], Bad = '', Bad);
        Inc(N);
      end;
      if not TT4eDcc.Available then
      begin
        while N < Length(AllIds) do
        begin
          FRec.Add(AllIds[N], True, 'SKIP A-H: no rsvars');
          Inc(N);
        end;
        Exit;
      end;
      for var F: TFixCase in FixCases do
      begin
        var Cnt: Integer;
        var Row: TJSONObject:= G.RuleRow(F.Rule, Cnt);
        var Manual: Boolean:= F.Rule = MANUAL;  // dl:ok identifier-case-mismatch@58a8 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin line mirrors the runner; reviewed 1:1 against it
        var IsOn: Boolean:= InSet(F.Rule, ON_NOW);
        FRec.Add(AllIds[N], (Cnt = 1) and GateBool(Row, 'fixable') and (GateBool(Row, 'default_enabled') = IsOn));
        Inc(N);
        FRec.Add(AllIds[N], (Cnt = 1) and (GateBool(Row, 'fix_manual_only') = Manual));
        Inc(N);
        for var K: Integer:= 0 to High(F.Before) do
        begin
          var V: string:= F.Before[K];
          var After: string:= TDLPaths.Repo(FX + F.Rule + '\' + V.Replace('before', 'after') + '.pas');
          var C: TGateCase:= NewC(G, F.Rule, V);
          var Nn: Integer:= G.Found(C, F.Rule, True);
          FRec.Add(AllIds[N], Nn = F.BeforeN[K], 'findings=' + Nn.ToString);
          Inc(N);
          Nn:= G.Found(C, F.Rule, False);
          FRec.Add(AllIds[N], (if IsOn then Nn = F.BeforeN[K] else Nn = 0), 'findings=' + Nn.ToString);
          Inc(N);
          var R: TGateRes:= G.Fix(C, F.Rule, C.Proj, [], True);
          FRec.Add(AllIds[N], R.Code = 0, 'exit ' + R.Code.ToString + ' ' + R.Out);
          Inc(N);
          FRec.Add(AllIds[N], C4Rx(R.Out, GATE_PROOF_RX), R.Out);
          Inc(N);
          FRec.Add(AllIds[N], GateHash(C.UnitPath) = GateHash(After));
          Inc(N);
          FRec.Add(AllIds[N], GateNoMarker(C.Dir));
          Inc(N);
          G.IndexCopy(C);
          Nn:= G.Found(C, F.Rule, True);
          FRec.Add(AllIds[N], Nn = 0, 'findings=' + Nn.ToString);
          Inc(N);
          var H1: string:= GateHash(C.UnitPath);
          var R2: TGateRes:= G.Fix(C, F.Rule, C.Proj, [], True);
          FRec.Add(AllIds[N], (R2.Code = 0) and (GateHash(C.UnitPath) = H1), 'exit ' + R2.Code.ToString + ' ' + R2.Out);
          Inc(N);
        end;
        for var K: Integer:= 0 to High(F.Decline) do
        begin
          var D: TGateCase:= NewC(G, F.Rule, F.Decline[K]);
          var Nn: Integer:= G.Found(D, F.Rule, True);
          FRec.Add(AllIds[N], Nn = F.DeclineN[K], 'findings=' + Nn.ToString);
          Inc(N);
          var HD: string:= GateHash(D.UnitPath);
          var R: TGateRes:= G.Fix(D, F.Rule, D.Proj, [], True);
          FRec.Add(AllIds[N], (GateHash(D.UnitPath) = HD) and not C4Rx(R.Out, 'compile gate: build 1'), 'exit ' + R.Code.ToString + ' ' + R.Out);
          Inc(N);
        end;
        var A: TGateCase:= NewC(G, F.Rule, 'before');
        var B: TGateCase:= NewC(G, F.Rule, 'before');
        var HA: string:= GateHash(A.UnitPath);
        var RF: TGateRes:= G.Fix(A, F.Rule, B.Proj, [], True);
        FRec.Add(AllIds[N], (RF.Code = 1) and C4Rx(RF.Out, 'REFUSED \(not-compiled\)'), 'exit ' + RF.Code.ToString + ' ' + RF.Out);
        Inc(N);
        FRec.Add(AllIds[N], GateHash(A.UnitPath) = HA);
        Inc(N);
        if Manual then
        begin
          var GC: TGateCase:= NewC(G, F.Rule, 'refuse');
          FRec.Add(AllIds[N], G.Found(GC, F.Rule, True) = 0);
          Inc(N);
          GC.Db:= '';  { from here on: no index, so the rule cannot see the clash and fires (the runner's -Loose) }
          FRec.Add(AllIds[N], G.Found(GC, F.Rule, True) = 1);
          Inc(N);  // dl:ok duplicate-code@e056 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
          var HG: string:= GateHash(GC.UnitPath);
          var RG: TGateRes:= G.Fix(GC, F.Rule, GC.Proj, [], True);  // dl:ok duplicate-code@34c4 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
          FRec.Add(AllIds[N], (RG.Code = 1) and C4Rx(RG.Out, 'REFUSED \(compile-error\)'), 'exit ' + RG.Code.ToString + ' ' + RG.Out);
          Inc(N);
          FRec.Add(AllIds[N], GateHash(GC.UnitPath) = HG);
          Inc(N);
          RG:= G.Fix(GC, F.Rule, GC.Proj, ['--no-compile-gate'], True);
          FRec.Add(AllIds[N], C4Rx(TFile.ReadAllText(GC.UnitPath), 'RcfAlpha,\s+RcfZeta;'), 'exit ' + RG.Code.ToString + ' ' + RG.Out);
          Inc(N);
          var HC: TGateCase:= NewC(G, F.Rule, 'before');
          var HH: string:= GateHash(HC.UnitPath);
          RG:= G.Fix(HC, F.Rule, HC.Proj, [], False);
          FRec.Add(AllIds[N], GateHash(HC.UnitPath) = HH, 'exit ' + RG.Code.ToString + ' ' + RG.Out);
          Inc(N);
        end;
      end;
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, AllIds, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    G.Free;
  end;
end;

procedure TDLT4e10V167Rcf3Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V167Rcf3Test.TT4e10Rcf3Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10Rcf3Check', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10V167Rcf3Test);

end.
