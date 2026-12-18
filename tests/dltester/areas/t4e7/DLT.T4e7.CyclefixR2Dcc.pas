unit DLT.T4e7.CyclefixR2Dcc;

/// <summary>Twin of run_cyclefix_r2_dcc.ps1 (E18 Task 6): a member hand-over (R2) plan, followed, COMPILES and the program
/// behaves exactly as before. For circular-demo (cycle 2), the memberwrite pair without its write (leaf created), r2extend
/// (the existing leaf extended), the pair with a nested type TDemoGageInfo.TKind declared outside the cycle, a dotted
/// unit-qualified member type and r2extend with an empty leaf: untouched build + stdout, `cycles --plan` on a second copy,
/// tools\follow-cycle-plan.ps1, build, run, stdout compare; positive control: GetLastGage returning 0 still compiles and its
/// stdout differs; z1 the real library DBs unchanged (size + mtime).</summary>
/// <remarks>35 checks as the runner (s0, 6 trees x 5, pc0-pc2, z1) -> 35 tests, the runner's labels. The engine never opens
/// the real library: TS11Lib.Path is the one per-process scratch COPY, passed with --library-db; TS11Lib.Stamp reads
/// directory entries only. Every msbuild runs through TT4e7.GatedBat; the follower is the repo's own script in a spawned pwsh
/// (PWSH-ALLOW row, as the R1 twin). Program output is compared as decoded text (the runner compares base64 of the bytes).
/// Without RAD Studio or the platform library every test passes as SKIP, as the runner exits SKIP. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_r2_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7CyclefixR2DccTest = class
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
    procedure TT4e7CyclefixR2DccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e7.Common,
  DLT.T4e7.CycDcc,
  DLT.T4fs11.Common;

type
  /// <summary>One tree of the runner.</summary>
  TR2Tree = record
    Tag, Src, Dproj: string;
    Cycle: Integer;
  end;

const
  C_S0 = 's0 the platform library was copied into the scratch dir';
  C_PC0 = 'pc0 the getter body was changed';
  C_PC1 = 'pc1 it still compiles';
  C_PC2 = 'pc2 its stdout DIFFERS from the untouched build (the compare has teeth)';
  C_Z1 = 'z1 the real library DBs are unchanged (size + mtime)';
  TREES: array[0..5] of TR2Tree = (
    (Tag: 'demo'; Src: 'circular-demo'; Dproj: 'CircularDemo.dproj'; Cycle: 2),
    (Tag: 'r2create'; Src: 'tests\fixtures\cyclefix\memberwrite'; Dproj: 'MemberWrite.dproj'; Cycle: 1),
    (Tag: 'r2extend'; Src: 'tests\fixtures\cyclefix\r2extend'; Dproj: 'R2Extend.dproj'; Cycle: 1),
    (Tag: 'r2nested'; Src: 'tests\fixtures\cyclefix\memberwrite'; Dproj: 'MemberWrite.dproj'; Cycle: 1),
    (Tag: 'r2dotted'; Src: 'tests\fixtures\cyclefix\memberwrite'; Dproj: 'MemberWrite.dproj'; Cycle: 1),
    (Tag: 'r2at0'; Src: 'tests\fixtures\cyclefix\r2extend'; Dproj: 'R2Extend.dproj'; Cycle: 1));
  P_CREATE = 0;
  P_NESTED = 1;
  P_DOTTED = 2;
  P_AT0 = 3;
  DROP_WRITE_OLD = '    LastGage := 0; // <-- a WRITE through the with: an interface of reads cannot carry it~';

function TreeIds(const pT: TR2Tree): TArray<string>;
begin
  Result:= [pT.Tag + ' 0 the untouched copy builds', pT.Tag + ' 1 planned (exit 0), cut by member hand-over',
    pT.Tag + ' 2 the follower applies cycle ' + pT.Cycle.ToString + ' (exit 0)',
    pT.Tag + ' 3 the followed copy builds (BUILD_EXITCODE=0, no error E / fatal F)',
    pT.Tag + ' 4 its stdout is byte-identical to the untouched build''s'];
