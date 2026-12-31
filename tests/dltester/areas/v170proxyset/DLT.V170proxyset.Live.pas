unit DLT.V170proxyset.Live;

/// <summary>1.70 PROXY-SETTINGS with the real DelphiLSP: through `lsp --proxy` native completion, hover and definition are
/// as complete as from RAD Studio's own DelphiLSP, although the client never sends the project settings.</summary>
/// <remarks>Spawns the engine and Studio 37.0 bin64\DelphiLSP.exe on two private projects; no IDE and no index.
/// The tests that assert silence carry a positive control. Category v170proxyset.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V170proxyset.Common;

type
  /// <summary>Sessions with DelphiLSP behind the proxy.</summary>
  [TestFixture]
  [Category('v170proxyset')]
  TDLV170ProxySettingsLiveTest = class
  strict private
    FDemo: TPsDemo;
  public
    /// <summary>Two projects with settings files.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes them.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Completion: every item of the stock server; settings sent once.</summary>
    [Test] procedure L1_CompletionLikeStock;
    /// <summary>Hover and definition on a routine of the search path: the stock answers.</summary>
    [Test] procedure L2_HoverAndDefinitionLikeStock;
    /// <summary>A unit of another project moves DelphiLSP there, and back.</summary>
    [Test] procedure L3_FollowsTheProjectOfTheFile;
    /// <summary>Settings of the client stop the proxy's own, before and after the proxy sent some.</summary>
    [Test] procedure L4_TheClientWins;
    /// <summary>No settings file: one clear line, nothing sent, DelphiLSP still answers.</summary>
    [Test] procedure L5_NoFileIsAPlainRelay;
    /// <summary>A stale settings file: the same, and the line says why.</summary>
    [Test] procedure L6_AStaleFileIsAPlainRelay;
    /// <summary>--no-project-settings sends and says nothing.</summary>
    [Test] procedure L7_CanBeSwitchedOff;
    /// <summary>With the four merge flags on, the native items are still all there.</summary>
    [Test] procedure L8_MergeFlagsKeepTheNativeItems;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections;

const
  WARM_MS = 30000;
  SHORT_MS = 3000;
  MANY = 100;
  RTL_ITEM = 'TStringList';
  RTL_PREFIX = 'TStr';
  HOVER = 'textDocument/hover';
  DEFINITION = 'textDocument/definition';
  NO_SETTINGS = 'no project settings sent to DelphiLSP';

{ The items of pAll missing in pHave, '' when none is. }
function Missing(const pAll, pHave: TArray<string>): string;
begin
  Result:= '';
  for var Item in pAll do
    if not TArray.Contains<string>(pHave, Item) then Result:= Result + ' ' + Item;
end;

procedure TDLV170ProxySettingsLiveTest.Setup;
begin
  FDemo:= TPsDemo.Create;
end;

procedure TDLV170ProxySettingsLiveTest.TearDown;
begin
  FreeAndNil(FDemo);
end;

procedure TDLV170ProxySettingsLiveTest.L1_CompletionLikeStock;
begin
  var Native, Ours: TArray<string>;
  var S: TPsSession:= TPsSession.Stock(FDemo, 'Alpha');
  try
    S.Open(FDemo, 'Alpha');
    Native:= S.Complete(FDemo, 'Alpha', RTL_PREFIX, RTL_ITEM, WARM_MS);
  finally
    S.Free;
  end;
  Assert.IsTrue(TArray.Contains<string>(Native, RTL_ITEM), 'control: the stock server completes');
  S:= TPsSession.Proxy(FDemo, nil);
  try
    S.Open(FDemo, 'Alpha');
    Ours:= S.Complete(FDemo, 'Alpha', RTL_PREFIX, RTL_ITEM, WARM_MS);
    Assert.AreEqual('', Missing(Native, Ours), Format('stock %d items, proxy %d; missing', [Length(Native), Length(Ours)]));
    Assert.AreEqual(1, S.Sent, 'sent once, not per message');
    Assert.IsTrue(Length(S.Complete(FDemo, 'Alpha', 'Ta', 'TAggregatedObject', WARM_MS)) > MANY, '`Ta`');
  finally
    S.Free;
  end;
end;

procedure TDLV170ProxySettingsLiveTest.L2_HoverAndDefinitionLikeStock;
begin
  var S: TPsSession:= TPsSession.Stock(FDemo, 'Alpha');
  var NativeDef, NativeHover, OurDef, OurHover: string;
  try
    S.Open(FDemo, 'Alpha');
    NativeDef:= S.AtCall(FDemo, 'Alpha', DEFINITION, WARM_MS);
    NativeHover:= S.AtCall(FDemo, 'Alpha', HOVER, WARM_MS);
  finally
    S.Free;
  end;
  Assert.Contains(NativeDef, 'LibAlpha', 'control: stock definition');
  Assert.Contains(NativeHover, 'OnlyAlphaProc', 'control: stock hover');
  S:= TPsSession.Proxy(FDemo, nil);
  try
    S.Open(FDemo, 'Alpha');
    OurDef:= S.AtCall(FDemo, 'Alpha', DEFINITION, WARM_MS);
    OurHover:= S.AtCall(FDemo, 'Alpha', HOVER, WARM_MS);
  finally
    S.Free;
  end;
  Assert.AreEqual(NativeDef, OurDef, 'definition');
  Assert.AreEqual(NativeHover, OurHover, 'hover');
end;

