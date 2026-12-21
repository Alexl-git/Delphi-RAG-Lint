unit DLT.V210g07.Cypher;

/// <summary>`graph --format cypher`: the node-link graph as one Cypher statement per line (DRagLint.Graph.Cypher, white-box,
/// and the graph verb).</summary>
/// <remarks>The small project declares TBase, TWidget (child of TBase, with Run) and a procedure Shared that calls
/// TWidget.Run. A note in a docs folder names TWidget under a heading that holds ' and a backslash. Category v210g07.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>Cypher export of the graph verb.</summary>
  [TestFixture]
  [Category('v210g07')]
  TDLV210G07CypherTest = class
  strict private
    FFx: TT4e7Fx;
    function Cypher(const pExtra: array of string): string;
  public
    /// <summary>Writes the small project and indexes it.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Quote, backslash, line end and non-ASCII characters are escaped; a plain name is only quoted.</summary>
    [Test] procedure QuoteEscapes;
    /// <summary>A two-node, one-link document gives exactly the golden text.</summary>
    [Test] procedure GoldenFile;
    /// <summary>The verb writes labels Unit, Class, Routine and relationships USES, INHERITS, CALLS, one statement per line, ASCII only.</summary>
    [Test] procedure VerbWritesLabelsAndRelations;
    /// <summary>A text node whose heading holds ' and a backslash is escaped; its MENTIONS link is there; without --with-docs neither is.</summary>
    [Test] procedure TextNodeAndMentionsEscaped;
    /// <summary>Two runs give the same bytes.</summary>
    [Test] procedure SameBytesTwice;
    /// <summary>--with-report and an unknown format end with exit code 2 and no file.</summary>
    [Test] procedure WrongUsageIsRefused;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Graph.Cypher,
  DLT.T2c4.Common;

const
  APP = 'program App;'#10'uses'#10'  DocBase in ''DocBase.pas'';'#10'begin'#10'end.'#10;
  DOC_BASE = 'unit DocBase;'#10'interface'#10'type'#10'  TBase = class'#10'  end;'#10'  TWidget = class(TBase)'#10'    procedure Run;'#10'  end;'#10 +
    'procedure Shared;'#10'implementation'#10'procedure TWidget.Run;'#10'begin'#10'end;'#10 +
    'procedure Shared;'#10'var W: TWidget;'#10'begin'#10'  W.Run;'#10'end;'#10'end.'#10;
  NOTE = '# It''s a back\slash'#10#10'Start at `TWidget`.'#10;
  GOLDEN_IN = '{"nodes":[{"id":"a","label":"A","file_type":"code","source_file":"src/a.pas","dl_kind":"file","dl_qname":"A"},' +
    '{"id":"b","label":"TB","file_type":"code","source_file":"src/b.pas","source_location":"L7","dl_kind":"class","dl_qname":"B.TB"}],' +
    '"links":[{"source":"a","target":"b","relation":"imports","confidence":"EXTRACTED","weight":2,"dl_confidence":"certain"}]}';
  GOLDEN = '// drag-lint graph --format cypher: paste into cypher-shell / the FalkorDB console; one statement per line'#13#10 +
    'MERGE (n:Unit {id: ''a''}) SET n.name = ''A'', n.kind = ''file'', n.qname = ''A'', n.file = ''src/a.pas'', n.line = 0, n.external = false;'#13#10 +
    'MERGE (n:Class {id: ''b''}) SET n.name = ''TB'', n.kind = ''class'', n.qname = ''B.TB'', n.file = ''src/b.pas'', n.line = 7, n.external = false;'#13#10 +
    'MATCH (a:Unit {id: ''a''}), (b:Class {id: ''b''}) MERGE (a)-[r:USES]->(b) SET r.provenance = ''certain'', r.confidence = ''EXTRACTED'', r.weight = 2;'#13#10;

