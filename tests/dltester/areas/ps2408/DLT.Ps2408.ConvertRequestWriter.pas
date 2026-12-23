unit DLT.Ps2408.ConvertRequestWriter;

/// <summary>Twin of run_convert_request_writer.ps1 (C-PLUGIN-CONVERT-HANDOFF, the plugin half of the C12 contract): builds tests\ConvertRequestWriterTests.dpr and runs it, then checks source anchors of DragLint.Plugin.ConvertLaunch.pas and DragLint.Plugin.Editor.pas, with the runner's positive control on the hand-off order.</summary>
/// <remarks>Build + 26 harness checks + "the writer tests pass" + 12 anchor checks = 40 tests, the runner's labels one for one. The anchors read the plugin sources under TDLPaths.Repo (DLTESTER_REPO swaps in a mutated mirror for the RED runs). Live proof stays the owner's IDE test. Category ps2408.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_request_writer.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2408')]
  TDLPs2408ConvertRequestWriterTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds and runs the harness, then reads the two plugin sources and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2408ConvertRequestWriterCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Ps2408.Common;

const
  HARNESS_DPR = 'ConvertRequestWriterTests.dpr';
  FX_TAG = 'ps2408convreq';
  ID_BUILD = 'ConvertRequestWriterTests compiles';
  ID_TESTS = 'the writer tests pass';
  ID_ORDER = 'hand-off order: save, refuse, write (after pruning), close, start';
  ID_CONTROL = 'positive control: the order check rejects close before save';
  ID_SEL = 'the selection is read and the editor found before the probe';
  ID_PROBE = 'the probe runs off the main thread, inside the contract budget';
  ID_WAIT = 'the child wait is bounded';
  ID_DETACHED = 'the child is started detached and never killed';
  ID_MENU1 = 'menu item: Convert Selected Component(s)...';
  ID_MENU2 = 'menu item: Convert All of This Type on the Form...';
  ID_MENU3 = 'menu item: Open Conversion Editor...';
  ID_SUBMENU = 'the submenu sits between Generate and Maintenance';
  ID_UNLOAD = 'unload stops the watcher';
  ORDER_RX = '(?s)function SavedOrClean\(.*?ModuleIsDirty\(pModule\).*?pModule\.Save\(False, True\).*?procedure HandOff\(' +
    '.*?SavedOrClean\(Module.*?RefusedForLivingChild.*?BuildConvertRequestJson.*?PruneConvertRequests.*?WriteAllText.*?Module\.Close.*?StartChild\(';
  CONTROL_TEXT = 'function SavedOrClean( ModuleIsDirty(pModule) pModule.Save(False, True) procedure HandOff( Module.Close ' +
    'SavedOrClean(Module RefusedForLivingChild BuildConvertRequestJson PruneConvertRequests WriteAllText StartChild(';
  NAMES: array[0..25] of string = (
    '1 the document, key for key',
    '2a the editor accepts it',
    '2b schema, source, pid',
    '2c scope',
    '2d project and platform',
    '2e the unit',
    '2f the components',
    '2g the form scope',
    '3a the root is dropped',
    '3b the root alone is an empty selection',
    '3c an empty selection makes no request',
    '4a file name',
    '4b folder',
    '5a one file pruned',
    '5b the old one went',
    '5c positive control: the young one stayed',
    '5d a file that is no request stayed',
    '5e a missing folder',
    '6a the editor''s own capabilities file',
    '6b another schema',
    '6c garbage',
    '6d a missing key',
    '6e an empty file',
    '7a with a request',
    '7b no request, no index',
    '7c never both');

function Ids: TArray<string>;
begin
  Result:= [ID_BUILD];
  for var N: string in NAMES do
    Result:= Result + [N];
  Result:= Result + [ID_TESTS, ID_ORDER, ID_CONTROL, ID_SEL, ID_PROBE, ID_WAIT, ID_DETACHED,
    ID_MENU1, ID_MENU2, ID_MENU3, ID_SUBMENU, ID_UNLOAD];
end;

{ Text of one plugin source; '' when the file is missing (every anchor then fails). }
function PluginSource(const pFile: string): string;
begin
  var Path: string:= TDLPaths.Repo('src\delphi-plugin\' + pFile);
  Result:= (if TFile.Exists(Path) then TFile.ReadAllText(Path) else '');
end;

procedure TDLPs2408ConvertRequestWriterTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  // The harness build and run: the build id, the 26 names, and "the writer tests pass" (exit 0 + summary).
  TPs2408.RunNamed(FRec, ID_BUILD, NAMES, ID_TESTS, HARNESS_DPR, FX_TAG,
    TPs2408.Switches(['src\tools\convrules-editor', 'src\report']), '[PASS] ');
  var U: string:= PluginSource('DragLint.Plugin.ConvertLaunch.pas');
  var Ed: string:= PluginSource('DragLint.Plugin.Editor.pas');
  FRec.Add(ID_ORDER, TRegEx.IsMatch(U, ORDER_RX), 'hand-off order regex over ConvertLaunch.pas');
  FRec.Add(ID_CONTROL, not TRegEx.IsMatch(CONTROL_TEXT, ORDER_RX), 'the order regex must reject the close-before-save text');
  FRec.Add(ID_SEL, TRegEx.IsMatch(U, '(?s)procedure StartConversion\(.*?ReadSelection\(Sel\).*?FindEditor\(Editor\).*?WithProbedEditor\('), '');
  FRec.Add(ID_PROBE, TRegEx.IsMatch(U, '(?s)RunCliAsync\(Format\(''"%s" --write-capabilities "%s"''.*?PROBE_BUDGET_MS\)')
    and TRegEx.IsMatch(U, 'PROBE_BUDGET_MS = 5000;'), '');
  FRec.Add(ID_WAIT, TRegEx.IsMatch(U, 'WaitForSingleObject\(FProcess, WAIT_SLICE_MS\)') and not TRegEx.IsMatch(U, 'INFINITE\s*\)'), '');
  FRec.Add(ID_DETACHED, TRegEx.IsMatch(U, 'DETACHED_PROCESS') and not TRegEx.IsMatch(U, 'TerminateProcess|KillProcess'), '');
  FRec.Add(ID_MENU1, Ed.Contains('AddWrappedItem(SubConvert, ''Convert Selected Component(s)...'''), '');
  FRec.Add(ID_MENU2, Ed.Contains('AddWrappedItem(SubConvert, ''Convert All of This Type on the Form...'''), '');
  FRec.Add(ID_MENU3, Ed.Contains('AddWrappedItem(SubConvert, ''Open Conversion Editor...'''), '');
  var G: Integer:= Ed.IndexOf('SubGen.Caption');
  var C: Integer:= Ed.IndexOf('SubConvert.Caption');
  var M: Integer:= Ed.IndexOf('SubMaint.Caption');
  FRec.Add(ID_SUBMENU, (G >= 0) and (G < C) and (C < M), Format('SubGen %d, SubConvert %d, SubMaint %d', [G, C, M]));
  FRec.Add(ID_UNLOAD, TRegEx.IsMatch(Ed, 'ShutdownConvertLaunch;'), '');
end;

procedure TDLPs2408ConvertRequestWriterTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2408ConvertRequestWriterTest.TPs2408ConvertRequestWriterCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2408ConvertRequestWriterCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLPs2408ConvertRequestWriterTest);

end.
