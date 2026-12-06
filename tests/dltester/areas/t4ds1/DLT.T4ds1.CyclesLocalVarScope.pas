unit DLT.T4ds1.CyclesLocalVarScope;

/// <summary>Twin of run_cycles_local_var_scope.ps1: `cycles --plan` must not report a routine's own LOCAL variable as cross-unit coupling (INBOX-cycles-scope-and-local-var-refs); the real coupling RealThing is the positive control.</summary>
/// <remarks>All 5 checks (1:1). Fixture tests\autotest\fixtures\cyclescope copied into a scratch folder. Every engine call is a spawned engine (TT3.Go), output merged stdout+stderr as the runner's 2&gt;&amp;1. Category t4ds1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cycles_local_var_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds1')]
  TDLT4ds1CyclesLocalVarScopeTest = class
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
    procedure T1CyclesLocalVarScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

procedure TDLT4ds1CyclesLocalVarScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1cyclescope');
  try
    Fx.CopyFixture('tests\autotest\fixtures\cyclescope', 'src');
    var Db: string:= Fx.P('cyc.sqlite');
    var Idx: string:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]).Both;
    FRec.Add('SANITY: both fixture units indexed with no errors',
      TRegEx.IsMatch(Idx, 'uCycA\.pas\s*->\s*\d+ symbols, \d+ refs, 0 errors') and TRegEx.IsMatch(Idx, 'uCycB\.pas\s*->\s*\d+ symbols, \d+ refs, 0 errors'), Idx);
    var Plan: string:= TT3.Go(Fx, ['cycles', '--plan', '--library-db', 'none', '--db', Db]).Both;
    FRec.Add('SANITY: the cycle is detected and is implementation-only', Plan.Contains('implementation-only'), Plan);
    FRec.Add('SANITY: the "Why it cycles" section was produced', Plan.Contains('Why it cycles'), Plan);
    FRec.Add('POSITIVE CONTROL: RealThing IS still reported as real coupling', TRegEx.IsMatch(Plan, '`RealThing`\s*\[procedure\]\s*->\s*declared in\s*`ucycb`'), Plan);
    FRec.Add('SharedName (a routine LOCAL) is NOT reported as coupling to ucycb', not Plan.Contains('`SharedName`'), Plan);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds1CyclesLocalVarScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1CyclesLocalVarScopeTest.T1CyclesLocalVarScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CyclesLocalVarScopeCheck', ['SANITY: both fixture units indexed with no errors', 'SANITY: the cycle is detected and is implementation-only',
    'SANITY: the "Why it cycles" section was produced', 'POSITIVE CONTROL: RealThing IS still reported as real coupling',
    'SharedName (a routine LOCAL) is NOT reported as coupling to ucycb']);
  TDUnitX.RegisterTestFixture(TDLT4ds1CyclesLocalVarScopeTest);

end.
