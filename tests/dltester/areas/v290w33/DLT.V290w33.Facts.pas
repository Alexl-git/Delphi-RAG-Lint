unit DLT.V290w33.Facts;

/// <summary>2.9 W3-3: facts of the index. The values of an enumeration without a name are symbols and their reads bind;
/// a field access is stored for a data field only; a function read from an array, a pointer through an <c>absolute</c>
/// pair and a class operator of a library record are effects; an unindexed file does not answer from another file of its
/// name.</summary>
/// <remarks>Fixtures tests\callresolve\fixtures\nearscopes\x9, p1 + p1lib, f1 + f1lib; x9 and p1 compile with Delphi 13,
/// f1 uses a unit that is not there on purpose: a receiver of unknown type keeps its row.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Facts of small fixtures.</summary>
  [TestFixture]
  [Category('v290w33')]
  TDLTV290w33FactsTest = class
  strict private
    FEnums  : TC4Fx;
    FEffects: TC4Fx;
    FScopes : TC4Fx;
    FTwins  : TC4Fx;
  public
    /// <summary>Indexes the enumeration and the effect fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees both.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One value of a nameless enumeration: a symbol under its owner, and its read bound to it.</summary>
    /// <param name="pName">The value.</param>
    /// <param name="pQName">Its qualified name.</param>
    [Test]
    [TestCase('Type', 'flTwo,ISet.TFlags.flTwo')]
    [TestCase('Field', 'moTwo,ISet.THost.FMode.moTwo')]
    [TestCase('SetField', 'opOne,ISet.THost.FOpts.opOne')]
    [TestCase('NestedType', 'inTwo,ISet.THost.TIn.inTwo')]
    [TestCase('UnitVar', 'gmTwo,ISet.GMode.gmTwo')]
    [TestCase('UnitSet', 'goTwo,ISet.GOpts.goTwo')]
    [TestCase('Local', 'vaTwo,ISet.THost.Go.M.vaTwo')]
    [TestCase('LocalSet', 'vsOne,ISet.THost.Go.O.vsOne')]
    [TestCase('LocalType', 'loTwo,ISet.THost.Go.TLoc.loTwo')]
    [TestCase('ArrayIndex', 'arTwo,ISet.TArr.arTwo')]
    procedure V290w33NamelessEnum(const pName, pQName: string);
    /// <summary>A constant and an enum value of one name in two used units: the unit named last wins, the own unit before
    /// both. The program of the fixture prints 0 for the enum value and 42, 43, 44 for the constants.</summary>
    /// <param name="pUnit">The unit that reads the name.</param>
    /// <param name="pName">The name.</param>
    /// <param name="pQName">What the compiler takes.</param>
    [Test]
    [TestCase('EnumLast', 'KFirst,vfA,KEnum.TOwn.vfA')]
    [TestCase('EnumTypeLast', 'KFirst,plA,KEnum.TPlain.plA')]
    [TestCase('ConstLast', 'KLast,vfA,KConst.vfA')]
    [TestCase('ConstBeforeEnumType', 'KLast,plA,KConst.plA')]
    [TestCase('EnumInImplementationUses', 'KImpl,vfA,KEnum.TOwn.vfA')]
    [TestCase('ConstInImplementationUses', 'KImplC,plA,KConst.plA')]
    [TestCase('OwnUnit', 'KOwn,vfA,KOwn.vfA')]
    procedure V290w33LastUnitWins(const pUnit, pName, pQName: string);
    /// <summary>The effect summary of one routine.</summary>
    /// <param name="pRoutine">Its name.</param>
    /// <param name="pSummary">The stored summary; <c>pure</c> = proved free of effects.</param>
    [Test]
    [TestCase('ElementIsCalled', 'ReadsElement,?')]
    [TestCase('ElementAsArgument', 'ReadsElementArg,?')]
    [TestCase('ElementIsTested', 'CopiesNothing,pure')]
    [TestCase('PlainElement', 'ReadsPlain,pure')]
    [TestCase('WriteThroughPair', 'ThroughPair,p0')]
    [TestCase('WriteThroughPairBack', 'ThroughPairBack,p0')]
    [TestCase('PairOfLocals', 'OwnPair,pure')]
    [TestCase('LibraryOperator', 'AddsMoney,?')]
    procedure V290w33Effect(const pRoutine, pSummary: string);
    /// <summary>A private member of a library ancestor is passed over for a bare name; a protected one is not. A constant of
    /// the library in the unit named last keeps the name from the project's units: such a read stays open (compiled: 33, and 0 in VFirst).</summary>
    [Test]
    procedure V290w33PrivateOfTheLibrary;
    /// <summary>A result left unset after a library routine that never returns is no finding: by its directive or by a
    /// body that always raises. A virtual one may be overridden, another one returns: both are reported.</summary>
    [Test]
    procedure V290w33LibraryNeverReturns;
    /// <summary>The stored field accesses of a unit: line and accessor, receivers of unknown type included.</summary>
    [Test]
    procedure V290w33FieldAccesses;
    /// <summary>A file that is not indexed: the same text elsewhere and a moved file answer, a different file of the
    /// same name does not.</summary>
    [Test]
    procedure V290w33Namesake;
    /// <summary>A project with unit scope names: `uses Thing` is the unit the compiler takes, found through the search
    /// path and the names in the compiler's order, also when it is a unit of Vcl.</summary>
    /// <param name="pName">The name read.</param>
    /// <param name="pTargets">Every target the index gives for it, as the compiled fixture prints.</param>
    [Test]
    [TestCase('Method', 'One,Scope2.Thing.TThing.One')]
    [TestCase('Record', 'Two,Scope2.Thing.TRec.Two')]
    [TestCase('Routine', 'Free1,Scope2.Thing.Free1')]
    [TestCase('Vcl', 'Paint,Vcl.Panel9.TPanel9.Paint')]
    procedure V290w33UnitScopes(const pName, pTargets: string);
    /// <summary>The ancestors of that project's classes.</summary>
    [Test]
    procedure V290w33UnitScopeAncestors;
    /// <summary>A unit named after FMX is stored as FMX in a project that says VCL; the others get the project's.</summary>
    [Test]
    procedure V290w33FrameworkOfTheName;
    /// <summary>A DCC_Define in a property group without a config selector counts where it stands: the fixture's program
    /// prints the same six names. A group for another config or platform does not count.</summary>
    [Test]
    procedure V290w33PlainGroupDefines;
    /// <summary>TBox, TBox of one and TBox of two type parameters are three types: each body belongs to its own, also one
    /// of a nested type. The bodies stand in another order than the declarations.</summary>
    [Test]
    procedure V290w33GenericTwins;
    /// <summary>An alias of a class with the unit name written, also with the unit name chosen by a define: a class below
    /// it inherits the constructor of the target, from the project's index or from the library's. The compiled fixture
    /// prints all six texts.</summary>
    [Test]
    procedure V290w33AliasAncestor;
    /// <summary>`with pFar, GetObj do` with pFar of a type in no index: GetObj may be a member of pFar, so a name that the
    /// unit's GetObj has stays open; a name that no known target has is the enum value; a sure target owns its name.</summary>
    [Test]
    procedure V290w33UnknownTarget;
    /// <summary>A file edited after the walk read it is read once more before the resolve passes; an untouched one is not.</summary>
    [Test]
    procedure V290w33EditedDuringTheRun;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Indexer,
  DRagLint.Parser.Delphi13,
  DRagLint.Storage.SQLite;

