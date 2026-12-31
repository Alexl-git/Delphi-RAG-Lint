unit DLT.Engine;

/// <summary>White-box route (PLAN-DTEST 3.1 route W): runs one drag-lint verb
/// IN-PROCESS through DRagLint.CLI.Run and returns its exit code, stdout and stderr
/// exactly as the CLI process would have written them.</summary>
/// <remarks>
/// <para>Three harness-side tricks keep every engine unit untouched:</para>
/// <para>1. Arguments: the CLI reads ParamStr / ParamCount, which the RTL re-parses from
/// GetCommandLineW on every call. The import slot of GetCommandLineW in the tester exe is
/// patched once to return the command line of the current Run.</para>
/// <para>2. Output: the engine's Output / ErrOutput drivers (DRagLint.Core.OutputEncoding)
/// and its raw GetStdHandle writers all end in WriteFile on the std handle. Run points
/// both the Text records and the process std handles at two temp files for the call, so
/// the captured bytes are the bytes a redirected CLI process writes (encoding included).</para>
/// <para>3. Exit code: the CLI's Run RETURNS the code the dpr assigns to ExitCode; Run
/// returns it too and restores System.ExitCode afterwards.</para>
/// <para>The tester is an in-process host (DRagLint.Core.ControlChannel.SetInProcessHost, set in this
/// unit's initialization): the in-process engine opens no control channel, so no `stop-now` /
/// `shutdown` of another session can reach it (1.66 TAILS166-D).</para>
/// <para>Not in-process safe (use DLT.Process): verbs that Halt (the self-test verbs
/// glob-selftest / ignore-selftest), anything about the control channel (none opens here),
/// verbs that read stdin (serve, lsp), and anything whose contract is the process itself (start-up cost,
/// exit on a closed pipe). Thread-safety: one Run at a time per process; a call from a
/// second thread raises EDLEngineBusy. Parallelism is by process (DUnitX shards).</para>
/// <para>Exe mode (DTEST-PARITY P4, GATE-B): with DLTESTER_ENGINE_MODE=exe, Run spawns the
/// black-box engine (TDLPaths.EngineExe: DLTESTER_ENGINE_EXE, else the tree's build) through
/// DLT.Process with the same argv, work dir and environment, and returns the same TDLRunResult.
/// The release battery runs exe mode; in-process stays the fast developer mode (owner Q5).
/// Every in-process Run is counted (InProcCount); every exe-mode Run is a DLT.Process spawn.</para>
/// </remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>What one in-process verb run produced.</summary>
  TDLRunResult = record
    /// <summary>The value the CLI's Run returned (= the process exit code of the same command).</summary>
    ExitCode: Integer;
    /// <summary>Everything written to stdout, decoded as UTF-8.</summary>
    StdOut: string;
    /// <summary>Everything written to stderr, decoded as UTF-8.</summary>
    StdErr: string;
    /// <summary>Wall time of the Run call in milliseconds.</summary>
    ElapsedMs: Int64;
    /// <summary>ClassName + ': ' + Message of an exception that escaped the CLI's Run, else ''.
    /// The CLI catches its own exceptions, so a non-empty value is itself a finding.</summary>
    Escaped: string;
    /// <summary>StdOut split into lines (CRLF or LF); never nil-dangerous: an empty output gives an empty array.</summary>
    /// <returns>The lines without terminators; a trailing empty line is dropped.</returns>
    function OutLines: TArray<string>;
    /// <summary>StdOut followed by StdErr, the shape of a `2&gt;&amp;1` capture.</summary>
    /// <returns>The two texts concatenated.</returns>
    function Both: string;
  end;

  /// <summary>Raised when Run is entered while another Run is in flight.</summary>
  EDLEngineBusy = class(Exception);

  /// <summary>Raised when DLTESTER_ENGINE_MODE holds an unknown value, or exe mode finds no engine exe.</summary>
  EDLEngineMode = class(Exception);

  /// <summary>How TDLEngine.Run reaches the engine.</summary>
  TDLEngineMode = (
    /// <summary>In this process (route W, the default).</summary>
    emInProc,
    /// <summary>A spawned drag-lint.exe (DLTESTER_ENGINE_MODE=exe).</summary>
    emExe);

  /// <summary>drag-lint verb runner: in-process (route W) or, in exe mode, a spawned engine.</summary>
  TDLEngine = class
  private
    class var FEngineHome: string;
    class function RunExe(const pArgs: array of string; const pWorkDir: string; pAllowCrash: Boolean): TDLRunResult;
  public
    /// <summary>Hard limit of one exe-mode engine call in ms; 0 = ENGINE_EXE_TIMEOUT_MS. A twin that must fail fast when the engine hangs sets it and restores 0 (TWINTIMEOUT 1.71).</summary>
    class var ExeTimeoutMs: Cardinal; // dl:ok mutable-global-variable@t171 -- REVIEWED 2026-12-18 TWINTIMEOUT: test seam, set and restored by the one twin that needs a short bound
    /// <summary>Points the in-process CLI at an engine folder: argv[0] of every following Run is
    /// pExe, so the CLI's ExtractFilePath(ParamStr(0))-based lookups (drag-lint.json, rules\,
    /// companion files) read that folder exactly as a spawned pExe would, not the tester's folder.</summary>
    /// <param name="pExe">Full path of the engine exe whose folder is the config home; '' restores
    /// the tester's own ParamStr(0).</param>
    /// <remarks>Process-wide; set it before Run, not during. Not thread-safe (one Run at a time).</remarks>
    class procedure SetEngineHome(const pExe: string);
    /// <summary>The argv[0] Run uses now.</summary>
    /// <returns>The path given to SetEngineHome, else the tester's ParamStr(0).</returns>
    class function EngineHome: string;
    /// <summary>Runs `drag-lint &lt;pArgs...&gt;` in this process, or in exe mode as a child process.</summary>
    /// <param name="pArgs">The verb and its arguments, unquoted (as a PowerShell `&amp; $Exe @args` call
    /// would pass them). An argument may contain spaces but not a double quote, and may not be
    /// empty -- the Delphi RTL's ParamStr cannot carry either, in or out of process.</param>
    /// <param name="pWorkDir">Current directory for the call ('' = keep); restored afterwards.
    /// Tests pass a scratch dir so no drag-lint.json above the cwd is picked up.</param>
    /// <returns>Exit code, captured stdout / stderr, elapsed time. In exe mode a child killed at
    /// the ENGINE_EXE_TIMEOUT_MS limit gives ExitCode -1 and an Escaped text naming the timeout.</returns>
    /// <exception cref="EArgumentException">An argument is empty or contains a double quote (both modes).</exception>
    /// <exception cref="EDLEngineBusy">In-process only: another Run is in flight.</exception>
    /// <exception cref="EDLEngineMode">DLTESTER_ENGINE_MODE is unknown, or exe mode finds no engine exe.</exception>
    /// <exception cref="EDirectoryNotFoundException">pWorkDir is given and does not exist (both modes).</exception>
    /// <param name="pAllowCrash">False (default): a lint / lint-all / query run that crashed (stderr FATAL:, or --json output that is not JSON) FAILS the test (TDLCrashGuard, FATALGUARD25); True for a test whose subject is the crash.</param>
    class function Run(const pArgs: array of string; const pWorkDir: string = ''; pAllowCrash: Boolean = False): TDLRunResult;
    /// <summary>Run that stays in this process in every engine mode: for a test whose subject IS the in-process engine (its rule
    /// cache, its engine home, its missing control channel), which a spawned engine cannot show.</summary>
    /// <param name="pArgs">As Run.</param>
    /// <param name="pWorkDir">As Run.</param>
    /// <returns>As Run, in-process.</returns>
    /// <exception cref="EArgumentException">An argument is empty or contains a double quote.</exception>
    /// <exception cref="EDLEngineBusy">Another in-process run is in flight.</exception>
    /// <exception cref="EDirectoryNotFoundException">pWorkDir is given and does not exist.</exception>
    /// <remarks>P4 counts it as an in-process run: never use it in a twin whose PARITY row says exe.</remarks>
    /// <param name="pAllowCrash">As Run.</param>
    class function RunInProc(const pArgs: array of string; const pWorkDir: string = ''; pAllowCrash: Boolean = False): TDLRunResult;
    /// <summary>The mode Run uses now, read from DLTESTER_ENGINE_MODE on every call.</summary>
    /// <returns>emInProc for '' or 'inproc', emExe for 'exe' (case-insensitive).</returns>
    /// <exception cref="EDLEngineMode">Any other value: a typo must not silently run in-process.</exception>
    class function Mode: TDLEngineMode;
    /// <summary>The mode as written in results.tsv's RUN-START line.</summary>
    /// <returns>'inproc' or 'exe'.</returns>
    /// <exception cref="EDLEngineMode">As for Mode.</exception>
    class function ModeText: string;
    /// <summary>How many in-process Runs this process has made (exe-mode Runs are not counted
    /// here; they are DLT.Process spawns). Monotonic; the results logger takes a per-test delta.</summary>
    /// <returns>The running count.</returns>
    class function InProcCount: Int64;
    /// <summary>The command line Run hands the CLI for pArgs.</summary>
    /// <param name="pArgs">As for Run.</param>
    /// <returns>'"&lt;exe&gt;" arg1 "arg 2" ...'.</returns>
    /// <exception cref="EArgumentException">As for Run.</exception>
    class function CommandLineFor(const pArgs: array of string): string;
    /// <summary>True once the GetCommandLineW import slot is patched (first Run).</summary>
    /// <returns>Whether ParamStr is redirectable in this process.</returns>
    class function ArgsHookInstalled: Boolean;
    /// <summary>The rule ids the per-area rule-disable hook switches off (ABSCTRL26), read from DLTESTER_RULES_OFF on every call.</summary>
    /// <returns>The comma-separated ids, '' when the hook is off.</returns>
    /// <remarks>Test seam for "an absence check needs a positive control": run an area with the rule(s) it tests listed here; every
    /// lint / lint-all call then gets `--disable ids`, so an area whose absence assertions are paired with a control must go RED, and
    /// one that stays green is vacuous. Unset in every normal run. Map: tests\dltester\parity\absence-controls.tsv.</remarks>
    class function RulesOff: string;
    /// <summary>pArgs as the engine will get them: for lint / lint-all with RulesOff set, `--disable ids` appended (merged into an existing --disable value).</summary>
    /// <param name="pArgs">As for Run.</param>
    /// <returns>pArgs unchanged when the hook is off, the verb is not lint / lint-all, or pArgs is empty.</returns>
    class function WithRulesOff(const pArgs: array of string): TArray<string>;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.Diagnostics,
  System.IOUtils,
  System.SyncObjs,
  DLT.WorkDir,
  DLT.Paths,
  DLT.Process,
  DRagLint.CLI,
  DRagLint.Core.ControlChannel,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Preprocess.Types,
  DRagLint.Lint.QueryRules;

