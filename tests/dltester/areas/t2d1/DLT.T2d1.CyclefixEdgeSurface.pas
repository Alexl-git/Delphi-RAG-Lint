unit DLT.T2d1.CyclefixEdgeSurface;

/// <summary>The per-edge surface of `cycles --format json --causes` on the circular demo: members, construction,
/// write, routine signature and signature types, call count and class-method flag per edge; no `edges` key
/// without --causes; and a positive control that flips has_construction.</summary>
/// <remarks>Twin of tests\autotest\run_cyclefix_edge_surface.ps1 (25 checks -> 25 tests, one test per runner
/// check, same expectations; the runs happen once in SetupFixture). Fixture: circular-demo. Category t2d1.</remarks>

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
    FIdx: array[0..1] of Integer;
    FMutated: Boolean;
    function NewDemo(const pTag: string): string;
    function EdgeValue(const pFrom, pTo, pPath: string): string;
    function Groups(const pDb: string; const pExtra: array of string; out pCode: Integer): TJSONValue;
    function FindEdge(pGroups: TJSONValue; const pFrom, pTo: string): TJSONValue;
    function GroupsWithoutEdges(pGroups: TJSONValue): Integer;
  public
    /// <summary>Indexes the demo and the control copy and runs the three cycles calls.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed JSON and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>demo indexed exit=0.</summary>
    [Test] procedure Demo_Indexed;
    /// <summary>cycles plain exit 0.</summary>
    [Test] procedure P_PlainExit;
    /// <summary>p0: three groups.</summary>
    [Test] procedure P0_ThreeGroups;
    /// <summary>p1: no group has an edges key.</summary>
    [Test] procedure P1_NoEdgesKey;
    /// <summary>cycles causes exit 0.</summary>
    [Test] procedure E_CausesExit;
    /// <summary>e0: three groups.</summary>
    [Test] procedure E0_ThreeGroups;
    /// <summary>e1: every group has an edges array.</summary>
    [Test] procedure E1_EveryGroupHasEdges;
    /// <summary>u0: edge demouiconnect -> demogageport present.</summary>
    [Test] procedure U0_EdgePresent;
    /// <summary>u1: members = LastGage, Log.</summary>
    [Test] procedure U1_Members;
    /// <summary>u2: has_construction = false.</summary>
    [Test] procedure U2_NoConstruction;
    /// <summary>u3: has_write = false.</summary>
    [Test] procedure U3_NoWrite;
    /// <summary>g0: edge demogageport -> demouiconnect present.</summary>
    [Test] procedure G0_EdgePresent;
    /// <summary>g1: has_construction = true.</summary>
    [Test] procedure G1_Construction;
    /// <summary>g2: has_write = true (GDemoUIConnect :=).</summary>
    [Test] procedure G2_Write;
    /// <summary>b0: edge demoblueprint -> demoblueprint.viewmodel present.</summary>
    [Test] procedure B0_EdgePresent;
    /// <summary>b1: routine = DemoBlueprintViewModelCreate.</summary>
    [Test] procedure B1_Routine;
    /// <summary>b2: routine_sig verbatim.</summary>
    [Test] procedure B2_RoutineSig;
    /// <summary>b3: sig_types.</summary>
    [Test] procedure B3_SigTypes;
    /// <summary>b4: call_count = 1.</summary>
    [Test] procedure B4_CallCount;
    /// <summary>c0: edge democontrolplan -> demoblueprint present.</summary>
    [Test] procedure C0_EdgePresent;
    /// <summary>c1: has_class_method = true (CreateForFolder).</summary>
    [Test] procedure C1_ClassMethod;
    /// <summary>k0: control mutation applied.</summary>
    [Test] procedure K0_MutationApplied;
    /// <summary>ctl indexed exit=0.</summary>
    [Test] procedure Ctl_Indexed;
    /// <summary>cycles ctl exit 0.</summary>
    [Test] procedure Ctl_CyclesExit;
    /// <summary>k1: control, has_construction flips to true.</summary>
    [Test] procedure K1_ControlFlips;  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2d1.Common;

function TDLT2d1CyclefixEdgeSurfaceTest.NewDemo(const pTag: string): string;
begin
  Result:= TPath.Combine(FWork, pTag);
  TDirectory.CreateDirectory(Result);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('circular-demo')) do
    TFile.Copy(F, TPath.Combine(Result, TPath.GetFileName(F)), True);
end;

