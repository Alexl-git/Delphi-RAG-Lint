unit DLT.V260guidesk26.PrivateDesktop;

/// <summary>Guard: a DLTester area that opens a window must run it on a private desktop, never on the owner's (lane v260 GUIDESK26).</summary>
/// <remarks>MENUENTER25 moved the menu tests to TDLGuiApp.OnPrivateDesktop; the other GuiDriver areas still opened dl-console.exe on the
/// desktop the owner works on. The scan reads every unit under tests\dltester\areas. An opener is a unit that creates a TDLGuiApp, or that
/// starts a GUI program (dl-console, drag-lint-view, dl-field-repo) through a process call, or enumerates top-level windows. A routine
/// that creates a TDLGuiApp must itself call OnOwnDesktop or OnPrivateDesktop; any other opener must call one of them somewhere.
/// Child processes follow the thread desktop (DLT.Process), so a body on the private desktop starts its programs there.</remarks>

interface

uses
  System.Generics.Collections;

type
  /// <summary>Reads test units as text and names the ones that would open a window on the visible desktop.</summary>
  TDLGuiDeskScan = class
  public
    /// <summary>Whether a unit opens a window (creates a TDLGuiApp, runs a GUI program or enumerates windows).</summary>
    /// <param name="pFileName">File name only; the exemption list is keyed on it.</param>
    /// <param name="pText">The unit's source.</param>
    /// <returns>True for an opener; false for an exempt file or one that opens nothing.</returns>
    class function IsOpener(const pFileName, pText: string): Boolean; static;
    /// <summary>The routines or files of one unit that open a window outside a private desktop.</summary>
    /// <param name="pFileName">File name only.</param>
    /// <param name="pText">The unit's source.</param>
    /// <returns>One line per offender, empty when the unit is clean or not an opener.</returns>
    class function Offenders(const pFileName, pText: string): TArray<string>; static;
    /// <summary>Scans every .pas under a folder.</summary>
    /// <param name="pAreasDir">The areas folder.</param>
    /// <param name="pOpeners">Receives the file name of every opener found; may be nil.</param>
    /// <returns>All offenders of all units.</returns>
    class function ScanFolder(const pAreasDir: string; const pOpeners: TList<string>): TArray<string>; static;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.RegularExpressions,
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.GuiDriver,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  PROBE_VAR = 'DLTESTER_DESKTOP_PROBE';
  CREATE_APP = 'TDLGuiApp\.Create\(';
  WRAPPED = '(OnPrivateDesktop|OnOwnDesktop)\(';
  GUI_EXE = 'drag-lint-view\.exe|dl-console\.exe|dl-field-repo\.exe';
  STARTS_PROCESS = 'TDLProcess\.Run\(|TT4e10Bg|CreateProcess\(|TDLAsyncProcess';
  ROUTINE_START = '^(class\s+)?(procedure|function|constructor|destructor)\s';
  { units that name a GUI exe but open no window: the reason is the contract }
  EXEMPT: array[0..5] of string = (
    'DLT.V270idefix27.Messages.pas',  // names the viewer in a comment; the programs it runs are the engine's index and ask
    'DLT.T2o1.ViewhostStage.pas',   // runs stage-engine.ps1 over fake files; the viewer is never started
    'DLT.T5cs4.V160Chartframe.pas',  // a synthetic path string for a parser test; nothing is started
    'DLT.T4e.BuiltExes.pas',  // builds dl-console.exe and returns its path; the only program it runs is the console tool DLBattery.exe
    'DLT.V250lspexit25.ExitPolicy.pas',  // only watches for a WerFault window of DelphiLSP; the test opens none
    'DLT.V311guiconv.Win.pas'  // only looks at windows; DLT.V311guiconv.Editor.pas starts the editor, inside OnPrivateDesktop of RunDriver
  );
  PLANT_TEXT_A = 'procedure TFoo.Bar;'#13#10'begin'#13#10'  App := TDLGuiApp.Create(Exe, []);'#13#10'end;'#13#10;
  PLANT_TEXT_B = 'procedure TFoo.Bar;'#13#10'begin'#13#10'  TDLGuiApp.OnOwnDesktop('#13#10'    procedure'#13#10'    begin'#13#10 +
    '      App := TDLGuiApp.Create(Exe, []);'#13#10'    end);'#13#10'end;'#13#10;
  PLANT_TEXT_C = 'procedure TFoo.Bar;'#13#10'begin'#13#10'  TDLProcess.Run(''C:\x\drag-lint-view.exe'', [], '''', 1000);'#13#10'end;'#13#10;

