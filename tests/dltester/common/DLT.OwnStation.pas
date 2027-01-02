unit DLT.OwnStation;

/// <summary>Runs the tester in a window station that is not the owner's: other global atom table, other desktops, nothing on his screen (INTPS26, 2.6).</summary>
/// <remarks>With <c>--own-station</c> on the command line, or DLTESTER_OWN_STATION=1 in the environment (for a caller that cannot change the
/// command line), the exe starts itself again in a new station, passes its standard handles on, waits, and ends with the exit code of that
/// second process. A window station has to be chosen when a process starts, before user32 connects, hence the second process. Windows lets
/// only an administrator name a station; an unnamed one is one per logon session, so testers that run at the same time share it. It goes away
/// with its last process and takes every atom a killed program left with it. It is not interactive: no window there is on a
/// screen or gets the focus, so a test about that runs itself on a hidden desktop of the interactive station (HiddenWhenNeeded).</remarks>

interface

uses
  DLB.TestXml;

type
  /// <summary>Command-line entry and helpers of the own window station.</summary>
  TDLOwnStation = class
  public
    /// <summary>The switch that moves the tester to a station of its own.</summary>
    const SWITCH = '--own-station';
    /// <summary>Restarts the tester in a new station when the command line or the environment asks for it (call first in the dpr).</summary>
    /// <param name="pExitCode">Exit code of the second process; EXIT_NO_STATION when it could not be started.</param>
    /// <returns>True when the run happened in the second process (the caller must exit at once).</returns>
    class function HandleCommandLine(out pExitCode: Integer): Boolean; static;
    /// <summary>The skip text for a test that cannot work outside the interactive station.</summary>
    /// <param name="pNeed">What the test needs, e.g. 'the keyboard focus'.</param>
    /// <param name="pWhy">The text, starting with SKIP; '' on the interactive station.</param>
    /// <returns>True when the test has to be skipped.</returns>
    class function Lacks(const pNeed: string; out pWhy: string): Boolean; static;
    /// <summary>Runs one test of this exe in a station of its own when the caller is on the interactive one.</summary>
    /// <param name="pTest">Full name: unit, class and method.</param>
    /// <returns>True when it ran there and passed: the caller has nothing left to do. False = already in an own station, run the body.</returns>
    /// <exception cref="ETestFailure">The test failed, was skipped or did not run there.</exception>
    class function Delegated(const pTest: string): Boolean; static;
    /// <summary>Runs tests of this exe on a hidden desktop of the interactive station: a WebView2 page follows its window there and a window can get the
    /// focus, and nobody sees it. For a test that Lacks the screen in the station of its own.</summary>
    /// <param name="pRun">Full name of a class, a test or a case, as for --run.</param>
    /// <returns>Every case with its verdict; at least one.</returns>
    /// <exception cref="ETestFailure">The second process did not end in time, wrote no complete result, or ran no test.</exception>
    /// <exception cref="EOSError">There is no interactive station (a service session) or no desktop could be made.</exception>
    class function OnHiddenDesktop(const pRun: string): TArray<TDLBTestCase>; static;
    /// <summary>Runs one case through OnHiddenDesktop and takes over its verdict.</summary>
    /// <param name="pTest">Full name of the case.</param>
    /// <returns>True when it ran there and passed; False = the caller is on the interactive station, run the body.</returns>
    /// <exception cref="ETestFailure">It failed or was skipped there.</exception>
    class function HiddenWhenNeeded(const pTest: string): Boolean; static;
  end;

const
  /// <summary>Exit code of the tester when the station, its desktop or the second process could not be made.</summary>
  EXIT_NO_STATION = 4;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.Beeps,
  DLT.GuiStop,
  DLT.Process,
  DLT.RunLogger,
  DLT.Temp;

const
  ENV_NAME = 'DLTESTER_OWN_STATION';
  RESULTS_ENV = 'DLTESTER_RESULTS';
  DESKTOP_NAME = 'Default';
  INTERACTIVE = 'WinSta0';
  HIDDEN_MS = 1_200_000; { a tester start, a compile and five WebView2 pages took 45 s with the processors full }
  DELEGATED_MS = 300_000;
  NAME_CHARS = 256;
  WINSTA_ALL_ACCESS = $37F; // winuser.h; not in Winapi.Windows

