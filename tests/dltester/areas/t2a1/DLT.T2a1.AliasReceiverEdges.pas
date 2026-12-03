unit DLT.T2a1.AliasReceiverEdges;

/// <summary>An alias-typed receiver (`TAliased = TBase`) resolves to the base method, never to a same-named impostor;
/// the alias owns exactly one type_ancestors row; find-callers still lists the alias-typed site.</summary>
/// <remarks>Twin of tests\autotest\run_alias_receiver_edges.ps1 (11 checks -> 11 tests, same expectations). The old
/// runner read the DB through sqlite3.dll; the twin uses the `sql` verb. Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_alias_receiver_edges.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a1')]
  TDLT2a1AliasReceiverEdgesTest = class
  strict private
    FWork: string;
    FDb: string;
    FFindCallers: string;
    function EdgeConfs(const pCaller, pTarget: string): TArray<string>;
    function Scalar(const pQuery, pColumn: string): string;
  public
    /// <summary>Writes the four units, indexes them and runs find-callers.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>HAZARD alias-typed receiver resolves to the base method.</summary>
    [Test] procedure AliasResolvesToBase;
    /// <summary>HAZARD with confidence certain.</summary>
    [Test] procedure AliasConfidenceCertain;
    /// <summary>CONTROL inheritance-typed receiver resolves.</summary>
    [Test] procedure InheritanceResolves;
    /// <summary>CONTROL with confidence certain.</summary>
    [Test] procedure InheritanceConfidenceCertain;
    /// <summary>CONTROL a direct call on an unrelated class resolves.</summary>
    [Test] procedure DirectCallOnImpostorResolves;
    /// <summary>IMPOSTOR GUARD the alias-typed call does not bind the impostor Ping.</summary>
    [Test] procedure AliasDoesNotBindImpostor;
    /// <summary>HAZARD the alias has exactly one ancestor row.</summary>
    [Test] procedure AliasHasOneAncestorRow;
    /// <summary>HAZARD at ordinal 0.</summary>
    [Test] procedure AliasAncestorOrdinalZero;
    /// <summary>HAZARD naming the alias target.</summary>
    [Test] procedure AliasAncestorNamesTarget;
    /// <summary>CONTROL a real descendant still has its row.</summary>
    [Test] procedure RealDescendantStillHasRow;
    /// <summary>find-callers Ping lists the alias-typed site.</summary>
    [Test] procedure FindCallersListsAliasSite;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a1,
  DLT.FX;

function TDLT2a1AliasReceiverEdgesTest.EdgeConfs(const pCaller, pTarget: string): TArray<string>;
begin
  var Q: string:= 'SELECT e.confidence AS conf FROM call_edges e JOIN refs r ON r.id = e.ref_id ' +
    'JOIN symbols en ON en.id = r.enclosing_symbol_id JOIN symbols t ON t.id = e.target_symbol_id ' +
    'WHERE en.name LIKE ''' + pCaller + ''' COLLATE NOCASE AND LOWER(t.qualified_name) = ''' + pTarget + '''';
  var R:= TFX.Sql(FDb, FWork, Q);
  Result:= nil;
  for var I: Integer:= 0 to R.RowCount - 1 do
    Result:= Result + [R.Cell(I, 'conf')];
end;

function TDLT2a1AliasReceiverEdgesTest.Scalar(const pQuery, pColumn: string): string;
begin
  var R:= TFX.Sql(FDb, FWork, pQuery);
  Result:= (if R.RowCount > 0 then R.Cell(0, pColumn) else '<norow>');
end;

procedure TDLT2a1AliasReceiverEdgesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a1aliasedges');
  TT2a1.Put(TPath.Combine(FWork, 'uBase.pas'), '''
unit uBase;
interface
type
  TBase = class
    procedure Ping;
  end;
  TDer = class(TBase)
  end;
implementation
procedure TBase.Ping;
begin
end;
end.
''');
  TT2a1.Put(TPath.Combine(FWork, 'uImpostor.pas'), '''
unit uImpostor;
interface
type
  TOther = class
    procedure Ping;
  end;
implementation
procedure TOther.Ping;
begin
end;
end.
''');
  TT2a1.Put(TPath.Combine(FWork, 'uAlias.pas'), '''
unit uAlias;
interface
uses
  uBase;
type
  TAliased = TBase;
implementation
end.
''');
  TT2a1.Put(TPath.Combine(FWork, 'uCaller.pas'), '''
unit uCaller;
interface
procedure CallViaAlias;
procedure CallViaInheritance;
procedure CallViaImpostor;
implementation
uses
  uBase, uAlias, uImpostor;
procedure CallViaAlias;
var
  X: TAliased;
begin
  X.Ping;
end;
procedure CallViaInheritance;
var
  D: TDer;
begin
  D.Ping;
end;
procedure CallViaImpostor;
var
  O: TOther;
