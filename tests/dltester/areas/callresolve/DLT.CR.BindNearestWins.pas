unit DLT.CR.BindNearestWins;

/// <summary>On an inheritance chain the NEAREST declaration of a method decides the call edge
/// (certain, with refs.symbol_id earned); a real same-level tie and sibling interfaces stay ambiguous.</summary>
/// <remarks>Twin of tests\callresolve\run_bind_nearest_wins.ps1 (30 checks -> 30 tests, same
/// expectations; the sources are in tests\callresolve\fixtures\bindnearest). One edge check and one
/// refs.symbol_id check per site, as in the runner. Category callresolve.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>run_bind_nearest_wins.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrBindNearestWinsTest = class
  strict private
    FWork: string;
    FEdges: TDictionary<string, TArray<string>>;
    procedure CheckEdge(const pSite, pConf, pTarget: string);
    procedure CheckBound(const pSite, pExpected: string);
  public
    /// <summary>Stages and indexes the fixture, then loads every call edge by enclosing routine.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and the edge map.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>shape: the edge map is populated.</summary>
    [Test] procedure EdgeMapPopulated;
    /// <summary>OVERRIDE: own override beats the ancestor (edge).</summary>
    [Test] procedure OverrideOwnEdge;
    /// <summary>OVERRIDE: own override beats the ancestor (refs.symbol_id earned).</summary>
    [Test] procedure OverrideOwnBound;
    /// <summary>OVERRIDE: inherited nearest override wins (edge).</summary>
    [Test] procedure OverrideInheritedEdge;
    /// <summary>OVERRIDE: inherited nearest override wins (refs.symbol_id earned).</summary>
    [Test] procedure OverrideInheritedBound;
    /// <summary>REINTRODUCE: hides the ancestor (edge).</summary>
    [Test] procedure ReintroduceEdge;
    /// <summary>REINTRODUCE: hides the ancestor (refs.symbol_id earned).</summary>
    [Test] procedure ReintroduceBound;
    /// <summary>OVERLOAD-OVERRIDE: the overridden twin is gone (edge).</summary>
    [Test] procedure OverloadOverrideEdge;
    /// <summary>OVERLOAD-OVERRIDE: the overridden twin is gone (refs.symbol_id earned).</summary>
    [Test] procedure OverloadOverrideBound;
    /// <summary>INTERFACE-CHAIN: redeclared on the descendant (edge).</summary>
    [Test] procedure InterfaceChainEdge;
    /// <summary>INTERFACE-CHAIN: redeclared on the descendant (refs.symbol_id earned).</summary>
    [Test] procedure InterfaceChainBound;
    /// <summary>PARENLESS: a dotted function read (edge).</summary>
    [Test] procedure ParenlessDottedEdge;
    /// <summary>PARENLESS: a dotted function read (refs.symbol_id earned).</summary>
    [Test] procedure ParenlessDottedBound;
    /// <summary>PARENLESS: a bare call inside the class (edge).</summary>
    [Test] procedure ParenlessBareEdge;
    /// <summary>PARENLESS: a bare call inside the class (refs.symbol_id earned).</summary>
    [Test] procedure ParenlessBareBound;
    /// <summary>OVERRIDE-NO-OVERLOAD: the sibling stays reachable (edge).</summary>
    [Test] procedure NoOverloadSiblingEdge;
    /// <summary>OVERRIDE-NO-OVERLOAD: the sibling stays reachable (refs.symbol_id earned).</summary>
    [Test] procedure NoOverloadSiblingBound;
    /// <summary>OVERRIDE-NO-OVERLOAD: the int call takes the override (edge).</summary>
    [Test] procedure NoOverloadIntEdge;
    /// <summary>OVERRIDE-NO-OVERLOAD: the int call takes the override (refs.symbol_id earned).</summary>
    [Test] procedure NoOverloadIntBound;
    /// <summary>CONTROL: a base receiver binds the base (edge).</summary>
    [Test] procedure ControlBaseEdge;
    /// <summary>CONTROL: a base receiver binds the base (refs.symbol_id earned).</summary>
    [Test] procedure ControlBaseBound;
    /// <summary>CONTROL: the sibling overload stays reachable (edge).</summary>
    [Test] procedure ControlSiblingOverloadEdge;
    /// <summary>CONTROL: the sibling overload stays reachable (refs.symbol_id earned).</summary>
    [Test] procedure ControlSiblingOverloadBound;
    /// <summary>CONTROL: nearest does not fit, arity decides (edge).</summary>
    [Test] procedure ControlArityEdge;
    /// <summary>CONTROL: nearest does not fit, arity decides (refs.symbol_id earned).</summary>
    [Test] procedure ControlArityBound;
    /// <summary>CONTROL: a same-level overload tie with an argument of unknown type stays ambiguous (edge).</summary>
    [Test] procedure ControlTieEdge;
    /// <summary>CONTROL: a same-level overload tie with an argument of unknown type stays ambiguous (no refs.symbol_id).</summary>
    [Test] procedure ControlTieNoBound;
    /// <summary>CONTROL: sibling interfaces stay ambiguous.</summary>
    [Test] procedure ControlSiblingInterfacesAmbiguous;
    /// <summary>RENAMED-PARAM: the override renaming a parameter wins (edge).</summary>
    [Test] procedure RenamedParamEdge;
    /// <summary>RENAMED-PARAM: the override renaming a parameter wins (refs.symbol_id earned).</summary>
    [Test] procedure RenamedParamBound;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.CR.G1,
  DLT.Json,
  DLT.WorkDir;

