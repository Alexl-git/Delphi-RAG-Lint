unit DLT.V290SavedMap29.CodeMap;

/// <summary>A map is built by hand, kept in a file without links and paths, drawn from the present index, and checked.</summary>
/// <remarks>Category v290savedmap29. The fixture is TCodeMapFx.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V290SavedMap29.Common;

type
  /// <summary>The verb `codemap` on a small project.</summary>
  [TestFixture]
  [Category('v290savedmap29')]
  TDLV290CodeMapTest = class
  private
    FMaps: TCodeMapFx;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    /// <summary>Four nodes: the document has these four and exactly the links the index has between them.</summary>
    [Test] procedure Show_HasTheNodesAndTheirLinks;
    /// <summary>A call from a method that is not on the map belongs to its class, else to its unit.</summary>
    [Test] procedure Links_GoToTheNearestOwner;
    /// <summary>Fields: read and written; the event of a form hands its method over.</summary>
    [Test] procedure Links_FieldsAndEvents;
    /// <summary>A link follows the source: after a change and a new index run it is gone, and the file did not change.</summary>
    [Test] procedure Links_AreReadAtEveryShow;
    /// <summary>Each --kind finds the neighbours and nothing else.</summary>
    [Test]
    [TestCase('callers', 'UOrders.TOrder.Save;callers;UOrders.TOrder.Add(Integer)', ';')]
    [TestCase('callers of a class', 'UOrders.TOrder;callers;UOrders.RunAll', ';')]
    [TestCase('callees', 'UOrders.TOrder.Save;callees;UBase.TStore.Put', ';')]
    [TestCase('callers of a unit', 'UOrders;callers;UMain.TMainForm.BtnGoClick', ';')]
    [TestCase('uses of a unit', 'UOrders;uses;UBase', ';')]
    [TestCase('uses of a class', 'UOrders.TOrder;uses;UBase.TBaseItem|UBase.TStore', ';')]
    [TestCase('uses of a method', 'UBase.TStore.Put;uses;', ';')]
    [TestCase('uses of its own class', 'UBase.TStore.Twin;uses;UBase.TStore', ';')]
    [TestCase('used-by of a unit', 'UBase;used-by;UOrders', ';')]
    [TestCase('used-by of a class', 'UBase.TStore;used-by;UOrders.TOrder', ';')]
    [TestCase('used-by of a field', 'UOrders.TOrder.FTotal;used-by;UOrders.TOrder.Save', ';')]
    [TestCase('ancestors', 'UOrders.TOrder;ancestors;UBase.TBaseItem|UBase.TRoot', ';')]
    [TestCase('descendants', 'UBase.TRoot;descendants;UBase.TBaseItem|UOrders.TOrder', ';')]
    [TestCase('fields of a class', 'UOrders.TOrder;fields;UOrders.TOrder.FStore|UOrders.TOrder.FTotal', ';')]
    [TestCase('fields of a routine', 'UOrders.TOrder.Save;fields;UOrders.TOrder.FStore|UOrders.TOrder.FTotal', ';')]
    procedure Related_Finds(const pName, pKind, pExpected: string);
    /// <summary>--add takes what was found, once; without it the map stays as it is.</summary>
    [Test] procedure Related_Add;
    /// <summary>What the index does not hold is said: the unit System.SysUtils, the ancestor TForm.</summary>
    [Test] procedure Related_SaysWhatIsOutside;
    /// <summary>check is quiet on a sound map; after a routine was renamed it exits 1, names it and the new name.</summary>
    [Test] procedure Check_NamesWhatIsGone;
    /// <summary>A second overload makes a node unclear; the choices are named.</summary>
    [Test] procedure Check_NewOverloadIsAmbiguous;
    /// <summary>Same file and index, same bytes, in every format; the order of the work does not matter.</summary>
    [Test] procedure Output_IsTheSameEveryTime;
    /// <summary>Overloads: the bare name is refused with the choices; each form is a node with its own links.</summary>
    [Test] procedure Overloads_KeepTheirParameters;
    /// <summary>Groups and notes are stored, shown and taken away again.</summary>
    [Test] procedure GroupsAndNotes;
    /// <summary>list names each map with its size.</summary>
    [Test] procedure List_NamesTheMaps;
    /// <summary>--project finds the index of the project and the same maps.</summary>
    [Test] procedure Project_FindsTheMaps;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c4.Common;

