unit DLT.V210doclinks.DocLinks;

/// <summary>`graph --with-docs`: documents outside the index, linked to the units and symbols they name
/// (DRagLint.Graph.DocLinks, white-box, and the graph verb).</summary>
/// <remarks>The small project declares TWidget (with Run) in DocBase and a procedure Shared in DocBase and DocOther. The
/// notes lie in a docs folder beside src, so the index never reads them. Category v210doclinks.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>Document links of the graph verb.</summary>
  [TestFixture]
  [Category('v210doclinks')]
  TDLV210DocLinksTest = class
  strict private
    FFx: TT4e7Fx;
    function Links(const pDocs: string): string;
  public
    /// <summary>Writes the small project and indexes it.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Backticked names and prose chains; code and expressions give nothing.</summary>
    [Test] procedure NamesOfALine;
    /// <summary>One unique name, one ambiguous, one unknown: 1 link, 1 counted drop, 0 guess.</summary>
    [Test] procedure UniqueLinksAmbiguousIsCounted;
    /// <summary>An exact qualified name is certain, even in prose; a partial chain is inferred; a prose word is no name.</summary>
    [Test] procedure QualifiedNameIsCertain;
    /// <summary>Control: without the note there is no link; the same files give the same text twice.</summary>
    [Test] procedure NoNoteNoLinkAndSameBytes;
    /// <summary>Other extensions and binary files are not read; fenced code is not read.</summary>
    [Test] procedure OnlyTextIsRead;
    /// <summary>graph --format json carries doc_links; graphify draws document, section and the reference.</summary>
    [Test] procedure GraphVerbCarriesTheLinks;
    /// <summary>--with-docs on dot, or on a folder that does not exist, ends with exit code 2 and no file.</summary>
    [Test] procedure WrongUsageIsRefused;
    /// <summary>A .sql, .ini and .json file link to the one symbol each bare name matches; ambiguous and unknown words are silent.</summary>
    [Test] procedure PlainFilesLinkBareNames;
    /// <summary>A .pdf is one node: file name and /Title, no text, no link.</summary>
    [Test] procedure PdfIsNameAndTitleOnly;
    /// <summary>graph --format html --with-docs draws the document layer, the same bytes twice.</summary>
    [Test] procedure HtmlDrawsTheDocuments;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Graph.DocLinks,
  DLT.T2c4.Common;

const
  APP = 'program App;'#10'uses'#10'  DocBase in ''DocBase.pas'','#10'  DocOther in ''DocOther.pas'';'#10'begin'#10'end.'#10;
  DOC_BASE = 'unit DocBase;'#10'interface'#10'type'#10'  TWidget = class'#10'    procedure Run;'#10'  end;'#10 +
    'procedure Shared;'#10'implementation'#10'procedure TWidget.Run;'#10'begin'#10'end;'#10 +
    'procedure Shared;'#10'begin'#10'end;'#10'end.'#10;
  DOC_OTHER = 'unit DocOther;'#10'interface'#10'procedure Shared;'#10'implementation'#10'procedure Shared;'#10'begin'#10'end;'#10'end.'#10;
  NOTE = '# Notes'#10#10'Start at `TWidget`, then call `Shared` or `Nowhere`.'#10;
  QUALIFIED = '# Entry'#10'The entry is DocBase.TWidget.Run, e.g. in README.md.'#10'## Short'#10'Or `TWidget.Run()`.'#10;
  FENCED = 'Plain text naming `TWidget`.'#10'```'#10'`Shared`'#10'```'#10;

procedure TDLV210DocLinksTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210doclinks');
  FFx.Put('src\App.dpr', APP);
  FFx.Put('src\DocBase.pas', DOC_BASE);
  FFx.Put('src\DocOther.pas', DOC_OTHER);
  var R: TC4Res:= FFx.IndexProj(FFx.P('src\App.dpr'), FFx.Db, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

procedure TDLV210DocLinksTest.TearDown;
begin
  FFx.Free;
end;

{ Scans pDocs and resolves against the index: one line per link (node>qname confidence xweight Lline), then the counts. }
function TDLV210DocLinksTest.Links(const pDocs: string): string;
begin
  var Docs: TDocLinks:= TDocLinks.Create;
  try
    Docs.Scan(pDocs);
    Docs.Resolve(FFx.Db);
    Result:= '';
    for var Link: TDocLink in Docs.Links do
      Result:= Result + Format('%s:%d>%s %s x%d L%d'#10, [Docs.Nodes[Link.FromNode].Path, Docs.Nodes[Link.FromNode].Line, Link.QName,
        (if Link.Confidence = dcCertain then 'certain' else 'inferred'), Link.Weight, Link.Line]);
    Result:= Result + Docs.CountsJson;
  finally
    Docs.Free;
  end;
