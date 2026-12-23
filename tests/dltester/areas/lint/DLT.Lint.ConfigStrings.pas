unit DLT.Lint.ConfigStrings;

/// <summary>IB-A (INBOX-151 #18 + #3): STRING options in the lint config -- the "header" key of
/// file-header and the dedicated "disallowed"."dfm_properties" key of disallowed-dfm-property.</summary>
/// <remarks>New tests (no runner twin). White-box half: TLintConfig.Load on configs written into a
/// scratch folder. Black-box half: `lint <unit> --config <cfg> --json` in-process (TDLEngine). Each new
/// key has a positive control that runs the old way and must keep firing: drag-lint-header.txt for
/// file-header, a 'dfm:' entry in disallowed.names for disallowed-dfm-property. Category lint.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>String config options: the "header" key and "disallowed"."dfm_properties".</summary>
  [TestFixture]
  [Category('lint')]
  TDLLintConfigStringsTest = class
  strict private
    FWork: string;
  public
    /// <summary>A fresh scratch folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>"header" as one JSON string is a string option with that value.</summary>
    [Test] procedure HeaderKeyIsAStringOption;
    /// <summary>"header" as a JSON array of strings is joined with line breaks.</summary>
    [Test] procedure HeaderKeyArrayJoinsLines;
    /// <summary>"header" of any other JSON type raises ELintConfigError.</summary>
    [Test] procedure HeaderKeyWrongTypeRaises;
    /// <summary>A profile that names "header" replaces the top-level value.</summary>
    [Test] procedure ProfileReplacesStringOption;
    /// <summary>An absent string option gives the caller's default and HasStringOption False.</summary>
    [Test] procedure AbsentStringOptionGivesDefault;
    /// <summary>ConfigDir is the folder of the loaded file, with a trailing delimiter.</summary>
    [Test] procedure ConfigDirIsTheConfigFolder;
    /// <summary>"dfm_properties" entries come first in DfmPolicyEntries, then the 'dfm:' names.</summary>
    [Test] procedure DfmPropertiesKeyParsed;
    /// <summary>A 'dfm:' prefix written inside dfm_properties is stripped.</summary>
    [Test] procedure DfmPropertiesPrefixTolerated;
    /// <summary>A dfm_properties name without Class.Property raises ELintConfigError.</summary>
    [Test] procedure DfmPropertiesMalformedRaises;
    /// <summary>lint: a unit without the "header" text gets file-header at line 1, naming the key.</summary>
    [Test] procedure HeaderKeyInlineFires;
    /// <summary>lint: a unit that starts with the "header" text is clean.</summary>
    [Test] procedure HeaderKeyInlineMatches;
    /// <summary>lint: "header" naming a file relative to the config folder reads that file.</summary>
    [Test] procedure HeaderKeyPathRelativeToConfig;
    /// <summary>lint: the key wins over a drag-lint-header.txt beside the unit.</summary>
    [Test] procedure HeaderKeyBeatsTemplateFile;
    /// <summary>lint, positive control: no key -> drag-lint-header.txt is still read.</summary>
    [Test] procedure HeaderFileFallbackStillWorks;
    /// <summary>lint: "header" naming a missing .txt file is reported, not taken as header text.</summary>
    [Test] procedure HeaderKeyMissingFileReported;
    /// <summary>lint: a dfm_properties entry reports the matching form property with its reason.</summary>
    [Test] procedure DfmPropertiesKeyFires;
    /// <summary>lint: a dfm_properties entry on Connected takes over the shipped default for it.</summary>
    [Test] procedure DfmPropertiesKeyOwnsTheDefault;
    /// <summary>lint: a dfm_properties entry honours its "except" globs.</summary>
    [Test] procedure DfmPropertiesExceptHonoured;
    /// <summary>lint, positive control: a 'dfm:' entry in disallowed.names still fires.</summary>
    [Test] procedure DfmPrefixInNamesStillWorks;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Lint.Config,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  HDR_LINE1    = '{ Acme Corp';
  HDR_LINE2    = '  Licence: internal }';
  HDR_KEY_JSON = '["{ Acme Corp", "  Licence: internal }"]';
  BODY         = 'unit %s;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  POLICY_DIR   = 'tests\fixtures\v154\DFM';
  RULE_HEADER  = 'file-header';
  RULE_DFM     = 'disallowed-dfm-property';
  { PolicyForm.dfm lines: Conn Connected = True / ConnOff Connected = False / qryOpen Active = True }
  LINE_CONN_ON  = 4;
  LINE_CONN_OFF = 7;
  LINE_QRY_ON   = 10;