{ The command line of the second process: this one without the switch. }
function OwnCommandLine: string;
begin
  var Parts: TArray<string> := [];
  for var I: Integer := 0 to ParamCount do
    if not SameText(ParamStr(I), TDLOwnStation.SWITCH) then
      Parts := Parts + [TDLProcess.QuoteArg(ParamStr(I))];
  Result := string.Join(' ', Parts);
end;

function Asked: Boolean;
begin
  Result := GetEnvironmentVariable(ENV_NAME) = '1';
  for var I: Integer := 1 to ParamCount do
    Result := Result or SameText(ParamStr(I), TDLOwnStation.SWITCH);
end;

{ Makes the desktop inside the station; a desktop is created in the station of the calling process, so that is switched for one call. }
function MakeDesktop(pStation: HWINSTA; const pName: string = DESKTOP_NAME): HDESK;  // dl:ok default-parameter@0000 -- REVIEWED 2026-12-27 TESTS311: the station of its own has the one desktop every program expects
begin
  var Home: HWINSTA := GetProcessWindowStation;
  Win32Check(SetProcessWindowStation(pStation));
  try
    Result := CreateDesktop(PChar(pName), nil, nil, 0, GENERIC_ALL, nil);
    if Result = 0 then
      RaiseLastOSError;
  finally
    SetProcessWindowStation(Home);
  end;
end;

{ Starts the second process on pDesktop, waits for it and returns its exit code. }
function RunOn(const pDesktop: string): Integer;
var
  Si: TStartupInfo;
  Child: TProcessInformation;
  Code: DWORD;
begin
  Si := Default(TStartupInfo);
  Si.cb := SizeOf(Si);
  Si.lpDesktop := PChar(pDesktop);
  Si.dwFlags := STARTF_USESTDHANDLES;
  Si.hStdInput := GetStdHandle(STD_INPUT_HANDLE);
  Si.hStdOutput := GetStdHandle(STD_OUTPUT_HANDLE);
  Si.hStdError := GetStdHandle(STD_ERROR_HANDLE);
  for var H: THandle in [Si.hStdInput, Si.hStdOutput, Si.hStdError] do
    SetHandleInformation(H, HANDLE_FLAG_INHERIT, HANDLE_FLAG_INHERIT);
  var Cmd: string := OwnCommandLine;
  UniqueString(Cmd);
  Win32Check(CreateProcess(PChar(ParamStr(0)), PChar(Cmd), nil, nil, True, 0, nil, nil, Si, Child));
  try
    WaitForSingleObject(Child.hProcess, INFINITE);
    Win32Check(GetExitCodeProcess(Child.hProcess, Code));
    Result := Integer(Code);
  finally
    CloseHandle(Child.hThread);
    CloseHandle(Child.hProcess);
  end;
end;

class function TDLOwnStation.HandleCommandLine(out pExitCode: Integer): Boolean;
var
  Name: array[0..NAME_CHARS - 1] of Char;
  Needed: DWORD;