end;

procedure TDLV210DocLinksTest.NamesOfALine;
begin
  var Text: string:= '';
  for var Name: TDocName in DocNames('Use `Foo.Bar()` not `x + y` or `Baz;`; see Unit1.TFoo. and e.g. this.') do
    Text:= Text + Name.Name + (if Name.Backticked then '`' else '') + ' ';
  Assert.AreEqual('Foo.Bar` Baz` Unit1.TFoo e.g ', Text);
end;

procedure TDLV210DocLinksTest.UniqueLinksAmbiguousIsCounted;
begin
  FFx.Put('docs\notes.md', NOTE);
  Assert.AreEqual('notes.md:1>DocBase.TWidget inferred x1 L3'#10 +
    '{"documents":1,"sections":1,"links":1,"dropped_ambiguous":1,"unknown":1,"skipped_files":0}', Links(FFx.P('docs')));
end;

procedure TDLV210DocLinksTest.QualifiedNameIsCertain;
begin
  FFx.Put('docs\entry.md', QUALIFIED);
  Assert.AreEqual('entry.md:1>DocBase.TWidget.Run certain x1 L2'#10'entry.md:3>DocBase.TWidget.Run inferred x1 L4'#10 +
    '{"documents":1,"sections":2,"links":2,"dropped_ambiguous":0,"unknown":0,"skipped_files":0}', Links(FFx.P('docs')));
end;

procedure TDLV210DocLinksTest.NoNoteNoLinkAndSameBytes;
begin
  FFx.Put('docs\notes.md', NOTE);
  var First: string:= Links(FFx.P('docs'));
  Assert.AreEqual(First, Links(FFx.P('docs')), 'same files, same text');
  Assert.Contains(First, '"links":1', 'the note links');
  TFile.Delete(FFx.P('docs\notes.md'));
  Assert.AreEqual('{"documents":0,"sections":0,"links":0,"dropped_ambiguous":0,"unknown":0,"skipped_files":0}', Links(FFx.P('docs')));
end;

procedure TDLV210DocLinksTest.OnlyTextIsRead;
begin
  FFx.Put('docs\a.txt', FENCED);
  FFx.Put('docs\b.rst', 'Names `TWidget`.'#10);
  TFile.WriteAllBytes(FFx.P('docs\c.md'), TEncoding.ASCII.GetBytes('`TWidget`') + [0]);
  Assert.AreEqual('a.txt:0>DocBase.TWidget inferred x1 L1'#10 +
    '{"documents":1,"sections":0,"links":1,"dropped_ambiguous":0,"unknown":0,"skipped_files":2}', Links(FFx.P('docs')));
end;

procedure TDLV210DocLinksTest.GraphVerbCarriesTheLinks;
begin
  FFx.Put('docs\notes.md', NOTE);
  var R: TC4Res:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'json', '--with-docs', FFx.P('docs'), '--output', FFx.P('g.json')]);
  Assert.AreEqual(0, R.Code, 'json: ' + R.Out);
  Assert.Contains(R.Out, 'with-docs: 1 document(s), 1 section(s), 1 link(s); no link for 1 ambiguous and 1 unknown name(s)');
  var Json: string:= FFx.Text('g.json');
  Assert.Contains(Json, '"doc_links":[{"from":"doc:notes.md#L1","to":"');
  Assert.Contains(Json, '"qname":"DocBase.TWidget","kind":"class","name":"TWidget","confidence":"inferred","line":3,"weight":1}]');
  Assert.Contains(Json, '"doc_dropped":["Shared"]');
  R:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'graphify', '--root', FFx.Work, '--with-docs', FFx.P('docs'), '--output', FFx.P('gf.json')]);
  Assert.AreEqual(0, R.Code, 'graphify: ' + R.Out);
  Json:= FFx.Text('gf.json');
  Assert.Contains(Json, '"label":"notes.md","file_type":"document","source_file":"docs/notes.md"');
  Assert.Contains(Json, '{"source":"docs_notes_md","target":"docs_notes_md_l1","relation":"contains"');
  Assert.Contains(Json, '{"source":"docs_notes_md_l1","target":"src_docbase_twidget","relation":"references","confidence":"INFERRED"');
  Assert.Contains(Json, '"doc_links":{"documents":1,"sections":1,"links":1,"dropped_ambiguous":1,"unknown":1,"skipped_files":0}');
