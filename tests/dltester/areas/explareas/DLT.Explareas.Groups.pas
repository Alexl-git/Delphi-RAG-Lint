unit DLT.Explareas.Groups;

/// <summary>GroupUnits: folders, topics, linked groups, hubs, families, names; each rule with a control.</summary>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Explorer.Types;

type
  /// <summary>The area rules on models made by hand.</summary>
  [TestFixture]
  [Category('explareas')]
  TDLExplorerAreasTest = class
  strict private
    FModel: TExplorerModel;
    procedure AddUnit(const pFolder, pName: string);
    procedure AddPlain(const pFolder: string; pFirst, pCount: Integer);
    procedure Link(pFrom, pTo: Integer);
    procedure Ring(pFirst, pCount, pWidth: Integer);
    procedure Group;
    function AreaOf(const pId: string): Integer;
    function Ids: string;
  public
    /// <summary>Starts an empty model.</summary>
    [Setup] procedure Setup;
    /// <summary>A folder of 60 units is one area; with 61 units of two kinds it is split.</summary>
    [Test] procedure FolderOf60StaysFolderOf61IsSplit;
    /// <summary>A folder of 2 joins its parent, a folder of 3 does not; 2 units in the root stay there.</summary>
    [Test] procedure SmallFolderJoinsItsParent;
    /// <summary>Two groups of 35 with one link between them are two areas.</summary>
    [Test] procedure TwoLinkedGroupsAreTwoAreas;
    /// <summary>Control: the same 70 units linked without such a gap are not these two areas.</summary>
    [Test] procedure EvenLinksAreNotTheSameTwoAreas;
    /// <summary>A unit that uses all others does not hold the two groups together; a unit linked to one group belongs to it.</summary>
    [Test] procedure HubDoesNotJoinGroups;
    /// <summary>70 units without links and without a common word stay one area, named like the folder.</summary>
    [Test] procedure NothingToSplitKeepsTheFolder;
    /// <summary>One unit for each table in two kinds: units of the same topic come together, the rest by kind.</summary>
    [Test] procedure FlatFolderIsSplitByTopics;
    /// <summary>Stats is no STAT: in small letters a topic ends where the word ends.</summary>
    [Test] procedure TopicEndsWithTheWord;
    /// <summary>The name part that all units share is no topic; the next part is.</summary>
    [Test] procedure SharedNamePartIsSkipped;
    /// <summary>Every unit is in one area, its Area says which; areas are ordered by Id; Ids and names differ; each has a rule.</summary>
    [Test] procedure ModelIsConsistent;
    /// <summary>Areas of two folders with the same last name show the parent folder.</summary>
    [Test] procedure EqualFolderNamesShowTheParent;
    /// <summary>The order of the links and missing full paths change nothing.</summary>
    [Test] procedure LinkOrderAndPathsDoNotMatter;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Explorer.Areas;

const
  FOLDER_MOST = 60;
  HALF = 35;
  WIDTH = 5;
  LETTERS = 26;
  TOPIC = 6;
  GROUPS_AND_REST = 3;
  TABLES: array[0..35] of string = ('TOOLADJ', 'TOOLLIFE', 'TOOLSTAT', 'TOOLTAGS', 'ABRIDGE', 'BAKERY', 'CUSTOMER', 'DEPART', 'ENGINE',
    'FACTOR', 'GARDEN', 'HEATS', 'INVOICE', 'JOURNAL', 'KEYS', 'LOGBOOK', 'MACHINES', 'NOTES', 'ORDERS', 'PLANTS', 'QUEUE', 'ROUTES',
    'SERIAL', 'TARIFF', 'UNIONS', 'VENDOR', 'WORKERS', 'XRAYS', 'YARDS', 'ZONES', 'ACCOUNT', 'BRANCH', 'CALENDAR', 'DRIVER', 'EVENTS',
    'FREIGHT');

procedure TDLExplorerAreasTest.Setup;
begin
  FModel:= Default(TExplorerModel);
  FModel.Project:= 'Demo';
end;

