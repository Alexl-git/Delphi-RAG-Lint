unit DLT.Dlbattery.ELog;

/// <summary>The battery names the EurekaLog entries that came while it ran.</summary>
/// <remarks>Written files in the layout of EurekaLog 7; nothing of this account's own reports is read. Category dlbattery.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DLB.ELog.</summary>
  [TestFixture]
  [Category('dlbattery')]
  TDLTDlbatteryELogTest = class
  public
    /// <summary>A second entry, an entry that counted up and a new file are reported once each, with class, message and parameters. Control: without a change nothing is.</summary>
    [Test] procedure NewEntriesAreNamed;
    /// <summary>A file a program has open for writing is read; a folder that is not there has no entries.</summary>
    [Test] procedure OpenFileAndNoFolder;
    /// <summary>The summary says so when nothing is new, and lists what is.</summary>
    [Test] procedure ReportSaysBoth;
    /// <summary>`DLBattery.exe run` names a report that came while it ran, before its verdict, and stays green. Control: a report from before the run is not named.</summary>
    [Test] procedure RunNamesWhatCame;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.SyncObjs,
  DLB.ELog,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.BuiltExes,
  DLT.Temp;

const
  FIXTURE = 'elog';

function Entry(const pDate, pType: string; pCount: Integer): string;
begin
  Result:= string.Join(#13#10, ['EurekaLog 7.17.0.0 149A2E 1DC402', '', 'Application:', '-----', '  1.1 Start Date      : ' + pDate,
    '  1.4 Parameters      : --include:t4fs1', '', 'Exception:', '-----', '  2.1 Date          : ' + pDate, '  2.5 Type          : ' + pType,
    '  2.6 Message       : first line', '                      second line.', '  2.7 ID            : 01685CCB', '  2.8 Count         : ' + pCount.ToString, '', '']);
end;

function NewFile(const pRoot, pProgram: string): string;
begin
  TDirectory.CreateDirectory(TPath.Combine(pRoot, pProgram + '.exe'));
  Result:= TPath.Combine(pRoot, pProgram + '.exe\' + pProgram + '.el');
end;

procedure TDLTDlbatteryELogTest.NewEntriesAreNamed;
begin
  var Root: string:= TDLTemp.NewTestDir(FIXTURE, 'new');
  var F: string:= NewFile(Root, 'DLTester1');
  TFile.WriteAllText(F, Entry('Mon', 'EOld', 1) + Entry('Tue', 'ECounts', 1), TEncoding.UTF8);
  var L: TDLBELog:= TDLBELog.Create(Root);
  try
    Assert.AreEqual<Integer>(0, Length(L.NewEntries), 'control: nothing changed');
    TFile.WriteAllText(F, Entry('Mon', 'EOld', 1) + Entry('Tue', 'ECounts', 2) + Entry('Wed', 'EInOutError', 1), TEncoding.UTF8);
    TFile.WriteAllText(NewFile(Root, 'drag-lint'), Entry('Thu', 'EAccessViolation', 1), TEncoding.UTF8);
    var N: TArray<string>:= L.NewEntries;
    var All: string:= string.Join('/', N);
    Assert.AreEqual<Integer>(3, Length(N), All);
    Assert.IsFalse(All.Contains('EOld'), 'the old one: ' + All);
    Assert.IsTrue(All.Contains('DLTester1.el | Tue | ECounts: first line second line. | ID 01685CCB, count 2 | --include:t4fs1'), All);
    Assert.IsTrue(All.Contains('DLTester1.el | Wed | EInOutError: '), All);
    Assert.IsTrue(All.Contains('drag-lint.el | Thu | EAccessViolation: '), All);
  finally
    L.Free;
  end;
end;

procedure TDLTDlbatteryELogTest.OpenFileAndNoFolder;
begin
  var Root: string:= TDLTemp.NewTestDir(FIXTURE, 'open');
  var L: TDLBELog:= TDLBELog.Create(TPath.Combine(Root, 'none'));
  try
    Assert.AreEqual<Integer>(0, Length(L.NewEntries), 'no folder');
  finally
    L.Free;
  end;
  L:= TDLBELog.Create(Root);
  try
    var Bytes: TBytes:= TEncoding.ASCII.GetBytes(Entry('Mon', 'EWriting', 1));
    var Writer: TFileStream:= TFileStream.Create(NewFile(Root, 'a'), fmCreate or fmShareDenyNone);
    try
      Writer.WriteBuffer(Bytes, Length(Bytes));
      Assert.AreEqual<Integer>(1, Length(L.NewEntries), 'a file that is open for writing');
    finally
      Writer.Free;
    end;
  finally
    L.Free;
  end;
end;

procedure TDLTDlbatteryELogTest.ReportSaysBoth;
begin
  Assert.Contains(TDLBELog.Report(nil), 'no new entry');
  var Text: string:= TDLBELog.Report(['one', 'two']);
  Assert.IsTrue(Text.Contains('2 NEW ENTRIES') and Text.Contains(#13#10'    one'#13#10'    two'), Text);
  Assert.IsTrue(TDLBELog.Report(['one']).Contains('1 NEW ENTRY '), TDLBELog.Report(['one']));
end;

procedure TDLTDlbatteryELogTest.RunNamesWhatCame;
const
  PLANT = 'hygplant';
  RUN_MS = 600_000;
  STEP_MS = 500;
begin
  var Dir: string:= TDLTemp.NewTestDir(FIXTURE, 'run');
  var F: string:= NewFile(TPath.Combine(Dir, 'Neos Eureka S.r.l\EurekaLog\Bug Reports'), 'Planted');
  TFile.WriteAllText(F, Entry('Mon', 'EBefore', 1), TEncoding.ASCII);
  var Ended: TEvent:= TEvent.Create(nil, True, False, '');
  { one more report each half second: at least one of them comes between the start and the end of the run }
  var Writer: TThread:= TThread.CreateAnonymousThread(procedure
    begin
      var N: Integer:= 0;
      while Ended.WaitFor(STEP_MS) = wrTimeout do
      begin
        Inc(N);
        try
          TFile.AppendAllText(F, Entry('T' + N.ToString, 'EDuring', 1), TEncoding.ASCII);
        except
          on E: Exception do Continue;  // dl:ok try-except-swallowed -- REVIEWED 2026-12-30 TESTER314: DLBattery reads the file at this moment; the next half second writes again
        end;
      end;
    end);
  Writer.FreeOnTerminate:= False;
  var OldAppData: string:= GetEnvironmentVariable('APPDATA');
  var R: TDLProcResult;
  try
    SetEnvironmentVariable('APPDATA', PChar(Dir));
    Writer.Start;
    try
      R:= RunDLBattery(['run', '--repo', TDLPaths.RepoRoot, '--no-build', '--tester', TPath.GetFileNameWithoutExtension(ParamStr(0)),
        '--exe', TDLPaths.EngineExe, '--categories', PLANT], '', RUN_MS);
    finally
      Ended.SetEvent;
      Writer.WaitFor;
    end;
  finally
    SetEnvironmentVariable('APPDATA', PChar(OldAppData));
    Writer.Free;
    Ended.Free;
  end;
  Assert.Contains(R.Both, 'Planted.el | T', 'named; ' + R.Both);
  Assert.IsFalse(R.Both.Contains('EBefore'), 'control: the old one; ' + R.Both);
  Assert.AreEqual(0, R.ExitCode, 'information, not a red; ' + R.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTDlbatteryELogTest);

end.