type
  /// <summary>Runs the scan over the real areas and over planted units.</summary>
  [TestFixture]
  [Category('v260guidesk26')]
  TDLTV260GuiDeskTest = class
  public
    /// <summary>No test unit of tests\dltester\areas opens a window outside a private desktop.</summary>
    [Test] procedure Areas_EveryWindowOpenerRunsOnAPrivateDesktop;
    /// <summary>The scan sees the known GuiDriver areas and the viewer areas as openers (it is not vacuous).</summary>
    [Test] procedure Scan_ListsTheKnownOpeners;
    /// <summary>Control: a planted routine that creates a TDLGuiApp without a private desktop is named.</summary>
    [Test] procedure Control_PlantedUnwrappedAreaIsFlagged;
    /// <summary>Control: the same routine inside OnOwnDesktop is clean, and the scan still counts it as an opener.</summary>
    [Test] procedure Control_PlantedWrappedAreaIsClean;
    /// <summary>Control: a planted unit that runs a GUI program through TDLProcess.Run without a private desktop is named.</summary>
    [Test] procedure Control_PlantedViewerRunIsFlagged;
    /// <summary>A child process started on the private desktop works on it; one started elsewhere works on Default.</summary>
    [Test] procedure Child_FollowsTheThreadDesktop;
    /// <summary>The desktop of this process has a name; Child_FollowsTheThreadDesktop runs this test in a child and reads the name from the file in DLTESTER_DESKTOP_PROBE.</summary>
    [Test] procedure Probe_NamesItsDesktop;
  end;

{ The unit cut into routines: a chunk starts at a line that begins a routine at column 0. }
function SplitRoutines(const pText: string): TArray<string>;
var
  Chunks: TList<string>;
  Current: TStringBuilder;
