unit DLT.T4e7.DbresolverProbe;

/// <summary>Twin of run_dbresolver_probe.ps1: PickProjectDb (src\delphi-plugin\DRagLint.Plugin.DbProbe.pas) picks the
/// settings-template DB, else the project-name DB, else nothing, through the DbProbeHarness.dpr console harness.</summary>
/// <remarks>FIXDCC: the harness is built by TT4e7.HarnessBuild (gated dcc64, -U plugin + core) into a TT4e7Fx scratch folder;
/// the fixture project folder with its DB files is made in the same scratch folder. The runner has no SKIP.
/// Build check + cases A, B, C: 4 checks -> 4 tests. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_dbresolver_probe.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7DbresolverProbeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the harness once, runs the three cases and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7DbresolverProbeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e7.Common;

const
  TAIL_LINES = 8;
  C_BUILD = 'DbProbeHarness.dpr builds (Win64 Debug)';
  C_A = 'CASE A: only <projname>.sqlite -> chosen';
  C_B = 'CASE B: both present -> template wins';
  C_C = 'CASE C: neither present -> empty';
  TEMPLATE = '<projdir>\drag-lint.sqlite';
  NONEMPTY = 'nonempty'#13#10;

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_A, C_B, C_C];
end;

procedure TDLT4e7DbresolverProbeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7dbprobe');
  try
    try
      var OutDir: string:= Fx.P('out');
      var B: TDLProcResult:= TT4e7.HarnessBuild(TDLPaths.Repo('tests\autotest\fixtures\dbprobe'), 'DbProbeHarness.dpr',
        '-U"' + TDLPaths.Repo('src\delphi-plugin') + ';' + TDLPaths.Repo('src\core') + '"', OutDir);
      var BuildOk: Boolean:= TT4e7.BuildOk(B);
      FRec.Add(C_BUILD, BuildOk, TT4e7.Tail(B.StdOut, TAIL_LINES));
      var Exe: string:= TPath.Combine(OutDir, 'DbProbeHarness.exe');
      if not BuildOk or not TFile.Exists(Exe) then
      begin
        TT4e7.NotReached(FRec, Ids, FRec.Count, 'FATAL: harness exe not found (the runner exits 1)');
        Exit;
      end;
      var ProjDir: string:= Fx.P('MyProj');
      TDirectory.CreateDirectory(ProjDir);
      var ProjPath: string:= TPath.Combine(ProjDir, 'MyProj.dproj');
      TFile.WriteAllText(ProjPath, 'placeholder'#13#10, TEncoding.ASCII);
      var TemplateFile: string:= TPath.Combine(ProjDir, 'drag-lint.sqlite');
      var ByNameFile: string:= TPath.Combine(ProjDir, 'MyProj.sqlite');

      TFile.WriteAllText(ByNameFile, NONEMPTY, TEncoding.ASCII);
      var OutA: string:= TDLProcess.Run(Exe, [ProjPath, TEMPLATE], OutDir).Both.Trim;
      FRec.Add(C_A, OutA.ToLower.EndsWith('myproj.sqlite'), 'got=''' + OutA + '''');

      TFile.WriteAllText(TemplateFile, NONEMPTY, TEncoding.ASCII);
      var OutB: string:= TDLProcess.Run(Exe, [ProjPath, TEMPLATE], OutDir).Both.Trim;
      FRec.Add(C_B, OutB.ToLower.EndsWith('drag-lint.sqlite'), 'got=''' + OutB + '''');

      TFile.Delete(TemplateFile);
      TFile.Delete(ByNameFile);
      var OutC: string:= TDLProcess.Run(Exe, [ProjPath, TEMPLATE], OutDir).Both.Trim;
      FRec.Add(C_C, OutC = '', 'got=''' + OutC + '''');
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e7DbresolverProbeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7DbresolverProbeTest.TT4e7DbresolverProbeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7DbresolverProbeCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7DbresolverProbeTest);

end.
