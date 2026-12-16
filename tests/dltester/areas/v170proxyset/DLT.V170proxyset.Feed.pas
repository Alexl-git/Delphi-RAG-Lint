unit DLT.V170proxyset.Feed;

/// <summary>1.70 PROXY-SETTINGS, the decision alone: which `.delphilsp.json` a file belongs to, when it is sent again and
/// which files are refused.</summary>
/// <remarks>White-box: frames go straight into TProxySettingsFeed; no process. Category v170proxyset.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.LSP.Proxy.Settings,
  DLT.V170proxyset.Common;

type
  /// <summary>The rules of TProxySettingsFeed.Observe.</summary>
  [TestFixture]
  [Category('v170proxyset')]
  TDLV170ProxySettingsFeedTest = class
  strict private
    FDemo: TPsDemo;
    FFeed: TProxySettingsFeed;
    FNote: string;
    function  See(const pJson: string): string;
    function  Doc(const pMethod, pFile: string): string;
    function  Open(const pName: string): string;
    class procedure SetAge(const pFile: string; pMinutesAgo: Integer);
  public
    /// <summary>Two projects, a fresh feed.</summary>
    [Setup] procedure Setup;
    /// <summary>Frees both.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The message is didChangeConfiguration with the settings object of the file.</summary>
    [Test] procedure F1_SendsTheSettingsObject;
    /// <summary>The same project is sent once; a rewritten file is sent again.</summary>
    [Test] procedure F2_OnceUntilTheFileChanges;
    /// <summary>A file no project lists keeps the settings in force.</summary>
    [Test] procedure F3_AnUnlistedFileKeepsTheProject;
    /// <summary>With nothing in force, the nearest folder upwards decides.</summary>
    [Test] procedure F4_AnUnlistedFirstFileTakesTheNearest;
    /// <summary>A unit two projects list does not switch.</summary>
    [Test] procedure F5_ASharedUnitDoesNotSwitch;
    /// <summary>A project file without settings of its own gets none of its neighbour's.</summary>
    [Test] procedure F6_AProjectFileNeedsItsOwn;
    /// <summary>Unusable files are refused, each with its reason, and used once repaired.</summary>
    /// <param name="pFrom">Text replaced in a good file.</param>
    /// <param name="pTo">Its replacement.</param>
    /// <param name="pReason">Part of the line.</param>
    [Test]
    [TestCase('another Studio', 'dcc64370.dll|dcc32280.dll|another RAD Studio version', '|')]
    [TestCase('project gone', 'Alpha.dpr|Gone.dpr|its project does not exist', '|')]
    [TestCase('no options', 'dccOptions|other|no compiler options', '|')]
    [TestCase('no settings', '"settings"|"x"|not JSON with', '|')]
    [TestCase('broken', '{"settings"|{"settings|not JSON with', '|')]
    procedure F7_RefusesUnusableFiles(const pFrom, pTo, pReason: string);
    /// <summary>A file older than the .dproj is used, and the line says it is older.</summary>
    [Test] procedure F8_AnOlderFileIsUsedWithANote;
    /// <summary>Requests the IDE sends for files in the background do not switch; a "uri" inside a text is not the file.</summary>
    [Test] procedure F9_OnlyTheUsersFileCounts;
    /// <summary>`settingsFile` in initialize counts as the client's settings; drag-lint's own keys do not.</summary>
    [Test] procedure F10_InitializeOptionsOfTheClient;
    /// <summary>The same line is not repeated on every keystroke.</summary>
    [Test] procedure F11_TheLineIsNotRepeated;
    /// <summary>Blank, plus and percent-encoded characters in a path.</summary>
    [Test] procedure F12_PathsAreDecoded;
    /// <summary>Without settings the folders are not searched for every message, only after RetryMs or on didOpen.</summary>
    [Test] procedure F13_NoSearchPerKeystroke;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  DLT.T4f.Common;

procedure TDLV170ProxySettingsFeedTest.Setup;
begin
  FDemo:= TPsDemo.Create;
  FFeed:= TProxySettingsFeed.Create;
  FFeed.RetryMs:= 0;
end;

procedure TDLV170ProxySettingsFeedTest.TearDown;
begin
  FreeAndNil(FFeed);
  FreeAndNil(FDemo);
end;