begin
  Chunks := TList<string>.Create;
  Current := TStringBuilder.Create;
  try
    var StartRx: TRegEx := TRegEx.Create(ROUTINE_START);
    for var Line: string in pText.Split([#10]) do
    begin
      if StartRx.IsMatch(Line) then
      begin
        Chunks.Add(Current.ToString);
        Current.Clear;
      end;
      Current.Append(Line).Append(#10);
    end;
    Chunks.Add(Current.ToString);
    Result := Chunks.ToArray;
  finally
    Current.Free;
    Chunks.Free;
  end;
end;
class function TDLGuiDeskScan.IsOpener(const pFileName, pText: string): Boolean;
begin
  Result := False;
  for var Name: string in EXEMPT do
    if SameText(Name, pFileName) then
      Exit;
  Result := TRegEx.IsMatch(pText, CREATE_APP) or TRegEx.IsMatch(pText, 'EnumWindows\(') or
    (TRegEx.IsMatch(pText, GUI_EXE) and TRegEx.IsMatch(pText, STARTS_PROCESS));
end;

class function TDLGuiDeskScan.Offenders(const pFileName, pText: string): TArray<string>;
var
  Found: TList<string>;
  Head: string;
begin
  Found := TList<string>.Create;
  try
    if IsOpener(pFileName, pText) then
    begin
      var CreateRx: TRegEx := TRegEx.Create(CREATE_APP);
      var WrappedRx: TRegEx := TRegEx.Create(WRAPPED);
      for var Routine: string in SplitRoutines(pText) do
        if CreateRx.IsMatch(Routine) and not WrappedRx.IsMatch(Routine) then
        begin
          Head := Routine.Substring(0, Routine.IndexOf(#10)).TrimRight;
          Found.Add(pFileName + ': ' + Head + ' creates a TDLGuiApp outside OnOwnDesktop');
        end;
      if (Found.Count = 0) and not TRegEx.IsMatch(pText, WRAPPED) then
        Found.Add(pFileName + ' opens a window and never uses OnOwnDesktop or OnPrivateDesktop');
    end;
    Result := Found.ToArray;
  finally
    Found.Free;
  end;
end;

class function TDLGuiDeskScan.ScanFolder(const pAreasDir: string; const pOpeners: TList<string>): TArray<string>;
var
  All: TList<string>;
begin
  All := TList<string>.Create;
  try
    for var F: string in TDirectory.GetFiles(pAreasDir, '*.pas', TSearchOption.soAllDirectories) do
    begin
      var Name: string := TPath.GetFileName(F);
      var Text: string := TFile.ReadAllText(F);
      if Assigned(pOpeners) and IsOpener(Name, Text) then
        pOpeners.Add(Name);
      All.AddRange(Offenders(Name, Text));
    end;
    Result := All.ToArray;
  finally
    All.Free;
  end;
end;

procedure TDLTV260GuiDeskTest.Areas_EveryWindowOpenerRunsOnAPrivateDesktop;
begin
  var Bad: TArray<string> := TDLGuiDeskScan.ScanFolder(TDLPaths.Repo('tests\dltester\areas'), nil);
  Assert.IsTrue(Length(Bad) = 0, 'areas that would open a window on the owner desktop: ' + string.Join('; ', Bad));
end;

procedure TDLTV260GuiDeskTest.Scan_ListsTheKnownOpeners;
const
  KNOWN: array[0..11] of string = ('DLT.V170console.Gui.pas', 'DLT.V170console.Join.pas', 'DLT.V210celog.ErrorReport.pas',
    'DLT.V210n49b.ConsoleSearch.pas', 'DLT.V210r19.SettingsGui.pas', 'DLT.V210r21.Gui.pas', 'DLT.V210r22.Confirm.pas',
    'DLT.V220g14.Gui.pas', 'DLT.V220r20gui.McpTab.pas', 'DLT.V169ttreconview.Gui.pas', 'DLT.T4e10.V160Viewhost.pas',
    'DLT.V240viewel24.DeadParent.pas');
var
  Openers: TList<string>;
begin
  Openers := TList<string>.Create;
  try
    TDLGuiDeskScan.ScanFolder(TDLPaths.Repo('tests\dltester\areas'), Openers);
    for var Opener: string in KNOWN do
      Assert.IsTrue(Openers.Contains(Opener), 'the scan misses the opener ' + Opener + '; it found ' + IntToStr(Openers.Count));
  finally
    Openers.Free;
  end;
end;

procedure TDLTV260GuiDeskTest.Control_PlantedUnwrappedAreaIsFlagged;
begin
  var Bad: TArray<string> := TDLGuiDeskScan.Offenders('DLT.Planted.pas', PLANT_TEXT_A);
  Assert.IsTrue(Length(Bad) = 1, 'one offender');
  Assert.IsTrue(Bad[0].Contains('TFoo.Bar'), Bad[0]);
end;

procedure TDLTV260GuiDeskTest.Control_PlantedWrappedAreaIsClean;
begin
  Assert.IsTrue(TDLGuiDeskScan.IsOpener('DLT.Planted.pas', PLANT_TEXT_B), 'still an opener');
  Assert.IsTrue(Length(TDLGuiDeskScan.Offenders('DLT.Planted.pas', PLANT_TEXT_B)) = 0, 'no offender');
end;

procedure TDLTV260GuiDeskTest.Control_PlantedViewerRunIsFlagged;
begin
  Assert.IsTrue(Length(TDLGuiDeskScan.Offenders('DLT.Planted.pas', PLANT_TEXT_C)) = 1, 'one offender');
end;

/// <summary>Runs this tester as a child for the probe test alone and returns the desktop the child reports.</summary>
/// <param name="pName">Name of the scratch folder of this run.</param>
/// <returns>The desktop name, or what the child printed when it wrote no answer.</returns>
function DesktopOfChild(const pName: string): string;
const
  CHILD_TIMEOUT_MS = 60_000;
  PROBE_TEST = 'DLT.V260guidesk26.PrivateDesktop.TDLTV260GuiDeskTest.Probe_NamesItsDesktop';
begin
  var Dir: string := TDLTemp.NewTestDir('V260GuiDesk', pName);
  var Answer: string := TPath.Combine(Dir, 'desktop.txt');
  var Names: TArray<string> := [PROBE_VAR, 'DLTESTER_TEMP', 'DLTESTER_RESULTS'];
  var Values: TArray<string> := [Answer, TPath.Combine(Dir, 'run'), TPath.Combine(Dir, 'results.tsv')];
  var Saved: TArray<string> := [];
  for var I: Integer := 0 to High(Names) do
  begin
    Saved := Saved + [GetEnvironmentVariable(Names[I])];
    SetEnvironmentVariable(PChar(Names[I]), PChar(Values[I]));
  end;
  try
    var R: TDLProcResult := TDLProcess.Run(ParamStr(0), ['--exitbehavior:Continue', '--xml:' + TPath.Combine(Dir, 'child.xml'), '--run:' + PROBE_TEST], Dir, CHILD_TIMEOUT_MS);
    Result := if TFile.Exists(Answer) then TFile.ReadAllText(Answer) else 'no answer: ' + R.Both;
  finally
    for var I: Integer := 0 to High(Names) do
      SetEnvironmentVariable(PChar(Names[I]), if Saved[I] = '' then nil else PChar(Saved[I]));
  end;
end;

procedure TDLTV260GuiDeskTest.Child_FollowsTheThreadDesktop;
var
  Inside: string;
begin
  var Outside: string := DesktopOfChild('outside');
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      Inside := DesktopOfChild('inside');
    end);
  Assert.AreEqual('Default', Outside, 'a child of the test thread');
  Assert.IsTrue(Inside.StartsWith('dltester'), 'a child started inside OnOwnDesktop works on the private desktop; got "' + Inside + '"');
end;

procedure TDLTV260GuiDeskTest.Probe_NamesItsDesktop;
var
  Buffer: array[0..255] of Char;
  Needed: DWORD;
begin
  Assert.IsTrue(GetUserObjectInformation(GetThreadDesktop(GetCurrentThreadId), UOI_NAME, @Buffer, SizeOf(Buffer), Needed), 'the desktop has a name');
  var Answer: string := GetEnvironmentVariable(PROBE_VAR);
  if Answer <> '' then
    TFile.WriteAllText(Answer, PChar(@Buffer));
end;
initialization
  TDUnitX.RegisterTestFixture(TDLTV260GuiDeskTest);

end.