const
  CFixtures = 'tests\callresolve\fixtures\nearscopes\';
  CDb = 'f.sqlite';
  CLibDb = 'l.sqlite';

{ The first column of every row of pSql, joined by ';'. }
function Answer(pFx: TC4Fx; const pSql: string): string;
begin
  var Res: TC4Res:= pFx.Run(['sql', '--db', pFx.P(CDb), '--json', '--limit', '0', '--query', pSql]);
  Assert.IsNotNull(Res.J, 'sql: ' + Res.Out);
  var Parts: TArray<string>:= [];
  for var V: TJSONValue in Res.J.GetValue<TJSONArray>('rows') do Parts:= Parts + [(V as TJSONArray).Items[0].Value];
  Result:= string.Join(';', Parts);
end;

{ The fixture folder pName indexed; with pLib its library first. The caller frees it. }
function Indexed(const pName: string; const pLib: string = ''): TC4Fx;
begin
  Result:= TC4Fx.Create('v290w33f');
  Result.CopyFixture(CFixtures + pName, 'src');
  if pLib = '' then
  begin
    Result.Run(['index', Result.P('src'), '--db', Result.P(CDb)]);
    Exit;
  end;
  Result.CopyFixture(CFixtures + pLib, 'lib');
  Result.Run(['index', Result.P('lib'), '--db', Result.P(CLibDb), '--deep']);
  Result.Run(['index', Result.P('src'), '--db', Result.P(CDb), '--library-db', Result.P(CLibDb)]);
