unit DLT.SelfTest.Companions;

/// <summary>What lets the 64-bit tester judge the 32-bit engine, and what it borrows from the tree: DLLs of the right width, a shared file, a built program of the right version; and the clean-up process that has no console.</summary>
/// <remarks>TESTER314. The 32-bit programs are those of Windows (SysWOW64), so the tests need no 32-bit engine. Category selftest.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TDLCompanions and TDLTemp's exit cleaner.</summary>
  [TestFixture]
  [Category('selftest')]
  TDLCompanionCases = class
  public
    /// <summary>The width of a program is read from its file; a text file and a missing one are not 32-bit.</summary>
    [Test] procedure WidthIsReadFromTheFile;
    /// <summary>For a 32-bit engine the DLLs beside the tester are used, for a 64-bit one those beside the engine.</summary>
    [Test] procedure DllsFitTheTester;
    /// <summary>A 32-bit child gets the x86 half of the private Firebird, a 64-bit child the root; the tester keeps its own values. Control: a root without the x86 engine changes nothing.</summary>
    [Test] procedure ChildGetsItsFirebird;
    /// <summary>A program that is started while FIREBIRD names a private Firebird waits for the turn, however old the copy is. Control: without it there is no turn.</summary>
    [Test] procedure ProgramWithAFirebirdTakesTheTurn;
    /// <summary>No area makes a private Firebird of its own: only TDLFbScratch.Embed knows what the 32-bit engine needs. Control: DLT.FbScratch itself is found.</summary>
    [Test] procedure OneUnitMakesTheFirebird;
    /// <summary>A file that is held for a moment is copied; a held target with the same bytes is left; one held for longer, a held target with other bytes, and one that is not there, is an error that names it.</summary>
    [Test] procedure HeldFileIsCopiedOrNamed;
    /// <summary>Only a program that prints the version of this tree counts; an older one, a longer number and one that does not know --version do not.</summary>
    [Test] procedure OldProgramIsNotUsed;
    /// <summary>The exit cleaner has no console: when it cannot delete, it ends by itself, and the folder keeps its marker for the next sweep. Control: without the held file the folder goes.</summary>
    [Test] procedure CleanerWithoutConsole;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DLT.Companions,
  DLT.FbTurn,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  FIXTURE = 'companions';
  CHILD_MS = 60_000;
  CLEANER_MS = 180_000;

function Windows32(const pName: string): string;
begin
  Result:= TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'SysWOW64\' + pName);
end;

function Windows64(const pName: string): string;
begin
  Result:= TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\' + pName);
end;

procedure TDLCompanionCases.WidthIsReadFromTheFile;
begin
  Assert.IsTrue(TDLCompanions.Is32Bit(Windows32('cmd.exe')), 'SysWOW64');
  Assert.IsFalse(TDLCompanions.Is32Bit(Windows64('cmd.exe')), 'System32');
  var Text: string:= TPath.Combine(TDLTemp.NewTestDir(FIXTURE, 'width'), 'a.exe');
  TFile.WriteAllText(Text, StringOfChar('x', 500));
  Assert.IsFalse(TDLCompanions.Is32Bit(Text), 'no program');
  Assert.IsFalse(TDLCompanions.Is32Bit(Text + '.none'), 'no file');
end;

procedure TDLCompanionCases.DllsFitTheTester;
begin
  Assert.AreEqual(TDLPaths.ExeDir, TDLCompanions.Folder64(Windows32('cmd.exe')), 'a 32-bit engine');
  Assert.AreEqual(ExtractFileDir(Windows64('cmd.exe')), TDLCompanions.Folder64(Windows64('cmd.exe')), 'a 64-bit engine');
  var H: HMODULE:= LoadLibrary(PChar(TDLCompanions.Sqlite64));
  Assert.IsTrue(H <> 0, TDLCompanions.Sqlite64 + ': ' + SysErrorMessage(GetLastError));
  FreeLibrary(H);
end;

function FirebirdOf(const pCmd: string): string;
begin
  Result:= TDLProcess.Run(pCmd, ['/c', 'echo', '%FIREBIRD%'], '', CHILD_MS).StdOut.Trim;
end;

function FirebirdOfAsync(const pCmd: string): string;
begin
  var P: TDLAsyncProcess:= TDLAsyncProcess.Create(pCmd, ['/c', 'echo', '%FIREBIRD%'], '');
  try
    P.WaitFor(CHILD_MS);
    Result:= P.Outcome.StdOut.Trim;
  finally
    P.Free;
  end;
end;

