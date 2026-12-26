unit DLT.V290pszero29.ReparseLibraries;

/// <summary>tools\reparse-libraries.ps1, the re-parse after an extractor bump: the libraries in parallel and alone, the projects only
/// after them, the catch-up last, one SUMMARY.txt whose first line carries an ETA that counts the search stage; a resumed
/// fresh run counts what is left, the old databases are copied (hidden folders too), a failed library stops the run and
/// a busy machine is refused.</summary>
/// <remarks>Twin of tests\autotest\run_reparse_libraries_guard.ps1: 38 checks = 38 tests, the same labels. The script is the subject; it is
/// driven with a stub engine (a batch file that records START / END per call), so no index is written. Controls: two order lists that
/// must be violations, a plain folder walk that must miss the hidden folder. Its scheduler has more tests in DLT.V171reparsea.Scheduler.
/// Category v290pszero29.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_reparse_libraries_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v290pszero29')]
  TDLPz29ReparseLibrariesTest = class
  strict private
    type
      { one run of the script: what the stub recorded, the last SUMMARY.txt and every text of it that was seen }
      TRun = record
        ExitCode: Integer;
        Calls: TArray<string>;
        Summary: TArray<string>;
        Snaps: TArray<string>;
        InLibraries: string;
        function SummaryText: string;
        function LastLine: string;
        function FirstLine: string;
        function CallText: string;
        function CallCount(const pPattern: string): Integer;
      end;
    var
      FRec: TC4Rec;
      FFx: TC4Fx;
      FStub: string;
    function RunScript(const pTag: string; const pExtra: array of string; const pFailPlatform: string = ''): TRun;
    procedure CheckAppendRace;
    procedure CheckOrderControls;
    procedure CheckHappyPath;
    procedure CheckCommaList;
    procedure CheckSearchEta;
    procedure CheckResume;
    procedure CheckOldCopy;
    procedure CheckFailure;
    procedure CheckBusy;
    procedure RunAll;
  public
    /// <summary>Runs the script once per scenario.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">The runner's label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure Pz29ReparseLibrariesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T2i1.Common,
  DLT.WorkDir,
  DLT.V290pszero29.Common;

