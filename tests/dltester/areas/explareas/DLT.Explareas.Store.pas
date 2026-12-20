unit DLT.Explareas.Store;

/// <summary>LoadExplorerModel on the small shop project: links, summaries and the facts for the tour.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common,
  DRagLint.Explorer.Types;

type
  /// <summary>What the explorer reads from an index.</summary>
  [TestFixture]
  [Category('explareas')]
  TDLExplorerStoreTest = class
  strict private
    FFx: TT4e7Fx;
    FModel: TExplorerModel;
    FLoads: Integer;
    procedure Load;
    function Named(const pName: string): Integer;
    function SummaryOf(const pName: string): string;
    function CallsOf(const pFrom, pTo: string): Integer;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A link holds the calls that the index resolved; units that only share the name Create have none.</summary>
    [Test] procedure LinksHoldResolvedCalls;
    /// <summary>A unit shows its own DocInsight text, else the one of its main class, else its header comment; a generated line
    /// is never shown.</summary>
    [Test] procedure SummaryNamesItsSource;
    /// <summary>Licence, frame, lint mark, directive and code at the top of a unit are no summary; the sentence after them is.</summary>
    [Test] procedure HeaderNoiseIsSkipped;
    /// <summary>Work items, versions and dates around a sentence are cut off; a banner, a change log, a compiler note and a list
    /// are no summary.</summary>
    [Test] procedure WorkItemsAreCutOff;
    /// <summary>The main class is named like the unit or is the only one; an exception class and one of several others are not it.
    /// A text that a tool wrote twice is shown once.</summary>
    [Test] procedure OnlyTheMainClassSpeaks;
    /// <summary>README, program file, created forms with all events of the .dfm, tables and routines.</summary>
    [Test] procedure FactsOfTheShop;
    /// <summary>A table names the units of its routines, most routines first, ties by position, at most five.</summary>
    [Test] procedure TableNamesItsUnits;
    /// <summary>A unit that only the .dproj names, and a unit that no project file names but that stands below the project's
    /// folders, are own units; vendored code and a unit of another folder are left out and counted.</summary>
    [Test] procedure OwnUnitsBeyondTheProgramFile;
    /// <summary>A console program without README and tables has empty facts, not wrong ones.</summary>
    [Test] procedure FactsAreEmptyWithoutData;
  end;

implementation

uses
  System.SysUtils,
  DLT.Explframe.Fixture,
  DRagLint.Explorer.Store;

const
  MAIN_EVENTS = 3;
  KINDS: array[TExplorerSummaryKind] of string = ('none', 'doc', 'class', 'header');

procedure TDLExplorerStoreTest.Setup;
begin
  FFx:= TT4e7Fx.Create('explareas');
end;

procedure TDLExplorerStoreTest.TearDown;
begin
  FFx.Free;
end;

procedure TDLExplorerStoreTest.Load;
begin
  { a new index each time: an edit of the same length within one second looks unchanged to an incremental run }
  Inc(FLoads);
  var Db:= FFx.P('db' + IntToStr(FLoads) + '\Shop.sqlite');
  TExplorerFixture.Reindex(FFx, Db);
  FModel:= LoadExplorerModel(Db);
end;

function TDLExplorerStoreTest.Named(const pName: string): Integer;
begin
  for var U:= 0 to High(FModel.Units) do
    if FModel.Units[U].Name = pName then
      Exit(U);
  Assert.Fail('no unit ' + pName);
  Result:= EXPLORER_NONE;
end;

function TDLExplorerStoreTest.SummaryOf(const pName: string): string;
begin
  var Summary:= FModel.Units[Named(pName)].Summary;
  Result:= KINDS[Summary.Kind] + '|' + Summary.Source + '|' + Summary.Text;
end;

function TDLExplorerStoreTest.CallsOf(const pFrom, pTo: string): Integer;
begin
  for var Link in FModel.Links do
    if (Link.FromUnit = Named(pFrom)) and (Link.ToUnit = Named(pTo)) then
      Exit(Link.Calls);
  Result:= EXPLORER_NONE;
end;

procedure TDLExplorerStoreTest.LinksHoldResolvedCalls;
begin
  FFx.CopyFixture('tests\fixtures\explorer', 'src');
  Load;
  Assert.AreEqual(2, CallsOf('Shop.Stock', 'Shop.Tables'), 'LoadPieces and SavePieces');
  Assert.AreEqual(0, CallsOf('Shop.Orders', 'Shop.Types'), 'uses without a call');
  Assert.AreEqual(EXPLORER_NONE, CallsOf('Shop.Orders', 'Shop.Tables'), 'only the name Create is shared');
  Assert.AreEqual(5, FModel.Units[Named('Shop.Types')].Users, 'users of Shop.Types');
