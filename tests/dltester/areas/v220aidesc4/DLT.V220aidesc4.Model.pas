unit DLT.V220aidesc4.Model;

/// <summary>The IDE half of the AI description layer, without an IDE and without a model: the pure model of the options page
/// and the Describe (AI)... button (DragLint.Plugin.AiDescribeModel).</summary>
/// <remarks>Every settings file lives in a unique scratch folder deleted in finally. Category v220aidesc4.</remarks>

interface

uses
  System.SysUtils,
  System.IOUtils,
  DUnitX.TestFramework;

type
  /// <summary>Settings round trip, visibility, command lines and the no-secret guard.</summary>
  [TestFixture]
  [Category('v220aidesc4')]
  TDLV220AiIdeModelTest = class
  public
    /// <summary>A missing file gives the default: off, local Ollama, relative paths.</summary>
    [Test] procedure FreshSettingsAreOffAndLocal;
    /// <summary>The page values survive a save and a load; other keys of the file and apiKeyEnv are kept.</summary>
    [Test] procedure SaveKeepsForeignKeysAndRoundTrips;
    /// <summary>The Describe button shows only when enabled, not disabled by policy, and a bundle exists.</summary>
    [Test] procedure DescribeButtonVisibility;
    /// <summary>describe and ai-credential command lines carry no secret and the dry run flag only when asked.</summary>
    [Test] procedure CommandLinesCarryNoSecret;
    /// <summary>The settings file the page writes never holds a secret; the guard fails on a planted key (positive control).</summary>
    [Test] procedure SecretNeverInPluginSettings;
    /// <summary>Kill switch only for the value 0; privacy sentence names what is never sent.</summary>
    [Test] procedure PolicyAndPrivacyText;
    /// <summary>Only a plain http(s) URL may reach a command line; quotes, spaces, shell characters and other schemes are refused.</summary>
    [Test] procedure EndpointMustBeSafeForACommandLine;
  end;

implementation

uses
  DragLint.Plugin.AiDescribeModel;

function ScratchFile: string;
begin
  Result:= TPath.Combine(TPath.Combine(TPath.GetTempPath, 'dlt-aidesc4-' + TGUID.NewGuid.ToString), 'drag-lint\settings.json');
end;

procedure DropScratch(const pFile: string);
begin
  var Root:= TPath.GetDirectoryName(TPath.GetDirectoryName(pFile));
  if TDirectory.Exists(Root) then
    TDirectory.Delete(Root, True);
end;

procedure TDLV220AiIdeModelTest.FreshSettingsAreOffAndLocal;
begin
  var S:= LoadAiPageSettings(ScratchFile);
  Assert.IsFalse(S.Enabled, 'off by default');
  Assert.AreEqual('http://localhost:11434/v1', S.Endpoint);
  Assert.AreEqual('relative', S.SendPaths);
  Assert.IsFalse(S.AllowRemote);
  Assert.AreEqual(400, S.MaxTokens);  // dl:ok large-magic-number@5138 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.AreEqual(120, S.TimeoutSec);  // dl:ok large-magic-number@4c58 -- REVIEWED 2026-12-21 LZ22-7: fixture value
end;

procedure TDLV220AiIdeModelTest.SaveKeepsForeignKeysAndRoundTrips;
begin
  var F:= ScratchFile;
  try
    ForceDirectories(TPath.GetDirectoryName(F));  // dl:ok ignored-must-use-result@f0c0 -- REVIEWED 2026-12-21 LZ22-7: test setup, a failed call surfaces at the next read or write
    TFile.WriteAllText(F, '{"theme":"dark","aiDescribe":{"apiKeyEnv":"MY_KEY","provider":"openai"}}', TEncoding.UTF8);
    var S:= DefaultAiPageSettings;
    S.Enabled:= True;
    S.Model:= 'llama3';
    S.SendPaths:= 'basename';
    S.MaxTokens:= 200;
    SaveAiPageSettings(F, S);
    var L:= LoadAiPageSettings(F);
    Assert.IsTrue(L.Enabled);
    Assert.AreEqual('llama3', L.Model);
    Assert.AreEqual('basename', L.SendPaths);
    Assert.AreEqual(200, L.MaxTokens);  // dl:ok large-magic-number@0fc0 -- REVIEWED 2026-12-21 LZ22-7: fixture value
    var Text:= TFile.ReadAllText(F, TEncoding.UTF8);
    Assert.IsTrue(Text.Contains('"theme"'), 'foreign top-level key kept');
    Assert.IsTrue(Text.Contains('MY_KEY'), 'apiKeyEnv kept');
    Assert.IsTrue(Text.Contains('"provider"'), 'provider kept');
  finally
    DropScratch(F);
  end;
