unit DLT.V300formv14.Realign;

/// <summary>`form-realign` on the project tests\lint-project\visualrealign: one control for every move and one for every refusal, and the
/// proof of what was written: the VCL loads the form and every control is where the plan says.</summary>
/// <remarks>A control whose name starts with Hit has a finding. Every test that writes works on a copy of its own. Category v300formv14.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Plan, write, take back.</summary>
  [TestFixture]
  [Category('v300formv14')]
  TDLTV300RealignTest = class
  strict private
    FWork: string;
    FPlan: string;
    function Index(const pFolder: string): string;
    function Realign(const pFolder: string; const pMore: TArray<string>; pExit: Integer = 0): string;
    function NewCopy(const pName: string): string;
  public
    /// <summary>Copies and indexes the project once and makes the preview.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Each move repairs its control, and the numbers are the ones that follow from the size of the text.</summary>
    [Test]
    [TestCase('FreeRoom', 'HitFree|free-room|HitFree.Width', '|')]
    [TestCase('Shift', 'HitShift|shift|BtnShift.Left EdShift.Left HitShift.Width', '|')]
    [TestCase('Column', 'HitColumn|column|EdColA.Left EdColB.Left EdColC.Left HitColumn.Width', '|')]
    [TestCase('Frame', 'HitFrame|shift frame|BoxFrame.Width BoxRight.Left EdFrame.Left HitFrame.Width', '|')]
    [TestCase('Under', 'HitUnder|shift|EdUnder.Left', '|')]
    [TestCase('Down', 'HitDown|shift|EdDown.Top HitDown.Height', '|')]
    [TestCase('ToTheLeft', 'HitRight|free-room|HitRight.Left HitRight.Width', '|')]
    [TestCase('BothSides', 'HitCentre|free-room|HitCentre.Left HitCentre.Width', '|')]
    [TestCase('Button', 'HitButton|free-room|HitButton.Width', '|')]
    [TestCase('Rows', 'HitRows|free-room|HitRows.Height', '|')]
    [TestCase('BesideCode', 'HitPanel|free-room|HitPanel.Width', '|')]
    [TestCase('NoHeight', 'HitAuto|shift|EdAuto.Left HitAuto.Width', '|')]
    [TestCase('Grid', 'HitGrid|free-room shift frame|EdGrid.Left Grid.PanelWidth Grid.Width HitGrid.Width', '|')]
    procedure Moves(const pControl, pMoves, pChanged: string);
    /// <summary>Each refusal has its reason and a sentence with the name of what is in the way.</summary>
    [Test]
    [TestCase('CodeSetsPlace', 'HitCode|code-sets-place|of ucode.pas decides where controls are: it sets left of EdCode', '|')]
    [TestCase('MadeInCode', 'HitMade|code-sets-place|of a control (fmade)', '|')]
    [TestCase('Heir', 'HitBase|heir|uPlaceHeir.dfm sets left of EdBase', '|')]
    [TestCase('HeirBeside', 'HitBeside|heir|uPlaceHeir.dfm puts HitHeir beside HitBeside', '|')]
    [TestCase('NotInThisFile', 'HitHeir|not-in-this-file|EdMore is set in uPlaceBase.dfm', '|')]
    [TestCase('FrameFile', 'HitPart|frame-file|the forms it lies on give it its size', '|')]
    [TestCase('ClassNotKnown', 'HitUnknown|class-not-known|TMyThing', '|')]
    [TestCase('SizeNotKnown', 'HitSize|size-not-known|the place of EdHigh', '|')]
    [TestCase('ParentPlaces', 'HitFlow|parent-places-children|TFlowPanel', '|')]
    [TestCase('ParentKind', 'HitSheet|parent-kind|TTabSheet', '|')]
    [TestCase('AcrossTheLine', 'HitAcross|across-the-line|EdBelow lies across the line', '|')]
    [TestCase('FormTooSmall', 'HitGrow|form-too-small|no limit for its size was given', '|')]
    [TestCase('Docked', 'HitDocked|docked|Align = alCustom', '|')]
    [TestCase('TiedByAnchor', 'HitTied|tied-by-anchor|AnchorX', '|')]
    [TestCase('NotSolved', 'HitStart|not-solved|it starts on the other control', '|')]
    [TestCase('NewFinding', 'HitNew|new-finding|BtnTied and BtnStays would overlap more than before', '|')]
    procedure Refusals(const pControl, pReason, pSentence: string);
    /// <summary>A unit that is newer than the index stops its form: the index cannot say what the code sets.</summary>
    [Test] procedure IndexOld;
    /// <summary>With a limit the form grows and what is docked and anchored follows; a limit that is too small is named.</summary>
    [Test] procedure FormGrowsToALimit;
    /// <summary>A preview, also as HTML, leaves every byte of the project.</summary>
    [Test] procedure PreviewWritesNothing;
    /// <summary>--apply writes; the VCL loads each written form and every control lies where the plan says, every other one where it was.
    /// A second run finds nothing more to repair.</summary>
    [Test] procedure WrittenFormsLoadAsPlanned;
    /// <summary>--undo gives back the bytes, once; a form that was changed since is refused and nothing is written.</summary>
    [Test] procedure UndoGivesBackTheBytes;
    /// <summary>A binary form gets the same numbers as its text twin and stays binary.</summary>
    [Test] procedure BinaryStaysBinary;
    /// <summary>Flags that do not fit together are a usage error and write nothing.</summary>
    [Test] procedure Usage;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.SysUtils,
  System.Types,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.DBCGrids,
  Vcl.DBCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  DLT.Engine,
  DLT.OwnStation,
  DLT.Paths,
  DLT.WorkDir;

