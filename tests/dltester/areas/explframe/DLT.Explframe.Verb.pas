unit DLT.Explframe.Verb;

/// <summary>The frame of the explorer verb: same index, same bytes; the exit codes; the links of the model; a page without paths.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>The explorer verb from the command line, and the parts every explorer lane uses.</summary>
  [TestFixture]
  [Category('explframe')]
  TDLExplorerVerbTest = class
  strict private
    FFx: TT4e7Fx;
    function Make(const pDb, pFile: string; const pExtra: array of string): string;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Two runs, and a run on an index built again, give the same bytes; one more uses entry changes them.</summary>
    [Test] procedure SameIndexSameBytes;
    /// <summary>An index whose units were written in another order has other database ids and gives the same bytes.</summary>
    [Test] procedure OtherDatabaseIdsSameBytes;
    /// <summary>The page names every own unit and links it to its source; the data stands in the page.</summary>
    [Test] procedure PageListsTheUnits;
    /// <summary>A uses entry is a link; units that only share the method name Create have none.</summary>
    [Test] procedure LinksComeFromUses;
    /// <summary>Every unit is in exactly one area, and the first map reaches every area.</summary>
    [Test] procedure EveryUnitHasAnArea;
    /// <summary>--no-source-links leaves no drive letter and no link in page and JSON; without it both are there.</summary>
    [Test] procedure NoSourceLinksLeavesNoPath;
    /// <summary>Exit 0, 1, 2 and 3; nothing is written after exit 2.</summary>
    [Test] procedure ExitCodes;
    /// <summary>Without --output the page goes to stdout, the same bytes as the file.</summary>
    [Test] procedure StdoutHoldsThePage;
    /// <summary>MakeShareable clears every path of a full model and keeps the rest; a web address stays.</summary>
    [Test] procedure ShareableModelHasNoPath;
    /// <summary>Markup in a comment is text on the page and cannot end the data element; nothing is fetched.</summary>
    [Test] procedure MarkupInTextsIsShownAsText;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T2c4.Common,
  DLT.Explframe.Fixture,
  DRagLint.Explorer.Types,
  DRagLint.Explorer.Share,
  DRagLint.Explorer.Html,
  DRagLint.Explorer.TourHtml,
  DRagLint.Explorer.Page;

const
  DRIVE = '(?<![A-Za-z])[A-Za-z]:(?:[\\/]|%5C)';
  OWN_UNITS = 8;

procedure TDLExplorerVerbTest.Setup;
begin
  FFx:= TT4e7Fx.Create('explframe');
end;

procedure TDLExplorerVerbTest.TearDown;
begin
  FFx.Free;
end;

