unit DLT.V312cmdfix.OptionsMenu;

/// <summary>The menu item "drag-lint Options..." opens the page of drag-lint in Tools > Options.</summary>
/// <remarks>Category v312cmdfix. fixtures\OptionsCallHarness.dpr plays RAD Studio.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The call of the menu item.</summary>
  [TestFixture]
  [Category('v312cmdfix')]
  TDLTV312OptionsMenuTest = class
  public
    /// <summary>The page is asked for by the name it is registered with; a RAD Studio without the call opens nothing and says so.</summary>
    [Test] procedure OpensThePage;
    /// <summary>The menu item uses that call and shows its text only when the call is not there.</summary>
    [Test] procedure MenuItemUsesTheCall;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.SysUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T4e9.Common,
  DLT.Temp;

const
  FIXTURES = 'tests\dltester\areas\v312cmdfix\fixtures';
  PLUGIN_SRC = 'src\delphi-plugin';
  HARNESS = 'OptionsCallHarness';
  RUN_MS = 30000;
  TAIL_LINES = 20;

procedure TDLTV312OptionsMenuTest.OpensThePage;
begin
  if not TT4eDcc.Available then Assert.Pass('SKIP: RAD Studio is not installed');
  var Work: string:= TDLTemp.NewTestDir('V312cmdfix', 'OptionsMenu');
  var Build: TDLProcResult:= TT4e9.GatedBat(Work, 'harness_build.bat', ['cd /d "' + TDLPaths.Repo(FIXTURES) + '"',
    'dcc64 -Q -B -NSSystem;Winapi -U"' + TDLPaths.Repo(PLUGIN_SRC) + '" -E"' + Work + '" -N0"' + Work + '" ' + HARNESS + '.dpr']);
  Assert.IsTrue(TT4e9.BuildOk(Build), TT4e9.Tail(Build.StdOut, TAIL_LINES));
  var Run: TDLProcResult:= TDLProcess.Run(TPath.Combine(Work, HARNESS + '.exe'), [], Work, RUN_MS);
  Assert.AreEqual('opened [] [drag-lint.General]'#10'new: TRUE'#10'old: FALSE'#10'none: FALSE', Run.Both.Replace(#13, '').Trim);
end;

procedure TDLTV312OptionsMenuTest.MenuItemUsesTheCall;
begin
  var Plug: string:= TFile.ReadAllText(TDLPaths.Repo(PLUGIN_SRC + '\DragLint.Plugin.Editor.pas'), TEncoding.ANSI);
  var Body: TMatch:= TRegEx.Match(Plug, '(?ms)^procedure InvokeOptionsDialog\(Sender: TObject\);\r?$.*?^end;');
  Assert.IsTrue(Body.Success, 'the menu item is there');
  var Call: Integer:= Body.Value.IndexOf('OpenOptionsPage(BorlandIDEServices, OPTIONS_PAGE_GENERAL)');
  Assert.IsTrue(Call > 0, Body.Value);
  Assert.IsTrue(Body.Value.IndexOf('IdeShowMessage') > Call, Body.Value);
  Assert.Contains(TFile.ReadAllText(TDLPaths.Repo(PLUGIN_SRC + '\DragLint.Plugin.Options.pas'), TEncoding.ANSI), 'OPTIONS_PAGE_GENERAL');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312OptionsMenuTest);

end.
