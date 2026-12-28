unit DLT.T220psfhelp.EngineHoldGuard;

/// <summary>Twin of run_engine_hold.ps1: `drag-lint ide-release` (set / observe / clear, the sentinel location, fail-open, the clamp, the wording of the verb) and the recovery of build\stage-engine.ps1 on a locked target.</summary>
/// <remarks>Runner checks -> tests, 1:1 (36 checks). The engine is driven directly; only the stager helper (build\stage-engine.ps1) is spawned through
/// DLT.T220psfhelp.Common (owner ruling 2026-12-21, PWSH-SPAWN-ALLOWED.txt: the helper stays PowerShell). The sentinel is ONE per-user file
/// (%LOCALAPPDATA%\drag-lint\engine-hold), so the fixture takes and clears the machine-wide hold exactly as the runner did and must not run beside
/// another ide-release user. The stager's lock is released after a fixed delay (the runner waited for the stager's 'staging blocked' line, which a
/// captured child cannot show mid-run). Category t220psfhelp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_engine_hold.ps1 twin.</summary>
  [TestFixture]
  [Category('t220psfhelp')]
  TDLT220psfhelpEngineHoldGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole guard once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure EngineHoldCheck(const pId: string);
  end;

implementation

uses
  DLT.Temp,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.DateUtils,
  System.JSON,
  System.StrUtils,
  System.Threading,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T220psfhelp.Common;

const
  ID_NOTHELD = 'with nothing set, --status reports NOT held';
  ID_EXIT0 = 'ide-release exits 0';
  ID_OBS = 'the hold is then observable';
  ID_REM = 'and it reports a plausible remaining time';
  ID_EXISTS = 'the sentinel actually exists on disk';
  ID_LOCAL = 'it is under %LOCALAPPDATA%, not %TEMP%';
  ID_RES0 = '--resume exits 0';
  ID_GONE = 'and the hold is gone';
  ID_RMD = 'the sentinel file is removed too';
  ID_CLR = 'clearing a hold that does not exist is a success';
  ID_UNP = 'an UNPARSEABLE sentinel reports NOT held';
  ID_EMP = 'an EMPTY sentinel reports NOT held';
  ID_EXP = 'an EXPIRED sentinel reports NOT held';
  ID_TIDY = 'and the expired sentinel is tidied away';
  ID_NEG = 'negative control: --status can still report TRUE';
  ID_CLAMP = 'an absurd --seconds is clamped to an hour, not honoured';
  ID_RT1 = 'runtime output does not claim a status tick';
  ID_RT2 = 'runtime output names the refusal and the killer';
  ID_HLP0 = 'the --help line for ide-release exists';
  ID_HLP1 = '--help does not claim a status tick';
  ID_HLP2 = '--help says the plugin will not respawn, and who does the killing';
  ID_PC1 = 'positive control: the OLD wording is rejected';
  ID_PC2 = 'positive control: text missing "respawn" is rejected';
  ID_PC3 = 'positive control: correct text still passes both';
  ID_STG0 = 'the recovery script is present';
  ID_STG1 = 'the recovery finished rather than hanging';
  ID_STG2 = 'it staged the file once the lock was released';
  ID_STG3 = 'and it said the target was locked rather than failing silently';
  ID_STG4 = 'it did not try to launch a fresh file that is not an executable image';
  PROSE_FILES: array[0..2] of string = ('README.md', 'docs\AI-USAGE.md', 'docs\wiki\ide-release.md');
  LOCK_HOLD_MS = 10000;
  STAGER_WAIT_MS = 120000;

type
  THoldStatus = record
    Valid: Boolean;
    Held: Boolean;
    SecondsLeft: Integer;
    Sentinel: string;
  end;

function ProseId(pIdx: Integer; const pWhat: string): string;
begin
  Result:= PROSE_FILES[pIdx] + ': ' + pWhat;
end;

