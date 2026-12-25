unit DLT.Dlbattery.Build;

/// <summary>How the tester and the programs it starts are built: the engine unit list, the full rebuild after a source went back in time, one build at a time.</summary>
/// <remarks>White-box on DLB.Build and DLT.T4e.BuiltExes with planted files and a stub build; no compiler runs. Category dlbattery.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The build rules.</summary>
  [TestFixture]
  [Category('dlbattery')]
  TDLTDlbatteryBuildTest = class
  public
    /// <summary>A source that is older than at the last good build is reported, so the build compiles everything (dcc64 -M would keep the old .dcu). Controls: unchanged, newer, new and deleted sources are not.</summary>
    [Test] procedure SourceThatWentBackIsReported;
    /// <summary>The unit list leaves out the {$IFDEF DL_EUREKALOG} block at the head of the uses clause and comments, and makes every path absolute.</summary>
    [Test] procedure EngineUnitsDropsTheEurekaLogBlock;
    /// <summary>Several callers of EnsureBuilt on a missing program: one build, and every caller gets the complete file.</summary>
    [Test] procedure ParallelCallersShareOneBuild;
    /// <summary>A current program is not built again, so a shard never replaces an exe another shard has started. Control: a stale one is.</summary>
    [Test] procedure CurrentProgramIsNotBuilt;
    /// <summary>A build that fails raises with the reason.</summary>
    [Test] procedure FailedBuildRaises;
    /// <summary>No test unit names build_dl_console.bat or build_view_host.bat in a string, except the one that reads its text: DLT.T4e.BuiltExes takes them from DLB.Programs. Control: the scan sees a planted one.</summary>
    [Test] procedure OnlyTheSharedHelperBuildsTheConsole;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.SyncObjs,
  System.RegularExpressions,
  DLB.Build,
  DLT.Paths,
  DLT.T4e.BuiltExes,
  DLT.Temp;

procedure TDLTDlbatteryBuildTest.SourceThatWentBackIsReported;
begin
  var Dir: string:= TDLTemp.NewTestDir('Dlbattery', 'moved');
  for var N: string in ['same', 'newer', 'older', 'gone'] do
  begin
    TFile.WriteAllText(TPath.Combine(Dir, N + '.pas'), 'unit ' + N + ';', TEncoding.ASCII);
    TFile.SetLastWriteTimeUtc(TPath.Combine(Dir, N + '.pas'), EncodeDate(2026, 5, 5));
  end;
  var Before: TArray<string>:= TDLBBuild.SourceTimes([Dir, TPath.Combine(Dir, 'no-such-folder')]);
  Assert.AreEqual(4, Integer(Length(Before)), 'one line per source');
  Assert.AreEqual(0, Integer(Length(TDLBBuild.MovedBack(Before, TDLBBuild.SourceTimes([Dir])))), 'control: nothing changed');
  TFile.SetLastWriteTimeUtc(TPath.Combine(Dir, 'newer.pas'), EncodeDate(2026, 6, 6));
  TFile.Delete(TPath.Combine(Dir, 'gone.pas'));
  TFile.WriteAllText(TPath.Combine(Dir, 'added.pas'), 'unit added;', TEncoding.ASCII);
  Assert.AreEqual(0, Integer(Length(TDLBBuild.MovedBack(Before, TDLBBuild.SourceTimes([Dir])))), 'control: newer, new and deleted files do not count');
  TFile.SetLastWriteTimeUtc(TPath.Combine(Dir, 'older.pas'), EncodeDate(2026, 4, 4));
  Assert.AreEqual(TPath.Combine(Dir, 'older.pas').ToLower, string.Join('|', TDLBBuild.MovedBack(Before, TDLBBuild.SourceTimes([Dir]))));
end;

procedure TDLTDlbatteryBuildTest.EngineUnitsDropsTheEurekaLogBlock;
const
  DPR = 'program x;'#13#10'uses'#13#10'  {$IFDEF DL_EUREKALOG}'#13#10'  EMemLeaks,'#13#10'  {$ENDIF DL_EUREKALOG}'#13#10 +
    '  System.SysUtils, // the RTL, first'#13#10'  A.B in ''..\core\A.B.pas'' {Frame: TFrame};'#13#10'begin'#13#10'end.';
begin
  var Text: string:= TDLBBuild.EngineUnits(DPR, 'C:\r\src\cli');
  Assert.IsFalse(Text.Contains('EMemLeaks'), 'the tester has its own EurekaLog block; ' + Text);
  Assert.Contains(Text, '  System.SysUtils,');
  Assert.Contains(Text, '  A.B in ''C:\r\src\core\A.B.pas'',');
end;