const
  PWSH = 'pwsh.exe';
  SCRIPT = 'tools\reparse-libraries.ps1';
  ID_RACE = 'E1 append race: 8 parallel stub logs, none lost';
  ID_C142 = 'control: the 1.42 order is a violation';
  ID_CSERIAL = 'control: serial libraries are a violation';
  ID_A1 = 'A1 exit 0';
  ID_A2 = 'A2 Q5 order: libraries parallel, then projects, then catch-up';
  ID_A3 = 'A3 library args';
  ID_A4 = 'A4 project args carry the section list';
  ID_A5 = 'A5 last summary line is the done marker';
  ID_A6 = 'A6 first summary line says phase=done';
  ID_A7 = 'A7 mid-run line: libraries phase carries a dated ETA';
  ID_A8 = 'A8 mid-run progress counts stdout files against the DB total';
  ID_A9 = 'A9 mid-run: projects are waiting while libraries run';
  ID_D1 = 'D1 one comma string = two parallel libraries, exit 0';
  ID_D2 = 'D2 each platform got its own library call';
  ID_E1 = 'E1 exit 0';
  ID_E2 = 'E2 a mid-search summary was seen';
  ID_E3 = 'E3 mid-search ETA includes the search rows left (>= 4 h)';
  ID_E4 = 'E4 the library line shows the search progress';
  ID_E5 = 'E5 parse-time ETA includes the search estimate (>= 4 h)';
  ID_E6 = 'E6 control: the old ETA shape (left 59m) reads as < 4 h';
  ID_E7 = 'E7 the default search rate is the bulk-fill rate (>= 10000 rows/s), not the 1.52.1 trigger rate';
  ID_F1 = 'F1 resumed -Fresh run exits 0 and says resuming';
  ID_F2 = 'F2 resumed total = old library files less the part-built ones (parsed 2/4200)';
  ID_F3 = 'F3 the note names built / total / left';
  ID_G0 = 'G0 control: a plain Get-ChildItem walk misses the hidden folder';
  ID_G1 = 'G1 exit 0';
  ID_G2 = 'G2 the hidden _D-RAG database was copied (with its -wal)';
  ID_G3 = 'G3 the visible _D-RAG database was copied';
  ID_G4 = 'G4 the summary counts the copies';
  ID_G5 = 'G5 a re-run never overwrites the old side';
  ID_B1 = 'B1 exit 1';
  ID_B2 = 'B2 projects never started';
  ID_B3 = 'B3 the other library still ran to its end';
  ID_B4 = 'B4 the summary names the failure';
  ID_C1 = 'C1 refuses with exit 3';
  ID_C2 = 'C2 nothing was started';
  ID_C3 = 'C3 the summary says why';
  ID_C4 = 'C4 -AllowBusy runs and records it';

  ENV_CALLS = 'STUB_CALLS';
  ENV_FAIL = 'STUB_FAIL';
  ENV_SEARCH = 'STUB_SEARCH';
  ENV_LIBDIR = 'STUB_LIBDIR_JSON';
  ENV_DBCOUNT = 'STUB_DBCOUNT';
  ALLOW_BUSY = '-AllowBusy';
  RUN_TIMEOUT_MS = 600000;
  LOOK_MS = 300;
  CALLS_OF_A_RUN = 8;   { START and END of two libraries, the projects and the catch-up }
  LIBRARIES = 2;
  RACERS = 8;
  LONG_ETA_HOURS = 4.0;
  BULK_ROWS_PER_SEC = 10000;
  MINUTES_PER_HOUR = 60;
  NO_ETA = -1.0;
  EXIT_REFUSED = 3;

  { The stub engine. Parallel stubs append to one file and `>>` would let them overwrite each other, hence the folder as a lock. }
  STUB_BAT = '''
    @echo off
    setlocal
    if "%1"=="resolve-dbs" if not "%STUB_LIBDIR_JSON%"=="" ( echo ["%STUB_LIBDIR_JSON%\\library-%3.sqlite"] & exit /b 0 )
    if "%1"=="resolve-dbs" ( echo ["C:\\x\\library-%3.sqlite"] & exit /b 0 )
    if not "%1"=="sql" goto nosql
    rem an old .before-fresh library holds 7000 files, a part-built one STUB_DBCOUNT
    echo %* | findstr /c:"before-fresh" >nul && ( echo {"rows":[[7000]]} & exit /b 0 )
    if "%STUB_DBCOUNT%"=="" ( echo {"rows":[[7000]]} ) else ( echo {"rows":[[%STUB_DBCOUNT%]]} )
    exit /b 0
    :nosql
    echo %* | findstr /c:"--dry-run" >nul && ( echo {"sections":[]} & exit /b 0 )
    if "%1"=="logtest" ( set LINE=T%2& call :log& exit /b 0 )
    set NAME=catchup
    echo %* | findstr /c:"--only Library" >nul && set NAME=library
    echo %* | findstr /c:"--only P1" >nul && set NAME=projects
    set PLAT=
    echo %* | findstr /c:"win32" >nul && set PLAT=win32
    echo %* | findstr /c:"win64" >nul && set PLAT=win64
    if "%NAME%" NEQ "library" set PLAT=
    set LINE=START %NAME% %PLAT% %*
    call :log
    echo   C:\a\One.pas -^> 14 symbols, 3 refs, 0 errors
    echo   C:\a\Two.dfm -^> 1 symbols, 0 refs, 0 errors
    ping -n 4 127.0.0.1 >nul
    echo   stage: calls -- started 12:00:00
    if "%STUB_SEARCH%"=="1" echo   stage: search -- started 12:00:01
    if "%STUB_SEARCH%"=="1" echo   stage: search -- still running, 1m00s elapsed, search write 6000 of 1404914, 100/s
    if "%STUB_SEARCH%"=="1" ping -n 5 127.0.0.1 >nul
    ping -n 3 127.0.0.1 >nul
    echo === Library [X] -^> C:\x\l.sqlite : files=2 symbols=15 refs=3 walked=2 attempted=2 up-to-date=0 committed=2 [1.0s, 4 attempted/min] ===
    set LINE=END %NAME% %PLAT%
    call :log
    if "%STUB_FAIL%"=="%PLAT%" if not "%PLAT%"=="" exit /b 7
    exit /b 0
    :log
    :lock
    mkdir "%STUB_CALLS%.lock" 2>nul || ( ping -n 1 127.0.0.1 >nul & goto lock )
    >>"%STUB_CALLS%" echo %LINE%
    rmdir "%STUB_CALLS%.lock"
    exit /b 0
    ''';