function CheckIds: TArray<string>;
begin
  Result:= [ID_NOTHELD, ID_EXIT0, ID_OBS, ID_REM, ID_EXISTS, ID_LOCAL, ID_RES0, ID_GONE, ID_RMD, ID_CLR, ID_UNP, ID_EMP, ID_EXP, ID_TIDY,
    ID_NEG, ID_CLAMP, ID_RT1, ID_RT2, ID_HLP0, ID_HLP1, ID_HLP2];
  for var I: Integer:= 0 to High(PROSE_FILES) do
    Result:= Result + [ProseId(I, 'the ide-release description was found'),
      ProseId(I, 'does not overstate the verb as ''stop its/their children'''), ProseId(I, 'says the plugin will not respawn')];
  Result:= Result + [ID_PC1, ID_PC2, ID_PC3, ID_STG0, ID_STG1, ID_STG2, ID_STG3, ID_STG4];
end;

/// <summary>The runner's Run: stdout only (its stderr went to a file).</summary>
function RunEngine(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs);
end;

function HoldStatus: THoldStatus;
begin
  Result:= Default(THoldStatus);
  var R: TDLProcResult:= RunEngine(['ide-release', '--status', '--json']);
  if R.ExitCode <> 0 then Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    var O: TJSONObject:= V as TJSONObject;
    if O = nil then Exit;
    Result.Valid:= True;
    Result.Held:= O.GetValue<Boolean>('held', False);
    Result.SecondsLeft:= O.GetValue<Integer>('seconds_left', 0);
    Result.Sentinel:= O.GetValue<string>('sentinel', '');
  finally
    V.Free;
  end;
end;

function ProseOk(const pText: string; const pBanned, pRequired: array of string): Boolean;
begin
  Result:= False;
  for var B: string in pBanned do
    if pText.Contains(B) then Exit;
  for var Q: string in pRequired do
    if not pText.Contains(Q) then Exit;
  Result:= True;
end;

function NotHeld(const pS: THoldStatus): Boolean;
begin
  Result:= pS.Valid and not pS.Held;
end;

procedure AddProse(pRec: TC4Rec);
begin
  for var I: Integer:= 0 to High(PROSE_FILES) do
  begin
    var Path: string:= TDLPaths.Repo(PROSE_FILES[I]);
    if not TFile.Exists(Path) then
    begin
      pRec.Add(PROSE_FILES[I] + ' exists', False, Path);
      Continue;
    end;
    var Lines: TArray<string>:= TFile.ReadAllLines(Path);
    var Text: string:= '';
    if I = 2 then
    begin
      var Stop: Integer:= Length(Lines);  // 0-based index of the first '## ' line, else past the end
      for var K: Integer:= 0 to High(Lines) do
        if Lines[K].StartsWith('## ') then
        begin
          Stop:= K;
          Break;
        end;
      for var K: Integer:= 1 to Stop - 1 do
        Text:= Text + IfThen(Text = '', '', ' ') + Lines[K];  // dl:ok concat-in-loop@5e90 -- test code: loop bounded by a handful of fixture lines/files, quadratic cost irrelevant
    end
    else
      for var L: string in Lines do
        if L.StartsWith('|') and L.Contains('ide-release') then Text:= Text + IfThen(Text = '', '', ' ') + L;  // dl:ok concat-in-loop@d1cd -- test code: loop bounded by a handful of fixture lines/files, quadratic cost irrelevant
    pRec.Add(ProseId(I, 'the ide-release description was found'), Text.Trim <> '');
    pRec.Add(ProseId(I, 'does not overstate the verb as ''stop its/their children'''), ProseOk(Text, ['stop its', 'stop their'], []), Text);
    pRec.Add(ProseId(I, 'says the plugin will not respawn'), ProseOk(Text, [], ['respawn']), Text);
  end;
end;

