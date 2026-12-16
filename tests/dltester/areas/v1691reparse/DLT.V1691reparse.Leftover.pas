unit DLT.V1691reparse.Leftover;

/// <summary>reparse-libraries -Fresh: a leftover .before-fresh is refused, an own resume is accepted.</summary>
/// <remarks>2026-12-16: a .before-fresh from 12-04 made both libraries re-parse in place, because the script took any
/// existing .before-fresh for "resuming". A run now writes a marker in its -OutDir when it moves a library; no marker
/// (or a marker for another file) = leftover = exit 5. Category v1691reparse.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>-Fresh with a leftover .before-fresh.</summary>
  [TestFixture]
  [Category('v1691reparse')]
  TDLTV1691ReparseLeftoverTest = class
  strict private
    FWork: string;
    FDb: string;
    FOut: string;
    FRunExit: Integer;
    FRunText: string;
    FStates: string;
  public
    /// <summary>Runs the script once against a stub engine with a leftover, and the state function four times.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The script refuses with exit 5.</summary>
    [Test] procedure LeftoverRefusedExit5;
    /// <summary>The message and SUMMARY.txt name the leftover file.</summary>
    [Test] procedure RefusalNamesTheFile;
    /// <summary>Nothing was moved or overwritten: the live library and the leftover are byte for byte as before.</summary>
    [Test] procedure RefusalTouchesNothing;
    /// <summary>States: no file = none, file without marker = leftover, after Write-FreshMarker = resume.</summary>
    [Test] procedure StateNoneAndLeftoverAndResume;
    /// <summary>CONTROL: a marker of another file (changed mtime) is a leftover, not a resume.</summary>
    [Test] procedure ControlStaleMarkerIsLeftover;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  LIVE_TEXT = 'live library';
  ASIDE_TEXT = 'leftover from 12-04';
  RUN_TIMEOUT_MS = 120000;
  STATE_TIMEOUT_MS = 60000;
  EXIT_REFUSED = 5;

procedure TDLTV1691ReparseLeftoverTest.SetupFixture;
var
  lStub, lHelper, lScript: string;
  lRes: TDLProcResult;
begin
  FWork:= TDLWorkDir.New('v1691reparse');
  FDb:= TPath.Combine(FWork, 'library-win32.sqlite');
  FOut:= TPath.Combine(FWork, 'out');
  TDirectory.CreateDirectory(FOut);
  TFile.WriteAllText(FDb, LIVE_TEXT, TEncoding.ASCII);
  TFile.WriteAllText(FDb + '.before-fresh', ASIDE_TEXT, TEncoding.ASCII);
  lStub:= TPath.Combine(FWork, 'stub.bat');
  TFile.WriteAllText(lStub, '@echo off'#13#10'if "%1"=="resolve-dbs" goto r'#13#10'echo {"rows":[[1]]}'#13#10'exit /b 0'#13#10
    + ':r'#13#10'echo ["' + FDb.Replace('\', '\\') + '"]'#13#10'exit /b 0'#13#10, TEncoding.ASCII);
  lScript:= TDLPaths.Repo('tools\reparse-libraries.ps1');
  lRes:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', lScript, '-Engine', lStub,
    '-OutDir', FOut, '-WorkDir', FWork, '-Platforms', 'win32', '-ProjectsCsv', 'P1', '-Fresh', '-AllowBusy'], FWork, RUN_TIMEOUT_MS);
  FRunExit:= lRes.ExitCode;
  FRunText:= lRes.Both;
  // The state function, in a scratch folder of its own: none, leftover, resume, leftover (aside touched after the marker).
  lHelper:= TPath.Combine(FWork, 'states.ps1');
  TFile.WriteAllText(lHelper,
    '. ''' + TDLPaths.Repo('tools\reparse-fresh-move.ps1') + ''''#13#10 +
    '$d = ''' + TPath.Combine(FWork, 'sdb.sqlite') + ''''#13#10 +
    '$o = ''' + TPath.Combine(FWork, 'out-states') + ''''#13#10 +
    '[void][IO.Directory]::CreateDirectory($o)'#13#10 +
    '$s = @(Get-FreshAsideState $d $o)'#13#10 +
    '[IO.File]::WriteAllText("$d.before-fresh", ''x'')'#13#10 +
    '$s += Get-FreshAsideState $d $o'#13#10 +
    'Write-FreshMarker $d $o'#13#10 +
    '$s += Get-FreshAsideState $d $o'#13#10 +
    '(Get-Item "$d.before-fresh").LastWriteTimeUtc = (Get-Date).AddDays(-3).ToUniversalTime()'#13#10 +
    '$s += Get-FreshAsideState $d $o'#13#10 +
    'Write-Output ("STATES " + ($s -join '' ''))'#13#10, TEncoding.ASCII);
  lRes:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', lHelper], FWork, STATE_TIMEOUT_MS);
  FStates:= lRes.Both;
end;

procedure TDLTV1691ReparseLeftoverTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV1691ReparseLeftoverTest.LeftoverRefusedExit5;
begin
  Assert.AreEqual(EXIT_REFUSED, FRunExit, 'a leftover .before-fresh must be refused with exit 5: ' + FRunText);
end;

procedure TDLTV1691ReparseLeftoverTest.RefusalNamesTheFile;
var
  lSummary: string;
begin
  Assert.IsTrue(FRunText.Contains(FDb + '.before-fresh'), 'the message must name the leftover file: ' + FRunText);
  lSummary:= TFile.ReadAllText(TPath.Combine(FOut, 'SUMMARY.txt'));
  Assert.IsTrue(lSummary.StartsWith('REPARSE REFUSED'), 'SUMMARY.txt first line: ' + lSummary);
  Assert.IsTrue(lSummary.Contains(FDb + '.before-fresh'), 'SUMMARY.txt must name the file');
end;

procedure TDLTV1691ReparseLeftoverTest.RefusalTouchesNothing;
begin
  Assert.AreEqual(LIVE_TEXT, TFile.ReadAllText(FDb), 'the live library must not be moved');
  Assert.AreEqual(ASIDE_TEXT, TFile.ReadAllText(FDb + '.before-fresh'), 'the leftover must not be overwritten');
  Assert.IsTrue(Length(TDirectory.GetFiles(FOut, '*.marker')) = 0, 'no marker is written for a refused run');
end;

procedure TDLTV1691ReparseLeftoverTest.StateNoneAndLeftoverAndResume;
begin
  Assert.IsTrue(FStates.Contains('STATES none leftover resume'), 'states: ' + FStates);
end;

procedure TDLTV1691ReparseLeftoverTest.ControlStaleMarkerIsLeftover;
begin
  Assert.IsTrue(FStates.Contains('STATES none leftover resume leftover'), 'states: ' + FStates);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV1691ReparseLeftoverTest);

end.