/// <summary>Writes AJson as the config file AName inside ADir and returns its path.</summary>
function WriteCfg(const ADir, AName, AJson: string): string;
begin
  TDirectory.CreateDirectory(ADir);
  Result:= TPath.Combine(ADir, AName);
  TFile.WriteAllText(Result, AJson, TEncoding.ASCII);
end;

/// <summary>Writes a minimal unit AName.pas into ADir, preceded by AHeader (may be empty).</summary>
function WriteUnit(const ADir, AName, AHeader: string): string;
begin
  TDirectory.CreateDirectory(ADir);
  Result:= TPath.Combine(ADir, AName + '.pas');
  TDLWorkDir.WriteAsciiCrlf(Result, AHeader + Format(BODY, [AName]));
end;

/// <summary>Runs `lint <unit> --config <cfg> --json` plus AExtra in-process.</summary>
function LintJson(const AUnit, ACfg: string; const AExtra: array of string): TDLFindings;
var
  Args: TArray<string>;
begin
  Args:= ['lint', AUnit, '--config', ACfg, '--json'];
  for var I: Integer:= Low(AExtra) to High(AExtra) do
    Args:= Args + [AExtra[I]];
  Result:= TDLJson.Findings(TDLEngine.Run(Args, ExtractFilePath(AUnit)).StdOut);
end;

/// <summary>The message of the first finding of ARule at ALine; '' when there is none.</summary>
function MessageAt(const AFound: TDLFindings; const ARule: string; ALine: Integer): string;
begin
  Result:= '';
  for var F: TDLFinding in AFound.Items do
    if SameText(F.Rule, ARule) and (F.StartLine = ALine) then Exit(F.Message);
end;

/// <summary>Number of findings of ARule at ALine.</summary>
function CountAt(const AFound: TDLFindings; const ARule: string; ALine: Integer): Integer;
begin
  Result:= 0;
  for var F: TDLFinding in AFound.Items do
    if SameText(F.Rule, ARule) and (F.StartLine = ALine) then Inc(Result);
end;

/// <summary>Copies PolicyForm.pas + .dfm into ADir and returns the unit path.</summary>
function CopyPolicyForm(const ADir: string): string;
begin
  TDirectory.CreateDirectory(ADir);
  Result:= TDLWorkDir.CopyInto(TDLPaths.Repo(POLICY_DIR + '\PolicyForm.pas'), ADir);
  TDLWorkDir.CopyInto(TDLPaths.Repo(POLICY_DIR + '\PolicyForm.dfm'), ADir);
end;

procedure TDLLintConfigStringsTest.Setup;
begin
  FWork:= TDLWorkDir.New('cfgstr');
end;

procedure TDLLintConfigStringsTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ ---------------- white-box: TLintConfig.Load ---------------- }

procedure TDLLintConfigStringsTest.HeaderKeyIsAStringOption;
begin
  var Cfg: TLintConfig:= TLintConfig.Load(WriteCfg(FWork, 'c.json', '{"header": "{ Acme }"}'), '');
  Assert.IsTrue(Cfg.HasStringOption(STROPT_HEADER), 'HasStringOption(header)');
  Assert.AreEqual('{ Acme }', Cfg.StringOption(STROPT_HEADER, 'dflt'));
end;

procedure TDLLintConfigStringsTest.HeaderKeyArrayJoinsLines;
begin
  var Cfg: TLintConfig:= TLintConfig.Load(WriteCfg(FWork, 'c.json', '{"header": ' + HDR_KEY_JSON + '}'), '');
  Assert.AreEqual(HDR_LINE1 + sLineBreak + HDR_LINE2, Cfg.StringOption(STROPT_HEADER, ''));