begin
  O.Ping;
end;
end.
''');
  FDb:= TPath.Combine(FWork, 'alias.sqlite');
  TDLEngine.Run(['index', FWork, '--db', FDb, '--quiet'], FWork);
  FFindCallers:= TDLEngine.Run(['query', 'find-callers', '--name', 'Ping', '--db', FDb], FWork).StdOut;
end;

procedure TDLT2a1AliasReceiverEdgesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1AliasReceiverEdgesTest.AliasResolvesToBase;
begin
  var E: TArray<string>:= EdgeConfs('CallViaAlias', 'ubase.tbase.ping');
  Assert.IsTrue(Length(E) >= 1, 'HAZARD: alias-typed receiver resolves to the base method; edges=' + IntToStr(Length(E)));
end;

procedure TDLT2a1AliasReceiverEdgesTest.AliasConfidenceCertain;
begin
  var E: TArray<string>:= EdgeConfs('CallViaAlias', 'ubase.tbase.ping');
  Assert.IsTrue((Length(E) > 0) and (E[0] = 'certain'), 'HAZARD: and it resolves with confidence certain; confidence=' + TFX.Show(E));
end;

procedure TDLT2a1AliasReceiverEdgesTest.InheritanceResolves;
begin
  var E: TArray<string>:= EdgeConfs('CallViaInheritance', 'ubase.tbase.ping');
  Assert.IsTrue(Length(E) >= 1, 'CONTROL: inheritance-typed receiver resolves; edges=' + IntToStr(Length(E)));
end;

procedure TDLT2a1AliasReceiverEdgesTest.InheritanceConfidenceCertain;
begin
  var E: TArray<string>:= EdgeConfs('CallViaInheritance', 'ubase.tbase.ping');
  Assert.IsTrue((Length(E) > 0) and (E[0] = 'certain'), 'CONTROL: and with confidence certain; confidence=' + TFX.Show(E));
end;

procedure TDLT2a1AliasReceiverEdgesTest.DirectCallOnImpostorResolves;
begin
  var E: TArray<string>:= EdgeConfs('CallViaImpostor', 'uimpostor.tother.ping');
  Assert.IsTrue(Length(E) >= 1, 'CONTROL: a direct call on an unrelated class resolves; edges=' + IntToStr(Length(E)));
end;

procedure TDLT2a1AliasReceiverEdgesTest.AliasDoesNotBindImpostor;
begin
  var E: TArray<string>:= EdgeConfs('CallViaAlias', 'uimpostor.tother.ping');
  Assert.AreEqual<Integer>(0, Length(E), 'the alias-typed call does NOT bind the impostor Ping');
end;

procedure TDLT2a1AliasReceiverEdgesTest.AliasHasOneAncestorRow;
begin
  var R:= TFX.Sql(FDb, FWork, 'SELECT a.ordinal AS ord, LOWER(a.ancestor_name) AS nm FROM type_ancestors a JOIN symbols s ON s.id = a.symbol_id WHERE LOWER(s.qualified_name) = ''ualias.taliased''');
  Assert.AreEqual(1, R.RowCount, 'HAZARD: the alias has exactly ONE ancestor row');
end;

procedure TDLT2a1AliasReceiverEdgesTest.AliasAncestorOrdinalZero;
begin
  Assert.AreEqual('0', Scalar('SELECT a.ordinal AS v FROM type_ancestors a JOIN symbols s ON s.id = a.symbol_id WHERE LOWER(s.qualified_name) = ''ualias.taliased''', 'v'), 'HAZARD: at ordinal 0');
end;

procedure TDLT2a1AliasReceiverEdgesTest.AliasAncestorNamesTarget;
begin
  Assert.AreEqual('tbase', Scalar('SELECT LOWER(a.ancestor_name) AS v FROM type_ancestors a JOIN symbols s ON s.id = a.symbol_id WHERE LOWER(s.qualified_name) = ''ualias.taliased''', 'v'), 'HAZARD: naming the alias target');
end;

procedure TDLT2a1AliasReceiverEdgesTest.RealDescendantStillHasRow;
begin
  var N: Integer:= StrToIntDef(Scalar('SELECT COUNT(*) AS n FROM type_ancestors a JOIN symbols s ON s.id = a.symbol_id WHERE LOWER(s.qualified_name) = ''ubase.tder''', 'n'), -1);
  Assert.IsTrue(N >= 1, 'CONTROL: a real descendant still has its row (alias rows must be purely ADDITIVE); rows=' + IntToStr(N));
end;

procedure TDLT2a1AliasReceiverEdgesTest.FindCallersListsAliasSite;
begin
  Assert.IsTrue(FFindCallers.Contains('uCaller.pas'), 'find-callers Ping lists the alias-typed site; out=' + FFindCallers);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1AliasReceiverEdgesTest);

end.