end;

function Ids: TArray<string>;
begin
  Result:= [C_S0];
  for var T: TR2Tree in TREES do
    Result:= Result + TreeIds(T);
  Result:= Result + [C_PC0, C_PC1, C_PC2, C_Z1];
end;

procedure DropWrite(const pDir: string);
begin
  TCycDcc.EditFile(TPath.Combine(pDir, 'DemoUIConnect.pas'), DROP_WRITE_OLD, '');
end;

/// <summary>The runner's $nested script block.</summary>
procedure PrepNested(const pDir: string);
begin
  DropWrite(pDir);
  var Info: string:= TCycDcc.Nl('  /// <summary>Describes a gage.</summary>~  TDemoGageInfo = class~  public~    type~' +
    '      /// <summary>How a reading is scaled.</summary>~      TKind = (gkPlain, gkScaled);~  end;~');
  TCycDcc.SetText(TPath.Combine(pDir, 'DemoGageKinds.pas'), TCycDcc.Nl('unit DemoGageKinds;~~' +
    '// E18 T6 fix round 1 variant: a unit outside the cycle that declares a nested type.~~interface~~type~' + Info +
    '~implementation~~end.~'));
  var G: string:= TPath.Combine(pDir, 'DemoGagePort.pas');
  TCycDcc.EditFile(G, '  System.Classes;~~type', '  System.Classes,~  DemoGageKinds;~~type');
  TCycDcc.EditFile(G, '    FLastGage: Integer;', '    FLastGage: Integer;~    FKind: TDemoGageInfo.TKind;');
  TCycDcc.EditFile(G, '    property LastGage: Integer read FLastGage write FLastGage;',
    '    property LastGage: Integer read FLastGage write FLastGage;~    /// <summary>The scaling.</summary>~' +
    '    property Kind: TDemoGageInfo.TKind read FKind;');
  TCycDcc.EditFile(TPath.Combine(pDir, 'DemoUIConnect.pas'), '    Log.Add(''data '' + InBuf);',
    '    Log.Add(''data '' + InBuf + IntToStr(Ord(Kind)));');
  TCycDcc.EditFile(TPath.Combine(pDir, 'MemberWrite.dpr'), '  DemoGagePort in ''DemoGagePort.pas'',',
    '  DemoGageKinds in ''DemoGageKinds.pas'',~  DemoGagePort in ''DemoGagePort.pas'',');
  TCycDcc.EditFile(TPath.Combine(pDir, 'MemberWrite.dproj'), '        <DCCReference Include="DemoGagePort.pas"/>',
    '        <DCCReference Include="DemoGageKinds.pas"/>~        <DCCReference Include="DemoGagePort.pas"/>');
end;

procedure PrepTree(const pTag, pDir: string);
begin
  case IndexStr(pTag, ['r2create', 'r2nested', 'r2dotted', 'r2at0']) of
    P_CREATE: DropWrite(pDir);
    P_NESTED: PrepNested(pDir);
    P_DOTTED:
      begin
        DropWrite(pDir);
        TCycDcc.EditFile(TPath.Combine(pDir, 'DemoGagePort.pas'), '    property Log: TStrings read FLog;',
          '    property Log: System.Classes.TStrings read FLog;');
      end;
    P_AT0:
      begin
        TCycDcc.EditFile(TPath.Combine(pDir, 'DemoGagePort.Untangle.pas'),
          'type~  /// <summary>The unit a gage reads in.</summary>~  TDemoGageUnit = (guMillimetre, guInch);~~', '');
        TCycDcc.EditFile(TPath.Combine(pDir, 'R2Extend.dpr'), '    Writeln(''[main] unit '', Ord(guInch));~', '');
      end;
  end;
end;

