unit DLT.V210graphml.Export;

/// <summary>`graph --format graphml`: the GraphML shape (graphml / key / graph / node / edge), the keys it declares, the edge
/// facts, XML escaping of a path with an ampersand, the same bytes for the same index, and the help text.</summary>
/// <remarks>The small project holds GraphUser, which calls a routine of GraphEsc; GraphEsc lives in a folder called Q&amp;A.
/// Category v210graphml.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>The GraphML export of the `graph` verb.</summary>
  [TestFixture]
  [Category('v210graphml')]
  TDLV210GraphMlTest = class
  strict private
    FFx: TT4e7Fx;
    function Export: string;
  public
    /// <summary>Writes the small project and indexes it.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The document has the graphml root, the seven key declarations, a directed graph, both units and the link.</summary>
    [Test] procedure ShapeAndKeys;
    /// <summary>The edge carries weight, provenance and confidence of the unit graph.</summary>
    [Test] procedure EdgeFacts;
    /// <summary>An ampersand in a path is written as an entity; control: the check sees a bare one.</summary>
    [Test] procedure NamesAreEscaped;
    /// <summary>Two runs write the same bytes.</summary>
    [Test] procedure SameSourcesSameBytes;
    /// <summary>graphify-only flags, and --with-docs, end with exit code 2 on this format.</summary>
    [Test] procedure WrongUsageIsRefused;
    /// <summary>--help names graphml among the formats.</summary>
    [Test] procedure HelpListsTheFormat;
  end;

implementation

uses
  System.SysUtils,
  DLT.T2c4.Common;

const
  APP = 'program App;'#10'uses'#10'  GraphEsc in ''Q&A\GraphEsc.pas'','#10'  GraphUser in ''GraphUser.pas'';'#10'begin'#10'end.'#10;
  GRAPH_ESC = 'unit GraphEsc;'#10'interface'#10'procedure Ping;'#10'implementation'#10'procedure Ping;'#10'begin'#10'end;'#10'end.'#10;
  GRAPH_USER = 'unit GraphUser;'#10'interface'#10'uses GraphEsc;'#10'procedure Go;'#10'implementation'#10 +
    'procedure Go;'#10'begin'#10'  Ping;'#10'end;'#10'end.'#10;

{ True when the text holds an & that does not start one of the five XML entities. }
function HasBareAmpersand(const pText: string): Boolean;
begin
  Result:= False;
  var At: Integer:= Pos('&', pText);
  while At > 0 do
  begin
    var Rest: string:= Copy(pText, At, 6);
    if not (Rest.StartsWith('&amp;') or Rest.StartsWith('&lt;') or Rest.StartsWith('&gt;') or Rest.StartsWith('&quot;') or
      Rest.StartsWith('&apos;')) then Exit(True);
    At:= Pos('&', pText, At + 1);
  end;
end;

procedure TDLV210GraphMlTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210graphml');
  FFx.Put('src\App.dpr', APP);
  FFx.Put('src\Q&A\GraphEsc.pas', GRAPH_ESC);
  FFx.Put('src\GraphUser.pas', GRAPH_USER);
  var R: TC4Res:= FFx.IndexProj(FFx.P('src\App.dpr'), FFx.Db, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

procedure TDLV210GraphMlTest.TearDown;
begin
  FFx.Free;
end;

function TDLV210GraphMlTest.Export: string;
begin
  var R: TC4Res:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'graphml']);
  Assert.AreEqual(0, R.Code, 'graph exit code: ' + R.Out);
  Result:= R.Out;
end;

procedure TDLV210GraphMlTest.ShapeAndKeys;
begin
  var Doc: string:= Export;
  Assert.Contains(Doc, '<graphml xmlns="http://graphml.graphdrawing.org/xmlns">');
  Assert.Contains(Doc, '</graphml>');
  for var Key: string in ['kind', 'file', 'line', 'community'] do
    Assert.Contains(Doc, '<key id="' + Key + '" for="node"', 'key ' + Key);
  for var Key: string in ['weight', 'provenance', 'confidence'] do
    Assert.Contains(Doc, '<key id="' + Key + '" for="edge"', 'key ' + Key);
  Assert.Contains(Doc, '<graph id="DragLintDeps" edgedefault="directed">');
  Assert.Contains(Doc, '<node id="GraphUser">');
  Assert.Contains(Doc, '<node id="GraphEsc">');
  Assert.Contains(Doc, '<data key="kind">unit</data>');
end;

procedure TDLV210GraphMlTest.EdgeFacts;
begin
  var Doc: string:= Export;
  Assert.Contains(Doc, '<edge id="e0" source="GraphUser" target="GraphEsc">');
  Assert.Contains(Doc, '<data key="provenance">EXTRACTED</data><data key="confidence">1.00</data>');
end;

procedure TDLV210GraphMlTest.NamesAreEscaped;
begin
  var Doc: string:= Export;
  Assert.Contains(Doc, 'Q&amp;A', 'the path of GraphEsc');
  Assert.IsFalse(HasBareAmpersand(Doc), 'a bare ampersand');
  Assert.IsTrue(HasBareAmpersand('a & b &amp; c'), 'control: the check can fail');
  Assert.IsFalse(HasBareAmpersand('a &amp; b &lt;'), 'control: the check can pass');
end;

procedure TDLV210GraphMlTest.SameSourcesSameBytes;
begin
  Assert.AreEqual(Export, Export);
end;

procedure TDLV210GraphMlTest.WrongUsageIsRefused;
begin
  Assert.AreEqual(2, FFx.Run(['graph', '--db', FFx.Db, '--format', 'graphml', '--level', 'unit']).Code, '--level');
  Assert.AreEqual(2, FFx.Run(['graph', '--db', FFx.Db, '--format', 'graphml', '--with-docs', FFx.P('src')]).Code, '--with-docs');
end;

procedure TDLV210GraphMlTest.HelpListsTheFormat;
begin
  Assert.Contains(FFx.Run(['--help']).Out, 'graphml');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210GraphMlTest);

end.