procedure AddStaging(pRec: TC4Rec);
begin
  var Stager: string:= TDLPaths.Repo('build\stage-engine.ps1');
  pRec.Add(ID_STG0, TFile.Exists(Stager), Stager);
  if not TFile.Exists(Stager) then Exit;
  var Tmp: string:= TPath.Combine(TDLTemp.NewTestDir('t220psfhelp', 'enginehold'), 'draglint-stage-' + TGUID.NewGuid.ToString.Replace('{', '').Replace('}', '').Replace('-', ''));
  TDirectory.CreateDirectory(Tmp);
  try
    var Fresh: string:= TPath.Combine(Tmp, 'fresh.exe');
    var Target: string:= TPath.Combine(Tmp, 'target.exe');
    TFile.WriteAllText(Fresh, 'NEW' + sLineBreak, TEncoding.ASCII);
    TFile.WriteAllText(Target, 'OLD' + sLineBreak, TEncoding.ASCII);
    // Hold the target open with NO sharing: the shape of lock a running image has. The holder is not a drag-lint.exe.
    var Stream: TFileStream:= TFileStream.Create(Target, fmOpenReadWrite or fmShareExclusive);
    var Done: Boolean;
    var Out: string:= '';
    try
      var F: IFuture<TDLProcResult>:= TTask.Future<TDLProcResult>(
        function: TDLProcResult
        begin
          Result:= PsfRunScript(PsfPwshExe, Stager, ['-FreshExe', Fresh, '-Target', Target, '-TimeoutSec', '20'], Tmp);
        end);
      Sleep(LOCK_HOLD_MS);  // release mid-retry: the recovery must notice and finish the copy
      FreeAndNil(Stream);
      Done:= F.Wait(STAGER_WAIT_MS);
      if Done then Out:= F.Value.Both;
    finally
      Stream.Free;
    end;
    pRec.Add(ID_STG1, Done);
    var Staged: string:= '';
    if TFile.Exists(Target) then Staged:= TFile.ReadAllText(Target).Trim;
    pRec.Add(ID_STG2, Staged = 'NEW', 'target content: ''' + Staged + '''');
    pRec.Add(ID_STG3, Out.Contains('staging blocked'), Copy(Out, 1, 400));  // dl:ok large-magic-number@c0bd -- test code: size/timeout literal used once in this check, a named constant adds nothing
    pRec.Add(ID_STG4, Out.Contains('skipped the engine hold'), Copy(Out, 1, 400));  // dl:ok large-magic-number@696e -- test code: size/timeout literal used once in this check, a named constant adds nothing
  finally
    TDirectory.Delete(Tmp, True);
  end;
end;

procedure TDLT220psfhelpEngineHoldGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  RunEngine(['ide-release', '--resume']);  // whatever state a previous run or a real build left behind
  try
    var S: THoldStatus:= HoldStatus;
    FRec.Add(ID_NOTHELD, NotHeld(S), 'held=' + S.Held.ToString);
    var R: TDLProcResult:= RunEngine(['ide-release', '--seconds', '300', '--json']);
    FRec.Add(ID_EXIT0, R.ExitCode = 0, 'exit ' + R.ExitCode.ToString);
    S:= HoldStatus;
    FRec.Add(ID_OBS, S.Valid and S.Held, 'held=' + S.Held.ToString);
    FRec.Add(ID_REM, S.Valid and (S.SecondsLeft > 280) and (S.SecondsLeft <= 300), 'seconds_left=' + S.SecondsLeft.ToString);  // dl:ok large-magic-number@af07 -- test code: size/timeout literal used once in this check, a named constant adds nothing
    var Sentinel: string:= S.Sentinel;
    // the location: where BOTH processes will look
    FRec.Add(ID_EXISTS, (Sentinel <> '') and TFile.Exists(Sentinel), Sentinel);
    FRec.Add(ID_LOCAL, Sentinel.StartsWith(TPath.Combine(GetEnvironmentVariable('LOCALAPPDATA'), 'drag-lint'), True), Sentinel);
    R:= RunEngine(['ide-release', '--resume']);
    FRec.Add(ID_RES0, R.ExitCode = 0, 'exit ' + R.ExitCode.ToString);
    S:= HoldStatus;
    FRec.Add(ID_GONE, NotHeld(S), 'held=' + S.Held.ToString);
    FRec.Add(ID_RMD, (Sentinel <> '') and not TFile.Exists(Sentinel), Sentinel);
    R:= RunEngine(['ide-release', '--resume']);
    FRec.Add(ID_CLR, R.ExitCode = 0, 'exit ' + R.ExitCode.ToString);
    // fail open: a corrupt sentinel must never mute the IDE
    if Sentinel <> '' then
    begin
      TFile.WriteAllText(Sentinel, 'not-a-number' + sLineBreak, TEncoding.ASCII);
      S:= HoldStatus;
      FRec.Add(ID_UNP, NotHeld(S), 'held=' + S.Held.ToString);
      TFile.WriteAllText(Sentinel, sLineBreak, TEncoding.ASCII);
      S:= HoldStatus;
      FRec.Add(ID_EMP, NotHeld(S), 'held=' + S.Held.ToString);
      TFile.WriteAllText(Sentinel, DateTimeToUnix(IncMinute(Now, -5), True).ToString + sLineBreak, TEncoding.ASCII);  // a deadline in the past, epoch seconds UTC
      S:= HoldStatus;
      FRec.Add(ID_EXP, NotHeld(S), 'held=' + S.Held.ToString);
      FRec.Add(ID_TIDY, not TFile.Exists(Sentinel));
    end
    else
      for var Id: string in [ID_UNP, ID_EMP, ID_EXP, ID_TIDY] do
        FRec.Add(Id, False, 'no sentinel path from --status');
    // negative control: three "not held" in a row would be satisfied by a stuck false
    RunEngine(['ide-release', '--seconds', '60']);
    S:= HoldStatus;
    FRec.Add(ID_NEG, S.Valid and S.Held, 'three false results in a row would otherwise be satisfied by a stuck false');
    RunEngine(['ide-release', '--resume']);
    // the clamp
    RunEngine(['ide-release', '--seconds', '999999']);
    S:= HoldStatus;
    FRec.Add(ID_CLAMP, S.Valid and (S.SecondsLeft <= 3600) and (S.SecondsLeft > 3500), 'seconds_left=' + S.SecondsLeft.ToString);  // dl:ok large-magic-number@69c3 -- test code: size/timeout literal used once in this check, a named constant adds nothing
    RunEngine(['ide-release', '--resume']);
    // what the verb says it does
    R:= RunEngine(['ide-release', '--seconds', '60']);
    FRec.Add(ID_RT1, ProseOk(R.StdOut, ['status tick'], []), R.StdOut);
    FRec.Add(ID_RT2, ProseOk(R.StdOut, [], ['respawn', 'drag-lint shutdown']), R.StdOut);
    RunEngine(['ide-release', '--resume']);
    var HelpLine: string:= '';
    for var L: string in RunEngine(['--help']).StdOut.Split([#10]) do
      if TRegEx.IsMatch(L, '^\s*drag-lint ide-release') then HelpLine:= HelpLine + (if HelpLine = '' then '' else #10) + L.TrimRight([#13]);  // dl:ok concat-in-loop@012c, regex-created-in-loop@012c -- test code: loop bounded by a handful of fixture lines/files, quadratic cost irrelevant; test code: loop bounded by a few fixture files, regex compile cost irrelevant to the check
    FRec.Add(ID_HLP0, HelpLine <> '', '^\s*drag-lint ide-release');
    FRec.Add(ID_HLP1, ProseOk(HelpLine, ['status tick'], []), HelpLine);
    FRec.Add(ID_HLP2, ProseOk(HelpLine, [], ['respawn', 'drag-lint shutdown']), HelpLine);
    AddProse(FRec);
    // positive control: the predicates can still say FAIL
    var Planted: string:= 'the plugin stops its drag-lint.exe children on its next status tick';
    FRec.Add(ID_PC1, not ProseOk(Planted, ['status tick'], []), 'banned-token predicate is live');
    FRec.Add(ID_PC2, not ProseOk(Planted, [], ['respawn']), 'required-token predicate is live');
    FRec.Add(ID_PC3, ProseOk('will not respawn drag-lint.exe; drag-lint shutdown stops the holder', ['status tick', 'stop its'],
      ['respawn', 'drag-lint shutdown']), 'the predicates are not stuck on false');
    AddStaging(FRec);
  finally
    RunEngine(['ide-release', '--resume']);
  end;
end;

procedure TDLT220psfhelpEngineHoldGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psfhelpEngineHoldGuardTest.EngineHoldCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('EngineHoldCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT220psfhelpEngineHoldGuardTest);

end.
