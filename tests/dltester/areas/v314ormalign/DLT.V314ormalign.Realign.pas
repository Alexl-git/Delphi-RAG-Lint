unit DLT.V314ormalign.Realign;

/// <summary>`form-realign` on the project tests\lint-project\realignanchor: labels with AnchorX / AnchorY, tables made of panels, docked cells, and a frame
/// that gets a larger size in the code.</summary>
/// <remarks>The fixture stands on its own: no DevExpress library is needed. That the real label stands where the plan says was measured outside of this
/// tester with the real classes. Category v314ormalign.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Plan, write, take back.</summary>
  [TestFixture]
  [Category('v314ormalign')]
  TDLTV314RealignTest = class
  strict private
    FWork: string;
    FPlan: string;
    procedure IndexOf(const pFolder: string);
    function Realign(const pFolder: string; const pMore: TArray<string>): string;
  public
    /// <summary>Copies and indexes the project once and makes the preview.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A label with an anchor is repaired, and its anchor is the one Delphi would write.</summary>
    /// <param name="pControl">The control with the finding.</param>
    /// <param name="pMoves">The moves.</param>
    /// <param name="pChanged">The numbers that change, with a blank between them.</param>
    [Test]
    [TestCase('RightEdgeStays', 'HitRight|free-room|HitRight.Left HitRight.Width', '|')]
    [TestCase('MiddleStays', 'HitCentre|free-room|HitCentre.Left HitCentre.Width', '|')]
    [TestCase('PushesAnchors', 'HitPush|shift|EdPush.Left HitPush.Width LiveCentre.AnchorX LiveCentre.Left LiveRight.AnchorX LiveRight.Left StoredMid.AnchorX StoredMid.Left', '|')]
    [TestCase('Docked', 'HitDock|free-room|HitDock.AnchorX HitDock.Width', '|')]
    [TestCase('Down', 'HitDown|free-room|HitDown.AnchorY HitDown.Height', '|')]
    [TestCase('FilledByAnEdit', 'HitFull|free-room shift frame|EdFull.Left EdFull.Width HitFull.AnchorX HitFull.Width P9.Width', '|')]
    procedure Anchors(const pControl, pMoves, pChanged: string);
    /// <summary>A column of a table grows by the same amount in every row, and nothing else of the table changes.</summary>
    /// <param name="pControl">The control with the finding.</param>
    /// <param name="pSame">Numbers that grow by the same amount as the Width of that control.</param>
    /// <param name="pLess">Numbers that become smaller by the same amount.</param>
    [Test]
    [TestCase('DockedCells', 'HitB|NameA.Width NameC.Width NameD.Width NameA.AnchorX NameC.AnchorX NameD.AnchorX HitB.AnchorX TextA.Left TextB.Left TextC.Left TextD.Left|TextA.Width TextB.Width TextC.Width TextD.Width', '|')]
    [TestCase('LooseCells', 'HitLoose|LabA.Width LabC.Width LabA.AnchorX LabC.AnchorX HitLoose.AnchorX EdA.Left EdB.Left EdC.Left FeA.Left FeB.Left FeC.Left|', '|')]
    [TestCase('NarrowStep', 'HitNarrow|WCell0.Width WCell2.Width|WCell0.Left WCell2.Left HitNarrow.Left WText0.Width WText1.Width WText2.Width', '|')]
    procedure Columns(const pControl, pSame, pLess: string);
    /// <summary>What is not sure is refused with its reason, and nothing of it changes.</summary>
    /// <param name="pControl">The control with the finding.</param>
    /// <param name="pReason">The reason.</param>
    /// <param name="pSentence">A part of the sentence.</param>
    [Test]
    [TestCase('OldPoint', 'HitOld|tied-by-anchor|the text is not set to that side', '|')]
    [TestCase('WrapsAndGrows', 'HitWrap|tied-by-anchor|where WrapAuto stands when the form is loaded is not sure', '|')]
    [TestCase('Repository', 'HitRepo|tied-by-anchor|the alignment can come from LabelItem', '|')]
    [TestCase('RowWithOtherEdges', 'HitOB|across-the-line|Heading in the row RowSpan has other edges than the column', '|')]
    [TestCase('CutsTheMiddle', 'HitTB|new-finding|the change would make a new finding', '|')]
    [TestCase('CodeMakesItSmaller', 'HitSmall|code-sets-place|it sets width of SideSmall', '|')]
    [TestCase('CodeCounts', 'HitCount|code-sets-place|it sets width of SideCount', '|')]
    [TestCase('CodeAndScaledForm', 'HitLargeS|code-sets-place|it sets width of SideLargeS', '|')]
    [TestCase('HeirHasItsOwnPoint', 'HitBase|heir|uHeir.dfm sets anchorx of HitBase itself', '|')]
    procedure Refusals(const pControl, pReason, pSentence: string);
    /// <summary>Code that gives the frame a plain number, larger than the one of the form file, does not stop the repair in it.</summary>
    [Test] procedure CodeMakesTheFrameLarger;
    /// <summary>A label that sizes itself is looked at where its AnchorX puts it, not where Left of the file says.</summary>
    [Test] procedure PlaceComesFromTheAnchor;
    /// <summary>The preview writes nothing, --apply writes exactly the numbers of the preview, a second run finds nothing more to do, and --undo gives back every byte.</summary>
    [Test] procedure WrittenAsShownAndTakenBack;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v314ormalign';
  FIXTURE = 'tests\lint-project\realignanchor';
  LIBRARY_NAME = 'lib';
  APP = 'app';

