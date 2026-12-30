unit DLT.V171ruleson.DefaultsOn;

/// <summary>Owner ruling 2026-12-20: consecutive-declaration-section, empty-declaration-section and
/// legacy-initialization-section report with no --enable (severity hint); uses-not-alphabetical stays OFF. The first is OFF since 2.12, the
/// second since 2.13.</summary>
/// <remarks>One scratch unit holds a second `var`, an empty `private` section and a `begin .. end.` unit ending; a
/// plain `lint` reports the last one. uses-not-alphabetical is checked on the UsesSlip fixture (a slip in a sorted
/// unit): silent without --enable, one finding with --enable (positive control, so a silent run is not a dead rule).
/// The catalogue rows (default_enabled, default_severity) are checked through `rules --json`. Category v171ruleson.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Plain lint reports the three rules; the OFF rule stays silent.</summary>
  [TestFixture]
  [Category('v171ruleson')]
  TDLV171DefaultsOnTest = class
  strict private
    FDir: string;
    function Count(const pFile: string; const pExtra: array of string; const pRule: string): Integer;
    function CatalogueRow(const pRule: string; out pEnabled: Boolean; out pSeverity: string): Boolean;
  public
    /// <summary>Writes the scratch unit and an empty lint config.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A plain lint does not report consecutive-declaration-section since 2.12; with --profile style it does, once.</summary>
    [Test] procedure ConsecutiveFiresWithTheProfile;
    /// <summary>A plain lint does not report empty-declaration-section since 2.13; with --enable it does, once.</summary>
    [Test] procedure EmptyFiresWithEnable;
    /// <summary>A plain lint reports legacy-initialization-section once.</summary>
    [Test] procedure LegacyInitFiresWithoutEnable;
    /// <summary>uses-not-alphabetical is silent without --enable and fires once with it (positive control).</summary>
    [Test] procedure UsesNotAlphabeticalStaysOff;
    /// <summary>The catalogue rows say default_enabled=true and default_severity=hint for two rules, false for the two OFF ones.</summary>
    [Test] procedure CatalogueRowsMatch;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Process,
  DLT.Engine;

const
  RULE_CONS = 'consecutive-declaration-section';
  RULE_EMPTY = 'empty-declaration-section';
  RULE_LEGACY = 'legacy-initialization-section';
  RULE_USES = 'uses-not-alphabetical';
  SLIP_FIXTURE = 'tests\fixtures\v167\rcf3\UsesSlip.pas';
  UNIT_TEXT = 'unit DefOn;' + #13#10 + #13#10 + 'interface' + #13#10 + #13#10 + 'var' + #13#10 + '  FA: Integer;' + #13#10 +
    'var' + #13#10 + '  FB: Integer;' + #13#10 + #13#10 + 'type' + #13#10 + '  TDefOn = class' + #13#10 + '  private' + #13#10 +
    '  public' + #13#10 + '    procedure Run;' + #13#10 + '  end;' + #13#10 + #13#10 + 'implementation' + #13#10 + #13#10 +
    'procedure TDefOn.Run;' + #13#10 + 'begin' + #13#10 + '  FA:= FB;' + #13#10 + 'end;' + #13#10 + #13#10 + 'begin' + #13#10 +
    '  FA:= 1;' + #13#10 + 'end.' + #13#10;

procedure TDLV171DefaultsOnTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v171ruleson');
  TFile.WriteAllText(TPath.Combine(FDir, 'DefOn.pas'), UNIT_TEXT, TEncoding.ASCII);
  TFile.Copy(TDLPaths.Repo(SLIP_FIXTURE), TPath.Combine(FDir, 'UsesSlip.pas'));
  TFile.WriteAllText(TPath.Combine(FDir, 'empty.json'), '{}', TEncoding.ASCII);
end;