end;

procedure TDLLintConfigStringsTest.HeaderKeyWrongTypeRaises;
begin
  var Path: string:= WriteCfg(FWork, 'c.json', '{"header": 5}');
  Assert.WillRaise(
    procedure
    begin
      TLintConfig.Load(Path, '');
    end, ELintConfigError);
end;

procedure TDLLintConfigStringsTest.ProfileReplacesStringOption;
begin
  var Path: string:= WriteCfg(FWork, 'c.json', '{"header": "A", "profiles": {"p": {"header": "B"}}}');
  Assert.AreEqual('A', TLintConfig.Load(Path, '').StringOption(STROPT_HEADER, ''), 'top level');
  Assert.AreEqual('B', TLintConfig.Load(Path, 'p').StringOption(STROPT_HEADER, ''), 'profile p');
end;

procedure TDLLintConfigStringsTest.AbsentStringOptionGivesDefault;
begin
  var Cfg: TLintConfig:= TLintConfig.Load(WriteCfg(FWork, 'c.json', '{}'), '');
  Assert.IsFalse(Cfg.HasStringOption(STROPT_HEADER), 'HasStringOption(header)');
  Assert.AreEqual('dflt', Cfg.StringOption(STROPT_HEADER, 'dflt'));
end;

procedure TDLLintConfigStringsTest.ConfigDirIsTheConfigFolder;
begin
  var Dir: string:= TPath.Combine(FWork, 'cfg');
  var Cfg: TLintConfig:= TLintConfig.Load(WriteCfg(Dir, 'c.json', '{}'), '');
  Assert.AreEqual(IncludeTrailingPathDelimiter(Dir), Cfg.ConfigDir);
  Assert.AreEqual('', TLintConfig.Load('', '').ConfigDir, 'unloaded config');
end;

procedure TDLLintConfigStringsTest.DfmPropertiesKeyParsed;
begin
  var Cfg: TLintConfig:= TLintConfig.Load(WriteCfg(FWork, 'c.json',
    '{"disallowed": {"dfm_properties": [{"name": "TButton.Cursor", "reason": "house"}],'
    + ' "names": [{"name": "dfm:TEdit.Color=clRed"}, {"name": "Foo"}]}}'), '');
  Assert.AreEqual(1, Integer(Length(Cfg.DisallowedDfmProperties)), 'dfm_properties entries');
  var E: TArray<TDisallowedEntry>:= Cfg.DfmPolicyEntries;
  Assert.AreEqual(2, Integer(Length(E)), 'policy entries (Foo is not a form entry)');
  Assert.AreEqual('TButton.Cursor', E[0].Name);
  Assert.AreEqual('house', E[0].Reason);
  Assert.AreEqual('TEdit.Color=clRed', E[1].Name);
end;

procedure TDLLintConfigStringsTest.DfmPropertiesPrefixTolerated;
begin
  var Cfg: TLintConfig:= TLintConfig.Load(WriteCfg(FWork, 'c.json',
    '{"disallowed": {"dfm_properties": [{"name": "dfm:TButton.Cursor"}]}}'), '');
  Assert.AreEqual('TButton.Cursor', Cfg.DfmPolicyEntries[0].Name);
end;

procedure TDLLintConfigStringsTest.DfmPropertiesMalformedRaises;
begin
  var Path: string:= WriteCfg(FWork, 'c.json', '{"disallowed": {"dfm_properties": [{"name": "NoDot"}]}}');
  var Msg: string:= '';
  try
    TLintConfig.Load(Path, '');
  except
    on E: ELintConfigError do Msg:= E.Message;
  end;
  { the shape error, not the "unknown key" error a config reader without the key raises }
  Assert.Contains(Msg, 'Class.Property', 'error: ' + Msg);
end;

{ ---------------- black-box: lint ---------------- }

