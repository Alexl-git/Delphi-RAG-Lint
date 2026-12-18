unit DLT.T2d3.CyclePlanSplitIdentity;

/// <summary>The plan data of `cycles --plan` equals the rendered playbook: the DRAGLINT_TEST_DUMP_PLAN lines (items,
/// decisions, new units, per-file edits, .dpr / .dproj edits, predicted groups) match what the same run printed under
/// Step 1-4 and the expected `cycles` output, and the demo's cycles 1 and 3 are mechanical.</summary>
/// <remarks>Twin of tests\autotest\run_cycle_plan_split_identity.ps1, run with `--library-db none`. NOT twinned: the
/// byte-for-byte comparison with the oracle tests\fixtures\cyclefix\oracle\demo-plan.txt and its one-byte positive
/// control, and the cycle-2 mechanical verdict (R2 member hand-over) -- both need a copy of the platform library DB;
/// the self-index section (-SelfDb / -SelfOracle) is skipped by the old runner too unless given. Category t2d3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_cycle_plan_split_identity.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@f5fb -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2d3')]
  TDLT2d3CyclePlanSplitIdentityTest = class
  strict private
    FWork: string;
    FIdxExit, FExit: Integer;
    FText: string;
    FDump: TArray<string>;
    function PlanData(const pDump: TArray<string>): string;
    function DumpVal(const pLine, pKey: string): string;
    function DumpFor(pCycle: Integer): string;
  public
    /// <summary>Indexes the demo copy and runs the plan once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The demo indexed and `cycles --plan` ran (exit 0 or 1).</summary>
    [Test] procedure Ran;
    /// <summary>One dump line per rendered cycle (three).</summary>
    [Test] procedure Dump_OneLinePerCycle;
    /// <summary>The plan arrays equal the rendered playbook.</summary>
    [Test] procedure PlanArraysEqualRenderedPlaybook;
    /// <summary>Cycle 1 is mechanical (base class allowed by F5).</summary>
    [Test] procedure Cycle1_Mechanical;
    /// <summary>Cycle 3 is mechanical (R1).</summary>
    [Test] procedure Cycle3_Mechanical;
    /// <summary>Cycle 1's plan is non-trivial (items, new units, edits).</summary>
    [Test] procedure Cycle1_NonTrivial;
    /// <summary>Part B predicts democonfig -> demologger as a routine-call inversion.</summary>
    [Test] procedure PartB_RoutineInversion;
    /// <summary>Positive control: a one-count plan change is detected.</summary>
    [Test] procedure PositiveControl_CountMutation;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2d1.Common;

type
  /// <summary>What one rendered cycle printed.</summary>
  TCycleFacts = class
    Items, Decisions, Dpr, Dproj, Groups: Integer;
    NewUnits: TStringList;
    Edits: TStringList;
    Counts: TDictionary<string, Integer>;
    constructor Create;
    destructor Destroy; override;
    function EditText: string;
  end;

constructor TCycleFacts.Create;
begin
  inherited Create;
  Groups:= -1;
  NewUnits:= TStringList.Create;
  Edits:= TStringList.Create;
  Counts:= TDictionary<string, Integer>.Create;
end;

destructor TCycleFacts.Destroy;
begin
  Counts.Free;
  Edits.Free;
  NewUnits.Free;
  inherited;
end;

function TCycleFacts.EditText: string;
begin
  Result:= '';
  for var E: string in Edits do
  begin
    var N: Integer;
    if not Counts.TryGetValue(E, N) then
      N:= 0;
    Result:= Result + (if Result = '' then '' else '|') + E + ':' + N.ToString;
  end;
end;

