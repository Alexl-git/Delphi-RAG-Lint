unit DLT.AsyncProc.SharedFixture;

/// <summary>Tests of TDLSharedFixture (common\DLT.SharedFixture.pas): made once, made again after a failure, and a changed index is an error.</summary>
/// <remarks>Each test has a folder of its own in DLTESTER_SHARED_DIR and puts the variable back. Category asyncproc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TDLSharedFixture tests.</summary>
  [TestFixture]
  [Category('asyncproc')]
  TDLSharedFixtureTest = class
  strict private
    FBefore: string;
    FMade: Integer;
    function Get(const pName: string): string;
  public
    /// <summary>Names an empty folder as that of the run.</summary>
    [Setup] procedure Setup;
    /// <summary>Puts the folder of the run back.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The second caller gets the same folder, and nothing is made again.</summary>
    [Test] procedure MadeOnce;
    /// <summary>Several callers at the same moment: one makes it, the others get it complete.</summary>
    [Test] procedure CallersWaitForTheFirst;
    /// <summary>What a failed attempt left is gone before the next one.</summary>
    [Test] procedure FailedAttemptIsRepeated;
    /// <summary>A test that writes into a shared index is found by the next caller.</summary>
    [Test] procedure ChangedIndexIsAnError;
    /// <summary>The index of a lint fixture is found by lint-all, with its library, and lint-all leaves it as it was.</summary>
    [Test] procedure LintProjectCanBeLintedTwice;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.SyncObjs,
  System.SysUtils,
  DLT.SharedFixture,
  DLT.WorkDir;

const
  CALLERS = 4;
  SLOW_MS = 300;
  INDEX_NAME = 'x.sqlite';

procedure TDLSharedFixtureTest.Setup;
begin
  FBefore:= GetEnvironmentVariable(SHARED_DIR_ENV);
  FMade:= 0;
  SetEnvironmentVariable(SHARED_DIR_ENV, PChar(TDLWorkDir.New('sharedtest')));
end;

procedure TDLSharedFixtureTest.TearDown;
begin
  SetEnvironmentVariable(SHARED_DIR_ENV, if FBefore = '' then nil else PChar(FBefore));
end;

function TDLSharedFixtureTest.Get(const pName: string): string;
begin
  Result:= TDLSharedFixture.Folder(pName, procedure(pDir: string)
    begin
      TInterlocked.Increment(FMade);
      Sleep(SLOW_MS);
      TFile.WriteAllText(TPath.Combine(pDir, INDEX_NAME), 'made', TEncoding.ASCII);
    end);
end;

procedure TDLSharedFixtureTest.MadeOnce;
begin
  var First: string:= Get('one');
  Assert.AreEqual(First, Get('one'));
  Assert.AreEqual(1, FMade, 'made');
  Assert.AreNotEqual(First, Get('two'), 'another name is another fixture');
end;

procedure TDLSharedFixtureTest.CallersWaitForTheFirst;
begin
  var Complete: Integer:= 0;
  var Failed: string:= '';
  var Threads: TArray<TThread>:= nil;
  for var I: Integer:= 1 to CALLERS do
  begin
    var T: TThread:= TThread.CreateAnonymousThread(procedure // dl:ok exception-escapes-thread@eba9 -- REVIEWED 2026-12-30 LONGJOBS315: the thread is not freed by itself: its FatalException is reported below
      begin
        if TFile.Exists(TPath.Combine(Get('many'), INDEX_NAME)) then TInterlocked.Increment(Complete);
      end);
    T.FreeOnTerminate:= False;
    Threads:= Threads + [T];
    T.Start;
  end;
  for var T: TThread in Threads do
  begin
    T.WaitFor;
    if T.FatalException is Exception then Failed:= Failed + Exception(T.FatalException).Message + sLineBreak;
    T.Free;
  end;
  Assert.AreEqual('', Failed, 'an exception in a caller');
  Assert.AreEqual(CALLERS, Complete, 'callers that found it complete');
  Assert.AreEqual(1, FMade, 'made');
end;

procedure TDLSharedFixtureTest.FailedAttemptIsRepeated;
begin
  Assert.WillRaiseWithMessage(procedure
    begin
      TDLSharedFixture.Folder('retry', procedure(pDir: string)
        begin
          TFile.WriteAllText(TPath.Combine(pDir, 'half.txt'), 'half', TEncoding.ASCII);
          raise EInvalidOperation.Create('cut off');
        end);
    end, EInvalidOperation, 'cut off');
  var Dir: string:= Get('retry');
  Assert.AreEqual(1, FMade, 'made again');
  Assert.IsFalse(TFile.Exists(TPath.Combine(Dir, 'half.txt')), 'nothing of the first attempt');
end;

procedure TDLSharedFixtureTest.ChangedIndexIsAnError;
begin
  TFile.WriteAllText(TPath.Combine(Get('kept'), INDEX_NAME), 'changed', TEncoding.ASCII);
  Assert.WillRaise(procedure begin Get('kept'); end, EDLSharedFixture);
end;

procedure TDLSharedFixtureTest.LintProjectCanBeLintedTwice;
const
  FOLDER = 'prec28b_withlib';
  RULE = 'used-unit-not-resolvable';
begin
  var First: TDLIndexedFolder:= TDLSharedFixture.LintProject(FOLDER);
  Assert.IsTrue(TFile.Exists(First.LibDb), 'the library of the fixture');
  Assert.IsFalse(TDirectory.Exists(TPath.Combine(First.Src, 'lib')), 'the library is not part of the project');
  var Said: string:= First.Lint(['--rule', RULE]);
  Assert.Contains(Said, '"' + RULE + '"', 'findings of a rule');
  Assert.AreEqual(Said, TDLSharedFixture.LintProject(FOLDER).Lint(['--rule', RULE]), 'the second lint');
  Assert.AreEqual(First.Db, TDLSharedFixture.LintProject(FOLDER).Db);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLSharedFixtureTest);

end.