type
  TLiveForm = class(TForm);

const
  AREA = 'v300formv14';
  FIXTURE = 'tests\lint-project\visualrealign';
  LIBRARY_NAME = 'lib';
  APP = 'app';
  TESTS = 'DLT.V300formv14.Realign.TDLTV300RealignTest.';
  LIVE_FORMS: array[0..2] of string = ('uMoves', 'uGrow', 'uGrid');
  WIDE: array[0..1] of string = ('--max-client-width', '700');

{ ---------- running ---------- }

function TDLTV300RealignTest.Index(const pFolder: string): string;
begin
  Result:= TPath.Combine(FWork, pFolder + '.sqlite');
  Assert.AreEqual(0, TDLEngine.Run(['index', TPath.Combine(FWork, pFolder), '--db', Result], FWork).ExitCode, 'index ' + pFolder);
end;

function TDLTV300RealignTest.Realign(const pFolder: string; const pMore: TArray<string>; pExit: Integer): string;
begin
  var Arguments: TArray<string>:= ['form-realign', '--db', TPath.Combine(FWork, pFolder + '.sqlite'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite')];
  var Ran:= TDLEngine.Run(Arguments + pMore, FWork);
  Assert.AreEqual(pExit, Ran.ExitCode, Ran.Both);
  Result:= if pExit = 0 then Ran.StdOut else Ran.StdErr;
end;

function TDLTV300RealignTest.NewCopy(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE + '\' + APP), Result);
end;

procedure TDLTV300RealignTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), FWork);
  Index(LIBRARY_NAME);
  Index(APP);
  FPlan:= Realign(APP, ['--json']);
end;

procedure TDLTV300RealignTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ ---------- reading a plan ---------- }

{ Calls pVisit for every form of a plan. }
procedure ForEachForm(const pJson: string; const pVisit: TProc<TJSONObject>);
begin
  var Doc:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONObject, 'the plan is JSON: ' + pJson.Substring(0, 200));
    for var Form in TJSONObject(Doc).GetValue<TJSONArray>('forms') do
      pVisit(TJSONObject(Form));
  finally
    Doc.Free;
  end;
end;

function FormName(const pForm: TJSONObject): string;
begin
  Result:= TPath.GetFileNameWithoutExtension(pForm.GetValue<string>('file', ''));
end;

{ `reason|sentence|moves`; '' when the control has no finding. }
function FindingOf(const pJson, pControl: string): string;
begin
  var Found:= '';
  ForEachForm(pJson,
    procedure(pForm: TJSONObject)
    begin
      for var Item in pForm.GetValue<TJSONArray>('findings') do
        if Item.GetValue<string>('control', '') = pControl then
        begin
          var Moves:= '';
          for var Move in Item.GetValue<TJSONArray>('moves') do
            Moves:= (Moves + ' ' + Move.Value).Trim;
          Found:= Item.GetValue<string>('reason', '') + '|' + Item.GetValue<string>('sentence', '') + '|' + Moves;
        end;
    end);
  Result:= Found;
