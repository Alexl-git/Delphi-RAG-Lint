unit DLT.V270docsite27.Fixture;

/// <summary>One small project for the tests of the page texts of `site` and the hover: a base class, an interface, their
/// implementations and two users of them.</summary>

interface

uses
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>The project, its index and its site, in a scratch folder of its own.</summary>
  TDocSiteFx = class(TT4e7Fx)
  public
    /// <summary>Writes the sources and indexes them.</summary>
    /// <param name="pName">The name of the scratch folder.</param>
    constructor Create(const pName: string);
    /// <summary>Indexes the sources again after an edit.</summary>
    procedure Reindex;
    /// <summary>Runs `site` into the folder site.</summary>
    /// <param name="pMore">More flags.</param>
    /// <returns>The run; the test passes at once (skipped) on a machine without Graphviz.</returns>
    function Site(const pMore: array of string): TC4Res;
    /// <summary>The text of a page.</summary>
    /// <param name="pUrl">Relative to the site root, with /.</param>
    function Page(const pUrl: string): string;
    /// <summary>The block of one member on a page.</summary>
    /// <param name="pUrl">The page.</param>
    /// <param name="pAnchor">The id of the member, such as m-Post.</param>
    /// <returns>From its section element to the end of it; fails the test when it is missing.</returns>
    function Member(const pUrl, pAnchor: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DUnitX.TestFramework;

const
  NO_DOT = 'SKIP: no Graphviz on this machine';
  SITE_DIR = 'site';
  BASE =
    'unit uBase;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  /// <summary>A store.</summary>'#13#10 +
    '  IStore = interface'#13#10 +
    '    /// <summary>Saves one row to the store.</summary>'#13#10 +
    '    /// <param name="AId">The key of the row.</param>'#13#10 +
    '    /// <returns>True when it was new.</returns>'#13#10 +
    '    function Save(AId: Integer): Boolean;'#13#10 +
    '    procedure Clear;'#13#10 +
    '  end;'#13#10 +
    '  /// <summary>An order.</summary>'#13#10 +
    '  TOrder = class'#13#10 +
    '  public'#13#10 +
    '    /// <summary>Posts the order to the ledger.</summary>'#13#10 +
    '    /// <remarks>Call it once.'#13#10 +
    '    /// <!-- drag-lint:auto BEGIN -->'#13#10 +
    '    /// <para>Called from: base facts</para>'#13#10 +
    '    /// <!-- drag-lint:auto END -->'#13#10 +
    '    /// </remarks>'#13#10 +
    '    procedure Post(ACount: Integer); virtual;'#13#10 +
    '    /// <summary>Drops the order.</summary>'#13#10 +
    '    procedure Drop; virtual;'#13#10 +
    '    procedure Bare; virtual;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'procedure TOrder.Post(ACount: Integer);'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TOrder.Drop;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TOrder.Bare;'#13#10'begin'#13#10'end;'#13#10 +
    'end.'#13#10;
  CHILD =
    'unit uChild;'#13#10 +
    'interface'#13#10 +
    'uses uBase;'#13#10 +
    'type'#13#10 +
    '  TWebOrder = class(TOrder)'#13#10 +
    '  public'#13#10 +
    '    /// <remarks>'#13#10 +
    '    /// <!-- drag-lint:auto BEGIN -->'#13#10 +
    '    /// <para>Called from: own facts</para>'#13#10 +
    '    /// <!-- drag-lint:auto END -->'#13#10 +
    '    /// </remarks>'#13#10 +
    '    procedure Post(ACount: Integer); override;'#13#10 +
    '    /// <summary>Drops the order and tells the customer.</summary>'#13#10 +
    '    procedure Drop; override;'#13#10 +
    '    procedure Bare; override;'#13#10 +
    '  end;'#13#10 +
    '  TShopOrder = class(TWebOrder)'#13#10 +
    '  public'#13#10 +
    '    procedure Post(ACount: Integer); override;'#13#10 +
    '  end;'#13#10 +
    '  TFileStore = class(TInterfacedObject, IStore)'#13#10 +
    '  public'#13#10 +
    '    /// <inheritdoc/>'#13#10 +
    '    function Save(AId: Integer): Boolean;'#13#10 +
    '    procedure Clear;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'procedure TWebOrder.Post(ACount: Integer);'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TWebOrder.Drop;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TWebOrder.Bare;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TShopOrder.Post(ACount: Integer);'#13#10'begin'#13#10'end;'#13#10 +
    'function TFileStore.Save(AId: Integer): Boolean;'#13#10'begin'#13#10'  Result:= AId > 0;'#13#10'end;'#13#10 +
    'procedure TFileStore.Clear;'#13#10'begin'#13#10'end;'#13#10 +
    'end.'#13#10;
  SHOP =
    'unit uShop;'#13#10 +
    'interface'#13#10 +
    'uses uBase;'#13#10 +
    '/// <summary>Sells.</summary>'#13#10 +
    'procedure Sell(AOrder: TOrder; ACount: Integer);'#13#10 +
    'procedure SellAll(AOrder: TOrder);'#13#10 +
    'implementation'#13#10 +
    '{ a comment with TOrder'#13#10 +
    '  over two lines <b> }'#13#10 +
    'function Half(ACount: Integer): Integer;'#13#10'begin'#13#10'  Result:= ACount div 2;'#13#10'end;'#13#10 +
    'procedure Sell(AOrder: TOrder; ACount: Integer);'#13#10 +
    'begin'#13#10 +
    '  if ACount > 0 then'#13#10 +
    '    AOrder.Post('#13#10 +
    '      Half(ACount)); // half of it'#13#10 +
    'end;'#13#10 +
    'procedure SellAll(AOrder: TOrder);'#13#10 +
    'begin'#13#10 +
    '  AOrder.Post(7);'#13#10 +
    '  AOrder.Post(7);'#13#10 +
    '  AOrder.Post(8);'#13#10 +
    '  AOrder.Post(9);'#13#10 +
    'end;'#13#10 +
    'end.'#13#10;
  DESK =
    'unit uDesk;'#13#10 +
    'interface'#13#10 +
    'uses uBase;'#13#10 +
    'procedure Serve(AOrder: TOrder);'#13#10 +
    'implementation'#13#10 +
    'procedure Serve(AOrder: TOrder);'#13#10 +
    'begin'#13#10 +
    '  AOrder.Post(1); AOrder.Drop;'#13#10 +
    'end;'#13#10 +
    'end.'#13#10;

constructor TDocSiteFx.Create(const pName: string);
begin
  inherited Create(pName);
  Put('src\uBase.pas', BASE);
  Put('src\uChild.pas', CHILD);
  Put('src\uShop.pas', SHOP);
  Put('src\uDesk.pas', DESK);
  Reindex;
end;

procedure TDocSiteFx.Reindex;
begin
  var Res:= Run(['index', P('src'), '--db', Db]);
  Assert.AreEqual(0, Res.Code, 'index: ' + Res.Out);
end;

function TDocSiteFx.Site(const pMore: array of string): TC4Res;
begin
  var Args: TArray<string>:= ['site', '--db', Db, '--output', P(SITE_DIR)];
  for var A in pMore do
    Args:= Args + [A];
  Result:= Run(Args);
  if (Result.Code <> 0) and Result.Out.Contains('Graphviz') then
    Assert.Pass(NO_DOT);
end;

function TDocSiteFx.Page(const pUrl: string): string;
begin
  var Path:= TPath.Combine(P(SITE_DIR), pUrl.Replace('/', '\'));
  Assert.IsTrue(TFile.Exists(Path), 'the page ' + pUrl);
  Result:= TFile.ReadAllText(Path, TEncoding.UTF8);
end;

function TDocSiteFx.Member(const pUrl, pAnchor: string): string;
begin
  var Html:= Page(pUrl);
  var Start:= Html.IndexOf('<section class="member" id="' + pAnchor + '">');
  Assert.IsTrue(Start >= 0, pAnchor + ' on ' + pUrl);
  Result:= Html.Substring(Start, Html.IndexOf('</section>', Start) - Start);
end;

end.