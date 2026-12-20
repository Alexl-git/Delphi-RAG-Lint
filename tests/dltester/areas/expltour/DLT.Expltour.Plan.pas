unit DLT.Expltour.Plan;

/// <summary>The guided tour of the explorer verb: which steps, in which order, with which words; the tour as HTML.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>PlanTour and TourHtml on models made by hand, and the tour in the page of a real index.</summary>
  [TestFixture]
  [Category('expltour')]
  TDLExplorerTourTest = class
  public
    /// <summary>The whole tour of the sample model, word by word.</summary>
    [Test] procedure SampleTour;
    /// <summary>The main window is the created form with most wired events; equal counts go to the first one created.</summary>
    [Test] procedure MainWindowHasMostEvents;
    /// <summary>A program without forms has no such step: its first step names the units it calls.</summary>
    [Test] procedure ConsoleProgram;
    /// <summary>No README, tables, routines or comments: no step for them, no empty text, and the rest still stands.</summary>
    [Test] procedure ProjectWithoutComments;
    /// <summary>The walk goes to the area the visited areas use most; a tie goes to the lower position.</summary>
    [Test] procedure WalkFollowsTheUses;
    /// <summary>The uses clause of the project file counts only when nothing else leads on.</summary>
    [Test] procedure ProjectFileOnlyHelpsOut;
    /// <summary>At most 15 steps with five links; the areas left over are listed by size.</summary>
    [Test] procedure LargeProjectStaysShort;
    /// <summary>An index without project file, areas with one unit, links or facts gives a tour and no error.</summary>
    [Test] procedure BareModels;
    /// <summary>Every number and every link of the tour is in the model; a planted number is found.</summary>
    [Test] procedure NothingIsInvented;
    /// <summary>The data step links the units of every table, names a unit once under Open next, and leaves a table without units plain.</summary>
    [Test] procedure TablesLeadToTheirUnits;
    /// <summary>Forms without a known main window: a plain sentence and the units to follow; without forms no such step.</summary>
    [Test] procedure NoMainWindowIsNoError;
    /// <summary>One section for each step; texts are escaped, links are addresses inside the page.</summary>
    [Test] procedure HtmlOfTheSteps;
    /// <summary>The page of an indexed project holds the tour, the same in two runs.</summary>
    [Test] procedure TourOnThePage;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.T4e7.Common,
  DLT.Explframe.Fixture,
  DRagLint.Explorer.Types,
  DRagLint.Explorer.Tour,
  DRagLint.Explorer.TourHtml;

const
  LF = #10;

function Planned(const pModel: TExplorerModel): TExplorerModel;
begin
  Result:= pModel;
  PlanTour(Result);
end;

function StepText(const pStep: TExplorerTourStep): string;
begin
  Result:= pStep.Kind + '|' + pStep.Title + LF + pStep.Why + LF;
  for var Fact in pStep.Facts do
    Result:= Result + '* ' + Fact + LF;
  for var Link in pStep.Links do
    Result:= Result + '> ' + Link.Text + LF;
end;

function Kinds(const pModel: TExplorerModel): string;
begin
  Result:= '';
  for var S in pModel.Tour do
    Result:= Result + S.Kind + ' ';
  Result:= Result.Trim;
end;

function StepOf(const pModel: TExplorerModel; const pKind: string; pNth: Integer = 1): TExplorerTourStep;
begin
  var Seen:= 0;
  for var S in pModel.Tour do
    if S.Kind = pKind then
    begin
      Inc(Seen);
      if Seen = pNth then
        Exit(S);
    end;
  Result:= Default(TExplorerTourStep);
  Assert.Fail('no step ' + pKind);
end;

function Walk(const pModel: TExplorerModel): string;
begin
  Result:= '';
  for var S in pModel.Tour do
    if S.Kind = 'area' then
      Result:= Result + S.Title.Replace('Area: ', '') + ' ';
  Result:= Result.Trim;
end;

