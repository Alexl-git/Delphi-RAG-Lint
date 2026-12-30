unit DLT.V314renunit.Plan;

/// <summary>2.13 RENUNIT314: what `rename --kind unit` finds and what it refuses. Plans only; nothing is written or built.</summary>
/// <remarks>Category v314renunit.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V314renunit.Lab;

type
  /// <summary>The plan of a rename of a unit.</summary>
  [TestFixture]
  [Category('v314renunit')]
  TDLV314RenameUnitPlanTest = class
  strict private
    FLab: TRenUnitLab;
    procedure Edit(const pChange: string);
  public
    /// <summary>A project of its own.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Heading, uses, path, form entry, include, qualified names in both spellings and cref, each at its place, and nothing else.</summary>
    [Test] procedure EveryPlace;
    /// <summary>The .pas, the form and the include file get the new name.</summary>
    [Test] procedure FilesThatMove;
    /// <summary>A text and a comment with the name stay; the text is named in a note.</summary>
    [Test] procedure TextAndCommentStay;
    /// <summary>--in names the unit by its file.</summary>
    [Test] procedure ByFile;
    /// <summary>--preview-json has moved_to and writes nothing.</summary>
    [Test] procedure SharedPreview;
    /// <summary>Another file that has the name of the unit as something else keeps it.</summary>
    /// <param name="pChange">file|old|new, more than one with a tilde.</param>
    /// <param name="pAbsent">Text that no place may have.</param>
    [Test]
    [TestCase('a longer unit name', 'App.dpr|  Buyer in|  Shop.Orders.Old in ''Shop.Orders.Old.pas'',^  Buyer in~App.dpr|Buyer.Buy|Buyer.Buy + Shop.Orders.Old.Total~+Shop.Orders.Old.pas|unit Shop.Orders.Old;^interface^function Total: Integer;^' +
      'implementation^function Total: Integer; begin Result:= 1; end;^end.^#Shop.Orders.Old.pas', '#')]
    [TestCase('a local variable', 'Buyer.pas|  Data: Orders.TOrderData;|  Data: TOrderData; Orders: TThing;~Buyer.pas|Orders . Total(1)|Orders.Other~Buyer.pas|function Buy: Integer;^var|type TThing = record Other: Integer; end;^' +
      'function Buy: Integer;^var#Buyer.pas:22:12', '#')]
    procedure SomethingElse(const pChange, pAbsent: string);
    /// <summary>Whatever cannot be proved is refused with file and line, and the plan is marked not proved.</summary>
    /// <param name="pTo">The new name.</param>
    /// <param name="pChange">file|old|new.</param>
    /// <param name="pRefusal">kind file:line.</param>
    [Test]
    [TestCase('new name is no name', 'Store.2Sales##name-clash :0', '#')]
    [TestCase('new name is reserved', 'Store.begin##name-clash :0', '#')]
    [TestCase('the same name', 'Shop.Orders##name-clash Shop.Orders.pas:0', '#')]
    [TestCase('the file exists', 'Shop.Sales#+src\Shop.Sales.pas|unit Shop.Sales;^interface^implementation^end.^#unit-exists Shop.Sales.pas:0', '#')]
    [TestCase('the form file exists', 'Shop.Sales#+src\Shop.Sales.dfm|object X: TX^end^#unit-exists Shop.Sales.dfm:0', '#')]
    [TestCase('a unit elsewhere has it', 'Buyer##unit-exists Buyer.pas:0', '#')]
    [TestCase('an entry would mean it', 'Shop.SysUtils##name-clash Buyer.pas:10', '#')]
    [TestCase('its first word means something', 'Data.Orders##name-clash Buyer.pas:14', '#')]
    [TestCase('a global of another unit has it', 'Sales#+Globals.pas|unit Globals;^interface^type TList = record Count: Integer; end;^var Sales: TList;^implementation^end.^~Buyer.pas|SysUtils,|SysUtils, Globals,~Buyer.pas|Total(2)|Sales.Count#name-clash Buyer.pas:19', '#')]
    [TestCase('a branch nobody compiles', 'Shop.Sales#Buyer.pas|  Data:= nil;|{$IFDEF NEVER}^  Orders.Total(3);^{$ENDIF}^  Data:= nil;#inactive-branch Buyer.pas:17', '#')]
    [TestCase('an entry in such a branch', 'Shop.Sales#Buyer.pas| Orders;| {$IFDEF NEVER} Orders, {$ENDIF} Orders;#inactive-branch Buyer.pas:10', '#')]
    [TestCase('a name asked for in a directive', 'Shop.Sales#Buyer.pas|  Data:= nil;|{$IF Declared(Orders.Total)}^  Data:= nil;^{$ENDIF}#in-directive Buyer.pas:16', '#')]
    [TestCase('a lookup by text', 'Shop.Sales#Buyer.pas|''Shop.Orders.Total''|''Shop.Orders.TOrderData''#name-in-string Buyer.pas:19', '#')]
    procedure Refused(const pTo, pChange, pRefusal: string);
    /// <summary>The same places in a branch that is compiled, and a unit of the uses clause that keeps its meaning, are no reason.</summary>
    /// <param name="pTo">The new name.</param>
    /// <param name="pChange">file|old|new.</param>
    [Test]
    [TestCase('no change', 'Shop.Sales#', '#')]
    [TestCase('a compiled branch', 'Shop.Sales#Buyer.pas|  Data:= nil;|{$IFDEF FAST}^  Orders.Total(3);^{$ENDIF}^  Data:= nil;', '#')]
    [TestCase('a directive for another name', 'Shop.Sales#Buyer.pas|  Data:= nil;|{$IF Declared(Total)}^  Data:= nil;^{$ENDIF}', '#')]
    [TestCase('one word', 'Sales#', '#')]
    procedure Proved(const pTo, pChange: string);
    /// <summary>A read-only file is refused before anything is written.</summary>
    [Test] procedure ReadOnlyFile;
    /// <summary>A program and a unit that the project does not have are no unit to rename.</summary>
    /// <param name="pName">The name.</param>
    [Test]
    [TestCase('the program', 'App')]
    [TestCase('unknown', 'Shop.Nothing')]
    [TestCase('a library unit', 'System.SysUtils')]
    procedure NoSuchUnit(const pName: string);
    /// <summary>The target of a unit alias in the project file follows the unit.</summary>
    [Test] procedure UnitAlias;
    /// <summary>A named second project changes too; a member of the group that is not named is reported.</summary>
    /// <param name="pNamed">Whether --also-project names it.</param>
    [Test]
    [TestCase('named', 'True')]
    [TestCase('not named', 'False')]
    procedure SecondProject(pNamed: Boolean);
    /// <summary>Without --platform the plan reads the branches of the platform that the check build takes: the project's own.</summary>
    /// <param name="pSymbol">The symbol of the branch.</param>
    /// <param name="pRefusals">The expected refusals.</param>
    [TestCase('the platform of the project', 'WIN32,')]
    [TestCase('the other one', 'WIN64,inactive-branch Buyer.pas:17')]
    procedure PlatformOfTheProject(const pSymbol, pRefusals: string);
    /// <summary>A file is changed in the code page that the project declares; one with a byte that is no letter of it is left alone, and the plan
    /// says so.</summary>
    /// <param name="pPage">The declared page.</param>
    /// <param name="pByte">A byte above 127 in a comment of the file.</param>
    /// <param name="pRefusals">The expected refusals.</param>
    [TestCase('another page', '1251,228,')]
    [TestCase('a byte that is none of the page', '932,129,unreadable Buyer.pas:0')]
    [TestCase('the page of this PC', '1252,228,')]
    procedure DeclaredCodePage(const pPage: string; pByte: Integer; const pRefusals: string);
    /// <summary>The path of another unit whose name begins like this one is no text that stays behind.</summary>
    [Test] procedure PathOfAnotherUnit_IsNoNote;
    /// <summary>The dialog of the plugin: its command line, the new path, and how it shows a file that moves and the notes.</summary>
    [Test] procedure PluginDialog;
    /// <summary>The editor follows the file after a rename, also after a change of upper and lower case, and not when nothing was written.</summary>
    [Test] procedure EditorFollows;
    /// <summary>The MCP tool passes unit, new name, project and further projects on.</summary>
    [Test] procedure McpTool;
    /// <summary>A literal of several lines is text, whatever quotes it has.</summary>
    [Test] procedure LongLiteral;
    /// <summary>The refusal of `rename --kind symbol` for a unit names this verb.</summary>
    [Test] procedure SymbolRenamePointsHere;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.RenameUnitSpec,
  DRagLint.MCP.CliTools;