procedure TDLV290CodeMapTest.Setup;
begin
  FMaps:= TCodeMapFx.Create('savedmap29');
end;

procedure TDLV290CodeMapTest.TearDown;
begin
  FreeAndNil(FMaps);
end;

procedure TDLV290CodeMapTest.Show_HasTheNodesAndTheirLinks;
begin
  FMaps.Done(['new', 'orders', '--text', 'how an order is saved']);
  FMaps.Done(['add', 'orders', 'TOrder.Save', 'UOrders.TOrder.Add(Integer)', 'uorders.runall', 'TStore.Put']);
  Assert.AreEqual('UBase.TStore.Put|UOrders.RunAll|UOrders.TOrder.Add(Integer)|UOrders.TOrder.Save', FMaps.Nodes('orders'));
  Assert.AreEqual('RunAll calls TOrder.Add(Integer)|TOrder.Add(Integer) calls TOrder.Save|TOrder.Save calls TStore.Put', FMaps.Links('orders'));
  Assert.Contains(FMaps.Done(['show', 'orders']), 'UOrders.TOrder.Add(Integer)  calls (2)  UOrders.TOrder.Save');
end;

procedure TDLV290CodeMapTest.Links_GoToTheNearestOwner;
begin
  FMaps.Done(['new', 'm']);
  FMaps.Done(['add', 'm', 'UOrders.TOrder', 'UBase.TStore', 'UBase.TBaseItem', 'UOrders.RunAll']);
  Assert.AreEqual('RunAll uses TOrder|RunAll calls TOrder|TOrder inherits TBaseItem|TOrder uses TStore|TOrder calls TStore', FMaps.Links('m'));
  FMaps.Done(['add', 'm', 'UOrders.TOrder.Save']);
  Assert.AreEqual('RunAll uses TOrder|RunAll calls TOrder|TOrder inherits TBaseItem|TOrder uses TStore|TOrder contains TOrder.Save|TOrder calls TOrder.Save|' +
    'TOrder.Save calls TStore', FMaps.Links('m'), 'Save is a node now and takes its own call');
  FMaps.Done(['new', 'units']);
  FMaps.Done(['add', 'units', 'UOrders', 'UBase', 'UMain']);
  Assert.AreEqual('UMain uses UOrders|UMain calls UOrders|UOrders uses UBase|UOrders calls UBase', FMaps.Links('units'));
end;

procedure TDLV290CodeMapTest.Links_FieldsAndEvents;
begin
  FMaps.Done(['new', 'm']);
  FMaps.Done(['add', 'm', 'UOrders.TOrder.Save', 'UOrders.TOrder.FTotal', 'TMainForm', 'TMainForm.BtnGoClick']);
  Assert.AreEqual('TMainForm contains TMainForm.BtnGoClick|TMainForm hands over TMainForm.BtnGoClick|TOrder.Save reads TOrder.FTotal|TOrder.Save writes TOrder.FTotal',
    FMaps.Links('m'));
end;