procedure TDLV171DefaultsOnTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV171DefaultsOnTest.Count(const pFile: string; const pExtra: array of string; const pRule: string): Integer;
begin
  Result:= 0;
  var LArgs: TArray<string>:= ['lint', TPath.Combine(FDir, pFile), '--json', '--config', TPath.Combine(FDir, 'empty.json')];
  for var LA: string in pExtra do LArgs:= LArgs + [LA];
  var R: TDLRunResult:= TDLEngine.Run(LArgs, FDir);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Assert.IsTrue(LRoot is TJSONArray, 'lint gave no JSON array; stderr: ' + R.StdErr);
    for var LItem: TJSONValue in TJSONArray(LRoot) do
      if LItem.GetValue<string>('rule', '') = pRule then Inc(Result);
  finally
    LRoot.Free;
  end;
end;

function TDLV171DefaultsOnTest.CatalogueRow(const pRule: string; out pEnabled: Boolean; out pSeverity: string): Boolean;
begin
  Result:= False;
  pEnabled:= False;
  pSeverity:= '';
  var R: TDLRunResult:= TDLEngine.Run(['rules', '--json'], FDir);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Assert.IsTrue(LRoot is TJSONObject, 'rules --json gave no object; stderr: ' + R.StdErr);
    for var LItem: TJSONValue in (LRoot.GetValue<TJSONArray>('rules')) do
      if LItem.GetValue<string>('id', '') = pRule then
      begin
        pEnabled:= LItem.GetValue<Boolean>('default_enabled', False);
        pSeverity:= LItem.GetValue<string>('default_severity', '');
        Exit(True);
      end;
  finally
    LRoot.Free;
  end;
end;

procedure TDLV171DefaultsOnTest.ConsecutiveFiresWithTheProfile;
begin
  TDLProcess.PlainDefaults:= True;
  try
    Assert.AreEqual(0, Count('DefOn.pas', [], RULE_CONS), 'OFF: silent without --enable');
    Assert.AreEqual(1, Count('DefOn.pas', ['--profile', 'style'], RULE_CONS), 'second var section');
  finally
    TDLProcess.PlainDefaults:= False;
  end;
end;

procedure TDLV171DefaultsOnTest.EmptyFiresWithEnable;
begin
  TDLProcess.PlainDefaults:= True;
  try
    Assert.AreEqual(0, Count('DefOn.pas', [], RULE_EMPTY), 'OFF: silent without --enable');
    Assert.AreEqual(1, Count('DefOn.pas', ['--enable', RULE_EMPTY], RULE_EMPTY), 'empty private section');
  finally
    TDLProcess.PlainDefaults:= False;
  end;
end;

procedure TDLV171DefaultsOnTest.LegacyInitFiresWithoutEnable;
begin
  Assert.AreEqual(1, Count('DefOn.pas', [], RULE_LEGACY), 'begin .. end. unit ending');
end;

procedure TDLV171DefaultsOnTest.UsesNotAlphabeticalStaysOff;
begin
  Assert.AreEqual(0, Count('UsesSlip.pas', [], RULE_USES), 'OFF: silent without --enable');
  Assert.AreEqual(1, Count('UsesSlip.pas', ['--enable', RULE_USES], RULE_USES), 'positive control: fires with --enable');
end;

procedure TDLV171DefaultsOnTest.CatalogueRowsMatch;
begin
  var LOn: Boolean;
  var LSev: string;
  for var LId: string in [RULE_LEGACY] do
  begin
    Assert.IsTrue(CatalogueRow(LId, LOn, LSev), LId + ' missing from the catalogue');
    Assert.IsTrue(LOn, LId + ' default_enabled');
    Assert.AreEqual('hint', LSev, LId + ' default_severity');
  end;
  for var LId: string in [RULE_CONS, RULE_EMPTY, RULE_USES] do
  begin
    Assert.IsTrue(CatalogueRow(LId, LOn, LSev), LId + ' missing from the catalogue');
    Assert.IsFalse(LOn, LId + ' default_enabled');
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171DefaultsOnTest);

end.