end;

procedure TDLTV290w33FactsTest.SetupFixture;
begin
  FEnums:= Indexed('x9');
  FEffects:= Indexed('p1', 'p1lib');
  FTwins:= Indexed('x13', 'x13lib');
  FScopes:= TC4Fx.Create('v290w33f');
  FScopes.CopyFixture(CFixtures + 'x12', 'src');
  FScopes.Run(['index', '--project', FScopes.P('src\NProg.dproj'), '--db', FScopes.P(CDb)]);
end;

procedure TDLTV290w33FactsTest.TearDownFixture;
begin
  FTwins.Free;
  FScopes.Free;
  FEffects.Free;
  FEnums.Free;
end;

procedure TDLTV290w33FactsTest.V290w33NamelessEnum(const pName, pQName: string);
begin
  Assert.AreEqual(pQName, Answer(FEnums, 'SELECT qualified_name FROM symbols WHERE name = ''' + pName + ''''));
  Assert.AreEqual(pQName, Answer(FEnums, 'SELECT DISTINCT coalesce(s.qualified_name, ''unbound'') FROM refs r ' +
    'LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.name_text = ''' + pName + ''' AND r.kind = ''read'''), 'reads');
end;

procedure TDLTV290w33FactsTest.V290w33LastUnitWins(const pUnit, pName, pQName: string);
begin
  var Fx: TC4Fx:= Indexed('x11');
  try
    Assert.AreEqual(pQName, Answer(Fx, 'SELECT coalesce(s.qualified_name, ''unbound'') FROM refs r JOIN files f ON f.id = r.file_id ' +
      'LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = ''read'' AND r.name_text = ''' + pName + ''' AND f.path LIKE ''%\' + pUnit + '.pas'''));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV290w33FactsTest.V290w33Effect(const pRoutine, pSummary: string);