type
  TGetCommandLineW = function: PWideChar; stdcall;
  TGetModuleFileNameW = function(pModule: HMODULE; pBuf: PWideChar; pSize: DWORD): DWORD; stdcall;

const
  ENGINE_MODE_VAR = 'DLTESTER_ENGINE_MODE';
  MODE_INPROC = 'inproc';
  MODE_EXE = 'exe';
  { One exe-mode verb may index a whole fixture tree; in-process has no limit at all. }
  ENGINE_EXE_TIMEOUT_MS = 30 * 60 * 1000;

var
  GRealGetCommandLineW: TGetCommandLineW;
  GRealGetModuleFileNameW: TGetModuleFileNameW;
  GModuleFileOverride : string;
  GFakeCommandLine    : string;
  GHookInstalled      : Boolean;
  GHookTried          : Boolean;
  GBusy               : Integer;
  GInProcCount        : Int64;

function HookedGetCommandLineW: PWideChar; stdcall;
begin
  Result:= if GFakeCommandLine <> '' then PWideChar(GFakeCommandLine) else GRealGetCommandLineW;
end;

{ Delphi's ParamStr(0) is GetModuleFileName(0), NOT argv[0] of the command line, so redirecting
  the command line alone leaves the CLI's ExtractFilePath(ParamStr(0)) engine home at the tester's
  folder. While an engine home is set, the exe's own module name is answered with it. }
function HookedGetModuleFileNameW(pModule: HMODULE; pBuf: PWideChar; pSize: DWORD): DWORD; stdcall;
begin
  if (pModule = 0) and (GModuleFileOverride <> '') and (pSize > 0) then
  begin
    Result:= Length(GModuleFileOverride);
    if Result >= pSize then Result:= pSize - 1;
    Move(PWideChar(GModuleFileOverride)^, pBuf^, Result * SizeOf(WideChar));
    pBuf[Result]:= #0;
  end
  else
    Result:= GRealGetModuleFileNameW(pModule, pBuf, pSize);
end;

{ Rewrites every import slot of pModule that holds pOld to pNew; returns how many. }
function PatchImportSlots(pModule: HMODULE; pOld, pNew: Pointer): Integer;
var
  Dos    : PImageDosHeader;
  Nt     : PImageNtHeaders;
  Imp    : PImageImportDescriptor;
  Slot   : PNativeUInt;
  OldProt: DWORD;
begin
  Result:= 0;
  Dos:= PImageDosHeader(pModule);
  Nt:= PImageNtHeaders(PByte(pModule) + Dos._lfanew);
  if Nt.OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT].VirtualAddress = 0 then Exit;
  Imp:= PImageImportDescriptor(PByte(pModule) + Nt.OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT].VirtualAddress);
  while Imp.Name <> 0 do
  begin
    Slot:= PNativeUInt(PByte(pModule) + Imp.FirstThunk);
    while Slot^ <> 0 do
    begin
      if Pointer(Slot^) = pOld then
      begin
        if VirtualProtect(Slot, SizeOf(NativeUInt), PAGE_READWRITE, OldProt) then
        begin
          Slot^:= NativeUInt(pNew);
          VirtualProtect(Slot, SizeOf(NativeUInt), OldProt, OldProt);
          Inc(Result);
        end;
      end;
      Inc(Slot);
    end;
    Inc(Imp);
  end;
