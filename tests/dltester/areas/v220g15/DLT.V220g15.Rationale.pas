unit DLT.V220g15.Rationale;

/// <summary>`graph` rationale notes (2.2 G15): which comments become a note, where each note hangs, the masking of secrets,
/// the switches, and the same notes in graphify, json, dot, mermaid and html.</summary>
/// <remarks>The small project holds one unit with every placement (next-declaration, end-of-line, statement, block), comments
/// that must NOT become a note (prose, a marker that does not open the comment, a bare marker, a tool stub) and a second unit
/// with secret-looking text. Category v220g15.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>Rationale notes of the `graph` verb.</summary>
  [TestFixture]
  [Category('v220g15')]
  TDLV220RationaleTest = class
  strict private
    FFx: TT4e7Fx;
    function Export(const pFormat, pFile: string; const pExtra: array of string): string;
    function Notes(const pJson: string): string;
  public
    /// <summary>Writes the small project and indexes it.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Each marker class and anchor kind hangs on the right symbol; prose, late markers, bare markers and stubs make none.</summary>
    [Test] procedure NotesHangOnTheirAnchor;
    /// <summary>The notes carry the format fields: file_type rationale, the marker, its class and a rationale_for link.</summary>
    [Test] procedure NotesFollowTheFormat;
    /// <summary>Secret-looking text is masked by default; DL:UNMASK keeps one comment; --no-rationale-mask keeps all.</summary>
    [Test] procedure SecretsAreMasked;
    /// <summary>--level unit hangs every note on its unit.</summary>
    [Test] procedure UnitLevelHangsOnTheUnit;
    /// <summary>--rationale none leaves every format without a note; the default has them (positive control).</summary>
    [Test] procedure NoneLeavesNoNote;
    /// <summary>json, dot, mermaid and html draw the notes on by default.</summary>
    [Test] procedure OtherFormatsCarryTheNotes;
    /// <summary>A wrong --rationale value ends with exit code 2.</summary>
    [Test] procedure WrongValueIsRefused;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.Generics.Collections,
  DLT.T2c4.Common;

const
  APP = 'program App;'#10'uses'#10'  RatA in ''RatA.pas'','#10'  RatB in ''RatB.pas'';'#10'begin'#10'end.'#10;
  RAT_A = 'unit RatA;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TCache = class'#10 +
    '  public'#10 +
    '    // WHY: the cache is per database, not per process'#10 +
    '    procedure Fill;'#10 +
    '    // Note that this prose is no marker'#10 +
    '    /// <para>WARNING: not thread-safe</para>'#10 +
    '    procedure Drop;'#10 +
    '    procedure Run;'#10 +
    '  end;'#10 +
    'procedure Pub;'#10 +
    'implementation'#10 +
    'procedure TCache.Fill;'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TCache.Drop;'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TCache.Run;'#10 +
    'var X: Integer;'#10 +
    'begin'#10 +
    '  X:= 1; // HACK: sleep before the retry, the driver drops the first call'#10 +
    '  // IMPORTANT: keep the order of these two calls'#10 +
    '  Fill;'#10 +
    '  // todo items are listed elsewhere'#10 +
    '  // why not'#10 +
    '  // NOTE:'#10 +
    '  // FIXME'#10 +
    '  Drop;'#10 +
    'end;'#10 +
    #10 +
    '{ NOTE: this block stands for the whole unit }'#10 +
    #10 +
    '{ plain text opens this comment.'#10 +
    '  WHY: a late marker is no note }'#10 +
    #10 +
    '{ TODO -oYADF : unclosed block stub }'#10 +
    #10 +
    '{ BUG: positive control, the marker opens the comment }'#10 +
    #10 +
    '// TODO(alex): wire the pool'#10 +
    'procedure Tail;'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure Pub;'#10 +
    'begin'#10 +
    '  Tail;'#10 +
    'end;'#10 +
    'end.'#10;
  RAT_B = 'unit RatB;'#10 +
    'interface'#10 +
    'uses RatA;'#10 +
    'procedure Go;'#10 +
    'implementation'#10 +
    'procedure Go;'#10 +
    'begin'#10 +
    '  Pub;'#10 +
    '  // NOTE: log in with password=hunter2 on the demo box'#10 +
    '  // NOTE: kept as written, password=hunter3 DL:UNMASK'#10 +
    '  // NOTE: key 0123456789abcdef0123456789abcdef in the sample'#10 +
    'end;'#10 +
    'end.'#10;
  EXPECTED_A =
    'BUG|block|RatA'#10 +
    'HACK|end-of-line|RatA.TCache.Run'#10 +
    'IMPORTANT|statement|RatA.TCache.Run'#10 +
    'NOTE|block|RatA'#10 +
    'TODO|next-declaration|RatA.Tail'#10 +
    'WARNING|next-declaration|RatA.TCache.Drop'#10 +
    'WHY|next-declaration|RatA.TCache.Fill';