{ The message the proxy would write first, '' for none; its note goes to FNote. }
function TDLV170ProxySettingsFeedTest.See(const pJson: string): string;
begin
  var Frame: TBytes:= TEncoding.UTF8.GetBytes(TT4fRpc.Frame(pJson));
  Result:= TEncoding.UTF8.GetString(FFeed.Observe(Frame, Length(Frame), FNote));
end;

function TDLV170ProxySettingsFeedTest.Doc(const pMethod, pFile: string): string;
begin
  Result:= See(TT4fRpc.Msg(0, 'textDocument/' + pMethod, '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(pFile)) + '}}'));
end;

function TDLV170ProxySettingsFeedTest.Open(const pName: string): string;
begin
  Result:= Doc('didOpen', FDemo.P(pName));
end;

class procedure TDLV170ProxySettingsFeedTest.SetAge(const pFile: string; pMinutesAgo: Integer);
begin
  TFile.SetLastWriteTime(pFile, IncMinute(Now, -pMinutesAgo));
end;

procedure TDLV170ProxySettingsFeedTest.F1_SendsTheSettingsObject;
begin
  var Text: string:= Open('Alpha\AlphaMain.pas');
  Assert.Contains(Text, '"method":"workspace/didChangeConfiguration"');
  Assert.Contains(Text, 'Alpha.dpr');
  Assert.AreEqual(TT4fRpc.Frame(Text.Substring(Text.IndexOf('{'))), Text, 'the length header');
  Assert.Contains(FNote, FDemo.ConfigFile('Alpha'));
end;

procedure TDLV170ProxySettingsFeedTest.F2_OnceUntilTheFileChanges;
begin
  Assert.AreNotEqual('', Open('Alpha\AlphaMain.pas'));
  Assert.AreEqual('', Doc('completion', FDemo.MainUnit('Alpha')));
  Assert.AreEqual('', Open('Alpha\Alpha.dpr'));
  FDemo.Put('Alpha\Alpha' + CFG_EXT, FDemo.Config('Alpha').Replace('-CC', '-CG'));
  SetAge(FDemo.ConfigFile('Alpha'), -1);
  Assert.Contains(Doc('didChange', FDemo.P('Alpha\Alpha.dpr')), '-CG', 'the new options');
  Assert.AreEqual('', Doc('didChange', FDemo.P('Alpha\Alpha.dpr')));
end;

procedure TDLV170ProxySettingsFeedTest.F3_AnUnlistedFileKeepsTheProject;
begin
  Open('Alpha\AlphaMain.pas');
  Assert.AreEqual('', Open('Beta\lib\LibBeta.pas'));
  Assert.AreEqual('', FNote);
  Assert.Contains(Open('Beta\BetaMain.pas'), 'Beta.dpr', 'control: a listed one switches');
end;

procedure TDLV170ProxySettingsFeedTest.F4_AnUnlistedFirstFileTakesTheNearest;
begin
  Assert.Contains(Open('Beta\lib\LibBeta.pas'), 'Beta.dpr');
end;

