unit DLT.V1691checkunit.Fixes;

/// <summary>1.69.1 CHECKUNIT: three engine defects around check-unit and helpers-of.
/// (1) parallel check-unit runs shared %TEMP%\draglint_checkunit; (2) an error located in an .inc file was reported only as the
/// generic DLX0001; (3) helpers-of read only the first --db, so a helper declared in the platform library was missed.</summary>
/// <remarks>Every engine call is a spawned engine (TDLPaths.EngineExe), because (1) is about processes. The compiler tests hold a
/// TT4eDcc slot and SKIP without rsvars. Category v1691checkunit.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The three defects, RED on the 1.69.0 engine and GREEN on the fix.</summary>
  [TestFixture]
  [Category('v1691checkunit')]
  TDLV1691CheckUnitFixesTest = class
  public
    /// <summary>Three check-unit processes at once (two clean units and one broken, same unit name, own project each): every
    /// run works in its own folder (the cfg folder named by DRAGLINT_DEBUG differs per run), each answers for its own unit, and no
    /// draglint_checkunit* folder is left in TEMP, the failed compile's included.</summary>
    [Test] procedure ParallelRunsUseTheirOwnFolders;
    /// <summary>A sequential run on a broken unit removes its folder too.</summary>
    [Test] procedure FailedRunLeavesNoFolder;
    /// <summary>A run removes the work folder a killed run left (its process no longer exists); the folder of a live process and
    /// a name without a process id stay.</summary>
    [Test] procedure DeadOwnerFoldersAreSwept;
    /// <summary>ParseLine keeps the file and line of a message located in an .inc file, whole or cut at 128 characters.</summary>
    [Test] procedure ParseLineReadsIncFiles;
    /// <summary>check-unit on a unit whose include file holds the error names the .inc file and its line, text and JSON; never
    /// the generic DLX0001.</summary>
    [Test] procedure IncErrorIsReportedAtItsFile;
    /// <summary>helpers-of T --db project --db library lists the helper declared in the library and the one in the project.</summary>
    [Test] procedure HelpersOfReadsEveryDb;
    /// <summary>The same db given twice, and a helper known to both dbs, are listed once; --json too.</summary>
    [Test] procedure HelpersOfDropsRepeats;
    /// <summary>HelpersOfCmdTail passes the library like DescendantsCmdTail, the engine answers for it, and the plugin uses it.</summary>
    [Test] procedure PluginPassesTheLibrary;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DRagLint.Core.Model,
  DRagLint.Diagnostics.CompileCheck,
  DLT.Paths,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T4e.Dcc,
  DLT.T4e10.Common,
  DragLint.Plugin.ReportText;

const
  RUNS = 3;
  DRPROJ = 'program App;'#13#10'uses uGood in ''uGood.pas'';'#13#10'begin'#13#10'end.'#13#10;
  GOOD = 'unit uGood;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  INC_FILE = 'broken.inc';
  INC_UNIT = 'unit uGood;'#13#10'interface'#13#10'{$I broken.inc}'#13#10'implementation'#13#10'end.'#13#10;
  INC_TEXT = 'var Broken: TNoSuchInc;'#13#10;
  DCC_CUT = 128;
  CUT_TAIL = 40; { what the name, the line number and the start of the message take of the cut }
  INC_PATH = 'C:\p\broken.inc';  // dl:ok hardcoded-absolute-path@de2d -- REVIEWED 2026-12-16 v1691 INT: text of a fixture compiler message; no file is opened
  DRIVE = 'C:\';  // dl:ok hardcoded-absolute-path@69a9 -- REVIEWED 2026-12-16 v1691 INT: text of a fixture compiler message; no file is opened
  INC_LINE = 7;
  CUT_LINE = 27;
  DEAD_PID = 2_147_483_644; { far above any process id Windows hands out }
  LIB_UNIT = 'unit Classes;'#13#10'interface'#13#10'type'#13#10'  TStringList = class'#13#10'  end;'#13#10 +
    '  TLibListHelper = class helper for TStringList'#13#10'  end;'#13#10'implementation'#13#10'end.'#13#10;
  PROJ_UNIT = 'unit PlMain;'#13#10'interface'#13#10'uses Classes;'#13#10'type'#13#10'  TPlThing = class'#13#10'  end;'#13#10 +
    '  TPlThingHelper = class helper for TPlThing'#13#10'  end;'#13#10 +
    '  TPlListHelper = class helper for TStringList'#13#10'  end;'#13#10'implementation'#13#10'end.'#13#10;

