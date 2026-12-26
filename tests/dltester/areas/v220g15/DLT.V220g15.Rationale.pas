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
    class function Lines(const pJson, pUnit: string; const pMarkers: array of string): string; static;
    function LintLines(const pUnit: string): string;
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
    /// <summary>A marker comment continued on the next `//` lines stays one note; a marker, a blank line or a wrapped TODO sentence ends or leaves it.</summary>
    [Test] procedure ContinuationLinesStayOneNote;
    /// <summary>TODO and FIXME notes are the todo-comment lint findings of the same unit, line for line.</summary>
    [Test] procedure TodoNotesEqualTodoLint;
    /// <summary>--rationale-max keeps the rationale class first, says what it dropped, 0 lifts the cap, a bad value exits 2.</summary>
    [Test] procedure CapKeepsAndSaysWhatDropped;
    /// <summary>settings.rationaleMask false in .drag-lint.json writes the text as it is; the default and a true value mask.</summary>
    [Test] procedure MaskIsASetting;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.Generics.Collections,
  DLT.T2c4.Common;

const
  CAP = 4; { --rationale-max of the cap test: fewer than the notes of the fixture, more than none }
  APP = 'program App;'#10'uses'#10'  RatA in ''RatA.pas'','#10'  RatB in ''RatB.pas'','#10 +
    '  RatC in ''RatC.pas'';'#10'begin'#10'end.'#10;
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
  RAT_C = 'unit RatC;'#10 +
    'interface'#10 +
    'procedure Cont;'#10 +
    'procedure Todos;'#10 +
    'implementation'#10 +
    '// WHY: the retry waits'#10 +
    '// because the driver drops'#10 +
    '// the first call'#10 +
    'procedure Cont;'#10 +
    'begin'#10 +
    'end;'#10 +
    #10 +
    '// NOTE: stops at the blank line'#10 +
    #10 +
    '// not part of the note'#10 +
    #10 +
    '// TODO: first item'#10 +
    '// FIXME(bob): second item'#10 +
    '{ TODO 2 -oAlex -cParser : wire it }'#10 +
    '// TODO -oYADF : stub'#10 +
    '// todo items live elsewhere'#10 +
    '// the list of open work has a long sentence that wraps'#10 +
    '// TODO list continues the sentence'#10 +
    '// BUG: positive control, no todo-comment finding'#10 +
    'procedure Todos;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.'#10;
  RAT_B = 'unit RatB;'#10 +
    'interface'#10 +
    'uses RatA, RatC;'#10 +
    'procedure Go;'#10 +
    'implementation'#10 +
    'procedure Go;'#10 +
    'begin'#10 +
    '  Pub;'#10 +
    '  Cont;'#10 +
    '  Todos;'#10 +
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
  FFx.Put('src\RatC.pas', RAT_C);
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
    if (Format = 'graphify') or (Format = 'json') or (Format = 'html') then
      Assert.IsTrue(ContainsText(On, 'rationale'), Format + ': positive control, the default export mentions rationale');
  end;
end;

procedure TDLV220RationaleTest.OtherFormatsCarryTheNotes;
begin
  var Json: string:= Export('json', 'g.json', []);
  Assert.IsTrue(ContainsText(Json, '"rationale_nodes":['), 'json nodes');
  Assert.IsTrue(ContainsText(Json, '"rationale_edges":['), 'json edges');
  Assert.IsTrue(ContainsText(Json, '"marker":"HACK"'), 'json marker');
  Assert.IsFalse(ContainsText(Json, 'hunter2'), 'json masks');
  Assert.IsTrue(ContainsText(Json, 'password=***'), 'json masks: positive control, the masked note is in the export');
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

