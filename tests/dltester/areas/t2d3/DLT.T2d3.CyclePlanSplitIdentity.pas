unit DLT.T2d3.CyclePlanSplitIdentity;

/// <summary>The plan data of `cycles --plan` equals the rendered playbook: the DRAGLINT_TEST_DUMP_PLAN lines (items,
/// decisions, new units, per-file edits, .dpr / .dproj edits, predicted groups) match what the same run printed under
/// Step 1-4, the rendered text is byte-identical to the oracle tests\fixtures\cyclefix\oracle\demo-plan.txt, and the demo's
/// cycles 1, 2 and 3 are mechanical.</summary>
/// <remarks>Twin of tests\autotest\run_cycle_plan_split_identity.ps1, all 14 checks of its demo section (the self-index section
/// is skipped by the runner too unless -SelfDb / -SelfOracle are given). The plan runs on a scratch COPY of the platform
/// library DB (R2 reads class ancestry from it), as the runner does; without the library the runner checks only that the oracle
/// exists, and the other ids record a SKIP pass. One test per check id. Category t2d3.</remarks>
interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cycle_plan_split_identity.ps1 twin.</summary>
  [TestFixture]
  [Category('t2d3')]
  TDLT2d3CyclePlanSplitIdentityTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Indexes the demo copy, runs the plan once and records every check of the runner.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CyclePlanSplitIdentityCheck(const pId: string);
  end;
implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Math,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Engine,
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
    if Sect = 'step1' then  // dl:ok string-if-chain@1bb6 -- REVIEWED 2026-12-18 TESTCONVAF: the runner's Get-TextFacts switch (step1..step4) kept as a flat if chain so twin and runner read side by side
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

function DumpFor(const pDump: TArray<string>; pCycle: Integer): string;
begin
  Result:= '';
  for var L: string in pDump do
    if StrToIntDef(DumpVal(L, 'cycle'), -1) = pCycle then
      Exit(L);
end;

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

