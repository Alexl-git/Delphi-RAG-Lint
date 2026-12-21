unit DLT.V210n41.Rules;

/// <summary>2.1 N41: secret-value-in-config-file (a secret-named key with a plain-text value in a configuration file) and
/// secret-read-not-decrypted (a secret-named key read from a file in a unit that calls no decryption), both OFF by default.</summary>
/// <remarks>
/// <para>Positive controls: the marked lines of tests\fixtures\v210\n41\config (secrets.ini 3, 7, 12; secrets.json 3, 8, 9;
/// Leaky.dproj 3, 6), the app.ini of the project folder under lint-all, and the // FIRE lines of src\SrcSecrets.pas.
/// Negative controls inside the same files: an empty value, a placeholder (angle brackets, ${..}, %..%, changeme), an
/// encrypted value (enc:, ENC(..)), a key that only contains the word (PasswordChar, ShowPassword), a commented line,
/// prose, a write, a non-literal key; and SrcDecrypted.pas, the same read as a fire line plus one Decrypt call, is silent.
/// The rules are named by `--enable`; OFF without it. Category v210n41.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Both N41 rules through the CLI.</summary>
  [TestFixture]
  [Category('v210n41')]
  TDLTV210N41RulesTest = class
  strict private
    FWork: string;
    function Lines(const pRule, pPath: string; pEnable: Boolean = True): string;
  public
    /// <summary>Creates the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>secret-value-in-config-file reports exactly the plain-text secret lines of one config file.</summary>
    /// <param name="pFile">File name under tests\fixtures\v210\n41\config.</param>
    /// <param name="pLines">Expected lines, comma-terminated.</param>
    [Test]
    [TestCase('Ini', 'secrets.ini;3,7,12,', ';')]
    [TestCase('Json', 'secrets.json;3,8,9,', ';')]
    [TestCase('Dproj', 'Leaky.dproj;3,6,', ';')]
    procedure C1_ConfigFileLines(const pFile, pLines: string);
    /// <summary>The finding is a security warning, names the key and never repeats the value.</summary>
    [Test] procedure C2_MessageNamesKeyNotValue;
    /// <summary>Both rules are OFF by default: the same files report nothing without --enable (control: with it they do).</summary>
    [Test] procedure C3_OffByDefault;
    /// <summary>lint-all reads the config files beside the project's sources: app.ini line 3.</summary>
    [Test] procedure C4_LintAllScansProjectFolder;
    /// <summary>secret-read-not-decrypted reports exactly the FIRE lines of SrcSecrets.pas.</summary>
    [Test] procedure S1_SourceFiresOnMarkedLines;
    /// <summary>The same read in a unit that calls Decrypt is silent.</summary>
    [Test] procedure S2_DecryptedUnitSilent;
    /// <summary>Control: SrcSecrets.pas has FIRE lines and more unmarked code lines, so S1 can fail both ways.</summary>
    [Test] procedure S3_FixtureHasBothControls;
    /// <summary>Both rules are in rules --json as OFF, category security, with a CWE-798 row in compliance.json.</summary>
    [Test] procedure K1_Catalog;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  FIX = 'tests\fixtures\v210\n41\';
  RULE_CFG = 'secret-value-in-config-file';
  RULE_SRC = 'secret-read-not-decrypted';
  FIRE_MARK = '// FIRE';
  PASSWORD_LINE = 3; { secrets.ini: Password=Tr0ub4dor }

function TDLTV210N41RulesTest.Lines(const pRule, pPath: string; pEnable: Boolean): string;
begin
  var Args: TArray<string>:= ['lint', '--json', '--rules-dir', TDLPaths.Repo('rules'), pPath];
  if pEnable then
    Args:= Args + ['--enable', pRule];
  var Doc: TDLFindings:= TDLJson.Findings(TDLEngine.Run(Args, FWork).StdOut);
  Result:= '';
  for var F: TDLFinding in Doc.Items do
    if F.Rule = pRule then
      Result:= Result + IntToStr(F.StartLine) + ',';
end;

procedure TDLTV210N41RulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('n41');
end;

procedure TDLTV210N41RulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