{ A caller in its own thread; pSeen gets the text of the file it was given, or the exception. }
function Caller(const pExe: string; const pBuild: TFunc<string>; pSeen: PString): TThread;
begin
  Result:= TThread.CreateAnonymousThread(
    procedure
    begin
      try
        pSeen^:= TFile.ReadAllText(EnsureBuilt('DlbatteryTest', ExtractFileDir(pExe), pExe,
          function: string
          begin
            Result:= if TFile.Exists(pExe) then '' else 'missing';
          end, pBuild));
      except
        on E: Exception do pSeen^:= E.ClassName + ': ' + E.Message;
      end;
    end);
  Result.FreeOnTerminate:= False;
end;

procedure TDLTDlbatteryBuildTest.ParallelCallersShareOneBuild;
const
  CALLERS = 4;
  HALF_MS = 300;
  WHOLE = 'first half, second half';
begin
  var Exe: string:= TPath.Combine(TDLTemp.NewTestDir('Dlbattery', 'once'), 'prog.exe');
  var Builds: Integer:= 0;
  var Build: TFunc<string>:=
    function: string
    begin
      TInterlocked.Increment(Builds);
      TFile.WriteAllText(Exe, 'first half'); { a linker creates the file before it is complete }
      Sleep(HALF_MS);
      TFile.WriteAllText(Exe, WHOLE);
      Result:= '';
    end;
  var Seen: array[0..CALLERS - 1] of string;
  var Threads: array[0..CALLERS - 1] of TThread;
  for var I: Integer:= 0 to CALLERS - 1 do Threads[I]:= Caller(Exe, Build, @Seen[I]);
  for var I: Integer:= 0 to CALLERS - 1 do
  begin
    Threads[I].Start;
    Sleep(HALF_MS div CALLERS);
  end;
  for var I: Integer:= 0 to CALLERS - 1 do
  begin
    Threads[I].WaitFor;
    Threads[I].Free;
  end;
  Assert.AreEqual(1, Builds, 'number of builds');
  for var S: string in Seen do Assert.AreEqual(WHOLE, S, 'what a caller found in the file');
end;

procedure TDLTDlbatteryBuildTest.CurrentProgramIsNotBuilt;
begin
  var Exe: string:= TPath.Combine(TDLTemp.NewTestDir('Dlbattery', 'current'), 'prog.exe');
  TFile.WriteAllText(Exe, 'x');
  var Builds: Integer:= 0;
  var Stale: string:= '';
  var IsStale: TFunc<string>:=
    function: string
    begin
      Result:= Stale;
    end;
  var Build: TFunc<string>:=
    function: string
    begin
      Inc(Builds);
      Result:= '';
    end;
  Assert.AreEqual(Exe, EnsureBuilt('DlbatteryTest', ExtractFileDir(Exe), Exe, IsStale, Build));
  Assert.AreEqual(0, Builds, 'a current exe');
  Stale:= 'older than its sources';
  EnsureBuilt('DlbatteryTest', ExtractFileDir(Exe), Exe, IsStale, Build);
  Assert.AreEqual(1, Builds, 'control: a stale exe');
end;

procedure TDLTDlbatteryBuildTest.FailedBuildRaises;
begin
  var Exe: string:= TPath.Combine(TDLTemp.NewTestDir('Dlbattery', 'failed'), 'prog.exe');
  var Said: string:= '';
  try
    EnsureBuilt('DlbatteryTest', ExtractFileDir(Exe), Exe, function: string begin Result:= 'missing' end, function: string begin Result:= 'E2003 at line 7' end);
  except
    on E: EFileNotFoundException do Said:= E.Message;
  end;
  Assert.IsTrue(Said.Contains('missing') and Said.Contains('E2003 at line 7'), Said);
end;

procedure TDLTDlbatteryBuildTest.OnlyTheSharedHelperBuildsTheConsole;

  { A string literal that names the bat; prose about it is no build. }
  function Builds(const pText: string): Boolean;
  begin
    Result:= TRegEx.IsMatch(pText, '''[^''\r\n]*\\build_(dl_console|view_host)\.bat''', [roIgnoreCase]);
  end;

begin
  Assert.IsTrue(Builds('Run(''build\build_dl_' + 'console.bat'')'), 'control: a planted call');
  Assert.IsTrue(Builds('Run(''build\build_view_' + 'host.bat'')'), 'control: a planted call of the other one');
  Assert.IsFalse(Builds('// built by build\build_dl_' + 'console.bat, once'), 'control: a comment');
  var Found: TArray<string>:= [];
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\dltester\areas'), '*.pas', TSearchOption.soAllDirectories) do
    if Builds(TFile.ReadAllText(F, TEncoding.ANSI)) then Found:= Found + [ExtractFileName(F)];
  { ViewhostStage only reads the text of the file }
  Assert.AreEqual('DLT.T2o1.ViewhostStage.pas', string.Join(' ', Found), 'two shards would build the program at the same time; use DlConsoleExe or ViewHostExe');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTDlbatteryBuildTest);

end.
