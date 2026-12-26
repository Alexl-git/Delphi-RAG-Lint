unit DLT.V290SavedMap29.Hostile;

/// <summary>What must not happen: a map lost, half changed or written elsewhere, a wrong symbol taken, a path or a script that
/// leaves with the page.</summary>
/// <remarks>Category v290savedmap29. The fixture is TCodeMapFx.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V290SavedMap29.Common;

type
  /// <summary>Wrong names, wrong files and wrong command lines.</summary>
  [TestFixture]
  [Category('v290savedmap29')]
  TDLV290CodeMapHostileTest = class
  private
    FMaps: TCodeMapFx;
    procedure PutMap(const pText: string);
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    /// <summary>A map of another schema, with an unknown key, with a wrong value or no JSON is refused by show, check and add,
    /// and stays as it is.</summary>
    [Test]
    [TestCase('schema', '{"schema":"codemap/2","nodes":[]}~codemap/2', '~')]
    [TestCase('no schema', '{"nodes":[]}~schema', '~')]
    [TestCase('key', '{"schema":"codemap/1","nodes":[],"colour":"red"}~colour', '~')]
    [TestCase('node key', '{"schema":"codemap/1","nodes":[{"name":"UBase","color":1}]}~color', '~')]
    [TestCase('name', '{"schema":"codemap/1","nodes":[{"name":7}]}~name', '~')]
    [TestCase('twice', '{"schema":"codemap/1","nodes":[{"name":"UBase"},{"name":"ubase"}]}~twice', '~')]
    [TestCase('half a file', '{"schema":"codemap/1","nod~JSON', '~')]
    procedure BadFile_IsRefused(const pText, pReason: string);
    /// <summary>One unknown name among several: nothing is added, the nearest name is given.</summary>
    [Test] procedure UnknownName_ChangesNothing;
    /// <summary>`new` never replaces a map.</summary>
    [Test] procedure New_KeepsAnExistingMap;
    /// <summary>A name that is a path or a device is refused; a full path of a map file is taken.</summary>
    [Test] procedure MapName_StaysInTheFolder;
    /// <summary>TList2 and TList2 with a type parameter are two nodes; the plain name means the plain one.</summary>
    [Test] procedure GenericTwin_IsAnotherNode;
    /// <summary>A stored name is taken as a whole: a symbol whose name only ends in it is not the node.</summary>
    [Test] procedure StoredName_IsNotATail;
    /// <summary>The file, the JSON, the dot text and the page hold no path of this machine.</summary>
    [Test] procedure Output_HasNoFullPath;
    /// <summary>Notes with markup, quotes and letters beyond ASCII do not break a format; stored positions are used.</summary>
    [Test] procedure Page_EscapesAndPlaces;
    /// <summary>Wrong command lines: the exit code and no map.</summary>
    [Test] procedure Usage_Errors;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T2c4.Common;

const
  MAP_FILE = 'src\_D-RAG\maps\m.dlmap.json';

procedure TDLV290CodeMapHostileTest.Setup;
begin
  FMaps:= TCodeMapFx.Create('savedmap29h');
end;

procedure TDLV290CodeMapHostileTest.TearDown;
begin
  FreeAndNil(FMaps);
end;

procedure TDLV290CodeMapHostileTest.PutMap(const pText: string);
begin
  TDirectory.CreateDirectory(FMaps.Fx.P('src\_D-RAG\maps'));
  TFile.WriteAllText(FMaps.Fx.P(MAP_FILE), pText);
end;

procedure TDLV290CodeMapHostileTest.BadFile_IsRefused(const pText, pReason: string);
begin
  PutMap(pText);
  for var Action: string in ['show', 'check', 'add'] do
  begin
    var Args: TArray<string>:= [Action, 'm'];
    if Action = 'add' then Args:= Args + ['UBase'];
    var Ran: TC4Res:= FMaps.Map(Args);
    Assert.AreEqual(2, Ran.Code, Action + ': ' + Ran.Out);
    Assert.Contains(Ran.Out, 'cannot be used');
    Assert.Contains(Ran.Out, pReason);
  end;
  Assert.AreEqual(pText, FMaps.MapFile('m'));
  Assert.Contains(FMaps.Done(['list']), 'cannot be used');
end;

procedure TDLV290CodeMapHostileTest.UnknownName_ChangesNothing;
begin
  FMaps.Done(['new', 'm']);
  var Before: string:= FMaps.MapFile('m');
  var Ran: TC4Res:= FMaps.Map(['add', 'm', 'UBase', 'UOrders.TOrder.Sav']);
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'not in the index: UOrders.TOrder.Sav. Nearest: UOrders.TOrder.Save');
  Assert.AreEqual(Before, FMaps.MapFile('m'));
  FMaps.Done(['add', 'm', 'UBase']);
  Before:= FMaps.MapFile('m');
  Assert.AreEqual(1, FMaps.Map(['remove', 'm', 'UBase', 'UMain']).Code);
  Assert.AreEqual(Before, FMaps.MapFile('m'), 'remove');
  Assert.AreEqual(1, FMaps.Map(['add', 'm', 'O']).Code, 'a local variable is no node');
end;

procedure TDLV290CodeMapHostileTest.New_KeepsAnExistingMap;
begin
  FMaps.Done(['new', 'm']);
  FMaps.Done(['add', 'm', 'UBase']);
  Assert.AreEqual(2, FMaps.Map(['new', 'M']).Code);
  Assert.AreEqual('UBase', FMaps.Nodes('m'));
end;