procedure TDLV290CodeMapTest.Links_AreReadAtEveryShow;
begin
  FMaps.Done(['new', 'm']);
  FMaps.Done(['add', 'm', 'UOrders.TOrder.Save', 'UBase.TStore.Put']);
  Assert.AreEqual('TOrder.Save calls TStore.Put', FMaps.Links('m'));
  var Before: string:= FMaps.MapFile('m');
  Assert.DoesNotContain(Before, 'calls');
  FMaps.Fx.Put(ORDERS_UNIT, ORDERS_TEXT.Replace('  FStore.Put(FTotal);'#10, ''));
  FMaps.Reindex;
  Assert.AreEqual('', FMaps.Links('m'));
  Assert.AreEqual(Before, FMaps.MapFile('m'));
end;

procedure TDLV290CodeMapTest.Related_Finds(const pName, pKind, pExpected: string);
begin
  FMaps.Done(['new', 'm']);
  Assert.AreEqual(pExpected, FMaps.Related('m', pName, pKind));
end;

procedure TDLV290CodeMapTest.Related_Add;
begin
  FMaps.Done(['new', 'm']);
  FMaps.Done(['add', 'm', 'UBase.TBaseItem']);
  var Shown: string:= FMaps.Done(['related', 'm', 'UOrders.TOrder', '--kind', 'ancestors']);
  Assert.Contains(Shown, '* class       UBase.TBaseItem');
  Assert.Contains(Shown, '  class       UBase.TRoot');
  Assert.AreEqual('UBase.TBaseItem', FMaps.Nodes('m'), 'without --add');
  FMaps.Done(['related', 'm', 'UOrders.TOrder', '--kind', 'ancestors', '--add', '--group', 'base']);
  Assert.AreEqual('UBase.TBaseItem|UBase.TRoot', FMaps.Nodes('m'));
  Assert.AreEqual(1, C4Cnt(FMaps.MapFile('m'), '"group": "base"'), 'the node that was there keeps its group');
end;

procedure TDLV290CodeMapTest.Related_SaysWhatIsOutside;
begin
  FMaps.Done(['new', 'm']);
  Assert.Contains(FMaps.Done(['related', 'm', 'UOrders', '--kind', 'uses']), 'not in this index: System.SysUtils');
  Assert.Contains(FMaps.Done(['related', 'm', 'TMainForm', '--kind', 'ancestors']), 'not in this index: TForm');
end;

procedure TDLV290CodeMapTest.Check_NamesWhatIsGone;
begin
  FMaps.Done(['new', 'm']);
  FMaps.Done(['add', 'm', 'UOrders.TOrder.Save', 'UOrders.RunAll', 'UBase']);
  Assert.Contains(FMaps.Done(['check', 'm']), 'map m: 3 nodes, 0 not found or not clear');
  FMaps.Fx.Put(ORDERS_UNIT, ORDERS_TEXT.Replace('Save;', 'SaveAll;'));
  FMaps.Reindex;
  var Ran: TC4Res:= FMaps.Map(['check', 'm']);
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'missing: UOrders.TOrder.Save  -- nearest: UOrders.TOrder.SaveAll');
  Assert.DoesNotContain(Ran.Out, 'missing: UOrders.RunAll');
  Ran:= FMaps.Map(['check', 'm', '--json']);
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Assert.IsNotNull(Ran.J, Ran.Out);
  Assert.AreEqual('UOrders.TOrder.Save', Ran.J.GetValue<string>('broken[0].name'));
  Assert.AreEqual('UOrders.RunAll|UOrders.TOrder.Save', FMaps.Nodes('m').Replace('UBase|', ''), 'show keeps the node that is gone');
end;

procedure TDLV290CodeMapTest.Check_NewOverloadIsAmbiguous;
begin
  FMaps.Done(['new', 'm']);
  FMaps.Done(['add', 'm', 'UOrders.RunAll']);
  FMaps.Fx.Put(ORDERS_UNIT, ORDERS_TEXT.Replace('procedure RunAll;'#10'implementation', 'procedure RunAll; overload;'#10'procedure RunAll(pTimes: Integer); overload;'#10'implementation')
    .Replace('end;'#10'end.', 'end;'#10'procedure RunAll(pTimes: Integer);'#10'begin'#10'end;'#10'end.'));
  FMaps.Reindex;
  var Ran: TC4Res:= FMaps.Map(['check', 'm']);
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'ambiguous: UOrders.RunAll  -- one of: ');
  Assert.Contains(Ran.Out, 'UOrders.RunAll()');
  Assert.Contains(Ran.Out, 'UOrders.RunAll(Integer)');
end;

procedure TDLV290CodeMapTest.Output_IsTheSameEveryTime;
begin
  FMaps.Done(['new', 'a']);
  FMaps.Done(['add', 'a', 'UOrders.TOrder', 'UBase.TStore', 'UOrders.RunAll', 'UMain']);
  FMaps.Done(['new', 'b']);
  FMaps.Done(['add', 'b', 'UMain', 'UOrders.RunAll']);
  FMaps.Done(['add', 'b', 'UBase.TStore', 'UOrders.TOrder']);
  Assert.AreEqual(FMaps.MapFile('a'), FMaps.MapFile('b'));
  for var Format: string in ['--json', '--dot', '--html'] do
  begin
    var First: string:= FMaps.Done(['show', 'a', Format]);
    Assert.IsTrue(First.Length > 100, Format);
    Assert.AreEqual(First, FMaps.Done(['show', 'a', Format]), Format);
    FMaps.Done(['show', 'a', Format, '--output', FMaps.Fx.P('out.txt')]);
    Assert.AreEqual(First.Trim, FMaps.Fx.Text('out.txt').Trim, Format + ' --output');
  end;
end;

procedure TDLV290CodeMapTest.Overloads_KeepTheirParameters;
begin
  FMaps.Done(['new', 'm']);
  var Ran: TC4Res:= FMaps.Map(['add', 'm', 'TOrder.Add']);
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'UOrders.TOrder.Add(Integer); UOrders.TOrder.Add(string)');
  FMaps.Done(['add', 'm', 'TOrder.Add(integer)', 'UOrders.TOrder.Add@13']);
  Assert.AreEqual('UOrders.TOrder.Add(Integer)|UOrders.TOrder.Add(string)', FMaps.Nodes('m'));
  Assert.AreEqual('TOrder.Add(string) calls TOrder.Add(Integer)', FMaps.Links('m'));
end;

procedure TDLV290CodeMapTest.GroupsAndNotes;
begin
  FMaps.Done(['new', 'm']);
  FMaps.Done(['add', 'm', 'UOrders.TOrder', 'UBase.TStore', '--group', 'data']);
  FMaps.Done(['group', 'm', 'TStore', '--group', 'storage']);
  FMaps.Done(['note', 'm', 'TStore', '--text', 'writes to disk']);
  FMaps.Done(['note', 'm', '--text', 'a map']);
  var Shown: string:= FMaps.Done(['show', 'm']);
  Assert.Contains(Shown, 'note: a map');
  Assert.Contains(Shown, '[storage]');
  Assert.Contains(Shown, 'note: writes to disk');
  Assert.AreEqual(2, C4Cnt(FMaps.Done(['show', 'm', '--dot']), 'subgraph cluster_'));
  FMaps.Done(['group', 'm', 'TStore', '--clear']);
  FMaps.Done(['note', 'm', 'TStore', '--clear']);
  FMaps.Done(['remove', 'm', 'TOrder']);
  Assert.AreEqual('UBase.TStore', FMaps.Nodes('m'));
  Assert.DoesNotContain(FMaps.MapFile('m'), 'storage');
  Assert.DoesNotContain(FMaps.MapFile('m'), 'disk');
end;

procedure TDLV290CodeMapTest.List_NamesTheMaps;
begin
  Assert.Contains(FMaps.Done(['list']), 'no maps in ');
  FMaps.Done(['new', 'two words']);
  FMaps.Done(['new', 'a', '--text', 'first']);
  FMaps.Done(['add', 'a', 'UBase']);
  Assert.Contains(FMaps.Done(['list']), 'a  1 nodes  first');
  Assert.AreEqual(2, C4Cnt(FMaps.Done(['list', '--json']), '"nodes": '));
end;

procedure TDLV290CodeMapTest.Project_FindsTheMaps;
begin
  FMaps.Fx.Put('src\p.dpr', 'program p;'#10'uses'#10'  UBase in ''UBase.pas'';'#10'begin'#10'end.'#10);
  FMaps.Done(['new', 'm']);
  var Ran: TC4Res:= FMaps.Fx.Run(['codemap', 'list', '--project', FMaps.Fx.P('src\p.dpr')]);
  Assert.AreEqual(0, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'm  0 nodes');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290CodeMapTest);

end.