{ areas a0, a1.. with pSizes[n] units each, no links; the first unit is the project file }
function AreasModel(const pSizes: array of Integer): TExplorerModel;
begin
  Result:= Default(TExplorerModel);
  Result.Project:= 'Made';
  for var A:= 0 to High(pSizes) do
  begin
    var Area:= Default(TExplorerArea);
    Area.Id:= 'a' + IntToStr(A);
    Area.Name:= Area.Id;
    for var N:= 1 to pSizes[A] do
    begin
      var Item:= Default(TExplorerUnit);
      Item.Name:= Format('U%d_%d', [A, N]);
      Item.RelPath:= Area.Id + '/' + Item.Name + '.pas';
      Item.Area:= A;
      Area.Units:= Area.Units + [Length(Result.Units)];
      Result.Units:= Result.Units + [Item];
    end;
    Result.Areas:= Result.Areas + [Area];
  end;
end;

procedure Link(var pModel: TExplorerModel; pFromArea, pToArea, pEntries: Integer; pCalls: Integer = 0);
begin
  var Item:= Default(TExplorerLink);
  Item.FromUnit:= pModel.Areas[pFromArea].Units[0];
  Item.ToUnit:= pModel.Areas[pToArea].Units[0];
  Item.UsesCount:= pEntries;
  Item.Calls:= pCalls;
  pModel.Links:= pModel.Links + [Item];
  Inc(pModel.Units[Item.ToUnit].Users);
end;