end;

{ `EdA.Left=112>165`, for one form ('' = all), sorted. }
function ChangesOf(const pJson, pForm: string): TArray<string>;
begin
  var Names:= TList<string>.Create;
  try
    ForEachForm(pJson,
      procedure(pItem: TJSONObject)
      begin
        if (pForm = '') or SameText(FormName(pItem), pForm) then
          for var Change in pItem.GetValue<TJSONArray>('changes') do
            Names.Add(Format('%s.%s=%s>%s', [Change.GetValue<string>('control', ''), Change.GetValue<string>('property', ''), Change.GetValue<string>('old', ''),
              Change.GetValue<string>('new', '')]));
      end);
    Names.Sort;
    Result:= Names.ToArray;
  finally
    Names.Free;
  end;
end;

{ ---------- plan ---------- }

procedure TDLTV300RealignTest.Moves(const pControl, pMoves, pChanged: string);
begin
  Assert.AreEqual('||' + pMoves, FindingOf(FPlan, pControl));
  var All:= ChangesOf(FPlan, '');
  for var Expected in pChanged.Split([' ']) do
  begin
    var Found:= False;
    for var Change in All do
      Found:= Found or Change.StartsWith(Expected + '=');
    Assert.IsTrue(Found, Expected + ' is not in ' + string.Join(' ', All));
  end;
end;

procedure TDLTV300RealignTest.Refusals(const pControl, pReason, pSentence: string);
begin
  var Found:= FindingOf(FPlan, pControl);
  Assert.StartsWith(pReason + '|', Found);
  Assert.Contains(Found, pSentence);
  Assert.EndsWith('|', Found, 'a refused finding has no moves');
end;

procedure TDLTV300RealignTest.IndexOld;
begin
  var Folder:= NewCopy('old');
  Index('old');
  Assert.StartsWith('||', FindingOf(Realign('old', ['--json']), 'HitGrid'), 'control: the index is new');
  var CodeUnit:= TPath.Combine(Folder, 'uGrid.pas');
  TFile.AppendAllText(CodeUnit, '{ later }' + sLineBreak);
  TFile.SetLastWriteTime(CodeUnit, Now + 1);
  var Plan:= Realign('old', ['--json']);
  Assert.StartsWith('index-old|uGrid.pas is newer than the index', FindingOf(Plan, 'HitGrid'), True);
  Assert.StartsWith('||', FindingOf(Plan, 'HitFree'), 'another form is not touched by it');
end;

procedure TDLTV300RealignTest.FormGrowsToALimit;
begin
  var Plan:= Realign(APP, ['--json', '--form', 'uGrow.dfm', WIDE[0], WIDE[1]]);
  Assert.EndsWith('|shift form', FindingOf(Plan, 'HitGrow'));
  var Changes:= string.Join(' ', ChangesOf(Plan, 'uGrow'));
  for var Name in ['.ClientWidth=', 'BtnRight.Left=', 'EdGrow.Left=', 'EdStretch.Width=', 'HitGrow.Width=', 'PanelBottom.Width='] do
    Assert.Contains(Changes, Name);
  Assert.AreEqual('', FindingOf(Plan, 'HitFree'), '--form looks at one form');
  Assert.StartsWith('form-too-small|the form would need ClientWidth = ', FindingOf(Realign(APP, ['--json', WIDE[0], '250']), 'HitGrow'));
end;

function BytesOf(const pFolder: string): string;
begin
  Result:= '';
  var Files:= TDirectory.GetFiles(pFolder);
  TArray.Sort<string>(Files);
  for var Path in Files do
    Result:= Result + ExtractFileName(Path) + ':' + TEncoding.ANSI.GetString(TFile.ReadAllBytes(Path)) + #10;
end;

