unit DLT.T4e7.CyclefixR2TypedeclDcc;

/// <summary>Twin of run_cyclefix_r2_typedecl_dcc.ps1 (CYC-C, 1.42 wave 2, residue 1): a member hand-over (R2) edge whose
/// consumer DECLARES a routine local of the class type (`Port: TDemoGagePort;`) is cut: the local is retyped to the extracted
/// interface when every use of it is one the interface carries. ACCEPTED shape (a0-a6: build, plan, follow, build, run, stdout
/// compare; pc0-pc2 the positive control), REFUSED shapes planned only with `Fix it: not available -- type-decl` (r1 a member
/// the interface does not carry, r2 a global of the class type, r3 the local passed as a call argument), f0 the fixture edit
/// applies, s0 the library copy, z1 the library DBs unchanged.</summary>
/// <remarks>22 checks as the runner (f0, s0, a0-a6, pc0-pc2, 3 x 3 refusal checks, z1) -> 22 tests with the runner's labels.
/// The engine reads the per-process scratch COPY of the platform library (TS11Lib.Path); msbuild through TT4e7.GatedBat; the
/// follower runs in a spawned pwsh (PWSH-ALLOW row of the R1 twin). Without RAD Studio / the library every test passes as
/// SKIP, as the runner exits SKIP. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_r2_typedecl_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7CyclefixR2TypedeclDccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7CyclefixR2TypedeclDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e7.Common,
  DLT.T4e7.CycDcc,
  DLT.T4fs11.Common;

const
  MW = 'tests\fixtures\cyclefix\memberwrite';
  UI = 'DemoUIConnect.pas';
  C_F0 = 'f0 the fixture edit applies';
  C_S0 = 's0 the platform library was copied into the scratch dir';
  C_Z1 = 'z1 the library DB given is unchanged (size + mtime)';
  A_IDS: array[0..6] of string = ('a0 the untouched copy builds', 'a1 planned (exit 0), cut by member hand-over',
    'a2 the plan retypes the local to the interface', 'a3 the follower applies cycle 1 (exit 0)',
    'a4 the followed consumer code (comments aside) no longer names TDemoGagePort',
    'a5 the followed copy builds (BUILD_EXITCODE=0, no error E / fatal F)', 'a6 its stdout is byte-identical to the untouched build''s');
  PC_IDS: array[0..2] of string = ('pc0 the getter body was changed', 'pc1 it still compiles',
    'pc2 its stdout DIFFERS from the untouched build (the compare has teeth)');
  TAGS: array[0..2] of string = ('r1', 'r2', 'r3');
  LINES: array[0..2] of string = ('Port.Log.Add(Port.Name)', 'GLastPort: TDemoGagePort', 'FreeAndNil(Port)');

function Ids: TArray<string>;
begin
  Result:= [C_F0, C_S0];
  for var A: string in A_IDS do
    Result:= Result + [A];
  for var P: string in PC_IDS do
    Result:= Result + [P];
  for var T: string in TAGS do
    Result:= Result + [T + '0 the refusal variant was prepared', T + '1 not cut by member hand-over',
      T + '2 the plan refuses type-decl'];
  Result:= Result + [C_Z1];
end;

/// <summary>The runner's $typedLocal script block: the pair without its write, Attach reading the port through a typed local.</summary>
procedure PrepTypedLocal(const pDir: string);
begin
  var U: string:= TPath.Combine(pDir, UI);
  TCycDcc.EditFile(U, '    LastGage := 0; // <-- a WRITE through the with: an interface of reads cannot carry it~', '');
  TCycDcc.EditFile(U, 'procedure TDemoUIConnect.Attach;~begin~  if not (Owner is TDemoGagePort) then~    Exit;~' +
    '  with Owner as TDemoGagePort do~    Log.Add(Format(''ui connected (last gage %d)'', [LastGage]));~end;',
    'procedure TDemoUIConnect.Attach;~var~  Port: TDemoGagePort; // retyped to the interface~begin~  Port := nil;~' +
    '  if Owner is TDemoGagePort then~    Port := Owner as TDemoGagePort;~  if not Assigned(Port) or (Port = nil) then~    Exit;~' +
    '  Port.Log.Add(Format(''ui connected (last gage %d)'', [Port.LastGage]));~end;');
end;

procedure PrepRefusal(const pTag, pDir: string);
begin
  var U: string:= TPath.Combine(pDir, UI);
  if pTag = 'r1' then
    TCycDcc.EditFile(U, '  Port.Log.Add(Format(', '  Port.Log.Add(Port.Name);~  Port.Log.Add(Format(')
  else if pTag = 'r2' then
    TCycDcc.EditFile(U, '  DemoGagePort; // <-- the edge to cut: `is`/`as` + two member reads~',
      '  DemoGagePort; // <-- the edge to cut: `is`/`as` + two member reads~~var~  GLastPort: TDemoGagePort = nil;~')
  else
    TCycDcc.EditFile(U, '  Port.Log.Add(Format(', '  if Port = nil then FreeAndNil(Port);~  Port.Log.Add(Format(');
end;

