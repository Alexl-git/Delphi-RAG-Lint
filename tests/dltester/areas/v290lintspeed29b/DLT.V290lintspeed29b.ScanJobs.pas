unit DLT.V290lintspeed29b.ScanJobs;

/// <summary>2.9 LINTSPEED29-B: lint-all --jobs answers byte for byte what one process answers. A scan process that cannot start, ends
/// early, leaves half a result or takes too much memory ends the run with an error that names it, and with no report. When the run
/// itself is ended its scan processes end too.</summary>
/// <remarks>Every unit of the fixture has a finding of its own, one unit has a review marker that suppresses one and one that suppresses
/// nothing, one is deleted after indexing. Category v290lintspeed29b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Runs with several scan processes against runs with one, on one small index.</summary>
  [TestFixture]
  [Category('v290lintspeed29b')]
  TDLTV290lintspeed29bScanJobsTest = class
  strict private
    FRec: TC4Rec;
    FFx : TC4Fx;
    FDb : string;
    function Lint(const pMore: TArray<string>): TDLProcResult;
    procedure Same(const pId: string; const pMore: TArray<string>; const pNeed: string; const pNeedNote: string = '');
    procedure SameReports;
    procedure FailedRuns;
    procedure EndedParent(const pId, pFault: string; pChildren: Integer);
    procedure StandDown;
    procedure HowMany;
    procedure OtherProject;
  public
    /// <summary>Indexes the units and does all runs.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V290lintspeed29bCheck(const pId: string);
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  Winapi.TlHelp32,
  Winapi.Windows,
  DLT.T3s1.Common;

const
  UNITS         = 7;
  JOBS          = '3';
  ENV_FAULT     = 'DRAGLINT_TEST_LINT_SCAN_FAULT';
  ENV_LIMIT     = 'DRAGLINT_TEST_LINT_SCAN_MB';
  ENV_FREE      = 'DRAGLINT_TEST_AVAIL_PHYS_MB';
  ENV_DELAY     = 'DRAGLINT_TEST_LINT_FILE_DELAY_MS';
  ENV_RULE      = 'DRAGLINT_TEST_FAULT';
  LIMIT_MB      = '200';    { since 2.12 a process that can be in a project-wide pass has two shares: 3 x 2 x 200 = 1200 }
  ROOM_FOR_TWO  = '5200';   { 2048 MB stay free, 1536 MB for each process }
  SLOW_MS       = '3000';
  START_WAIT_MS = 60000;
  ROOM_FOR_ALL  = '65536';  { every run is told its free memory: with less than about 5 GB free the engine warns and starts fewer processes }
  END_WAIT_MS   = 15000;
  POLL_MS       = 50;
  EXIT_ERROR    = 2;
  PROJECT_RULE  = 'unused-public-symbol';
  TAINT_RULE    = 'taint-command-injection';
  GONE          = 6; { this unit is deleted after indexing }
  LOCKED        = 5; { this unit is locked for one check }
  DOC_ROUTINES  = 100; { three parts of doc-drift }
  { taint comes from the parameters of the program; this unit gives findings of both project-wide passes }
  RUN_UNIT = '''
    unit uRun;

    interface

    procedure RunIt;
    procedure NobodyCallsIt;

    implementation

    uses System.SysUtils, Winapi.Windows;

    procedure Start(const ALine: string);
    begin
      WinExec(PAnsiChar(AnsiString(ALine)), 1);
    end;

    procedure RunIt;
    begin
      Start(ParamStr(1));
    end;

    procedure NobodyCallsIt;
    begin
      RunIt;
    end;

    end.
    ''';
  VERY_SLOW_MS  = '40000';
  QUICK_END_MS  = 25000; { less than one piece of work takes then }
  COMMON_UNIT = '''
    unit Common;

    interface

    procedure UsedByB;
    procedure UsedByNone;

    implementation

    procedure UsedByB;
    begin
    end;

    procedure UsedByNone;
    begin
    end;

    end.
    ''';
  IDS: array[0..31] of string = (
    'S text: the same bytes',
    'S JSON: the same bytes',
    'S SARIF: the same bytes',
    'S all rules on: the same bytes',
    'S --rule with one per-file rule: the same bytes',
    'S a rule that raises: the same bytes and the same skipped files',
    'S --baseline: the same bytes',
    'S the notes of the run are the same',
    'S more processes asked than there are files: the same bytes',
    'S the finding of every unit is there',
    'F a process that ends early: exit 2, its name, no report',
    'F a process that cannot start: exit 2, its name, no report',
    'F half a result: exit 2, its name, no report',
    'F too much memory: exit 2, the limit, no report',
    'E the scan processes of an ended run end',
    'N --jobs 0, -1, two and 33 are refused',
    'N little free memory: fewer processes, a warning, the same bytes',
    'N --timings says processes, peak memory and limit',
    'N without --jobs there is one process',
    'N --fix: one process and a note',
    'N no folder of a run is left',
    'E a stand-down ends the scan early and the report says that it is partial',
    'S a file that cannot be read: the same bytes and the same notes',
    'D doc-drift in the scan processes: the same bytes',
    'D the scan processes did doc-drift, in more than one part',
    'P project-rules in a scan process: the same bytes',
    'P taint in a scan process: the same bytes',
    'P a project rule that raises: the same bytes and the same skipped rule',
    'P a pass that fails in its scan process is done by the run itself: the same bytes',
    'P a stand-down does not wait for a project-wide pass',
    'P the index of another project is asked in a scan process: the same bytes and the same note',
    'E a run that is ended while it starts a scan process leaves none behind');

