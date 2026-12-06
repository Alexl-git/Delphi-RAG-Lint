unit DLT.T4cs1.FollowCyclePlanSelftest;

/// <summary>Twin of run_follow_cycle_plan_selftest.ps1 (E18 Task 2): tools\follow-cycle-plan.ps1 applied to the `cycles --plan` playbook of a COPY of circular-demo must produce exactly the `cycles` output the playbook predicted, group order included; -Root applies the same plan to a second copy (the first stays byte-unchanged) and is refused (exit 2) when the plan paths share no common directory; Cycle 2 is refused (no mechanical steps), Cycle 3 is cut by R1 on its own -Root copy; one new unit under -Root (with and without an edit) works; every REFUSE of a hand-written mini plan exits 2.</summary>
/// <remarks>28 runner checks -> 28 tests, 1:1 (ids = the runner's Check names; the swapped-group control is recorded red when fewer than three predicted lines exist, where the runner skips it). The follower runs in pwsh children (stdout+stderr merged, as 2&gt;&amp;1); the engine calls are spawned lane-engine calls with --library-db none, no compiler. Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_follow_cycle_plan_selftest.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs1')]
  TDLT4cs1FollowCyclePlanSelftestTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FollowPlanCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4cs1.Common;

const
  ID_INDEX = 'index the copy';
  ID_ROOT_EXIT = '-Root run on a second copy exits 0';
  ID_ROOT_FILES = '-Root: copy2 got the 3 new files';
  ID_ROOT_CHANGED = '-Root: copy2 changed';
  ID_ROOT_ORIG = '-Root: the original copy is byte-unchanged';
  ID_ROOT_ODD = '-Root with no common directory: exit 2 with REFUSE';
  ID_C1_EXIT = 'Cycle 1 follows: exit 0';
  ID_C1_CREATED = 'Cycle 1 created 3 new files';
  ID_CTL_OWN = 'POSITIVE CONTROL: without -Root the plan changed its own tree (copy)';
  ID_CTL_OTHER = 'POSITIVE CONTROL: without -Root the plan did not touch copy3';
  ID_C2_EXIT = 'Cycle 2 is refused (exit 2)';
  ID_C2_MSG = 'Cycle 2 says no mechanical steps';
  ID_C3_EXIT = 'Cycle 3 follows mechanically (R1): exit 0';
  ID_C3_NOREFUSE = 'Cycle 3 is not refused';
  ID_C3_CHANGED = 'Cycle 3 changed its copy';
  ID_PRED = 'Cycle 1 has a predicted block';
  ID_SAME = 'predicted block == actual cycles output, group order included';
  ID_SWAP = 'POSITIVE CONTROL: swapped group lines no longer compare equal';
  ID_ONE_EXIT = '-Root with exactly one new unit and one edit: exit 0';
  ID_ONE_FILE = '-Root one new unit: file created under the new root';
  ID_ONE_ORIG = '-Root one new unit: original root untouched';
  ID_ONE_NOEDIT = '-Root with exactly one new unit and no edits: exit 0';
  ID_R_NOTE = 'REFUSE exits 2: cycle not in plan';
  REFUSE_PREFIX = 'REFUSE exits 2: ';
  CASE_UNPARSEABLE = 'unparseable edit step beside a valid one';
  CASE_BEYOND = 'anchor line beyond EOF';
  CASE_MISMATCH = 'current-text mismatch';
  CASE_EXISTS = 'new unit already exists';
  CASE_NOSTEPS = 'no mechanical steps';
  REFUSE_EXIT = 2;
  MIN_PRED = 3;
  CYCLE_R1 = 3;
  SWAP_A = 1;
  SWAP_B = 2;
  NEW_FILES = 3;
  CYCLE_NOT_IN_PLAN = 7;
  PRED_RX = '(?s)## Cycle 1:.*?It must print exactly:\s*\r?\n```text\r?\n(.*?)\r?\n```';

type
  /// <summary>One follower run: exit code and merged output.</summary>
  TFollowRun = record
    Code: Integer;
    Text: string;
  end;