procedure TDLTV300RealignTest.PreviewWritesNothing;
begin
  var Folder:= TPath.Combine(FWork, APP);
  var Before:= BytesOf(Folder);
  Assert.Contains(Realign(APP, []), 'preview: nothing written');
  var Page:= Realign(APP, ['--html']);
  Assert.Contains(Page, '<figcaption>after</figcaption>');
  Assert.Contains(Page, 'EdBelow lies across the line');
  Assert.AreEqual(Before, BytesOf(Folder));
end;

{ ---------- writing ---------- }

{ The form as a program would load it. }
function LoadForm(const pBytes: TBytes): TForm;
begin
  var Source:= TBytesStream.Create(pBytes);
  var Binary:= TMemoryStream.Create;
  try
    if (Length(pBytes) > 0) and (pBytes[0] = $FF) then
      Source.ReadResHeader
    else
    begin
      ObjectTextToBinary(Source, Binary);
      Binary.Position:= 0;
    end;
    Result:= TLiveForm.CreateNew(nil);
    try
      if Binary.Size > 0 then
        Binary.ReadComponent(Result)
      else
        Source.ReadComponent(Result);
      Result.HandleNeeded; { docking and TDBCtrlGrid adjust sizes with a window }
    except
      Result.Free;
      raise;
    end;
  finally
    Binary.Free;
    Source.Free;
  end;
end;

{ `EdA.Left` -> number for every control, and ClientWidth / ClientHeight of the form under '.'. }
function LiveNumbers(const pPath: string): TDictionary<string, Integer>;
begin
  Result:= TDictionary<string, Integer>.Create;
  var Form:= LoadForm(TFile.ReadAllBytes(pPath));
  try
    Result.Add('.ClientWidth', Form.ClientWidth);
    Result.Add('.ClientHeight', Form.ClientHeight);
    for var I:= 0 to Form.ComponentCount - 1 do
      if Form.Components[I] is TControl then
      begin
        var Control:= TControl(Form.Components[I]);
        Result.Add(Control.Name + '.Left', Control.Left);
        Result.Add(Control.Name + '.Top', Control.Top);
        Result.Add(Control.Name + '.Width', Control.Width);
        Result.Add(Control.Name + '.Height', Control.Height);
        if Control is TDBCtrlGrid then
          Result.Add(Control.Name + '.PanelWidth', TDBCtrlGrid(Control).PanelWidth);
      end;
  finally
    Form.Free;
  end;
end;

{ What the VCL makes of the written form that is not the old form with the planned numbers. }
function LiveDifference(const pOldPath, pNewPath: string; const pChanges: TArray<string>): string;
begin
  Result:= '';
  var Expected:= LiveNumbers(pOldPath);
  var Live:= LiveNumbers(pNewPath);
  try
    for var Change in pChanges do
    begin
      var Parts:= Change.Split(['=', '>']);
      if not Expected.ContainsKey(Parts[0]) then
        Result:= Result + sLineBreak + Parts[0] + ' is no number of a live control';
      Assert.AreEqual(Parts[1], IntToStr(Expected[Parts[0]]), 'old value of ' + Parts[0]);
      Expected[Parts[0]]:= StrToInt(Parts[2]);
    end;
    for var Item in Live do
      if Expected[Item.Key] <> Item.Value then
        Result:= Result + sLineBreak + Format('%s: live %d, planned %d', [Item.Key, Item.Value, Expected[Item.Key]]);
  finally
    Live.Free;
    Expected.Free;
  end;
end;