procedure TDLV220RationaleTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v220g15');
  FFx.Put('src\App.dpr', APP);
  FFx.Put('src\RatA.pas', RAT_A);
  FFx.Put('src\RatB.pas', RAT_B);
  var R: TC4Res:= FFx.IndexProj(FFx.P('src\App.dpr'), FFx.Db, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

procedure TDLV220RationaleTest.TearDown;
begin
  FFx.Free;
end;

{ The text of the file `graph` wrote. }
function TDLV220RationaleTest.Export(const pFormat, pFile: string; const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['graph', '--db', FFx.Db, '--format', pFormat, '--output', FFx.P(pFile)];
  if pFormat = 'graphify' then Args:= Args + ['--root', FFx.P('src')];
  for var Extra: string in pExtra do Args:= Args + [Extra];
  var R: TC4Res:= FFx.Run(Args);
  Assert.AreEqual(0, R.Code, 'graph exit code: ' + R.Out);
  Result:= FFx.Text(pFile);
end;

{ One line per rationale node of a graphify file, sorted: marker|anchor kind|qualified name of the target. }
function TDLV220RationaleTest.Notes(const pJson: string): string;
begin
  var Lines: TStringList:= TStringList.Create;
  var Graph: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  var Target: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    for var Link: TJSONValue in Graph.GetValue<TJSONArray>('links') do
      if Link.GetValue<string>('relation') = 'rationale_for' then Target.Add(Link.GetValue<string>('source'), Link.GetValue<string>('dl_qname'));
    for var Node: TJSONValue in Graph.GetValue<TJSONArray>('nodes') do
      if Node.GetValue<string>('file_type') = 'rationale' then
        Lines.Add(Format('%s|%s|%s', [Node.GetValue<string>('dl_marker'), Node.GetValue<string>('dl_anchor'), Target[Node.GetValue<string>('id')]]));
    Lines.Sort;
    Result:= Trim(Lines.Text);
  finally
    Target.Free;
    Graph.Free;
    Lines.Free;
  end;
end;

procedure TDLV220RationaleTest.NotesHangOnTheirAnchor;
begin
  var Json: string:= Export('graphify', 'g.json', ['--name', 'RatA']);
  var Got: string:= Notes(Json);
  Assert.AreEqual(Trim(EXPECTED_A), StringReplace(Got, #13#10, #10, [rfReplaceAll]));
  Assert.IsFalse(ContainsText(Json, 'late marker'), 'a marker that does not open the comment is no note');
  Assert.IsFalse(ContainsText(Json, 'unclosed block'), 'a tool stub is no note');
  Assert.IsFalse(ContainsText(Json, 'is no marker'), 'prose is no note');
end;

procedure TDLV220RationaleTest.NotesFollowTheFormat;
begin
  var Json: string:= Export('graphify', 'g.json', []);
  Assert.IsTrue(ContainsText(Json, '"relation":"rationale_for"'), 'the link');
  Assert.IsTrue(ContainsText(Json, '"confidence":"EXTRACTED"'), 'EXTRACTED');
  Assert.IsTrue(ContainsText(Json, '"dl_marker_class":"work"'), 'work class');
  Assert.IsTrue(ContainsText(Json, '"dl_marker_class":"rationale"'), 'rationale class');
  Assert.IsTrue(ContainsText(Json, '"rationale":{"rationale":'), 'header counts');
end;

procedure TDLV220RationaleTest.SecretsAreMasked;
begin
  var Json: string:= Export('graphify', 'g.json', []);
  Assert.IsFalse(ContainsText(Json, 'hunter2'), 'password value masked');
  Assert.IsTrue(ContainsText(Json, 'password=***'), 'the key stays, the value is ***');
  Assert.IsFalse(ContainsText(Json, '0123456789abcdef0123456789abcdef'), 'long hex masked');
  Assert.IsTrue(ContainsText(Json, 'hunter3'), 'DL:UNMASK keeps its comment');
  Assert.IsFalse(ContainsText(Json, 'DL:UNMASK'), 'the opt-out token is not part of the text');
  var Plain: string:= Export('graphify', 'p.json', ['--no-rationale-mask']);
  Assert.IsTrue(ContainsText(Plain, 'hunter2'), 'masking off keeps the value');
  Assert.IsTrue(ContainsText(Plain, '0123456789abcdef0123456789abcdef'), 'masking off keeps the hex');
end;

procedure TDLV220RationaleTest.UnitLevelHangsOnTheUnit;
begin
  var Got: string:= StringReplace(Notes(Export('graphify', 'u.json', ['--level', 'unit', '--name', 'RatA'])), #13#10, #10, [rfReplaceAll]);
  Assert.AreEqual('BUG|block|RatA'#10'HACK|end-of-line|RatA'#10'IMPORTANT|statement|RatA'#10'NOTE|block|RatA'#10 +
    'TODO|next-declaration|RatA'#10'WARNING|next-declaration|RatA'#10'WHY|next-declaration|RatA', Got);
end;

procedure TDLV220RationaleTest.NoneLeavesNoNote;
begin
  for var Format: string in ['graphify', 'json', 'dot', 'mermaid', 'html'] do
  begin
    var On: string:= Export(Format, 'on.out', []);
    var Off: string:= Export(Format, 'off.out', ['--rationale', 'none']);
    Assert.IsTrue(ContainsText(On, 'cache is per database'), Format + ': default has the note (positive control)');
    Assert.IsFalse(ContainsText(Off, 'cache is per database'), Format + ': --rationale none has no note');
    Assert.IsFalse(ContainsText(Off, 'rationale'), Format + ': --rationale none leaves no trace');
  end;
end;

procedure TDLV220RationaleTest.OtherFormatsCarryTheNotes;
begin
  var Json: string:= Export('json', 'g.json', []);
  Assert.IsTrue(ContainsText(Json, '"rationale_nodes":['), 'json nodes');
  Assert.IsTrue(ContainsText(Json, '"rationale_edges":['), 'json edges');
  Assert.IsTrue(ContainsText(Json, '"marker":"HACK"'), 'json marker');
  Assert.IsFalse(ContainsText(Json, 'hunter2'), 'json masks');
  var Dot: string:= Export('dot', 'g.dot', []);
  Assert.IsTrue(ContainsText(Dot, 'shape=note'), 'dot note shape');
  Assert.IsTrue(ContainsText(Dot, 'WHY: the cache is per database'), 'dot text');
  var Mermaid: string:= Export('mermaid', 'g.mmd', []);
  Assert.IsTrue(ContainsText(Mermaid, 'note1["'), 'mermaid note');
  Assert.IsTrue(ContainsText(Mermaid, ' -.- RatA'), 'mermaid dotted link');
  var Html: string:= Export('html', 'g.html', []);
  Assert.IsTrue(ContainsText(Html, 'Show rationale'), 'html check box');
  Assert.IsTrue(ContainsText(Html, 'class="note"'), 'html notes');
end;

procedure TDLV220RationaleTest.WrongValueIsRefused;
begin
  for var Format: string in ['graphify', 'json'] do
    Assert.AreEqual(2, FFx.Run(['graph', '--db', FFx.Db, '--format', Format, '--rationale', 'maybe']).Code, Format);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220RationaleTest);

end.