end;

procedure TDLV210DocLinksTest.WrongUsageIsRefused;
begin
  FFx.Put('docs\notes.md', NOTE);
  var R: TC4Res:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'dot', '--with-docs', FFx.P('docs'), '--output', FFx.P('g.dot')]);
  Assert.AreEqual(2, R.Code, 'dot: ' + R.Out);
  Assert.Contains(R.Out, '--with-docs needs --format json, html, graphify or cypher');
  R:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'json', '--with-docs', FFx.P('nothere'), '--output', FFx.P('g.json')]);
  Assert.AreEqual(2, R.Code, 'missing folder: ' + R.Out);
  Assert.Contains(R.Out, '--with-docs: no such file or folder');
  Assert.IsFalse(TFile.Exists(FFx.P('g.json')) or TFile.Exists(FFx.P('g.dot')), 'no output file');
end;

procedure TDLV210DocLinksTest.PlainFilesLinkBareNames;
begin
  FFx.Put('docs\schema.sql', 'CREATE PROCEDURE P_RUN AS'#10'  -- TWidget owns it; Shared is in two units, Nowhere in none'#10'SELECT id FROM customers;'#10);
  FFx.Put('docs\app.ini', '[main]'#10'widget=twidget'#10);
  FFx.Put('docs\cfg.json', '{"class":"TWidget"}'#10);
  Assert.AreEqual('app.ini:0>DocBase.TWidget inferred x1 L2'#10'cfg.json:0>DocBase.TWidget inferred x1 L1'#10 +
    'schema.sql:0>DocBase.TWidget inferred x1 L2'#10 +
    '{"documents":3,"sections":0,"links":3,"dropped_ambiguous":0,"unknown":0,"skipped_files":0}', Links(FFx.P('docs')));
end;

procedure TDLV210DocLinksTest.PdfIsNameAndTitleOnly;
begin
  ForceDirectories(FFx.P('docs'));  // dl:ok ignored-must-use-result@f192 -- REVIEWED 2026-12-21 LZ22-7: test setup, a failed call surfaces at the next read or write
  TFile.WriteAllBytes(FFx.P('docs\design.pdf'), TEncoding.ASCII.GetBytes('%PDF-1.4 TWidget'#10'<< /Title (Design \(draft\) Notes) >>') + [0, 1, 2]);
  var Docs: TDocLinks:= TDocLinks.Create;
  try
    Docs.Scan(FFx.P('docs'));
    Docs.Resolve(FFx.Db);
    Assert.AreEqual<Integer>(1, Docs.Nodes.Count);
    Assert.AreEqual('design.pdf', Docs.Nodes[0].Path);
    Assert.AreEqual('Design (draft) Notes', Docs.Nodes[0].Title);
    Assert.AreEqual<Integer>(0, Docs.Links.Count, 'no text read');
    Assert.AreEqual(0, Docs.Skipped);
  finally
    Docs.Free;
  end;
end;

procedure TDLV210DocLinksTest.HtmlDrawsTheDocuments;
begin
  FFx.Put('docs\notes.md', NOTE);
  var Args: TArray<string>:= ['graph', '--db', FFx.Db, '--format', 'html', '--with-docs', FFx.P('docs'), '--output', FFx.P('g.html')];
  var R: TC4Res:= FFx.Run(Args);
  Assert.AreEqual(0, R.Code, 'html: ' + R.Out);
  var First: string:= FFx.Text('g.html');
  Assert.Contains(First, '<section class="dl-docs">');
  Assert.Contains(First, '<li><code>doc:notes.md</code> document notes.md</li>');
  Assert.Contains(First, '<li><code>doc:notes.md#L1</code> section Notes &rarr; DocBase.TWidget (TWidget, inferred)</li>');
  Assert.Contains(First, '"doc_links":[{"from":"doc:notes.md#L1"');
  FFx.Run(Args);
  Assert.AreEqual(First, FFx.Text('g.html'), 'same input, same bytes');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210DocLinksTest);

end.