{ runs the verb with --output and returns the file }
function TDLExplorerVerbTest.Make(const pDb, pFile: string; const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['explorer', '--db', pDb, '--output', FFx.P(pFile)];
  for var Extra in pExtra do
    Args:= Args + [Extra];
  var Res:= FFx.Run(Args);
  Assert.AreEqual(0, Res.Code, 'explorer: ' + Res.Out);
  Assert.Contains(Res.Out, ' units, ', 'the summary line');
  Result:= FFx.Text(pFile);
end;

procedure TDLExplorerVerbTest.SameIndexSameBytes;
begin
  TExplorerFixture.IndexShop(FFx, FFx.P('a\Shop.sqlite'));
  var First:= Make(FFx.P('a\Shop.sqlite'), '1.html', []);
  Assert.AreEqual(First, Make(FFx.P('a\Shop.sqlite'), '2.html', []), 'second run');
  TExplorerFixture.Reindex(FFx, FFx.P('b\Shop.sqlite'));
  Assert.AreEqual(First, Make(FFx.P('b\Shop.sqlite'), '3.html', []), 'index built again');
  FFx.Put('src\Shop.Types.pas', 'unit Shop.Types;'#10'interface'#10'type'#10'  TPieces = type Integer;'#10'implementation'#10 +
    'uses Shop.Tables;'#10'end.'#10);
  TExplorerFixture.Reindex(FFx, FFx.P('b\Shop.sqlite'));
  Assert.AreNotEqual(First, Make(FFx.P('b\Shop.sqlite'), '4.html', []), 'one more uses entry');
end;

procedure TDLExplorerVerbTest.OtherDatabaseIdsSameBytes;
const
  CLASS_IDS = 'SELECT group_concat(id) FROM (SELECT id FROM symbols WHERE kind = ''class'' ORDER BY qualified_name, start_line)';
begin
  TExplorerFixture.IndexShop(FFx, FFx.P('a\Shop.sqlite'));
  var First:= Make(FFx.P('a\Shop.sqlite'), '1.json', ['--json']);
  { build b without Shop.Orders, then with it: its rows come last }
  var Orders:= FFx.Text('src\core\Shop.Orders.pas');
  FFx.Put('src\core\Shop.Orders.pas', 'unit Shop.Orders;'#10'interface'#10'implementation'#10'end.'#10);
  TExplorerFixture.Reindex(FFx, FFx.P('b\Shop.sqlite'));
  FFx.Put('src\core\Shop.Orders.pas', Orders);
  TExplorerFixture.Reindex(FFx, FFx.P('b\Shop.sqlite'));
  var IdsA:= FFx.Run(['sql', '--query', CLASS_IDS, '--db', FFx.P('a\Shop.sqlite'), '--json']).J.GetValue<string>('rows[0][0]');
  var IdsB:= FFx.Run(['sql', '--query', CLASS_IDS, '--db', FFx.P('b\Shop.sqlite'), '--json']).J.GetValue<string>('rows[0][0]');
  Assert.AreNotEqual(IdsA, IdsB, 'the two indexes must differ in their ids');
  Assert.AreEqual(First, Make(FFx.P('b\Shop.sqlite'), '2.json', ['--json']));
end;

procedure TDLExplorerVerbTest.PageListsTheUnits;
begin
  TExplorerFixture.IndexShop(FFx, FFx.Db);
  var Page:= Make(FFx.Db, 'shop.html', []);
  for var Name in TArray<string>.Create('Shop', 'Shop.Login', 'Shop.Main', 'Shop.Orders', 'Shop.Prices', 'Shop.Stock', 'Shop.Tables',
    'Shop.Types') do
    Assert.Contains(Page, '"name":"' + Name + '"', 'data of ' + Name);
  Assert.Contains(Page, 'href="draglint://open?file=', 'source link');
  Assert.Contains(Page, '["TOrderBook",0,');
  Assert.AreEqual(1, TRegEx.Matches(Page, '\["TOrderBook"').Count, 'a forward declaration is no second class');
end;

function UnitAt(const pDoc: TJSONValue; const pName: string): Integer;
begin
  var Units:= pDoc.GetValue<TJSONArray>('units');
  for var I:= 0 to Units.Count - 1 do
    if Units[I].GetValue<string>('name') = pName then
      Exit(I);
  Result:= -1;
end;

function HasLink(const pDoc: TJSONValue; const pFrom, pTo: string): Boolean;
begin
  Result:= False;
  for var Link in pDoc.GetValue<TJSONArray>('links') do
    if (Link.GetValue<Integer>('from') = UnitAt(pDoc, pFrom)) and (Link.GetValue<Integer>('to') = UnitAt(pDoc, pTo)) then
      Exit(True);
end;

procedure TDLExplorerVerbTest.LinksComeFromUses;
begin
  TExplorerFixture.IndexShop(FFx, FFx.Db);
  var Doc:= TJSONObject.ParseJSONValue(Make(FFx.Db, 'shop.json', ['--json']));
  try
    Assert.IsNotNull(Doc, 'the JSON can be read');
    Assert.AreEqual('drag-lint.explorer/1', Doc.GetValue<string>('schema'));
    Assert.IsTrue(HasLink(Doc, 'Shop.Orders', 'Shop.Stock'), 'uses in the interface');
    Assert.IsTrue(HasLink(Doc, 'Shop.Stock', 'Shop.Tables'), 'uses in the implementation');
    Assert.IsFalse(HasLink(Doc, 'Shop.Stock', 'Shop.Orders'), 'the other direction');
    Assert.IsFalse(HasLink(Doc, 'Shop.Orders', 'Shop.Tables'), 'only the name Create is shared');
  finally
    Doc.Free;
  end;
end;

procedure TDLExplorerVerbTest.EveryUnitHasAnArea;
begin
  TExplorerFixture.IndexShop(FFx, FFx.Db);
  var Doc:= TJSONObject.ParseJSONValue(Make(FFx.Db, 'shop.json', ['--json']));
  try
    var Seen:= 0;
    var Areas:= Doc.GetValue<TJSONArray>('areas');
    for var A:= 0 to Areas.Count - 1 do
      for var U in Areas[A].GetValue<TJSONArray>('units') do
      begin
        Inc(Seen);
        Assert.AreEqual(A, Doc.GetValue<Integer>('units[' + U.Value + '].area'), 'area of unit ' + U.Value);
      end;
    Assert.AreEqual(OWN_UNITS, Seen, 'units in areas');
    Assert.AreEqual(OWN_UNITS, Doc.GetValue<TJSONArray>('units').Count, 'own units');
    Assert.IsTrue(Doc.GetValue<TJSONArray>('maps[0].boxes').Count > 0, 'the first map has boxes');
  finally
    Doc.Free;
  end;
end;

procedure TDLExplorerVerbTest.NoSourceLinksLeavesNoPath;
begin
  TExplorerFixture.IndexShop(FFx, FFx.Db);
  for var Kind in TArray<string>.Create('page', '--json') do
  begin
    var Extra: TArray<string>:= [];
    if Kind = '--json' then
      Extra:= [Kind];
    var Full:= Make(FFx.Db, 'full.txt', Extra);
    Assert.IsTrue(TRegEx.IsMatch(Full, DRIVE), 'control: the paths are there ' + Kind);
    var Shared:= Make(FFx.Db, 'shared.txt', Extra + ['--no-source-links']);
    Assert.IsFalse(TRegEx.IsMatch(Shared, DRIVE), 'drive letter: ' + TRegEx.Match(Shared, '.{0,40}' + DRIVE + '.{0,40}').Value);
    Assert.DoesNotContain(Shared, 'draglint:');
    Assert.DoesNotContain(Shared, 'vscode:');
    Assert.Contains(Shared, 'core/Shop.Orders.pas', 'the relative path stays');
  end;
end;

procedure TDLExplorerVerbTest.ExitCodes;
begin
  TExplorerFixture.IndexShop(FFx, FFx.Db);
  Assert.AreEqual(3, FFx.Run(['explorer', '--db', FFx.Db, '--nonsense']).Code, 'unknown flag');
  Assert.AreEqual(2, FFx.Run(['explorer']).Code, 'no index named');
  Assert.AreEqual(2, FFx.Run(['explorer', '--db', FFx.P('none.sqlite'), '--output', FFx.P('no.html')]).Code, 'no such index');
  FFx.Put('docs\notes.md', '# Notes'#10);
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('docs'), '--db', FFx.P('docs.sqlite')]).Code, 'index without units');
  var Empty:= FFx.Run(['explorer', '--db', FFx.P('docs.sqlite'), '--output', FFx.P('no.html')]);
  Assert.AreEqual(2, Empty.Code, 'an index without units: ' + Empty.Out);
  Assert.AreEqual(2, FFx.Run(['explorer', '--db', FFx.Db, '--output', FFx.Db]).Code, 'the index as the output');
  Assert.IsFalse(FileExists(FFx.P('no.html')), 'nothing is written after exit 2');
  FFx.Put('broken.sqlite', 'this is no index');
  Assert.AreEqual(1, FFx.Run(['explorer', '--db', FFx.P('broken.sqlite')]).Code, 'not an index');
  Assert.AreEqual(1, FFx.Run(['explorer', '--db', FFx.Db, '--output', FFx.P('docs\notes.md\x.html')]).Code, 'cannot write: the folder is a file');
  Assert.AreEqual(0, FFx.Run(['explorer', '--db', FFx.Db, '--output', FFx.P('no\such\folder\x.html')]).Code, 'a missing folder is made');
  Assert.IsTrue(FileExists(FFx.P('no\such\folder\x.html')), 'the page is in the new folder');
  Assert.AreEqual(0, FFx.Run(['explorer', '--db', FFx.Db, '--output', FFx.P('yes.html')]).Code, 'control');
end;

procedure TDLExplorerVerbTest.StdoutHoldsThePage;
begin
  TExplorerFixture.IndexShop(FFx, FFx.Db);
  var Page:= Make(FFx.Db, 'shop.html', []);
  FFx.OutOnly:= True;
  Assert.AreEqual(Page.Replace(#13, '').Trim, FFx.Run(['explorer', '--db', FFx.Db]).Out.Replace(#13, '').Trim);
end;

procedure TDLExplorerVerbTest.ShareableModelHasNoPath;
begin
  var Model:= TExplorerFixture.SampleModel;
  Assert.IsTrue(TRegEx.IsMatch(ExplorerPageHtml(Model, TourHtml(Model)), DRIVE), 'control: the model has paths');
  MakeShareable(Model);
  var Page:= ExplorerPageHtml(Model, TourHtml(Model));
  Assert.IsFalse(TRegEx.IsMatch(Page, DRIVE), TRegEx.Match(Page, '.{0,40}' + DRIVE + '.{0,40}').Value);
  Assert.IsFalse(TRegEx.IsMatch(Model.Facts.ReadmeText, DRIVE), Model.Facts.ReadmeText);
  Assert.Contains(Page, 'One order book.', 'other texts stay');
  Assert.AreEqual('see [path] and [path], https://example.org/a', WithoutPaths('see C:\a\b.txt and \\server\share\c, https://example.org/a'));
end;

procedure TDLExplorerVerbTest.MarkupInTextsIsShownAsText;
begin
  var Model:= TExplorerFixture.SampleModel;
  var Page:= ExplorerPageHtml(Model, TourHtml(Model));
  Assert.Contains(Page, '&lt;script&gt;alert(1)&lt;/script&gt;');
  Assert.DoesNotContain(Page, '<script>alert(1)');
  Assert.Contains(Page, '\u003cscript>alert(1)\u003c');
  Assert.IsFalse(TRegEx.IsMatch(Page, 'https?:|\ssrc='), 'nothing is fetched');
  Assert.Contains(Page, 'id="step-1"', 'the tour is on the page');
  Assert.AreEqual('#unit=core/Book.pas', UnitHash(Model.Units[0]));
  Assert.AreEqual('#area=core', AreaHash(Model.Areas[1]));
  Assert.AreEqual('#tour=1', TourHash(1));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLExplorerVerbTest);

end.