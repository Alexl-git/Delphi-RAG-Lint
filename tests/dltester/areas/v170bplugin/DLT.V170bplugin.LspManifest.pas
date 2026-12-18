unit DLT.V170bplugin.LspManifest;

/// <summary>1.70.1 lane LSPMANIFEST, the two rows PLUGIN170B left open. (1) With no manifest section covering the
/// project, ResolveActiveIndexDbs took the project from the file open in the editor (FindOwningProject) ahead of the
/// IDE's active project, so a unit of another project answered from that project's index: the ACTIVE project must
/// win, the editor file's folder is only the fallback when no project is active. (2) AutoDiscoverDbs did nothing once
/// sibling-folder discovery was removed: it leaves the settings record, the Options page and the registry; the stored
/// value is deleted once at plugin load, so an older plugin reads its own default again (reversible).</summary>
/// <remarks>The resolver and the Options wiring need ToolsAPI / VCL and are read from the sources; the registry
/// retirement runs in-process against a throwaway HKCU key, never the plugin's live key. Category v170bplugin.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Active project before the editor file; AutoDiscoverDbs retired.</summary>
  [TestFixture]
  [Category('v170bplugin')]
  TDLV170bLspManifestTest = class
  public
    /// <summary>ResolveActiveIndexDbs and ResolverDiagnostic take the active project first and ask
    /// FindOwningProject(editor file) only when no project is active.</summary>
    [Test] procedure TheActiveProjectWinsOverTheEditorFile;
    /// <summary>RetireObsoleteSettings deletes a stored AutoDiscoverDbs and keeps every other value.</summary>
    [Test] procedure TheStoredAutoDiscoverValueIsRetired;
    /// <summary>No AutoDiscover check box, no AutoDiscoverDbs read or write, and the wizard runs the retirement.</summary>
    [Test] procedure AutoDiscoverIsGoneFromOptionsAndSettings;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Win.Registry,
  Winapi.Windows,
  DragLint.Plugin.Settings,
  DLT.Paths;

const
  /// <summary>Throwaway key; created and deleted by the test, never the plugin's own.</summary>
  TEST_KEY = 'Software\drag-lint\DelphiPlugin.LspManifestTest';

function Source(const pFile: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\' + pFile), TEncoding.ANSI).Replace(#13#10, #10);
end;

function RoutineBody(const pSource, pRoutine: string): string;
begin
  Result:= '';
  var Code: string:= pSource.Substring(pSource.IndexOf(#10'implementation'));
  for var M in TRegEx.Matches(Code, '(?ms)^(?:procedure|function) ' + TRegEx.Escape(pRoutine) + '\b.*?^end;') do Result:= M.Value;
end;

procedure CheckActiveFirst(const pBody, pRoutine: string);
begin
  Assert.IsTrue(pBody <> '', pRoutine + ' not found');
  var Active: Integer:= pBody.IndexOf('ProjPath:= GetActiveProjectFilePath;');
  var Owner : Integer:= pBody.IndexOf('if ProjPath = '''' then ProjPath:= FindOwningProject(EditorPath);');
  Assert.IsTrue(Active > 0, pRoutine + ': the project is the active project');
  Assert.IsTrue(Owner > Active, pRoutine + ': the editor file''s project is only the fallback');
  Assert.AreEqual(1, TRegEx.Matches(pBody, 'FindOwningProject\(').Count, pRoutine + ': FindOwningProject asked once');
end;

procedure TDLV170bLspManifestTest.TheActiveProjectWinsOverTheEditorFile;
begin
  var Src: string:= Source('DragLint.Plugin.DbResolver.pas');
  CheckActiveFirst(RoutineBody(Src, 'ResolveActiveIndexDbs'), 'ResolveActiveIndexDbs');
  CheckActiveFirst(RoutineBody(Src, 'ResolverDiagnostic'), 'ResolverDiagnostic');
end;

procedure TDLV170bLspManifestTest.TheStoredAutoDiscoverValueIsRetired;
begin
  var Reg: TRegistry:= TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    try
      Assert.IsTrue(Reg.OpenKey(TEST_KEY, True), 'test key opens');
      Reg.WriteInteger('AutoDiscoverDbs', 0);
      Reg.WriteInteger('IncludeLibraryDb', 1);
      Reg.CloseKey;

      RetireObsoleteSettings(TEST_KEY);

      Assert.IsTrue(Reg.OpenKeyReadOnly(TEST_KEY), 'test key still there');
      Assert.IsFalse(Reg.ValueExists('AutoDiscoverDbs'), 'AutoDiscoverDbs deleted');
      Assert.IsTrue(Reg.ValueExists('IncludeLibraryDb'), 'other values kept');
      Reg.CloseKey;

      RetireObsoleteSettings(TEST_KEY); { a second run finds nothing to do and does not fail }
    finally
      Reg.CloseKey;
      Reg.DeleteKey(TEST_KEY);
    end; // try
  finally
    Reg.Free;
  end; // try
end;

procedure TDLV170bLspManifestTest.AutoDiscoverIsGoneFromOptionsAndSettings;
begin
  Assert.IsFalse(Source('DragLint.Plugin.OptionsFrames.pas').Contains('FCbAutoDiscover'), 'no Options check box');
  var Settings: string:= Source('DragLint.Plugin.Settings.pas');
  Assert.IsFalse(RoutineBody(Settings, 'LoadSettings').Contains('AutoDiscoverDbs'), 'LoadSettings does not read it');
  Assert.IsFalse(RoutineBody(Settings, 'SaveSettings').Contains('AutoDiscoverDbs'), 'SaveSettings does not write it');
  Assert.IsTrue(RoutineBody(Source('DragLint.Plugin.Wizard.pas'), 'Register').Contains('RetireObsoleteSettings;'),
    'the wizard retires stored values at load');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170bLspManifestTest);

end.
