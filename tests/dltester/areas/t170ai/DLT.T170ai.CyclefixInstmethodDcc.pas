unit DLT.T170ai.CyclefixInstmethodDcc;

/// <summary>Twin of run_cyclefix_instmethod_dcc.ps1 (plan B2, R2m, lane W6-cyc4): the member hand-over plan that carries INSTANCE methods as
/// interface methods is planned, followed (tools\follow-cycle-plan.ps1), COMPILED, and the program behaves exactly as before, virtual dispatch
/// included (a descendant overrides Reset; after the cut the consumer calls Reset through the extracted interface); a positive control takes
/// `procedure Reset` out of the leaf interface and the build must then fail.</summary>
/// <remarks>Check for check with the runner (9 checks: 0..6, pc0, pc1). Fixture tests\fixtures\cyclefix\instmethod copied twice into a
/// TT4e6Fx scratch folder; the plan reads ancestry from a scratch COPY of the platform library DB; msbuild through TT4e6.GatedBat. This is the
/// compiling runner; DLT.T4fs11.CyclefixInstmethod twins the older run_cyclefix_instmethod.ps1 (no compile). A SKIP of the runner (no
/// rsvars.bat / no platform library DB) passes every test with its SKIP text. Category t170ai.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_instmethod_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ai')]
  TDLT170aiCyclefixInstmethodDccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T170aiCyclefixInstmethodDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e6.Common,
  DLT.T170ai.Common;

const
  FIXTURE = 'tests\fixtures\cyclefix\instmethod';
  PROG = 'InstMethod';
  DPROJ = 'InstMethod.dproj';
  RESET_LINE = '    procedure Reset(const pCount: Integer = 1);';
  C_0 = '0 the untouched copy builds';
  C_1 = '1 the untouched program runs the DESCENDANT Reset and the override GetNamePath';
  C_2 = '2 planned (exit 0) by member hand-over, the methods carried';
  C_3 = '3 the follower applies cycle 1 (exit 0)';
  C_4 = '4 the cycle is gone after a re-index';
  C_5 = '5 the followed copy builds (BUILD_EXITCODE=0, no error E / fatal F)';
  C_6 = '6 its stdout is byte-identical to the untouched build''s (the override still runs)';
  C_PC0 = 'pc0 the interface line was removed';
  C_PC1 = 'pc1 it does NOT compile (the build check has teeth; Reset binds through the interface)';

function Ids: TArray<string>;
begin
  Result:= [C_0, C_1, C_2, C_3, C_4, C_5, C_6, C_PC0, C_PC1];
end;

/// <summary>Flattens a text to one line (the runner's `-replace "\r?\n", ' | '`).</summary>
function OneLine(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText.Trim, '\r?\n', ' | ');
end;

procedure TDLT170aiCyclefixInstmethodDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT170ai.CanRun then
  begin
    FSkip:= 'SKIP: RAD Studio not installed or no platform library DB';
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t170aiinstmethoddcc');
  try
    try
      var Lib: string:= Fx.P('library-copy.sqlite');
      TFile.Copy(TT170ai.LibraryDb, Lib, True);
      var Base: string:= Fx.P('base');
      var Work: string:= Fx.P('edit');
      TT170ai.CopyFixture(FIXTURE, Base);
      TT170ai.CopyFixture(FIXTURE, Work);
      var Bd: string:= TPath.Combine(Base, DPROJ);
      var Wd: string:= TPath.Combine(Work, DPROJ);
      var Errs: string;
      FRec.Add(C_0, TT170ai.Build(Fx, Base, Bd, Errs), Errs);
      var Out0: string:= TT170ai.ProgramOut(Base, PROG);
      FRec.Add(C_1, Out0.Contains('reset 3 (descendant)') and Out0.Contains('path gageport') and not Out0.Contains('(base)'), OneLine(Out0));
      var Db: string:= Fx.P('plan.sqlite');
      Fx.Run(['index', '--project', Wd, '--db', Db]);
      Fx.OutOnly:= True;
      var PlanRes: TC4Res:= Fx.Run(['cycles', '--db', Db, '--plan', '--library-db', Lib]);
      Fx.OutOnly:= False;
      var PlanFile: string:= Fx.P('cycles-plan.out');
      TFile.WriteAllBytes(PlanFile, TEncoding.UTF8.GetBytes(PlanRes.Out));
      FRec.Add(C_2, (PlanRes.Code = 0) and PlanRes.Out.Contains('by **member hand-over through an extracted interface**') and PlanRes.Out.Contains(RESET_LINE),
        'exit=' + PlanRes.Code.ToString);
      var Fo: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tools\follow-cycle-plan.ps1'), '-PlanFile', PlanFile, '-Cycle',
        '1', '-Root', Work], Fx.Work);
      FRec.Add(C_3, Fo.ExitCode = 0, OneLine(Fo.Both));
      var Db2: string:= Fx.P('after.sqlite');
      Fx.Run(['index', '--project', Wd, '--db', Db2]);
      Fx.OutOnly:= True;
      var After: TC4Res:= Fx.Run(['cycles', '--db', Db2, '--library-db', 'none']);
      Fx.OutOnly:= False;
      FRec.Add(C_4, C4Rx(After.Out, 'No circular unit dependencies found\.'), OneLine(After.Out));
      FRec.Add(C_5, TT170ai.Build(Fx, Work, Wd, Errs), Errs);
      var Out1: string:= TT170ai.ProgramOut(Work, PROG);
      FRec.Add(C_6, (Out0 <> AI_NO_EXE) and (Out1 = Out0), OneLine(Out1));

      var Leaf: string:= TPath.Combine(Work, 'DemoGagePort.Untangle.pas');
      var T: string:= TFile.ReadAllText(Leaf, TEncoding.ASCII);
      var T2: string:= T.Replace(RESET_LINE + #13#10, '');
      TFile.WriteAllText(Leaf, TRegEx.Replace(T2, '\r?\n', #13#10), TEncoding.ASCII);
      FRec.Add(C_PC0, T2 <> T);
      FRec.Add(C_PC1, not TT170ai.Build(Fx, Work, Wd, Errs), Errs);
    except
      on E: Exception do
        TT4e6.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT170aiCyclefixInstmethodDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170aiCyclefixInstmethodDccTest.T170aiCyclefixInstmethodDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T170aiCyclefixInstmethodDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT170aiCyclefixInstmethodDccTest);

end.
