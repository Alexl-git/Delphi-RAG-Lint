unit DLT.V270docsite27.Examples;

/// <summary>The call sites `site` shows as examples of a routine.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V270docsite27.Fixture;

type
  /// <summary>Which statements are shown, and which are not.</summary>
  [TestFixture]
  [Category('v270docsite27')]
  TDLSiteExamplesTest = class
  strict private
    FFx: TDocSiteFx;
    function Codes(const pUrl, pAnchor: string): TArray<string>;
  public
    /// <summary>Writes and indexes the project.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Three at most: one per unit first, then more; a statement over two lines is shown whole and without its
    /// comment; the same text is shown once. The caption links the caller and names file and line.</summary>
    [Test] procedure ShowsWholeStatements;
    /// <summary>A routine without a caller has no examples.</summary>
    [Test] procedure NoneWithoutACaller;
    /// <summary>A file that changed after it was indexed gives no example: its lines moved.</summary>
    [Test] procedure ChangedFileIsNotShown;
    /// <summary>A call that may also mean another routine stays in the list of the callers and is no example.</summary>
    [Test] procedure AmbiguousCallIsNoExample;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DLT.T2c4.Common;

const
  ORDER = 'types/uBase.TOrder.html';
  AT_DESK = 'AOrder.Post(1); AOrder.Drop;';
  AT_SHOP = 'AOrder.Post('#10'  Half(ACount));';

procedure TDLSiteExamplesTest.Setup;
begin
  FFx:= TDocSiteFx.Create('v270examples');
end;

procedure TDLSiteExamplesTest.TearDown;
begin
  FFx.Free;
end;

function TDLSiteExamplesTest.Codes(const pUrl, pAnchor: string): TArray<string>;
begin
  var Res:= FFx.Site([]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Result:= [];
  for var M in TRegEx.Matches(FFx.Member(pUrl, pAnchor), '(?s)<figure class="example">.*?<pre class="decl">(.*?)</pre></figure>') do
    Result:= Result + [M.Groups[1].Value];
end;

procedure TDLSiteExamplesTest.ShowsWholeStatements;
begin
  var Found:= Codes(ORDER, 'm-Post');
  Assert.AreEqual<Integer>(3, Length(Found), string.Join(' | ', Found));
  Assert.IsTrue(string.Join('|', Copy(Found, 0, 2)).Contains(AT_DESK), string.Join(' | ', Found));
  Assert.IsTrue(string.Join('|', Copy(Found, 0, 2)).Contains(AT_SHOP), string.Join(' | ', Found));
  Assert.AreEqual('AOrder.Post(7);', Found[2]);
  var Html:= FFx.Member(ORDER, 'm-Post');
  Assert.Contains(Html, '<figcaption><a href="../units/uDesk.html#m-Serve">uDesk.Serve</a> ');
  Assert.Contains(Html, '>uDesk.pas:8</a>');
end;

procedure TDLSiteExamplesTest.NoneWithoutACaller;
begin
  Assert.AreEqual<Integer>(0, Length(Codes(ORDER, 'm-Bare')));
end;

procedure TDLSiteExamplesTest.ChangedFileIsNotShown;
begin
  var Path:= FFx.P('src\uDesk.pas');
  TFile.WriteAllText(Path, '{ new first line }'#13#10 + TFile.ReadAllText(Path));
  for var Code in Codes(ORDER, 'm-Post') do
    Assert.AreNotEqual(AT_DESK, Code);
  Assert.AreEqual<Integer>(3, Length(Codes(ORDER, 'm-Post')), 'the others stay');
end;

procedure TDLSiteExamplesTest.AmbiguousCallIsNoExample;
begin
  var C:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= FFx.Db;
    C.LoginPrompt:= False;
    C.Open;
    Assert.IsTrue(C.ExecSQL('UPDATE call_edges SET confidence = ''ambiguous'' WHERE target_symbol_id = ' +
      '(SELECT id FROM symbols WHERE qualified_name = ''uBase.TOrder.Post'')') > 0, 'the project has such calls');
  finally
    C.Free;
  end;
  Assert.AreEqual<Integer>(0, Length(Codes(ORDER, 'm-Post')));
  Assert.Contains(FFx.Member(ORDER, 'm-Post'), 'uDesk.Serve');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLSiteExamplesTest);

end.