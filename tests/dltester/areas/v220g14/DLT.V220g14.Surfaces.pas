unit DLT.V220g14.Surfaces;

/// <summary>Communities and the interactive graph from the IDE (command lines, page paths, the menu items), from VS Code
/// (its own node test) and from the DL Console (list rows for communities, the page of a graph run).</summary>
/// <remarks>The IDE window and the browser need RAD Studio and a hand check. Category v220g14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>The surfaces of the two verbs.</summary>
  [TestFixture]
  [Category('v220g14')]
  TDLV220G14Test = class
  strict private
    FFx: TT4e7Fx;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The pages stand beside the index; the command lines quote every path and name the verb flags.</summary>
    [Test] procedure CommandLines;
    /// <summary>The command lines run on the engine: the graph page is written, the communities text becomes a page.</summary>
    [Test] procedure CommandLinesWorkOnTheEngine;
    /// <summary>The communities text becomes one 7-bit HTML page; markup in the text is escaped.</summary>
    [Test] procedure CommunitiesPageIsEscapedAscii;
    /// <summary>Failures name the reason; a usage line is left out; an engine without the verb is called too old.</summary>
    [Test] procedure FailureMessages;
    /// <summary>Both items stand in their submenus; their handlers check project, index and engine first.</summary>
    [Test] procedure MenuItemsAreWired;
    /// <summary>The VS Code flow: graphpage.test.js passes.</summary>
    [Test] procedure VsCodeFlow;
    /// <summary>The console lists the communities of a --json answer and opens the page of a graph --interactive run.</summary>
    [Test] procedure ConsoleListAndPage;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DragLint.Plugin.GraphPages,
  DRagLint.Console.Results,
  DLT.Paths,
  DLT.Explframe.Fixture,
  DLT.T4fs6.Common;

const
  DB = 'C:\My Work\_D-RAG\Shop.sqlite';
  EXE = 'C:\e\drag-lint.exe';
  ASCII_LIMIT = 128;
  COMMUNITIES_JSON = 'repository: not configured'#13#10 +
    '{"schema":"communities/1","level":"unit","nodes":4,"communities":[' +
    '{"id":0,"size":3,"cohesion":0.6,"label":"A.One (.)","members":["A.One"]},' +
    '{"id":1,"size":1,"cohesion":1.0,"label":"B.Two (.)","members":["B.Two"]}]}';

procedure TDLV220G14Test.Setup;
begin
  FFx:= TT4e7Fx.Create('v220g14');
end;

procedure TDLV220G14Test.TearDown;
begin
  FFx.Free;
end;

procedure TDLV220G14Test.CommandLines;
begin
  Assert.AreEqual('C:\My Work\_D-RAG\Shop.graph.html', InteractiveGraphPagePath(DB));
  Assert.AreEqual('C:\My Work\_D-RAG\Shop.communities.html', CommunitiesPagePath(DB));
  Assert.AreEqual('"' + EXE + '" graph --db "' + DB + '" --format html --interactive --output "C:\My Work\p.tmp"',
    InteractiveGraphCmdLine(EXE, DB, 'C:\My Work\p.tmp'));
  Assert.AreEqual('"' + EXE + '" communities --db "' + DB + '"', CommunitiesCmdLine(EXE, DB));
end;