begin
  Assert.AreEqual(pSummary, Answer(FEffects, 'SELECT CASE WHEN f.effect_free = 1 THEN ''pure'' ELSE f.effect_summary END ' +
    'FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id WHERE s.name = ''' + pRoutine + ''''));
end;

procedure TDLTV290w33FactsTest.V290w33PrivateOfTheLibrary;
begin
  var Fx: TC4Fx:= Indexed('v1', 'v1lib');
  try
    Assert.AreEqual('VFree.Hide;VBase.TBase.Show',
      Answer(Fx, 'SELECT coalesce(external_target, ''unbound'') FROM refs WHERE kind = ''call'' AND name_text <> ''Ord'' ORDER BY start_line'));
    Assert.AreEqual('VTwo.TZed.Zed;unbound', Answer(Fx, 'SELECT coalesce(s.qualified_name, r.external_target, ''unbound'') FROM refs r ' +
      'LEFT JOIN symbols s ON s.id = r.symbol_id JOIN files f ON f.id = r.file_id WHERE r.kind = ''read'' AND r.name_text = ''Zed'' ORDER BY f.path'));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV290w33FactsTest.V290w33LibraryNeverReturns;
begin
  var Fx: TC4Fx:= Indexed('n1', 'n1lib');
  try
    var Res: TC4Res:= Fx.Run(['lint', Fx.P('src\NMain.pas'), '--db', Fx.P(CDb), '--library-db', Fx.P(CLibDb), '--rule', 'function-result-not-set', '--json']);
    var Found: string:= '';
    for var V: TJSONValue in TJSONObject.ParseJSONValue(Res.Out) as TJSONArray do Found:= Found + V.GetValue<string>('start_line') + ';';
    Assert.AreEqual('30;36;', Found, 'AfterVirtual and AfterNote only');
  finally
    Fx.Free;
  end;
end;

procedure TDLTV290w33FactsTest.V290w33FieldAccesses;
begin
  var Fx: TC4Fx:= Indexed('f1', 'f1lib');
  try
    Assert.AreEqual('AField.Value write;FMoney.AsString write;AField.AsString read;FMoney.Clear write;FGone.Clear write',
      Answer(Fx, 'SELECT field_text || ''.'' || accessor || '' '' || mode FROM ds_field_accesses ORDER BY line, col'));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV290w33FactsTest.V290w33Namesake;
const
  CText = 'unit UName;'#13#10'interface'#13#10'procedure Far;'#13#10'implementation'#13#10'procedure Far;'#13#10'begin'#13#10 +
    'end;'#13#10'end.'#13#10;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v290w33n');
  try
    for var Dir: string in ['a', 'copy', 'other'] do TDirectory.CreateDirectory(Fx.P(Dir));
    TFile.WriteAllText(Fx.P('a\UName.pas'), CText, TEncoding.ASCII);
    TFile.WriteAllText(Fx.P('copy\UName.pas'), CText, TEncoding.ASCII);
    TFile.WriteAllText(Fx.P('other\UName.pas'), CText.Replace('Far', 'Near'), TEncoding.ASCII);
    Fx.Run(['index', Fx.P('a'), '--db', Fx.P(CDb)]);
    var Store: ISymbolStore:= TSQLiteSymbolStore.Create(Fx.P(CDb), True);
    Assert.IsTrue(Store.FindSymbolsByFile(Fx.P('a\UName.pas')) <> nil, 'the indexed file');
    Assert.IsTrue(Store.FindSymbolsByFile(Fx.P('copy\UName.pas')) <> nil, 'the same text');
    Assert.IsTrue(Store.FindSymbolsByFile(Fx.P('other\UName.pas')) = nil, 'another file of the name');
    TFile.Delete(Fx.P('a\UName.pas'));
    Assert.IsTrue(Store.FindSymbolsByFile(Fx.P('other\UName.pas')) <> nil, 'the indexed file is gone: moved');
  finally
    Fx.Free;
  end;
end;

procedure TDLTV290w33FactsTest.V290w33UnitScopes(const pName, pTargets: string);
begin
  Assert.AreEqual(pTargets, Answer(FScopes, 'SELECT DISTINCT coalesce(s.qualified_name, ''unbound'') FROM refs r LEFT JOIN call_edges c ON c.ref_id = r.id ' +
    'LEFT JOIN symbols s ON s.id = c.target_symbol_id JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%NMain.pas'' AND r.name_text = ''' + pName + ''''));
end;

procedure TDLTV290w33FactsTest.V290w33UnitScopeAncestors;
begin
  Assert.AreEqual('TNsPanel=Vcl.Panel9.TPanel9;TNsThing=Scope2.Thing.TThing', Answer(FScopes, 'SELECT s.name || ''='' || coalesce(t.qualified_name, ''unbound'') ' +
    'FROM type_ancestors a JOIN symbols s ON s.id = a.symbol_id LEFT JOIN symbols t ON t.id = a.ancestor_symbol_id ORDER BY s.name'));
end;

procedure TDLTV290w33FactsTest.V290w33FrameworkOfTheName;
begin
  Assert.AreEqual('FMX;VCL;VCL', Answer(FScopes, 'SELECT framework FROM files WHERE path LIKE ''%Panel9.pas'' OR path LIKE ''%NMain.pas'' ORDER BY framework'));
end;

procedure TDLTV290w33FactsTest.V290w33PlainGroupDefines;
begin
  var Lines: TArray<string>:= FScopes.Text('src\NMain.pas').Split([#13#10]);
  var Names: TArray<string>:= [];
  for var Line: string in Answer(FScopes, 'SELECT DISTINCT r.start_line FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE f.path LIKE ''%NMain.pas'' AND r.name_text = ''Free1'' ORDER BY r.start_line').Split([';']) do
    Names:= Names + [Lines[Line.ToInteger - 1].Split([''''])[1]];
  Assert.AreEqual('plain;base;release;both;late;routine', string.Join(';', Names));
end;

procedure TDLTV290w33FactsTest.V290w33GenericTwins;
begin
  { the routine called in each body: One = TBox, Two = TBox<T>, Three = TBox<K, V>, Four = TOut.TIn, Five = TOut<T>.TIn }
  Assert.AreEqual('One;Two;Three;Four;Five', Answer(FTwins, 'SELECT r.name_text FROM refs r JOIN symbols s ON s.id = r.enclosing_symbol_id ' +
    'JOIN files f ON f.id = r.file_id WHERE r.kind = ''call'' AND f.path LIKE ''%GTwin.pas'' AND s.name IN (''Put'', ''Go'') ORDER BY s.start_line'));
  { and an heir without type arguments has the TBox without type parameters as its ancestor }
  Assert.AreEqual('15:9;19:6', Answer(FTwins, 'SELECT r.start_line || '':'' || s.start_line FROM refs r JOIN call_edges c ON c.ref_id = r.id ' +
    'JOIN symbols s ON s.id = c.target_symbol_id JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%GTwinSub.pas'' AND r.name_text = ''Put'' ORDER BY r.start_line'));end;

procedure TDLTV290w33FactsTest.V290w33AliasAncestor;
begin
  Assert.AreEqual('EHeapX.EBaseX.CreateFmt;EHeapX.EBaseX.CreateFmt;EHeapX.EBaseX.CreateFmt;ELibX.ELibBase.CreateFmt;ELibX.ELibBase.CreateFmt;ELibX.ELibBase.CreateFmt',
    Answer(FTwins, 'SELECT coalesce(s.qualified_name, r.external_target, ''unbound'') FROM refs r LEFT JOIN call_edges c ON c.ref_id = r.id ' +
    'LEFT JOIN symbols s ON s.id = c.target_symbol_id WHERE r.kind = ''call'' AND r.name_text = ''CreateFmt'' ORDER BY r.start_line'));
  Assert.AreEqual('EDupA.EDup.CreateDup', Answer(FTwins,
    'SELECT coalesce(external_target, ''unbound'') FROM refs WHERE kind = ''call'' AND name_text = ''CreateDup'''), 'the scope of the alias decides');
end;

procedure TDLTV290w33FactsTest.V290w33UnknownTarget;
begin
  Assert.AreEqual('unbound;unbound;WUnknown.TCmd.cmdOnly;WUnknown.TObj.cmdBoth;WUnknown.TCmd.cmdBoth', Answer(FTwins,
    'SELECT coalesce(s.qualified_name, ''unbound'') FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.name_text IN (''cmdBoth'', ''cmdOnly'') ORDER BY r.start_line'));
end;

procedure TDLTV290w33FactsTest.V290w33EditedDuringTheRun;
const
  CText = 'unit UEdit;'#13#10'interface'#13#10'procedure Before;'#13#10'implementation'#13#10'procedure Before;'#13#10'begin'#13#10 +
    'end;'#13#10'end.'#13#10;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v290w33e');
  try
    TDirectory.CreateDirectory(Fx.P('a'));
    TFile.WriteAllText(Fx.P('a\UEdit.pas'), CText, TEncoding.ASCII);
    TFile.WriteAllText(Fx.P('a\UQuiet.pas'), CText.Replace('UEdit', 'UQuiet'), TEncoding.ASCII);
    var Store: ISymbolStore:= TSQLiteSymbolStore.Create(Fx.P(CDb));
    Store.Migrate;
    var Idx: IIndexer:= TIndexer.Create(Store, [TDelphi13Parser.Create]);
    Idx.IndexFolder(Fx.P('a'), True);
    Assert.AreEqual<Integer>(0, Length(Idx.RereadEditedFiles), 'nothing was edited');
    TFile.WriteAllText(Fx.P('a\UEdit.pas'), CText.Replace('Before', 'Afterwards'), TEncoding.ASCII);
    var Again: TArray<string>:= Idx.RereadEditedFiles;
    Assert.AreEqual('UEdit.pas', string.Join(';', Again).Replace(Fx.P('a') + '\', ''));
    Assert.AreEqual<Integer>(1, Length(Store.FindSymbolsByExactName('Afterwards')), 'the new text is in the index');
    Assert.AreEqual<Integer>(1, Length(Store.FindSymbolsByExactName('Before')), 'the old name stands in the other unit only');
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290w33FactsTest);

end.