function TDLT2d1CyclefixEdgeSurfaceTest.EdgeValue(const pFrom, pTo, pPath: string): string;
begin
  Result:= TDA.Str(FindEdge(FCauses, pFrom, pTo), pPath);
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
  var Root: string:= NewDemo('demo');
  var Db: string:= TPath.Combine(FWork, 'demo.sqlite');
  FIdx[0]:= TDA.Run(['index', '--project', TPath.Combine(Root, 'CircularDemo.dproj'), '--db', Db], FWork).ExitCode;
  FPlain:= Groups(Db, [], FCodes[0]);
  FCauses:= Groups(Db, ['--edges', '--causes'], FCodes[1]);
  var Ctl: string:= NewDemo('ctl');
  var F: string:= TPath.Combine(Ctl, 'DemoUIConnect.pas');
  var T: string:= TDA.Text(F).Replace(#13#10, #10);
  var T2: string:= T.Replace('  if not (Owner is TDemoGagePort) then'#10, '  TDemoGagePort.Create(nil).Free;'#10 +
    '  if not (Owner is TDemoGagePort) then'#10);
  FMutated:= T2 <> T;
  TDA.Write(F, T2);
  var CtlDb: string:= TPath.Combine(FWork, 'ctl.sqlite');
  FIdx[1]:= TDA.Run(['index', '--project', TPath.Combine(Ctl, 'CircularDemo.dproj'), '--db', CtlDb], FWork).ExitCode;
  FCtl:= Groups(CtlDb, ['--causes'], FCodes[2]);
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.TearDownFixture;
begin
  FPlain.Free;
  FCauses.Free;
  FCtl.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.Demo_Indexed;
begin
  Assert.AreEqual(0, FIdx[0], 'demo indexed');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.P_PlainExit;
begin
  Assert.AreEqual(0, FCodes[0], 'cycles plain exit');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.P0_ThreeGroups;
begin
  Assert.IsTrue(FPlain is TJSONArray, 'plain run is JSON');
  Assert.AreEqual(3, TJSONArray(FPlain).Count, 'groups');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.P1_NoEdgesKey;
begin
  Assert.AreEqual(3, GroupsWithoutEdges(FPlain), 'groups without an edges key');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.E_CausesExit;
begin
  Assert.AreEqual(0, FCodes[1], 'cycles causes exit');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.E0_ThreeGroups;
begin
  Assert.IsTrue(FCauses is TJSONArray, 'causes run is JSON');
  Assert.AreEqual(3, TJSONArray(FCauses).Count, 'groups');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.E1_EveryGroupHasEdges;
begin
  Assert.AreEqual(0, GroupsWithoutEdges(FCauses), 'groups without an edges array');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.U0_EdgePresent;
begin
  Assert.IsNotNull(FindEdge(FCauses, 'demouiconnect', 'demogageport'), 'edge demouiconnect -> demogageport present');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.U1_Members;
begin
  var Ed: TJSONValue:= FindEdge(FCauses, 'demouiconnect', 'demogageport');
  Assert.AreEqual('LastGage,Log', TDA.Join(TDA.Pluck(Ed, 'surface.members', ''), ','), 'members');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.U2_NoConstruction;
begin
  Assert.AreEqual('false', EdgeValue('demouiconnect', 'demogageport', 'surface.has_construction'), 'has_construction');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.U3_NoWrite;
begin
  Assert.AreEqual('false', EdgeValue('demouiconnect', 'demogageport', 'surface.has_write'), 'has_write');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.G0_EdgePresent;
begin
  Assert.IsNotNull(FindEdge(FCauses, 'demogageport', 'demouiconnect'), 'edge demogageport -> demouiconnect present');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.G1_Construction;
begin
  Assert.AreEqual('true', EdgeValue('demogageport', 'demouiconnect', 'surface.has_construction'), 'has_construction');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.G2_Write;
begin
  Assert.AreEqual('true', EdgeValue('demogageport', 'demouiconnect', 'surface.has_write'), 'has_write (GDemoUIConnect :=)');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.B0_EdgePresent;
begin
  Assert.IsNotNull(FindEdge(FCauses, 'demoblueprint', 'demoblueprint.viewmodel'), 'edge demoblueprint -> demoblueprint.viewmodel present');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.B1_Routine;
begin
  Assert.AreEqual('DemoBlueprintViewModelCreate', EdgeValue('demoblueprint', 'demoblueprint.viewmodel', 'surface.routine'), 'routine');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.B2_RoutineSig;
begin
  Assert.AreEqual('(const pFolderId: Integer): IDemoBlueprintViewModel',
    EdgeValue('demoblueprint', 'demoblueprint.viewmodel', 'surface.routine_sig'), 'routine_sig');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.B3_SigTypes;
begin
  var Ed: TJSONValue:= FindEdge(FCauses, 'demoblueprint', 'demoblueprint.viewmodel');
  var Types: TArray<string>:= nil;
  var Arr: TJSONArray:= TDA.Node(Ed, 'surface.sig_types') as TJSONArray;
  if Arr <> nil then
    for var S: TJSONValue in Arr do
      Types:= Types + [TDA.Str(S, 'name') + '|' + TDA.Str(S, 'unit') + '|' + TDA.Str(S, 'in_scc')];
  Assert.AreEqual('Integer||false;IDemoBlueprintViewModel|demoblueprint.interfaces|false', string.Join(';', Types), 'sig_types');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.B4_CallCount;
begin
  Assert.AreEqual('1', EdgeValue('demoblueprint', 'demoblueprint.viewmodel', 'surface.call_count'), 'call_count');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.C0_EdgePresent;
begin
  Assert.IsNotNull(FindEdge(FCauses, 'democontrolplan', 'demoblueprint'), 'edge democontrolplan -> demoblueprint present');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.C1_ClassMethod;
begin
  Assert.AreEqual('true', EdgeValue('democontrolplan', 'demoblueprint', 'surface.has_class_method'), 'has_class_method (CreateForFolder)');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.K0_MutationApplied;
begin
  Assert.IsTrue(FMutated, 'control mutation applied');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.Ctl_Indexed;
begin
  Assert.AreEqual(0, FIdx[1], 'ctl indexed');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.Ctl_CyclesExit;
begin
  Assert.AreEqual(0, FCodes[2], 'cycles ctl exit');
end;

procedure TDLT2d1CyclefixEdgeSurfaceTest.K1_ControlFlips;
begin
  var Ed: TJSONValue:= FindEdge(FCtl, 'demouiconnect', 'demogageport');
  Assert.IsNotNull(Ed, 'control edge present');
  Assert.AreEqual('true', TDA.Str(Ed, 'surface.has_construction'), 'has_construction flips to true');
end;
initialization
  TDUnitX.RegisterTestFixture(TDLT2d1CyclefixEdgeSurfaceTest);

end.