procedure TDLV220G14Test.CommandLinesWorkOnTheEngine;
begin
  TExplorerFixture.IndexShop(FFx, FFx.Db);
  var Page:= FFx.P('shop.graph.html');
  var Res:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'html', '--interactive', '--output', Page]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Assert.Contains(TFile.ReadAllText(Page), '<script', 'the page holds its script');
  Res:= FFx.Run(['communities', '--db', FFx.Db]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Assert.Contains(CommunitiesPageHtml(Res.Out, 'Shop'), 'communit', 'positive control: the engine text reaches the page');
end;

procedure TDLV220G14Test.CommunitiesPageIsEscapedAscii;
begin
  var Html:= CommunitiesPageHtml('a <b> & "c" ' + #$E9 + #13#10 + 'x', 'Sh<op');
  Assert.Contains(Html, '<pre>');
  Assert.Contains(Html, 'a &lt;b&gt; &amp; &quot;c&quot; &#233;');
  Assert.Contains(Html, '<title>Communities - Sh&lt;op</title>');
  Assert.DoesNotContain(Html, '<b>', 'the text must not become markup');
  for var C in Html do
    Assert.IsTrue(Ord(C) < ASCII_LIMIT, 'page is 7-bit');
end;

procedure TDLV220G14Test.FailureMessages;
begin
  var Res:= FFx.Run(['graph', '--db', FFx.P('none.sqlite'), '--format', 'html', '--interactive']);
  var Msg:= GraphFailureMessage('graph', Res.Code, Res.Out);
  Assert.DoesNotContain(Msg, 'usage:');
  Assert.IsTrue(Msg <> '', 'a reason');
  Res:= FFx.Run(['no-such-verb-g14']);
  Assert.Contains(GraphFailureMessage('communities', Res.Code, Res.Out), 'too old');
  Assert.Contains(GraphFailureMessage('graph', 1, 'ERROR: graph: disk full'#13#10), 'disk full');
  Assert.Contains(GraphFailureMessage('graph', -1, 'CreateProcess failed'), 'CreateProcess failed');
end;

procedure TDLV220G14Test.MenuItemsAreWired;
begin
  var Source:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.Editor.pas'), TEncoding.ANSI);
  Assert.IsTrue(TRegEx.IsMatch(Source, 'AddWrappedItem\(SubGen, ''Interactive Graph\.\.\.''\s*, InvokeInteractiveGraph\)'), 'graph item');
  Assert.IsTrue(TRegEx.IsMatch(Source, 'AddWrappedItem\(SubUses, ''Communities\.\.\.''\s*, InvokeCommunities\s*\)'), 'communities item');
  for var Name in ['InvokeInteractiveGraph', 'InvokeCommunities'] do
  begin
    var Body:= TRegEx.Match(Source, '(?ms)^procedure ' + Name + '\(.*?^end;').Value;
    Assert.IsTrue(Body <> '', Name + ' exists');
    Assert.Contains(Body, 'if not ResolveGraphTarget(', Name);
  end;
  var Check:= TRegEx.Match(Source, '(?ms)^function ResolveGraphTarget\(.*?^end;').Value;
  Assert.Contains(Check, 'GetActiveProjectFile');
  Assert.Contains(Check, 'FileExists(DLExe64)');
  Assert.IsTrue(Check.IndexOf('FileExists(ADb)') > Check.IndexOf('FileExists(DLExe64)'), 'engine, then index');
end;

procedure TDLV220G14Test.VsCodeFlow;
begin
  var Res:= TS6.NodeRun([TDLPaths.Repo('editors\vscode\drag-lint\test\graphpage.test.js')]);
  Assert.AreEqual<Integer>(0, Res.ExitCode, Res.Both);
end;

procedure TDLV220G14Test.ConsoleListAndPage;
begin
  Assert.IsTrue(IsListVerb('communities --db d --json'), 'communities is a list verb');
  Assert.IsFalse(IsListVerb('communities --db d'), 'text answer: no list');
  var S: TDLResultSet;
  Assert.IsTrue(ParseResultRows(COMMUNITIES_JSON, S), 'parsed');
  Assert.AreEqual(2, Integer(Length(S.Rows)), 'rows');
  Assert.AreEqual('id', S.Columns[0]);
  Assert.AreEqual('A.One (.)', S.Rows[0].Cells[3]);
  Assert.AreEqual('1.0', S.Rows[1].Cells[2]);
  Assert.IsTrue(ParseResultRows('{"schema":"communities/1","communities":[]}', S), 'empty answer parses');
  Assert.AreEqual(0, Integer(Length(S.Rows)), 'no rows');
  Assert.AreEqual('C:\w\g.html', GraphPageOf('graph --db "C:\a b\x.sqlite" --format html --interactive --output "C:\w\g.html"'));
  Assert.AreEqual('C:\w\g.html', GraphPageOf('graph --db d --interactive --format html --output C:\w\g.html'));
  Assert.AreEqual('', GraphPageOf('graph --db d --format html --output C:\w\g.html'), 'not interactive');
  Assert.AreEqual('', GraphPageOf('graph --db d --interactive'), 'no output file');
  Assert.AreEqual('', GraphPageOf('query --name X --interactive --output f'), 'other verb');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220G14Test);

end.
