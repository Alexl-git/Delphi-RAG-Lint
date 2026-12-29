unit DLT.V314renunit.Lab;

/// <summary>A small project with a unit `Shop.Orders` that is named in every way a project can name a unit.</summary>

interface

uses
  System.JSON,
  System.Generics.Collections;

const
  /// <summary>The unit of the project that the tests rename.</summary>
  OLD_UNIT = 'Shop.Orders';
  /// <summary>Its new name.</summary>
  NEW_UNIT = 'Store.Sales.Orders';

type
  /// <summary>One scratch project; Free removes it.</summary>
  TRenUnitLab = class
  strict private
    FWork: string;
    FExit: Integer;
    FText: string;
    FPlatform: string;
  public
    /// <summary>What --platform says; '' leaves the option out.</summary>
    property Platform: string write FPlatform;
    /// <summary>Writes the project.</summary>
    constructor Create;
    /// <summary>Removes the folder.</summary>
    destructor Destroy; override;
    /// <summary>A path in the folder.</summary>
    /// <param name="pName">Relative path.</param>
    /// <returns>Full path.</returns>
    function P(const pName: string): string;
    /// <summary>Writes a file.</summary>
    /// <param name="pName">Relative path.</param>
    /// <param name="pText">Text; ^ is a line break.</param>
    procedure Put(const pName, pText: string);
    /// <summary>Replaces text in a file; the text must be there.</summary>
    /// <param name="pName">Relative path.</param>
    /// <param name="pOld">Old text; ^ is a line break.</param>
    /// <param name="pNew">New text.</param>
    procedure Change(const pName, pOld, pNew: string);
    /// <summary>The text of a file.</summary>
    /// <param name="pName">Relative path.</param>
    /// <returns>The text with ^ for each line break.</returns>
    function Get(const pName: string): string;
    /// <summary>Indexes the project App.</summary>
    procedure Index;
    /// <summary>Runs `rename --kind unit` on App.</summary>
    /// <param name="pTo">New name.</param>
    /// <param name="pMore">More arguments.</param>
    /// <returns>Everything it printed.</returns>
    function Rename(const pTo: string; const pMore: TArray<string> = nil): string;
    /// <summary>The JSON plan.</summary>
    /// <param name="pTo">New name.</param>
    /// <param name="pMore">More arguments.</param>
    /// <returns>The document; the caller frees it.</returns>
    function Plan(const pTo: string; const pMore: TArray<string> = nil): TJSONObject;
    /// <summary>The places of a plan as `file:line:col old>new kind`, one per line.</summary>
    /// <param name="pPlan">The plan.</param>
    /// <returns>Text.</returns>
    function Places(pPlan: TJSONObject): string;
    /// <summary>The refusals of a plan as `kind file:line`, one per line.</summary>
    /// <param name="pPlan">The plan.</param>
    /// <returns>Text.</returns>
    function Refusals(pPlan: TJSONObject): string;
    /// <summary>Every source file with its bytes.</summary>
    /// <returns>Relative path in lower case and content; the caller frees it.</returns>
    function Snapshot: TDictionary<string, string>;
    /// <summary>Whether the sources are as in a snapshot.</summary>
    /// <param name="pBefore">The snapshot.</param>
    /// <returns>'' or what differs.</returns>
    function Differences(pBefore: TDictionary<string, string>): string;
    /// <summary>The folder.</summary>
    property Work: string read FWork;
    /// <summary>The exit code of the last run.</summary>
    property LastExit: Integer read FExit;
    /// <summary>The output of the last run.</summary>
    property LastText: string read FText;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  DLT.Engine,
  DLT.WorkDir,
  DUnitX.TestFramework;

