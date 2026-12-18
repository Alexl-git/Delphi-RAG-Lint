unit DLT.T4e7.CyclefixR2InheritedDcc;

/// <summary>Twin of run_cyclefix_r2_inherited_dcc.ps1 (CYC-C, 1.42 wave 2, residue 3): a member hand-over (R2) edge whose
/// consumer reads a member the class INHERITS from an ancestor declared in the same unit (`TDemoGagePort = class(TDemoPortBase)`,
/// `TDemoPortBase.Log`) is cut: the interface carries the inherited member like an own one. ACCEPTED shape (a0-a6: build,
/// plan, follow, build, run, stdout compare; pc0-pc2 the positive control), REFUSED shapes planned only (r1 an ancestor already
/// declares GetLog, r2 the with body calls a library method, r3 the inherited member is strict private), f0 the fixture edit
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
  /// <summary>run_cyclefix_r2_inherited_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7CyclefixR2InheritedDccTest = class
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
    procedure TT4e7CyclefixR2InheritedDccCheck(const pId: string);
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

type
  /// <summary>One refused variant.</summary>
  TRefusal = record
    Tag, Why, Kind, FileName, Line: string;
  end;

const
  MW = 'tests\fixtures\cyclefix\memberwrite';
  C_F0 = 'f0 the fixture edit applies';
  C_S0 = 's0 the platform library was copied into the scratch dir';
  C_Z1 = 'z1 the library DB given is unchanged (size + mtime)';
  A_IDS: array[0..6] of string = ('a0 the untouched copy builds', 'a1 planned (exit 0), cut by member hand-over',
    'a2 the interface carries the inherited Log', 'a3 the follower applies cycle 1 (exit 0)',
    'a4 the followed consumer code (comments aside) no longer names TDemoGagePort',
    'a5 the followed copy builds (BUILD_EXITCODE=0, no error E / fatal F)', 'a6 its stdout is byte-identical to the untouched build''s');
  PC_IDS: array[0..2] of string = ('pc0 the getter body was changed', 'pc1 it still compiles',
    'pc2 its stdout DIFFERS from the untouched build (the compare has teeth)');
  REFUSALS: array[0..2] of TRefusal = (
    (Tag: 'r1'; Why: 'an ancestor already declares GetLog'; Kind: 'duplicate-identifier'; FileName: 'DemoGagePort.pas';
     Line: 'function GetLog: TStrings;'),
    (Tag: 'r2'; Why: 'the with body calls Free, a method of a LIBRARY ancestor'; Kind: 'with-member'; FileName: 'DemoUIConnect.pas';
     Line: '    Free;'),
    (Tag: 'r3'; Why: 'the inherited member is strict private'; Kind: '(member-unsupported|with-member)'; FileName: 'DemoGagePort.pas';
     Line: 'strict private'));

function Ids: TArray<string>;
begin
  Result:= [C_F0, C_S0];
  for var A: string in A_IDS do
    Result:= Result + [A];
  for var P: string in PC_IDS do
    Result:= Result + [P];
  for var R: TRefusal in REFUSALS do
    Result:= Result + [R.Tag + '0 the refusal variant was prepared', R.Tag + '1 not cut by member hand-over',
      R.Tag + '2 the plan refuses ' + R.Kind];
  Result:= Result + [C_Z1];
end;

/// <summary>The runner's $inherited script block: the pair without its write, Log declared in a base class of the same unit.</summary>
procedure PrepInherited(const pDir: string);
begin
  TCycDcc.EditFile(TPath.Combine(pDir, 'DemoUIConnect.pas'),
    '    LastGage := 0; // <-- a WRITE through the with: an interface of reads cannot carry it~', '');
  var G: string:= TPath.Combine(pDir, 'DemoGagePort.pas');
  TCycDcc.EditFile(G, '  TDemoGagePort = class(TComponent)~  private~    FLog: TStrings;~    FLastGage: Integer;',
    '  /// <summary>What every port shares: its log.</summary>~  TDemoPortBase = class(TComponent)~  private~    FLog: TStrings;~' +
    '  public~    /// <summary>The port''s log (the real form''s memo).</summary>~    property Log: TStrings read FLog;~  end;~~' +
    '  /// <summary>Stand-in for the gage-port form.</summary>~  TDemoGagePort = class(TDemoPortBase)~  private~    FLastGage: Integer;');
  TCycDcc.EditFile(G, '    /// <summary>What the UI connection reads: the port''s log (the real form''s memo).</summary>~' +
    '    property Log: TStrings read FLog;~', '');
end;

procedure PrepRefusal(const pTag, pDir: string);
begin
  if pTag = 'r1' then
  begin
    var G: string:= TPath.Combine(pDir, 'DemoGagePort.pas');
    TCycDcc.EditFile(G, '    property Log: TStrings read FLog;~  end;',
      '    /// <summary>The log, as a function.</summary>~    function GetLog: TStrings;~    property Log: TStrings read FLog;~  end;');
    TCycDcc.EditFile(G, 'constructor TDemoGagePort.Create',
      'function TDemoPortBase.GetLog: TStrings;~begin~  Result := FLog;~end;~~constructor TDemoGagePort.Create');
  end
  else if pTag = 'r2' then
    TCycDcc.EditFile(TPath.Combine(pDir, 'DemoUIConnect.pas'), '    Log.Add(''data '' + InBuf);',
      '    Log.Add(''data '' + InBuf);~    Free;')
  else
    TCycDcc.EditFile(TPath.Combine(pDir, 'DemoGagePort.pas'),
      '  public~    /// <summary>The port''s log (the real form''s memo).</summary>',
      '  strict private~    /// <summary>The port''s log (the real form''s memo).</summary>');