procedure TDLLintConfigStringsTest.HeaderKeyInlineFires;
begin
  var Src: string:= TPath.Combine(FWork, 'src');
  var F: TDLFindings:= LintJson(WriteUnit(Src, 'HdrMiss', ''),
    WriteCfg(FWork, 'c.json', '{"header": ' + HDR_KEY_JSON + '}'), ['--enable', RULE_HEADER]);
  Assert.IsTrue(F.Has(RULE_HEADER, 1), 'file-header at line 1: ' + F.Summary);
  Assert.Contains(MessageAt(F, RULE_HEADER, 1), 'config key');
end;

procedure TDLLintConfigStringsTest.HeaderKeyInlineMatches;
begin
  var Src: string:= TPath.Combine(FWork, 'src');
  var F: TDLFindings:= LintJson(WriteUnit(Src, 'HdrOk', HDR_LINE1 + #13#10 + HDR_LINE2 + #13#10),
    WriteCfg(FWork, 'c.json', '{"header": ' + HDR_KEY_JSON + '}'), ['--enable', RULE_HEADER]);
  Assert.IsTrue(F.Parsed, 'lint printed a JSON array');
  Assert.AreEqual(0, F.CountOf(RULE_HEADER), F.Summary);
  { positive control: the same config on a unit with a different header DOES fire, so 0 above is a match, not a dead rule }
  var Bad: TDLFindings:= LintJson(WriteUnit(Src, 'HdrBad', HDR_LINE1 + #13#10 + '  Licence: public }'#13#10),
    WriteCfg(FWork, 'cbad.json', '{"header": ' + HDR_KEY_JSON + '}'), ['--enable', RULE_HEADER]);
  Assert.IsTrue(Bad.Has(RULE_HEADER, 2), 'control: ' + Bad.Summary);
end;

procedure TDLLintConfigStringsTest.HeaderKeyPathRelativeToConfig;
begin
  var CfgDir: string:= TPath.Combine(FWork, 'cfg');
  TDirectory.CreateDirectory(CfgDir);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(CfgDir, 'acme-header.txt'), HDR_LINE1 + #13#10 + HDR_LINE2 + #13#10);
  var F: TDLFindings:= LintJson(WriteUnit(TPath.Combine(FWork, 'src'), 'HdrDiff', HDR_LINE1 + #13#10 + '  Licence: public }'#13#10),
    WriteCfg(CfgDir, 'c.json', '{"header": "acme-header.txt"}'), ['--enable', RULE_HEADER]);
  Assert.IsTrue(F.Has(RULE_HEADER, 2), 'file-header at line 2: ' + F.Summary);
  Assert.Contains(MessageAt(F, RULE_HEADER, 2), 'acme-header.txt');
end;

procedure TDLLintConfigStringsTest.HeaderKeyBeatsTemplateFile;
begin
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'drag-lint-header.txt'), '{ Other Corp }'#13#10);
  var F: TDLFindings:= LintJson(WriteUnit(Src, 'HdrOk', HDR_LINE1 + #13#10 + HDR_LINE2 + #13#10),
    WriteCfg(FWork, 'c.json', '{"header": ' + HDR_KEY_JSON + '}'), ['--enable', RULE_HEADER]);
  Assert.IsTrue(F.Parsed, 'lint printed a JSON array');
  Assert.AreEqual(0, F.CountOf(RULE_HEADER), F.Summary);
  { positive control: the same config on a unit with a different header DOES fire, so 0 above is a match, not a dead rule }
  var Bad: TDLFindings:= LintJson(WriteUnit(Src, 'HdrBad', HDR_LINE1 + #13#10 + '  Licence: public }'#13#10),
    WriteCfg(FWork, 'cbad.json', '{"header": ' + HDR_KEY_JSON + '}'), ['--enable', RULE_HEADER]);
  Assert.IsTrue(Bad.Has(RULE_HEADER, 2), 'control: ' + Bad.Summary);
end;

procedure TDLLintConfigStringsTest.HeaderFileFallbackStillWorks;
begin
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'drag-lint-header.txt'), HDR_LINE1 + #13#10 + HDR_LINE2 + #13#10);
  var F: TDLFindings:= LintJson(WriteUnit(Src, 'HdrMiss', ''), WriteCfg(FWork, 'c.json', '{}'),
    ['--enable', RULE_HEADER]);
  Assert.IsTrue(F.Has(RULE_HEADER, 1), 'file-header at line 1: ' + F.Summary);
  Assert.Contains(MessageAt(F, RULE_HEADER, 1), 'drag-lint-header.txt');
end;

procedure TDLLintConfigStringsTest.HeaderKeyMissingFileReported;
begin
  var F: TDLFindings:= LintJson(WriteUnit(TPath.Combine(FWork, 'src'), 'HdrMiss', ''),
    WriteCfg(FWork, 'c.json', '{"header": "missing-header.txt"}'), ['--enable', RULE_HEADER]);
  Assert.IsTrue(F.Has(RULE_HEADER, 1), 'file-header at line 1: ' + F.Summary);
  Assert.Contains(MessageAt(F, RULE_HEADER, 1), 'not found');
end;

procedure TDLLintConfigStringsTest.DfmPropertiesKeyFires;
begin
  var F: TDLFindings:= LintJson(CopyPolicyForm(TPath.Combine(FWork, 'src')), WriteCfg(FWork, 'c.json',
    '{"disallowed": {"dfm_properties": [{"name": "TFDConnection.Connected=False", "reason": "house"}]}}'),
    ['--rule', RULE_DFM]);
  Assert.IsTrue(F.Has(RULE_DFM, LINE_CONN_OFF), 'Connected = False reported: ' + F.Summary);
  Assert.Contains(MessageAt(F, RULE_DFM, LINE_CONN_OFF), 'by project policy -- house');
end;

procedure TDLLintConfigStringsTest.DfmPropertiesKeyOwnsTheDefault;
begin
  var F: TDLFindings:= LintJson(CopyPolicyForm(TPath.Combine(FWork, 'src')), WriteCfg(FWork, 'c.json',
    '{"disallowed": {"dfm_properties": [{"name": "TFDConnection.Connected=True", "reason": "project"}]}}'),
    ['--rule', RULE_DFM]);
  Assert.AreEqual(1, CountAt(F, RULE_DFM, LINE_CONN_ON), 'Connected = True once: ' + F.Summary);
  Assert.Contains(MessageAt(F, RULE_DFM, LINE_CONN_ON), 'by project policy -- project');
  Assert.IsTrue(F.Has(RULE_DFM, LINE_QRY_ON), 'Active = True keeps the shipped default: ' + F.Summary);
end;

procedure TDLLintConfigStringsTest.DfmPropertiesExceptHonoured;
begin
  var F: TDLFindings:= LintJson(CopyPolicyForm(TPath.Combine(FWork, 'src')), WriteCfg(FWork, 'c.json',
    '{"disallowed": {"dfm_properties": [{"name": "TFDConnection.Connected=False", "except": ["*PolicyForm*"]}]}}'),
    ['--rule', RULE_DFM]);
  { positive control: the run reports (the Active default; the project owns Connected, so that default yields) }
  Assert.IsTrue(F.Has(RULE_DFM, LINE_QRY_ON), 'positive control: the Active default still fires: ' + F.Summary);
  Assert.IsFalse(F.Has(RULE_DFM, LINE_CONN_OFF), 'exempt file: ' + F.Summary);
end;

procedure TDLLintConfigStringsTest.DfmPrefixInNamesStillWorks;
begin
  var F: TDLFindings:= LintJson(CopyPolicyForm(TPath.Combine(FWork, 'src')), WriteCfg(FWork, 'c.json',
    '{"disallowed": {"names": [{"name": "dfm:TFDConnection.Connected=False", "reason": "house"}]}}'),
    ['--rule', RULE_DFM]);
  Assert.IsTrue(F.Has(RULE_DFM, LINE_CONN_OFF), 'Connected = False reported: ' + F.Summary);
  Assert.Contains(MessageAt(F, RULE_DFM, LINE_CONN_OFF), 'by project policy -- house');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLLintConfigStringsTest);

end.