function ParseFacts(const pText: string): TObjectDictionary<Integer, TCycleFacts>;
begin
  Result:= TObjectDictionary<Integer, TCycleFacts>.Create([doOwnsValues]);
  var Cur: TCycleFacts:= nil;
  var Sect, FileName: string;
  var InExpected, WantFence: Boolean;
  InExpected:= False;
  WantFence:= False;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
  begin
    var M: TMatch:= TRegEx.Match(L, '^## Cycle (\d+): ');
    if M.Success then
    begin
      Cur:= TCycleFacts.Create;
      Result.AddOrSetValue(StrToInt(M.Groups[1].Value), Cur);
      Sect:= '';
      FileName:= '';
      Continue;
    end;
    if Cur = nil then
      Continue;
    if WantFence then
    begin
      WantFence:= False;
      InExpected:= L = '```text';
      if InExpected then
        Cur.Groups:= 0;
      Continue;
    end;
    if InExpected then
    begin
      if L = '```' then
        InExpected:= False
      else if TRegEx.IsMatch(L, '^  \[\d+ units\] ') then
        Inc(Cur.Groups);
      Continue;
    end;
    M:= TRegEx.Match(L, '^### Step (\d+):');
    if M.Success then
    begin
      Sect:= 'step' + M.Groups[1].Value;
      FileName:= '';
      Continue;
    end;
    if L.StartsWith('### ') then
    begin
      Sect:= 'other';
      FileName:= '';
      Continue;
    end;
    if L.EndsWith('It must print exactly:') then
    begin
      WantFence:= True;
      Continue;
    end;
    if Sect = 'step1' then
    begin
      if TRegEx.IsMatch(L, '^\d+\. `') then
        Inc(Cur.Items);
    end
    else if Sect = 'step2' then
    begin
      if L.StartsWith('- `') then
        Inc(Cur.Decisions);
    end
    else if Sect = 'step3' then
    begin
      M:= TRegEx.Match(L, '^#### `([^`]+)` -> `');
      if M.Success then
        Cur.NewUnits.Add(M.Groups[1].Value);
    end
    else if Sect = 'step4' then
    begin
      M:= TRegEx.Match(L, '^#### `([^`]+)`  \(');
      if M.Success then
      begin
        FileName:= M.Groups[1].Value;
        Cur.Counts.AddOrSetValue(FileName, 0);
        if not TRegEx.IsMatch(FileName, '\.dpr(oj)?$') then
          Cur.Edits.Add(FileName);
      end
      else if (FileName <> '') and TRegEx.IsMatch(L, '^E\d+\. ') then
        Cur.Counts[FileName]:= Cur.Counts[FileName] + 1;
    end;
  end;
  for var C: TCycleFacts in Result.Values do
    for var K: string in C.Counts.Keys do
      if TRegEx.IsMatch(K, '\.dpr$') then
        C.Dpr:= C.Counts[K]
      else if TRegEx.IsMatch(K, '\.dproj$') then
        C.Dproj:= C.Counts[K];
end;