{ Sorted line numbers (comma separated) of the rationale notes of one unit whose marker is in pMarkers, from a `graph --format json` file. }
class function TDLV220RationaleTest.Lines(const pJson, pUnit: string; const pMarkers: array of string): string;
begin
  var Got: TList<Integer>:= TList<Integer>.Create;
  var Graph: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    for var Node: TJSONValue in Graph.GetValue<TJSONArray>('rationale_nodes') do
      if EndsText('\' + pUnit + '.pas', Node.GetValue<string>('file')) and MatchText(Node.GetValue<string>('marker'), pMarkers) then
        Got.Add(Node.GetValue<Integer>('line'));
    Got.Sort;
    Result:= '';
    for var L: Integer in Got do Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
  finally
    Graph.Free;
    Got.Free;
  end;
end;

{ Sorted line numbers (comma separated) of the todo-comment findings of one unit. }
function TDLV220RationaleTest.LintLines(const pUnit: string): string;
begin
  var R: TC4Res:= FFx.Run(['lint-all', '--db', FFx.Db, '--rule', 'todo-comment', '--json']);
  var B: Integer:= R.Out.IndexOf('[');
  Assert.IsTrue(B >= 0, 'lint-all printed no JSON array: ' + R.Out);
  var Got: TList<Integer>:= TList<Integer>.Create;
  { the array ends on a line of its own; a progress line of a slow run, 'lint-all: [1/2] ..', may follow it }
  var Arr: TJSONValue:= TJSONObject.ParseJSONValue(R.Out.Substring(B, R.Out.LastIndexOf(#10']') - B + 2));
  Assert.IsNotNull(Arr, 'lint-all JSON did not parse: ' + R.Out);
  try
    for var F: TJSONValue in Arr as TJSONArray do
      if (F.GetValue<string>('rule') = 'todo-comment') and EndsText('\' + pUnit + '.pas', F.GetValue<string>('file_path')) then
        Got.Add(F.GetValue<Integer>('start_line'));
    Got.Sort;
    Result:= '';
    for var L: Integer in Got do Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
  finally
    Arr.Free;
    Got.Free;
  end;
end;

procedure TDLV220RationaleTest.ContinuationLinesStayOneNote;
begin
  var Json: string:= Export('json', 'c.json', []);
  Assert.IsTrue(ContainsText(Json, 'WHY: the retry waits because the driver drops the first call'), 'three // lines are one note');
  Assert.IsTrue(ContainsText(Json, 'NOTE: stops at the blank line'), 'positive control: the note itself');
  Assert.IsFalse(ContainsText(Json, 'not part of the note'), 'a blank line ends the note');
  Assert.IsFalse(ContainsText(Json, 'first item FIXME'), 'a marker line is its own note');
  Assert.IsFalse(ContainsText(Json, 'wraps TODO'), 'a wrapped TODO sentence is no note and joins none');
  Assert.AreEqual('6,13,17,18,19,24', Lines(Json, 'RatC', ['WHY', 'NOTE', 'TODO', 'FIXME', 'BUG']));
end;

procedure TDLV220RationaleTest.TodoNotesEqualTodoLint;
begin
  var Notes: string:= Lines(Export('json', 'p.json', []), 'RatC', ['TODO', 'FIXME']);
  var Lint: string:= LintLines('RatC');
  Assert.AreNotEqual('', Lint, 'positive control: the todo-comment rule found the fixture markers');
  Assert.AreEqual(Lint, Notes, 'TODO / FIXME notes = todo-comment findings (RatC lines)');
end;

procedure TDLV220RationaleTest.CapKeepsAndSaysWhatDropped;
begin
  var Full: TC4Res:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'json', '--output', FFx.P('all.json')]);
  Assert.AreEqual(0, Full.Code, Full.Out);
  Assert.IsFalse(ContainsText(Full.Out, 'dropped'), 'no cap, no dropped line (positive control)');
  var Total: Integer:= (TJSONObject.ParseJSONValue(FFx.Text('all.json')).GetValue<TJSONArray>('rationale_nodes')).Count;
  var Cut: TC4Res:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'json', '--output', FFx.P('cut.json'), '--rationale-max', IntToStr(CAP)]);
  Assert.AreEqual(0, Cut.Code, Cut.Out);
  var Kept: TJSONArray:= TJSONObject.ParseJSONValue(FFx.Text('cut.json')).GetValue<TJSONArray>('rationale_nodes');
  Assert.AreEqual(CAP, Kept.Count, 'kept the cap');
  for var Node: TJSONValue in Kept do
    Assert.AreEqual('rationale', Node.GetValue<string>('class'), 'the rationale class is kept before the work class');
  Assert.IsTrue(ContainsText(Cut.Out, Format('kept %d of %d, dropped %d', [CAP, Total, Total - CAP])), 'says what was kept and dropped: ' + Cut.Out);
  Assert.IsTrue(ContainsText(Cut.Out, 'TODO'), 'names the dropped markers: ' + Cut.Out);
  var Lifted: TC4Res:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'graphify', '--root', FFx.P('src'), '--output', FFx.P('lift.json'), '--rationale-max', '0']);
  Assert.AreEqual(0, Lifted.Code, Lifted.Out);
  Assert.IsFalse(ContainsText(Lifted.Out, 'dropped'), '0 lifts the cap');
  var Capped: TC4Res:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'graphify', '--root', FFx.P('src'), '--output', FFx.P('gcut.json'), '--rationale-max', IntToStr(CAP)]);
  Assert.IsTrue(ContainsText(Capped.Out, 'dropped'), 'graphify says it too: ' + Capped.Out);
  Assert.AreEqual(2, FFx.Run(['graph', '--db', FFx.Db, '--format', 'json', '--rationale-max', 'many']).Code, 'not a number');
  Assert.AreEqual(2, FFx.Run(['graph', '--db', FFx.Db, '--format', 'json', '--rationale-max', '-1']).Code, 'negative');
end;

procedure TDLV220RationaleTest.MaskIsASetting;
begin
  Assert.IsFalse(ContainsText(Export('json', 'd.json', []), 'hunter2'), 'default masks (positive control)');
  FFx.Put('.drag-lint.json', '{"settings":{"rationaleMask":false}}');
  FFx.Cwd:= FFx.Work;
  Assert.IsTrue(ContainsText(Export('json', 's.json', []), 'hunter2'), 'the setting switches masking off');
  FFx.Put('.drag-lint.json', '{"settings":{"rationaleMask":true}}');
  Assert.IsFalse(ContainsText(Export('json', 't.json', []), 'hunter2'), 'true masks');
end;


initialization
  TDUnitX.RegisterTestFixture(TDLV220RationaleTest);

end.
