unit DLT.V170bplugin.LspProject;

/// <summary>1.70 PLUGIN170B item 4 (row d): the plugin's language server answers from the current project only.
/// Causes found: (1) ResolveActiveIndexDbs added the index of every SIBLING project folder (DiscoverSiblings, on by
/// default) when the project has no manifest section -- C:\TEMP\demo\Shop got C:\TEMP\demo\IncErr's index once IncErr
/// had been opened and indexed; (2) the server keeps the --db list it was started with, and nothing restarted it when
/// another project became active.</summary>
/// <remarks>TDragLintLspClient.ServesProject is tested in-process; the resolver and EnsureLspClient wiring are read from
/// the sources (they need ToolsAPI). Category v170bplugin.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The server's project and the reader's DB list.</summary>
  [TestFixture]
  [Category('v170bplugin')]
  TDLV170bLspProjectTest = class
  public
    /// <summary>A server serves the project it was started for (any case), and no other; one started with no project
    /// serves only "no project".</summary>
    [Test] procedure ServesOnlyItsProject;
    /// <summary>The reader's DB list no longer takes sibling projects' indexes.</summary>
    [Test] procedure NoSiblingProjectIndexes;
    /// <summary>EnsureLspClient records the project at start and restarts the server when another is active.</summary>
    [Test] procedure TheServerFollowsTheActiveProject;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DragLint.Plugin.LspClient,
  DLT.Paths;

const
  SHOP   = 'C:\TEMP\demo\Shop\Shop.dproj';  // dl-hyg:ok path constant naming a fixture project read by the test, never written
  INCERR = 'C:\TEMP\demo\IncErr\IncErr.dproj';  // dl-hyg:ok path constant naming a fixture project read by the test, never written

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

procedure TDLV170bLspProjectTest.ServesOnlyItsProject;
begin
  var C: TDragLintLspClient:= TDragLintLspClient.Create;
  try
    C.ProjectFile:= SHOP;
    Assert.IsTrue(C.ServesProject(SHOP));
    Assert.IsTrue(C.ServesProject(LowerCase(SHOP)));
    Assert.IsFalse(C.ServesProject(INCERR));
    Assert.IsFalse(C.ServesProject(''));
    C.ProjectFile:= '';
    Assert.IsTrue(C.ServesProject(''));
    Assert.IsFalse(C.ServesProject(SHOP));
  finally
    C.Free;
  end;
end;

procedure TDLV170bLspProjectTest.NoSiblingProjectIndexes;
begin
  var Body: string:= RoutineBody(Source('DragLint.Plugin.DbResolver.pas'), 'ResolveActiveIndexDbs');
  Assert.IsTrue(Body <> '', 'ResolveActiveIndexDbs not found');
  Assert.IsFalse(TRegEx.IsMatch(Body, '^\s*DiscoverSiblings\(', [roMultiLine]), 'sibling projects'' indexes are not read');
end;

procedure TDLV170bLspProjectTest.TheServerFollowsTheActiveProject;
begin
  var Body: string:= RoutineBody(Source('DragLint.Plugin.Editor.pas'), 'EnsureLspClient');
  Assert.IsTrue(Body <> '', 'EnsureLspClient not found');
  var Check: Integer:= Body.IndexOf('not GLspClient.ServesProject(GetActiveProjectFilePath)');
  Assert.IsTrue((Check > 0) and (Check < Body.IndexOf('if GLspClient = nil then')), 'checked before the reuse');
  var Rec: Integer:= Body.IndexOf('GLspClient.ProjectFile:= GetActiveProjectFilePath');
  Assert.IsTrue((Rec > 0) and (Rec < Body.IndexOf('GLspClient.Start(ExePath, DbList)')), 'recorded with the DB list');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170bLspProjectTest);

end.
