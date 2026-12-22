unit DLT.T220psf22a2.V158RcFreshHold;

/// <summary>Twin of run_v158_RC_fresh_hold.ps1 (v158 RC-4): tools\reparse-fresh-move.ps1 Move-LibraryAside moves a library an editor holds open by asking the holder to let go first (the engine hold, `ide-release`): (a) unheld: moved at once, no hold written; (b) a holder that honours the hold: moved, the hold written and cleared after; (c) a holder that never lets go: refused, nothing half-moved, the hold cleared; (d) reparse-libraries.ps1 -Fresh calls Move-LibraryAside.</summary>
/// <remarks>10 runner checks -> 10 tests, same names. FAKE library files in a scratch folder only; the hold sentinel is redirected there through LOCALAPPDATA, which only the spawned pwsh sees (set inside its -Command), so the real IDE / VS Code are never held and this process's environment is untouched. The stand-in editor is a spawned pwsh process (a rename by the very process that holds the file is NOT refused, so a thread cannot stand in) holding the fake DB open with share read+write (no FILE_SHARE_DELETE, like SQLite); with Honour it lets go once the sentinel carries a future unix time. The subject is the PowerShell tool (it stays under tools\), so it is spawned; the engine is the lane's private copy (TDLPaths.EngineExe). Category t220psf22a2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v158_RC_fresh_hold.ps1 twin.</summary>
  [TestFixture]
  [Category('t220psf22a2')]
  TDLT220psf22a2FreshHoldTest = class
  strict private
    FRec: TC4Rec;
    FWork: string;
    FAppData: string;
    FTool: string;
    function FakeLib(const pName: string): string;
    function MoveAside(const pDb: string; pWaitSec: Integer): string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FreshHoldCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.DateUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths;

const
  // The stand-in editor of the runner, verbatim in behaviour: holds the fake DB open (no FILE_SHARE_DELETE, like SQLite) and, with honour = yes,
  // closes it once the sentinel carries a future unix time. It must be a separate PROCESS: a rename by the process that holds the file is not refused.
  HOLDER_SCRIPT =
    'param($db, $sentinel, $honour, $maxSec, $ready)'#13#10 +
    '$fs = [IO.File]::Open($db, ''Open'', ''ReadWrite'', ''ReadWrite'')'#13#10 +
    '[IO.File]::WriteAllText($ready, ''x'')'#13#10 +
    '$t0 = Get-Date'#13#10 +
    'while (((Get-Date) - $t0).TotalSeconds -lt $maxSec) {'#13#10 +
    '  if ($honour -eq ''yes'' -and (Test-Path -LiteralPath $sentinel)) {'#13#10 +
    '    $d = 0L'#13#10 +
    '    if ([long]::TryParse(([IO.File]::ReadAllText($sentinel)).Trim(), [ref]$d) -and $d -gt [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) { break }'#13#10 +
    '  }'#13#10 +
    '  Start-Sleep -Milliseconds 200'#13#10 +
    '}'#13#10 +
    '$fs.Dispose()'#13#10;

/// <summary>Starts the stand-in editor and waits until it holds the file.</summary>
/// <param name="pWork">Scratch folder (the holder script and the ready flag go here).</param>
/// <param name="pDb">File to hold.</param>
/// <param name="pSentinel">Hold sentinel path.</param>
/// <param name="pHonour">Let go once a hold is active.</param>
/// <param name="pMaxSec">Longest hold.</param>
/// <returns>The process handle (0 when it did not start); the caller stops it with StopHolder.</returns>
function StartHolder(const pWork, pDb, pSentinel: string; pHonour: Boolean; pMaxSec: Integer): THandle;
begin
  var Ready: string:= pDb + '.holding';
  var Script: string:= TPath.Combine(pWork, 'holder-' + TPath.GetFileNameWithoutExtension(pDb) + '.ps1');
  TFile.WriteAllText(Script, HOLDER_SCRIPT, TEncoding.ASCII);
  var Cmd: string:= Format('pwsh.exe -NoProfile -File "%s" "%s" "%s" %s %d "%s"', [Script, pDb, pSentinel, if pHonour then 'yes' else 'no', pMaxSec, Ready]);
  var SI: TStartupInfo;
  var PI: TProcessInformation;
  FillChar(SI, SizeOf(SI), 0);
  SI.cb:= SizeOf(SI);
  Result:= 0;
  if CreateProcess(nil, PChar(Cmd), nil, nil, False, CREATE_NO_WINDOW, nil, PChar(pWork), SI, PI) then  // dl:ok unsafe-shellexecute@e19d -- test spawns a command line it built itself from fixture paths, no external input
  begin
    CloseHandle(PI.hThread);
    Result:= PI.hProcess;
    for var I: Integer:= 1 to 200 do  // dl:ok large-magic-number@880e -- test code: size/timeout literal used once in this check, a named constant adds nothing
      if not TFile.Exists(Ready) then
        Sleep(100);
  end;
end;

/// <summary>Ends the stand-in editor (waits until the process is gone, or its open file still blocks the clean-up).</summary>
/// <param name="pProc">The handle StartHolder returned.</param>
procedure StopHolder(pProc: THandle);
begin
  if pProc = 0 then
    Exit;
  TerminateProcess(pProc, 0);
  WaitForSingleObject(pProc, 10000);  // dl:ok large-magic-number@ffa4 -- test code: size/timeout literal used once in this check, a named constant adds nothing
  CloseHandle(pProc);
