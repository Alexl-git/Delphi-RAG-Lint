unit DLT.V220aidesc4.Model;

/// <summary>The IDE half of the AI description layer, without an IDE and without a model: the pure model of the options page
/// and the Describe (AI)... button (DragLint.Plugin.AiDescribeModel).</summary>
/// <remarks>Every settings file lives in a unique scratch folder deleted in finally. Category v220aidesc4.</remarks>

interface

uses
  System.SysUtils,
  System.IOUtils,
  DUnitX.TestFramework,
  DragLint.Plugin.AiDescribeModel;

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
    /// <summary>Every page field (endpoint, remote switch, timeout, send-paths none) survives a save and a load.</summary>
    [Test] procedure EveryFieldRoundTrips;
    /// <summary>A corrupt file, a bad sendPaths, a non-positive number and an empty endpoint all fall back to the defaults.</summary>
    [Test] procedure BadFileValuesFallBackToDefaults;
    /// <summary>Each secret word is found by the guard, and the maxTokens number is not mistaken for a token secret.</summary>
    [Test] procedure SecretGuardCoversEveryWord;
    /// <summary>The key row text differs for stored, none and unknown; the settings path ends in drag-lint\settings.json.</summary>
    [Test] procedure StatusTextAndSettingsPath;
  end;

implementation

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
  Assert.AreEqual(400, S.MaxTokens);  // dl:ok large-magic-number@5138, magic-literal@5138 -- REVIEWED 2026-12-21 AIDESC4: the literal is the expected default / sample value the test pins; naming it would hide the pinned number
  Assert.AreEqual(120, S.TimeoutSec);  // dl:ok large-magic-number@4c58, magic-literal@4c58 -- REVIEWED 2026-12-21 AIDESC4: the literal is the expected default / sample value the test pins; naming it would hide the pinned number
end;

procedure TDLV220AiIdeModelTest.SaveKeepsForeignKeysAndRoundTrips;
begin
  var F:= ScratchFile;
  try
    TDirectory.CreateDirectory(TPath.GetDirectoryName(F));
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
    Assert.AreEqual(200, L.MaxTokens);  // dl:ok large-magic-number@0fc0, magic-literal@0fc0 -- REVIEWED 2026-12-21 AIDESC4: the literal is the expected default / sample value the test pins; naming it would hide the pinned number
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
  Assert.IsFalse(AiDescribeButtonVisible(S, False, 'C:\b'), 'off by default -> hidden');  // dl:ok hardcoded-absolute-path@460b -- REVIEWED 2026-12-21 AIDESC4: sample string handed to a pure string builder; nothing opens it
  S.Enabled:= True;
  Assert.IsTrue(AiDescribeButtonVisible(S, False, 'C:\b'), 'enabled + bundle -> visible');  // dl:ok hardcoded-absolute-path@53f0 -- REVIEWED 2026-12-21 AIDESC4: sample string handed to a pure string builder; nothing opens it
  Assert.IsFalse(AiDescribeButtonVisible(S, True, 'C:\b'), 'policy off -> hidden');  // dl:ok hardcoded-absolute-path@c2bc -- REVIEWED 2026-12-21 AIDESC4: sample string handed to a pure string builder; nothing opens it
  Assert.IsFalse(AiDescribeButtonVisible(S, False, ''), 'no bundle -> hidden');
end;

