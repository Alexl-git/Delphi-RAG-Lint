unit DLT.T4bs3.UsesAuditIncludeAnchor;

/// <summary>Twin of run_uses_audit_include_anchor.ps1: an include-origin uses entry is anchored at the host {$I} directive line (column 1), as used-unit-not-resolvable anchors it, both in lint-all and in the uses-audit verb; an inline entry keeps its own coordinates (control MvInline.pas line 6 col 13).</summary>
/// <remarks>Same 6 checks as the runner (one test per Check line). Fixture tests\fixtures\uses-audit-inc is indexed in place (read only; the DB is in the scratch folder). The engine is SPAWNED (DLT.T3s1.Common). Category t4bs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uses_audit_include_anchor.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs3')]
  TDLT4bs3UsesAuditIncludeAnchorTest = class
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
    procedure T1UsesAuditIncludeAnchorCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4bs3.Common;

procedure TDLT4bs3UsesAuditIncludeAnchorTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs3uaia');
  try
    var Fixt: string:= TDLPaths.Repo('tests\fixtures\uses-audit-inc');
    FRec.Add('V the fixture index was built', (TT3.Go(Fx, ['index', Fixt, '--db', Fx.Db]).ExitCode = 0) and FileExists(Fx.Db));
    var F: TArray<TT4bFind>:= TT4b.LintAll(Fx, Fx.Db, 'uses-movable-to-implementation');
    var H: TArray<TT4bFind>:= TT4b.InFile(F, 'MvHost.pas');
    var N: TArray<TT4bFind>:= TT4b.InFile(F, 'MvInline.pas');
    FRec.Add('LINT include entry: exactly one finding in MvHost.pas', Length(H) = 1, 'count=' + IntToStr(Length(H)));
    FRec.Add('LINT include entry anchored at the {$I} directive (line 6, col 1)',
      (Length(H) = 1) and (H[0].StartLine = 6) and (H[0].StartCol = 1) and (H[0].EndLine = 6), 'findings=' + IntToStr(Length(H)));  // dl:ok magic-literal@3c56 -- REVIEWED 2026-12-06 DTEST4B: expected fixture number or literal copied from the runner check
    FRec.Add('LINT control: inline entry keeps its own coordinates (line 6, col 13)',
      (Length(N) = 1) and (N[0].StartLine = 6) and (N[0].StartCol = 13), 'findings=' + IntToStr(Length(N)));  // dl:ok magic-literal@14d8 -- REVIEWED 2026-12-06 DTEST4B: expected fixture number or literal copied from the runner check
    var A: TArray<TUsesAuditRow>:= TT4b.UsesAudit(Fx, TPath.Combine(Fixt, 'MvHost.pas'), Fx.Db);
    FRec.Add('VERB include entry: uses-audit reports line 6', (Length(A) = 1) and (A[0].UnitName = 'MvB') and (A[0].Line = 6), 'rows=' + IntToStr(Length(A)));  // dl:ok magic-literal@0bb9 -- REVIEWED 2026-12-06 DTEST4B: expected fixture number or literal copied from the runner check
    var B: TArray<TUsesAuditRow>:= TT4b.UsesAudit(Fx, TPath.Combine(Fixt, 'MvInline.pas'), Fx.Db);
    FRec.Add('VERB control: inline entry reports its own line 6', (Length(B) = 1) and (B[0].Line = 6), 'rows=' + IntToStr(Length(B)));  // dl:ok magic-literal@3a60 -- REVIEWED 2026-12-06 DTEST4B: expected fixture number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs3UsesAuditIncludeAnchorTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs3UsesAuditIncludeAnchorTest.T1UsesAuditIncludeAnchorCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UsesAuditIncludeAnchorCheck', ['V the fixture index was built',
    'LINT include entry: exactly one finding in MvHost.pas',
    'LINT include entry anchored at the {$I} directive (line 6, col 1)',
    'LINT control: inline entry keeps its own coordinates (line 6, col 13)',
    'VERB include entry: uses-audit reports line 6',
    'VERB control: inline entry reports its own line 6']);
  TDUnitX.RegisterTestFixture(TDLT4bs3UsesAuditIncludeAnchorTest);

end.