procedure TDLExplorerAreasTest.AddUnit(const pFolder, pName: string);
begin
  var Item:= Default(TExplorerUnit);
  Item.Name:= pName;
  Item.RelPath:= (if pFolder = '' then '' else pFolder + '/') + pName + '.pas';
  Item.Path:= 'Demo\' + Item.RelPath;
  Item.Area:= EXPLORER_NONE;
  FModel.Units:= FModel.Units + [Item];
end;

{ units whose names have nothing in common: Aax, Abx, ... }
procedure TDLExplorerAreasTest.AddPlain(const pFolder: string; pFirst, pCount: Integer);
begin
  for var I:= pFirst to pFirst + pCount - 1 do
    AddUnit(pFolder, Char(Ord('A') + I div LETTERS) + Char(Ord('a') + I mod LETTERS) + 'x');
end;

procedure TDLExplorerAreasTest.Link(pFrom, pTo: Integer);
begin
  var Item:= Default(TExplorerLink);
  Item.FromUnit:= pFrom;
  Item.ToUnit:= pTo;
  Item.UsesCount:= 1;
  Item.FirstLine:= 1;
  FModel.Links:= FModel.Links + [Item];
  Inc(FModel.Units[pTo].Users);
end;

{ each unit uses the next pWidth units of the ring }
procedure TDLExplorerAreasTest.Ring(pFirst, pCount, pWidth: Integer);
begin
  for var I:= 0 to pCount - 1 do
    for var Step:= 1 to pWidth do
      Link(pFirst + I, pFirst + (I + Step * Step) mod pCount);
end;

procedure TDLExplorerAreasTest.Group;
begin
  GroupUnits(FModel);
end;

function TDLExplorerAreasTest.AreaOf(const pId: string): Integer;
begin
  for var A:= 0 to High(FModel.Areas) do
    if FModel.Areas[A].Id = pId then
      Exit(A);
  Assert.Fail('no area ' + pId + ' in ' + Ids);
  Result:= EXPLORER_NONE;
end;

function TDLExplorerAreasTest.Ids: string;
begin
  var Parts: TArray<string>;
  for var Area in FModel.Areas do
    Parts:= Parts + [Format('%s=%d', [Area.Id, Length(Area.Units)])];
  Result:= string.Join(' ', Parts);
end;

procedure TDLExplorerAreasTest.FolderOf60StaysFolderOf61IsSplit;
begin
  for var I:= 1 to FOLDER_MOST do
    AddUnit('data', (if Odd(I) then 'i' else 'u') + 'T' + Char(Ord('A') + I div 2 mod LETTERS) + IntToStr(I));
  Group;
  Assert.AreEqual('data=60', Ids);
  AddUnit('data', 'uTZ99');
  Group;
  Assert.AreEqual('data~i*=30 data~u*=31', Ids);
  AddUnit('data', 'Zoo');
  Group;
  Assert.AreEqual('data~i*=30 data~others=1 data~u*=31', Ids);
  Assert.Contains(FModel.Areas[1].Rule, 'the one unit that is in no group', 'singular');
end;

procedure TDLExplorerAreasTest.SmallFolderJoinsItsParent;
begin
  AddPlain('', 0, 2);
  Group;
  Assert.AreEqual('.=2', Ids, 'two units in the root');
  AddPlain('core', 2, 4);
  AddPlain('core/deep', 6, 2);
  AddPlain('core/full', 8, 3);
  Group;
  Assert.AreEqual('.=2 core=6 core/full=3', Ids);
  Assert.Contains(FModel.Areas[AreaOf('core')].Rule, 'core/deep', 'the rule names the joined folder');
  Assert.AreEqual('Demo', FModel.Areas[AreaOf('.')].Name);
end;

