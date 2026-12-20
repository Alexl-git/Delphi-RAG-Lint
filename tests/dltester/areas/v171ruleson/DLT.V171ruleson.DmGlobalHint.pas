unit DLT.V171ruleson.DmGlobalHint;

/// <summary>datamodule-form-global is ON by default with severity hint (owner ruling 2026-12-20, was warning).</summary>
/// <remarks>Fixture tests\fixtures\v167\DATAMOD2 indexed once. A plain lint-all reports the rule at severity hint.
/// Exit codes: with no --fail-on a surviving finding exits 1 whatever its severity (unchanged); --fail-on warning no
/// longer fails on it (the finding ranks below warning); --fail-on hint still does. Run with --rule so no other rule's
/// finding decides the exit code. Category v171ruleson.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Severity and exit-code effect of the datamodule-form-global change.</summary>
  [TestFixture]
  [Category('v171ruleson')]
  TDLV171DmGlobalHintTest = class
  strict private
    FDir: string;
    FDb: string;
    FCfg: string;
    function LintAll(const pExtra: array of string; out pFinds: string): Integer;
  public
    /// <summary>Indexes a scratch copy of the fixture.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A plain lint-all (no --rule, no --enable) reports exactly one finding of the rule, severity hint.</summary>
    [Test] procedure PlainLintAllReportsAHint;
    /// <summary>The catalogue row is default_enabled=true, default_severity=hint.</summary>
    [Test] procedure CatalogueRowIsHint;
    /// <summary>No --fail-on: exit 1 (a finding survived), as before.</summary>
    [Test] procedure DefaultExitStaysOne;
    /// <summary>--fail-on warning: exit 0, the finding is below the threshold.</summary>
    [Test] procedure FailOnWarningNoLongerFails;
    /// <summary>--fail-on hint: exit 1 (positive control).</summary>
    [Test] procedure FailOnHintStillFails;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Engine;

const
  RULE = 'datamodule-form-global';
  FIXTURE = 'tests\fixtures\v167\DATAMOD2';

procedure TDLV171DmGlobalHintTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v171dmglobal');
  var LSrc: string:= TPath.Combine(FDir, 'src');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), LSrc);
  FCfg:= TPath.Combine(FDir, 'empty.json');
  TFile.WriteAllText(FCfg, '{}', TEncoding.ASCII);
  FDb:= TPath.Combine(FDir, 'dm.sqlite');
  TDLEngine.Run(['index', LSrc, '--db', FDb], FDir);
end;

procedure TDLV171DmGlobalHintTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV171DmGlobalHintTest.LintAll(const pExtra: array of string; out pFinds: string): Integer;
begin
  var LArgs: TArray<string>:= ['lint-all', '--db', FDb, '--library-db', 'none', '--config', FCfg, '--json', '--quiet'];
  for var LA: string in pExtra do LArgs:= LArgs + [LA];
  var R: TDLRunResult:= TDLEngine.Run(LArgs, FDir);
  pFinds:= R.StdOut;
  Result:= R.ExitCode;
end;

procedure TDLV171DmGlobalHintTest.PlainLintAllReportsAHint;
begin
  var LJson: string;
  LintAll([], LJson);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(LJson);
  try
    Assert.IsTrue(LRoot is TJSONArray, 'lint-all gave no JSON array');
    var LCount: Integer:= 0;
    for var LItem: TJSONValue in TJSONArray(LRoot) do
      if LItem.GetValue<string>('rule', '') = RULE then
      begin
        Inc(LCount);
        Assert.AreEqual('hint', LItem.GetValue<string>('severity', ''), 'severity');
      end;
    Assert.AreEqual(1, LCount, 'one finding without --enable');
  finally
    LRoot.Free;
  end;
end;

procedure TDLV171DmGlobalHintTest.CatalogueRowIsHint;
begin
  var R: TDLRunResult:= TDLEngine.Run(['rules', '--json'], FDir);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Assert.IsTrue(LRoot is TJSONObject, 'rules --json gave no object');
    var LSeen: Boolean:= False;
    for var LItem: TJSONValue in LRoot.GetValue<TJSONArray>('rules') do
      if LItem.GetValue<string>('id', '') = RULE then
      begin
        LSeen:= True;
        Assert.IsTrue(LItem.GetValue<Boolean>('default_enabled', False), 'default_enabled');
        Assert.AreEqual('hint', LItem.GetValue<string>('default_severity', ''), 'default_severity');
      end;
    Assert.IsTrue(LSeen, RULE + ' missing from the catalogue');
  finally
    LRoot.Free;
  end;
end;

procedure TDLV171DmGlobalHintTest.DefaultExitStaysOne;
begin
  var LJson: string;
  Assert.AreEqual(1, LintAll(['--rule', RULE], LJson), 'no --fail-on');
end;

procedure TDLV171DmGlobalHintTest.FailOnWarningNoLongerFails;
begin
  var LJson: string;
  Assert.AreEqual(0, LintAll(['--rule', RULE, '--fail-on', 'warning'], LJson), '--fail-on warning');
end;

procedure TDLV171DmGlobalHintTest.FailOnHintStillFails;
begin
  var LJson: string;
  Assert.AreEqual(1, LintAll(['--rule', RULE, '--fail-on', 'hint'], LJson), '--fail-on hint');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171DmGlobalHintTest);

end.