{ ---------- running ---------- }

procedure TDLTV314RealignTest.IndexOf(const pFolder: string);
begin
  var Db:= TPath.Combine(FWork, pFolder + '.sqlite');
  Assert.AreEqual(0, TDLEngine.Run(['index', TPath.Combine(FWork, pFolder), '--db', Db], FWork).ExitCode, 'index ' + pFolder);
end;

function TDLTV314RealignTest.Realign(const pFolder: string; const pMore: TArray<string>): string;
begin
  var Arguments: TArray<string>:= ['form-realign', '--db', TPath.Combine(FWork, pFolder + '.sqlite'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite')];
  var Ran:= TDLEngine.Run(Arguments + pMore, FWork);
  Assert.AreEqual(0, Ran.ExitCode, Ran.Both);
  Result:= Ran.StdOut;
end;

procedure TDLTV314RealignTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), FWork);
  IndexOf(LIBRARY_NAME);
  IndexOf(APP);
  FPlan:= Realign(APP, ['--json']);
end;

procedure TDLTV314RealignTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ ---------- reading a plan ---------- }

{ Calls pVisit for every object in the lists pList of all forms. }
procedure ForEach(const pJson, pList: string; const pVisit: TProc<TJSONObject>);
begin
  var Doc:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONObject, 'the plan is JSON: ' + pJson.Substring(0, 200));
    for var Form in TJSONObject(Doc).GetValue<TJSONArray>('forms') do
      for var Item in TJSONObject(Form).GetValue<TJSONArray>(pList) do
        pVisit(TJSONObject(Item));
  finally
    Doc.Free;
  end;
end;

{ `reason|sentence|moves`; '' when the control has no finding. }
function FindingOf(const pJson, pControl: string): string;
begin
  var Found:= '';
  ForEach(pJson, 'findings',
    procedure(pItem: TJSONObject)
    begin
      if not pItem.GetValue<string>('control', '').EndsWith(pControl) then
        Exit;
      var Moves:= '';
      for var Move in pItem.GetValue<TJSONArray>('moves') do
        Moves:= (Moves + ' ' + Move.Value).Trim;
      Found:= pItem.GetValue<string>('reason', '') + '|' + pItem.GetValue<string>('sentence', '') + '|' + Moves;
    end);
  Result:= Found;
end;

{ By how much a number, as in `Label1.Left`, changes; 0 = it does not. }
function StepOf(const pJson, pNumber: string): Integer;
begin
  var Step:= 0;
  ForEach(pJson, 'changes',
    procedure(pItem: TJSONObject)
    begin
      if pItem.GetValue<string>('control', '') + '.' + pItem.GetValue<string>('property', '') = pNumber then
        Step:= pItem.GetValue<Integer>('new') - pItem.GetValue<Integer>('old');
    end);
  Result:= Step;
end;

{ The changed numbers of the parent panel of a control, in the order of the alphabet. pNames: the controls that can be among them. }
function ChangedOf(const pJson: string; const pNames: TArray<string>): string;
begin
  var Found:= TStringList.Create;
  try
    ForEach(pJson, 'changes',
      procedure(pItem: TJSONObject)
      begin
        if MatchStr(pItem.GetValue<string>('control', ''), pNames) then
          Found.Add(pItem.GetValue<string>('control', '') + '.' + pItem.GetValue<string>('property', ''));
      end);
    Found.Sort;
    Result:= string.Join(' ', Found.ToStringArray);
  finally
    Found.Free;
  end;
end;

{ ---------- plan ---------- }

procedure TDLTV314RealignTest.Anchors(const pControl, pMoves, pChanged: string);
begin
  Assert.AreEqual('||' + pMoves, FindingOf(FPlan, pControl));
  var Names: TArray<string>:= [pControl];
  if pControl = 'HitPush' then
    Names:= Names + ['EdPush', 'LiveRight', 'LiveCentre', 'StoredMid']
  else if pControl = 'HitFull' then
    Names:= Names + ['EdFull', 'P9'];
  Assert.AreEqual(pChanged, ChangedOf(FPlan, Names));
  if pControl = 'HitPush' then
    for var Item in ['LiveRight', 'LiveCentre', 'StoredMid'] do
      Assert.AreEqual(StepOf(FPlan, Item + '.Left'), StepOf(FPlan, Item + '.AnchorX'), Item + ': the point moves with the label');