/// <summary>Copy-Demo: the circular-demo sources into pTo.</summary>
procedure CopyDemo(const pTo: string);
begin
  TDirectory.CreateDirectory(pTo);
  for var Pat: string in ['*.pas', '*.dpr', '*.dproj'] do
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('circular-demo'), Pat) do
      TFile.Copy(F, pTo + '\' + ExtractFileName(F), True);
end;

/// <summary>Get-Hashes as one comparable string: file name and SHA-256 of every file, sorted by name.</summary>
function Hashes(const pDir: string): string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(pDir);
  TArray.Sort<string>(Files);
  Result:= '';
  for var F: string in Files do
    Result:= Result + ExtractFileName(F).ToLower + '=' + THashSHA2.GetHashStringFromFile(F) + ';';
end;

/// <summary>Keep: trimmed non-empty lines without the informational ones.</summary>
function Keep(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pText.Split([#10]) do
  begin
    var T: string:= TrimRight(L);
    if (T <> '') and not TT4cs1.Rx(T, '^\(loaded|^drag-lint: note:|^\s+resolver:') then
      Result:= Result + [T];
  end;
end;

/// <summary>Joins lines with LF.</summary>
function JoinLf(const pLines: TArray<string>): string;
begin
  Result:= string.Join(#10, pLines);
end;

/// <summary>Follow: tools\follow-cycle-plan.ps1 in a pwsh child, stdout and stderr merged.</summary>
function Follow(pFx: TC4Fx; const pPlan: string; pCycle: Integer; const pRoot: string): TFollowRun;
begin
  var A: TArray<string>:= ['-File', TDLPaths.Repo('tools\follow-cycle-plan.ps1'), '-PlanFile', pPlan, '-Cycle', IntToStr(pCycle)];
  if pRoot <> '' then
    A:= A + ['-Root', pRoot];
  var R: TDLProcResult:= TT4cs1.Pwsh(pFx, A);
  Result.Code:= R.ExitCode;
  Result.Text:= R.Both;
end;

/// <summary>New-MiniPlan: a hand-written plan with a Step 3 and a Step 4 block.</summary>
function MiniPlan(pFx: TC4Fx; const pStep3, pStep4: TArray<string>): string;
begin
  var L: TArray<string>:= ['## Cycle 1: a <-> b', '', '### Step 3'];
  L:= L + pStep3 + ['### Step 4'] + pStep4 + ['### Checklist'];
  Result:= pFx.P('mini-' + TGUID.NewGuid.ToString.Replace('{', '').Replace('}', '') + '.txt');
  TFile.WriteAllText(Result, string.Join(#13#10, L) + #13#10, TEncoding.ASCII);
end;

/// <summary>Unit3: the "new unit" block of a plan.</summary>
function Unit3(const pDir, pName: string): TArray<string>;
begin
  Result:= ['#### `' + pName + '` -> `' + pDir + '\' + pName + '.pas`', '```', 'unit ' + pName + ';', '```'];
end;

/// <summary>Head4: the heading of the edits of Existing.pas.</summary>
function Head4(const pDir: string): TArray<string>;
begin
  Result:= ['#### `Existing.pas`  (`' + pDir + '\Existing.pas`)'];
end;

procedure TDLT4cs1FollowCyclePlanSelftestTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1followplan');
  try
    var S: string:= Fx.P('copy');
    CopyDemo(S);
    var Dproj: string:= S + '\CircularDemo.dproj';
    var Db: string:= S + '\demo.sqlite';
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dproj, '--db', Db]);
    FRec.Add(ID_INDEX, Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    var Plan: string:= Fx.P('plan.txt');
    TFile.WriteAllText(Plan, TT3.Go(Fx, ['cycles', '--db', Db, '--plan', '--library-db', 'none']).StdOut, TEncoding.ASCII);

    // -Root: the same plan, applied for real to a second copy; the first copy must not change
    var S2: string:= Fx.P('copy2');
    CopyDemo(S2);
    var H1: string:= Hashes(S);
    var H2: string:= Hashes(S2);
    var Ro: TFollowRun:= Follow(Fx, Plan, 1, S2);
    FRec.Add(ID_ROOT_EXIT, Ro.Code = 0, Ro.Text);
    var Got: Integer:= 0;
    for var N: string in ['DemoSession.Untangle.pas', 'DemoLogger.Untangle.pas', 'DemoAudit.Untangle.pas'] do
      if TFile.Exists(S2 + '\' + N) then
        Inc(Got);
    FRec.Add(ID_ROOT_FILES, Got = NEW_FILES);
    FRec.Add(ID_ROOT_CHANGED, Hashes(S2) <> H2);
    FRec.Add(ID_ROOT_ORIG, Hashes(S) = H1);
    // POSITIVE CONTROL (checked after the Cycle 1 follow below): without -Root the plan edits `copy`, not copy3
    var S3: string:= Fx.P('copy3');
    CopyDemo(S3);
    var H3: string:= Hashes(S3);
    // -Root with paths sharing no common directory is refused
    var PlanText: string:= TFile.ReadAllText(Plan);
    var M: TMatch:= TRegEx.Match(PlanText, '(?m)^(#### `DemoAudit\.Untangle` -> `)[^`]*(DemoAudit\.Untangle\.pas`)');
    var Odd: string:= PlanText;
    if M.Success then
      Odd:= PlanText.Substring(0, M.Groups[1].Index + M.Groups[1].Length) + 'D:\elsewhere\' + PlanText.Substring(M.Groups[2].Index);  // dl:ok hardcoded-absolute-path@5245 -- REVIEWED 2026-12-06 DTEST4C: fixture text of the runner check (a plan whose paths share no common directory with -Root); no filesystem call reaches it
    var OddPlan: string:= Fx.P('plan-odd.txt');
    TFile.WriteAllText(OddPlan, Odd, TEncoding.ASCII);
    var Ro2: TFollowRun:= Follow(Fx, OddPlan, 1, S3);
    FRec.Add(ID_ROOT_ODD, (Ro2.Code = REFUSE_EXIT) and TRegEx.IsMatch(Ro2.Text, 'REFUSE: -Root given but', [roIgnoreCase]), Ro2.Text);
    var C1: TFollowRun:= Follow(Fx, Plan, 1, '');
    FRec.Add(ID_C1_EXIT, C1.Code = 0, C1.Text);
    FRec.Add(ID_C1_CREATED, TRegEx.Matches(C1.Text, '(?m)^created ', [roIgnoreCase]).Count = NEW_FILES, C1.Text);
    FRec.Add(ID_CTL_OWN, Hashes(S) <> H1);
    FRec.Add(ID_CTL_OTHER, Hashes(S3) = H3);

    // Cycle 2 stays REFUSED; Cycle 3 is cut by R1 on its own copy
    var C2: TFollowRun:= Follow(Fx, Plan, 2, '');
    FRec.Add(ID_C2_EXIT, C2.Code = REFUSE_EXIT, C2.Text);
    FRec.Add(ID_C2_MSG, TT4cs1.Rx(C2.Text, 'REFUSE: plan has no mechanical steps'), C2.Text);
    var S4: string:= Fx.P('copy4');
    CopyDemo(S4);
    var H4: string:= Hashes(S4);
    var C3: TFollowRun:= Follow(Fx, Plan, CYCLE_R1, S4);
    FRec.Add(ID_C3_EXIT, C3.Code = 0, C3.Text);
    FRec.Add(ID_C3_NOREFUSE, not TT4cs1.Rx(C3.Text, 'REFUSE'), C3.Text);
    FRec.Add(ID_C3_CHANGED, Hashes(S4) <> H4);

    TT3.Go(Fx, ['index', '--project', Dproj, '--db', Db]);
    var Actual: TArray<string>:= Keep(TT3.Go(Fx, ['cycles', '--db', Db]).StdOut);
    var Pm: TMatch:= TRegEx.Match(PlanText, PRED_RX);
    FRec.Add(ID_PRED, Pm.Success);
    var Pred: TArray<string>:= (if Pm.Success then Keep(Pm.Groups[1].Value) else nil);
    var Same: Boolean:= (Length(Pred) > 0) and (JoinLf(Pred) = JoinLf(Actual));
    FRec.Add(ID_SAME, Same, 'predicted: ' + JoinLf(Pred) + ' / actual: ' + JoinLf(Actual));
    var Swapped: Boolean:= False;
    if Length(Pred) >= MIN_PRED then
    begin
      var Sw: TArray<string>:= Copy(Pred);
      var T: string:= Sw[SWAP_A];
      Sw[SWAP_A]:= Sw[SWAP_B];
      Sw[SWAP_B]:= T;
      Swapped:= JoinLf(Sw) <> JoinLf(Actual);
    end;
    FRec.Add(ID_SWAP, Swapped);

    // fix round 2: single new unit under -Root, and every REFUSE exits 2
    var FX1: string:= Fx.P('fx');
    var FXR: string:= Fx.P('fxroot');
    for var D: string in [FX1, FXR] do
    begin
      TDirectory.CreateDirectory(D);
      TFile.WriteAllText(D + '\Existing.pas', 'unit Existing;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
    end;
    var OkEdit: TArray<string>:= ['E1. After line 1 (`unit Existing;`), insert:', '```', '// added', '```'];
    var P1: string:= MiniPlan(Fx, Unit3(FX1, 'OnlyNew'), Head4(FX1) + OkEdit);
    var R: TFollowRun:= Follow(Fx, P1, 1, FXR);
    FRec.Add(ID_ONE_EXIT, R.Code = 0, R.Text);
    FRec.Add(ID_ONE_FILE, TFile.Exists(FXR + '\OnlyNew.pas'));
    FRec.Add(ID_ONE_ORIG, not TFile.Exists(FX1 + '\OnlyNew.pas'));
    var P1b: string:= MiniPlan(Fx, Unit3(FX1, 'OnlyNew2'), nil);
    R:= Follow(Fx, P1b, 1, FXR);
    FRec.Add(ID_ONE_NOEDIT, R.Code = 0, R.Text);

    var Cases: TArray<string>:= [CASE_UNPARSEABLE, CASE_BEYOND, CASE_MISMATCH, CASE_EXISTS, CASE_NOSTEPS];
    var Plans: TArray<string>:= [
      MiniPlan(Fx, nil, Head4(FX1) + OkEdit + ['E2. Frobnicate line 3.']),
      MiniPlan(Fx, nil, Head4(FX1) + ['E1. After line 99 (`x`), insert:', '```', '// y', '```']),
      MiniPlan(Fx, nil, Head4(FX1) + ['E1. Replace line 1. Current text:', '```', 'not the text', '```', 'New text:', '```', 'unit Z;', '```']),
      MiniPlan(Fx, Unit3(FX1, 'Existing'), nil),
      MiniPlan(Fx, nil, nil)];
    for var I: Integer:= 0 to High(Cases) do
    begin
      R:= Follow(Fx, Plans[I], 1, '');
      FRec.Add(REFUSE_PREFIX + Cases[I], (R.Code = REFUSE_EXIT) and TT4cs1.Rx(R.Text, 'REFUSE'), 'exit=' + IntToStr(R.Code) + ' ' + R.Text);
    end;
    Follow(Fx, P1, 1, '');
    R:= Follow(Fx, P1, CYCLE_NOT_IN_PLAN, '');
    FRec.Add(ID_R_NOTE, (R.Code = REFUSE_EXIT) and TT4cs1.Rx(R.Text, 'REFUSE: cycle 7'), R.Text);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs1FollowCyclePlanSelftestTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs1FollowCyclePlanSelftestTest.T1FollowPlanCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FollowPlanCheck', [ID_INDEX, ID_ROOT_EXIT, ID_ROOT_FILES, ID_ROOT_CHANGED, ID_ROOT_ORIG, ID_ROOT_ODD, ID_C1_EXIT,
    ID_C1_CREATED, ID_CTL_OWN, ID_CTL_OTHER, ID_C2_EXIT, ID_C2_MSG, ID_C3_EXIT, ID_C3_NOREFUSE, ID_C3_CHANGED, ID_PRED, ID_SAME, ID_SWAP,
    ID_ONE_EXIT, ID_ONE_FILE, ID_ONE_ORIG, ID_ONE_NOEDIT,
    REFUSE_PREFIX + CASE_UNPARSEABLE, REFUSE_PREFIX + CASE_BEYOND, REFUSE_PREFIX + CASE_MISMATCH, REFUSE_PREFIX + CASE_EXISTS,
    REFUSE_PREFIX + CASE_NOSTEPS, ID_R_NOTE]);
  TDUnitX.RegisterTestFixture(TDLT4cs1FollowCyclePlanSelftestTest);

end.