procedure RunAccepted(pRec: TC4Rec; pFx: TT4e7Fx; const pLib: string);
begin
  var Base: string:= pFx.P('td-base');
  var Edit: string:= pFx.P('td-edit');
  TCycDcc.CopyTree(TDLPaths.Repo(MW), Base);
  TCycDcc.CopyTree(TDLPaths.Repo(MW), Edit);
  PrepTypedLocal(Base);
  PrepTypedLocal(Edit);
  var B0: TCycBuild:= TCycDcc.Build(pFx.Work, TPath.Combine(Base, 'MemberWrite.dproj'));
  pRec.Add(A_IDS[0], B0.Ok, B0.Errors);
  var Out0: string:= TCycDcc.RunProgram(TPath.Combine(Base, 'MemberWrite.dproj'));
  var Db: string:= pFx.P('td.sqlite');
  TCycDcc.IndexProject(pFx.Work, TPath.Combine(Edit, 'MemberWrite.dproj'), Db, '');
  var Plan: TCycPlan:= TCycDcc.PlanOf(pFx.Work, Db, pLib, 'td', '');
  pRec.Add(A_IDS[1], (Plan.Exit = 0) and Plan.Text.Contains(TCycDcc.HANDOVER), 'exit=' + Plan.Exit.ToString);
  pRec.Add(A_IDS[2], PsMatch(Plan.Text, 'Port: IDemoGagePortSurface; // retyped to the interface'));
  var Fo: TDLProcResult:= TT4e7.Follow(Plan.FilePath, 1, Edit, pFx.Work);
  pRec.Add(A_IDS[3], Fo.ExitCode = 0, TT4e7.OneLine(Fo.Both));
  var Ut: string:= TCycDcc.NoComments(TCycDcc.ReadText(TPath.Combine(Edit, UI)));
  pRec.Add(A_IDS[4], not PsMatch(Ut, '\bTDemoGagePort\b'));
  var B1: TCycBuild:= TCycDcc.Build(pFx.Work, TPath.Combine(Edit, 'MemberWrite.dproj'));
  pRec.Add(A_IDS[5], B1.Ok, B1.Errors);
  var Out1: string:= TCycDcc.RunProgram(TPath.Combine(Edit, 'MemberWrite.dproj'));
  pRec.Add(A_IDS[6], (Out0 <> TCycDcc.NO_EXE) and (Out1 = Out0));
  pRec.Add(PC_IDS[0], TCycDcc.EditFile(TPath.Combine(Edit, 'DemoGagePort.pas'),
    'function TDemoGagePort.GetLastGage: Integer;~begin~  Result := FLastGage;',
    'function TDemoGagePort.GetLastGage: Integer;~begin~  Result := 0;'));
  var Bc: TCycBuild:= TCycDcc.Build(pFx.Work, TPath.Combine(Edit, 'MemberWrite.dproj'));
  pRec.Add(PC_IDS[1], Bc.Ok, Bc.Errors);
  var OutC: string:= TCycDcc.RunProgram(TPath.Combine(Edit, 'MemberWrite.dproj'));
  pRec.Add(PC_IDS[2], (OutC <> TCycDcc.NO_EXE) and (OutC <> Out0));
end;

procedure RunRefusals(pRec: TC4Rec; pFx: TT4e7Fx; const pLib: string);
begin
  for var I: Integer:= 0 to High(TAGS) do
  begin
    var D: string:= pFx.P(TAGS[I] + '-edit');
    TCycDcc.CopyTree(TDLPaths.Repo(MW), D);
    PrepTypedLocal(D);
    PrepRefusal(TAGS[I], D);
    pRec.Add(TAGS[I] + '0 the refusal variant was prepared', TCycDcc.ReadText(TPath.Combine(D, UI)).Contains(LINES[I]), LINES[I]);
    var Db: string:= pFx.P(TAGS[I] + '.sqlite');
    TCycDcc.IndexProject(pFx.Work, TPath.Combine(D, 'MemberWrite.dproj'), Db, '');
    var Plan: TCycPlan:= TCycDcc.PlanOf(pFx.Work, Db, pLib, TAGS[I], '');
    pRec.Add(TAGS[I] + '1 not cut by member hand-over', not Plan.Text.Contains(TCycDcc.HANDOVER));
    pRec.Add(TAGS[I] + '2 the plan refuses type-decl', PsMatch(Plan.Text, 'Fix it: not available -- type-decl'));
  end;
end;

procedure TDLT4e7CyclefixR2TypedeclDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  if not TS11Lib.Available(True) then
  begin
    FSkip:= 'SKIP: no platform library DB';
    Exit;
  end;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7r2td');
  try
    try
      var Probe: string:= Fx.P('probe');
      TCycDcc.CopyTree(TDLPaths.Repo(MW), Probe);
      PrepTypedLocal(Probe);
      FRec.Add(C_F0, TCycDcc.ReadText(TPath.Combine(Probe, UI)).Contains('Port: TDemoGagePort;'));
      var Stamp0: string:= TS11Lib.Stamp;
      var Lib: string:= TS11Lib.Path(True);
      FRec.Add(C_S0, TS11Lib.SizeOf(Lib) = TS11Lib.SizeOf(TS11Lib.Source(True)), Lib);
      RunAccepted(FRec, Fx, Lib);
      RunRefusals(FRec, Fx, Lib);
      var Stamp1: string:= TS11Lib.Stamp;
      FRec.Add(C_Z1, Stamp0 = Stamp1, 'before [' + Stamp0 + '] after [' + Stamp1 + ']');
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e7CyclefixR2TypedeclDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7CyclefixR2TypedeclDccTest.TT4e7CyclefixR2TypedeclDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7CyclefixR2TypedeclDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7CyclefixR2TypedeclDccTest);

end.