procedure TDLExplorerAreasTest.TwoLinkedGroupsAreTwoAreas;
begin
  AddPlain('core', 0, 2 * HALF);
  Ring(0, HALF, WIDTH);
  Ring(HALF, HALF, WIDTH);
  Link(0, HALF);
  Group;
  Assert.AreEqual<Integer>(2, Length(FModel.Areas), Ids);
  for var U:= 0 to 2 * HALF - 1 do
    Assert.AreEqual(FModel.Units[U div HALF * HALF].Area, FModel.Units[U].Area, 'unit ' + IntToStr(U));
  Assert.Contains(FModel.Areas[0].Rule, 'Split from folder core (70 units) by uses and calls');
  Assert.Contains(FModel.Areas[0].Rule, '99 % of their links stay inside');
end;

procedure TDLExplorerAreasTest.EvenLinksAreNotTheSameTwoAreas;
begin
  AddPlain('core', 0, 2 * HALF);
  Ring(0, 2 * HALF, WIDTH);
  Group;
  var Same:= Length(FModel.Areas) = 2;
  for var U:= 0 to 2 * HALF - 1 do
    Same:= Same and (FModel.Units[U div HALF * HALF].Area = FModel.Units[U].Area);
  Assert.IsFalse(Same, Ids);
end;

procedure TDLExplorerAreasTest.HubDoesNotJoinGroups;
begin
  AddPlain('core', 0, 2 * HALF);
  Ring(0, HALF, WIDTH);
  Ring(HALF, HALF, WIDTH);
  AddUnit('core', 'Zmain');
  AddUnit('core', 'Zone');
  for var U:= 0 to 2 * HALF - 1 do
    Link(2 * HALF, U);
  for var U:= 0 to WIDTH do
    Link(2 * HALF + 1, U);
  Group;
  Assert.AreEqual<Integer>(GROUPS_AND_REST, Length(FModel.Areas), Ids);
  Assert.AreNotEqual(FModel.Units[0].Area, FModel.Units[HALF].Area, 'the two groups');
  Assert.AreEqual('core~others', FModel.Areas[FModel.Units[2 * HALF].Area].Id, 'the hub');
  Assert.AreEqual(FModel.Units[0].Area, FModel.Units[2 * HALF + 1].Area, 'control: a unit linked to one group');
end;

procedure TDLExplorerAreasTest.NothingToSplitKeepsTheFolder;
begin
  AddPlain('core', 0, 2 * HALF);
  Group;
  Assert.AreEqual('core=70', Ids);
  Assert.AreEqual('core', FModel.Areas[0].Name);
end;

procedure TDLExplorerAreasTest.FlatFolderIsSplitByTopics;
begin
  for var Prefix in TArray<string>.Create('i', 'u') do
    for var Table in TABLES do
      AddUnit('data', Prefix + Table);
  for var T:= 0 to High(TABLES) do
    Link(Length(TABLES) + T, T);
  Group;
  Assert.AreEqual('data~TOOL*=8 data~i*=32 data~u*=32', Ids);
  Assert.AreEqual('data: TOOL* units', FModel.Areas[0].Name);
  Assert.Contains(FModel.Areas[0].Rule, 'starts with TOOL after the prefix i, u');
end;

procedure TDLExplorerAreasTest.TopicEndsWithTheWord;
begin
  for var Name in TArray<string>.Create('GridRead', 'GridWrite', 'GridCopy', 'GridModel', 'GridView', 'GridPlan', 'Gridlock') do
    AddUnit('ui', Name);
  for var Name in TArray<string>.Create('Stats', 'Station', 'Stated', 'Static', 'Statue', 'Status') do
    AddUnit('ui', Name);
  AddPlain('ui', 0, FOLDER_MOST);
  Group;
  Assert.DoesNotContain(Ids, '~STAT');
  Assert.DoesNotContain(Ids, '~GRID*=7', 'Gridlock is no Grid');
  SetLength(FModel.Units, TOPIC);
  AddUnit('ui', 'STATADJ');
  AddUnit('ui', 'STATFLD');
  AddUnit('ui', 'STATGRP');
  AddUnit('ui', 'Stats');
  AddUnit('ui', 'Station');
  AddUnit('ui', 'Static');
  AddPlain('ui', 0, FOLDER_MOST);
  Group;
  Assert.Contains(Ids, 'ui~GRID*=6', 'control: whole words');
  Assert.Contains(Ids, 'ui~STAT*=6', 'control: three names in capitals make the word');