const
  EXIT_REFUSED = 2;
  CRLF = #13#10;

procedure TDLV314RenameUnitPlanTest.Setup;
begin
  FLab:= TRenUnitLab.Create;
end;

procedure TDLV314RenameUnitPlanTest.TearDown;
begin
  FreeAndNil(FLab);
end;

{ file|old|new replaces, +file|text writes; a tilde parts two of them. }
procedure TDLV314RenameUnitPlanTest.Edit(const pChange: string);
begin
  if pChange = '' then Exit;
  for var Item in pChange.Split(['~']) do
  begin
    var Parts:= Item.Split(['|']);
    if Item.StartsWith('+') then FLab.Put(Parts[0].Substring(1), Parts[1]) else FLab.Change(Parts[0], Parts[1], Parts[2]);
  end;
end;

procedure TDLV314RenameUnitPlanTest.EveryPlace;
begin
  var Plan:= FLab.Plan(NEW_UNIT);
  try
    Assert.AreEqual('', FLab.Refusals(Plan));
    Assert.AreEqual(
      'App.dpr:6:3 Shop.Orders>Store.Sales.Orders uses' + CRLF +
      'App.dpr:6:23 Shop.Orders>Store.Sales.Orders path' + CRLF +
      'App.dpr:12:11 Shop.Orders>Store.Sales.Orders qualified' + CRLF +
      'App.dproj:21:32 Shop.Orders>Store.Sales.Orders project-file' + CRLF +
      'Buyer.pas:10:26 Orders>Store.Sales.Orders uses' + CRLF +
      'Buyer.pas:14:9 Orders>Store.Sales.Orders qualified' + CRLF +
      'Buyer.pas:19:12 Orders>Store.Sales.Orders qualified' + CRLF +
      'src\Shop.Orders.pas:1:6 Shop.Orders>Store.Sales.Orders heading' + CRLF +
      'src\Shop.Orders.pas:12:29 Shop.Orders>Store.Sales.Orders comment' + CRLF +
      'src\Shop.Orders.pas:18:5 Shop.Orders>Store.Sales.Orders directive' + CRLF +
      'src\Shop.Orders.pas:22:16 Shop.Orders>Store.Sales.Orders qualified' + CRLF, FLab.Places(Plan));
  finally
    Plan.Free;
  end;