begin
  pExitCode := 0;
  Result := Asked;
  if not Result then
    Exit;
  SetEnvironmentVariable(ENV_NAME, nil); // the second process and every tester a test starts stay where they are
  { a unit may have begun a run: the second process would work inside its folder, and this one deletes that at its end, with the folders of red tests }
  TDLTemp.EndRun;
  try
    var Station: HWINSTA := CreateWindowStation(nil, 0, WINSTA_ALL_ACCESS or MAXIMUM_ALLOWED, nil);
    if Station = 0 then
      RaiseLastOSError;
    try
      Win32Check(GetUserObjectInformation(Station, UOI_NAME, @Name, SizeOf(Name), Needed));
      var Desktop: HDESK := MakeDesktop(Station);
      try
        pExitCode := RunOn(string(PChar(@Name)) + '\' + DESKTOP_NAME);
      finally
        CloseDesktop(Desktop);
      end;
    finally
      CloseWindowStation(Station);
    end;
  except
    on E: EOSError do
    begin
      System.Writeln(ErrOutput, 'DLTester: FATAL no window station of its own: ', E.Message);
      pExitCode := EXIT_NO_STATION;
    end;
  end;
end;

class function TDLOwnStation.Lacks(const pNeed: string; out pWhy: string): Boolean;
begin
  Result := not TDLGuiStop.Interactive;
  pWhy := if Result then 'SKIP: this window station is not interactive (' + SWITCH + '), the test needs ' + pNeed else '';
end;

class function TDLOwnStation.Delegated(const pTest: string): Boolean;
begin
  Result := TDLGuiStop.Interactive;
  if not Result then
    Exit;
  var Results: string := GetEnvironmentVariable(RESULTS_ENV);
  var Dir: string := TDLTemp.NewTestDir('OwnStation', 'delegated');
  TDirectory.CreateDirectory(Dir);
  SetEnvironmentVariable(RESULTS_ENV, PChar(TPath.Combine(Dir, 'results.tsv'))); // the row of this test is the caller's
  try
    var Run: TDLProcResult := TDLProcess.Run(ParamStr(0), [SWITCH, '--exitbehavior:Continue', '--run:' + pTest], Dir, DELEGATED_MS);
    for var Line: string in Run.Both.Split([#10]) do
      if Line.Contains('DLT.Note:') then
        System.Writeln(ErrOutput, Line.TrimRight);
    Assert.IsTrue((Run.ExitCode = 0) and Run.Both.Contains('Tests Found   : 1') and not Run.Both.Contains(DLT_SKIP_PREFIX), pTest + ' in a window station of its own: ' + Run.Both);
  finally
    SetEnvironmentVariable(RESULTS_ENV, if Results = '' then nil else PChar(Results));
  end;
end;

class function TDLOwnStation.OnHiddenDesktop(const pRun: string): TArray<TDLBTestCase>;
begin
  var Station: HWINSTA := OpenWindowStation(INTERACTIVE, False, WINSTA_ALL_ACCESS);
  if Station = 0 then
    RaiseLastOSError;
  try
    var Name: string := Format('dltester-%d-%d', [GetCurrentProcessId, GetTickCount]);
    var Desktop: HDESK := MakeDesktop(Station, Name);
    try
      var Dir: string := TDLTemp.NewTestDir('OwnStation', 'hidden');
      TDirectory.CreateDirectory(Dir);
      var Xml: string := TPath.Combine(Dir, 'r.xml');
      var Results: string := GetEnvironmentVariable(RESULTS_ENV);
      SetEnvironmentVariable(RESULTS_ENV, PChar(TPath.Combine(Dir, 'results.tsv'))); // the rows of these tests are the caller's
      var Before: string := TDLProcess.UseDesktop(INTERACTIVE + '\' + Name);
      var Run: TDLProcResult;
      try
        Run := TDLProcess.Run(ParamStr(0), ['--exitbehavior:Continue', '--xml:' + Xml, '--run:' + pRun], Dir, HIDDEN_MS);
      finally
        TDLProcess.UseDesktop(Before);
        SetEnvironmentVariable(RESULTS_ENV, if Results = '' then nil else PChar(Results));
      end;
      if Run.StdErr.Contains(ATOMS_NOT_RUN) then
        TDLGuiStop.NoteNotRun;
      for var Line: string in Run.StdErr.Split([#10]) do
        if Line.StartsWith(BEEP_PREFIX) then
          System.Writeln(ErrOutput, Line.TrimRight);
      var Text: string := if TFile.Exists(Xml) then TFile.ReadAllText(Xml, TEncoding.UTF8) else '';
      Assert.IsTrue(not Run.TimedOut and TDLBTestXml.Complete(Text), pRun + ' on a hidden desktop wrote no complete result: ' + Run.Both);
      Result := TDLBTestXml.Cases(Text, Run.StdErr);
      Assert.IsTrue(Length(Result) > 0, pRun + ' selects no test: ' + Run.Both);
    finally
      CloseDesktop(Desktop);
    end;
  finally
    CloseWindowStation(Station);
  end;
end;

class function TDLOwnStation.HiddenWhenNeeded(const pTest: string): Boolean;
begin
  Result := not TDLGuiStop.Interactive;
  if not Result then
    Exit;
  var Cases: TArray<TDLBTestCase> := OnHiddenDesktop(pTest);
  Assert.AreEqual(1, Integer(Length(Cases)), pTest + ' names more than one case');
  Assert.IsTrue(Cases[0].Verdict = tvPass, pTest + ' on a hidden desktop: ' + Cases[0].Outcome + ' ' + Cases[0].Text);
end;

end.
