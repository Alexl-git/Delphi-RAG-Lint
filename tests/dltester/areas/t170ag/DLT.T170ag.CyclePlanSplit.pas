unit DLT.T170ag.CyclePlanSplit;

/// <summary>Twin of the retired tests/autotest/run_cycle_plan_split_identity.ps1: `cycles --plan` on circular-demo prints the playbook byte for byte as the oracle tests\fixtures\cyclefix\oracle\demo-plan.txt, and the plan data DRAGLINT_TEST_DUMP_PLAN dumps (items, decisions, new units, per-file edits, .dpr / .dproj edits, predicted groups) equals what the same run printed; the demo's three cycles are mechanical.</summary>
/// <remarks>14 checks -> 14 tests, check for check (ids = the runner's label text before its detail). The run happens once in [SetupFixture] into a TC4Rec; the platform library DB (the copy DLTESTER_AG_LIBRARY_DB names, else the platform library) is passed read only (the runner copied it; `cycles` opens it read only). Without it the demo section is SKIPPED as in the runner: only `demo oracle exists` is checked, every other id passes with the SKIP text. The optional self-index section (-SelfDb / -SelfOracle) is skipped by the runner unless given and is not twinned. Category t170ag.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cycle_plan_split_identity.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ag')]
  TDLT170agCyclePlanSplitIdentityTest = class
  strict private
    FRec: TC4Rec;
    FWork: string;
    FSkip: string;
  public
    /// <summary>Runs the plan once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT170agCyclePlanSplitIdentityCheck(const pId: string);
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
  DLT.Engine,
  DLT.T170ag.Common,
  DLT.T2d1.Common;

const
  /// The demo project has exactly three cycles, as the retired runner pinned.
  DEMO_CYCLES = 3;
  ID_ORACLE = 'demo oracle exists';
  ID_INDEXED = 'demo indexed';
  ID_RAN = 'demo cycles --plan ran';
  ID_CRLF = 'demo oracle is CRLF ASCII and non-empty';
  ID_BYTES = 'demo byte-identical to the oracle';
  ID_PC1 = 'positive control: a one-byte oracle change is detected';
  ID_DUMP = 'demo: plan dump written, one line per cycle';
  ID_ARRAYS = 'demo: plan arrays equal the rendered playbook';
  ID_C1 = 'demo: cycle 1 is mechanical (base class allowed by F5)';
  ID_C2 = 'demo: cycle 2 is mechanical (R2)';
  ID_C3 = 'demo: cycle 3 is mechanical (R1)';
  ID_NONTRIVIAL = 'demo: cycle 1 plan is non-trivial (items, new units, edits)';
  ID_PARTB = 'demo: Part B predicts democonfig -> demologger as routine-call inversion (as the re-run after Part A does)';
  ID_PC2 = 'positive control: a one-count plan change is detected';
  SKIP_NOLIB = 'SKIP: no platform library DB (the demo section is skipped as in the runner)';

{ The --library-db of the plan: DLTESTER_AG_LIBRARY_DB (a COPY, for lanes that must not open the real one) or the platform library. }
function LibDb: string;
begin
  Result:= GetEnvironmentVariable('DLTESTER_AG_LIBRARY_DB');
  if Result = '' then
    Result:= AG_LIBRARY_WIN64;
