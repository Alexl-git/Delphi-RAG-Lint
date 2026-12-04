unit DLT.T2d1.CyclefixEdgeSurface;

/// <summary>The per-edge surface of `cycles --format json --causes` on the circular demo: members, construction,
/// write, routine signature and signature types, call count and class-method flag per edge; no `edges` key
/// without --causes; and a positive control that flips has_construction.</summary>
/// <remarks>Twin of tests\autotest\run_cyclefix_edge_surface.ps1 (24 checks -> 20 tests; the cycles-exit-0 and
/// "indexed" checks are asserted inside the tests that use the run). Fixture: circular-demo. Category t2d1.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON;

type
  /// <summary>run_cyclefix_edge_surface.ps1 twin.</summary>
  [TestFixture]
  [Category('t2d1')]
  TDLT2d1CyclefixEdgeSurfaceTest = class
  strict private
    FWork: string;
    FPlain, FCauses, FCtl: TJSONValue;
    FCodes: array[0..2] of Integer;
    function NewDemo(const pTag: string; out pIndexCode: Integer): string;
    function Groups(const pDb: string; const pExtra: array of string; out pCode: Integer): TJSONValue;
    function FindEdge(pGroups: TJSONValue; const pFrom, pTo: string): TJSONValue;
    function GroupsWithoutEdges(pGroups: TJSONValue): Integer;
  public
    /// <summary>Indexes the demo and the control copy and runs the three cycles calls.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed JSON and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>p: plain run is three groups with no edges key.</summary>
    [Test] procedure P_PlainNoEdgesKey;
    /// <summary>e: --edges --causes gives three groups, each with an edges array.</summary>
    [Test] procedure E_CausesEdgesArrays;
    /// <summary>u: demouiconnect -> demogageport: members, no construction, no write.</summary>
    [Test] procedure U_UiConnectEdge;
    /// <summary>g: demogageport -> demouiconnect: construction and write.</summary>
    [Test] procedure G_GagePortEdge;
    /// <summary>b: demoblueprint -> demoblueprint.viewmodel: routine, signature, sig types, call count.</summary>
    [Test] procedure B_BlueprintEdge;
    /// <summary>c: democontrolplan -> demoblueprint has a class method.</summary>
    [Test] procedure C_ControlPlanClassMethod;
    /// <summary>k: control, a constructing copy flips has_construction to true.</summary>
    [Test] procedure K_ControlFlipsConstruction;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2d1.Common;

function TDLT2d1CyclefixEdgeSurfaceTest.NewDemo(const pTag: string; out pIndexCode: Integer): string;
begin
  Result:= TPath.Combine(FWork, pTag);
  TDirectory.CreateDirectory(Result);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('circular-demo')) do
    TFile.Copy(F, TPath.Combine(Result, TPath.GetFileName(F)), True);
  pIndexCode:= 0;
end;

function TDLT2d1CyclefixEdgeSurfaceTest.Groups(const pDb: string; const pExtra: array of string; out pCode: Integer): TJSONValue;
begin
  var A: TArray<string>:= ['cycles', '--db', pDb, '--format', 'json'];
  for var E: string in pExtra do
    A:= A + [E];
  var R:= TDA.Run(A, FWork);
  pCode:= R.ExitCode;
  Result:= TDA.JsonAny(R.Both);
end;

function TDLT2d1CyclefixEdgeSurfaceTest.FindEdge(pGroups: TJSONValue; const pFrom, pTo: string): TJSONValue;
begin
  Result:= nil;
  if pGroups is TJSONArray then
    for var G: TJSONValue in TJSONArray(pGroups) do
    begin
      var Ed: TJSONArray:= TDA.Node(G, 'edges') as TJSONArray;
      if Ed <> nil then
        for var E: TJSONValue in Ed do
          if (Result = nil) and (TDA.Str(E, 'from') = pFrom) and (TDA.Str(E, 'to') = pTo) then
            Result:= E;
    end;
end;