end;

procedure TDLTV314RealignTest.Columns(const pControl, pSame, pLess: string);
begin
  Assert.StartsWith('||', FindingOf(FPlan, pControl));
  Assert.Contains(FindingOf(FPlan, pControl), 'column');
  var Step:= StepOf(FPlan, pControl + '.Width');
  Assert.IsTrue(Step > 0, pControl + ' becomes wider');
  for var Name in pSame.Split([' '], TStringSplitOptions.ExcludeEmpty) do
    Assert.AreEqual(Step, StepOf(FPlan, Name), Name);
  for var Name in pLess.Split([' '], TStringSplitOptions.ExcludeEmpty) do
    Assert.AreEqual(-Step, StepOf(FPlan, Name), Name);
  for var Name in ['ActA.Left', 'ActB.Left', 'RowA.Width', 'Docked.Width', 'Loose.Width', 'Wrapped.Width'] do
    Assert.AreEqual(0, StepOf(FPlan, Name), Name + ' stays');
end;

procedure TDLTV314RealignTest.Refusals(const pControl, pReason, pSentence: string);
begin
  var Found:= FindingOf(FPlan, pControl);
  Assert.StartsWith(pReason + '|', Found);
  Assert.Contains(Found, pSentence);
  Assert.EndsWith('|', Found, 'a refused finding has no moves');
  Assert.AreEqual('', ChangedOf(FPlan, [pControl]), 'and no changes');
end;

procedure TDLTV314RealignTest.CodeMakesTheFrameLarger;
begin
  Assert.AreEqual('||free-room', FindingOf(FPlan, 'HitLarge'));
  Assert.AreEqual('HitLarge.AnchorX HitLarge.Width', ChangedOf(FPlan, ['HitLarge', 'EdSideLarge', 'SideLarge', 'InSideLarge']));
end;

procedure TDLTV314RealignTest.PlaceComesFromTheAnchor;
begin
  Assert.AreNotEqual('', FindingOf(FPlan, 'HitStale'), 'its AnchorX puts it under EdStale');
  Assert.AreEqual('', FindingOf(FPlan, 'GoodStale'), 'its AnchorX keeps it away from EdGood, its Left would not');
end;

{ ---------- writing ---------- }

procedure TDLTV314RealignTest.WrittenAsShownAndTakenBack;
const
  COPY_NAME = 'written';
begin
  var Folder:= TPath.Combine(FWork, COPY_NAME);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE + '\' + APP), Folder);
  IndexOf(COPY_NAME);
  var Forms:= TDirectory.GetFiles(Folder, '*.dfm');
  var Expected: TArray<string>:= nil;
  for var Path in Forms do
    Expected:= Expected + [TFile.ReadAllText(Path, TEncoding.ANSI)];
  var Shown:= Realign(COPY_NAME, ['--json']);
  for var I:= 0 to High(Forms) do
    Assert.AreEqual(Expected[I], TFile.ReadAllText(Forms[I], TEncoding.ANSI), 'the preview writes nothing: ' + Forms[I]);
  Realign(COPY_NAME, ['--apply']);
  var Doc:= TJSONObject.ParseJSONValue(Shown);
  try
    for var Form in TJSONObject(Doc).GetValue<TJSONArray>('forms') do
    begin
      var Path:= TJSONObject(Form).GetValue<string>('file');
      var Lines:= TFile.ReadAllText(TPath.Combine(TDLPaths.Repo(FIXTURE + '\' + APP), ExtractFileName(Path)), TEncoding.ANSI).Split([#13#10]);
      for var Item in TJSONObject(Form).GetValue<TJSONArray>('changes') do
      begin
        var Line:= Item.GetValue<Integer>('line') - 1;
        var Old:= Format('%s = %d', [Item.GetValue<string>('property'), Item.GetValue<Integer>('old')]);
        Assert.AreEqual(Old, Lines[Line].Trim, 'the preview names the line');
        Lines[Line]:= Lines[Line].Replace(Old, Format('%s = %d', [Item.GetValue<string>('property'), Item.GetValue<Integer>('new')]));
      end;
      Assert.AreEqual(string.Join(#13#10, Lines), TFile.ReadAllText(Path, TEncoding.ANSI), 'written as shown: ' + Path);
    end;
  finally
    Doc.Free;
  end;
  Assert.Contains(Shown, 'AnchorX', 'control: an anchor was among the changes');
  ForEach(Realign(COPY_NAME, ['--json']), 'changes',
    procedure(pItem: TJSONObject)
    begin
      Assert.Fail('a second run changes ' + pItem.ToJSON);
    end);
  Realign(COPY_NAME, ['--undo']);
  for var I:= 0 to High(Forms) do
    Assert.AreEqual(Expected[I], TFile.ReadAllText(Forms[I], TEncoding.ANSI), 'taken back: ' + Forms[I]);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV314RealignTest);

end.
