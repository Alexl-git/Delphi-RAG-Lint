unit DLT.T4cs1.CliFlagAuditHelpSurface;

/// <summary>Twin of run_cli_flag_audit_help_surface.ps1 (W6-Q, 2026-10-23): tools\cli-flag-audit.ps1 must read the REAL --help surface, not HelpText.pas alone. --force32 and --size-guard-mb are documented by the hand-written PrintHelp lines, so they must NOT be reported accepted-undocumented in Table 1; --from-block (parsed, absent from --help) must still land in Table 1 (positive control, so T1/T2 cannot pass against an audit that reports nothing).</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1 (ids = the runner's Check names). The audit runs in a pwsh child against the lane engine (-Exe) and writes its report into the scratch folder; --help is a spawned engine call. Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cli_flag_audit_help_surface.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs1')]
  TDLT4cs1CliFlagAuditHelpSurfaceTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FlagAuditCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4cs1.Common;

const
  ID_V = 'V --help really documents --force32 and --size-guard-mb';
  ID_P1 = 'P1 POSITIVE CONTROL an undocumented parsed flag (--from-block) is still in Table 1';
  ID_T1 = 'T1 --force32 is NOT reported accepted-undocumented';
  ID_T2 = 'T2 --size-guard-mb is NOT reported accepted-undocumented';

procedure TDLT4cs1CliFlagAuditHelpSurfaceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1flagaudit');
  try
    var Out1: string:= Fx.P('flag_audit.md');
    TT4cs1.Pwsh(Fx, ['-File', TDLPaths.Repo('tools\cli-flag-audit.ps1'), '-Exe', TT3.Exe, '-OutFile', Out1]);
    var Rep: string:= TFile.ReadAllText(Out1);
    var Cut: Integer:= Rep.IndexOf('## Table 2');
    var T1: string:= Rep.Substring(0, (if Cut < 0 then 0 else Cut));
    var Help: string:= TDLProcess.Run(TT3.Exe, ['--help'], Fx.Work).Both;
    FRec.Add(ID_V, TT4cs1.Rx(Help, '--force32') and TT4cs1.Rx(Help, '--size-guard-mb'), 'precondition gone: the flags left --help');
    FRec.Add(ID_P1, TT4cs1.Rx(T1, '`--from-block`'), 'Table 1 lost a genuinely undocumented flag -- T1/T2 would be vacuous');
    FRec.Add(ID_T1, not TT4cs1.Rx(T1, '`--force32`'), 'H still misses PrintHelp');
    FRec.Add(ID_T2, not TT4cs1.Rx(T1, '`--size-guard-mb`'), 'H still misses PrintHelp');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs1CliFlagAuditHelpSurfaceTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs1CliFlagAuditHelpSurfaceTest.T1FlagAuditCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FlagAuditCheck', [ID_V, ID_P1, ID_T1, ID_T2]);
  TDUnitX.RegisterTestFixture(TDLT4cs1CliFlagAuditHelpSurfaceTest);

end.