function TDLT2d3CyclePlanSplitIdentityTest.DumpVal(const pLine, pKey: string): string;
begin
  Result:= '';
  for var Kv: string in pLine.Split([#9]) do
  begin
    var I: Integer:= Kv.IndexOf('=');
    if (I > 0) and (Kv.Substring(0, I) = pKey) then
      Exit(Kv.Substring(I + 1));
  end;
end;

function TDLT2d3CyclePlanSplitIdentityTest.DumpFor(pCycle: Integer): string;
begin
  Result:= '';
  for var L: string in FDump do
    if StrToIntDef(DumpVal(L, 'cycle'), -1) = pCycle then
      Exit(L);
end;

function TDLT2d3CyclePlanSplitIdentityTest.PlanData(const pDump: TArray<string>): string;
begin
  Result:= '';
  var Facts: TObjectDictionary<Integer, TCycleFacts>:= ParseFacts(FText);
  try
    if Length(pDump) <> Facts.Count then
      Result:= Result + 'cycles: dump ' + Length(pDump).ToString + ' vs text ' + Facts.Count.ToString + '; ';
    for var Line: string in pDump do
    begin
      var N: Integer:= StrToIntDef(DumpVal(Line, 'cycle'), -1);
      var T: TCycleFacts;
      if not Facts.TryGetValue(N, T) then
      begin
        Result:= Result + 'cycle ' + N.ToString + ' not rendered; ';
        Continue;
      end;
      var DumpEdits: string:= '';
      for var E: string in DumpVal(Line, 'edits').Split(['|']) do
        if (E <> '') and not E.EndsWith(':0') then
          DumpEdits:= DumpEdits + (if DumpEdits = '' then '' else '|') + E;
      var Pred: Integer:= if T.Groups < 0 then 0 else T.Groups - (Facts.Count - 1);
      var Keys: TArray<string>:= ['items', 'decisions', 'newunits', 'dpr', 'dproj', 'predicted'];
      var Want: TArray<string>:= [T.Items.ToString, T.Decisions.ToString, string.Join('|', T.NewUnits.ToStringArray), T.Dpr.ToString,
        T.Dproj.ToString, Pred.ToString];
      for var I: Integer:= 0 to High(Keys) do
        if not SameStr(DumpVal(Line, Keys[I]), Want[I]) then
          Result:= Result + 'cycle ' + N.ToString + ' ' + Keys[I] + ': plan [' + DumpVal(Line, Keys[I]) + '] vs text [' + Want[I] + ']; ';
      if not SameStr(DumpEdits, T.EditText) then
        Result:= Result + 'cycle ' + N.ToString + ' edits: plan [' + DumpEdits + '] vs text [' + T.EditText + ']; ';
      if (DumpVal(Line, 'verdict') = 'refused') <> (DumpVal(Line, 'refusals') <> '') then
        Result:= Result + 'cycle ' + N.ToString + ' verdict [' + DumpVal(Line, 'verdict') + '] vs refusals [' + DumpVal(Line, 'refusals') + ']; ';
    end;
  finally
    Facts.Free;
  end;
end;

procedure TDLT2d3CyclePlanSplitIdentityTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d3-plansplit');  // dl:ok duplicate-code@a749 -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
  var Root: string:= TPath.Combine(FWork, 'circular-demo');
  TDirectory.CreateDirectory(Root);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('circular-demo')) do
  begin
    var Ext: string:= LowerCase(TPath.GetExtension(F));
    if (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dproj') or (Ext = '.inc') or (Ext = '.dfm') then
      TFile.Copy(F, TPath.Combine(Root, TPath.GetFileName(F)), True);
  end;
  var Db: string:= TPath.Combine(FWork, 'demo.sqlite');
  FIdxExit:= TDA.Run(['index', '--project', TPath.Combine(Root, 'CircularDemo.dproj'), '--db', Db], FWork).ExitCode;
  var DumpFile: string:= TPath.Combine(FWork, 'dump.txt');
  TDA.Env('DRAGLINT_TEST_DUMP_PLAN', DumpFile);
  try
    var R:= TDA.Run(['cycles', '--db', Db, '--edges', '--causes', '--plan', '--format', 'text', '--library-db', 'none'], FWork);
    FExit:= R.ExitCode;
    FText:= R.StdOut;
  finally
    TDA.Env('DRAGLINT_TEST_DUMP_PLAN', '');
  end;
  FDump:= nil;
  if TFile.Exists(DumpFile) then
    for var L: string in TFile.ReadAllLines(DumpFile) do
      if L <> '' then
        FDump:= FDump + [L];
end;

procedure TDLT2d3CyclePlanSplitIdentityTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d3CyclePlanSplitIdentityTest.Ran;
begin
  Assert.AreEqual(0, FIdxExit, 'index exit');
  Assert.IsTrue((FExit = 0) or (FExit = 1), 'cycles --plan exit=' + FExit.ToString);
end;

procedure TDLT2d3CyclePlanSplitIdentityTest.Dump_OneLinePerCycle;
begin
  var Facts: TObjectDictionary<Integer, TCycleFacts>:= ParseFacts(FText);
  try
    Assert.IsTrue((Length(FDump) = 3) and (Facts.Count = 3), 'dump=' + Length(FDump).ToString + ' text=' + Facts.Count.ToString);  // dl:ok magic-literal@d0f4 -- REVIEWED 2026-12-04 DLINT: expected value (count, exit code or 1-based index) the assertion pins; a named constant would only restate the assertion
  finally
    Facts.Free;
  end;
end;

procedure TDLT2d3CyclePlanSplitIdentityTest.PlanArraysEqualRenderedPlaybook;
begin
  Assert.AreEqual('', PlanData(FDump), 'plan vs text mismatches');
end;

procedure TDLT2d3CyclePlanSplitIdentityTest.Cycle1_Mechanical;
begin
  var L: string:= DumpFor(1);
  Assert.IsTrue((DumpVal(L, 'verdict') = 'mechanical') and (DumpVal(L, 'refusals') = ''),
    '[' + DumpVal(L, 'verdict') + ' / ' + DumpVal(L, 'refusals') + ']');
end;

procedure TDLT2d3CyclePlanSplitIdentityTest.Cycle3_Mechanical;
begin
  var L: string:= DumpFor(3);  // dl:ok magic-literal@63cc -- REVIEWED 2026-12-04 DLINT: ordinal of the planted cycle / fixture entry this test inspects
  Assert.IsTrue((DumpVal(L, 'verdict') = 'mechanical') and (DumpVal(L, 'refusals') = ''),
    '[' + DumpVal(L, 'verdict') + ' / ' + DumpVal(L, 'refusals') + ']');
end;

procedure TDLT2d3CyclePlanSplitIdentityTest.Cycle1_NonTrivial;
begin
  var L: string:= DumpFor(1);
  Assert.IsTrue((StrToIntDef(DumpVal(L, 'items'), 0) > 0) and (DumpVal(L, 'newunits') <> '') and (DumpVal(L, 'edits') <> ''), L);
end;

procedure TDLT2d3CyclePlanSplitIdentityTest.PartB_RoutineInversion;
begin
  var Hits: TArray<string>:= nil;
  for var L: string in FText.Replace(#13#10, #10).Split([#10]) do
    if L.StartsWith('- `democonfig -> demologger`:') then
      Hits:= Hits + [L];
  Assert.IsTrue((Length(Hits) = 1) and Hits[0].EndsWith('-- mechanical: recipe: routine-call inversion'), string.Join(' | ', Hits));
end;

procedure TDLT2d3CyclePlanSplitIdentityTest.PositiveControl_CountMutation;
begin
  var Mut: TArray<string>:= Copy(FDump);
  Assert.IsTrue(Length(Mut) > 0, 'no dump lines');
  var M: TMatch:= TRegEx.Match(Mut[0], 'items=(\d+)');
  Assert.IsTrue(M.Success, 'no items= in ' + Mut[0]);
  Mut[0]:= Mut[0].Replace(M.Value, 'items=' + (StrToInt(M.Groups[1].Value) + 1).ToString);
  Assert.AreNotEqual('', PlanData(Mut), 'a one-count plan change was not detected');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d3CyclePlanSplitIdentityTest);

end.