end;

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
  var ReCycle: TRegEx:= TRegEx.Create('^## Cycle (\d+): ');
  var ReGroup: TRegEx:= TRegEx.Create('^  \[\d+ units\] ');
  var ReStep: TRegEx:= TRegEx.Create('^### Step (\d+):');
  var ReItem: TRegEx:= TRegEx.Create('^\d+\. `');
  var ReNewUnit: TRegEx:= TRegEx.Create('^#### `([^`]+)` -> `');
  var ReEditFile: TRegEx:= TRegEx.Create('^#### `([^`]+)`  \(');
  var ReProjFile: TRegEx:= TRegEx.Create('\.dpr(oj)?$');
  var ReEdit: TRegEx:= TRegEx.Create('^E\d+\. ');
  var ReDpr: TRegEx:= TRegEx.Create('\.dpr$');
  var ReDproj: TRegEx:= TRegEx.Create('\.dproj$');
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
  begin
    var M: TMatch:= ReCycle.Match(L);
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
      else if ReGroup.IsMatch(L) then
        Inc(Cur.Groups);
      Continue;
    end;
    M:= ReStep.Match(L);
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
    if Sect = 'step1' then  // dl:ok string-if-chain@1bb6 -- REVIEWED 2026-12-22 INT23E: each section branch has its own body (counter, list or dictionary), a lookup would only move the branches
    begin
      if ReItem.IsMatch(L) then
        Inc(Cur.Items);
    end
    else if Sect = 'step2' then
    begin
      if L.StartsWith('- `') then
        Inc(Cur.Decisions);
    end
    else if Sect = 'step3' then
    begin
      M:= ReNewUnit.Match(L);
      if M.Success then
        Cur.NewUnits.Add(M.Groups[1].Value);
    end
    else if Sect = 'step4' then
    begin
      M:= ReEditFile.Match(L);
      if M.Success then
      begin
        FileName:= M.Groups[1].Value;
        Cur.Counts.AddOrSetValue(FileName, 0);
        if not ReProjFile.IsMatch(FileName) then
          Cur.Edits.Add(FileName);
      end
      else if (FileName <> '') and ReEdit.IsMatch(L) then
        Cur.Counts[FileName]:= Cur.Counts[FileName] + 1;
    end;
  end;
  for var C: TCycleFacts in Result.Values do
    for var K: string in C.Counts.Keys do
      if ReDpr.IsMatch(K) then
        C.Dpr:= C.Counts[K]
      else if ReDproj.IsMatch(K) then
        C.Dproj:= C.Counts[K];
end;

