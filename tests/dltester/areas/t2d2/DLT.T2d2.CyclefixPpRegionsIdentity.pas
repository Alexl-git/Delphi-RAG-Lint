unit DLT.T2d2.CyclefixPpRegionsIdentity;

/// <summary>`cycles --plan` reads a conditional region's shape from the index's pp_regions rows by default and
/// from the brace scan when DRAGLINT_CYCLES_PP=scan; on seven variants of the guardeduses fixture the plan on
/// stdout is identical between the two paths, each path names itself on stderr, and a default run prints no trace.</summary>
/// <remarks>Twin of tests\autotest\run_cyclefix_pp_regions_identity.ps1 (4 checks x 7 variants -> 7 tests).
/// The optional -BaselineExe / -LegacyExe comparisons of the old runner need a second engine and are not twinned.
/// Category t2d2. One engine Run at a time (in-process); the environment variable is restored after each run.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>run_cyclefix_pp_regions_identity.ps1 twin.</summary>
  [TestFixture]
  [Category('t2d2')]
  TDLT2d2CyclefixPpRegionsIdentityTest = class
  strict private
    FWork: string;
    FSeq: Integer;
    function RunPlan(const pDproj, pDb, pMode: string): TDLRunResult;
    procedure CheckVariant(const pTag, pFrom, pTo: string);
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>g: the case-9 shape.</summary>
    [Test] procedure V_g;
    /// <summary>n1: an ELSE branch.</summary>
    [Test] procedure V_n1;
    /// <summary>n2: an entry that stays.</summary>
    [Test] procedure V_n2;
    /// <summary>n4: the guarded entry moves.</summary>
    [Test] procedure V_n4;
    /// <summary>m1: the region sits mid-line.</summary>
    [Test] procedure V_m1;
    /// <summary>c1: a comment inside the region.</summary>
    [Test] procedure V_c1;
    /// <summary>k1: a region nested in the region.</summary>
    [Test] procedure V_k1;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.FX,
  DLT.WorkDir,
  DLT.T2d1.Common;

const
  REGION = '{$IFDEF GU_EXTRA}'#10'  GuB,'#10'{$ENDIF}';

procedure TDLT2d2CyclefixPpRegionsIdentityTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d2-ppid');
end;

procedure TDLT2d2CyclefixPpRegionsIdentityTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLT2d2CyclefixPpRegionsIdentityTest.RunPlan(const pDproj, pDb, pMode: string): TDLRunResult;
begin
  if pMode <> '' then
    SetEnvironmentVariable('DRAGLINT_CYCLES_PP', PChar(pMode))
  else
    SetEnvironmentVariable('DRAGLINT_CYCLES_PP', nil);
  try
    Result:= TDA.Run(['cycles', '--plan', '--project', pDproj, '--db', pDb, '--library-db', 'none'], FWork);
  finally
    SetEnvironmentVariable('DRAGLINT_CYCLES_PP', nil);
  end;
end;

procedure TDLT2d2CyclefixPpRegionsIdentityTest.CheckVariant(const pTag, pFrom, pTo: string);
begin
  Inc(FSeq);
  var Root: string:= TPath.Combine(FWork, pTag + '-' + FSeq.ToString);
  TDirectory.CreateDirectory(Root);
  for var F: string in TDirectory.GetFiles(TFX.Fixture('tests\fixtures\cyclefix\guardeduses')) do
    TFile.Copy(F, TPath.Combine(Root, TPath.GetFileName(F)));
  if pFrom <> '' then
  begin
    var PathA: string:= TPath.Combine(Root, 'GuA.pas');
    var T: string:= TDA.Text(PathA).Replace(#13#10, #10);
    Assert.IsTrue(T.Contains(pFrom), 'patch anchor not found: ' + pFrom);
    TDA.Write(PathA, T.Replace(pFrom, pTo));
  end;
  var Dproj: string:= TPath.Combine(Root, 'GuardedUses.dproj');
  var Db: string:= Root + '.sqlite';
  TDA.Run(['index', '--project', Dproj, '--db', Db, '--library-db', 'none'], FWork);
  var PD: TDLRunResult:= RunPlan(Dproj, Db, '');
  var PT: TDLRunResult:= RunPlan(Dproj, Db, 'table');
  var PS: TDLRunResult:= RunPlan(Dproj, Db, 'scan');
  Assert.IsTrue(TDA.Rx(PT.StdErr, 'case 9 GuA\.pas uses: conditional regions from pp_regions \(table\)'), 't-' + pTag + ' table path ran: ' + PT.StdErr);
  Assert.IsTrue(TDA.Rx(PS.StdErr, 'case 9 GuA\.pas uses: conditional regions from the brace scan') and
    not TDA.Rx(PS.StdErr, 'pp_regions \(table\)'), 's-' + pTag + ' scan path ran: ' + PS.StdErr);
  Assert.IsTrue((PD.StdOut.Length > 0) and (PD.StdOut = PS.StdOut) and (PT.StdOut = PD.StdOut),
    'i-' + pTag + ' plan identical default == table == scan: ' + PD.StdOut + ' ||| ' + PS.StdOut);
  Assert.IsFalse(TDA.Rx(PD.StdErr, 'case 9'), 'o-' + pTag + ' default run prints no trace: ' + PD.StdErr);
end;

procedure TDLT2d2CyclefixPpRegionsIdentityTest.V_g;
begin
  CheckVariant('g', '', '');
end;

procedure TDLT2d2CyclefixPpRegionsIdentityTest.V_n1;
begin
  CheckVariant('n1', REGION, '{$IFDEF GU_EXTRA}'#10'  GuB,'#10'{$ELSE}'#10'  System.Classes,'#10'{$ENDIF}');
end;

procedure TDLT2d2CyclefixPpRegionsIdentityTest.V_n2;
begin
  CheckVariant('n2', REGION, '{$IFDEF GU_EXTRA}'#10'  GuB,'#10'  System.Classes,'#10'{$ENDIF}');
end;

procedure TDLT2d2CyclefixPpRegionsIdentityTest.V_n4;
begin
  CheckVariant('n4', '  Result := UpperCase(''gu-a'');'#10'end;', '  Result := UpperCase(''gu-a'');'#10'  if Result = '''' then'#10'    GuSay;'#10'end;');
end;

procedure TDLT2d2CyclefixPpRegionsIdentityTest.V_m1;
begin
  CheckVariant('m1', 'uses'#10 + REGION + #10'  System.SysUtils;', 'uses'#10'  {$IFDEF GU_EXTRA} GuB, {$ENDIF} System.SysUtils;');
end;

procedure TDLT2d2CyclefixPpRegionsIdentityTest.V_c1;
begin
  CheckVariant('c1', REGION, '{$IFDEF GU_EXTRA}'#10'  { extra } GuB,'#10'{$ENDIF}');
end;

procedure TDLT2d2CyclefixPpRegionsIdentityTest.V_k1;
begin
  CheckVariant('k1', REGION, '{$IFDEF GU_EXTRA}'#10'{$IFDEF MSWINDOWS}'#10'  GuB,'#10'{$ENDIF}'#10'{$ENDIF}');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d2CyclefixPpRegionsIdentityTest);

end.