const
  AREA = 'v314renunit';
  LINE_BREAK = #13#10;
  SOURCE_EXTENSIONS: array[0..8] of string = ('.pas', '.dpr', '.dpk', '.dproj', '.dfm', '.inc', '.groupproj', '.res', '.txt');
  PROJECT = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">^  <PropertyGroup>^    <ProjectGuid>{0A5F3C52-1111-4B0E-9F51-3140A5F3C520}</ProjectGuid>^' +
    '    <MainSource>%s</MainSource>^    <ProjectVersion>20.3</ProjectVersion>^    <Config Condition="''$(Config)''==''''">Debug</Config>^' +
    '    <Platform Condition="''$(Platform)''==''''">Win64</Platform>^    <AppType>%s</AppType>^    <FrameworkType>None</FrameworkType>^' +
    '    <DCC_Namespace>System;Shop;$(DCC_Namespace)</DCC_Namespace>^    <DCC_DcuOutput>.\dcu</DCC_DcuOutput>^    <DCC_ExeOutput>.\out</DCC_ExeOutput>^' +
    '    <DCC_BplOutput>.\out</DCC_BplOutput>^    <DCC_DcpOutput>.\out</DCC_DcpOutput>^    <DCC_Define>FAST;$(DCC_Define)</DCC_Define>^  </PropertyGroup>^  <ItemGroup>^' +
    '    <DelphiCompile Include="$(MainSource)">^      <MainSource>MainSource</MainSource>^    </DelphiCompile>^%s  </ItemGroup>^' +
    '  <Import Project="$(BDS)\Bin\CodeGear.Delphi.Targets" Condition="Exists(''$(BDS)\Bin\CodeGear.Delphi.Targets'')"/>^</Project>^';
  ORDERS_REFERENCE = '    <DCCReference Include="src\Shop.Orders.pas">^      <Form>OrderData</Form>^      <FormType>dfm</FormType>^      <DesignClass>TDataModule</DesignClass>^    </DCCReference>^';

constructor TRenUnitLab.Create;
begin
  inherited Create;
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.CreateDirectory(P('src'));
  FPlatform:= 'win64';
  Put('App.dpr', 'program App;^^{$APPTYPE CONSOLE}^^uses^  Shop.Orders in ''src\Shop.Orders.pas'' {OrderData: TDataModule},^  Buyer in ''Buyer.pas'';^^{$R *.res}^^begin^' +
    '  Writeln(Shop.Orders.Total(2) + Buyer.Buy);^end.^');
  Put('App.dproj', Format(PROJECT, ['App.dpr', 'Console', ORDERS_REFERENCE + '    <DCCReference Include="Buyer.pas"/>^']));
  Put('src\Shop.Orders.pas', 'unit Shop.Orders;^^interface^^uses^  Classes;^^type^  TOrderData = class(TDataModule)^  end;^^/// <summary>See <see cref="Shop.Orders.TOrderData"/>; Shop.Orders is old.</summary>^' +
    'function Total(A: Integer): Integer;^^implementation^^{$R *.dfm}^{$I Shop.Orders.inc}^^function Total(A: Integer): Integer;^begin^  Result:= A * Shop.Orders.FACTOR;^end;^^end.^');
  Put('src\Shop.Orders.dfm', 'object OrderData: TOrderData^  Height = 150^  Width = 215^end^');
  Put('src\Shop.Orders.inc', 'const FACTOR = 3; // of the unit^');
  Put('Buyer.pas', 'unit Buyer;^^interface^^function Buy: Integer;^^implementation^^uses^  SysUtils, { the shop } Orders;^^function Buy: Integer;^var^  Data: Orders.TOrderData;^begin^' +
    '  Data:= nil;^  Data.Free;^  // Shop.Orders.Total in a comment^  Result:= Orders . Total(1) + Total(2) + Length(''Shop.Orders.Total'');^end;^^end.^');
end;

destructor TRenUnitLab.Destroy;
begin
  TDLWorkDir.Drop(FWork);
  inherited;
end;

function TRenUnitLab.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TRenUnitLab.Put(const pName, pText: string);
begin
  TFile.WriteAllText(P(pName), pText.Replace('^', LINE_BREAK), TEncoding.ANSI);