procedure TDLCrBindNearestWinsTest.SetupFixture;
begin
  var Src: string;
  FWork:= TG1.StageFolder('bindnearest', 'bindnearest', Src);
  var Db: string:= TPath.Combine(FWork, 'n.sqlite');
  TCR.Index(Src, Db, FWork);
  var Res: TDLSqlResult:= TCR.Sql(Db, FWork,
    'SELECT enc.name AS site, ce.confidence AS conf, t.qualified_name AS target, b.qualified_name AS bound ' +
    'FROM call_edges ce JOIN refs r ON r.id = ce.ref_id JOIN symbols enc ON enc.id = r.enclosing_symbol_id ' +
    'JOIN symbols t ON t.id = ce.target_symbol_id LEFT JOIN symbols b ON b.id = r.symbol_id');
  FEdges:= TDictionary<string, TArray<string>>.Create;
  for var I: Integer:= 0 to Res.RowCount - 1 do
    FEdges.AddOrSetValue(LowerCase(Res.Cell(I, 'site')), [Res.Cell(I, 'conf'), Res.Cell(I, 'target'), Res.Cell(I, 'bound')]);
end;

procedure TDLCrBindNearestWinsTest.TearDownFixture;
begin
  FEdges.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrBindNearestWinsTest.CheckEdge(const pSite, pConf, pTarget: string);
begin
  var E: TArray<string>;
  Assert.IsTrue(FEdges.TryGetValue(LowerCase(pSite), E), 'no edge from ' + pSite);
  Assert.AreEqual(pConf + ' ' + pTarget, E[0] + ' ' + E[1], 'got ' + E[0] + ' ' + E[1]);
end;

procedure TDLCrBindNearestWinsTest.CheckBound(const pSite, pExpected: string);
begin
  var E: TArray<string>;
  Assert.IsTrue(FEdges.TryGetValue(LowerCase(pSite), E), 'no edge from ' + pSite);
  Assert.AreEqual(pExpected, E[2], 'bound symbol of ' + pSite);
end;

procedure TDLCrBindNearestWinsTest.EdgeMapPopulated;
begin
  Assert.IsTrue(FEdges.Count >= 10, 'rows=' + FEdges.Count.ToString);  // dl:ok magic-literal@2c7f -- REVIEWED 2026-12-03 DTEST1a-3: expected count/index/limit of the old runner check, a test fixture value
end;

procedure TDLCrBindNearestWinsTest.OverrideOwnEdge;
begin
  CheckEdge('OvrMid', 'certain', 'uChain.TMid.M');
end;

procedure TDLCrBindNearestWinsTest.OverrideOwnBound;
begin
  CheckBound('OvrMid', 'uChain.TMid.M');
end;

procedure TDLCrBindNearestWinsTest.OverrideInheritedEdge;
begin
  CheckEdge('OvrLeaf', 'certain', 'uChain.TMid.M');
end;

procedure TDLCrBindNearestWinsTest.OverrideInheritedBound;
begin
  CheckBound('OvrLeaf', 'uChain.TMid.M');
end;