{ The value of one key of a dump line (tab separated key=value), '' when absent. }
function DumpVal(const pLine, pKey: string): string;
begin
  Result:= '';
  for var Kv: string in pLine.Split([#9]) do
  begin
    var I: Integer:= Kv.IndexOf('=');
    if (I > 0) and (Kv.Substring(0, I) = pKey) then
      Exit(Kv.Substring(I + 1));
  end;
end;

{ The dump line of one cycle, '' when absent. }
function DumpFor(const pDump: TArray<string>; pCycle: Integer): string;
begin
  Result:= '';
  for var L: string in pDump do
    if StrToIntDef(DumpVal(L, 'cycle'), -1) = pCycle then
      Exit(L);
end;

{ The mismatches between the dumped plans and the rendered text ('' = agree). }
function PlanData(const pText: string; const pDump: TArray<string>): string;
begin
  Result:= '';
  var Facts: TObjectDictionary<Integer, TCycleFacts>:= ParseFacts(pText);
  try
    if Length(pDump) <> Facts.Count then
      Result:= Result + 'cycles: dump ' + Length(pDump).ToString + ' vs text ' + Facts.Count.ToString + '; ';
    for var Line: string in pDump do
    begin
      var N: Integer:= StrToIntDef(DumpVal(Line, 'cycle'), -1);
      var T: TCycleFacts;
      if not Facts.TryGetValue(N, T) then
      begin
        Result:= Result + 'cycle ' + N.ToString + ' not rendered; ';  // dl:ok concat-in-loop@2bab -- REVIEWED 2026-12-22 INT23E: failure text of a test check, one append per mismatching cycle of a three-cycle demo
        Continue;
      end;
      var DumpEdits: string:= '';
      for var E: string in DumpVal(Line, 'edits').Split(['|']) do
        if (E <> '') and not E.EndsWith(':0') then
          DumpEdits:= DumpEdits + (if DumpEdits = '' then '' else '|') + E;  // dl:ok concat-in-loop@2a99 -- REVIEWED 2026-12-22 INT23E: a handful of edit counts per cycle; joins one comparison string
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

{ The first differing line of two texts, as the runner's detail. }
function FirstDiff(const pActual, pExpected: string): string;
begin
  var A: TArray<string>:= pActual.Split([#10]);
  var E: TArray<string>:= pExpected.Split([#10]);
  var N: Integer:= Length(A);
  if Length(E) < N then
    N:= Length(E);
  var At: Integer:= N;
  for var I: Integer:= 0 to N - 1 do
    if A[I] <> E[I] then
    begin
      At:= I;
      Break;
    end;
  var Got: string:= if At < Length(A) then A[At].TrimRight([#13]) else '<eof>';
  var Exp: string:= if At < Length(E) then E[At].TrimRight([#13]) else '<eof>';
  Result:= 'first diff at line ' + (At + 1).ToString + ': got [' + Got + '] expected [' + Exp + '] (bytes ' + Length(pActual).ToString + ' vs ' + Length(pExpected).ToString + ')';
end;

{ The demo section: stage, index, plan, oracle, plan data, verdicts, both positive controls. }
procedure RunDemo(pRec: TC4Rec; const pWork: string);  // dl:ok high-response@c3a1 -- REVIEWED 2026-12-21 CYCRUN23: one flat run of independent checks mirroring the runner's demo section; each Add is a recorded check, a split would only rename them
begin
  var Root: string:= TPath.Combine(pWork, 'circular-demo');
  TDirectory.CreateDirectory(Root);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('circular-demo')) do
  begin
    var Ext: string:= LowerCase(TPath.GetExtension(F));
    if (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dproj') or (Ext = '.inc') or (Ext = '.dfm') then
      TFile.Copy(F, TPath.Combine(Root, TPath.GetFileName(F)), True);
  end;
  var Db: string:= TPath.Combine(pWork, 'demo.sqlite');
  var IdxExit: Integer:= TDA.Run(['index', '--project', TPath.Combine(Root, 'CircularDemo.dproj'), '--db', Db], pWork).ExitCode;
  pRec.Add(ID_INDEXED, IdxExit = 0, 'exit=' + IdxExit.ToString);
  var DumpFile: string:= TPath.Combine(pWork, 'dump.txt');
  TDA.Env('DRAGLINT_TEST_DUMP_PLAN', DumpFile);
  var R: TDLRunResult;
  try
    R:= TDA.Run(['cycles', '--db', Db, '--edges', '--causes', '--plan', '--format', 'text', '--library-db', LibDb], pWork);
  finally
    TDA.Env('DRAGLINT_TEST_DUMP_PLAN', '');
  end;
  var Dump: TArray<string>:= nil;
  if TFile.Exists(DumpFile) then
    for var L: string in TFile.ReadAllLines(DumpFile) do
      if L <> '' then
        Dump:= Dump + [L];
  pRec.Add(ID_RAN, (R.ExitCode = 0) or (R.ExitCode = 1), 'exit=' + R.ExitCode.ToString);
  var Actual: string:= R.StdOut.Replace(Root, '@@ROOT@@').Replace(Db, '@@DB@@');
  var Expected: string:= TEncoding.ASCII.GetString(TFile.ReadAllBytes(TDLPaths.Repo('tests\fixtures\cyclefix\oracle\demo-plan.txt')));
  pRec.Add(ID_CRLF, (Expected.Length > 0) and not TRegEx.IsMatch(Expected, '[^'#13']'#10) and not TRegEx.IsMatch(Expected, '[^\x00-\x7F]'), '');
  pRec.Add(ID_BYTES, Actual = Expected, if Actual = Expected then Length(Expected).ToString + ' bytes' else FirstDiff(Actual, Expected));
  var Mid: Integer:= Length(Expected) div 2;
  var Flip: Char:= if Expected[Mid + 1] = 'x' then 'y' else 'x';
  var Broken: string:= Copy(Expected, 1, Mid) + Flip + Copy(Expected, Mid + 2, MaxInt);
  pRec.Add(ID_PC1, Actual <> Broken, '(byte ' + Mid.ToString + ')');
  var Facts: TObjectDictionary<Integer, TCycleFacts>:= ParseFacts(Actual);
  try
    pRec.Add(ID_DUMP, (Length(Dump) = DEMO_CYCLES) and (Facts.Count = DEMO_CYCLES), 'dump=' + Length(Dump).ToString + ' text=' + Facts.Count.ToString);
  finally
    Facts.Free;
  end;
  var Bad: string:= PlanData(Actual, Dump);
  pRec.Add(ID_ARRAYS, Bad = '', Bad);
  var Ids: TArray<string>:= [ID_C1, ID_C2, ID_C3];
  for var K: Integer:= 1 to DEMO_CYCLES do
  begin
    var L: string:= DumpFor(Dump, K);
    pRec.Add(Ids[K - 1], (DumpVal(L, 'verdict') = 'mechanical') and (DumpVal(L, 'refusals') = ''),
      '[' + DumpVal(L, 'verdict') + ' / ' + DumpVal(L, 'refusals') + ']');
  end;
  var L1: string:= DumpFor(Dump, 1);
  pRec.Add(ID_NONTRIVIAL, (StrToIntDef(DumpVal(L1, 'items'), 0) > 0) and (DumpVal(L1, 'newunits') <> '') and (DumpVal(L1, 'edits') <> ''), L1);
  var Hits: TArray<string>:= nil;
  for var L: string in Actual.Replace(#13#10, #10).Split([#10]) do
    if L.StartsWith('- `democonfig -> demologger`:') then
      Hits:= Hits + [L];
  pRec.Add(ID_PARTB, (Length(Hits) = 1) and Hits[0].EndsWith('-- mechanical: recipe: routine-call inversion'), string.Join(' | ', Hits));
  var Mut: TArray<string>:= Copy(Dump);
  var Detected: Boolean:= False;
  var Why: string:= 'no dump lines';
  if Length(Mut) > 0 then
  begin
    var M: TMatch:= TRegEx.Match(Mut[0], 'items=(\d+)');
    if M.Success then
    begin
      Mut[0]:= Mut[0].Replace(M.Value, 'items=' + (StrToInt(M.Groups[1].Value) + 1).ToString);
      Why:= PlanData(Actual, Mut);
      Detected:= (Mut[0] <> Dump[0]) and (Why <> '');
    end;
  end;
  pRec.Add(ID_PC2, Detected, Why);
end;

{ TDLT170agCyclePlanSplitIdentityTest }

procedure TDLT170agCyclePlanSplitIdentityTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FWork:= TDLWorkDir.New('t170ag-plansplit');
  var Oracle: string:= TDLPaths.Repo('tests\fixtures\cyclefix\oracle\demo-plan.txt');
  FRec.Add(ID_ORACLE, TFile.Exists(Oracle), Oracle);
  FSkip:= '';
  if not TFile.Exists(LibDb) then
    FSkip:= SKIP_NOLIB
  else if TFile.Exists(Oracle) then
    RunDemo(FRec, FWork);
end;

procedure TDLT170agCyclePlanSplitIdentityTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT170agCyclePlanSplitIdentityTest.TT170agCyclePlanSplitIdentityCheck(const pId: string);
begin
  if (FSkip <> '') and (pId <> ID_ORACLE) then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT170agCyclePlanSplitIdentityCheck', [ID_ORACLE, ID_INDEXED, ID_RAN, ID_CRLF, ID_BYTES, ID_PC1, ID_DUMP, ID_ARRAYS,
    ID_C1, ID_C2, ID_C3, ID_NONTRIVIAL, ID_PARTB, ID_PC2]);
  TDUnitX.RegisterTestFixture(TDLT170agCyclePlanSplitIdentityTest);

end.