end;

procedure TDLV314RenameUnitPlanTest.FilesThatMove;
begin
  var Plan:= FLab.Plan(NEW_UNIT);
  try
    var Names:= '';
    for var Item in Plan.GetValue<TJSONArray>('moves') do
      Names:= Names + ExtractFileName(Item.GetValue<string>('from')) + '>' + ExtractFileName(Item.GetValue<string>('to')) + ' ';
    Assert.AreEqual('Shop.Orders.pas>Store.Sales.Orders.pas Shop.Orders.dfm>Store.Sales.Orders.dfm Shop.Orders.inc>Store.Sales.Orders.inc ', Names);
  finally
    Plan.Free;
  end;
end;

procedure TDLV314RenameUnitPlanTest.TextAndCommentStay;
begin
  var Plan:= FLab.Plan(NEW_UNIT);
  try
    var Notes:= Plan.GetValue<TJSONArray>('notes').ToString;
    Assert.Contains(Notes, '''Shop.Orders.Total'' stays');
    Assert.DoesNotContain(FLab.Places(Plan), 'Buyer.pas:18:');
  finally
    Plan.Free;
  end;
end;

procedure TDLV314RenameUnitPlanTest.ByFile;
begin
  FLab.Index;
  var Ran:= TDLEngine.Run(['rename', '--kind', 'unit', '--in', FLab.P('src\shop.orders.pas'), '--to', NEW_UNIT, '--project', FLab.P('App.dproj'), '--db', FLab.P('app.sqlite'),
    '--library-db', 'none'], FLab.Work);
  Assert.AreEqual(0, Ran.ExitCode, Ran.Both);
  Assert.Contains(Ran.Both, '11 place(s), 3 file(s) to rename');
end;

procedure TDLV314RenameUnitPlanTest.SharedPreview;
begin
  var Before:= FLab.Snapshot;
  try
    var Doc:= TJSONObject.ParseJSONValue(FLab.Rename(NEW_UNIT, ['--preview-json'])) as TJSONObject;
    try
      Assert.IsNotNull(Doc, FLab.LastText);
      Assert.AreEqual(0, FLab.LastExit, FLab.LastText);
      var Moved:= '';
      for var Item in Doc.GetValue<TJSONArray>('files') do
        if Item.GetValue<string>('moved_to', '') <> '' then
          Moved:= Moved + ExtractFileName(Item.GetValue<string>('moved_to')) + ':' + Item.GetValue<TJSONArray>('hunks').Count.ToString + ' ';
      Assert.AreEqual<Integer>(6, Doc.GetValue<TJSONArray>('files').Count, 'six files');
      Assert.Contains(Moved, 'Store.Sales.Orders.dfm:0');
      Assert.Contains(Moved, 'Store.Sales.Orders.pas:');
      Assert.DoesNotContain(Moved, 'Store.Sales.Orders.pas:0');
    finally
      Doc.Free;
    end;
    Assert.AreEqual('', FLab.Differences(Before));
  finally
    Before.Free;
  end;
end;

procedure TDLV314RenameUnitPlanTest.SomethingElse(const pChange, pAbsent: string);
begin
  Edit(pChange);
  var Plan:= FLab.Plan(NEW_UNIT);
  try
    Assert.AreEqual('', FLab.Refusals(Plan), Plan.ToString);
    Assert.Contains(FLab.Places(Plan), 'Buyer.pas:10:26 ');
    Assert.DoesNotContain(FLab.Places(Plan), pAbsent);
  finally
    Plan.Free;
  end;
end;

procedure TDLV314RenameUnitPlanTest.Refused(const pTo, pChange, pRefusal: string);
begin
  Edit(pChange);
  var Plan:= FLab.Plan(pTo);
  try
    Assert.Contains(FLab.Refusals(Plan), pRefusal + CRLF);
    Assert.IsFalse(Plan.GetValue<Boolean>('proved'));
  finally
    Plan.Free;
  end;
  var Before:= FLab.Snapshot;
  try
    FLab.Rename(pTo, ['--apply']);
    Assert.AreEqual(EXIT_REFUSED, FLab.LastExit, FLab.LastText);
    Assert.AreEqual('', FLab.Differences(Before));
  finally
    Before.Free;
  end;
end;

procedure TDLV314RenameUnitPlanTest.Proved(const pTo, pChange: string);
begin
  Edit(pChange);
  var Plan:= FLab.Plan(pTo);
  try
    Assert.AreEqual('', FLab.Refusals(Plan), Plan.ToString);
    Assert.IsTrue(Plan.GetValue<Boolean>('proved'));
  finally
    Plan.Free;
  end;
end;

procedure TDLV314RenameUnitPlanTest.ReadOnlyFile;
begin
  TFile.SetAttributes(FLab.P('src\Shop.Orders.dfm'), [TFileAttribute.faReadOnly]);
  try
    var Plan:= FLab.Plan(NEW_UNIT);
    try
      Assert.AreEqual('read-only Shop.Orders.dfm:0' + CRLF, FLab.Refusals(Plan));
    finally
      Plan.Free;
    end;
  finally
    TFile.SetAttributes(FLab.P('src\Shop.Orders.dfm'), [TFileAttribute.faNormal]);
  end;
end;

procedure TDLV314RenameUnitPlanTest.NoSuchUnit(const pName: string);
begin
  FLab.Index;
  var Ran:= TDLEngine.Run(['rename', '--kind', 'unit', '--name', pName, '--to', NEW_UNIT, '--project', FLab.P('App.dproj'), '--db', FLab.P('app.sqlite'), '--library-db', 'none'],
    FLab.Work);
  Assert.AreEqual(EXIT_REFUSED, Ran.ExitCode, Ran.Both);
  Assert.Contains(Ran.Both, 'compiles no unit ' + pName);
end;

procedure TDLV314RenameUnitPlanTest.UnitAlias;
begin
  FLab.Change('App.dproj', '    <DCC_Define>', '    <DCC_UnitAlias>WinTypes=Windows;OldOrders=Shop.Orders;$(DCC_UnitAlias)</DCC_UnitAlias>^    <DCC_Define>');
  var Plan:= FLab.Plan(NEW_UNIT);
  try
    Assert.AreEqual('', FLab.Refusals(Plan));
    Assert.Contains(FLab.Places(Plan), 'Shop.Orders>Store.Sales.Orders alias');
  finally
    Plan.Free;
  end;
end;

procedure TDLV314RenameUnitPlanTest.SecondProject(pNamed: Boolean);
begin
  FLab.Put('Tool.dpr', 'program Tool;^{$APPTYPE CONSOLE}^uses^  Shop.Orders in ''src\Shop.Orders.pas'';^begin^  Writeln(Total(1));^end.^');
  FLab.Put('Tool.dproj', FLab.Get('App.dproj').Replace('App.dpr', 'Tool.dpr'));
  FLab.Put('All.groupproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">^<ItemGroup>^<Projects Include="App.dproj"/>^<Projects Include="Tool.dproj"/>^</ItemGroup>^</Project>^');
  var More: TArray<string>:= if pNamed then ['--also-project', FLab.P('Tool.dproj')] else nil;
  var Plan:= FLab.Plan(NEW_UNIT, More);
  try
    Assert.AreEqual('', FLab.Refusals(Plan));
    Assert.AreEqual(pNamed, FLab.Places(Plan).Contains('Tool.dpr:4:3 '), 'the uses entry of the second project');
    Assert.AreEqual(pNamed, FLab.Places(Plan).Contains('Tool.dproj:'), 'its project file');
    Assert.AreEqual<Integer>(if pNamed then 0 else 1, Plan.GetValue<TJSONArray>('other_projects').Count, Plan.ToString);
    Assert.AreEqual(not pNamed, Plan.GetValue<TJSONArray>('notes').ToString.Contains('NOT changed: '), Plan.ToString);
  finally
    Plan.Free;
  end;
end;

procedure TDLV314RenameUnitPlanTest.PlatformOfTheProject(const pSymbol, pRefusals: string);
begin
  FLab.Change('App.dproj', '''''">Win64<', '''''">Win32<');
  FLab.Change('Buyer.pas', '  Data:= nil;', '{$IFDEF ' + pSymbol + '}^  Orders.Total(3);^{$ENDIF}^  Data:= nil;');
  FLab.Platform:= '';
  var Plan:= FLab.Plan(NEW_UNIT);
  try
    Assert.AreEqual(pRefusals, FLab.Refusals(Plan).Trim);
  finally
    Plan.Free;
  end;
end;

procedure TDLV314RenameUnitPlanTest.DeclaredCodePage(const pPage: string; pByte: Integer; const pRefusals: string);
begin
  FLab.Change('App.dproj', '<DCC_Define>', '<DCC_CodePage>' + pPage + '</DCC_CodePage><DCC_Define>');
  FLab.Change('Buyer.pas', 'Shop.Orders.Total in a comment', TEncoding.ANSI.GetString([Byte(pByte)]) + ' ');
  var Plan:= FLab.Plan(NEW_UNIT);
  try
    Assert.AreEqual(pRefusals, FLab.Refusals(Plan).Trim);
  finally
    Plan.Free;
  end;
end;

procedure TDLV314RenameUnitPlanTest.PathOfAnotherUnit_IsNoNote;
begin
  FLab.Put('Shop.Orders.Old.pas', 'unit Shop.Orders.Old;^interface^implementation^end.^');
  FLab.Change('App.dpr', '  Buyer in', '  Shop.Orders.Old in ''Shop.Orders.Old.pas'',^  Buyer in');
  var Plan:= FLab.Plan(NEW_UNIT);
  try
    Assert.AreEqual<Integer>(1, Plan.GetValue<TJSONArray>('notes').Count, Plan.ToString);
  finally
    Plan.Free;
  end;
end;

procedure TDLV314RenameUnitPlanTest.PluginDialog;
var
  Args: TArray<string>;
begin
  var Fields:= RenameUnitFields('C:\p\Shop.Orders.pas', ['C:\p\Tool.dproj', 'C:\p\Two.dproj']);
  Assert.AreEqual('Shop.Orders', Fields[0].Value);
  Assert.AreEqual<Integer>(2, Length(Fields));
  Assert.AreEqual<Integer>(1, Length(RenameUnitFields('C:\p\Shop.Orders.pas', nil)), 'no list without other projects');
  Assert.AreEqual('', RenameUnitArgs([' Store.Orders ', 'C:\p\Tool.dproj' + CRLF + 'C:\p\Two.dproj'], Args));
  Assert.AreEqual('--to|Store.Orders|--also-project|C:\p\Tool.dproj|--also-project|C:\p\Two.dproj', string.Join('|', Args));
  Assert.AreNotEqual('', RenameUnitArgs(['', ''], Args));
  Assert.AreEqual('C:\p\Store.Orders.pas', RenamedUnitFile('C:\p\Shop.Orders.pas', 'Store.Orders'));
  var Note:= RenamedNote('C:\p\Store.Orders.pas');
  Assert.Contains(Note, 'close the project first, then run: drag-lint undo-change --in "C:\p\Store.Orders.pas"');
  Assert.Contains(Note, 'the unit is Store.Orders now');
  var Doc:= ParseRefactorPreview('{"schema":"refactor-preview/1","verb":"rename","target":"x","files":[{"path":"C:\\p\\Old.dfm","moved_to":"C:\\p\\New.dfm","encoding":"ansi",' +
    '"line_break":"crlf","hunks":[]}],"notes":[{"possible_reason":"NOT changed: Two.dproj"}],"apply_cmd":"x"}');
  Assert.IsTrue(Doc.Valid, Doc.ParseError);
  Assert.AreEqual('Old.dfm -> New.dfm  (0 hunk(s), +0 -0)', PreviewFileCaption(Doc.Files[0]));
  Assert.Contains(PreviewHunkText(Doc.Files[0]), 'gets the name C:\p\New.dfm');
  Assert.EndsWith('NOT changed: Two.dproj', PreviewBanner(Doc, 0));
end;

procedure TDLV314RenameUnitPlanTest.EditorFollows;
begin
  var OldPath:= FLab.P('Buyer.pas');
  Assert.IsFalse(IsRenamedOnDisk(OldPath, FLab.P('Client.pas')), 'nothing written');
  Assert.IsFalse(IsRenamedOnDisk(OldPath, FLab.P('BUYER.pas')), 'nothing written, upper case');
  TFile.Copy(OldPath, FLab.P('Client.pas'));
  Assert.IsFalse(IsRenamedOnDisk(OldPath, FLab.P('Client.pas')), 'the old file is there');
  TFile.Delete(OldPath);
  Assert.IsTrue(IsRenamedOnDisk(OldPath, FLab.P('Client.pas')));
  Assert.IsTrue(RenameFile(FLab.P('Client.pas'), FLab.P('CLIENT.pas')));
  Assert.IsTrue(IsRenamedOnDisk(FLab.P('Client.pas'), FLab.P('CLIENT.pas')), 'only the case changed');
end;

procedure TDLV314RenameUnitPlanTest.McpTool;
begin
  Assert.IsTrue(IsCliTool('rename_unit'));
  Assert.Contains(CliToolDescription('rename_unit'), 'PLAN ONLY');
  Assert.Contains(CliToolSchema('rename_unit'), 'also_projects');
end;

procedure TDLV314RenameUnitPlanTest.LongLiteral;
begin
  FLab.Change('Buyer.pas', '  Data:= nil;', '  Data:= nil;^  Writeln(''''''^    it''s Shop.Orders.Total(1);^    '''''');');
  var Plan:= FLab.Plan(NEW_UNIT);
  try
    Assert.AreEqual('', FLab.Refusals(Plan));
    Assert.DoesNotContain(FLab.Places(Plan), 'Buyer.pas:18:');
    Assert.Contains(FLab.Places(Plan), 'Buyer.pas:22:12 Orders>');
  finally
    Plan.Free;
  end;
end;

procedure TDLV314RenameUnitPlanTest.SymbolRenamePointsHere;
begin
  FLab.Index;
  var Ran:= TDLEngine.Run(['rename', '--kind', 'symbol', '--name', 'Buyer', '--to', 'Client', '--db', FLab.P('app.sqlite'), '--library-db', 'none'], FLab.Work);
  Assert.AreEqual(EXIT_REFUSED, Ran.ExitCode, Ran.Both);
  Assert.Contains(Ran.Both, 'rename --kind unit');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV314RenameUnitPlanTest);

end.