/// <summary>The runner's Compare-Text: names the first differing line of a drift.</summary>
/// <param name="pActual">The plan text.</param>
/// <param name="pExpected">The oracle text.</param>
/// <returns>'' when byte-identical, else the first difference.</returns>
function FirstDiff(const pActual, pExpected: string): string;
begin
  if pActual = pExpected then
    Exit('');
  var A: TArray<string>:= pActual.Split([#10]);
  var E: TArray<string>:= pExpected.Split([#10]);
  var N: Integer:= Min(Length(A), Length(E));
  var At: Integer:= N;
  for var I: Integer:= 0 to N - 1 do
    if A[I] <> E[I] then
    begin
      At:= I;
      Break;
    end;
  var Got: string:= (if At < Length(A) then A[At].TrimRight([#13]) else '<eof>');
  var Exp: string:= (if At < Length(E) then E[At].TrimRight([#13]) else '<eof>');
  Result:= 'first diff at line ' + (At + 1).ToString + ': got [' + Got + '] expected [' + Exp + '] (bytes ' + Length(pActual).ToString + ' vs ' + Length(pExpected).ToString + ')';
end;

const
  LIB_SRC = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@8d70 -- REVIEWED 2026-12-18 TESTCONVAF: the runner's -LibraryDb default
  ORACLE = 'tests\fixtures\cyclefix\oracle\demo-plan.txt';

function Ids: TArray<string>;
begin
  Result:= ['demo oracle exists', 'demo indexed', 'demo cycles --plan ran', 'demo oracle is CRLF ASCII and non-empty', 'demo byte-identical to the oracle',
    'positive control: a one-byte oracle change is detected', 'demo: plan dump written, one line per cycle', 'demo: plan arrays equal the rendered playbook',
    'demo: cycle 1 is mechanical (base class allowed by F5)', 'demo: cycle 2 is mechanical (R2)', 'demo: cycle 3 is mechanical (R1)',
    'demo: cycle 1 plan is non-trivial (items, new units, edits)',
    'demo: Part B predicts democonfig -> demologger as routine-call inversion (as the re-run after Part A does)',
    'positive control: a one-count plan change is detected'];
end;

procedure TDLT2d3CyclePlanSplitIdentityTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  var OraclePath: string:= TDLPaths.Repo(ORACLE);
  FRec.Add(Ids[0], TFile.Exists(OraclePath), OraclePath);
  if not TFile.Exists(LIB_SRC) then
  begin
    for var I: Integer:= 1 to High(Ids) do
      FRec.Add(Ids[I], True, 'SKIP: no platform library DB at ' + LIB_SRC);
    Exit;
  end;
  var Work: string:= TDLWorkDir.New('t2d3-plansplit');
  try
    var Lib: string:= TPath.Combine(Work, 'library-copy.sqlite');
    TFile.Copy(LIB_SRC, Lib, True);
    var Root: string:= TPath.Combine(Work, 'circular-demo');
    TDirectory.CreateDirectory(Root);
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('circular-demo')) do  // dl:ok taint-path-traversal@ad8f -- REVIEWED 2026-12-18 TESTCONVAF: test-only read of a repo fixture; the path is TDLPaths.Repo (the DLTESTER_REPO checkout root), the shape of every twin of this area
    begin
      var Ext: string:= LowerCase(TPath.GetExtension(F));
      if (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dproj') or (Ext = '.inc') or (Ext = '.dfm') then
        TFile.Copy(F, TPath.Combine(Root, TPath.GetFileName(F)), True);
    end;
    var Db: string:= TPath.Combine(Work, 'demo.sqlite');
    var IdxExit: Integer:= TDA.Run(['index', '--project', TPath.Combine(Root, 'CircularDemo.dproj'), '--db', Db], Work).ExitCode;
    FRec.Add(Ids[1], IdxExit = 0, 'exit=' + IdxExit.ToString);
    var DumpFile: string:= TPath.Combine(Work, 'dump.txt');
    TDA.Env('DRAGLINT_TEST_DUMP_PLAN', DumpFile);
    var Run: TDLRunResult;
    try
      Run:= TDA.Run(['cycles', '--db', Db, '--edges', '--causes', '--plan', '--format', 'text', '--library-db', Lib], Work);
    finally
      TDA.Env('DRAGLINT_TEST_DUMP_PLAN', '');
    end;
    var Dump: TArray<string>:= nil;
    if TFile.Exists(DumpFile) then
      for var L: string in TFile.ReadAllLines(DumpFile) do
        if L <> '' then
          Dump:= Dump + [L];
    FRec.Add(Ids[2], (Run.ExitCode = 0) or (Run.ExitCode = 1), 'exit=' + Run.ExitCode.ToString);
    var Actual: string:= Run.StdOut.Replace(Root, '@@ROOT@@').Replace(Db, '@@DB@@');
    var Expected: string:= TEncoding.ASCII.GetString(TFile.ReadAllBytes(OraclePath));  // dl:ok taint-path-traversal@d806 -- REVIEWED 2026-12-18 TESTCONVAF: test-only read of a repo fixture; the path is TDLPaths.Repo (the DLTESTER_REPO checkout root), the shape of every twin of this area
    FRec.Add(Ids[3], (Expected <> '') and not TRegEx.IsMatch(Expected, '[^'#13']'#10) and not TRegEx.IsMatch(Expected, '[^\x00-\x7F]'));
    var Diff: string:= FirstDiff(Actual, Expected);
    FRec.Add(Ids[4], Diff = '', if Diff = '' then '(' + Length(Expected).ToString + ' bytes)' else Diff);
    var Mid: Integer:= Length(Expected) div 2;
    var Flip: string:= (if Expected.Chars[Mid] = 'x' then 'y' else 'x');
    var Broken: string:= Expected.Substring(0, Mid) + Flip + Expected.Substring(Mid + 1);
    FRec.Add(Ids[5], Actual <> Broken, '(byte ' + Mid.ToString + ')');

    var Facts: TObjectDictionary<Integer, TCycleFacts>:= ParseFacts(Actual);
    try
      FRec.Add(Ids[6], (Length(Dump) = 3) and (Facts.Count = 3), 'dump=' + Length(Dump).ToString + ' text=' + Facts.Count.ToString);  // dl:ok magic-literal@0b15 -- REVIEWED 2026-12-18 TESTCONVAF: expected value (count) the runner check pins
    finally
      Facts.Free;
    end;
    var Bad: string:= PlanData(Actual, Dump);
    FRec.Add(Ids[7], Bad = '', Bad);
    var Names: TArray<string>:= ['', 'mechanical', 'mechanical', 'mechanical'];
    for var C: Integer:= 1 to 3 do  // dl:ok magic-literal@41ef -- REVIEWED 2026-12-18 TESTCONVAF: ordinal of the planted cycles the runner checks
    begin
      var L: string:= DumpFor(Dump, C);
      FRec.Add(Ids[7 + C], (DumpVal(L, 'verdict') = Names[C]) and (DumpVal(L, 'refusals') = ''), '[' + DumpVal(L, 'verdict') + ' / ' + DumpVal(L, 'refusals') + ']');
    end;
    var L1: string:= DumpFor(Dump, 1);
    FRec.Add(Ids[11], (StrToIntDef(DumpVal(L1, 'items'), 0) > 0) and (DumpVal(L1, 'newunits') <> '') and (DumpVal(L1, 'edits') <> ''), L1);
    var Hits: TArray<string>:= nil;
    for var L: string in Actual.Replace(#13#10, #10).Split([#10]) do
      if L.StartsWith('- `democonfig -> demologger`:') then
        Hits:= Hits + [L];
    FRec.Add(Ids[12], (Length(Hits) = 1) and Hits[0].EndsWith('-- mechanical: recipe: routine-call inversion'), string.Join(' | ', Hits));

    var Mut: TArray<string>:= Copy(Dump);
    var Changed: Boolean:= False;
    if Length(Mut) > 0 then
    begin
      var M: TMatch:= TRegEx.Match(Mut[0], 'items=(\d+)');
      if M.Success then
      begin
        Mut[0]:= Mut[0].Replace(M.Value, 'items=' + (StrToInt(M.Groups[1].Value) + 1).ToString);
        Changed:= Mut[0] <> Dump[0];
      end;
    end;
    var Bad2: string:= PlanData(Actual, Mut);
    FRec.Add(Ids[13], Changed and (Bad2 <> ''), Bad2);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT2d3CyclePlanSplitIdentityTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2d3CyclePlanSplitIdentityTest.T1CyclePlanSplitIdentityCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CyclePlanSplitIdentityCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT2d3CyclePlanSplitIdentityTest);

end.