procedure TDLV170ProxySettingsLiveTest.L3_FollowsTheProjectOfTheFile;
begin
  var S: TPsSession:= TPsSession.Proxy(FDemo, nil);
  try
    for var Name in ['Alpha', 'Beta'] do
    begin
      S.Open(FDemo, Name);
      Assert.Contains(S.AtCall(FDemo, Name, DEFINITION, WARM_MS), 'Lib' + Name, 'opened ' + Name);
    end;
    Assert.AreEqual(2, S.Sent);
    { back to the first tab: no didOpen, only what the user does there }
    Assert.IsTrue(TArray.Contains<string>(S.Complete(FDemo, 'Alpha', 'OnlyA', 'OnlyAlphaProc', WARM_MS), 'OnlyAlphaProc'), 'back in Alpha');
    Assert.AreEqual(3, S.Sent);
  finally
    S.Free;
  end;
end;

procedure TDLV170ProxySettingsLiveTest.L4_TheClientWins;
begin
  var S: TPsSession:= TPsSession.Proxy(FDemo, nil);
  try
    S.SendConfig(FDemo.Config('Alpha'));
    S.Open(FDemo, 'Alpha');
    Assert.Contains(S.AtCall(FDemo, 'Alpha', DEFINITION, WARM_MS), 'LibAlpha', 'the client''s settings work');
    Assert.AreEqual(0, S.Sent, 'nothing from the proxy');
    Assert.Contains(S.Trace, 'the client sends DelphiLSP the project settings itself');
  finally
    S.Free;
  end;
  S:= TPsSession.Proxy(FDemo, nil);
  try
    S.Open(FDemo, 'Alpha');
    S.AtCall(FDemo, 'Alpha', DEFINITION, WARM_MS);
    Assert.AreEqual(1, S.Sent, 'control: the proxy sends while the client does not');
    S.SendConfig(FDemo.Config('Alpha'));
    S.Open(FDemo, 'Beta');
    S.AtCall(FDemo, 'Beta', DEFINITION, SHORT_MS);
    Assert.AreEqual(1, S.Sent, 'none after the client''s');
  finally
    S.Free;
  end;
end;

procedure TDLV170ProxySettingsLiveTest.L5_NoFileIsAPlainRelay;
begin
  TFile.Delete(FDemo.ConfigFile('Alpha'));
  TFile.Delete(FDemo.P('Alpha\Alpha.dproj')); { 2.16: settings are made from it }
  var S: TPsSession:= TPsSession.Proxy(FDemo, nil);
  try
    S.Open(FDemo, 'Alpha');
    S.Complete(FDemo, 'Alpha', 'n', 'nil', WARM_MS);
    Assert.AreEqual(0, S.Sent);
    Assert.Contains(S.Trace, NO_SETTINGS);
    Assert.Contains(S.Trace, 'no .delphilsp.json and no .dproj found');
    Assert.Contains(S.StdErr, NO_SETTINGS, 'on stderr too');
    Assert.Contains(S.Trace, '"isIncomplete"', 'DelphiLSP answers');
  finally
    S.Free;
  end;
end;

procedure TDLV170ProxySettingsLiveTest.L6_AStaleFileIsAPlainRelay;
begin
  FDemo.Put('Alpha\Alpha' + CFG_EXT, FDemo.Config('Beta'));
  var S: TPsSession:= TPsSession.Proxy(FDemo, nil);
  try
    S.Open(FDemo, 'Alpha');
    S.Complete(FDemo, 'Alpha', 'n', 'nil', WARM_MS);
    Assert.AreEqual(0, S.Sent);
    Assert.Contains(S.Trace, NO_SETTINGS);
    Assert.Contains(S.Trace, 'stale: it describes a project in another folder');
  finally
    S.Free;
  end;
end;

procedure TDLV170ProxySettingsLiveTest.L7_CanBeSwitchedOff;
begin
  var S: TPsSession:= TPsSession.Proxy(FDemo, ['--no-project-settings']);
  try
    S.Open(FDemo, 'Alpha');
    S.Complete(FDemo, 'Alpha', 'n', 'nil', WARM_MS);
    Assert.Contains(S.Trace, 'C>S', 'control: there is a trace');
    Assert.AreEqual(0, S.Sent);
    Assert.DoesNotContain(S.Trace, 'project settings');
  finally
    S.Free;
  end;
end;

procedure TDLV170ProxySettingsLiveTest.L8_MergeFlagsKeepTheNativeItems;
begin
  var Plain, Merged: TArray<string>;
  var S: TPsSession:= TPsSession.Proxy(FDemo, nil);
  try
    S.Open(FDemo, 'Alpha');
    Plain:= S.Complete(FDemo, 'Alpha', RTL_PREFIX, RTL_ITEM, WARM_MS);
  finally
    S.Free;
  end;
  Assert.IsTrue(TArray.Contains<string>(Plain, RTL_ITEM), 'control: the plain relay completes');
  S:= TPsSession.Proxy(FDemo, ['--merge-diagnostics', '--merge-completion', '--merge-hover', '--merge-definition', '--db', FDemo.P('none.sqlite')]);
  try
    S.Open(FDemo, 'Alpha');
    Merged:= S.Complete(FDemo, 'Alpha', RTL_PREFIX, RTL_ITEM, WARM_MS);
    Assert.Contains(S.AtCall(FDemo, 'Alpha', DEFINITION, WARM_MS), 'LibAlpha');
  finally
    S.Free;
  end;
  Assert.AreEqual('', Missing(Plain, Merged), 'missing');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170ProxySettingsLiveTest);

end.