function UnitText(ANumber: Integer): string;
begin
  Result:= Format('''
    unit uPart%0:d;

    interface

    procedure Work%0:d(AValue: Integer);

    implementation

    uses System.SysUtils;

    procedure Work%0:d(AValue: Integer);
    var
      Left%0:d: Integer;
    begin
      if AValue < 0 then raise EArgumentException.Create('below 0');
      try
        Left%0:d:= AValue;
        if AValue = AValue then raise Exception.Create('Part %0:d');
      except
      end;
    end;

    ''', [ANumber]);
  if ANumber = 2 then Result:= Result.Replace('  except', '  except // dl:ok empty-except -- wanted here')
    .Replace('Left2:= AValue;', 'Left2:= AValue; // dl:ok object-leak -- there is none');
  { the units have different lengths, so the order they are handed out in is not the order of the report }
  Result:= Result + DupeString('{ filler }'#10, (ANumber * 5) mod UNITS) + #10'end.'#10;
end;

{ A unit with a doc comment about a parameter that does not exist on every routine. }
function DocsText: string;
begin
  var Head: string:= 'unit uDocs;'#10#10'interface'#10#10;
  var Body: string:= 'implementation'#10#10'uses uPart4;'#10#10;
  for var I: Integer:= 1 to DOC_ROUTINES do
  begin
    Head:= Head + Format('/// <summary>Does %d.</summary>'#10'/// <param name="AGone">Not there.</param>'#10'procedure Doc%0:d(AValue: Integer);'#10#10, [I]);
    Body:= Body + Format('procedure Doc%d(AValue: Integer);'#10'begin'#10'  Work4(AValue);'#10'end;'#10#10, [I]);
  end;
  Result:= Head + Body + 'end.'#10;
end;

{ stderr without the lines that are about time, progress and the number of processes. }
function NotesOf(const AStdErr: string): string;
begin
  Result:= '';
  for var Line: string in AStdErr.Split([#13#10, #10]) do
    if (Line <> '') and not TRegEx.IsMatch(Line, '^lint-all: (\[|\d+%)') then Result:= Result + Line + #10;
end;

function TDLTV290lintspeed29bScanJobsTest.Lint(const pMore: TArray<string>): TDLProcResult;
begin
  Result:= TT3.Go(FFx, TArray<string>.Create('lint-all', '--db', FDb, '--library-db', 'none', '--no-stand-down', '--no-reindex') + pMore, True);
end;

{ The run with one process and the run with several give the same report. pNeed must be in it: an empty report proves nothing. }
procedure TDLTV290lintspeed29bScanJobsTest.Same(const pId: string; const pMore: TArray<string>; const pNeed, pNeedNote: string);
begin
  var One : TDLProcResult:= Lint(pMore);
  var Many: TDLProcResult:= Lint(pMore + ['--jobs', JOBS]);
  FRec.Add(pId, ContainsText(One.StdOut, pNeed) and ((pNeedNote = '') or ContainsText(One.StdErr, pNeedNote)) and (One.StdOut = Many.StdOut) and (One.ExitCode = Many.ExitCode) and (NotesOf(One.StdErr) = NotesOf(Many.StdErr)),
    Format('exit %d / %d'#10'%s'#10'---'#10'%s'#10'---'#10'%s'#10'---'#10'%s', [One.ExitCode, Many.ExitCode, One.StdOut, Many.StdOut, One.StdErr, Many.StdErr]));
end;

procedure TDLTV290lintspeed29bScanJobsTest.SameReports;
begin
  Same(IDS[0], nil, 'empty-except');
  Same(IDS[1], ['--json'], 'empty-except');
  Same(IDS[2], ['--format', 'sarif'], 'empty-except');
  Same(IDS[3], ['--json', '--config', FFx.P('all.json')], 'review-marker-unused');
  Same(IDS[4], ['--json', '--rule', 'empty-except'], 'empty-except');
  SetEnvironmentVariable(ENV_RULE, 'empty-except');
  try
    Same(IDS[5], ['--json'], 'uPart3');
  finally
    SetEnvironmentVariable(ENV_RULE, nil);
  end;
  var Lock: TFileStream:= TFileStream.Create(FFx.P(Format('src\uPart%d.pas', [LOCKED])), fmOpenRead or fmShareExclusive);
  try
    Same(IDS[22], ['--json', '--rule', 'empty-except'], 'uPart3', Format('uPart%d.pas', [LOCKED]));
  finally
    Lock.Free;
  end;
  Same(IDS[23], ['--json', '--rule', 'doc-param-not-in-signature,doc-drift'], 'AGone');
  FRec.Add(IDS[24], ContainsText(Lint(['--rule', 'doc-param-not-in-signature,doc-drift', '--jobs', JOBS, '--timings']).StdErr, 'doc-drift, done in the scan processes'), '');
  Same(IDS[25], ['--json', '--rule', PROJECT_RULE], 'NobodyCallsIt');
  Same(IDS[26], ['--json', '--rule', TAINT_RULE], TAINT_RULE);
  SetEnvironmentVariable(ENV_RULE, PROJECT_RULE);
  try
    Same(IDS[27], ['--json'], 'uPart3', PROJECT_RULE);
  finally
    SetEnvironmentVariable(ENV_RULE, nil);
  end;
  SetEnvironmentVariable(ENV_FAULT, 'phase/1');
  try
    Same(IDS[28], ['--json'], TAINT_RULE);
  finally
    SetEnvironmentVariable(ENV_FAULT, nil);
  end;
  Lint(['--rule', 'empty-except', '--write-baseline', FFx.P('base.json')]);
  Same(IDS[6], ['--json', '--baseline', FFx.P('base.json')], 'uPart3');

  var OneNotes: string:= FFx.P('one.json');
  var ManyNotes: string:= FFx.P('many.json');
  Lint(['--json', '--notices-file', OneNotes]);
  Lint(['--json', '--notices-file', ManyNotes, '--jobs', JOBS]);
  var Have: Boolean:= TFile.Exists(OneNotes) and TFile.Exists(ManyNotes);
  FRec.Add(IDS[7], Have and (TFile.ReadAllText(OneNotes) = TFile.ReadAllText(ManyNotes)) and ContainsText(TFile.ReadAllText(OneNotes), Format('uPart%d', [GONE])),
    if Have then TFile.ReadAllText(OneNotes) + #10'---'#10 + TFile.ReadAllText(ManyNotes) else 'no notices file');

  var One : TDLProcResult:= Lint(['--json']);
  var Many: TDLProcResult:= Lint(['--json', '--jobs', '20']);
  FRec.Add(IDS[8], (One.StdOut <> '') and (One.StdOut = Many.StdOut), Many.Both);
  var Missing: string:= '';
  for var I: Integer:= 1 to UNITS do
    if (I <> 2) and (I <> GONE) and not TRegEx.IsMatch(Many.StdOut, Format('uPart%d\.pas"[^}]*"rule[^}]*empty-except|empty-except[^}]*uPart%0:d\.pas', [I])) then
      Missing:= Missing + ' ' + IntToStr(I);
  FRec.Add(IDS[9], Missing = '', 'missing:' + Missing + #10 + Many.StdOut);
end;

procedure TDLTV290lintspeed29bScanJobsTest.FailedRuns;
const
  KINDS: array[0..3] of string = ('exit', 'start', 'cut', 'memory');
begin
  SetEnvironmentVariable(ENV_LIMIT, LIMIT_MB);
  try
    for var I: Integer:= 0 to High(KINDS) do
    begin
      { process 1: it always gets a file }
      SetEnvironmentVariable(ENV_FAULT, PChar(KINDS[I] + '/1'));
      var Report: string:= FFx.P(KINDS[I] + '.rep');
      var Run: TDLProcResult:= Lint(['--json', '--jobs', JOBS, '--output', Report]);
      var Named: Boolean:= TRegEx.IsMatch(Run.StdErr, 'ERROR: lint-all --jobs: scan process \d of 3') and (ContainsText(Run.StdErr, 'process 1 of 3') or (KINDS[I] = 'memory'));
      if KINDS[I] = 'memory' then Named:= Named and ContainsText(Run.StdErr, 'reached their limit of 1200 MB');
      FRec.Add(IDS[10 + I], (Run.ExitCode = EXIT_ERROR) and Named and not TFile.Exists(Report) and not ContainsText(Run.StdOut, 'empty-except'), Format('exit %d'#10'%s', [Run.ExitCode, Run.Both]));
    end;
  finally
    SetEnvironmentVariable(ENV_FAULT, nil);
    SetEnvironmentVariable(ENV_LIMIT, nil);
  end;
end;

{ The running scan processes of a run, as open handles; with AOpen = False nothing is opened and only their number is of use. }
function ChildrenOf(APid: Cardinal; AOpen: Boolean): TArray<THandle>;
begin
  Result:= nil;
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    var Entry: TProcessEntry32;
    Entry.dwSize:= SizeOf(Entry);
    var More: Boolean:= Process32First(Snap, Entry);
    while More do
    begin
      if (Entry.th32ParentProcessID = APid) and ContainsText(Entry.szExeFile, 'drag-lint') then
      begin
        var Child: THandle:= if AOpen then OpenProcess(SYNCHRONIZE or PROCESS_TERMINATE, False, Entry.th32ProcessID) else INVALID_HANDLE_VALUE;
        if Child <> 0 then Result:= Result + [Child];
      end;
      More:= Process32Next(Snap, Entry);
    end;
  finally
    CloseHandle(Snap);
  end;
end;

{ pFault: at which process the run is held between its start and all that follows; '' = nowhere. }
procedure TDLTV290lintspeed29bScanJobsTest.EndedParent(const pId, pFault: string; pChildren: Integer);
begin
  SetEnvironmentVariable(ENV_DELAY, SLOW_MS);
  SetEnvironmentVariable(ENV_FAULT, if pFault = '' then nil else PChar(pFault));
  var Run: TDLAsyncProcess:= nil;
  var Children: TArray<THandle>:= nil;
  try
    Run:= TDLAsyncProcess.Start(TT3.HermeticExe, ['lint-all', '--db', FDb, '--library-db', 'none', '--no-stand-down', '--no-reindex', '--json', '--jobs', JOBS], FFx.Work);
    SetEnvironmentVariable(ENV_DELAY, nil);
    SetEnvironmentVariable(ENV_FAULT, nil);
    while Run.Running and (Run.ElapsedMs < START_WAIT_MS) and (Length(Children) < pChildren) do
    begin
      Sleep(POLL_MS);
      for var Child: THandle in Children do CloseHandle(Child);
      Children:= ChildrenOf(Run.ProcessId, True);
    end;
    var WasRunning: Boolean:= Run.Running;
    Run.KillRoot;
    var Ended: Integer:= 0;
    for var Child: THandle in Children do
      if WaitForSingleObject(Child, END_WAIT_MS) = WAIT_OBJECT_0 then Inc(Ended)
      else TerminateProcess(Child, 1); { nobody else would }
    FRec.Add(pId, WasRunning and (Length(Children) = pChildren) and (Ended = Length(Children)), Format('running %s, children %d, ended %d', [BoolToStr(WasRunning, True), Length(Children), Ended]));
  finally
    SetEnvironmentVariable(ENV_DELAY, nil);
    SetEnvironmentVariable(ENV_FAULT, nil);
    for var Child: THandle in Children do CloseHandle(Child);
    Run.Free;
  end;
end;

procedure TDLTV290lintspeed29bScanJobsTest.StandDown;
begin
  SetEnvironmentVariable(ENV_DELAY, SLOW_MS);
  var Run: TDLAsyncProcess:= nil;
  try
    Run:= TDLAsyncProcess.Start(TT3.HermeticExe, ['lint-all', '--db', FDb, '--library-db', 'none', '--no-reindex', '--jobs', JOBS], FFx.Work);
    SetEnvironmentVariable(ENV_DELAY, nil);
    while Run.Running and (Run.ElapsedMs < START_WAIT_MS) and (Length(ChildrenOf(Run.ProcessId, False)) < StrToInt(JOBS)) do Sleep(POLL_MS);
    var Asked: TDLProcResult:= TT3.Go(FFx, ['shutdown', '--db', FDb, '--wait', '30'], True);
    Run.WaitOrKill(START_WAIT_MS);
    FRec.Add(IDS[21], TRegEx.IsMatch(Run.StdErrSoFar, 'stand-down after [0-7] of 8 file\(s\) -- PARTIAL'), Asked.Both + #10 + Run.StdErrSoFar);
  finally
    SetEnvironmentVariable(ENV_DELAY, nil);
    Run.Free;
  end;

  { two processes, two passes: neither has a file }
  SetEnvironmentVariable(ENV_DELAY, VERY_SLOW_MS);
  Run:= nil;
  try
    Run:= TDLAsyncProcess.Start(TT3.HermeticExe, ['lint-all', '--db', FDb, '--library-db', 'none', '--no-reindex', '--jobs', '2'], FFx.Work);
    SetEnvironmentVariable(ENV_DELAY, nil);
    while Run.Running and (Run.ElapsedMs < START_WAIT_MS) and (Length(ChildrenOf(Run.ProcessId, False)) < 2) do Sleep(POLL_MS);
    var From: Int64:= Run.ElapsedMs;
    var Asked: TDLProcResult:= TT3.Go(FFx, ['shutdown', '--db', FDb, '--wait', '60'], True);
    Run.WaitOrKill(START_WAIT_MS);
    var Took: Int64:= Run.ElapsedMs - From;
    FRec.Add(IDS[29], (Took < QUICK_END_MS) and TRegEx.IsMatch(Run.StdErrSoFar, 'stand-down after 0 of 8 file\(s\) -- PARTIAL'), Format('%d ms'#10'%s'#10'%s', [Took, Asked.Both, Run.StdErrSoFar]));
  finally
    SetEnvironmentVariable(ENV_DELAY, nil);
    Run.Free;
  end;
end;

procedure TDLTV290lintspeed29bScanJobsTest.HowMany;
begin
  var Refused: Integer:= 0;
  var Said: string:= '';
  for var Value: string in TArray<string>.Create('0', '-1', 'two', '33') do
  begin
    var Run: TDLProcResult:= Lint(['--json', '--jobs', Value]);
    Said:= Said + Run.Both;
    if (Run.ExitCode = EXIT_ERROR) and ContainsText(Run.Both, 'a number from 1 to 32') and not ContainsText(Run.StdOut, 'empty-except') then Inc(Refused);
  end;
  FRec.Add(IDS[15], Refused = 4, Said);

  var One: TDLProcResult:= Lint(['--json', '--timings']);
  SetEnvironmentVariable(ENV_FREE, ROOM_FOR_TWO);
  var Short: TDLProcResult;
  try
    Short:= Lint(['--json', '--jobs', JOBS, '--timings']);
  finally
    SetEnvironmentVariable(ENV_FREE, ROOM_FOR_ALL);
  end;
  FRec.Add(IDS[16], ContainsText(Short.StdErr, 'WARNING: lint-all: --jobs 3') and TRegEx.IsMatch(Short.StdErr, 'scan processes +2\b') and (Short.StdOut = One.StdOut), Short.Both);
  FRec.Add(IDS[17], TRegEx.IsMatch(Short.StdErr, 'peak memory of all processes together, MB +[1-9]') and TRegEx.IsMatch(Short.StdErr, 'limit for the scan processes together, MB +8192'), Short.StdErr);
  FRec.Add(IDS[18], (One.StdOut <> '') and not ContainsText(One.StdErr, 'scan processes'), One.StdErr);

  { before --fix writes, and after all other runs }
  FRec.Add(IDS[20], Length(TDirectory.GetDirectories(TPath.GetTempPath, 'drag-lint-scan-*')) = 0, string.Join(' ', TDirectory.GetDirectories(TPath.GetTempPath, 'drag-lint-scan-*')));  // dl-hyg:ok read only: nothing may be left behind there
  var Fix: TDLProcResult:= Lint(['--fix', '--jobs', JOBS, '--timings']);
  FRec.Add(IDS[19], ContainsText(Fix.StdErr, 'one process scans (a run with --fix)') and not ContainsText(Fix.StdErr, 'scan processes'), Fix.Both);
end;

{ Two programs share a unit; one of its routines is used by the other program only. }
procedure TDLTV290lintspeed29bScanJobsTest.OtherProject;
begin
  FFx.Put('two\lib\Common.pas', COMMON_UNIT);
  for var App: string in TArray<string>.Create('AppA', 'AppB') do
  begin
    var Name: string:= 'two\' + App + '\' + App;
    FFx.Put(Name + '.dpr', Format('program %s;'#10#10'uses Common in ''..\lib\Common.pas'';'#10#10'begin'#10'%s'#10'end.'#10, [App, if App = 'AppB' then '  UsedByB;' else '']));
    FFx.Put(Name + '.dproj', Format('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>%s.dpr</MainSource></PropertyGroup>'
      + '<ItemGroup><DCCReference Include="..\lib\Common.pas"/></ItemGroup></Project>', [App]));
    var Index: TDLProcResult:= TT3.Go(FFx, ['index', '--project', FFx.P(Name + '.dproj'), '--db', FFx.P('two\' + App + '.sqlite')], True);
    Assert.AreEqual(0, Index.ExitCode, 'index ' + App + ' ' + Index.Both);
  end;
  var Whole: string:= FDb;
  FDb:= FFx.P('two\AppA.sqlite');
  try
    Same(IDS[30], ['--json', '--rule', PROJECT_RULE, '--shared-db', FFx.P('two\AppB.sqlite')], 'UsedByNone', 'shared units were also judged by 1 other index: appb (used there: 1)');
  finally
    FDb:= Whole;
  end;
end;

procedure TDLTV290lintspeed29bScanJobsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx := TC4Fx.Create('v290lintspeed29b');
  FDb := FFx.P('parts.sqlite');
  for var I: Integer:= 1 to UNITS do FFx.Put(Format('src\uPart%d.pas', [I]), UnitText(I));
  FFx.Put('src\uDocs.pas', DocsText);
  FFx.Put('src\uRun.pas', RUN_UNIT);
  FFx.Put('all.json', '{"enabled":["review-marker-unused","review-marker-stale","magic-literal","multiple-statements-per-line","commented-out-code"]}');
  var Index: TDLProcResult:= TT3.Go(FFx, ['index', FFx.P('src'), '--db', FDb], True);
  Assert.AreEqual(0, Index.ExitCode, 'index ' + Index.Both);
  TFile.Delete(FFx.P(Format('src\uPart%d.pas', [GONE])));
  var Before: string:= System.SysUtils.GetEnvironmentVariable(ENV_FREE);
  SetEnvironmentVariable(ENV_FREE, ROOM_FOR_ALL);
  try
    SameReports;
    OtherProject;
    FailedRuns;
    EndedParent(IDS[14], '', StrToInt(JOBS));
    EndedParent(IDS[31], 'held/2', 2);
    StandDown;
    HowMany;
  finally
    SetEnvironmentVariable(ENV_FREE, if Before = '' then nil else PChar(Before));
  end;
end;

procedure TDLTV290lintspeed29bScanJobsTest.TearDownFixture;
begin
  FFx.Free;
  FRec.Free;
end;

procedure TDLTV290lintspeed29bScanJobsTest.V290lintspeed29bCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V290lintspeed29bCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLTV290lintspeed29bScanJobsTest);

end.