procedure TDLV210G07CypherTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210g07');
  FFx.Put('src\App.dpr', APP);
  FFx.Put('src\DocBase.pas', DOC_BASE);
  var R: TC4Res:= FFx.IndexProj(FFx.P('src\App.dpr'), FFx.Db, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

procedure TDLV210G07CypherTest.TearDown;
begin
  FFx.Free;
end;

{ Runs graph --format cypher with pExtra and returns the written file. }
function TDLV210G07CypherTest.Cypher(const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['graph', '--db', FFx.Db, '--format', 'cypher', '--root', FFx.Work, '--output', FFx.P('g.cypher')];
  for var Extra: string in pExtra do Args:= Args + [Extra];
  var R: TC4Res:= FFx.Run(Args);
  Assert.AreEqual(0, R.Code, 'cypher: ' + R.Out);
  Result:= FFx.Text('g.cypher');
end;

procedure TDLV210G07CypherTest.QuoteEscapes;
begin
  Assert.AreEqual('''plain''', CypherQuote('plain'));
  Assert.AreEqual('''it\''s a \\ b\nc\u00E9''', CypherQuote('it''s a \ b'#10'c' + #$E9));
end;

procedure TDLV210G07CypherTest.GoldenFile;
begin
  Assert.AreEqual(GOLDEN, GraphifyToCypher(GOLDEN_IN));
end;

procedure TDLV210G07CypherTest.VerbWritesLabelsAndRelations;
begin
  var Text: string:= Cypher([]);
  Assert.Contains(Text, 'MERGE (n:Unit {id: ''src_docbase''}) SET n.name = ');
  Assert.Contains(Text, 'MERGE (n:Class {id: ''src_docbase_twidget''}) SET n.name = ''TWidget''');
  Assert.Contains(Text, 'MERGE (n:Routine {id: ''src_docbase_shared''})');
  Assert.Contains(Text, '[r:INHERITS]->(b)');
  Assert.Contains(Text, '[r:CALLS]->(b)');
  Assert.Contains(Text, '[r:USES]->(b)');
  Assert.Contains(Text, 'r.confidence = ''EXTRACTED''');
  for var Line: string in Text.Split([#13#10]) do
    if Line <> '' then
      Assert.IsTrue(Line.StartsWith('//') or Line.StartsWith('MERGE (') or Line.StartsWith('MATCH ('), 'one statement per line: ' + Line);
  for var C: Char in Text do Assert.IsTrue(Ord(C) < 128, 'ASCII only');
end;

procedure TDLV210G07CypherTest.TextNodeAndMentionsEscaped;
begin
  Assert.IsFalse(Cypher([]).Contains(':Text '), 'control: no note, no Text node');
  FFx.Put('docs\notes.md', NOTE);
  var Text: string:= Cypher(['--with-docs', FFx.P('docs')]);
  Assert.Contains(Text, 'MERGE (n:Text {id: ''docs_notes_md_l1''}) SET n.name = ''It\''s a back\\slash''');
  Assert.Contains(Text, '[r:MENTIONS]->(b)');
  Assert.Contains(Text, 'r.provenance = ''unique-name''');
end;

procedure TDLV210G07CypherTest.SameBytesTwice;
begin
  Assert.AreEqual(Cypher([]), Cypher([]));
end;

procedure TDLV210G07CypherTest.WrongUsageIsRefused;
begin
  var R: TC4Res:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'cypher', '--with-report', '--output', FFx.P('g.cypher')]);
  Assert.AreEqual(2, R.Code, 'with-report: ' + R.Out);
  Assert.Contains(R.Out, '--with-report needs --format graphify');
  R:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'gremlin', '--output', FFx.P('g.gremlin')]);
  Assert.AreEqual(2, R.Code, 'gremlin: ' + R.Out);
  Assert.Contains(R.Out, 'graphify|cypher');
  Assert.IsFalse(TFile.Exists(FFx.P('g.cypher')) or TFile.Exists(FFx.P('g.gremlin')), 'no output file');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210G07CypherTest);

end.
