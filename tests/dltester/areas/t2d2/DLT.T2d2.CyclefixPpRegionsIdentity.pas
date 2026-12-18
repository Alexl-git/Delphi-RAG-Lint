unit DLT.T2d2.CyclefixPpRegionsIdentity;

/// <summary>`cycles --plan` reads a conditional region's shape from the index's pp_regions rows by default and
/// from the brace scan when DRAGLINT_CYCLES_PP=scan; on seven variants of the guardeduses fixture the plan on
/// stdout is identical between the two paths, each path names itself on stderr, and a default run prints no trace.</summary>
/// <remarks>Twin of tests\autotest\run_cyclefix_pp_regions_identity.ps1, check for check (4 checks x 7 variants = 28 tests, one per
/// Check line of the runner, same order and names). The optional -BaselineExe / -LegacyExe comparisons of the old runner need a
/// second engine and are not twinned (the runner prints no line for them without those switches).
/// Category t2d2. One engine Run at a time (in-process); the environment variable is restored after each run.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_pp_regions_identity.ps1 twin.</summary>
  [TestFixture]
  [Category('t2d2')]
  TDLT2d2CyclefixPpRegionsIdentityTest = class
  strict private
    FWork: string;
    FSeq: Integer;
    FRec: TC4Rec;
    function RunPlan(const pDproj, pDb, pMode: string): TDLRunResult;
    procedure CheckVariant(const pTag, pFrom, pTo: string);
  public
    /// <summary>Runs the seven variants once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T2d2CyclefixPpRegionsIdentityCheck(const pId: string);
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
  TAGS: array[0..6] of string = ('g', 'n1', 'n2', 'n4', 'm1', 'c1', 'k1');

/// <summary>The four check names of one variant, in the runner's print order.</summary>
function VariantIds(const pTag: string): TArray<string>;
begin
  Result:= ['t-' + pTag + ' the table path ran (stderr names pp_regions for GuA.pas)', 's-' + pTag + ' control: DRAGLINT_CYCLES_PP=scan takes the brace scan',
    'i-' + pTag + ' plan stdout byte-identical: default (table) == scan', 'o-' + pTag + ' the default run prints no trace (stderr names no path)'];
end;

function Ids: TArray<string>;
begin
  Result:= nil;
  for var T: string in TAGS do
    Result:= Result + VariantIds(T);
end;

procedure TDLT2d2CyclefixPpRegionsIdentityTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d2-ppid');
  FRec:= TC4Rec.Create;
  CheckVariant('g', '', '');
  CheckVariant('n1', REGION, '{$IFDEF GU_EXTRA}'#10'  GuB,'#10'{$ELSE}'#10'  System.Classes,'#10'{$ENDIF}');
  CheckVariant('n2', REGION, '{$IFDEF GU_EXTRA}'#10'  GuB,'#10'  System.Classes,'#10'{$ENDIF}');
  CheckVariant('n4', '  Result := UpperCase(''gu-a'');'#10'end;', '  Result := UpperCase(''gu-a'');'#10'  if Result = '''' then'#10'    GuSay;'#10'end;');
  CheckVariant('m1', 'uses'#10 + REGION + #10'  System.SysUtils;', 'uses'#10'  {$IFDEF GU_EXTRA} GuB, {$ENDIF} System.SysUtils;');
  CheckVariant('c1', REGION, '{$IFDEF GU_EXTRA}'#10'  { extra } GuB,'#10'{$ENDIF}');
  CheckVariant('k1', REGION, '{$IFDEF GU_EXTRA}'#10'{$IFDEF MSWINDOWS}'#10'  GuB,'#10'{$ENDIF}'#10'{$ENDIF}');
end;

procedure TDLT2d2CyclefixPpRegionsIdentityTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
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
  var I: TArray<string>:= VariantIds(pTag);
  Inc(FSeq);
  var Root: string:= TPath.Combine(FWork, pTag + '-' + FSeq.ToString);
  TDirectory.CreateDirectory(Root);
  for var F: string in TDirectory.GetFiles(TFX.Fixture('tests\fixtures\cyclefix\guardeduses')) do
    TFile.Copy(F, TPath.Combine(Root, TPath.GetFileName(F)));
  if pFrom <> '' then
  begin
    var PathA: string:= TPath.Combine(Root, 'GuA.pas');
    var T: string:= TDA.Text(PathA).Replace(#13#10, #10);
    if not T.Contains(pFrom) then
      raise EArgumentException.Create('patch anchor not found: ' + pFrom);
    TDA.Write(PathA, T.Replace(pFrom, pTo));
  end;
  var Dproj: string:= TPath.Combine(Root, 'GuardedUses.dproj');
  var Db: string:= Root + '.sqlite';
  TDA.Run(['index', '--project', Dproj, '--db', Db, '--library-db', 'none'], FWork);
  var PD: TDLRunResult:= RunPlan(Dproj, Db, '');
  var PT: TDLRunResult:= RunPlan(Dproj, Db, 'table');
  var PS: TDLRunResult:= RunPlan(Dproj, Db, 'scan');
  FRec.Add(I[0], TDA.Rx(PT.StdErr, 'case 9 GuA\.pas uses: conditional regions from pp_regions \(table\)'), PT.StdErr);
  FRec.Add(I[1], TDA.Rx(PS.StdErr, 'case 9 GuA\.pas uses: conditional regions from the brace scan') and not TDA.Rx(PS.StdErr, 'pp_regions \(table\)'), PS.StdErr);
  FRec.Add(I[2], (PD.StdOut.Length > 0) and (PD.StdOut = PS.StdOut) and (PT.StdOut = PD.StdOut), PD.StdOut + ' ||| ' + PS.StdOut);
  FRec.Add(I[3], not TDA.Rx(PD.StdErr, 'case 9'), PD.StdErr);
end;

procedure TDLT2d2CyclefixPpRegionsIdentityTest.T2d2CyclefixPpRegionsIdentityCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T2d2CyclefixPpRegionsIdentityCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT2d2CyclefixPpRegionsIdentityTest);

end.