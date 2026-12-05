unit DLT.T3s2.LintBugs;

/// <summary>Twin of run_v163_lint_bugs.ps1 (1.63 lane LINT-BUGS B4 / B5, fixture tests\fixtures\v163\LINTBUGS): value-param-assigned and missing-const-param on by-value RECORD params, review-marker-unused on a `///` doc-comment line with a trailing dl:ok; a fixture line that must report carries "// FIRE &lt;rule&gt;", every other line stays silent for that rule.</summary>
/// <remarks>Same 13 checks as the runner (3 rules x controls / per-FIRE-line fires / silent elsewhere, the lint verb on Marker.pas, the used marker on a /// line -> 13 tests). The runner's loop `foreach ($w in $want)` has one Check per FIRE line; the twin registers those names from the fixture as it stands and its "firing controls" test also fails when the fixture's FIRE lines differ from the registered ones (a new FIRE line would otherwise get no test). The engine (index, lint-all, lint) is SPAWNED. Category t3s2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_lint_bugs.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s2')]
  TDLT3s2LintBugsTest = class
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
    procedure T1LintBugsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T3s2.Common;

const
  Rules: array[0..2] of string = ('value-param-assigned', 'missing-const-param', 'review-marker-unused');
  /// <summary>The FIRE keys of the fixture as registered (the runner's per-line checks).</summary>
  Registered: array[0..2] of string = ('RecParams.pas:37 value-param-assigned|RecParams.pas:42 value-param-assigned', 'RecParams.pas:77 missing-const-param|RecParams.pas:82 missing-const-param', 'Marker.pas:7 review-marker-unused');

procedure TDLT3s2LintBugsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s2lintbugs');
  try
    Fx.CopyFixture('tests\fixtures\v163\LINTBUGS', 'src');
    var Cfg: string:= Fx.P('cfg.json');
    Fx.Put('cfg.json', '{ "enabled": ["value-param-assigned", "missing-const-param", "todo-comment"] }');
    var Db: string:= Fx.P('p.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);

    for var R: Integer:= 0 to High(Rules) do
    begin
      var Want: TArray<string>:= TTwinKit.Wanted(Fx.P('src'), Rules[R]);
      var Got: TArray<string>:= TT3s2.FireKeys(Fx, Db, Cfg, Rules[R]);
      var Reg: TArray<string>:= Registered[R].Split(['|']);
      FRec.Add(Rules[R] + ' has firing controls', (Length(Want) >= 1) and (TTwinKit.Join(Want) = TTwinKit.Join(Reg)), 'want=' + TTwinKit.Join(Want) + ' registered=' + TTwinKit.Join(Reg));
      for var W: string in Reg do
        FRec.Add('fires ' + W, TTwinKit.Has(Got, W), 'got=' + TTwinKit.Join(Got));
      var Extra: TArray<string>:= TTwinKit.Minus(Got, Want);
      FRec.Add(Rules[R] + ' is silent elsewhere', Length(Extra) = 0, TTwinKit.Join(Extra));
    end;
    // the per-file verb must agree for the marker rule
    var File1: TArray<string>:= TTwinKit.Keys(TT3.Finds(Fx, ['lint', Fx.P('src\Marker.pas'), '--db', Db, '--config', Cfg, '--rule', 'review-marker-unused']));
    FRec.Add('lint verb reports the dead marker on the /// line', TTwinKit.Has(File1, 'Marker.pas:7 review-marker-unused'), TTwinKit.Join(File1));
    // positive control for the used-marker twin: todo-comment really fires, and the marker silences it
    var Todo: TArray<string>:= TT3s2.FireKeys(Fx, Db, Cfg, 'todo-comment');
    var OnMarker: Integer:= 0;
    for var K: string in Todo do
      if K.StartsWith('Marker.pas:') and K.EndsWith(' todo-comment') then
        Inc(OnMarker);
    FRec.Add('used marker on a /// line suppresses its finding', OnMarker = 0, TTwinKit.Join(Todo));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s2LintBugsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s2LintBugsTest.T1LintBugsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LintBugsCheck', ['value-param-assigned has firing controls', 'fires RecParams.pas:37 value-param-assigned', 'fires RecParams.pas:42 value-param-assigned',
    'value-param-assigned is silent elsewhere', 'missing-const-param has firing controls', 'fires RecParams.pas:77 missing-const-param', 'fires RecParams.pas:82 missing-const-param',
    'missing-const-param is silent elsewhere', 'review-marker-unused has firing controls', 'fires Marker.pas:7 review-marker-unused', 'review-marker-unused is silent elsewhere',
    'lint verb reports the dead marker on the /// line', 'used marker on a /// line suppresses its finding']);
  TDUnitX.RegisterTestFixture(TDLT3s2LintBugsTest);

end.
