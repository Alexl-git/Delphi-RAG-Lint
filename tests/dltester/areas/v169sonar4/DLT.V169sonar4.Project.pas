unit DLT.V169sonar4.Project;

/// <summary>1.69 SONAR-4: SQ-4 secret-in-config-file (secret-shaped values in .ini / .json / .dproj / .env / .cfg /
/// .config files, `lint` per file and lint-all over the project's folders) and G-71 sent-not-handled (a protocol
/// command the project sends and the counterpart index never handles, lint-all --counterpart-db).</summary>
/// <remarks>
/// <para>SQ-4 positive controls: the AWS key id of settings.ini line 3, the GitHub token of appsettings.json line 3 and of
/// Leaky.dproj line 4, and the AWS key id of the project folder's deploy.ini line 3 under lint-all. Negative controls:
/// documentation placeholders (EXAMPLE, a repeated character), a GUID, a base64 hash, a plain `Password=` value (that is
/// hardcoded-credential's, by name) and a whole clean .env file stay silent; a .pas file is not handed to the scanner.</para>
/// <para>G-71 positive control: cmdPurge169 is sent (named in a routine that calls uPipe169.SendCmd) and the counterpart
/// G71Recv never names it -- one finding at its send site. Negative controls: cmdPing169 / cmdSave169 are handled by the
/// counterpart's case; cmdUnused169 is named only outside a sending routine and inside the transport unit; without
/// --counterpart-db the rule reports nothing. Category v169sonar4. Spawned engine (TT3), so the CLI path is tested.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>SQ-4 config-file secrets and G-71 sent-not-handled through the CLI.</summary>
  [TestFixture]
  [Category('v169sonar4')]
  TDLTV169Sonar4ProjectTest = class
  strict private
    FFx: TC4Fx;
    FCfgAll: TArray<TTwinFind>;
    FG71With: TArray<TTwinFind>;
    FG71Without: TArray<TTwinFind>;
    function LintLines(const pFile: string): string;
  public
    /// <summary>Copies the fixtures, indexes the three fixture projects and runs lint-all once per question.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>SQ-4: `lint` on one config file reports exactly the secret-shaped lines.</summary>
    /// <param name="pFile">File under tests\lint\sonar4\config.</param>
    /// <param name="pLines">Expected finding lines, comma-terminated; - = none.</param>
    [Test]
    [TestCase('Ini', 'settings.ini;3,', ';')]
    [TestCase('Json', 'appsettings.json;3,', ';')]
    [TestCase('Dproj', 'Leaky.dproj;4,', ';')]
    [TestCase('CleanEnv', 'clean.env;-', ';')]
    procedure C1_LintConfigFile(const pFile, pLines: string);
    /// <summary>SQ-4: the finding is a security warning naming CWE-798.</summary>
    [Test] procedure C2_SeverityAndMessage;
    /// <summary>SQ-4: lint-all scans the config files beside the project's sources: deploy.ini line 3, nothing in the
    /// placeholder-only appsettings.json.</summary>
    [Test] procedure C3_LintAllScansProjectFolder;
    /// <summary>G-71: with --counterpart-db exactly one finding, cmdPurge169 at its send site.</summary>
    [Test] procedure G1_SentNeverHandled;
    /// <summary>G-71: without --counterpart-db the rule is silent (it cannot tell "never handled" from "elsewhere").</summary>
    [Test] procedure G2_SilentWithoutCounterpart;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

// positive-control: secret-in-config-file
// positive-control: sent-not-handled
const
  RULE_CFG = 'secret-in-config-file';
  RULE_G71 = 'sent-not-handled';
  /// <summary>Line of SendCmd(cmdPurge169) in G71Send\uClient169.pas.</summary>
  PURGE_SEND_LINE = 27;