procedure TDLExplorerTourTest.SampleTour;
const
  EXPECTED: array[0..7] of string = (
    'about|What Sample is'#10'First the size: 6 units of its own code in 3 areas.'#10 +
    '* README.md, Sample: A sample with <b>markup</b>, see C:\Work\notes.txt.'#10'* It declares 5 classes.'#10 +
    '* 2 forms, frames and data modules.'#10'> Sample.dpr'#10,
    'start|Where it starts: Sample.dpr'#10 +
    'Sample.dpr is the project file: it names 2 of the 5 other units and creates 2 forms, TLogin first.'#10 +
    '* TLogin in Login: 1 wired event.'#10'* TMainWindow in MainWindow: 3 wired events. The main window.'#10 +
    '> TLogin'#10'> TMainWindow'#10,
    'main|The main window: TMainWindow'#10 +
    'Of the 2 forms the project file creates, none has more wired events (3). Taken as the main window for that.'#10 +
    '* TMainWindow in MainWindow: 3 wired events. The main window.'#10 +
    '* It calls Book: used by 2 units, 2 classes. Keeps <script>alert(1)</script> orders & more.'#10'> TMainWindow'#10'> Book'#10,
    'area|Area: ui'#10'The walk through the areas begins here, because TMainWindow is in this area.'#10 +
    '* 2 units. It uses 1 other area and is used by 1.'#10'* Row 2 of 3 on the map, counted from the foundation at the bottom.'#10 +
    '* Login: used by 1 unit, 1 class. Largest: TLogin with 2 members.'#10'* MainWindow: used by 1 unit, 1 class. Largest: TMainWindow with 6 members.'#10 +
    '* TMainWindow: class with 6 members in MainWindow. The main window.'#10'* TLogin: class with 2 members in Login.'#10 +
    '> ui'#10'> Login'#10'> MainWindow'#10'> TMainWindow'#10,
    'area|Area: core'#10'Used 1 time by the areas you have seen; no area left is used more.'#10 +
    '* 3 units. It uses 0 other areas and is used by 1.'#10'* Row 1 of 3 on the map, counted from the foundation at the bottom.'#10 +
    '* Book: used by 2 units, 2 classes. Keeps <script>alert(1)</script> orders & more.'#10 +
    '* Price: used by 1 unit. Prices, first kept in C:\Work\prices.txt. (header comment)'#10 +
    '* Store: used by 1 unit, 1 class. Reads the tables. (from class TStore)'#10 +
    '* TBook: class with 5 members in Book. One order book.'#10'* TStore: class with 3 members in Store. Reads the tables.'#10 +
    '> core'#10'> Book'#10'> Price'#10'> Store'#10'> TBook'#10,
    'base|What everything rests on'#10'Book is used by 2 of the 5 other units; no unit is used by more.'#10 +
    '* Book: used by 2 units, 2 classes. Keeps <script>alert(1)</script> orders & more.'#10 +
    '* Price: used by 1 unit. Prices, first kept in C:\Work\prices.txt. (header comment)'#10 +
    '* Store: used by 1 unit, 1 class. Reads the tables. (from class TStore)'#10'* Login: used by 1 unit, 1 class. Largest: TLogin with 2 members.'#10 +
    '* MainWindow: used by 1 unit, 1 class. Largest: TMainWindow with 6 members.'#10'> Book'#10'> Price'#10'> Store'#10'> Login'#10'> MainWindow'#10,
    'data|The data'#10'The database table STOCK is read or written by 2 routines; no table by more.'#10'* STOCK: 2 routines, in Store, Book.'#10'> Store'#10'> Book'#10,
    'care|Handle with care'#10'Book.TBook.Add has 7 decision points; no routine has more.'#10 +
    '* Book.TBook.Add: 7 decision points, line 40.'#10'> Book.TBook.Add'#10);
begin
  var Model:= Planned(TExplorerFixture.SampleModel);
  for var S:= 0 to High(EXPECTED) do
    if S < Length(Model.Tour) then
      Assert.AreEqual(EXPECTED[S], StepText(Model.Tour[S]), 'step ' + IntToStr(S + 1));
  Assert.AreEqual<Integer>(Length(EXPECTED), Length(Model.Tour), 'steps: ' + Kinds(Model));
end;

procedure TDLExplorerTourTest.MainWindowHasMostEvents;
begin
  var Model:= TExplorerFixture.SampleModel;
  Assert.AreEqual('The main window: TMainWindow', StepOf(Planned(Model), 'main').Title, 'the login form is created first');
  Model.Facts.CreatedForms[0].WiredEvents:= Model.Facts.CreatedForms[1].WiredEvents;
  Assert.AreEqual('The main window: TLogin', StepOf(Planned(Model), 'main').Title, 'equal: the first one created');
  Model.Facts.CreatedForms[0].WiredEvents:= 0;
  Model.Facts.CreatedForms[1].WiredEvents:= 0;
  Assert.AreEqual('None of the 2 forms the project file creates has wired events, and this one is created first.',
    StepOf(Planned(Model), 'main').Why);
  Model.Facts.CreatedForms:= [Model.Facts.CreatedForms[1]];
  Assert.AreEqual('It is the only form the project file creates.', StepOf(Planned(Model), 'main').Why);
end;

procedure TDLExplorerTourTest.ConsoleProgram;
begin
  var Model:= AreasModel([1, 2, 2]);
  Model.Facts.ProgramUnit:= 0;
  Link(Model, 0, 1, 1, 3);
  Link(Model, 0, 2, 1, 9);
  Model:= Planned(Model);
  Assert.AreEqual('about start area area base', Kinds(Model));
  var Start:= StepOf(Model, 'start');
  Assert.AreEqual('U0_1.pas is the project file: it names 2 of the 4 other units. These are the units it calls.', Start.Why);
  Assert.AreEqual('U2_1', Start.Links[0].Text, 'most calls first');
  Assert.AreEqual('a1 a2', Walk(Model), 'the area with nothing but the project file is no stop');
  Model:= AreasModel([1, 2, 2]);
  Model.Facts.ProgramUnit:= 0;
  Link(Model, 0, 1, 1, 3);
  Link(Model, 1, 2, 1, 4);
  Start:= StepOf(Planned(Model), 'start');
  Assert.AreEqual('U1_1 U2_1', Start.Links[0].Text + ' ' + Start.Links[1].Text, 'one called unit: its own calls follow');
  Assert.AreEqual('U1_1 calls U2_1: used by 1 unit.', Start.Facts[1]);
end;

procedure TDLExplorerTourTest.ProjectWithoutComments;
begin
  var Model:= TExplorerFixture.SampleModel;
  Model.Facts.ReadmeTitle:= '';
  Model.Facts.ReadmeText:= '';
  Model.Facts.Tables:= nil;
  Model.Facts.Routines:= nil;
  for var U:= 0 to High(Model.Units) do
  begin
    Model.Units[U].Summary:= Default(TExplorerSummary);
    for var C:= 0 to High(Model.Units[U].Classes) do
      Model.Units[U].Classes[C].Summary:= Default(TExplorerSummary);
  end;
  Model:= Planned(Model);
  Assert.AreEqual('about start main area area base', Kinds(Model));
  Assert.DoesNotContain(StepText(Model.Tour[0]), 'README');
  for var S in Model.Tour do
  begin
    Assert.AreNotEqual('', S.Title);
    Assert.AreNotEqual('', S.Why);
    Assert.IsTrue(Length(S.Links) > 0, 'something to open in ' + S.Title);
    for var Fact in S.Facts do
      Assert.IsTrue(TRegEx.IsMatch(Fact, '^\S.*[^ ]\.$'), 'a whole sentence: ' + Fact);
  end;
end;

procedure TDLExplorerTourTest.WalkFollowsTheUses;
begin
  var Model:= AreasModel([2, 2, 2, 2]);
  Model.Facts.ProgramUnit:= 1; { not the unit that Link uses }
  Link(Model, 0, 1, 2);
  Link(Model, 0, 2, 3);
  Link(Model, 0, 3, 1);
  Link(Model, 2, 3, 1);
  Assert.AreEqual('a0 a2 a1 a3', Walk(Planned(Model)), 'a1 and a3 are both used 2 times: the lower one');
  Assert.AreEqual('Used 3 times by the areas you have seen; no area left is used more.', StepOf(Planned(Model), 'area', 2).Why);
  Link(Model, 2, 3, 1);
  Assert.AreEqual('a0 a2 a3 a1', Walk(Planned(Model)), 'one more entry changes the walk');
end;

procedure TDLExplorerTourTest.ProjectFileOnlyHelpsOut;
begin
  var Model:= AreasModel([2, 2, 2, 2]);
  Model.Facts.ProgramUnit:= 0;
  Link(Model, 0, 1, 1);
  Link(Model, 0, 2, 1);
  Link(Model, 0, 2, 1);
  Link(Model, 2, 3, 1);
  Assert.AreEqual('a0 a2 a3 a1', Walk(Planned(Model)), 'a3 is used by a unit, a1 only named by the project file');
  Assert.AreEqual('The areas you have seen use none of the areas left. The project file names 1 unit of this one, and no area left has more.',
    StepOf(Planned(Model), 'area', 4).Why);
end;

procedure TDLExplorerTourTest.LargeProjectStaysShort;
begin
  var Model:= AreasModel([9, 8, 7, 6, 5, 4, 3, 2, 12, 1, 1, 1, 1, 1, 1]);
  for var A:= 1 to 7 do
    Link(Model, 0, A, 20 - A);
  var Sample:= TExplorerFixture.SampleModel;
  Model.Facts:= Sample.Facts;
  Model.Facts.ProgramUnit:= 0;
  Model:= Planned(Model);
  Assert.AreEqual('about start main area area area area area area area base data care rest', Kinds(Model));
  Assert.IsTrue(Length(Model.Tour) <= EXPLORER_TOUR_STEPS);
  for var S in Model.Tour do
    Assert.IsTrue(Length(S.Links) <= 5, 'links of ' + S.Title);
  var Rest:= StepOf(Model, 'rest');
  Assert.AreEqual('The tour did not stop at 8 of the 15 areas. The largest come first.', Rest.Why);
  Assert.AreEqual('a8', Rest.Links[0].Text, 'the largest');
  Assert.AreEqual('a7', Rest.Links[1].Text);
  Assert.AreEqual('3 more areas.', Rest.Facts[High(Rest.Facts)]);
end;

procedure TDLExplorerTourTest.BareModels;
begin
  var Empty:= Default(TExplorerModel);
  Assert.AreEqual('', Kinds(Planned(Empty)), 'no units, no tour');
  var Model:= AreasModel([1, 3]);
  Model.Facts.ProgramUnit:= EXPLORER_NONE;
  Model:= Planned(Model);
  Assert.AreEqual('about area rest', Kinds(Model));
  Assert.AreEqual('a1', Walk(Model), 'no project file: the largest area');
  Model:= AreasModel([3]);
  Model.Facts.ProgramUnit:= 0;
  Link(Model, 0, 0, 1);
  Model.Links[0].ToUnit:= 1;
  Model:= Planned(Model);
  Assert.AreEqual('about start area', Kinds(Model), 'one area: its units are not listed twice');
  Assert.AreEqual('3 units.', StepOf(Model, 'area').Facts[0]);
end;

{ the first number in the tour that does not count anything in the sample model, '' when there is none }
function UnknownNumber(const pModel: TExplorerModel): string;
begin
  var Known:= TDictionary<string, Boolean>.Create;
  try
    for var N in [Length(pModel.Units), Length(pModel.Units) - 1, Length(pModel.Areas), pModel.Facts.FormCount,
      Length(pModel.Facts.CreatedForms), 5 { classes }, 2 { units the project file names }, 1 { uses entry from ui to core }, 0,
      1, 2, 3 { map rows }] do
      Known.AddOrSetValue(IntToStr(N), True);
    for var U in pModel.Units do
    begin
      Known.AddOrSetValue(IntToStr(U.Users), True);
      for var C in U.Classes do
        Known.AddOrSetValue(IntToStr(C.Members), True);
    end;
    for var T in pModel.Facts.Tables do
      Known.AddOrSetValue(IntToStr(T.Routines), True);
    for var F in pModel.Facts.CreatedForms do
      Known.AddOrSetValue(IntToStr(F.WiredEvents), True);
    for var R in pModel.Facts.Routines do
    begin
      Known.AddOrSetValue(IntToStr(R.Line), True);
      Known.AddOrSetValue(IntToStr(R.DecisionPoints), True);
    end;
    Result:= '';
    for var S in pModel.Tour do
      for var M in TRegEx.Matches(StepText(S), '\d+') do
        if not Known.ContainsKey(M.Value) then
          Exit(M.Value);
  finally
    Known.Free;
  end;
end;

function KnownLink(const pModel: TExplorerModel; const pLink: TExplorerTourLink): Boolean;
begin
  if pLink.Target = extArea then
    Exit(pModel.Areas[pLink.Index].Name = pLink.Text);
  var Item:= pModel.Units[pLink.Index];
  Result:= (Item.Name = pLink.Text) or Item.RelPath.EndsWith(pLink.Text);
  for var C in Item.Classes do
    Result:= Result or (C.Name = pLink.Text);
  for var R in pModel.Facts.Routines do
    Result:= Result or ((R.Name = pLink.Text) and (R.UnitIndex = pLink.Index));
end;

procedure TDLExplorerTourTest.NothingIsInvented;
begin
  var Model:= Planned(TExplorerFixture.SampleModel);
  Assert.AreNotEqual('', Kinds(Model));
  Assert.AreEqual('', UnknownNumber(Model));
  for var S in Model.Tour do
    for var L in S.Links do
      Assert.IsTrue(KnownLink(Model, L), L.Text);
  Model.Tour[1].Why:= Model.Tour[1].Why.Replace('2 forms', '17 forms');
  Assert.AreEqual('17', UnknownNumber(Model), 'control: a planted number');
  Model.Tour[1].Links[0].Text:= 'TLogout';
  Assert.IsFalse(KnownLink(Model, Model.Tour[1].Links[0]), 'control: a planted name');
end;

procedure TDLExplorerTourTest.TablesLeadToTheirUnits;
begin
  var Model:= TExplorerFixture.SampleModel;
  var Price:= Default(TExplorerTable);
  Price.Name:= 'PRICE';
  Price.Routines:= 1;
  var Orders:= Default(TExplorerTable);
  Orders.Name:= 'ORDERS';
  Orders.Routines:= 9;
  Orders.Units:= [2, 0, 1, 4, 5];
  Model.Facts.Tables:= Model.Facts.Tables + [Price, Orders];
  Model:= Planned(Model);
  var Step:= StepOf(Model, 'data');
  Assert.AreEqual('PRICE: 1 routine.', Step.Facts[1], 'no units known');
  Assert.AreEqual('ORDERS: 9 routines, mainly in Store, Book, Price, Login, MainWindow.', Step.Facts[2], 'the list is full');
  Assert.AreEqual<Integer>(1, TRegEx.Matches(StepText(Step), '> Store\n').Count, 'each unit once');
  var Html:= TourHtml(Model);
  Assert.Contains(Html, '<li>STOCK: 2 routines, in <a href="#unit=data/Store.pas">Store</a>, <a href="#unit=core/Book.pas">Book</a>.</li>');
  Assert.Contains(Html, '<li>PRICE: 1 routine.</li>');
  Assert.Contains(Html, 'mainly in <a href="#unit=data/Store.pas">Store</a>');
end;

procedure TDLExplorerTourTest.NoMainWindowIsNoError;
begin
  var Model:= TExplorerFixture.SampleModel;
  Model.Facts.CreatedForms:= nil;
  Model.Facts.ShownForms:= nil;
  var Step:= StepOf(Planned(Model), 'main');
  Assert.AreEqual('Which window opens first', Step.Title);
  Assert.AreEqual('The project has forms, but Sample.dpr does not show which one opens first. To find it, follow the calls from there.', Step.Why);
  Assert.AreEqual('Sample.dpr', Step.Links[0].Text);
  Model.Facts.FormCount:= 0;
  Assert.DoesNotContain(Kinds(Planned(Model)), 'main');
end;

procedure TDLExplorerTourTest.HtmlOfTheSteps;
begin
  var Model:= TExplorerFixture.SampleModel;
  Model.Tour:= nil;
  Assert.AreEqual('', TourHtml(Model), 'no steps');
  Model.Areas:= Model.Areas + [Model.Areas[0]];
  Model.Areas[3].Name:= 'more & more';
  Model.Areas[3].Id:= 'x y';
  Model:= Planned(Model);
  var Html:= TourHtml(Model);
  Assert.AreEqual<Integer>(Length(Model.Tour), TRegEx.Matches(Html, '<section class="step" id="step-\d+">').Count);
  Assert.AreEqual<Integer>(Length(Model.Tour), TRegEx.Matches(Html, '</section>').Count);
  Assert.IsTrue(Html.StartsWith('<section class="step" id="step-1">'), 'nothing around the steps');
  Assert.Contains(Html, '<a href="#unit=core/Book.pas">TBook</a>');
  Assert.Contains(Html, '<a href="#area=x%20y">more &amp; more</a>');
  Assert.Contains(Html, '&lt;script&gt;alert(1)&lt;/script&gt; orders &amp; more.');
  Assert.IsFalse(TRegEx.IsMatch(Html, '<(script|style|b)\b|\son\w+=|\sstyle='), 'no markup from texts, no script');
  Assert.IsFalse(TRegEx.IsMatch(Html, '<(ul|p)[^>]*>\s*</'), 'no empty element');
  Assert.IsFalse(TRegEx.IsMatch(Html, 'href="[^#]'), 'links stay inside the page');
end;

procedure TDLExplorerTourTest.TourOnThePage;
begin
  var Fx:= TT4e7Fx.Create('expltour');
  try
    TExplorerFixture.IndexShop(Fx, Fx.Db);
    for var Name in TArray<string>.Create('1.html', '2.html') do
    begin
      var Res:= Fx.Run(['explorer', '--db', Fx.Db, '--output', Fx.P(Name)]);
      Assert.AreEqual(0, Res.Code, Res.Out);
    end;
    var Page:= Fx.Text('1.html');
    Assert.AreEqual(Page, Fx.Text('2.html'));
    Assert.Contains(Page, 'First the size: 8 units of its own code');
    Assert.Contains(Page, 'Shop.Types: used by 5 units.');
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLExplorerTourTest);

end.