end;

function TRenUnitLab.Get(const pName: string): string;
begin
  Result:= TFile.ReadAllText(P(pName), TEncoding.ANSI).Replace(LINE_BREAK, '^');
end;

procedure TRenUnitLab.Change(const pName, pOld, pNew: string);
begin
  var Text:= Get(pName);
  Assert.IsTrue(Text.Contains(pOld), pName + ' has no ' + pOld);
  Put(pName, Text.Replace(pOld, pNew));
end;

procedure TRenUnitLab.Index;
begin
  var Ran:= TDLEngine.Run(['index', '--project', P('App.dproj'), '--db', P('app.sqlite'), '--library-db', 'none'], FWork);
  Assert.AreEqual(0, Ran.ExitCode, Ran.Both);
end;

function TRenUnitLab.Rename(const pTo: string; const pMore: TArray<string>): string;
begin
  if not TFile.Exists(P('app.sqlite')) then Index;
  var Args: TArray<string>:= ['rename', '--kind', 'unit', '--name', OLD_UNIT, '--to', pTo, '--project', P('App.dproj'), '--db', P('app.sqlite'), '--library-db', 'none'];
  if FPlatform <> '' then Args:= Args + ['--platform', FPlatform];
  var Ran:= TDLEngine.Run(Args + pMore, FWork);
  FExit:= Ran.ExitCode;
  FText:= Ran.Both;
  Result:= string.Join(LINE_BREAK, Ran.OutLines);
end;

function TRenUnitLab.Plan(const pTo: string; const pMore: TArray<string>): TJSONObject;
begin
  var Text:= Rename(pTo, ['--plan', '--json'] + pMore);
  Result:= TJSONObject.ParseJSONValue(Text) as TJSONObject;
  Assert.IsNotNull(Result, FText);
end;

function TRenUnitLab.Places(pPlan: TJSONObject): string;
begin
  Result:= '';
  for var Item in pPlan.GetValue<TJSONArray>('places') do
    Result:= Result + Format('%s:%s:%s %s>%s %s', [Item.GetValue<string>('file').Substring(Length(FWork) + 1), Item.GetValue<string>('line'), Item.GetValue<string>('col'),
      Item.GetValue<string>('old'), Item.GetValue<string>('new'), Item.GetValue<string>('kind')]) + LINE_BREAK;
end;

function TRenUnitLab.Refusals(pPlan: TJSONObject): string;
begin
  Result:= '';
  for var Item in pPlan.GetValue<TJSONArray>('refusals') do
    Result:= Result + Format('%s %s:%s', [Item.GetValue<string>('kind'), ExtractFileName(Item.GetValue<string>('file')), Item.GetValue<string>('line')]) + LINE_BREAK;
end;

function TRenUnitLab.Snapshot: TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  for var Path in TDirectory.GetFiles(FWork, '*', TSearchOption.soAllDirectories) do
    if MatchText(ExtractFileExt(Path), SOURCE_EXTENSIONS) and not Path.Contains('\dcu\') and not Path.Contains('\out\') and not SameText(ExtractFileName(Path), 'App.res') then
      Result.Add(Path, TEncoding.ANSI.GetString(TFile.ReadAllBytes(Path)));
end;

function TRenUnitLab.Differences(pBefore: TDictionary<string, string>): string;
begin
  Result:= '';
  var Now_:= Snapshot;
  try
    for var Pair in pBefore do
      if not Now_.ContainsKey(Pair.Key) then Result:= Result + ' gone: ' + Pair.Key
      else if Now_[Pair.Key] <> Pair.Value then Result:= Result + ' changed: ' + Pair.Key;
    for var Path in Now_.Keys do
      if not pBefore.ContainsKey(Path) then Result:= Result + ' new: ' + Path;
  finally
    Now_.Free;
  end;
end;

end.