procedure TDLCompanionCases.ChildGetsItsFirebird;
begin
  var Root: string:= TDLTemp.NewTestDir(FIXTURE, 'fb');
  var Half: string:= TPath.Combine(Root, FB_X86);
  var OldRoot: string:= GetEnvironmentVariable('FIREBIRD');
  var OldPath: string:= GetEnvironmentVariable('PATH');
  SetEnvironmentVariable('FIREBIRD', PChar(Root));
  try
    Assert.AreEqual(Root, FirebirdOf(Windows32('cmd.exe')), 'control: no x86 engine there');
    TDirectory.CreateDirectory(TPath.Combine(Half, 'plugins'));
    TFile.WriteAllText(TPath.Combine(Half, 'plugins\engine13.dll'), 'x');
    Assert.AreEqual(Half, FirebirdOf(Windows32('cmd.exe')), '32-bit child');
    Assert.AreEqual(Half, FirebirdOfAsync(Windows32('cmd.exe')), '32-bit child, async');
    Assert.AreEqual(Root, FirebirdOf(Windows64('cmd.exe')), '64-bit child');
    Assert.AreEqual(Root, GetEnvironmentVariable('FIREBIRD'), 'the tester''s own FIREBIRD');
    Assert.AreEqual(OldPath, GetEnvironmentVariable('PATH'), 'the tester''s own PATH');
  finally
    SetEnvironmentVariable('FIREBIRD', if OldRoot = '' then nil else PChar(OldRoot));
  end;
end;

procedure TDLCompanionCases.ProgramWithAFirebirdTakesTheTurn;
begin
  var Root: string:= TDLTemp.NewTestDir(FIXTURE, 'fbturn');
  TDirectory.CreateDirectory(TPath.Combine(Root, 'plugins'));
  TFile.WriteAllText(TPath.Combine(Root, 'plugins\engine13.dll'), 'x');
  var OldRoot: string:= GetEnvironmentVariable('FIREBIRD');
  { a mutex of this test: the real turn of the PC is not touched }
  SetEnvironmentVariable(TDLFbTurn.ENV_NAME, PChar(Format('Local\dltester-companions-%d', [GetCurrentProcessId])));
  try
    SetEnvironmentVariable('FIREBIRD', nil);
    FirebirdOf(Windows64('cmd.exe'));
    Assert.IsFalse(TDLFbTurn.Held, 'control: no private Firebird');
    SetEnvironmentVariable('FIREBIRD', PChar(Root));
    FirebirdOf(Windows64('cmd.exe'));
    Assert.IsTrue(TDLFbTurn.Held, 'Run');
    TDLFbTurn.Release; { as the end of a fixture does }
    FirebirdOfAsync(Windows64('cmd.exe'));
    Assert.IsTrue(TDLFbTurn.Held, 'TDLAsyncProcess');
  finally
    TDLFbTurn.Release;
    SetEnvironmentVariable(TDLFbTurn.ENV_NAME, nil);
    SetEnvironmentVariable('FIREBIRD', if OldRoot = '' then nil else PChar(OldRoot));
  end;
end;