function TDLPz29ReparseLibrariesTest.TRun.SummaryText: string;
begin
  Result:= string.Join(#10, Summary);
end;

function TDLPz29ReparseLibrariesTest.TRun.LastLine: string;
begin
  Result:= if Summary = nil then '' else Summary[High(Summary)];
end;

function TDLPz29ReparseLibrariesTest.TRun.FirstLine: string;
begin
  Result:= if Summary = nil then '' else Summary[0];
end;

function TDLPz29ReparseLibrariesTest.TRun.CallText: string;
begin
  Result:= 'exit=' + IntToStr(ExitCode) + ' ' + string.Join(' | ', Calls);
end;

function TDLPz29ReparseLibrariesTest.TRun.CallCount(const pPattern: string): Integer;
begin
  Result:= 0;
  for var C: string in Calls do
    if TPsSubject.Match(C, pPattern) then
      Inc(Result);
end;

{ PowerShell -match with (?m): ^ is the start of a line. }
function MatchLine(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase, roMultiLine]);
end;

{ The lines of a file another process writes; none while it is not there or cannot be opened. }
function LinesOf(const pPath: string): TArray<string>;
begin
  Result:= nil;
  if not TFile.Exists(pPath) then
    Exit;
  var Text: string:= '';
  try
    Text:= TDLWorkDir.ReadShared(pPath);
  except
    on EInOutError do ;   // dl:ok empty-on-handler, try-except-swallowed -- REVIEWED 2026-12-26 PSZERO29: the writer has it open; the next look reads it
    on EStreamError do ;  // dl:ok empty-on-handler, try-except-swallowed -- REVIEWED 2026-12-26 PSZERO29: the writer has it open; the next look reads it
  end;
  Result:= Text.Replace(#13, '').TrimRight([#10]).Split([#10]);
  if Text = '' then
    Result:= nil;
end;

{ The breaches of the owner's order in a START / END list: libraries together, projects after them, catch-up after the projects. }
function OrderViolations(const pCalls: TArray<string>): TArray<string>;
begin
  Result:= nil;
  var Starts: TArray<Integer>:= nil;
  var FirstEnd: Integer:= -1;
  var LastEnd: Integer:= -1;
  var ProjStart: Integer:= -1;
  var ProjEnd: Integer:= -1;
  var CatchUp: Integer:= -1;
  for var I: Integer:= 0 to High(pCalls) do
  begin
    var C: string:= pCalls[I];
    if C.StartsWith('START library') then
      Starts:= Starts + [I]
    else if C.StartsWith('END library') then
    begin
      if FirstEnd < 0 then
        FirstEnd:= I;
      LastEnd:= I;
    end
    else if C.StartsWith('START projects') then
      ProjStart:= I
    else if C.StartsWith('END projects') then
      ProjEnd:= I
    else if C.StartsWith('START catchup') then
      CatchUp:= I;
  end;
  if Length(Starts) <> LIBRARIES then
    Result:= Result + ['library starts=' + IntToStr(Length(Starts)) + ', expected 2'];
  for var S: Integer in Starts do
    if (FirstEnd >= 0) and (S > FirstEnd) then
      Result:= Result + ['libraries not parallel: one started after another ended'];
  if (ProjStart >= 0) and (ProjStart < LastEnd) then
    Result:= Result + ['projects started before the libraries ended'];
  if (CatchUp >= 0) and (CatchUp < ProjEnd) then
    Result:= Result + ['catch-up started before the projects ended'];
end;

{ Hours in `(left 5h40m)`; 0 for `(left 12m00s)`; NO_ETA when there is none. }
function LeftHours(const pText: string): Double;
begin
  var M: TMatch:= TRegEx.Match(pText, '\(left (\d+)h(\d\d)m\)');
  if M.Success then
    Exit(StrToInt(M.Groups[1].Value) + StrToInt(M.Groups[2].Value) / MINUTES_PER_HOUR);
  Result:= if TRegEx.IsMatch(pText, '\(left \d+m\d\ds\)') then 0.0 else NO_ETA;
end;

function TDLPz29ReparseLibrariesTest.RunScript(const pTag: string; const pExtra: array of string; const pFailPlatform: string): TRun;
begin
  Result:= Default(TRun);
  var OutDir: string:= FFx.P(pTag);
  TDirectory.CreateDirectory(OutDir);
  var Calls: string:= TPath.Combine(OutDir, 'calls.txt');
  if TFile.Exists(Calls) then
    TFile.Delete(Calls);
  TT2i.SetEnv(ENV_CALLS, Calls);
  TT2i.SetEnv(ENV_FAIL, pFailPlatform);
  var A: TArray<string>:= ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', TDLPaths.Repo(SCRIPT), '-Engine', FStub, '-OutDir', OutDir, '-WorkDir', FFx.Work,
    '-ProjectsCsv', 'P1,P2', '-PollSec', '1', '-SummarySec', '1'];
  for var S: string in pExtra do
    A:= A + [S];
  var Summary: string:= TPath.Combine(OutDir, 'SUMMARY.txt');
  var Child: TDLAsyncProcess:= TDLAsyncProcess.Start(PWSH, A, FFx.Work);
  try
    while Child.Running and (Child.ElapsedMs < RUN_TIMEOUT_MS) do
    begin
      var Seen: TArray<string>:= LinesOf(Summary);
      if (Seen <> nil) and TPsSubject.Match(Seen[0], 'phase=(\w+)') then
      begin
        var Text: string:= string.Join(#10, Seen);
        Result.Snaps:= Result.Snaps + [Text];
        if TPsSubject.Match(Seen[0], 'phase=libraries\b') and ((Result.InLibraries = '') or TPsSubject.Match(Seen[0], 'eta=\d')) then
          Result.InLibraries:= Text;
      end;
      Sleep(LOOK_MS);
    end;
    Result.ExitCode:= if Child.WaitOrKill(1) then Child.ExitCode else -1;
  finally
    Child.Free;
  end;
  Result.Calls:= LinesOf(Calls);
  Result.Summary:= LinesOf(Summary);
end;

procedure TDLPz29ReparseLibrariesTest.CheckAppendRace;
begin
  var Log: string:= FFx.P('race-calls.txt');
  TT2i.SetEnv(ENV_CALLS, Log);
  var Runs: TObjectList<TDLAsyncProcess>:= TObjectList<TDLAsyncProcess>.Create;
  try
    for var I: Integer:= 1 to RACERS do
      Runs.Add(TDLAsyncProcess.Start('cmd.exe', ['/c', FStub, 'logtest', IntToStr(I)], FFx.Work));
    for var P: TDLAsyncProcess in Runs do
      P.WaitOrKill(RUN_TIMEOUT_MS);
  finally
    Runs.Free;
  end;
  var N: Integer:= 0;
  for var L: string in LinesOf(Log) do
    if TRegEx.IsMatch(L, '^T\d$') then
      Inc(N);
  FRec.Add(ID_RACE, N = RACERS, 'lines=' + IntToStr(N));
end;

procedure TDLPz29ReparseLibrariesTest.CheckOrderControls;
begin
  FRec.Add(ID_C142, OrderViolations(['START library win32', 'START library win64', 'START projects', 'END projects', 'END library win64', 'END library win32', 'START catchup']) <> nil);
  FRec.Add(ID_CSERIAL, OrderViolations(['START library win32', 'END library win32', 'START library win64', 'END library win64']) <> nil);
end;

procedure TDLPz29ReparseLibrariesTest.CheckHappyPath;
begin
  var R: TRun:= RunScript('ok', [ALLOW_BUSY]);
  FRec.Add(ID_A1, R.ExitCode = 0, R.CallText);
  var V: TArray<string>:= OrderViolations(R.Calls);
  FRec.Add(ID_A2, (V = nil) and (Length(R.Calls) = CALLS_OF_A_RUN), string.Join('; ', V) + ' ' + R.CallText);
  FRec.Add(ID_A3, R.CallCount('^START library win32 index --all --only Library --platform win32 --jobs 1') = 1, R.CallText);
  FRec.Add(ID_A4, R.CallCount('^START projects .*--only P1,P2') = 1, R.CallText);
  FRec.Add(ID_A5, R.LastLine = 'REPARSE DONE', R.SummaryText);
  FRec.Add(ID_A6, R.FirstLine.StartsWith('REPARSE phase=done '), R.SummaryText);
  FRec.Add(ID_A7, (R.InLibraries <> '') and TPsSubject.Match(R.InLibraries.Split([#10])[0], 'eta=\d{4}-\d\d-\d\dT\d\d:\d\d \(left '), R.InLibraries);
  FRec.Add(ID_A8, TPsSubject.Match(R.InLibraries, 'parsed 2/7000'), R.InLibraries);
  FRec.Add(ID_A9, MatchLine(R.InLibraries, '^projects\s+waiting'), R.InLibraries);
end;

{ `pwsh -File` hands -Platforms over as ONE comma string; the script splits it. }
procedure TDLPz29ReparseLibrariesTest.CheckCommaList;
begin
  var R: TRun:= RunScript('commas', [ALLOW_BUSY, '-Platforms', 'win32,win64']);
  var V: TArray<string>:= OrderViolations(R.Calls);
  FRec.Add(ID_D1, (R.ExitCode = 0) and (V = nil) and (Length(R.Calls) = CALLS_OF_A_RUN), string.Join('; ', V) + ' ' + R.CallText);
  FRec.Add(ID_D2, (R.CallCount('^START library win32 index --all --only Library --platform win32 ') = 1) and
    (R.CallCount('^START library win64 index --all --only Library --platform win64 ') = 1), R.CallText);
end;

{ The stub says 6000 of 1404914 search rows in 60 s: the search alone has about 3.9 h left. The rate is passed here; E7 pins the default. }
procedure TDLPz29ReparseLibrariesTest.CheckSearchEta;
const
  WITH_ETA = '^REPARSE phase=libraries .*eta=\d';
begin
  TT2i.SetEnv(ENV_SEARCH, '1');
  var R: TRun;
  try
    R:= RunScript('search', [ALLOW_BUSY, '-SearchRowsPerSec', '100']);
  finally
    TT2i.SetEnv(ENV_SEARCH, '');
  end;
  var FirstIn: string:= '';
  var LastIn: string:= '';
  var FirstBefore: string:= '';
  for var S: string in R.Snaps do
    if TPsSubject.Match(S, WITH_ETA) then
      if MatchLine(S, '^library-\S+\s+running .*stage=search') then
      begin
        LastIn:= S;
        if FirstIn = '' then
          FirstIn:= S;
      end
      else if (FirstBefore = '') and not TPsSubject.Match(S, 'stage=') then
        FirstBefore:= S;
  FRec.Add(ID_E1, R.ExitCode = 0, R.CallText);
  FRec.Add(ID_E2, FirstIn <> '', R.SummaryText);
  FRec.Add(ID_E3, LeftHours(FirstIn) >= LONG_ETA_HOURS, FirstIn);
  FRec.Add(ID_E4, TPsSubject.Match(LastIn, 'stage=search 6000/1404914 rows'), LastIn);
  FRec.Add(ID_E5, LeftHours(FirstBefore) >= LONG_ETA_HOURS, FirstBefore);
  FRec.Add(ID_E6, (LeftHours('eta=2026-11-20T10:00 (left 2h17m)') < LONG_ETA_HOURS) and (LeftHours('(left 59m00s)') = 0));
  var A: TPsAnswer:= TPsSubject.Ask(PWSH, FFx.Work, '', ['$ast = [Management.Automation.Language.Parser]::ParseFile(' + TPsSubject.Quote(TDLPaths.Repo(SCRIPT)) +
    ', [ref]$null, [ref]$null); ($ast.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq ''SearchRowsPerSec'' }).DefaultValue.SafeGetValue()'])[0];
  FRec.Add(ID_E7, StrToFloatDef(A.Item(0), NO_ETA, TFormatSettings.Invariant) >= BULK_ROWS_PER_SEC, A.Text);
end;

{ The old library holds 7000 files and the part-built one 2800, so a resumed run has 4200 to do. }
procedure TDLPz29ReparseLibrariesTest.CheckResume;
begin
  FFx.Put('libF\library-win32.sqlite', 'part-built');
  FFx.Put('libF\library-win32.sqlite.before-fresh', 'old library');
  TDirectory.CreateDirectory(FFx.P('resume'));
  TPsSubject.Ask(PWSH, FFx.Work, TDLPaths.Repo('tools\reparse-fresh-move.ps1'), ['Write-FreshMarker ' + TPsSubject.Quote(FFx.P('libF\library-win32.sqlite')) + ' ' +
    TPsSubject.Quote(FFx.P('resume'))]);
  TT2i.SetEnv(ENV_LIBDIR, FFx.P('libF').Replace('\', '\\'));
  TT2i.SetEnv(ENV_DBCOUNT, '2800');
  var R: TRun;
  try
    R:= RunScript('resume', [ALLOW_BUSY, '-Fresh', '-Platforms', 'win32']);
  finally
    TT2i.SetEnv(ENV_LIBDIR, '');
    TT2i.SetEnv(ENV_DBCOUNT, '');
  end;
  FRec.Add(ID_F1, (R.ExitCode = 0) and TPsSubject.Match(R.SummaryText, 'FRESH win32: resuming'), R.SummaryText);
  FRec.Add(ID_F2, MatchLine(R.SummaryText, '^library-win32 .*parsed 2/4200 '), R.SummaryText);
  FRec.Add(ID_F3, TPsSubject.Match(R.SummaryText, '2800 of 7000 files already built, 4200 left'), R.SummaryText);
end;

procedure TDLPz29ReparseLibrariesTest.CheckOldCopy;
const
  DRIVE_CHARS = 3;
  HIDDEN_DB = 'projH\_D-RAG\H.sqlite';
  VISIBLE_DB = 'projV\_D-RAG\V.sqlite';
  OLD_TEXT = 'hidden v1';
begin
  FFx.Put(HIDDEN_DB, OLD_TEXT);
  FFx.Put(HIDDEN_DB + '-wal', 'hidden wal');
  FFx.Put(VISIBLE_DB, 'visible v1');
  var HiddenDir: string:= FFx.P('projH\_D-RAG');
  TDirectory.SetAttributes(HiddenDir, [TFileAttribute.faDirectory, TFileAttribute.faHidden]);
  var OldDir: string:= FFx.P('oldG');
  var OldHidden: string:= TPath.Combine(OldDir, FFx.P(HIDDEN_DB).Substring(DRIVE_CHARS).Replace('\', '~'));
  var OldVisible: string:= TPath.Combine(OldDir, FFx.P(VISIBLE_DB).Substring(DRIVE_CHARS).Replace('\', '~'));
  var Walk: TPsAnswer:= TPsSubject.Ask(PWSH, FFx.Work, '', ['@(Get-ChildItem -LiteralPath ' + TPsSubject.Quote(FFx.Work) +
    ' -Recurse -Depth 6 -Filter H.sqlite -ErrorAction SilentlyContinue).Count'])[0];
  FRec.Add(ID_G0, Walk.Item(0) = '0', Walk.Text);
  var R: TRun:= RunScript('oldcopy', [ALLOW_BUSY, '-OldCopyDir', OldDir]);
  FRec.Add(ID_G1, R.ExitCode = 0, R.CallText);
  FRec.Add(ID_G2, TFile.Exists(OldHidden) and TFile.Exists(OldHidden + '-wal'), OldHidden);
  FRec.Add(ID_G3, TFile.Exists(OldVisible), OldVisible);
  FRec.Add(ID_G4, TPsSubject.Match(R.SummaryText, 'OLD COPY: 2 project database\(s\) copied'), R.SummaryText);
  TFile.WriteAllText(FFx.P(HIDDEN_DB), 'hidden v2 (re-parsed)', TEncoding.ASCII);
  R:= RunScript('oldcopy', [ALLOW_BUSY, '-OldCopyDir', OldDir]);
  FRec.Add(ID_G5, TFile.Exists(OldHidden) and (TFile.ReadAllText(OldHidden) = OLD_TEXT) and
    TPsSubject.Match(R.SummaryText, 'OLD COPY: 0 project database\(s\) copied to .*, 2 already there kept'), R.SummaryText);
end;

procedure TDLPz29ReparseLibrariesTest.CheckFailure;
begin
  var R: TRun:= RunScript('fail', [ALLOW_BUSY], 'win64');
  FRec.Add(ID_B1, R.ExitCode = 1, R.CallText);
  FRec.Add(ID_B2, (R.Calls <> nil) and (R.CallCount('^START (projects|catchup)') = 0), R.CallText);
  FRec.Add(ID_B3, R.CallCount('^END library win32') = 1, R.CallText);
  FRec.Add(ID_B4, TPsSubject.Match(R.LastLine, '^REPARSE FAILED: library-win64=7( |$)') and not MatchLine(R.SummaryText, '^REPARSE DONE$'), R.SummaryText);
end;

{ A copy of cmd.exe named drag-lint.exe, with `index` in its command line, looks like an engine at work. }
procedure TDLPz29ReparseLibrariesTest.CheckBusy;
begin
  var Fake: string:= FFx.P('busy\drag-lint.exe');
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Fake));
  TFile.Copy(TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\cmd.exe'), Fake, True);
  var Busy: TDLAsyncProcess:= TDLAsyncProcess.Start(Fake, ['index', '/c', 'ping', '-n', '600', '127.0.0.1'], FFx.Work);
  try
    var R: TRun:= RunScript('busy', []);
    FRec.Add(ID_C1, R.ExitCode = EXIT_REFUSED, R.CallText);
    FRec.Add(ID_C2, (R.Summary <> nil) and (R.Calls = nil), R.CallText);
    FRec.Add(ID_C3, R.FirstLine.StartsWith('REPARSE REFUSED'), R.SummaryText);
    R:= RunScript('busyok', [ALLOW_BUSY]);
    FRec.Add(ID_C4, (R.ExitCode = 0) and TPsSubject.Match(R.SummaryText, 'NOT ALONE'), R.SummaryText);
  finally
    Busy.Free;   { ends the copy and its child: the job of TDLAsyncProcess }
  end;
end;

procedure TDLPz29ReparseLibrariesTest.RunAll;
begin
  FFx.Put('stub-engine.bat', STUB_BAT.Replace(#13#10, #10).Replace(#10, #13#10) + #13#10);
  FStub:= FFx.P('stub-engine.bat');
  CheckAppendRace;
  CheckOrderControls;
  CheckHappyPath;
  CheckCommaList;
  CheckSearchEta;
  CheckResume;
  CheckOldCopy;
  CheckFailure;
  CheckBusy;
end;

procedure TDLPz29ReparseLibrariesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('pz29reparse');
  try
    RunAll;
  finally
    TT2i.SetEnv(ENV_CALLS, '');
    TT2i.SetEnv(ENV_FAIL, '');
    FreeAndNil(FFx);
  end;
end;

procedure TDLPz29ReparseLibrariesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPz29ReparseLibrariesTest.Pz29ReparseLibrariesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('Pz29ReparseLibrariesCheck', [ID_RACE, ID_C142, ID_CSERIAL, ID_A1, ID_A2, ID_A3, ID_A4, ID_A5, ID_A6, ID_A7, ID_A8, ID_A9, ID_D1, ID_D2, ID_E1, ID_E2,
    ID_E3, ID_E4, ID_E5, ID_E6, ID_E7, ID_F1, ID_F2, ID_F3, ID_G0, ID_G1, ID_G2, ID_G3, ID_G4, ID_G5, ID_B1, ID_B2, ID_B3, ID_B4, ID_C1, ID_C2, ID_C3, ID_C4]);
  TDUnitX.RegisterTestFixture(TDLPz29ReparseLibrariesTest);

end.