end;

procedure RunAccepted(pRec: TC4Rec; pFx: TT4e7Fx; const pLib: string);
begin
  var Base: string:= pFx.P('in-base');
  var Edit: string:= pFx.P('in-edit');
  TCycDcc.CopyTree(TDLPaths.Repo(MW), Base);
  TCycDcc.CopyTree(TDLPaths.Repo(MW), Edit);
  PrepInherited(Base);
  PrepInherited(Edit);
  var B0: TCycBuild:= TCycDcc.Build(pFx.Work, TPath.Combine(Base, 'MemberWrite.dproj'));
  pRec.Add(A_IDS[0], B0.Ok, B0.Errors);
  var Out0: string:= TCycDcc.RunProgram(TPath.Combine(Base, 'MemberWrite.dproj'));
  var Db: string:= pFx.P('in.sqlite');
  TCycDcc.IndexProject(pFx.Work, TPath.Combine(Edit, 'MemberWrite.dproj'), Db, '');
  var Plan: TCycPlan:= TCycDcc.PlanOf(pFx.Work, Db, pLib, 'in', '');
  pRec.Add(A_IDS[1], (Plan.Exit = 0) and Plan.Text.Contains(TCycDcc.HANDOVER), 'exit=' + Plan.Exit.ToString);
  pRec.Add(A_IDS[2], PsMatch(Plan.Text, 'property Log: TStrings read GetLog;'));
  var Fo: TDLProcResult:= TT4e7.Follow(Plan.FilePath, 1, Edit, pFx.Work);
  pRec.Add(A_IDS[3], Fo.ExitCode = 0, TT4e7.OneLine(Fo.Both));
  var Ut: string:= TCycDcc.NoComments(TCycDcc.ReadText(TPath.Combine(Edit, 'DemoUIConnect.pas')));
  pRec.Add(A_IDS[4], not PsMatch(Ut, '\bTDemoGagePort\b'));
  var B1: TCycBuild:= TCycDcc.Build(pFx.Work, TPath.Combine(Edit, 'MemberWrite.dproj'));
  pRec.Add(A_IDS[5], B1.Ok, B1.Errors);
  var Out1: string:= TCycDcc.RunProgram(TPath.Combine(Edit, 'MemberWrite.dproj'));
  pRec.Add(A_IDS[6], (Out0 <> TCycDcc.NO_EXE) and (Out1 = Out0));
  pRec.Add(PC_IDS[0], TCycDcc.EditFile(TPath.Combine(Edit, 'DemoGagePort.pas'),
    'function TDemoGagePort.GetLog: TStrings;~begin~  Result := Log;',
    'function TDemoGagePort.GetLog: TStrings;~begin~  Result := TStringList.Create;'));
  var Bc: TCycBuild:= TCycDcc.Build(pFx.Work, TPath.Combine(Edit, 'MemberWrite.dproj'));
  pRec.Add(PC_IDS[1], Bc.Ok, Bc.Errors);
  var OutC: string:= TCycDcc.RunProgram(TPath.Combine(Edit, 'MemberWrite.dproj'));
  pRec.Add(PC_IDS[2], (OutC <> TCycDcc.NO_EXE) and (OutC <> Out0));
end;

procedure RunRefusals(pRec: TC4Rec; pFx: TT4e7Fx; const pLib: string);
begin
  for var R: TRefusal in REFUSALS do
  begin
    var D: string:= pFx.P(R.Tag + '-edit');
    TCycDcc.CopyTree(TDLPaths.Repo(MW), D);
    PrepInherited(D);
    PrepRefusal(R.Tag, D);
    pRec.Add(R.Tag + '0 the refusal variant was prepared', TCycDcc.ReadText(TPath.Combine(D, R.FileName)).Contains(R.Line), R.Line);
    var Db: string:= pFx.P(R.Tag + '.sqlite');
    TCycDcc.IndexProject(pFx.Work, TPath.Combine(D, 'MemberWrite.dproj'), Db, '');
    var Plan: TCycPlan:= TCycDcc.PlanOf(pFx.Work, Db, pLib, R.Tag, '');
    pRec.Add(R.Tag + '1 not cut by member hand-over', not Plan.Text.Contains(TCycDcc.HANDOVER));
    pRec.Add(R.Tag + '2 the plan refuses ' + R.Kind, PsMatch(Plan.Text, 'Fix it: not available -- ' + R.Kind));
  end;
end;

procedure TDLT4e7CyclefixR2InheritedDccTest.SetupFixture;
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
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7r2inh');
  try
    try
      var Probe: string:= Fx.P('probe');
      TCycDcc.CopyTree(TDLPaths.Repo(MW), Probe);
      PrepInherited(Probe);
      FRec.Add(C_F0, TCycDcc.ReadText(TPath.Combine(Probe, 'DemoGagePort.pas')).Contains('TDemoGagePort = class(TDemoPortBase)'));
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

procedure TDLT4e7CyclefixR2InheritedDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7CyclefixR2InheritedDccTest.TT4e7CyclefixR2InheritedDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7CyclefixR2InheritedDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7CyclefixR2InheritedDccTest);

end.