// positive-control: secret-value-in-config-file
procedure TDLTV210N41RulesTest.C1_ConfigFileLines(const pFile, pLines: string);
begin
  Assert.AreEqual(pLines, Lines(RULE_CFG, TDLPaths.Repo(FIX + 'config\' + pFile)), pFile);
end;

procedure TDLTV210N41RulesTest.C2_MessageNamesKeyNotValue;
begin
  var Doc: TDLFindings:= TDLJson.Findings(TDLEngine.Run(['lint', '--json', '--rules-dir', TDLPaths.Repo('rules'),
    '--enable', RULE_CFG, TDLPaths.Repo(FIX + 'config\secrets.ini')], FWork).StdOut);
  var Hit: Boolean:= False;
  for var F: TDLFinding in Doc.Items do
    if (F.Rule = RULE_CFG) and (F.StartLine = PASSWORD_LINE) then
    begin
      Hit:= True;
      Assert.AreEqual('warning', F.Severity, 'severity');
      Assert.IsTrue(F.Message.Contains('Password'), 'names the key: ' + F.Message);
      Assert.IsTrue(F.Message.Contains('CWE-798'), 'names CWE-798: ' + F.Message);
      Assert.IsFalse(F.Message.Contains('Tr0ub4dor'), 'never repeats the value: ' + F.Message);
    end;
  Assert.IsTrue(Hit, 'a finding on secrets.ini line 3');
end;

// positive-control: secret-read-not-decrypted
procedure TDLTV210N41RulesTest.C3_OffByDefault;
begin
  Assert.AreEqual('', Lines(RULE_CFG, TDLPaths.Repo(FIX + 'config\secrets.ini'), False), 'config rule without --enable');
  Assert.AreEqual('', Lines(RULE_SRC, TDLPaths.Repo(FIX + 'src\SrcSecrets.pas'), False), 'source rule without --enable');
  Assert.AreNotEqual('', Lines(RULE_CFG, TDLPaths.Repo(FIX + 'config\secrets.ini')), 'control: with --enable it fires');
end;

procedure TDLTV210N41RulesTest.C4_LintAllScansProjectFolder;
begin
  var Proj: string:= TPath.Combine(FWork, 'proj');
  TDirectory.Copy(TDLPaths.Repo(FIX + 'proj'), Proj);
  var Db: string:= TPath.Combine(FWork, 'proj.sqlite');
  TDLEngine.Run(['index', Proj, '--db', Db], FWork);
  var Doc: TDLFindings:= TDLJson.Findings(TDLEngine.Run(['lint-all', '--db', Db, '--json', '--quiet', '--rules-dir',
    TDLPaths.Repo('rules'), '--enable', RULE_CFG], FWork).StdOut);
  Assert.AreEqual(1, Doc.CountOf(RULE_CFG), 'findings of ' + RULE_CFG + ': ' + Doc.Summary);
  for var F: TDLFinding in Doc.Items do
    if F.Rule = RULE_CFG then
    begin
      Assert.IsTrue(F.FilePath.EndsWith('app.ini', True), 'file: ' + F.FilePath);
      Assert.AreEqual(PASSWORD_LINE, F.StartLine, 'line');
    end;
end;

procedure TDLTV210N41RulesTest.S1_SourceFiresOnMarkedLines;
begin
  var Expect: string:= '';
  var Src: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIX + 'src\SrcSecrets.pas'));
  for var I: Integer:= 0 to High(Src) do
    if Src[I].Contains(FIRE_MARK) then
      Expect:= Expect + IntToStr(I + 1) + ',';
  Assert.AreEqual(Expect, Lines(RULE_SRC, TDLPaths.Repo(FIX + 'src\SrcSecrets.pas')), 'finding lines vs FIRE lines');
end;

procedure TDLTV210N41RulesTest.S2_DecryptedUnitSilent;
begin
  Assert.AreEqual('', Lines(RULE_SRC, TDLPaths.Repo(FIX + 'src\SrcDecrypted.pas')), 'a Decrypt call in the unit');
end;

procedure TDLTV210N41RulesTest.S3_FixtureHasBothControls;
begin
  var Fire: Integer:= 0;
  var Quiet: Integer:= 0;
  for var S: string in TFile.ReadAllLines(TDLPaths.Repo(FIX + 'src\SrcSecrets.pas')) do
    if S.Contains(FIRE_MARK) then
      Inc(Fire)
    else if S.Trim <> '' then
      Inc(Quiet);
  Assert.IsTrue(Fire > 0, 'FIRE lines (positive control)');
  Assert.IsTrue(Quiet > Fire, 'unmarked code lines (negative control)');
end;

procedure TDLTV210N41RulesTest.K1_Catalog;
begin
  var Cat: TJSONObject:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json', '--rules-dir',
    TDLPaths.Repo('rules')], FWork).StdOut) as TJSONObject;
  var Comp: TJSONObject:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo('rules\compliance.json'))) as TJSONObject;
  try
    Assert.IsNotNull(Cat, 'rules --json parsed');
    for var Id: string in [RULE_CFG, RULE_SRC] do
    begin
      var Hit: TJSONObject:= nil;
      for var R: TJSONValue in (Cat.GetValue('rules') as TJSONArray) do
        if (R as TJSONObject).GetValue<string>('id') = Id then
          Hit:= R as TJSONObject;
      Assert.IsNotNull(Hit, Id + ' is in rules --json');
      Assert.AreEqual('security', Hit.GetValue<string>('category'), Id + ' category');
      Assert.IsFalse(Hit.GetValue<Boolean>('default_enabled'), Id + ' OFF by default');
      Assert.IsNotNull(Comp.GetValue(Id), Id + ' has a compliance row');
    end;
  finally
    Comp.Free;
    Cat.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV210N41RulesTest);

end.
