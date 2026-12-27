unit DLT.V170bplugin.ReportTab;

/// <summary>1.70 PLUGIN170B item 5 (STALE-REPORT-TAB): a drag-lint-*.txt report that is already open in an editor tab
/// shows the new text when the report runs again. DLOpenInEditor only called OpenFile, which brings an open tab to the
/// front with its old buffer.</summary>
/// <remarks>The choice is DragLint.Plugin.ApplyReload.IsReportOutputFile (pure); the reload is
/// DragLint.Plugin.ModuleReload.ReloadOpenFile (an unmodified tab only), read from the sources. Category v170bplugin.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>An open report tab is reloaded; a source tab is not touched.</summary>
  [TestFixture]
  [Category('v170bplugin')]
  TDLV170bReportTabTest = class
  public
    /// <summary>A file directly in the temp folder is a report output; a source file and a sub-folder file are not.</summary>
    [Test] procedure ReportOutputsAreTheTempFiles;
    /// <summary>DLOpenInEditor reloads an open report tab after opening it; ReloadOpenFile skips a modified tab.</summary>
    [Test] procedure OpenReloadsAnOpenReportTab;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DragLint.Plugin.ApplyReload,
  DLT.Paths;

const
  TEMP_DIR = 'C:\Users\x\AppData\Local\Temp\';

procedure TDLV170bReportTabTest.ReportOutputsAreTheTempFiles;
begin
  Assert.IsTrue(IsReportOutputFile(TEMP_DIR + 'drag-lint-uses-audit.txt', TEMP_DIR));
  Assert.IsTrue(IsReportOutputFile('c:\users\X\appdata\local\temp\drag-lint-helpers.txt', 'C:\Users\x\AppData\Local\Temp'),
    'any case, trailing backslash or not');
  Assert.IsFalse(IsReportOutputFile('C:\Projects\Shop\Orders.pas', TEMP_DIR));
  Assert.IsFalse(IsReportOutputFile(TEMP_DIR + 'sub\drag-lint-x.txt', TEMP_DIR), 'only the folder itself');
  Assert.IsFalse(IsReportOutputFile('', TEMP_DIR));
  Assert.IsFalse(IsReportOutputFile(TEMP_DIR + 'a.txt', ''));
end;

function RoutineBody(const pSource, pRoutine: string): string;
begin
  Result:= '';
  var Code: string:= pSource.Substring(pSource.IndexOf(#10'implementation'));
  for var M in TRegEx.Matches(Code, '(?ms)^(?:procedure|function) ' + TRegEx.Escape(pRoutine) + '\b.*?^end;') do Result:= M.Value;
end;

function Source(const pFile: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\' + pFile), TEncoding.ANSI).Replace(#13#10, #10);
end;

procedure TDLV170bReportTabTest.OpenReloadsAnOpenReportTab;
begin
  var Open: string:= RoutineBody(Source('DragLint.Plugin.Editor.pas'), 'OpenInEditorNow');
  var At: Integer:= Open.IndexOf('ReloadOpenFile(AFilePath)');
  Assert.IsTrue((At > Open.IndexOf('OpenFile(AFilePath)')) and Open.Contains('IsReportOutputFile(AFilePath, TPath.GetTempPath)'),  // dl-hyg:ok string compared against product source text, not a path used
    'an open report tab is reloaded after OpenFile');
  var Reload: string:= RoutineBody(Source('DragLint.Plugin.ModuleReload.pas'), 'ReloadOpenFile');
  Assert.IsTrue(Reload.Contains('not ModuleIsModified(Module)') and Reload.Contains('QueueRefresh('),
    'only an unmodified tab, deferred');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170bReportTabTest);

end.