function OfRule(const pAll: TArray<TTwinFind>; const pRule: string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if F.Rule = pRule then
      Result:= Result + [F];
end;

procedure TDLTV169Sonar4ProjectTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169sonar4');
  TT4s.CopyTop(FFx, 'tests\fixtures\v169\sonar4\Cfg169', 'cfg');
  TT4s.CopyTop(FFx, 'tests\fixtures\v169\sonar4\G71Send', 'send');
  TT4s.CopyTop(FFx, 'tests\fixtures\v169\sonar4\G71Recv', 'recv');
  TT3.Go(FFx, ['index', FFx.P('cfg'), '--db', FFx.P('cfg.sqlite')]);
  TT3.Go(FFx, ['index', FFx.P('send'), '--db', FFx.P('send.sqlite')]);
  TT3.Go(FFx, ['index', FFx.P('recv'), '--db', FFx.P('recv.sqlite')]);
  FCfgAll:= TT3.Finds(FFx, ['lint-all', '--db', FFx.P('cfg.sqlite'), '--quiet']);
  FG71With:= TT3.Finds(FFx, ['lint-all', '--db', FFx.P('send.sqlite'), '--counterpart-db', FFx.P('recv.sqlite'), '--quiet']);
  FG71Without:= TT3.Finds(FFx, ['lint-all', '--db', FFx.P('send.sqlite'), '--quiet']);
end;

procedure TDLTV169Sonar4ProjectTest.TearDownFixture;
begin
  FFx.Free;
end;

function TDLTV169Sonar4ProjectTest.LintLines(const pFile: string): string;
begin
  Result:= '';
  for var F: TTwinFind in OfRule(TT3.Finds(FFx, ['lint', TT4s.Repo('tests\lint\sonar4\config\' + pFile)]), RULE_CFG) do
    Result:= Result + IntToStr(F.Line) + ',';
end;

procedure TDLTV169Sonar4ProjectTest.C1_LintConfigFile(const pFile, pLines: string);
begin
  Assert.AreEqual(if pLines = '-' then '' else pLines, LintLines(pFile), pFile);
end;

procedure TDLTV169Sonar4ProjectTest.C2_SeverityAndMessage;
begin
  var H: TArray<TTwinFind>:= OfRule(TT3.Finds(FFx, ['lint', TT4s.Repo('tests\lint\sonar4\config\settings.ini')]), RULE_CFG);
  Assert.AreEqual(1, Integer(Length(H)), 'one finding in settings.ini');
  Assert.AreEqual('warning', H[0].Severity, 'severity');
  Assert.IsTrue(H[0].Msg.Contains('CWE-798'), 'message names CWE-798: ' + H[0].Msg);
end;

procedure TDLTV169Sonar4ProjectTest.C3_LintAllScansProjectFolder;
begin
  var H: TArray<TTwinFind>:= OfRule(FCfgAll, RULE_CFG);
  Assert.AreEqual(1, Integer(Length(H)), 'findings of ' + RULE_CFG + ' under lint-all');
  Assert.IsTrue(H[0].FileName.EndsWith('deploy.ini', True), 'file: ' + H[0].FileName);
  Assert.AreEqual(3, H[0].Line, 'line');
end;

procedure TDLTV169Sonar4ProjectTest.G1_SentNeverHandled;
begin
  var H: TArray<TTwinFind>:= OfRule(FG71With, RULE_G71);
  Assert.AreEqual(1, Integer(Length(H)), 'findings of ' + RULE_G71 + ' with --counterpart-db');
  Assert.IsTrue(H[0].Msg.Contains('cmdPurge169'), 'names the command: ' + H[0].Msg);
  Assert.IsTrue(H[0].FileName.EndsWith('uClient169.pas', True), 'at the send site: ' + H[0].FileName);
  Assert.AreEqual(PURGE_SEND_LINE, H[0].Line, 'line of SendCmd(cmdPurge169)');
end;

procedure TDLTV169Sonar4ProjectTest.G2_SilentWithoutCounterpart;
begin
  Assert.AreEqual(0, Integer(Length(OfRule(FG71Without, RULE_G71))), 'no --counterpart-db, no finding');
  Assert.IsTrue(Length(FG71Without) > 0, 'control: the run itself produced findings, so 0 is not a dead run');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV169Sonar4ProjectTest);

end.