procedure TDLTV300RealignTest.WrittenFormsLoadAsPlanned;
begin
  if TDLOwnStation.Delegated(TESTS + 'WrittenFormsLoadAsPlanned') then
    Exit;
  var Folder:= NewCopy('live');
  Index('live');
  var Plan:= Realign('live', ['--json', '--apply', WIDE[0], WIDE[1]]);
  var Wrong:= '';
  for var Name in LIVE_FORMS do
  begin
    var Changes:= ChangesOf(Plan, Name);
    Assert.IsTrue(Length(Changes) > 0, Name + ' was changed');
    var Difference:= LiveDifference(TDLPaths.Repo(FIXTURE + '\' + APP + '\' + Name + '.dfm'), TPath.Combine(Folder, Name + '.dfm'), Changes);
    Assert.AreNotEqual('', LiveDifference(TDLPaths.Repo(FIXTURE + '\' + APP + '\' + Name + '.dfm'), TPath.Combine(Folder, Name + '.dfm'), Copy(Changes, 1)),
      'control: a change that is not in the plan is seen');
    if Difference <> '' then
      Wrong:= Wrong + sLineBreak + Name + Difference;
  end;
  Assert.AreEqual('', Wrong);
  var Again:= Realign('live', ['--json', WIDE[0], WIDE[1]]);
  Assert.AreEqual(0, Integer(Length(ChangesOf(Again, ''))), 'a second run changes nothing');
  Assert.AreEqual('', FindingOf(Again, 'HitShift'));
end;

procedure TDLTV300RealignTest.UndoGivesBackTheBytes;
begin
  var Folder:= NewCopy('undo');
  Index('undo');
  var Form:= TPath.Combine(Folder, 'uMoves.dfm');
  var Before:= TFile.ReadAllBytes(Form);
  Assert.Contains(Realign('undo', ['--undo'], 1), 'there is no run to take back');
  Assert.Contains(Realign('undo', ['--apply']), 'applied: ');
  var Written:= TFile.ReadAllBytes(Form);
  Assert.AreNotEqual(TEncoding.ANSI.GetString(Before), TEncoding.ANSI.GetString(Written), 'control: the run wrote');
  TFile.WriteAllBytes(Form, Written + [Ord(' ')]);
  Assert.Contains(Realign('undo', ['--undo'], 1), 'was changed after the run');
  Assert.AreEqual(Integer(Length(Written)) + 1, Integer(Length(TFile.ReadAllBytes(Form))), 'the changed form stays');
  TFile.WriteAllBytes(Form, Written);
  Assert.Contains(Realign('undo', ['--undo']), 'have their old content again');
  for var Path in TDirectory.GetFiles(Folder, '*.dfm') do
    Assert.AreEqual(TEncoding.ANSI.GetString(TFile.ReadAllBytes(TDLPaths.Repo(FIXTURE + '\' + APP + '\' + ExtractFileName(Path)))),
      TEncoding.ANSI.GetString(TFile.ReadAllBytes(Path)), Path);
  Assert.Contains(Realign('undo', ['--undo'], 1), 'there is no run to take back');
end;

procedure TDLTV300RealignTest.BinaryStaysBinary;
begin
  var Folder:= NewCopy('binary');
  var Form:= TPath.Combine(Folder, 'uMoves.dfm');
  var Text:= TBytesStream.Create(TFile.ReadAllBytes(Form));
  var Binary:= TBytesStream.Create;
  try
    ObjectTextToResource(Text, Binary);
    TFile.WriteAllBytes(Form, Copy(Binary.Bytes, 0, Binary.Size));
  finally
    Binary.Free;
    Text.Free;
  end;
  Index('binary');
  var Plan:= Realign('binary', ['--json', '--apply']);
  Assert.AreEqual(string.Join(' ', ChangesOf(FPlan, 'uMoves')), string.Join(' ', ChangesOf(Plan, 'uMoves')));
  Assert.IsTrue(Length(ChangesOf(Plan, 'uMoves')) > 0, 'control: something changed');
  Assert.AreEqual($FF, Integer(TFile.ReadAllBytes(Form)[0]), 'still binary');
  Assert.AreEqual(0, Integer(Length(ChangesOf(Realign('binary', ['--json']), 'uMoves'))), 'the new numbers are in the file');
end;

procedure TDLTV300RealignTest.Usage;
begin
  Assert.Contains(Realign(APP, ['--apply', '--undo'], 2), 'exclude each other');
  Assert.Contains(Realign(APP, ['--html', '--apply'], 2), '--html shows what would be written');
  Assert.Contains(Realign(APP, [WIDE[0], 'wide'], 2), 'takes a size in pixels');
  Realign(APP, ['--nonsense'], 3);
end;

initialization
  System.Classes.RegisterClasses([TLabel, TEdit, TButton, TGroupBox, TPanel, TDBCtrlGrid, TDBEdit]);
  TDUnitX.RegisterTestFixture(TDLTV300RealignTest);

end.