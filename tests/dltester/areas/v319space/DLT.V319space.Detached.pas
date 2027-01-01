unit DLT.V319space.Detached;

/// <summary>tools\release\start-detached.ps1: the started script runs on, and the output pipe of the caller closes with the caller.</summary>
/// <remarks>The child is a dummy that writes a line, waits for a file and ends. The release freeze starts the battery this way; with
/// Start-Process -RedirectStandardOutput the battery held the pipe for 1.5 hours. Category v319space.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A start that does not hold the caller.</summary>
  [TestFixture]
  [Category('v319space')]
  TDLTV319DetachedTest = class
  strict private
    FDir: string;
    procedure Caller(const pText: string; out pPipeClosed, pChildRuns: Boolean);
    function ChildLog: string;
    procedure EndChild;
  public
    /// <summary>The dummy child.</summary>
    [Setup] procedure Setup;
    /// <summary>Lets the child end and hands the folder back.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The pipe of the caller is closed while the child still runs; the child ends by itself later.</summary>
    [Test] procedure PipeClosesWhileChildRuns;
    /// <summary>CONTROL: the old way (Start-Process with a redirection) holds the pipe until the child ends.</summary>
    [Test] procedure ControlRedirectHoldsThePipe;
    /// <summary>Switches, numbers and text with quotes arrive, and the log is written while the child runs, warnings included.</summary>
    [Test] procedure ArgumentsAndLogArrive;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.SysUtils,
  DLT.Paths,
  DLT.WorkDir;

const
  LIMIT_MS = 60_000;
  { how long the pipe is watched after the caller has ended }
  HELD_MS = 3_000;
  SLICE_MS = 50;
  ODD_TEXT = 'it''s "a b" $x';