procedure TDLCrBindNearestWinsTest.ReintroduceEdge;
begin
  CheckEdge('ReInt', 'certain', 'uChain.TMid.R');
end;

procedure TDLCrBindNearestWinsTest.ReintroduceBound;
begin
  CheckBound('ReInt', 'uChain.TMid.R');
end;

procedure TDLCrBindNearestWinsTest.OverloadOverrideEdge;
begin
  CheckEdge('OvInt', 'certain', 'uChain.TMid.Ov');
end;

procedure TDLCrBindNearestWinsTest.OverloadOverrideBound;
begin
  CheckBound('OvInt', 'uChain.TMid.Ov');
end;

procedure TDLCrBindNearestWinsTest.InterfaceChainEdge;
begin
  CheckEdge('IfaceChain', 'certain', 'uChain.IDerI.Q');
end;

procedure TDLCrBindNearestWinsTest.InterfaceChainBound;
begin
  CheckBound('IfaceChain', 'uChain.IDerI.Q');
end;

procedure TDLCrBindNearestWinsTest.ParenlessDottedEdge;
begin
  CheckEdge('Parenless', 'certain', 'uChain.TMid.FnP');
end;

procedure TDLCrBindNearestWinsTest.ParenlessDottedBound;
begin
  CheckBound('Parenless', 'uChain.TMid.FnP');
end;

procedure TDLCrBindNearestWinsTest.ParenlessBareEdge;
begin
  CheckEdge('BareCaller', 'certain', 'uChain.TMid.M');
end;

procedure TDLCrBindNearestWinsTest.ParenlessBareBound;
begin
  CheckBound('BareCaller', 'uChain.TMid.M');
end;

procedure TDLCrBindNearestWinsTest.NoOverloadSiblingEdge;
begin
  CheckEdge('SibStr', 'certain', 'uChain.TBase.Sib');
end;

procedure TDLCrBindNearestWinsTest.NoOverloadSiblingBound;
begin
  CheckBound('SibStr', 'uChain.TBase.Sib');
end;

procedure TDLCrBindNearestWinsTest.NoOverloadIntEdge;
begin
  CheckEdge('SibInt', 'certain', 'uChain.TMid.Sib');
end;

procedure TDLCrBindNearestWinsTest.NoOverloadIntBound;
begin
  CheckBound('SibInt', 'uChain.TMid.Sib');
end;

procedure TDLCrBindNearestWinsTest.ControlBaseEdge;
begin
  CheckEdge('CtlBase', 'certain', 'uChain.TBase.M');
end;

procedure TDLCrBindNearestWinsTest.ControlBaseBound;
begin
  CheckBound('CtlBase', 'uChain.TBase.M');
end;

procedure TDLCrBindNearestWinsTest.ControlSiblingOverloadEdge;
begin
  CheckEdge('OvStr', 'certain', 'uChain.TBase.Ov');
end;

procedure TDLCrBindNearestWinsTest.ControlSiblingOverloadBound;
begin
  CheckBound('OvStr', 'uChain.TBase.Ov');
end;

procedure TDLCrBindNearestWinsTest.ControlArityEdge;
begin
  CheckEdge('HidTwo', 'certain', 'uChain.TBase.Hid');
end;

procedure TDLCrBindNearestWinsTest.ControlArityBound;
begin
  CheckBound('HidTwo', 'uChain.TBase.Hid');
end;

procedure TDLCrBindNearestWinsTest.ControlTieEdge;
begin
  CheckEdge('TieCall', 'ambiguous', 'uChain.TTie.Tie');
end;

procedure TDLCrBindNearestWinsTest.ControlTieNoBound;
begin
  CheckBound('TieCall', '');
end;

procedure TDLCrBindNearestWinsTest.ControlSiblingInterfacesAmbiguous;
begin
  var E: TArray<string>;
  Assert.IsTrue(FEdges.TryGetValue('ifacesiblings', E), 'no edge from IfaceSiblings');
  Assert.AreEqual('ambiguous', E[0], 'got ' + E[0] + ' ' + E[1]);
end;

procedure TDLCrBindNearestWinsTest.RenamedParamEdge;
begin
  CheckEdge('RenInt', 'certain', 'uChain.TMid.Ren');
end;

procedure TDLCrBindNearestWinsTest.RenamedParamBound;
begin
  CheckBound('RenInt', 'uChain.TMid.Ren');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrBindNearestWinsTest);

end.
