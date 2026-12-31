unit DRagLint.CLI.RuleWatch;

/// <summary>2.10: a rule that never comes back does not hold up lint or lint-all for ever. A second thread looks at the mark that
/// every rule leaves (DRagLint.Core.LintBudget); when it stands still, the run is done again without that rule on that file, and the
/// report says so like for a rule over its time budget.</summary>
/// <remarks>Windows gives no safe way to stop one thread in the middle of a rule, so the process itself is given up: a scan process of
/// lint-all --jobs ends and its parent starts the scan again; any other run starts its own command line again, waits for it and ends
/// with its exit code.</remarks>

interface

uses
  DRagLint.CLI.Common,
  DRagLint.Core.LintBudget;  // dl:unit DRagLint.Core.LintBudget accepted -- the names of these constants belong to that unit

/// <summary>Watches the rules of the calling thread while the command runs.</summary>
/// <param name="pArgs">The command.</param>
/// <returns>Held until the command has ended; nil for a command that is no lint, for one with --no-budget, and in a host that runs commands in its own process.</returns>
function WatchRules(const pArgs: TArgs): IInterface;

/// <summary>Leaves out what stood still, and names it on stderr.</summary>
/// <param name="pFound">The rule and the file.</param>
/// <returns>False when too many have stood still: the run is not worth another try.</returns>
function LeaveOutAndSay(const pFound: TRuleStandstill): Boolean;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DRagLint.Core.JobObject,
  DRagLint.Core.ThreadEnd,
  DRagLint.Lint.ScanPool;  // dl:unit DRagLint.Lint.ScanPool accepted -- the names of these constants belong to that unit

const
  LOOK_MS = 1000;
  WATCHER_END_MS = 10000;
  VERBS: array[0..2] of string = ('lint', 'lint-all', 'lint-project');

type
  { The thread that looks. It ends the process, or its owner ends it. }
  TWatcher = class(TThread)
  strict private
    FStop  : THandle;
    FScan  : string; { folder|number of a scan process, '' = another run }
    FRunner: THandle;
    procedure EndScan(const pFound: TRuleStandstill);
    procedure RunAgain(const pFound: TRuleStandstill);
  protected
    procedure Execute; override;
    procedure TerminatedSet; override;
  public
    constructor Create;
    destructor Destroy; override;
  end;

  { Holds the watcher as long as the command runs. }
  TWatch = class(TInterfacedObject)
  strict private
    FWatcher: TWatcher;
  public
    constructor Create;
    destructor Destroy; override;
  end;

var
  GStdOut: THandle; { of the program; under --json the command puts a file in its place }

function LeaveOutAndSay(const pFound: TRuleStandstill): Boolean;
begin
  Result:= LeaveRuleOut(pFound) <= MAX_STANDSTILLS;
  Writeln(ErrOutput, Format('rule %s did not end on %s: ended %s. %s', [string.Join(', ', pFound.Rules),
    if pFound.FilePath = '' then 'the project' else pFound.FilePath, pFound.After,
    if Result then 'The run starts again without it there.' else 'Too many rules did not end: the run is given up.']));
  Flush(ErrOutput);
end;

{ TWatcher }

constructor TWatcher.Create;
begin
  FStop:= CreateEvent(nil, True, False, nil);
  FScan:= GetEnvironmentVariable(SCAN_WORKER_ENV);
  RuleWatchArm;
  DuplicateHandle(GetCurrentProcess, GetCurrentThread, GetCurrentProcess, @FRunner, 0, False, DUPLICATE_SAME_ACCESS);
  inherited Create(False);
end;

destructor TWatcher.Destroy;
begin
  inherited Destroy; { ends Execute }
  RuleWatchDisarm;
  CloseHandle(FRunner);
  CloseHandle(FStop);
end;

procedure TWatcher.TerminatedSet;
begin
  SetEvent(FStop);
end;

procedure TWatcher.Execute;
begin
  NameThreadForDebugging('rule watch');
  try
    var Found: TRuleStandstill;
    while not Terminated and (WaitForSingleObject(FStop, LOOK_MS) = WAIT_TIMEOUT) do
      if RuleWatchOverdue(Found) then
        if FScan <> '' then EndScan(Found) else RunAgain(Found);
  except
    on E: Exception do Writeln(ErrOutput, Format('drag-lint: note: nobody watches for a rule that never ends any more (%s: %s)', [E.ClassName, E.Message]));
  end;