type
  /// <summary>One spawned engine run on its own thread.</summary>
  TCheckUnitRun = class(TThread)
  strict private
    FArgs: TArray<string>;
    FWork: string;
  protected
    procedure Execute; override;
  public
    Result: TDLProcResult;
    Failure: string;
    constructor Create(const pArgs: array of string; const pWork: string);
  end;

constructor TCheckUnitRun.Create(const pArgs: array of string; const pWork: string);
begin
  inherited Create(True);
  FArgs:= [];
  for var A: string in pArgs do FArgs:= FArgs + [A];
  FWork:= pWork;
end;

procedure TCheckUnitRun.Execute;
begin
  try
    Result:= TDLProcess.Run(TDLPaths.EngineExe, FArgs, FWork);
  except  // dl:ok try-except-swallowed@e0e6 -- REVIEWED 2026-12-16 v1691 INT: not swallowed: Failure carries it to the test, which prints it
    on E: Exception do Failure:= E.ClassName + ': ' + E.Message;
  end;
end;
/// <summary>The folders of the engine's compile work in pTemp.</summary>
function WorkFolders(const pTemp: string): TArray<string>;
begin
  Result:= TDirectory.GetDirectories(pTemp, 'draglint_checkunit*');
end;

/// <summary>Points TEMP and TMP of this process, and so of the engines it spawns, at pDir; returns the old values.</summary>
procedure UseTemp(const pDir: string; out pOldTemp, pOldTmp: string);
begin
  TDirectory.CreateDirectory(pDir);
  pOldTemp:= GetEnvironmentVariable('TEMP');  // dl-hyg:ok saved to restore it, nothing is written there
  pOldTmp:= GetEnvironmentVariable('TMP');  // dl-hyg:ok saved to restore it, nothing is written there
  SetEnvironmentVariable('TEMP', PChar(pDir));
  SetEnvironmentVariable('TMP', PChar(pDir));
end;

/// <summary>Restores what UseTemp changed.</summary>
procedure RestoreTemp(const pOldTemp, pOldTmp: string);
begin
  SetEnvironmentVariable('TEMP', PChar(pOldTemp));
  SetEnvironmentVariable('TMP', PChar(pOldTmp));
end;

/// <summary>The occurrences of pNeedle in pText.</summary>
function CountOf(const pText, pNeedle: string): Integer;
begin
  Result:= 0;
  var At: Integer:= pText.IndexOf(pNeedle);
  while At >= 0 do
  begin
    Inc(Result);
    At:= pText.IndexOf(pNeedle, At + Length(pNeedle));
  end;
end;

/// <summary>Writes one fixture project (App.dpr + uGood.pas = pUnit) into pDir.</summary>
procedure PutProject(pFx: TT4e10Fx; const pDir, pUnit: string);
begin
  pFx.Put(pDir + '\uGood.pas', pUnit);
  pFx.Put(pDir + '\App.dpr', DRPROJ);
end;

