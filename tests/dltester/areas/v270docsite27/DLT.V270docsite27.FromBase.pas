unit DLT.V270docsite27.FromBase;

/// <summary>The text of the base for a method without one: on the pages of `site`, in `hover` and in the MCP tool
/// get_symbol_doc.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V270docsite27.Fixture;

type
  /// <summary>Overrides and interface methods with and without a comment of their own.</summary>
  [TestFixture]
  [Category('v270docsite27')]
  TDLInheritedDocTest = class
  strict private
    FFx: TDocSiteFx;
    function Hover(const pQName: string): string;
    function McpDoc(const pQName: string): string;
  public
    /// <summary>Writes and indexes the project.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>An override that holds only generated facts shows the text of the base, marked with a link to it; its own facts
    /// stay, those of the base do not come along. Two levels up works too.</summary>
    [Test] procedure SiteShowsTheBaseText;
    /// <summary>The method of a class shows the text of the interface method, parameter and result included; inheritdoc asks
    /// for the same.</summary>
    [Test] procedure SiteShowsTheInterfaceText;
    /// <summary>An own text stays alone; a base without text adds nothing.</summary>
    [Test] procedure OwnTextWins;
    /// <summary>hover shows the text and names the base; not for an own text.</summary>
    [Test] procedure HoverNamesTheBase;
    /// <summary>get_symbol_doc answers doc_source inherited and inherited_from.</summary>
    [Test] procedure McpNamesTheBase;
  end;

implementation

uses
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4ds6.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  FROM = 'Documentation inherited from ';
  WEB = 'types/uChild.TWebOrder.html';
  STORE = 'types/uChild.TFileStore.html';

procedure TDLInheritedDocTest.Setup;
begin
  FFx:= TDocSiteFx.Create('v270inherited');
end;

procedure TDLInheritedDocTest.TearDown;
begin
  FFx.Free;
end;

procedure TDLInheritedDocTest.SiteShowsTheBaseText;
begin
  var Res:= FFx.Site([]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  var Post:= FFx.Member(WEB, 'm-Post');
  Assert.Contains(Post, FROM + '<a href="../types/uBase.TOrder.html#m-Post">uBase.TOrder.Post</a>');
  Assert.Contains(Post, 'Posts the order to the ledger.');
  Assert.Contains(Post, 'Call it once.');
  Assert.Contains(Post, 'own facts');
  Assert.DoesNotContain(Post, 'base facts');
  Assert.Contains(FFx.Member('types/uChild.TShopOrder.html', 'm-Post'), 'uBase.TOrder.Post</a>', 'two levels up');
end;

procedure TDLInheritedDocTest.SiteShowsTheInterfaceText;
begin
  var Res:= FFx.Site([]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  var Save:= FFx.Member(STORE, 'm-Save');
  Assert.Contains(Save, 'uBase.IStore.Save</a>');
  Assert.Contains(Save, 'Saves one row to the store.');
  Assert.Contains(Save, 'The key of the row.');
  Assert.Contains(Save, 'True when it was new.');
  Assert.DoesNotContain(Save, 'inheritdoc');
end;

procedure TDLInheritedDocTest.OwnTextWins;
begin
  var Res:= FFx.Site([]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  var Drop:= FFx.Member(WEB, 'm-Drop');
  Assert.Contains(Drop, 'tells the customer');
  Assert.DoesNotContain(Drop, FROM);
  Assert.DoesNotContain(FFx.Member(WEB, 'm-Bare'), FROM);
  Assert.DoesNotContain(FFx.Member(STORE, 'm-Clear'), FROM);
  Assert.DoesNotContain(FFx.Member('types/uBase.TOrder.html', 'm-Post'), FROM);
end;

function TDLInheritedDocTest.Hover(const pQName: string): string;
begin
  var Res:= FFx.Run(['hover', '--qname', pQName, '--db', FFx.Db, '--format', 'json']);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Result:= Res.Out;
end;

procedure TDLInheritedDocTest.HoverNamesTheBase;
begin
  var Text:= Hover('uChild.TWebOrder.Post');
  Assert.Contains(Text, 'Posts the order to the ledger.');
  Assert.Contains(Text, '(inherited from uBase.TOrder.Post)');
  Text:= Hover('uChild.TWebOrder.Drop');
  Assert.Contains(Text, 'tells the customer');
  Assert.DoesNotContain(Text, 'inherited from');
end;

function TDLInheritedDocTest.McpDoc(const pQName: string): string;
begin
  var R: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, FFx.Work, FFx.Db, ['{"jsonrpc":"2.0","id":0,"method":"initialize","params":' +
    '{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}',
    '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"get_symbol_doc","arguments":{"qname":' +
    TT4fRpc.JStr(pQName) + '}}}'], []);
  try
    Result:= TT4s1.Str(TT4s1.Arr(R.ResultOf(1), 'content')[0], 'text');
  finally
    R.Free;
  end;
end;

procedure TDLInheritedDocTest.McpNamesTheBase;
begin
  var Text:= McpDoc('uChild.TFileStore.Save');
  Assert.Contains(Text, '"doc_source":"inherited"');
  Assert.Contains(Text, '"inherited_from":"uBase.IStore.Save"');
  Assert.DoesNotContain(McpDoc('uChild.TWebOrder.Drop'), 'inherited');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLInheritedDocTest);

end.