procedure TDLV220AiIdeModelTest.CommandLinesCarryNoSecret;
begin
  var Real:= BuildDescribeCmdLine('C:\x\drag-lint.exe', 'C:\b\bundle\', False);  // dl:ok hardcoded-absolute-path@12b1 -- REVIEWED 2026-12-21 AIDESC4: sample string handed to a pure string builder; nothing opens it
  Assert.AreEqual('"C:\x\drag-lint.exe" describe --bundle "C:\b\bundle"', Real);
  Assert.AreEqual('"C:\x\drag-lint.exe" describe --bundle "C:\b\bundle" --dry-run', BuildDescribeCmdLine('C:\x\drag-lint.exe', 'C:\b\bundle', True));  // dl:ok hardcoded-absolute-path@8d7f -- REVIEWED 2026-12-21 AIDESC4: sample string handed to a pure string builder; nothing opens it
  var Cred:= BuildCredentialCmdLine('C:\x\drag-lint.exe', 'set', 'http://localhost:11434/v1');  // dl:ok hardcoded-absolute-path@76de -- REVIEWED 2026-12-21 AIDESC4: sample string handed to a pure string builder; nothing opens it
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
  Assert.IsFalse(IsSafeEndpoint('ftp://x/v1'), 'scheme');  // dl:ok cleartext-protocol@ee67 -- REVIEWED 2026-12-21 AIDESC4: ftp:// is the negative input of IsSafeEndpoint (must be refused); never connected to
  Assert.IsFalse(IsSafeEndpoint('http://x/v1" --evil'), 'quote');
  Assert.IsFalse(IsSafeEndpoint('http://x/v1 --evil'), 'space');
  Assert.IsFalse(IsSafeEndpoint('http://x/v1&calc'), 'shell char');
end;

procedure TDLV220AiIdeModelTest.EveryFieldRoundTrips;
begin
  var F:= ScratchFile;
  try
    var S:= DefaultAiPageSettings;
    S.Endpoint:= 'https://api.example.com/v1';
    S.AllowRemote:= True;
    S.SendPaths:= 'none';
    S.TimeoutSec:= 30;
    SaveAiPageSettings(F, S);
    var L:= LoadAiPageSettings(F);
    Assert.AreEqual('https://api.example.com/v1', L.Endpoint);
    Assert.IsTrue(L.AllowRemote);
    Assert.AreEqual('none', L.SendPaths);
    Assert.AreEqual(30, L.TimeoutSec);  // dl:ok magic-literal@57c2 -- REVIEWED 2026-12-21 AIDESC4: the literal is the expected default / sample value the test pins; naming it would hide the pinned number
    Assert.IsFalse(L.Enabled, 'Enabled stays False when the page left it off');
    Assert.AreEqual(400, L.MaxTokens);  // dl:ok large-magic-number@75c7, magic-literal@75c7 -- REVIEWED 2026-12-21 AIDESC4: the literal is the expected default / sample value the test pins; naming it would hide the pinned number
  finally
    DropScratch(F);
  end;
end;

procedure TDLV220AiIdeModelTest.BadFileValuesFallBackToDefaults;
begin
  var F:= ScratchFile;
  try
    TDirectory.CreateDirectory(TPath.GetDirectoryName(F));
    TFile.WriteAllText(F, '{ not json', TEncoding.UTF8);
    Assert.AreEqual('http://localhost:11434/v1', LoadAiPageSettings(F).Endpoint, 'corrupt file -> default');
    TFile.WriteAllText(F, '{"aiDescribe":{"endpoint":"","sendPaths":"bogus","maxTokens":0,"timeoutSec":-5,"enabled":true}}', TEncoding.UTF8);
    var L:= LoadAiPageSettings(F);
    Assert.AreEqual('http://localhost:11434/v1', L.Endpoint, 'empty endpoint -> default');
    Assert.AreEqual('relative', L.SendPaths, 'unknown sendPaths -> relative');
    Assert.AreEqual(400, L.MaxTokens, 'zero maxTokens -> default');  // dl:ok large-magic-number@a3b6 -- REVIEWED 2026-12-21 AIDESC4: the literal is the expected default / sample value the test pins; naming it would hide the pinned number
    Assert.AreEqual(120, L.TimeoutSec, 'negative timeout -> default');  // dl:ok large-magic-number@9838 -- REVIEWED 2026-12-21 AIDESC4: the literal is the expected default / sample value the test pins; naming it would hide the pinned number
    Assert.IsTrue(L.Enabled, 'positive control: a valid key in the same section is still read');
  finally
    DropScratch(F);
  end;
end;

procedure TDLV220AiIdeModelTest.SecretGuardCoversEveryWord;
begin
  Assert.IsTrue(SettingsJsonHasSecret('{"a":{"secret":"x"}}'), 'secret');
  Assert.IsTrue(SettingsJsonHasSecret('{"a":{"authToken":"x"}}'), 'token');
  Assert.IsTrue(SettingsJsonHasSecret('{"a":{"password":"x"}}'), 'password');
  Assert.IsTrue(SettingsJsonHasSecret('{"a":{"Bearer":"x"}}'), 'bearer, any case');
  Assert.IsFalse(SettingsJsonHasSecret('{"aiDescribe":{"maxTokens":400}}'), 'maxTokens is a number, not a secret');
  Assert.IsFalse(SettingsJsonHasSecret('not json'), 'unparsable text has no secret field');
end;

procedure TDLV220AiIdeModelTest.StatusTextAndSettingsPath;
begin
  Assert.AreNotEqual(CredentialStatusText(0), CredentialStatusText(1));
  Assert.AreNotEqual(CredentialStatusText(0), CredentialStatusText(2));
  Assert.AreNotEqual(CredentialStatusText(1), CredentialStatusText(2));
  Assert.AreEqual('C:\Roam\drag-lint\settings.json', AiSettingsFilePath('C:\Roam'));  // dl:ok hardcoded-absolute-path@85d0 -- REVIEWED 2026-12-21 AIDESC4: sample string handed to a pure string builder; nothing opens it
  Assert.IsTrue(AiDescribePolicyOff(' 0 '), 'whitespace around the 0 is trimmed');
  Assert.IsFalse(IsSafeEndpoint('http://x/v1%PATH%'), 'percent');
  Assert.IsFalse(IsSafeEndpoint('http://x/v1^y'), 'caret');
  Assert.IsFalse(IsSafeEndpoint('http://x/v1|y'), 'pipe');
  Assert.IsFalse(IsSafeEndpoint('http://x/' + #1), 'control char');
  Assert.IsFalse(IsSafeEndpoint('localhost:11434'), 'no scheme');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220AiIdeModelTest);

end.