end;

procedure TDLExplorerStoreTest.SummaryNamesItsSource;
begin
  FFx.CopyFixture('tests\fixtures\explorer', 'src');
  Load;
  Assert.AreEqual('doc||Types that every part of the shop uses.', SummaryOf('Shop.Types'));
  Assert.AreEqual('class|TShopTables|One connection to the shop database; the old file is C:\Shop\shop.fdb.', SummaryOf('Shop.Tables'));
  Assert.AreEqual('header||Prices and discounts.', SummaryOf('Shop.Prices'));
  Assert.AreEqual('class|TMainForm|The main window: stock and orders.', SummaryOf('Shop.Main'));
  Assert.AreEqual('none||', SummaryOf('Shop.Stock'), 'only a generated comment');
  Assert.AreEqual('none||', SummaryOf('Shop'));
end;

procedure TDLExplorerStoreTest.HeaderNoiseIsSkipped;
const
  TAIL = #10'interface'#10'implementation'#10'end.'#10;
begin
  FFx.CopyFixture('tests\fixtures\explorer', 'src');
  FFx.Put('src\Shop.Types.pas', 'unit Shop.Types; // dl:ok some-rule@1234 -- REVIEWED by hand for this unit'#10#10 +
    '{ Copyright (c) 2020 by Somebody. All rights reserved. }'#10'{$R-}'#10#10 +
    '{*******************************}'#10'{  Shop.Types                   }'#10'{*******************************}'#10#10 +
    '// X:= Y + Z;'#10#10'// Shop.Types -- counts the pieces, e.g. Nails'#10'// and screws. More text follows here.'#10 + TAIL);
  FFx.Put('src\core\Shop.Prices.pas', 'unit Shop.Prices;'#10'{ Licensed under the Shop Licence, see the file. }'#10 + TAIL);
  Load;
  Assert.AreEqual('header||counts the pieces, e.g. Nails and screws.', SummaryOf('Shop.Types'));
  Assert.AreEqual('none||', SummaryOf('Shop.Prices'), 'a licence only');
end;

procedure TDLExplorerStoreTest.WorkItemsAreCutOff;
const
  CASES: array[0..11, 0..1] of string = (
    ('drag-lint 1.56 -- lane AB-2 (gap G-51): the risk question of the shop (owner, 2026-11-02).', 'The risk question of the shop.'),
    ('drag-lint 1.56 -- lane SB-1: the 1.6 document of the shop. No clock -- no file.', 'The 1.6 document of the shop.'),
    ('2026-05-17 -- Headless test of the shop.', 'Headless test of the shop.'),
    ('Wave v151 lane FRAME', ''),
    ('MAIN-THREAD STACK RESERVE OF THE SHOP', ''),
    ('6/5/2002 12:37:38 PM checked in Change parameters to array', ''),
    ('You can add a symbol to the Conditional defines of the project.', ''),
    ('Wire format (every message, both directions):', ''),
    ('This file was generated from a type library of the shop.', ''),
    ('Part of the parity wave, see the plan of the shop.', ''),
    ('OPTRLIST -> Firebird roles of the shop.', 'OPTRLIST -> Firebird roles of the shop.'),
    ('List of all parts of a shop (VARCHAR key CODE).', 'List of all parts of a shop (VARCHAR key CODE).'));
begin
  FFx.CopyFixture('tests\fixtures\explorer', 'src');
  for var I:= 0 to High(CASES) do
  begin
    FFx.Put('src\Shop.Types.pas', 'unit Shop.Types;'#10#10'{ ' + CASES[I, 0] + ' }'#10#10'interface'#10'implementation'#10'end.'#10);
    Load;
    Assert.AreEqual((if CASES[I, 1] = '' then 'none||' else 'header||' + CASES[I, 1]), SummaryOf('Shop.Types'), CASES[I, 0]);
  end;
end;

procedure TDLExplorerStoreTest.OnlyTheMainClassSpeaks;

  function UnitWith(const pClasses: TArray<string>): string;
  begin
    Result:= 'unit Shop.Types;'#10'interface'#10'uses SysUtils;'#10'type'#10;
    for var Name in pClasses do
      Result:= Result + '  /// <summary>Text of ' + Name + ' in full.</summary>'#10'  ' + Name + ' = class'#10'  end;'#10;
    Result:= Result + 'implementation'#10'end.'#10;
  end;

begin
  FFx.CopyFixture('tests\fixtures\explorer', 'src');
  FFx.Put('src\Shop.Types.pas', UnitWith(['TCrate', 'TTypes']));
  Load;
  Assert.AreEqual('class|TTypes|Text of TTypes in full.', SummaryOf('Shop.Types'), 'named like the unit');
  FFx.Put('src\Shop.Types.pas', UnitWith(['TCrate', 'EShop']));
  Load;
  Assert.AreEqual('class|TCrate|Text of TCrate in full.', SummaryOf('Shop.Types'), 'the only class beside an exception');
  FFx.Put('src\Shop.Types.pas', UnitWith(['TCrate', 'TBarrel']));
  Load;
  Assert.AreEqual('none||', SummaryOf('Shop.Types'), 'one of several');
  FFx.Put('src\Shop.Types.pas', '/// <summary>Types of the shop floor <para><c>Types of the shop floor</c></para></summary>'#10 +
    'unit Shop.Types;'#10'interface'#10'implementation'#10'end.'#10);
  Load;
  Assert.AreEqual('doc||Types of the shop floor', SummaryOf('Shop.Types'), 'written twice');
end;

procedure TDLExplorerStoreTest.FactsOfTheShop;
begin
  FFx.CopyFixture('tests\fixtures\explorer', 'src');
  Load;
  Assert.AreEqual('Corner Shop', FModel.Facts.ReadmeTitle);
  Assert.AreEqual('Keeps the stock and the orders of a small shop.', FModel.Facts.ReadmeText);
  Assert.AreEqual(Named('Shop'), FModel.Facts.ProgramUnit);
  Assert.AreEqual(2, FModel.Facts.FormCount);
  Assert.AreEqual<Integer>(2, Length(FModel.Facts.CreatedForms), 'created forms');
  Assert.AreEqual('TLoginForm', FModel.Facts.CreatedForms[0].Name, 'source order');
  Assert.AreEqual(1, FModel.Facts.CreatedForms[0].WiredEvents);
  Assert.AreEqual(Named('Shop.Main'), FModel.Facts.CreatedForms[1].UnitIndex);
  Assert.AreEqual(MAIN_EVENTS, FModel.Facts.CreatedForms[1].WiredEvents);
  Assert.AreEqual<Integer>(1, Length(FModel.Facts.Tables), 'tables');
  Assert.AreEqual('STOCK', FModel.Facts.Tables[0].Name);
  Assert.AreEqual(2, FModel.Facts.Tables[0].Routines);
  Assert.AreEqual<Integer>(1, Length(FModel.Facts.Tables[0].Units), 'one unit with two routines');
  Assert.AreEqual(Named('Shop.Tables'), FModel.Facts.Tables[0].Units[0]);
  Assert.AreEqual('Shop.Orders.TOrderBook.Add', FModel.Facts.Routines[0].Name);
  Assert.AreEqual(3, FModel.Facts.Routines[0].DecisionPoints, 'three ifs');
  { an event of a button counts too }
  FFx.Put('src\ui\Shop.Login.dfm', 'object LoginForm: TLoginForm'#10'  OnShow = FormShow'#10'  object Go: TButton'#10 +
    '    OnClick = FormShow'#10'  end'#10'end'#10);
  Load;
  Assert.AreEqual(2, FModel.Facts.CreatedForms[0].WiredEvents, 'form and button');
end;

procedure TDLExplorerStoreTest.TableNamesItsUnits;
const
  ROUTINES: array[0..5] of Integer = (1, 1, 3, 1, 1, 1);
  FIRST = 'Shop.Sql2';
  ALL_ROUTINES = 8;
begin
  var Members:= '';
  for var I:= 0 to High(ROUTINES) do
  begin
    var Name:= 'Shop.Sql' + IntToStr(I);
    Members:= Members + (if I = 0 then '' else ', ') + Name + ' in ''' + Name + '.pas''';
    var Text:= 'unit ' + Name + ';'#10'interface'#10'implementation'#10'uses FireDAC.Comp.Client;'#10;
    for var R:= 1 to ROUTINES[I] do
      Text:= Text + 'procedure Run' + IntToStr(R) + '(Q: TFDQuery);'#10'begin'#10'  Q.SQL.Text:= ''SELECT A FROM CRATES'';'#10 +
        '  Q.Open;'#10'end;'#10;
    FFx.Put('src\' + Name + '.pas', Text + 'end.'#10);
  end;
  FFx.Put('src\Shop.dpr', 'program Shop;'#10'uses ' + Members + ';'#10'begin'#10'end.'#10);
  Load;
  Assert.AreEqual<Integer>(1, Length(FModel.Facts.Tables), 'tables');
  Assert.AreEqual('CRATES', FModel.Facts.Tables[0].Name);
  Assert.AreEqual(ALL_ROUTINES, FModel.Facts.Tables[0].Routines);
  var Units:= FModel.Facts.Tables[0].Units;
  Assert.AreEqual<Integer>(EXPLORER_TABLE_UNITS, Length(Units), 'six units, five shown');
  Assert.AreEqual(FIRST, FModel.Units[Units[0]].Name, 'most routines');
  for var I:= 2 to High(Units) do
    Assert.IsTrue(Units[I - 1] < Units[I], 'ties by position');
end;

procedure TDLExplorerStoreTest.OwnUnitsBeyondTheProgramFile;
const
  LEFT_OUT = 2;

  function UnitText(const pName, pUses: string): string;
  begin
    Result:= 'unit ' + pName + ';'#10'interface'#10 + pUses + #10'implementation'#10'end.'#10;
  end;

  function Has(const pName: string): Boolean;
  begin
    Result:= False;
    for var Item in FModel.Units do
      Result:= Result or (Item.Name = pName);
  end;

begin
  FFx.Put('src\Shop.dpr', 'program Shop;'#10'uses'#10'  Shop.Types in ''Shop.Types.pas'';'#10'begin'#10'end.'#10);
  FFx.Put('src\Shop.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>Shop.dpr</MainSource><DCC_UnitSearchPath>sub;third_party\kit;..\other</DCC_UnitSearchPath></PropertyGroup>' +
    '<ItemGroup><DelphiCompile Include="Shop.dpr"><MainSource>MainSource</MainSource></DelphiCompile>' +
    '<DCCReference Include="Shop.Types.pas"/><DCCReference Include="extra\Shop.Extra.pas"/></ItemGroup></Project>'#10);
  FFx.Put('src\Shop.Types.pas', UnitText('Shop.Types', 'uses Shop.Below, Kit, Other;'));
  FFx.Put('src\extra\Shop.Extra.pas', UnitText('Shop.Extra', 'uses Shop.Types;'));
  FFx.Put('src\sub\Shop.Below.pas', UnitText('Shop.Below', ''));
  FFx.Put('src\third_party\kit\Kit.pas', UnitText('Kit', ''));
  FFx.Put('other\Other.pas', UnitText('Other', ''));
  var Res:= FFx.IndexProj(FFx.P('src\Shop.dproj'), FFx.P('Shop.sqlite'), ['--library-db', 'none']);
  Assert.AreEqual(0, Res.Code, Res.Out);
  FModel:= LoadExplorerModel(FFx.P('Shop.sqlite'));
  Assert.IsTrue(Has('Shop.Types'), 'control: named in the .dpr');
  Assert.IsTrue(Has('Shop.Extra'), 'named only in the .dproj');
  Assert.IsTrue(Has('Shop.Below'), 'used, below the project folder');
  Assert.IsFalse(Has('Kit'), 'vendored');
  Assert.IsFalse(Has('Other'), 'another folder');
  Assert.AreEqual(LEFT_OUT, FModel.LeftOut);
end;

procedure TDLExplorerStoreTest.FactsAreEmptyWithoutData;
begin
  FFx.Put('src\Shop.dpr', 'program Shop;'#10'uses'#10'  Shop.Types in ''Shop.Types.pas'';'#10'begin'#10'end.'#10);
  FFx.Put('src\Shop.Types.pas', 'unit Shop.Types;'#10'interface'#10'implementation'#10'end.'#10);
  Load;
  Assert.AreEqual<Integer>(2, Length(FModel.Units), 'control: the project was read');
  Assert.AreEqual('', FModel.Facts.ReadmeTitle + FModel.Facts.ReadmeText);
  Assert.AreEqual(Named('Shop'), FModel.Facts.ProgramUnit);
  Assert.AreEqual<Integer>(0, FModel.Facts.FormCount + Length(FModel.Facts.CreatedForms) + Length(FModel.Facts.Tables) +
    Length(FModel.Facts.Routines));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLExplorerStoreTest);

end.
