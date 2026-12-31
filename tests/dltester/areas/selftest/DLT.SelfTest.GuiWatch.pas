unit DLT.SelfTest.GuiWatch;

/// <summary>Tests of the watch over window tests (DLT.GuiWatch): a dialog nobody answers ends the test early and leaves a picture and its texts.</summary>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  /// <summary>Each case plants a test that stands still, or one that only looks like it.</summary>
  [TestFixture]
  [Category('selftest')]
  TDLGuiWatchCases = class
  strict private
    FKeep: string;
    class procedure Stuck(const pBody: TProc; const pParts: TArray<string>; pPictures: Integer); static;
  public
    /// <summary>A short limit and a store of its own.</summary>
    [Setup] procedure Setup;
    /// <summary>Puts the environment back.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A message box of the tester itself: closed, and the test ends with its texts.</summary>
    [Test] procedure DialogOfTheTester;
    /// <summary>A message box of a started program: the program is ended, and the test ends with its texts.</summary>
    [Test] procedure DialogOfAProgram;
    /// <summary>A body that hangs without a window: the tester goes on and says that a thread was left behind.</summary>
    [Test] procedure HangingBodyIsLeftBehind;
    /// <summary>The control: a body that waits longer than the limit for a program that works is not ended.</summary>
    [Test] procedure WorkingProgramIsLeftAlone;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.Diagnostics,
  System.IOUtils,
  System.SyncObjs,
  DLT.GuiDriver,
  DLT.GuiStop,
  DLT.GuiWatch,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.WorkDir;

const
  KEEP_ENV = 'DL_CRASH_KEEP';
  LIMIT_SEC = '30';     // on a full PC a program needs up to ten seconds to show its window
  EARLY_MS = 180_000;   // limit, one look, the evidence, one minute for a body that hangs
  QUESTION = 'Nobody answers this question';
  TITLE = 'FLAKY316 planted dialog';

procedure TDLGuiWatchCases.Setup;
begin
  FKeep:= GetEnvironmentVariable(KEEP_ENV);
  SetEnvironmentVariable(KEEP_ENV, PChar(TPath.Combine(TDLWorkDir.New('guiwatch'), 'crashes')));
  SetEnvironmentVariable(STUCK_SEC_ENV, LIMIT_SEC);
end;

procedure TDLGuiWatchCases.TearDown;
begin
  SetEnvironmentVariable(KEEP_ENV, if FKeep = '' then nil else PChar(FKeep));
  SetEnvironmentVariable(STUCK_SEC_ENV, nil);
end;

class procedure TDLGuiWatchCases.Stuck(const pBody: TProc; const pParts: TArray<string>; pPictures: Integer);
begin
  var Watch: TStopwatch:= TStopwatch.StartNew;
  var Said: string:= '';
  try
    TDLGuiApp.OnPrivateDesktop(pBody);
  except
    on E: EDLGuiStuck do Said:= E.Message;
  end;
  Assert.AreNotEqual('', Said, 'the test stood still and was not ended');
  Assert.IsTrue(Watch.ElapsedMilliseconds < EARLY_MS, Format('ended after %d ms: %s', [Watch.ElapsedMilliseconds, Said]));
  for var Part: string in pParts do Assert.Contains(Said, Part);
  var Cases: TArray<string>:= TDirectory.GetDirectories(TDLGuiWatch.Folder);
  Assert.AreEqual(1, Integer(Length(Cases)), 'one case is kept');
  Assert.IsTrue(TFile.Exists(TPath.Combine(Cases[0], 'windows.txt')), 'the texts');
  var Pictures: TArray<string>:= TDirectory.GetFiles(Cases[0], '*.png');
  Assert.AreEqual(pPictures, Integer(Length(Pictures)), 'pictures: ' + Said);
  for var Picture: string in Pictures do Assert.IsTrue(TFile.GetSize(Picture) > 0, Picture);
end;

procedure TDLGuiWatchCases.DialogOfTheTester;
begin
  Stuck(
    procedure
    begin
      MessageBox(0, QUESTION, TITLE, MB_OK);
    end, [TITLE, QUESTION, 'stood still for ' + LIMIT_SEC], 1);
end;

procedure TDLGuiWatchCases.DialogOfAProgram;
begin
  var Asker: string:= TC4Fx.CheckerExe('AskChild', 'Winapi;System;System.Win', 'dcc64');
  Stuck(
    procedure
    begin
      var Before: string:= TDLProcess.UseDesktop(TDLGuiStop.ThreadDesktop);
      try
        TDLProcess.Run(Asker, [QUESTION, TITLE]);
      finally
        TDLProcess.UseDesktop(Before);
      end;
    end, [TITLE, QUESTION], 1);
end;

procedure TDLGuiWatchCases.HangingBodyIsLeftBehind;
begin
  var Never: TEvent:= TEvent.Create(nil, True, False, '');  { not freed: the thread left behind reads it }
  try
    Stuck(
      procedure
      begin
        Never.WaitFor(INFINITE);
      end, ['no window is shown', 'was left behind'], 0);
  finally
    Never.SetEvent;
  end;
end;

procedure TDLGuiWatchCases.WorkingProgramIsLeftAlone;
const
  WORK_MS = 50_000;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var Watch: TStopwatch:= TStopwatch.StartNew;
      while Watch.ElapsedMilliseconds < WORK_MS do TDLProcess.Run('cmd.exe', ['/c', 'ping -n 3 127.0.0.1 >NUL']);
    end);
  Assert.IsFalse(TDirectory.Exists(TDLGuiWatch.Folder) and (Length(TDirectory.GetDirectories(TDLGuiWatch.Folder)) > 0), 'nothing was kept');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLGuiWatchCases);

end.