end;

procedure EnsureArgsHook;
begin
  if GHookTried then Exit;
  GHookTried:= True;
  @GRealGetCommandLineW:= GetProcAddress(GetModuleHandle(kernel32), 'GetCommandLineW');
  if not Assigned(GRealGetCommandLineW) then Exit;
  GHookInstalled:= PatchImportSlots(HInstance, @GRealGetCommandLineW, @HookedGetCommandLineW) > 0;
  @GRealGetModuleFileNameW:= GetProcAddress(GetModuleHandle(kernel32), 'GetModuleFileNameW');
  if Assigned(GRealGetModuleFileNameW) then
    PatchImportSlots(HInstance, @GRealGetModuleFileNameW, @HookedGetModuleFileNameW);
end;

{ Opens a std Text record the way the RTL's first write would, so swapping its
  Handle below is not undone by a lazy open later (same as OutputEncoding.EnsureOpen). }
procedure EnsureTextOpen(var pText: Text);
begin
  if TTextRec(pText).Mode <> fmOutput then
  begin
    TTextRec(pText).Flags:= tfCRLF * Byte(DefaultTextLineBreakStyle);
    Rewrite(pText);
  end;
end;

function OpenCapture(const pPath: string): THandle;
var
  Sa: TSecurityAttributes;
