unit DLT.T4bs3.UsesAuditIncludeSuffix;

/// <summary>Twin of run_uses_audit_include_suffix.ps1: an include-origin uses-movable-to-implementation finding names its origin: the message ends with " (in include MvUses.inc, line 2)"; an inline entry carries no include suffix.</summary>
/// <remarks>Same 4 checks as the runner (one test per Check line). Fixture tests\fixtures\uses-audit-inc is indexed in place (read only; the DB is in the scratch folder). The engine is SPAWNED (DLT.T3s1.Common). Category t4bs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uses_audit_include_suffix.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs3')]
  TDLT4bs3UsesAuditIncludeSuffixTest = class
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
    procedure T1UsesAuditIncludeSuffixCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4bs3.Common;

procedure TDLT4bs3UsesAuditIncludeSuffixTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs3uais');
  try
    FRec.Add('V the fixture index was built', (TT3.Go(Fx, ['index', TDLPaths.Repo('tests\fixtures\uses-audit-inc'), '--db', Fx.Db]).ExitCode = 0) and FileExists(Fx.Db));  // dl:ok duplicate-code@4016 -- REVIEWED 2026-12-07 DTEST4B: each twin mirrors its own runner check for check (1:1); the shared calls already live in TT4b, the rest is per-runner data
    var F: TArray<TT4bFind>:= TT4b.LintAll(Fx, Fx.Db, 'uses-movable-to-implementation');
    var H: TArray<TT4bFind>:= TT4b.InFile(F, 'MvHost.pas');
    var N: TArray<TT4bFind>:= TT4b.InFile(F, 'MvInline.pas');
    FRec.Add('include entry: one finding in MvHost.pas', Length(H) = 1, 'count=' + IntToStr(Length(H)));
    FRec.Add('include entry message ends with " (in include MvUses.inc, line 2)"', (Length(H) = 1) and H[0].Msg.EndsWith(' (in include MvUses.inc, line 2)'), 'findings=' + IntToStr(Length(H)));
    FRec.Add('control: inline entry has no include suffix', (Length(N) = 1) and not N[0].Msg.Contains('(in include'), 'findings=' + IntToStr(Length(N)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs3UsesAuditIncludeSuffixTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs3UsesAuditIncludeSuffixTest.T1UsesAuditIncludeSuffixCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UsesAuditIncludeSuffixCheck', ['V the fixture index was built',
    'include entry: one finding in MvHost.pas',
    'include entry message ends with " (in include MvUses.inc, line 2)"',
    'control: inline entry has no include suffix']);
  TDUnitX.RegisterTestFixture(TDLT4bs3UsesAuditIncludeSuffixTest);

end.