end;

{ The parent reads the name of the rule, leaves it out and scans again. }
procedure TWatcher.EndScan(const pFound: TRuleStandstill);
begin
  var Parts: TArray<string>:= FScan.Split(['|']);
  if Length(Parts) = 2 then TFile.WriteAllText(StandstillPath(Parts[0], StrToIntDef(Parts[1], 0)), pFound.Pack, TEncoding.UTF8);
  TerminateProcess(GetCurrentProcess, LINT_EXIT_STANDSTILL);  // dl:ok halt-in-library@0bdc -- REVIEWED 2026-12-27 R8: a rule that never comes back can be ended only with its process
end;

{ The same command line in a new process, with the same standard handles. The thread that stands still is stopped after the start:
  it may hold a lock that the start needs. After that this thread takes no memory and writes nothing. }
procedure TWatcher.RunAgain(const pFound: TRuleStandstill);
begin
  var Code: DWORD:= LINT_EXIT_INCOMPLETE;
  if LeaveOutAndSay(pFound) then
  begin
    var Line: string:= GetCommandLine;
    UniqueString(Line);
    var Startup: TStartupInfo:= Default(TStartupInfo);
    Startup.cb        := SizeOf(Startup);
    Startup.dwFlags   := STARTF_USESTDHANDLES;
    Startup.hStdInput := GetStdHandle(STD_INPUT_HANDLE);
    Startup.hStdOutput:= GStdOut;
    Startup.hStdError := GetStdHandle(STD_ERROR_HANDLE);
    var Info: TProcessInformation;
    if CreateProcessOwnHandles(nil, PChar(Line), CREATE_SUSPENDED, Startup, Info) then
    begin
      AssignToDragLintJob(Info.hProcess); { ended from outside, this process takes the new one along }
      ResumeThread(Info.hThread);
      SuspendThread(FRunner);
      WaitForSingleObject(Info.hProcess, INFINITE);
      GetExitCodeProcess(Info.hProcess, Code);
    end
    else Writeln(ErrOutput, 'The run could not be started again: ' + SysErrorMessage(GetLastError));
  end;
  Flush(ErrOutput);
  TerminateProcess(GetCurrentProcess, Code);  // dl:ok halt-in-library@16d4 -- REVIEWED 2026-12-27 R8: as in EndScan; the new process has given the answer
end;

{ TWatch }

constructor TWatch.Create;
begin
  inherited Create;
  FWatcher:= TWatcher.Create;
end;

{ The watcher ends as soon as it runs. One that gets no processor time, or that another program holds, must not hold the answer of the run. }
destructor TWatch.Destroy;
begin
  FWatcher.Terminate;
  if WaitForThread(FWatcher.Handle, WATCHER_END_MS) then FWatcher.Free
  else
  begin
    RuleWatchDisarm; { when it goes on after all, it finds nothing to end }
    ThreadLeftBehind; { its object and its handles stay: the thread uses them }
    Writeln(ErrOutput, Format('drag-lint: note: the thread that looks for rules that never end did not stop within %d s; the run ends without it, its result is complete',
      [WATCHER_END_MS div MSecsPerSec]));
  end;
  inherited Destroy;
end;

{ Does the command line of this process name the command? DLTester and other hosts run commands inside their own process. }
function IsThisProgram(const pCommand: string): Boolean;
begin
  Result:= False;
  for var I: Integer:= 1 to ParamCount do
    if SameText(ParamStr(I), pCommand) then Exit(True);
end;

function WatchRules(const pArgs: TArgs): IInterface;
begin
  Result:= nil;
  if pArgs.NoBudget or not MatchText(pArgs.Command, VERBS) or not IsThisProgram(pArgs.Command) then Exit;
  if RuleBudgetEffectiveMs(1) = 0 then Exit; { switched off in the environment }
  Result:= TWatch.Create;
end;

initialization
  GStdOut:= GetStdHandle(STD_OUTPUT_HANDLE);

end.