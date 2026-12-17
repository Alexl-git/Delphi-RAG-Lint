unit DLT.V170console.S2ce;

/// <summary>Slices S2-E and S2-C of the DL Console, the parts that need no window: recent projects, the help URLs,
/// the per-field help text of console-commands.json.</summary>
/// <remarks>White-box on DRagLint.Console.History, DRagLint.Console.Help and DRagLint.Console.Catalog. The launched
/// window is tested in DLT.V170console.Gui. Category v170console.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Recent projects, help URLs, field help text.</summary>
  [TestFixture]
  [Category('v170console')]
  TDLTV170ConsoleS2ceTest = class
  public
    /// <summary>The last project goes first in the recent list; a repeat moves up; the case of the first spelling stays.</summary>
    [Test] procedure Recent_NewestFirstNoDuplicate;
    /// <summary>Only MAX_RECENT projects stay.</summary>
    [Test] procedure Recent_KeepsTwenty;
    /// <summary>A damaged state has no recent projects.</summary>
    [Test] procedure Recent_DamagedIsEmpty;
    /// <summary>A wiki page name becomes its address; a space is encoded; no page gives the wiki home.</summary>
    [Test] procedure Help_WikiUrl;
    /// <summary>A command with a wiki page opens it; one without opens the website's feature list.</summary>
    [Test] procedure Help_CommandUrl;
    /// <summary>A "help" member of a parameter is read; a parameter without one has none.</summary>
    [Test] procedure Json_ReadsFieldHelp;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Console.Model,
  DRagLint.Console.Catalog,
  DRagLint.Console.History,
  DRagLint.Console.Help;

procedure TDLTV170ConsoleS2ceTest.Recent_NewestFirstNoDuplicate;
var
  S: string;
  L: TArray<string>;
begin
  S := SetLastProject('', 'C:\P\A.dproj');
  S := SetLastProject(S, 'C:\P\b.dproj');
  S := SetLastProject(S, 'c:\p\a.dproj');
  L := RecentProjects(S);
  Assert.AreEqual<Integer>(2, Length(L));
  Assert.AreEqual('c:\p\a.dproj', L[0], 'the newest spelling');
  Assert.AreEqual('C:\P\b.dproj', L[1]);
  Assert.AreEqual('c:\p\a.dproj', LastProject(S));
end;

procedure TDLTV170ConsoleS2ceTest.Recent_KeepsTwenty;
var
  S: string;
  I: Integer;
  L: TArray<string>;
begin
  S := '';
  for I := 1 to MAX_RECENT + 3 do
    S := SetLastProject(S, 'p' + I.ToString);
  L := RecentProjects(S);
  Assert.AreEqual<Integer>(MAX_RECENT, Length(L));
  Assert.AreEqual('p' + (MAX_RECENT + 3).ToString, L[0]);
  Assert.AreEqual('p4', L[High(L)], 'the three oldest are gone');
end;

procedure TDLTV170ConsoleS2ceTest.Recent_DamagedIsEmpty;
begin
  Assert.AreEqual<Integer>(0, Length(RecentProjects('{ not json')));
  Assert.AreEqual<Integer>(0, Length(RecentProjects('{"recent":5}')));
end;

procedure TDLTV170ConsoleS2ceTest.Help_WikiUrl;
begin
  Assert.AreEqual('https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Auto-Document-Whole-Project',
    WikiUrl('Auto-Document-Whole-Project'));
  Assert.AreEqual('https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Find%20Callers', WikiUrl('Find Callers'));
  Assert.AreEqual('https://github.com/Alexl-git/Delphi-RAG-Lint/wiki', WikiUrl(''));
end;

procedure TDLTV170ConsoleS2ceTest.Help_CommandUrl;
var
  F: TDLCommandForm;
begin
  F := Default(TDLCommandForm);
  Assert.AreEqual('https://www.delphi-rag-lint.com/help/dl/', CommandHelpUrl(F), 'no wiki page: the feature list');
  F.WikiPage := 'Find-Callers';
  Assert.AreEqual(WikiUrl('Find-Callers'), CommandHelpUrl(F));
end;

procedure TDLTV170ConsoleS2ceTest.Json_ReadsFieldHelp;
var
  Forms: TArray<TDLCommandForm>;
begin
  Forms := ParseCommandsJson('{"verbs":[{"verb":"query find-callers","usage":"query find-callers --name <Bar> [--json]",'
    + '"summary":"x","params":[{"name":"--name","arg":"<Bar>","kind":"value","required":true,"help":"The bare member name."},'
    + '{"name":"--json","kind":"switch"}]}]}');
  Assert.AreEqual<Integer>(1, Length(Forms));
  Assert.AreEqual('The bare member name.', Forms[0].Params[0].Help);
  Assert.AreEqual('', Forms[0].Params[1].Help);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV170ConsoleS2ceTest);

end.