end;
function Moved(const pPsCommand: string; const pWork: string; const pTimeoutMs: Cardinal): string;
begin
  Result:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-Command', pPsCommand], pWork, pTimeoutMs).StdOut;
end;

function TDLT220psf22a2FreshHoldTest.FakeLib(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName + '.sqlite');
  TFile.WriteAllText(Result, 'fake library');
  TFile.WriteAllText(Result + '-wal', 'fake wal');
end;

function TDLT220psf22a2FreshHoldTest.MoveAside(const pDb: string; pWaitSec: Integer): string;
begin
  Result:= Moved(Format('$env:LOCALAPPDATA=''%s''; . ''%s''; $r = Move-LibraryAside -LibraryDb ''%s'' -Engine ''%s'' -WaitSec %d; ' +
    'Write-Output (''RESULT Moved='' + $r.Moved + '' Held='' + $r.Held + '' Error=['' + $r.Error + '']'')', [FAppData, FTool, pDb, TDLPaths.EngineExe, pWaitSec]), FWork, 180000);  // dl:ok large-magic-number@69ff -- test code: size/timeout literal used once in this check, a named constant adds nothing
end;

procedure TDLT220psf22a2FreshHoldTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FWork:= TPath.Combine(TPath.GetTempPath, 'dlt_freshhold_' + TGuid.NewGuid.ToString.Substring(1, 8));
  FAppData:= TPath.Combine(FWork, 'appdata');
  var Sentinel: string:= TPath.Combine(FAppData, 'drag-lint\engine-hold');
  TDirectory.CreateDirectory(FAppData);
  FTool:= TDLPaths.Repo('tools\reparse-fresh-move.ps1');
  try
    // (a) nobody holds it
    var A: string:= FakeLib('library-A');
    var RA: string:= MoveAside(A, 10);
    FRec.Add('(a) unheld: moved', RA.Contains('Moved=True') and TFile.Exists(A + '.before-fresh') and TFile.Exists(A + '.before-fresh-wal') and not TFile.Exists(A), RA);
    FRec.Add('(a) unheld: no hold was written', RA.Contains('Held=False') and not TFile.Exists(Sentinel));

    // (b) an editor that honours the hold
    var B: string:= FakeLib('library-B');
    var HB: THandle:= StartHolder(FWork, B, Sentinel, True, 40);  // dl:ok large-magic-number@588e -- test code: size/timeout literal used once in this check, a named constant adds nothing
    try
      // a plain rename (the runner's probe): refused while the holder has no FILE_SHARE_DELETE
      var Probe: Boolean:= MoveFile(PChar(B), PChar(B + '.probe'));
      if Probe then
        MoveFile(PChar(B + '.probe'), PChar(B));
      FRec.Add('(b) positive control: the holder blocks a plain move', not Probe);
      var RB: string:= MoveAside(B, 30);
      FRec.Add('(b) held, honoured: moved', RB.Contains('Moved=True') and TFile.Exists(B + '.before-fresh') and TFile.Exists(B + '.before-fresh-wal') and not TFile.Exists(B), RB);
      FRec.Add('(b) a hold was written', RB.Contains('Held=True'));
      FRec.Add('(b) and cleared after the move', not TFile.Exists(Sentinel));
    finally
      if HB <> 0 then
        WaitForSingleObject(HB, 10000);  // dl:ok large-magic-number@c719 -- test code: size/timeout literal used once in this check, a named constant adds nothing
      StopHolder(HB);
    end;

    // (c) a holder that never lets go
    var C: string:= FakeLib('library-C');
    var HC: THandle:= StartHolder(FWork, C, Sentinel, False, 20);
    try
      var RC: string:= MoveAside(C, 4);
      FRec.Add('(c) held, ignored: refused', RC.Contains('Moved=False') and not RC.Contains('Error=[]'), RC);
      FRec.Add('(c) nothing half-moved', TFile.Exists(C) and TFile.Exists(C + '-wal') and not TFile.Exists(C + '.before-fresh') and not TFile.Exists(C + '.before-fresh-wal'));
      FRec.Add('(c) the hold was cleared', not TFile.Exists(Sentinel));
    finally
      StopHolder(HC);
    end;

    // (d) reparse-libraries -Fresh uses it
    FRec.Add('(d) reparse-libraries -Fresh calls Move-LibraryAside',
      TRegEx.IsMatch(TFile.ReadAllText(TDLPaths.Repo('tools\reparse-libraries.ps1')), 'Move-LibraryAside\s+-LibraryDb'));
  finally
    TDirectory.Delete(FWork, True);
  end;
end;

procedure TDLT220psf22a2FreshHoldTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psf22a2FreshHoldTest.T1FreshHoldCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FreshHoldCheck', ['(a) unheld: moved', '(a) unheld: no hold was written', '(b) positive control: the holder blocks a plain move', '(b) held, honoured: moved', '(b) a hold was written', '(b) and cleared after the move', '(c) held, ignored: refused', '(c) nothing half-moved', '(c) the hold was cleared', '(d) reparse-libraries -Fresh calls Move-LibraryAside']);
  TDUnitX.RegisterTestFixture(TDLT220psf22a2FreshHoldTest);

end.