end;

procedure TDLV220AiIdeModelTest.DescribeButtonVisibility;
begin
  var S:= DefaultAiPageSettings;
  Assert.IsFalse(AiDescribeButtonVisible(S, False, 'C:\b'), 'off by default -> hidden');  // dl:ok hardcoded-absolute-path@460b -- REVIEWED 2026-12-21 LZ22-7: fixture value
  S.Enabled:= True;
  Assert.IsTrue(AiDescribeButtonVisible(S, False, 'C:\b'), 'enabled + bundle -> visible');  // dl:ok hardcoded-absolute-path@53f0 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.IsFalse(AiDescribeButtonVisible(S, True, 'C:\b'), 'policy off -> hidden');  // dl:ok hardcoded-absolute-path@c2bc -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.IsFalse(AiDescribeButtonVisible(S, False, ''), 'no bundle -> hidden');
end;

procedure TDLV220AiIdeModelTest.CommandLinesCarryNoSecret;
begin
  var Real:= BuildDescribeCmdLine('C:\x\drag-lint.exe', 'C:\b\bundle\', False);  // dl:ok hardcoded-absolute-path@12b1 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.AreEqual('"C:\x\drag-lint.exe" describe --bundle "C:\b\bundle"', Real);
  Assert.AreEqual('"C:\x\drag-lint.exe" describe --bundle "C:\b\bundle" --dry-run', BuildDescribeCmdLine('C:\x\drag-lint.exe', 'C:\b\bundle', True));  // dl:ok hardcoded-absolute-path@8d7f -- REVIEWED 2026-12-21 LZ22-7: fixture value
  var Cred:= BuildCredentialCmdLine('C:\x\drag-lint.exe', 'set', 'http://localhost:11434/v1');  // dl:ok hardcoded-absolute-path@76de -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.AreEqual('"C:\x\drag-lint.exe" ai-credential set --integration describe --endpoint "http://localhost:11434/v1"', Cred);
  Assert.IsFalse(SameText(CredentialStatusText(0), CredentialStatusText(1)));
end;

procedure TDLV220AiIdeModelTest.SecretNeverInPluginSettings;
begin
  var F:= ScratchFile;
  try
    var S:= DefaultAiPageSettings;
    S.Enabled:= True;
    S.Model:= 'm';
    SaveAiPageSettings(F, S);
    Assert.IsFalse(SettingsJsonHasSecret(TFile.ReadAllText(F, TEncoding.UTF8)), 'saved page settings carry no secret');
    Assert.IsTrue(SettingsJsonHasSecret('{"aiDescribe":{"apiKey":"sk-123"}}'), 'positive control: a planted apiKey is found');
    Assert.IsTrue(SettingsJsonHasSecret('{"a":[{"bearer":"x"}]}'), 'positive control: nested bearer is found');
    Assert.IsFalse(SettingsJsonHasSecret('{"aiDescribe":{"apiKeyEnv":"DRAGLINT_AI_KEY"}}'), 'an env var NAME is not a secret');
  finally
    DropScratch(F);
  end;
end;

procedure TDLV220AiIdeModelTest.PolicyAndPrivacyText;
begin
  Assert.IsTrue(AiDescribePolicyOff('0'));
  Assert.IsFalse(AiDescribePolicyOff(''));
  Assert.IsFalse(AiDescribePolicyOff('1'));
  Assert.IsTrue(AI_PAGE_PRIVACY_SENTENCE.Contains('never source text'));
  Assert.IsTrue(AI_PAGE_PRIVACY_SENTENCE.Contains('Off by default'));
end;

procedure TDLV220AiIdeModelTest.EndpointMustBeSafeForACommandLine;
begin
  Assert.IsTrue(IsSafeEndpoint('http://localhost:11434/v1'));
  Assert.IsTrue(IsSafeEndpoint('https://api.example.com/v1'));
  Assert.IsFalse(IsSafeEndpoint(''), 'empty');
  Assert.IsFalse(IsSafeEndpoint('ftp://x/v1'), 'scheme');  // dl:ok cleartext-protocol@ee67 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.IsFalse(IsSafeEndpoint('http://x/v1" --evil'), 'quote');
  Assert.IsFalse(IsSafeEndpoint('http://x/v1 --evil'), 'space');
  Assert.IsFalse(IsSafeEndpoint('http://x/v1&calc'), 'shell char');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220AiIdeModelTest);

end.