end;

procedure TDLExplorerAreasTest.SharedNamePartIsSkipped;
begin
  for var Name in TArray<string>.Create('Read', 'Write', 'Copy', 'Model', 'View', 'Plan') do
    AddUnit('src', 'Acme.Shop.Q.' + Name);
  AddPlain('src', 0, FOLDER_MOST);
  for var U:= TOPIC to High(FModel.Units) do
    FModel.Units[U].Name:= 'Acme.Shop.' + FModel.Units[U].Name;
  Group;
  Assert.AreEqual('src~Q.*=6 src~others=60', Ids);
  Assert.Contains(FModel.Areas[0].Rule, 'after Acme.Shop');
end;

procedure TDLExplorerAreasTest.ModelIsConsistent;
begin
  FlatFolderIsSplitByTopics;
  AddPlain('core', 0, 2 * HALF);
  AddPlain('', 2 * HALF, 2);
  Ring(2 * Length(TABLES), HALF, WIDTH);
  Group;
  var Seen: TArray<Boolean>;
  SetLength(Seen, Length(FModel.Units));
  for var A:= 0 to High(FModel.Areas) do
  begin
    Assert.IsTrue(FModel.Areas[A].Rule.EndsWith('.'), 'a rule: ' + FModel.Areas[A].Rule);
    for var B:= 0 to A - 1 do
    begin
      Assert.IsTrue(CompareStr(FModel.Areas[B].Id, FModel.Areas[A].Id) < 0, 'order of ' + FModel.Areas[A].Id);
      Assert.AreNotEqual(FModel.Areas[B].Name, FModel.Areas[A].Name);
    end;
    for var I:= 0 to High(FModel.Areas[A].Units) do
    begin
      var U:= FModel.Areas[A].Units[I];
      Assert.IsFalse(Seen[U], 'unit twice');
      Seen[U]:= True;
      Assert.AreEqual<Integer>(A, FModel.Units[U].Area);
      if I > 0 then
        Assert.IsTrue(FModel.Units[FModel.Areas[A].Units[I - 1]].Users >= FModel.Units[U].Users, 'most used first');
    end;
  end;
  for var InArea in Seen do
    Assert.IsTrue(InArea, 'unit without area');
end;

procedure TDLExplorerAreasTest.EqualFolderNamesShowTheParent;
begin
  AddPlain('src/data', 0, 3);
  AddPlain('src/demo', 3, 3);
  AddPlain('tests/data', 6, 3);
  AddPlain('', 9, 3);
  AddPlain('demo', 12, 3);
  Group;
  Assert.AreEqual('src/data', FModel.Areas[AreaOf('src/data')].Name);
  Assert.AreEqual('tests/data', FModel.Areas[AreaOf('tests/data')].Name);
  Assert.AreEqual('Demo (project folder)', FModel.Areas[AreaOf('.')].Name);
  Assert.AreEqual('src/demo', FModel.Areas[AreaOf('src/demo')].Name);
  Assert.AreEqual('demo', FModel.Areas[AreaOf('demo')].Name);
end;

procedure TDLExplorerAreasTest.LinkOrderAndPathsDoNotMatter;
begin
  AddPlain('core', 0, 2 * HALF);
  Ring(0, 2 * HALF, WIDTH);
  Group;
  var First:= Ids;
  Assert.IsTrue(Length(FModel.Areas) > 1, 'control: the links split the folder');
  var Last:= High(FModel.Links);
  for var I:= 0 to Last div 2 do
  begin
    var Other:= FModel.Links[I];
    FModel.Links[I]:= FModel.Links[Last - I];
    FModel.Links[Last - I]:= Other;
  end;
  for var U:= 0 to High(FModel.Units) do
    FModel.Units[U].Path:= '';
  Group;
  Assert.AreEqual(First, Ids);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLExplorerAreasTest);

end.