{ The units below pDir with the engine's DLL in code; a comment does not count. }
function MakersOfAFirebird(const pDir: string): TArray<string>;
begin
  Result:= nil;
  for var F: string in TDirectory.GetFiles(pDir, '*.pas', TSearchOption.soAllDirectories) do
    for var L: string in TFile.ReadAllLines(F) do
      if L.Contains('engine13.dll''') and not L.TrimLeft.StartsWith('//') then
      begin
        Result:= Result + [ExtractFileName(F)];
        Break;
      end;
end;

procedure TDLCompanionCases.OneUnitMakesTheFirebird;
begin
  Assert.AreEqual('DLT.SelfTest.Companions.pas', string.Join(' ', MakersOfAFirebird(TDLPaths.Repo('tests\dltester\areas'))),
    'use TDLFbScratch.Embed: a copy of the installed Firebird serves the 64-bit engine only');
  Assert.IsTrue(string.Join(' ', MakersOfAFirebird(TDLPaths.Repo('tests\dltester\common'))).Contains('DLT.FbScratch.pas'), 'control');
end;

procedure TDLCompanionCases.HeldFileIsCopiedOrNamed;
const
  HELD_MS = 700;
  SHORT_MS = 300;
begin
  var Dir: string:= TDLTemp.NewTestDir(FIXTURE, 'held');
  var Source: string:= TPath.Combine(Dir, 'a.dll');
  var Target: string:= TPath.Combine(Dir, 'b.dll');
  TFile.WriteAllText(Source, 'content');
  var Holder: TFileStream:= TFileStream.Create(Source, fmOpenRead or fmShareExclusive);
  try
    Assert.WillRaise(procedure begin TFile.Copy(Source, Target, True); end, EInOutError, 'control: the file is held');
    var Text: string:= '';
    try
      TDLCompanions.CopyShared(Source, Target, SHORT_MS);
    except
      on E: EOSError do Text:= E.Message;
    end;
    Assert.IsTrue(Text.Contains(Source) and Text.Contains(SysErrorMessage(ERROR_SHARING_VIOLATION)), 'held for longer: ' + Text);
    Assert.IsFalse(TFile.Exists(Target), 'no half copy');
    var T: TThread:= TThread.CreateAnonymousThread(procedure  // dl:ok exception-escapes-thread@eba9 -- REVIEWED 2026-12-30 TESTER314: a wait and a close; nothing in it raises
      begin
        Sleep(HELD_MS);
        FreeAndNil(Holder);
      end);
    T.FreeOnTerminate:= False;
    T.Start;
    try
      TDLCompanions.CopyShared(Source, Target);
    finally
      T.WaitFor;
      T.Free;
    end;
    Assert.AreEqual('content', TFile.ReadAllText(Target), 'held for a moment');
  finally
    Holder.Free;
  end;
  Holder:= TFileStream.Create(Target, fmOpenRead or fmShareDenyWrite);
  try
    TDLCompanions.CopyShared(Source, Target, 0); { the target is in use, and it is the same file already }
    TFile.WriteAllText(Source, 'CONTENT');
    Assert.WillRaise(procedure begin TDLCompanions.CopyShared(Source, Target, SHORT_MS); end, EOSError, 'the target is in use and has other bytes');
  finally
    FreeAndNil(Holder);
  end;
  var Since: UInt64:= GetTickCount64;
  Assert.WillRaise(procedure begin TDLCompanions.CopyShared(Source + '.none', Target); end, EOSError, 'a missing file is an error');
  Assert.IsTrue(GetTickCount64 - Since < 5_000, 'and at once: only a held file is waited for');
end;

procedure TDLCompanionCases.OldProgramIsNotUsed;
begin
  var Dir: string:= TDLTemp.NewTestDir(FIXTURE, 'version');
  var Tool: string:= TPath.Combine(Dir, 'tool.bat');
  var Now: string:= TDLCompanions.ProductVersion;
  TFile.WriteAllText(Tool, '@echo tool ' + Now + ' (protocol 1)');
  Assert.IsTrue(TDLCompanions.IsOfThisVersion(Tool), 'the version of the tree');
  for var Other: string in ['1.2.3', '1' + Now, Now + '1', Now + '-alpha', ''] do
  begin
    TFile.WriteAllText(Tool, '@echo tool ' + Other);
    Assert.IsFalse(TDLCompanions.IsOfThisVersion(Tool), 'prints "' + Other + '"');
  end;
  TFile.WriteAllText(Tool, '@echo unknown argument, this is ' + Now + #13#10'@exit /b 2');
  Assert.IsFalse(TDLCompanions.IsOfThisVersion(Tool), 'does not know --version');
  Assert.IsFalse(TDLCompanions.IsOfThisVersion(Tool + '.none'), 'no file');
end;

{ The start of TDLTemp.ScheduleDeleteAfterExit, with the handle kept. }
function RunCleaner(pPid: Cardinal; const pDir: string): Cardinal;
var
  Si: TStartupInfo;
  Pi: TProcessInformation;
begin
  var Exe: string:= GetModuleName(0);
  var Cmd: string:= Format('"%s" --dltester-cleanup %u "%s"', [Exe, pPid, pDir]);
  UniqueString(Cmd);
  Si:= Default(TStartupInfo);
  Si.cb:= SizeOf(Si);
  if not CreateProcess(PChar(Exe), PChar(Cmd), nil, nil, False, DETACHED_PROCESS, nil, PChar(ExtractFileDir(pDir)), Si, Pi) then RaiseLastOSError;
  try
    if WaitForSingleObject(Pi.hProcess, CLEANER_MS) <> WAIT_OBJECT_0 then TerminateProcess(Pi.hProcess, STILL_ACTIVE);
    GetExitCodeProcess(Pi.hProcess, Result);
  finally
    CloseHandle(Pi.hThread);
    CloseHandle(Pi.hProcess);
  end;
end;

procedure TDLCompanionCases.CleanerWithoutConsole;
const
  GONE_PID = 4_294_967_291; { no multiple of 4: never a process }
begin
  var Root: string:= TPath.Combine(TDLTemp.NewTestDir(FIXTURE, 'cleaner'), '20260101-000000-' + UIntToStr(GONE_PID));
  TDirectory.CreateDirectory(Root);
  var Marker: string:= TPath.Combine(Root, DLT_RUN_MARKER);
  TFile.WriteAllText(Marker, 'x');
  var Free: string:= TPath.Combine(Root, 'free.txt');
  TFile.WriteAllText(Free, 'x');
  var Holder: TFileStream:= TFileStream.Create(TPath.Combine(Root, 'held.txt'), fmCreate or fmShareExclusive);
  try
    Assert.AreEqual(Cardinal(1), RunCleaner(GONE_PID, Root), 'exit code while a file is held');
    Assert.IsTrue(TFile.Exists(TPath.Combine(Root, 'held.txt')), 'control: the held file is there');
    Assert.IsFalse(TFile.Exists(Free), 'control: the cleaner did delete');
    Assert.IsTrue(TFile.Exists(Marker), 'the folder is still known as a run root; the cleaner died before it wrote the marker again');
  finally
    Holder.Free;
  end;
  Assert.AreEqual(Cardinal(0), RunCleaner(GONE_PID, Root), 'exit code when nothing is held');
  Assert.IsFalse(TDirectory.Exists(Root), 'the folder is gone');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCompanionCases);

end.