procedure TDLV290CodeMapHostileTest.MapName_StaysInTheFolder;
begin
  for var Name: string in ['..\m', 'a/b', 'C:m', '..', 'nul', 'COM1.x', 'a*', 'm '] do
    Assert.AreEqual(2, FMaps.Map(['new', Name]).Code, Name);
  Assert.IsFalse(TDirectory.Exists(FMaps.Fx.P('src\_D-RAG\maps')));
  Assert.IsFalse(TFile.Exists(FMaps.Fx.P('src\_D-RAG\m.dlmap.json')));
  var Elsewhere: string:= FMaps.Fx.P('shared\team.dlmap.json');
  FMaps.Done(['new', Elsewhere]);
  FMaps.Done(['add', Elsewhere, 'UBase']);
  Assert.AreEqual('UBase', FMaps.Nodes(Elsewhere));
end;

procedure TDLV290CodeMapHostileTest.GenericTwin_IsAnotherNode;
begin
  FMaps.Done(['new', 'm']);
  FMaps.Done(['add', 'm', 'UBase.TList2']);
  Assert.AreEqual('UBase.TList2', FMaps.Nodes('m'));
  FMaps.Done(['add', 'm', 'UBase.TList2<T>', 'UBase.TList2.Push']);
  Assert.AreEqual('UBase.TList2|UBase.TList2.Push|UBase.TList2<T>', FMaps.Nodes('m'));
  Assert.AreEqual('TList2<T> contains TList2.Push', FMaps.Links('m'));
end;

procedure TDLV290CodeMapHostileTest.StoredName_IsNotATail;
begin
  PutMap('{"schema":"codemap/1","nodes":[{"name":"TOrder.Save","kind":"method"}]}');
  var Ran: TC4Res:= FMaps.Map(['check', 'm']);
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'missing: TOrder.Save');
end;

procedure TDLV290CodeMapHostileTest.Output_HasNoFullPath;
begin
  FMaps.Done(['new', 'm']);
  FMaps.Done(['add', 'm', 'UOrders.TOrder', 'UBase', 'UMain']);
  var Folder: string:= ExtractFileName(ExcludeTrailingPathDelimiter(FMaps.Fx.Work));
  Assert.DoesNotContain(FMaps.MapFile('m'), Folder);
  Assert.DoesNotContain(FMaps.MapFile('m'), 'UOrders.pas');
  for var Format: string in ['--json', '--dot', '--html'] do Assert.DoesNotContain(FMaps.Done(['show', 'm', Format]), Folder, Format);
  Assert.Contains(FMaps.Done(['show', 'm', '--json']), '"file": "UOrders.pas"');
end;

procedure TDLV290CodeMapHostileTest.Page_EscapesAndPlaces;
begin
  PutMap('{"schema":"codemap/1","note":"</script><b>\u00e9 \"q\"","nodes":[{"name":"UBase","kind":"unit","group":"a&b","x":300,"y":40},{"name":"UOrders","kind":"unit"}]}');
  var Page: string:= FMaps.Done(['show', 'm', '--html']);
  Assert.AreEqual(1, C4Cnt(Page, '</script>'));
  Assert.DoesNotContain(Page, '<b>');
  Assert.Contains(Page, '&#233;');
  Assert.Contains(Page, 'a&#38;b');
  Assert.Contains(Page, '<title>UBase</title><rect x="300" y="40"');
  Assert.IsFalse(C4Rx(Page, '[^\x00-\x7F]'), '7-bit');
  var Start: Integer:= Page.IndexOf('id="codemap-data">') + Length('id="codemap-data">');
  var Data: TJSONValue:= TJSONObject.ParseJSONValue(Page.Substring(Start, Page.IndexOf('</script>') - Start));
  try
    Assert.IsNotNull(Data, 'the data of the page');
    Assert.AreEqual('</script><b>'#$00E9' "q"', Data.GetValue<string>('note'));
  finally
    Data.Free;
  end;
  FMaps.Done(['note', 'm', 'UBase', '--text', 'x']);
  Assert.Contains(FMaps.MapFile('m'), '"x": 300');
  Assert.Contains(FMaps.MapFile('m'), 'a&b');
end;

procedure TDLV290CodeMapHostileTest.Usage_Errors;
begin
  Assert.AreEqual(2, FMaps.Map([]).Code, 'no action');
  Assert.AreEqual(2, FMaps.Map(['draw', 'm']).Code, 'unknown action');
  Assert.AreEqual(2, FMaps.Map(['show']).Code, 'no map');
  Assert.AreEqual(2, FMaps.Map(['show', 'm']).Code, 'no such map');
  FMaps.Done(['new', 'm']);
  Assert.AreEqual(3, FMaps.Map(['show', 'm', '--svg']).Code, 'unknown flag');
  Assert.AreEqual(2, FMaps.Map(['show', 'm', '--json', '--dot']).Code, 'two formats');
  Assert.AreEqual(2, FMaps.Map(['add', 'm', 'UBase', '--json']).Code, 'a flag of another action');
  Assert.AreEqual(2, FMaps.Map(['related', 'm', 'UBase', '--kind', 'friends']).Code, 'unknown kind');
  Assert.AreEqual(2, FMaps.Map(['related', 'm', 'UBase', '--kind', 'ancestors']).Code, 'the ancestors of a unit');
  Assert.AreEqual(2, FMaps.Map(['note', 'm', 'UBase']).Code, 'note without --text must not delete');
  Assert.AreEqual(2, FMaps.Fx.Run(['codemap', 'list', '--db', FMaps.Fx.P('none.sqlite')]).Code, 'no index');
  Assert.IsFalse(TFile.Exists(FMaps.Fx.P('none.sqlite')), 'no index is made');
  Assert.AreEqual(0, FMaps.Fx.Run(['codemap', '--help']).Code);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290CodeMapHostileTest);

end.