procedure TDLV170ProxySettingsFeedTest.F5_ASharedUnitDoesNotSwitch;
begin
  var Shared: string:= TT4fRpc.JStr(TT4fRpc.FileUri(FDemo.P('Shared.pas')));
  for var Name in ['Alpha', 'Beta'] do
    FDemo.Put(Name + '\' + Name + CFG_EXT, FDemo.Config(Name).Replace('"projectFiles":[', '"projectFiles":[{"name":"Shared","file":' + Shared + '},'));
  Assert.Contains(Open('Beta\BetaMain.pas'), 'Beta.dpr');
  Assert.AreEqual('', Open('Shared.pas'));
end;

procedure TDLV170ProxySettingsFeedTest.F6_AProjectFileNeedsItsOwn;
begin
  Assert.AreEqual('', Open('Alpha\Other.dpr'));
  Assert.Contains(FNote, 'no project settings sent');
  Assert.Contains(Open('Alpha\Alpha.dpr'), 'Alpha.dpr', 'control');
end;

procedure TDLV170ProxySettingsFeedTest.F7_RefusesUnusableFiles(const pFrom, pTo, pReason: string);
begin
  FDemo.Put('Alpha\Alpha' + CFG_EXT, FDemo.Config('Alpha').Replace(pFrom, pTo));
  Assert.AreEqual('', Open('Alpha\AlphaMain.pas'));
  Assert.Contains(FNote, pReason);
  Assert.Contains(FNote, FDemo.ConfigFile('Alpha'));
  FDemo.Put('Alpha\Alpha' + CFG_EXT, FDemo.Config('Alpha'));
  SetAge(FDemo.ConfigFile('Alpha'), -1);
  Assert.Contains(Doc('completion', FDemo.MainUnit('Alpha')), 'Alpha.dpr', 'repaired while the file is open');
end;

procedure TDLV170ProxySettingsFeedTest.F8_AnOlderFileIsUsedWithANote;
const
  HOUR = 60;
begin
  SetAge(FDemo.ConfigFile('Alpha'), HOUR);
  Assert.Contains(Open('Alpha\AlphaMain.pas'), 'Alpha.dpr');
  Assert.Contains(FNote, 'OLDER than the .dproj');
  SetAge(FDemo.P('Beta\Beta.dproj'), HOUR);
  Open('Beta\BetaMain.pas');
  Assert.Contains(FNote, 'Beta');
  Assert.DoesNotContain(FNote, 'OLDER', 'control');
end;

procedure TDLV170ProxySettingsFeedTest.F9_OnlyTheUsersFileCounts;
begin
  Open('Alpha\AlphaMain.pas');
  Assert.AreEqual('', Doc('documentSymbol', FDemo.MainUnit('Beta')));
  Assert.AreEqual('', See('{"jsonrpc":"2.0","method":"textDocument/didChange","params":{"contentChanges":[{"text":' +
    TT4fRpc.JStr('"uri":"' + TT4fRpc.FileUri(FDemo.MainUnit('Beta')) + '"') + '}],"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(FDemo.MainUnit('Alpha'))) + '}}}'));
  Assert.Contains(Doc('hover', FDemo.MainUnit('Beta')), 'Beta.dpr', 'control');
end;

procedure TDLV170ProxySettingsFeedTest.F10_InitializeOptionsOfTheClient;
begin
  See('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"initializationOptions":{"project":"x.dproj","platform":"Win64"}}}');
  Assert.AreEqual('', FNote);
  Assert.AreNotEqual('', Open('Alpha\AlphaMain.pas'), 'drag-lint''s own options are not DelphiLSP''s');
  See('{"jsonrpc":"2.0","method":"workspace/didChangeConfiguration","params":{"settings":{"dragLint":{"project":"x.dproj"}}}}');
  Assert.AreNotEqual('', Open('Beta\BetaMain.pas'), 'nor is the dragLint section');
  See('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"initializationOptions":{"settingsFile":"file:///C:/x.delphilsp.json"}}}');
  Assert.Contains(FNote, 'the client sends');
  Assert.AreEqual('', Open('Alpha\AlphaMain.pas'));
end;

procedure TDLV170ProxySettingsFeedTest.F11_TheLineIsNotRepeated;
begin
  TFile.Delete(FDemo.ConfigFile('Alpha'));
  Open('Alpha\AlphaMain.pas');
  Assert.AreNotEqual('', FNote);
  Doc('didChange', FDemo.MainUnit('Alpha'));
  Assert.AreEqual('', FNote);
end;

procedure TDLV170ProxySettingsFeedTest.F12_PathsAreDecoded;
const
  MOVED = 'C++ x\Alpha';
begin
  for var Ext in ['.dpr', 'Main.pas'] do FDemo.Put(MOVED + Ext, '');
  var NewUri: string:= TT4fRpc.FileUri(FDemo.P(MOVED)).Replace('C:/', 'C%3A/');
  FDemo.Put(MOVED + CFG_EXT, FDemo.Config('Alpha').Replace(TT4fRpc.FileUri(FDemo.P('Alpha\Alpha')), NewUri));
  var Text: string:= See(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(NewUri + 'Main.pas') + '}}'));
  Assert.Contains(Text, 'Alpha.dpr', FNote);
end;

procedure TDLV170ProxySettingsFeedTest.F13_NoSearchPerKeystroke;
const
  AN_HOUR = 3_600_000;
begin
  FFeed.RetryMs:= AN_HOUR;
  TFile.Delete(FDemo.ConfigFile('Alpha'));
  Open('Alpha\AlphaMain.pas');
  FDemo.Put('Alpha\Alpha' + CFG_EXT, FDemo.Config('Alpha'));
  Assert.AreEqual('', Doc('didChange', FDemo.MainUnit('Alpha')), 'not searched again yet');
  Assert.Contains(Open('Alpha\AlphaMain.pas'), 'Alpha.dpr', 'didOpen searches at once');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170ProxySettingsFeedTest);

end.