/// <summary>Test-Tree: untouched build + stdout, then plan / follow / build / run on a second copy.</summary>
function TestTree(pRec: TC4Rec; pFx: TT4e7Fx; const pLib: string; const pT: TR2Tree; out pOut0: string): string;
begin
  var Id: TArray<string>:= TreeIds(pT);
  var Base: string:= pFx.P(pT.Tag + '-base');
  Result:= pFx.P(pT.Tag + '-edit');
  TCycDcc.CopyTree(TDLPaths.Repo(pT.Src), Base);
  TCycDcc.CopyTree(TDLPaths.Repo(pT.Src), Result);
  PrepTree(pT.Tag, Base);
  PrepTree(pT.Tag, Result);
  var B0: TCycBuild:= TCycDcc.Build(pFx.Work, TPath.Combine(Base, pT.Dproj));
  pRec.Add(Id[0], B0.Ok, B0.Errors);
  pOut0:= TCycDcc.RunProgram(TPath.Combine(Base, pT.Dproj));
  var Db: string:= pFx.P(pT.Tag + '.sqlite');
  TCycDcc.IndexProject(pFx.Work, TPath.Combine(Result, pT.Dproj), Db, '');
  var Plan: TCycPlan:= TCycDcc.PlanOf(pFx.Work, Db, pLib, pT.Tag, '');
  pRec.Add(Id[1], (Plan.Exit = 0) and Plan.Text.Contains(TCycDcc.HANDOVER), 'exit=' + Plan.Exit.ToString);
  var Fo: TDLProcResult:= TT4e7.Follow(Plan.FilePath, pT.Cycle, Result, pFx.Work);
  pRec.Add(Id[2], Fo.ExitCode = 0, TT4e7.OneLine(Fo.Both));
  var B1: TCycBuild:= TCycDcc.Build(pFx.Work, TPath.Combine(Result, pT.Dproj));
  pRec.Add(Id[3], B1.Ok, B1.Errors);
  var Out1: string:= TCycDcc.RunProgram(TPath.Combine(Result, pT.Dproj));
  pRec.Add(Id[4], (pOut0 <> TCycDcc.NO_EXE) and (Out1 = pOut0), '');
end;

procedure TDLT4e7CyclefixR2DccTest.SetupFixture;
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
  var Stamp0: string:= TS11Lib.Stamp;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7r2dcc');
  try
    try
      var Lib: string:= TS11Lib.Path(True);
      FRec.Add(C_S0, TS11Lib.SizeOf(Lib) = TS11Lib.SizeOf(TS11Lib.Source(True)), Lib);
      var DemoEdit, DemoOut0, Ignored: string;
      for var T: TR2Tree in TREES do
        if T.Tag = 'demo' then
          DemoEdit:= TestTree(FRec, Fx, Lib, T, DemoOut0)
        else
          TestTree(FRec, Fx, Lib, T, Ignored);
      var Gp: string:= TPath.Combine(DemoEdit, 'DemoGagePort.pas');
      FRec.Add(C_PC0, TCycDcc.EditFile(Gp, 'function TDemoGagePort.GetLastGage: Integer;~begin~  Result := FLastGage;',
        'function TDemoGagePort.GetLastGage: Integer;~begin~  Result := 0;'));
      var Bc: TCycBuild:= TCycDcc.Build(Fx.Work, TPath.Combine(DemoEdit, 'CircularDemo.dproj'));
      FRec.Add(C_PC1, Bc.Ok, Bc.Errors);
      var OutC: string:= TCycDcc.RunProgram(TPath.Combine(DemoEdit, 'CircularDemo.dproj'));
      FRec.Add(C_PC2, (OutC <> TCycDcc.NO_EXE) and (OutC <> DemoOut0), 'out=[' + OutC + ']');
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
  var Stamp1: string:= TS11Lib.Stamp;
  FRec.Add(C_Z1, Stamp0 = Stamp1, 'before [' + Stamp0 + '] after [' + Stamp1 + ']');
end;

procedure TDLT4e7CyclefixR2DccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7CyclefixR2DccTest.TT4e7CyclefixR2DccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7CyclefixR2DccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7CyclefixR2DccTest);

end.