procedure TDLTV319DetachedTest.Setup;
begin
  FDir:= TDLWorkDir.New('v319detach');
  TFile.WriteAllText(TPath.Combine(FDir, 'child.ps1'),
    'param([switch]$Fresh, [int]$Jobs, [string]$Text)'#13#10 +
    '"start fresh=$Fresh jobs=$Jobs text=[$Text]"; Write-Warning ''a warning'''#13#10 +
    '$until = (Get-Date).AddSeconds(90); while (-not (Test-Path "$PSScriptRoot\go.txt") -and (Get-Date) -lt $until) { Start-Sleep -Milliseconds 100 }'#13#10 +
    '[IO.File]::WriteAllText("$PSScriptRoot\ended.txt", ''x'')'#13#10, TEncoding.ASCII);
end;

procedure TDLTV319DetachedTest.EndChild;
begin
  TFile.WriteAllText(TPath.Combine(FDir, 'go.txt'), 'x');
  var Until_: UInt64:= GetTickCount64 + LIMIT_MS;
  while not TFile.Exists(TPath.Combine(FDir, 'ended.txt')) and (GetTickCount64 < Until_) do Sleep(SLICE_MS);
  Assert.IsTrue(TFile.Exists(TPath.Combine(FDir, 'ended.txt')), 'the child runs to its end');
end;

procedure TDLTV319DetachedTest.TearDown;
begin
  if not TFile.Exists(TPath.Combine(FDir, 'ended.txt')) and TFile.Exists(TPath.Combine(FDir, 'child.log')) then EndChild;
  TDLWorkDir.Drop(FDir);
end;

function TDLTV319DetachedTest.ChildLog: string;
begin
  var Until_: UInt64:= GetTickCount64 + LIMIT_MS;
  repeat
    Result:= TDLWorkDir.ReadShared(TPath.Combine(FDir, 'child.log'));
    if Result.Contains('a warning') then Exit;
    Sleep(SLICE_MS);
  until GetTickCount64 > Until_;
end;

{ Runs pText as a script with its output in a pipe, as a terminal tool does, and watches that pipe after the script has ended. }
procedure TDLTV319DetachedTest.Caller(const pText: string; out pPipeClosed, pChildRuns: Boolean);
var
  Sa: TSecurityAttributes;
  Si: TStartupInfo;
  Pi: TProcessInformation;
  ReadEnd, WriteEnd: THandle;
  Waiting: DWORD;
begin
  var Script: string:= TPath.Combine(FDir, 'caller.ps1');
  TFile.WriteAllText(Script, pText, TEncoding.ASCII);
  Sa:= Default(TSecurityAttributes);
  Sa.nLength:= SizeOf(Sa);
  Sa.bInheritHandle:= True;
  Assert.IsTrue(CreatePipe(ReadEnd, WriteEnd, @Sa, 0), 'premise: a pipe');
  try
    SetHandleInformation(ReadEnd, HANDLE_FLAG_INHERIT, 0);
    Si:= Default(TStartupInfo);
    Si.cb:= SizeOf(Si);
    Si.dwFlags:= STARTF_USESTDHANDLES;
    Si.hStdOutput:= WriteEnd;
    Si.hStdError:= WriteEnd;
    var Cmd: string:= Format('pwsh.exe -NoProfile -ExecutionPolicy Bypass -File "%s"', [Script]);
    UniqueString(Cmd);
    var Started: Boolean:= CreateProcess(nil, PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, PChar(FDir), Si, Pi);  // dl:ok unsafe-shellexecute@10d7 -- REVIEWED 2027-01-01 SPACE319: a test starts pwsh with a script that it wrote itself
    CloseHandle(WriteEnd);
    Assert.IsTrue(Started, 'premise: pwsh starts');
    CloseHandle(Pi.hThread);
    try
      Assert.AreEqual(Cardinal(WAIT_OBJECT_0), WaitForSingleObject(Pi.hProcess, LIMIT_MS), 'the caller ends');
    finally
      CloseHandle(Pi.hProcess);
    end;
    { PeekNamedPipe fails as soon as nobody holds the writing end any more and the pipe is empty }
    pPipeClosed:= False;
    var Until_: UInt64:= GetTickCount64 + HELD_MS;
    repeat
      if not PeekNamedPipe(ReadEnd, nil, 0, nil, @Waiting, nil) then pPipeClosed:= True
      else if Waiting > 0 then
      begin
        var Buffer: TBytes;
        SetLength(Buffer, Waiting);
        ReadFile(ReadEnd, Buffer[0], Waiting, Waiting, nil);
      end
      else Sleep(SLICE_MS);
    until pPipeClosed or (GetTickCount64 > Until_);
  finally
    CloseHandle(ReadEnd);
  end;
  pChildRuns:= ChildLog.Contains('start fresh') and not TFile.Exists(TPath.Combine(FDir, 'ended.txt'));
end;

function Quoted(const pText: string): string;
begin
  Result:= '''' + pText.Replace('''', '''''') + '''';
end;

procedure TDLTV319DetachedTest.PipeClosesWhileChildRuns;
var
  Closed, Runs: Boolean;
begin
  Caller(Format('& %s -File %s -Log %s', [Quoted(TDLPaths.Repo('tools\release\start-detached.ps1')), Quoted(TPath.Combine(FDir, 'child.ps1')),
    Quoted(TPath.Combine(FDir, 'child.log'))]), Closed, Runs);
  Assert.IsTrue(Runs, 'the child was started and runs; ' + ChildLog);
  Assert.IsTrue(Closed, 'nobody holds the output pipe of the caller');
  EndChild;
end;

procedure TDLTV319DetachedTest.ControlRedirectHoldsThePipe;
var
  Closed, Runs: Boolean;
begin
  Caller(Format('$null = Start-Process pwsh -ArgumentList ''-NoProfile'',''-File'',%s -WindowStyle Hidden -PassThru -RedirectStandardOutput %s',
    [Quoted('"' + TPath.Combine(FDir, 'child.ps1') + '"'), Quoted(TPath.Combine(FDir, 'child.log'))]), Closed, Runs);
  Assert.IsTrue(Runs, 'the child was started and runs; ' + ChildLog);
  Assert.IsFalse(Closed, 'control: a redirected child holds the pipe, so this test can see it');
  EndChild;
end;

procedure TDLTV319DetachedTest.ArgumentsAndLogArrive;
var
  Closed, Runs: Boolean;
begin
  Caller(Format('& %s -File %s -Log %s -Arguments ''-Fresh'',''-Jobs'',''3'',''-Text'',%s', [Quoted(TDLPaths.Repo('tools\release\start-detached.ps1')),
    Quoted(TPath.Combine(FDir, 'child.ps1')), Quoted(TPath.Combine(FDir, 'child.log')), Quoted(ODD_TEXT)]), Closed, Runs);
  Assert.Contains(ChildLog, 'start fresh=True jobs=3 text=[' + ODD_TEXT + ']');
  Assert.IsTrue(Runs, 'it was read while the child runs');
  EndChild;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV319DetachedTest);

end.