begin
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True; { a child the verb spawns writes to the same capture }
  Result:= CreateFile(PChar(pPath), GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @Sa,
    CREATE_ALWAYS, FILE_ATTRIBUTE_TEMPORARY, 0);
  if Result = INVALID_HANDLE_VALUE then RaiseLastOSError;
end;

function ReadCapture(const pPath: string): string;
begin
  Result:= TDLWorkDir.ReadShared(pPath);
  { A capture still held open by a straggler child stays in TEMP; the text was read. }
  Winapi.Windows.DeleteFile(PChar(pPath));
end;

{ TDLRunResult }

function TDLRunResult.OutLines: TArray<string>;
begin
  Result:= StdOut.Replace(#13#10, #10).Split([#10]);
  if (Length(Result) > 0) and (Result[High(Result)] = '') then SetLength(Result, Length(Result) - 1);
end;

function TDLRunResult.Both: string;
begin
  Result:= StdOut + StdErr;
end;

{ TDLEngine }

class procedure TDLEngine.SetEngineHome(const pExe: string);
begin
  EnsureArgsHook;
  FEngineHome:= pExe;
  GModuleFileOverride:= pExe;
end;

class function TDLEngine.EngineHome: string;
begin
  Result:= (if FEngineHome <> '' then FEngineHome else ParamStr(0));
end;

class function TDLEngine.CommandLineFor(const pArgs: array of string): string;
begin
  Result:= '"' + EngineHome + '"';
  for var A: string in pArgs do
  begin
    if A = '' then raise EArgumentException.Create('DLT.Engine: an empty argument cannot be passed through ParamStr');
    if A.Contains('"') then raise EArgumentException.Create('DLT.Engine: an argument with a double quote cannot be passed through ParamStr: ' + A);
    var NeedsQuotes: Boolean:= False;
    for var C: Char in A do
      if C <= ' ' then NeedsQuotes:= True;
    Result:= Result + ' ' + (if NeedsQuotes then '"' + A + '"' else A);
  end;
end;

class function TDLEngine.ArgsHookInstalled: Boolean;
begin
  EnsureArgsHook;
  Result:= GHookInstalled;
end;

class function TDLEngine.Mode: TDLEngineMode;
begin
  var V: string:= GetEnvironmentVariable(ENGINE_MODE_VAR).Trim;
  if (V = '') or SameText(V, MODE_INPROC) then Exit(emInProc);
  if SameText(V, MODE_EXE) then Exit(emExe);
  raise EDLEngineMode.CreateFmt('DLT.Engine: %s=%s is not %s or %s', [ENGINE_MODE_VAR, V, MODE_INPROC, MODE_EXE]);
end;

class function TDLEngine.ModeText: string;
begin
  Result:= if Mode = emExe then MODE_EXE else MODE_INPROC;
end;

class function TDLEngine.InProcCount: Int64;
begin
  Result:= TInterlocked.Read(GInProcCount);
end;

class function TDLEngine.RulesOff: string;
begin
  Result:= TDLProcess.RulesOff;
end;

class function TDLEngine.WithRulesOff(const pArgs: array of string): TArray<string>;
begin
  Result:= TDLProcess.WithRulesOff(pArgs);
end;

class function TDLEngine.RunExe(const pArgs: array of string; const pWorkDir: string; pAllowCrash: Boolean): TDLRunResult;
begin
  Result:= Default(TDLRunResult);
  CommandLineFor(pArgs); { the same argument rules as in-process: a twin must not pass in one mode only }
  if (pWorkDir <> '') and not TDirectory.Exists(pWorkDir) then
    raise EDirectoryNotFoundException.Create('DLT.Engine: work dir not found: ' + pWorkDir);
  var Exe: string:= TDLPaths.EngineExe;
  if Exe = '' then
    raise EDLEngineMode.Create('DLT.Engine: exe mode found no engine (set DLTESTER_ENGINE_EXE or build src\cli)');
  var Limit: Cardinal:= if ExeTimeoutMs = 0 then ENGINE_EXE_TIMEOUT_MS else ExeTimeoutMs;
  var P: TDLProcResult:= TDLProcess.Run(Exe, pArgs, pWorkDir, Limit, pAllowCrash);
  Result.ExitCode:= P.ExitCode;
  Result.StdOut:= P.StdOut;
  Result.StdErr:= P.StdErr;
  Result.ElapsedMs:= P.ElapsedMs;
  if P.TimedOut then
    Result.Escaped:= Format('DLT.Engine: exe mode killed %s after %d ms', [ExtractFileName(Exe), Limit]);
end;

class function TDLEngine.Run(const pArgs: array of string; const pWorkDir: string; pAllowCrash: Boolean): TDLRunResult;
begin
  Result:= if Mode = emExe then RunExe(pArgs, pWorkDir, pAllowCrash) else RunInProc(pArgs, pWorkDir, pAllowCrash);
end;

class function TDLEngine.RunInProc(const pArgs: array of string; const pWorkDir: string; pAllowCrash: Boolean): TDLRunResult;
var
  OutPath, ErrPath: string;
  HOut, HErr, HIn : THandle;
  OldOut, OldErr  : THandle;
  OldStdOut, OldStdErr, OldStdIn: THandle;
  OldCwd          : string;
  OldExitCode     : Integer;
  Sw              : TStopwatch;
begin
  Result:= Default(TDLRunResult);
  var CmdLine: string:= CommandLineFor(TDLProcess.WithRulesBefore28(WithRulesOff(pArgs)));
  if TInterlocked.CompareExchange(GBusy, 1, 0) <> 0 then
    raise EDLEngineBusy.Create('DLT.Engine: Run re-entered while another Run is in flight');
  try
    EnsureArgsHook;
    if not GHookInstalled then
      raise EDLEngineBusy.Create('DLT.Engine: the GetCommandLineW import slot was not found; ParamStr cannot be redirected');
    var Tag: string:= Format('dltester-%d-%s', [GetCurrentProcessId, TDLWorkDir.UniqueTag]);
    OutPath:= TPath.Combine(TDLWorkDir.Root, Tag + '.out');
    ErrPath:= TPath.Combine(TDLWorkDir.Root, Tag + '.err');
    EnsureTextOpen(Output);
    EnsureTextOpen(ErrOutput);
    Flush(Output);
    Flush(ErrOutput);
    HOut:= OpenCapture(OutPath);
    HErr:= OpenCapture(ErrPath);
    HIn:= CreateFile('NUL', GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
    OldOut:= TTextRec(Output).Handle;
    OldErr:= TTextRec(ErrOutput).Handle;
    OldStdOut:= GetStdHandle(STD_OUTPUT_HANDLE);
    OldStdErr:= GetStdHandle(STD_ERROR_HANDLE);
    OldStdIn:= GetStdHandle(STD_INPUT_HANDLE);
    OldCwd:= GetCurrentDir;
    OldExitCode:= System.ExitCode;
    try
      TTextRec(Output).Handle:= HOut;
      TTextRec(ErrOutput).Handle:= HErr;
      SetStdHandle(STD_OUTPUT_HANDLE, HOut);
      SetStdHandle(STD_ERROR_HANDLE, HErr);
      if HIn <> INVALID_HANDLE_VALUE then SetStdHandle(STD_INPUT_HANDLE, HIn);
      if (pWorkDir <> '') and not SetCurrentDir(pWorkDir) then
        raise EDirectoryNotFoundException.Create('DLT.Engine: work dir not found: ' + pWorkDir);
      GFakeCommandLine:= CmdLine;
      TInterlocked.Increment(GInProcCount);
      { The CLI dpr's two lines before Run (drag-lint.dpr): one number format. }
      FormatSettings.DecimalSeparator:= '.';  // dl:ok global-formatsettings-modified@b707 -- REVIEWED 2026-12-02 DTEST0: the in-process twin of drag-lint.dpr's own first statement; the engine prints through the global
      FormatSettings.ThousandSeparator:= ',';  // dl:ok global-formatsettings-modified@5da9 -- REVIEWED 2026-12-02 DTEST0: the in-process twin of drag-lint.dpr's own second statement
      { A new process parses without preprocessing until its verb asks for it; `index` or `lint` of an earlier run must not decide for this one. }
      TAstParseCache.SetPreprocess(False, Default(TDefineProfile));
      Sw:= TStopwatch.StartNew;
      { PREVIEWJSON24: a fix's proof step spawns the engine exe; in this process ParamStr(0) is the tester, so name the engine }
      var OldEngineEnv: string:= GetEnvironmentVariable('DRAGLINT_EXE');
      if (OldEngineEnv = '') and (TDLPaths.EngineExe <> '') then SetEnvironmentVariable('DRAGLINT_EXE', PChar(TDLPaths.EngineExe));
      try
        try
          Result.ExitCode:= DRagLint.CLI.Run;
        except
          on E: Exception do
          begin
            Result.ExitCode:= -1;
            Result.Escaped:= E.ClassName + ': ' + E.Message;
          end;
        end;
      finally
        if OldEngineEnv = '' then SetEnvironmentVariable('DRAGLINT_EXE', nil);
      end;
      Result.ElapsedMs:= Sw.ElapsedMilliseconds;
    finally
      GFakeCommandLine:= '';
      Flush(Output);
      Flush(ErrOutput);
      TTextRec(Output).Handle:= OldOut;
      TTextRec(ErrOutput).Handle:= OldErr;
      SetStdHandle(STD_OUTPUT_HANDLE, OldStdOut);
      SetStdHandle(STD_ERROR_HANDLE, OldStdErr);
      SetStdHandle(STD_INPUT_HANDLE, OldStdIn);
      SetCurrentDir(OldCwd);  // dl:ok ignored-must-use-result@aae9 -- REVIEWED 2026-12-02 DTEST0: restores the tester's own cwd in a finally; it existed a moment ago and a raise here would mask the verb result
      System.ExitCode:= OldExitCode;
      CloseHandle(HOut);
      CloseHandle(HErr);
      if HIn <> INVALID_HANDLE_VALUE then CloseHandle(HIn);
    end;
    Result.StdOut:= TDLProcess.WithRulesJoined(pArgs, ReadCapture(OutPath));
    Result.StdErr:= ReadCapture(ErrPath);
  finally
    TInterlocked.Exchange(GBusy, 0);
  end;
  if not pAllowCrash and (Result.Escaped = '') then TDLCrashGuard.Verify(pArgs, Result.ExitCode, Result.StdOut, Result.StdErr);
end;

initialization
  { The warm start the harness exists for: compiled rule queries survive from one
    in-process lint to the next (DRagLint.Lint.QueryRules, ENG-START). }
  TQueryRuleLoader.ShareCompiled:= True;
  { 1.66 TAILS166-D: no control channel in the tester. One opened by an in-process index carried the
    TESTER's pid, so a stop-now from any session (stage-engine.ps1 sends one on every deploy) ended the
    index with Halt(4) -- and with it the whole run, silently (DLT.Hyg.StandDown). }
  SetInProcessHost;

end.