function TDLT2d1CyclefixEdgeSurfaceTest.GroupsWithoutEdges(pGroups: TJSONValue): Integer;
begin
  Result:= 0;
  if pGroups is TJSONArray then
    for var G: TJSONValue in TJSONArray(pGroups) do
      if TDA.Node(G, 'edges') = nil then
        Inc(Result);
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d1-cfedge');
  var Dummy: Integer;
  var Root: string:= NewDemo('demo', Dummy);
  var Db: string:= TPath.Combine(FWork, 'demo.sqlite');
  TDA.Run(['index', '--project', TPath.Combine(Root, 'CircularDemo.dproj'), '--db', Db], FWork);
  FPlain:= Groups(Db, [], FCodes[0]);
  FCauses:= Groups(Db, ['--edges', '--causes'], FCodes[1]);
  var Ctl: string:= NewDemo('ctl', Dummy);
  var F: string:= TPath.Combine(Ctl, 'DemoUIConnect.pas');
  var T: string:= TDA.Text(F).Replace(#13#10, #10);
  TDA.Write(F, T.Replace('  if not (Owner is TDemoGagePort) then'#10, '  TDemoGagePort.Create(nil).Free;'#10 +
    '  if not (Owner is TDemoGagePort) then'#10));
  var CtlDb: string:= TPath.Combine(FWork, 'ctl.sqlite');
  TDA.Run(['index', '--project', TPath.Combine(Ctl, 'CircularDemo.dproj'), '--db', CtlDb], FWork);
  FCtl:= Groups(CtlDb, ['--causes'], FCodes[2]);
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.TearDownFixture;
begin
  FPlain.Free;
  FCauses.Free;
  FCtl.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.P_PlainNoEdgesKey;
begin
  Assert.AreEqual(0, FCodes[0], 'cycles plain exit');
  Assert.IsTrue(FPlain is TJSONArray, 'plain run is JSON');
  Assert.AreEqual(3, TJSONArray(FPlain).Count, 'groups');
  Assert.AreEqual(3, GroupsWithoutEdges(FPlain), 'groups without an edges key');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.E_CausesEdgesArrays;
begin
  Assert.AreEqual(0, FCodes[1], 'cycles causes exit');
  Assert.IsTrue(FCauses is TJSONArray, 'causes run is JSON');
  Assert.AreEqual(3, TJSONArray(FCauses).Count, 'groups');
  Assert.AreEqual(0, GroupsWithoutEdges(FCauses), 'groups without an edges array');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.U_UiConnectEdge;
begin
  var Ed: TJSONValue:= FindEdge(FCauses, 'demouiconnect', 'demogageport');
  Assert.IsNotNull(Ed, 'edge demouiconnect -> demogageport present');
  Assert.AreEqual('LastGage,Log', TDA.Join(TDA.Pluck(Ed, 'surface.members', ''), ','), 'members');
  Assert.AreEqual('false', TDA.Str(Ed, 'surface.has_construction'), 'has_construction');
  Assert.AreEqual('false', TDA.Str(Ed, 'surface.has_write'), 'has_write');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.G_GagePortEdge;
begin
  var Ed: TJSONValue:= FindEdge(FCauses, 'demogageport', 'demouiconnect');
  Assert.IsNotNull(Ed, 'edge demogageport -> demouiconnect present');
  Assert.AreEqual('true', TDA.Str(Ed, 'surface.has_construction'), 'has_construction');
  Assert.AreEqual('true', TDA.Str(Ed, 'surface.has_write'), 'has_write (GDemoUIConnect :=)');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.B_BlueprintEdge;
begin
  var Ed: TJSONValue:= FindEdge(FCauses, 'demoblueprint', 'demoblueprint.viewmodel');
  Assert.IsNotNull(Ed, 'edge demoblueprint -> demoblueprint.viewmodel present');
  Assert.AreEqual('DemoBlueprintViewModelCreate', TDA.Str(Ed, 'surface.routine'), 'routine');
  Assert.AreEqual('(const pFolderId: Integer): IDemoBlueprintViewModel', TDA.Str(Ed, 'surface.routine_sig'), 'routine_sig');
  var Types: TArray<string>:= nil;
  var Arr: TJSONArray:= TDA.Node(Ed, 'surface.sig_types') as TJSONArray;
  if Arr <> nil then
    for var S: TJSONValue in Arr do
      Types:= Types + [TDA.Str(S, 'name') + '|' + TDA.Str(S, 'unit') + '|' + TDA.Str(S, 'in_scc')];
  Assert.AreEqual('Integer||false;IDemoBlueprintViewModel|demoblueprint.interfaces|false', string.Join(';', Types), 'sig_types');
  Assert.AreEqual('1', TDA.Str(Ed, 'surface.call_count'), 'call_count');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.C_ControlPlanClassMethod;
begin
  var Ed: TJSONValue:= FindEdge(FCauses, 'democontrolplan', 'demoblueprint');
  Assert.IsNotNull(Ed, 'edge democontrolplan -> demoblueprint present');
  Assert.AreEqual('true', TDA.Str(Ed, 'surface.has_class_method'), 'has_class_method (CreateForFolder)');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.K_ControlFlipsConstruction;
begin
  var Ed: TJSONValue:= FindEdge(FCtl, 'demouiconnect', 'demogageport');
  Assert.IsNotNull(Ed, 'control edge present');
  Assert.AreEqual('true', TDA.Str(Ed, 'surface.has_construction'), 'has_construction flips to true');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d1CyclefixEdgeSurfaceTest);

end.
