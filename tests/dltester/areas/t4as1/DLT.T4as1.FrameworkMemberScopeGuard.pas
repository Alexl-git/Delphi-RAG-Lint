unit DLT.T4as1.FrameworkMemberScopeGuard;

/// <summary>Twin of run_framework_member_scope_guard.ps1: typeat resolves a member of TTimer to the framework of the PROJECT (VCL project gets Vcl.ExtCtrls.TTimer, FMX project gets FMX.Types.TTimer), whether or not the file uses the declaring unit.</summary>
/// <remarks>Same 5 checks as the runner (2 indexed premises, cases A, B, C). The engine is SPAWNED; typeat takes both the project DB and the fixture library DB, as the runner. Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_framework_member_scope_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1FrameworkMemberScopeGuardTest = class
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
    procedure T1FrameworkScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T4as1.Common;

/// <summary>The Resolved: token of a typeat answer, or an unresolved note.</summary>
function ResolvedAt(pFx: TC4Fx; const pFile: string; pLine, pCol: Integer; const pProjDb, pLibDb: string): string;
begin
  var Txt: string:= TT4.Go(pFx, ['typeat', pFile + ':' + IntToStr(pLine) + ':' + IntToStr(pCol), '--db', pProjDb, '--db', pLibDb]).StdOut;
  var M: TMatch:= TRegEx.Match(Txt, 'Resolved:\s*(\S+)');
  Result:= (if M.Success then M.Groups[1].Value else '<unresolved> ' + Txt.Trim);
end;

/// <summary>A framework unit declaring TTimer with members.</summary>
function FrameworkUnit(const pName: string): string;
begin
  Result:= TT4.Ln(['unit ' + pName + ';', '', 'interface', '', 'type', '  TTimer = class', '    public', '      Enabled : Boolean;', '      Interval: Integer;',
    '      procedure Restart;', '  end;', '', 'implementation', '', 'procedure TTimer.Restart;', 'begin', 'end;', '', 'end.']);
end;

/// <summary>A consumer unit with a TTimer local assigned at line 15.</summary>
function Consumer(const pUnit, pUses, pProc: string): string;
begin
  Result:= TT4.Ln(['unit ' + pUnit + ';', '', 'interface', '', 'uses', '  ' + pUses, '  ;', '', 'implementation', '', 'procedure ' + pProc + ';', 'var',
    '  T: TTimer;', 'begin', '  T.Enabled := False;', 'end;', '', 'end.']);
end;

procedure TDLT4as1FrameworkMemberScopeGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as1fwscope');
  try
    Fx.Put('lib\Vcl.ExtCtrls.pas', FrameworkUnit('Vcl.ExtCtrls'));
    Fx.Put('lib\FMX.Types.pas', FrameworkUnit('FMX.Types'));
    var LibDb: string:= Fx.P('lib.sqlite');
    TT4.Go(Fx, ['index', Fx.P('lib'), '--db', LibDb]);
    FRec.Add('library fixture indexed (both TTimer declarations)', TFile.Exists(LibDb), LibDb);

    Fx.Put('vclapp\VclConsumer.pas', Consumer('VclConsumer', 'Vcl.ExtCtrls', 'Go'));
    Fx.Put('vclapp\VclOther.pas', TT4.Ln(['unit VclOther;', '', 'interface', '', 'uses', '  Vcl.ExtCtrls', '  ;', '', 'implementation', '', 'end.']));
    Fx.Put('vclapp\VclIndirect.pas', Consumer('VclIndirect', 'VclOther', 'Go2'));
    var VclDb: string:= Fx.P('vclapp.sqlite');
    TT4.Go(Fx, ['index', Fx.P('vclapp'), '--db', VclDb]);
    FRec.Add('VCL project fixture indexed', TFile.Exists(VclDb), VclDb);
    var A: string:= ResolvedAt(Fx, Fx.P('vclapp\VclConsumer.pas'), 15, 8, VclDb, LibDb);  // dl:ok magic-literal@08cd -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('Enabled resolves to the VCL TTimer', A = 'Vcl.ExtCtrls.TTimer.Enabled', 'got: ' + A);
    var B: string:= ResolvedAt(Fx, Fx.P('vclapp\VclIndirect.pas'), 15, 8, VclDb, LibDb);  // dl:ok magic-literal@8bed -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('Enabled still resolves to the VCL TTimer', B = 'Vcl.ExtCtrls.TTimer.Enabled', 'got: ' + B);

    Fx.Put('fmxapp\FmxConsumer.pas', Consumer('FmxConsumer', 'FMX.Types', 'Go'));
    Fx.Put('fmxapp\FmxOther.pas', TT4.Ln(['unit FmxOther;', '', 'interface', '', 'uses', '  FMX.Types', '  ;', '', 'implementation', '', 'end.']));
    var FmxDb: string:= Fx.P('fmxapp.sqlite');
    TT4.Go(Fx, ['index', Fx.P('fmxapp'), '--db', FmxDb]);
    var C: string:= ResolvedAt(Fx, Fx.P('fmxapp\FmxConsumer.pas'), 15, 8, FmxDb, LibDb);  // dl:ok magic-literal@84aa -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('Enabled resolves to the FMX TTimer', C = 'FMX.Types.TTimer.Enabled', 'got: ' + C);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as1FrameworkMemberScopeGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1FrameworkMemberScopeGuardTest.T1FrameworkScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FrameworkScopeCheck', ['library fixture indexed (both TTimer declarations)', 'VCL project fixture indexed', 'Enabled resolves to the VCL TTimer',
    'Enabled still resolves to the VCL TTimer', 'Enabled resolves to the FMX TTimer']);
  TDUnitX.RegisterTestFixture(TDLT4as1FrameworkMemberScopeGuardTest);

end.