procedure TDLV1691CheckUnitFixesTest.ParallelRunsUseTheirOwnFolders;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass('SKIP: no rsvars');
    Exit;
  end;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('v1691cu');
  var OldDebug: string:= GetEnvironmentVariable('DRAGLINT_DEBUG');
  var OldTemp, OldTmp: string;
  var Tmp: string:= Fx.P('tmp');
  UseTemp(Tmp, OldTemp, OldTmp);
  try
    for var I: Integer:= 0 to RUNS - 1 do
      PutProject(Fx, 'p' + IntToStr(I), if I = 1 then 'unit uGood;'#13#10'interface'#13#10'var X: TNoSuch' + IntToStr(I) + ';'#13#10'implementation'#13#10'end.'#13#10 else GOOD);
    Fx.Put('x.sqlite', '');
    var Results: array[0..RUNS - 1] of TDLProcResult;
    var Errs: array[0..RUNS - 1] of string;
    var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- REVIEWED 2026-12-16 v1691 CHECKUNIT: the reference IS the held compiler slot
    SetEnvironmentVariable('DRAGLINT_DEBUG', '1');
    var Tasks: array[0..RUNS - 1] of TCheckUnitRun;
    for var I: Integer:= 0 to RUNS - 1 do
    begin
      Tasks[I]:= TCheckUnitRun.Create(['check-unit', Fx.P('p' + IntToStr(I) + '\uGood.pas'), '--project',
        Fx.P('p' + IntToStr(I) + '\App.dpr'), '--db', Fx.P('x.sqlite'), '--platform', 'win64', '--format', 'text'], Fx.Work);
      Tasks[I].Start;
    end;
    for var I: Integer:= 0 to RUNS - 1 do
    begin
      Tasks[I].WaitFor;
      Results[I]:= Tasks[I].Result;
      Errs[I]:= Tasks[I].Failure;
      Tasks[I].Free;
    end;
    Held:= nil;
    SetEnvironmentVariable('DRAGLINT_DEBUG', nil);
    for var I: Integer:= 0 to RUNS - 1 do
      Assert.AreEqual(Integer(if I = 1 then 1 else 0), Integer(Results[I].ExitCode), 'run ' + IntToStr(I) + ' answers for its own unit; ' + Results[I].Both + ' ' + Errs[I] + ' elapsed ' + IntToStr(Results[I].ElapsedMs) + ' timedout ' + BoolToStr(Results[I].TimedOut, True));
    Assert.Contains(Results[1].StdOut, 'TNoSuch1', 'the broken unit names its own error');
    Assert.AreEqual(0, Integer(Length(WorkFolders(Tmp))), 'no draglint_checkunit* folder is left in TEMP: ' + string.Join(', ', WorkFolders(Tmp)));
    var Dirs: TArray<string>:= nil;
    for var I: Integer:= 0 to RUNS - 1 do
    begin
      var M: TMatch:= TRegEx.Match(Results[I].StdErr, 'WORKDIR: (.+)');
      Assert.IsTrue(M.Success, 'run ' + IntToStr(I) + ' names its work folder (DRAGLINT_DEBUG); exit ' + IntToStr(Results[I].ExitCode) + ' ' + Results[I].Both);
      Dirs:= Dirs + [LowerCase(M.Groups[1].Value.Trim)];
    end;
    for var I: Integer:= 0 to RUNS - 1 do
      for var J: Integer:= I + 1 to RUNS - 1 do
        Assert.AreNotEqual(Dirs[I], Dirs[J], 'runs ' + IntToStr(I) + ' and ' + IntToStr(J) + ' share one work folder');
  finally
    SetEnvironmentVariable('DRAGLINT_DEBUG', if OldDebug = '' then nil else PChar(OldDebug));
    RestoreTemp(OldTemp, OldTmp);
    Fx.Free;
  end;
end;

procedure TDLV1691CheckUnitFixesTest.FailedRunLeavesNoFolder;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass('SKIP: no rsvars');
    Exit;
  end;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('v1691cufail');
  var OldTemp, OldTmp: string;
  var Tmp: string:= Fx.P('tmp');
  UseTemp(Tmp, OldTemp, OldTmp);
  try
    PutProject(Fx, 'p', 'unit uGood;'#13#10'interface'#13#10'var X: TNoSuchFail;'#13#10'implementation'#13#10'end.'#13#10);
    Fx.Put('x.sqlite', '');
    var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- REVIEWED 2026-12-16 v1691 CHECKUNIT: the reference IS the held compiler slot
    var R: TC4Res:= Fx.Run(['check-unit', Fx.P('p\uGood.pas'), '--project', Fx.P('p\App.dpr'), '--db', Fx.P('x.sqlite'), '--platform', 'win64', '--format', 'text']);
    Held:= nil;
    Assert.AreEqual(1, R.Code, 'premise: the compile fails; ' + R.Out);
    Assert.AreEqual(0, Integer(Length(WorkFolders(Tmp))), 'a failed run removes its work folder: ' + string.Join(', ', WorkFolders(Tmp)));
  finally
    RestoreTemp(OldTemp, OldTmp);
    Fx.Free;
  end;
end;

procedure TDLV1691CheckUnitFixesTest.DeadOwnerFoldersAreSwept;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass('SKIP: no rsvars');
    Exit;
  end;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('v1691cusweep');
  var OldTemp, OldTmp: string;
  var Tmp: string:= Fx.P('tmp');
  UseTemp(Tmp, OldTemp, OldTmp);
  try
    PutProject(Fx, 'p', GOOD);
    Fx.Put('x.sqlite', '');
    var Dead: string:= Tmp + '\draglint_checkunit_' + IntToStr(DEAD_PID) + '_0A1B2C3D';
    var Live: string:= Tmp + '\draglint_checkunit_' + IntToStr(GetCurrentProcessId) + '_0A1B2C3D';
    var Other: string:= Tmp + '\draglint_checkunit_notes';
    for var D: string in [Dead, Live, Other] do
    begin
      TDirectory.CreateDirectory(D + '\dcu');
      TFile.WriteAllText(D + '\dcu\uGood.dcu', 'x');
    end;
    var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- REVIEWED 2026-12-16 v1691 INT: the reference IS the held compiler slot
    var R: TC4Res:= Fx.Run(['check-unit', Fx.P('p\uGood.pas'), '--project', Fx.P('p\App.dpr'), '--db', Fx.P('x.sqlite'), '--platform', 'win64', '--format', 'text']);
    Held:= nil;
    Assert.AreEqual(0, R.Code, 'premise: the unit compiles; ' + R.Out);
    Assert.IsFalse(TDirectory.Exists(Dead), 'the folder of a process that no longer exists is removed');
    Assert.IsTrue(TFile.Exists(Live + '\dcu\uGood.dcu'), 'the folder of a live process is kept, files included');
    Assert.IsTrue(TDirectory.Exists(Other), 'a name without a process id is kept');
  finally
    RestoreTemp(OldTemp, OldTmp);
    Fx.Free;
  end;
end;

procedure TDLV1691CheckUnitFixesTest.ParseLineReadsIncFiles;
begin
  var F: TCompilerFinding;
  Assert.IsTrue(TCompileChecker.ParseLine(INC_PATH + '(' + IntToStr(INC_LINE) + ') Error: E2003 Undeclared identifier: ''X''', F), 'dcc native');
  Assert.AreEqual(INC_PATH, F.RawPath);
  Assert.AreEqual(INC_LINE, F.LineNo);
  Assert.AreEqual('E2003', F.Code);
  Assert.IsTrue(TCompileChecker.ParseLine('  broken.inc(' + IntToStr(INC_LINE) + '): error E2003: Undeclared identifier: ''X''', F), 'msbuild');
  Assert.AreEqual('broken.inc', F.RawPath);
  Assert.AreEqual(INC_LINE, F.LineNo);
  var Dir: string:= DRIVE + StringOfChar('x', DCC_CUT - CUT_TAIL);
  Assert.IsTrue(TCompileChecker.ParseLine(Dir + '\broken.inc(' + IntToStr(CUT_LINE) + ')Error: E2003 Undeclared identifier: ''X''', F), 'cut after the closing bracket');
  Assert.AreEqual(Dir + '\broken.inc', F.RawPath);
  Assert.AreEqual(CUT_LINE, F.LineNo);
  Assert.IsTrue(TCompileChecker.ParseLine(Dir + '\broken.inc(2Error: E2003 Undeclared identifier: ''X''', F), 'cut inside the number');
  Assert.AreEqual(Dir + '\broken.inc', F.RawPath);
  Assert.AreEqual(0, F.LineNo, '2 may be the start of 27: the line is unknown, not invented');
end;

procedure TDLV1691CheckUnitFixesTest.IncErrorIsReportedAtItsFile;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass('SKIP: no rsvars');
    Exit;
  end;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('v1691cuinc');
  try
    PutProject(Fx, 'p', INC_UNIT);
    Fx.Put('p\' + INC_FILE, INC_TEXT);
    Fx.Put('x.sqlite', '');
    var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- REVIEWED 2026-12-16 v1691 CHECKUNIT: the reference IS the held compiler slot
    var T: TC4Res:= Fx.Run(['check-unit', Fx.P('p\uGood.pas'), '--project', Fx.P('p\App.dpr'), '--db', Fx.P('x.sqlite'), '--platform', 'win64', '--format', 'text']);
    var J: TC4Res:= Fx.Run(['check-unit', Fx.P('p\uGood.pas'), '--project', Fx.P('p\App.dpr'), '--db', Fx.P('x.sqlite'), '--platform', 'win64', '--format', 'json']);
    Held:= nil;
    Assert.AreEqual(1, T.Code, 'a failed compile is never clean; ' + T.Out);
    Assert.Contains(T.Out, 'broken.inc(1): Error E2003', 'the error at its real file and line; ' + T.Out);
    Assert.Contains(T.Out, 'the compile stopped in broken.inc', 'the summary names the include file; ' + T.Out);
    Assert.DoesNotContain(T.Out, 'DLX0001', 'not the generic failure; ' + T.Out);
    Assert.Contains(J.Out, 'broken.inc","line":1', 'the JSON row; ' + J.Out);
    Assert.DoesNotContain(J.Out, 'DLX0001', J.Out);
  finally
    Fx.Free;
  end;
end;

/// <summary>Indexes the helpers fixture (project + library) into pFx and returns the two db paths.</summary>
procedure IndexHelpers(pFx: TT4e10Fx; out pProj, pLib: string);
begin
  pFx.Put('lib\Classes.pas', LIB_UNIT);
  pFx.Put('src\PlMain.pas', PROJ_UNIT);
  pLib:= pFx.P('lib.sqlite');
  pProj:= pFx.P('proj.sqlite');
  Assert.AreEqual(0, pFx.Run(['index', pFx.P('lib'), '--db', pLib, '--library-db', 'none']).Code, 'index lib');
  Assert.AreEqual(0, pFx.Run(['index', pFx.P('src'), '--db', pProj, '--library-db', 'none']).Code, 'index project');
end;

procedure TDLV1691CheckUnitFixesTest.HelpersOfReadsEveryDb;
begin
  var Fx: TT4e10Fx:= TT4e10Fx.Create('v1691helpers');
  try
    var Proj, Lib: string;
    IndexHelpers(Fx, Proj, Lib);
    var Only: string:= Fx.Run(['helpers-of', 'TStringList', '--db', Proj]).Out;
    Assert.Contains(Only, 'TPlListHelper', 'control: the first db alone knows its own helper; ' + Only);
    Assert.DoesNotContain(Only, 'TLibListHelper', 'control: and not the library one');
    var Both: string:= Fx.Run(['helpers-of', 'TStringList', '--db', Proj, '--db', Lib]).Out;
    Assert.Contains(Both, 'TLibListHelper', 'the helper declared in the second db; ' + Both);
    Assert.Contains(Both, 'TPlListHelper', 'the first db keeps its own; ' + Both);
    var Json: string:= Fx.Run(['helpers-of', 'TStringList', '--json', '--db', Proj, '--db', Lib]).Out;
    Assert.Contains(Json, '"helper":"TLibListHelper"', 'json too; ' + Json);
  finally
    Fx.Free;
  end;
end;

procedure TDLV1691CheckUnitFixesTest.HelpersOfDropsRepeats;
begin
  var Fx: TT4e10Fx:= TT4e10Fx.Create('v1691helpdup');
  try
    var Proj, Lib: string;
    IndexHelpers(Fx, Proj, Lib);
    var Twice: string:= Fx.Run(['helpers-of', 'TStringList', '--db', Proj, '--db', Lib, '--db', Lib]).Out;
    Assert.AreEqual(1, CountOf(Twice, 'TLibListHelper'), 'the library listed twice gives one row; ' + Twice);
    Assert.AreEqual(1, CountOf(Twice, 'TPlListHelper'), Twice);
    var Same: string:= Fx.Run(['helpers-of', 'TPlThing', '--db', Proj, '--db', Proj]).Out;
    Assert.AreEqual(1, CountOf(Same, 'TPlThingHelper'), 'the project db twice gives one row; ' + Same);
    var One: string:= Fx.Run(['helpers-of', 'TPlThing', '--db', Proj]).Out;
    Assert.AreEqual(One.Trim, Same.Trim, 'a project type lists the same rows with a second db or without it');
    var Json: string:= Fx.Run(['helpers-of', 'TStringList', '--json', '--db', Proj, '--db', Lib, '--db', Lib]).Out;
    Assert.AreEqual(1, CountOf(Json, 'TLibListHelper'), 'json: one row; ' + Json);
  finally
    Fx.Free;
  end;
end;

procedure TDLV1691CheckUnitFixesTest.PluginPassesTheLibrary;
begin
  Assert.AreEqual('helpers-of "T" --db "p" --db "l"', HelpersOfCmdTail('T', 'p', 'l'));
  Assert.AreEqual('helpers-of "T" --db "p"', HelpersOfCmdTail('T', 'p', ''), 'no library resolved: the project index alone');
  Assert.AreEqual('helpers-of "T" --db "p"', HelpersOfCmdTail('T', 'p', 'P'), 'the same file twice is one --db');
  var Editor: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.Editor.pas'));
  Assert.IsTrue(TRegEx.IsMatch(Editor, 'HelpersOfCmdTail\(T, Db, DLExistingLibraryDb\)'), 'Helpers of Type uses the builder');
  var Fx: TT4e10Fx:= TT4e10Fx.Create('v1691helpplug');
  try
    var Proj, Lib: string;
    IndexHelpers(Fx, Proj, Lib);
    var Words: TArray<string>:= nil;
    for var M: TMatch in TRegEx.Matches(HelpersOfCmdTail('TStringList', Proj, Lib), '"([^"]*)"|(\S+)') do
      Words:= Words + [M.Value.Trim(['"'])];
    Assert.Contains(TDLProcess.Run(TDLPaths.EngineExe, Words, Fx.Work).Both, 'TLibListHelper', 'the engine answers for the library helper through the plugin command');
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV1691CheckUnitFixesTest);

end.