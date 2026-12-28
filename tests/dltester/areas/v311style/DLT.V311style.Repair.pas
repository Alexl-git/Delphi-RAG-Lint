unit DLT.V311style.Repair;

/// <summary>`form-colours` on the project tests\lint-project\colourrepair: what becomes a colour of Windows, what stays and why, and the proof
/// of what was written.</summary>
/// <remarks>A control whose name starts with Fix changes, one that starts with Stay does not; Code: only with --code. The stand-in library is the
/// one of tests\lint-project\stylecolours. Every test that writes works on a copy of its own. Category v311style.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Plan, write, take back.</summary>
  [TestFixture]
  [Category('v311style')]
  TDLTV311ColourRepairTest = class
  strict private
    FWork: string;
    FPlan: string;
    FCodePlan: string;
    procedure Index(const pFolder: string);
    function Colours(const pFolder: string; const pMore: TArray<string>; pExit: Integer = 0; const pLibrary: string = ''): string;
    function NewCopy(const pName: string): string;
  public
    /// <summary>Indexes the library and the project once and makes both previews.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>White, black and $F0F0F0, by name and by number, on the form itself and on its controls. Nothing else changes.</summary>
    [Test] procedure Changes;
    /// <summary>What stays has its reason.</summary>
    [Test]
    [TestCase('Yellow', 'StayYellow.Color,real-colour')]
    [TestCase('BlackOnYellow', 'StayYellow.Font.Color,pair')]
    [TestCase('BlackOnRedLabel', 'StayRed.Font.Color,pair')]
    [TestCase('OtherGrey', 'StaySilver.Color,looks-different')]
    [TestCase('Meaning', 'StayErrorEdit.Color,meaning')]
    [TestCase('OwnerDraw', 'StayDrawn.Color,draws-itself')]
    [TestCase('Line', 'StayLine.Color,picture')]
    [TestCase('AroundAPicture', 'StayLogo.Color,picture')]
    [TestCase('NavyOnTheForm', 'NavyForm.Color,pair')]
    [TestCase('UnknownClass', 'StayThing.Color,class-not-known')]
    [TestCase('AroundUnknown', 'ThingForm.Color,background-not-known')]
    [TestCase('NavyInAnHeir', 'StayPanel.Color,pair')]
    [TestCase('CodeToo', 'CodeSet.Color,code-sets-colour')]
    [TestCase('CodeUnknown', 'StayUnknown.Color,code-sets-colour')]
    [TestCase('CodeWith', 'StayWith.Color,code-sets-colour')]
    [TestCase('CodeCompares', 'StayCompared.Color,code-reads-colour')]
    [TestCase('OtherUnit', 'StayOther.Color,code-sets-colour')]
    [TestCase('Cast', 'StaySender.Color,code-sets-colour')]
    [TestCase('CodeReads', 'StayChosen.Color,code-reads-colour')]
    [TestCase('NoText', 'StayPaper.Color,no-text')]
    [TestCase('CodeInTheBase', 'StayBase.Color,code-sets-colour')]
    [TestCase('CodeYellow', 'CodeNote.Font.Color,pair')]
    procedure Stays(const pColour, pReason: string);
    /// <summary>With --code the statement and the value of the form change together; a routine called ShowWarning keeps both.</summary>
    [Test] procedure Code;
    /// <summary>A program with a VCL style: its colours of Windows do not follow it. A colour the style hides is not listed.</summary>
    [Test] procedure Styled;
    /// <summary>Without a library index the controls that come with Delphi are known: the same colours change, and the class nobody knows
    /// is named.</summary>
    [Test] procedure WithoutLibrary;
    /// <summary>--apply with nothing to change says so and does not ask for --apply.</summary>
    [Test] procedure NothingToChange;
    /// <summary>--form looks at one form.</summary>
    [Test] procedure OneForm;
    /// <summary>Neither the text nor the JSON preview writes; the preview document holds the new lines.</summary>
    [Test] procedure PreviewWritesNothing;
    /// <summary>Only the planned words differ, in forms and in the unit; a second run finds nothing to do; --undo gives every byte back.</summary>
    [Test] procedure WriteAndUndo;
    /// <summary>A binary form stays binary and gets the same values.</summary>
    [Test] procedure BinaryStaysBinary;
    /// <summary>Flags that exclude each other, and an unknown one.</summary>
    [Test] procedure Usage;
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
  AREA = 'v311style';
  FIXTURE = 'tests\lint-project\colourrepair';
  LIBRARY_FIXTURE = 'tests\lint-project\stylecolours\lib';
  LIBRARY_NAME = 'lib';
  APP = 'app';
  STYLED_APP = 'styled';
  CHANGED = 'FixBase.Color FixEdit.Color FixEdit.Font.Color FixFace.Color FixHeir.Color FixLabel.Font.Color FixNumber.Color FixRedTest.Color FixSender.Color PlainForm.Color PlainForm.Font.Color';

procedure TDLTV311ColourRepairTest.Index(const pFolder: string);
begin
  Assert.AreEqual(0, TDLEngine.Run(['index', TPath.Combine(FWork, pFolder), '--db', TPath.Combine(FWork, pFolder + '.sqlite'), '--library-db', 'none'], FWork).ExitCode, 'index ' + pFolder);
end;

function TDLTV311ColourRepairTest.Colours(const pFolder: string; const pMore: TArray<string>; pExit: Integer; const pLibrary: string): string;
begin
  var LibraryDb:= if pLibrary <> '' then pLibrary else TPath.Combine(FWork, LIBRARY_NAME + '.sqlite');
  var Arguments: TArray<string>:= ['form-colours', '--db', TPath.Combine(FWork, pFolder + '.sqlite'), '--library-db', LibraryDb];
  var Ran:= TDLEngine.Run(Arguments + pMore, FWork);
  Assert.AreEqual(pExit, Ran.ExitCode, Ran.Both);
  Result:= if pExit = 0 then Ran.StdOut else Ran.StdErr;
end;

function TDLTV311ColourRepairTest.NewCopy(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE + '\' + APP), Result);
end;

procedure TDLTV311ColourRepairTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), FWork);
  TDirectory.Copy(TDLPaths.Repo(LIBRARY_FIXTURE), TPath.Combine(FWork, LIBRARY_NAME));
  Index(LIBRARY_NAME);
  Index(APP);
  FPlan:= Colours(APP, ['--json']);
  FCodePlan:= Colours(APP, ['--json', '--code']);
end;

procedure TDLTV311ColourRepairTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ ---------- reading a plan ---------- }

procedure ForEachItem(const pJson: string; const pVisit: TProc<TJSONObject>);
begin
  var Root:= TJSONObject.ParseJSONValue(pJson) as TJSONObject;
  try
    for var Item in Root.GetValue<TJSONArray>('items') do
      pVisit(Item as TJSONObject);
  finally
    Root.Free;
  end;
end;

function NameOf(const pItem: TJSONObject): string;
begin
  Result:= pItem.GetValue<string>('control') + '.' + pItem.GetValue<string>('property');
end;

{ The changes, sorted; pExtension '' = forms and units. }
function ChangesOf(const pJson: string; const pExtension: string = ''): string;
begin
  var Names:= TStringList.Create;
  try
    Names.Sorted:= True;
    Names.Duplicates:= dupAccept;
    ForEachItem(pJson,
      procedure(pItem: TJSONObject)
      begin
        if pItem.GetValue<Boolean>('changes') and ((pExtension = '') or SameText(ExtractFileExt(pItem.GetValue<string>('file')), pExtension)) then
          Names.Add(NameOf(pItem));
      end);
    Result:= string.Join(' ', Names.ToStringArray);
  finally
    Names.Free;
  end;
end;

{ The reasons of one colour, one for each place it is written in. }
function ReasonsOf(const pJson, pColour: string): string;
begin
  var Reasons:= '';
  ForEachItem(pJson,
    procedure(pItem: TJSONObject)
    begin
      if NameOf(pItem) = pColour then
        Reasons:= (Reasons + ' ' + pItem.GetValue<string>('reason')).Trim;
    end);
  Result:= Reasons;
end;

{ ---------- the plan ---------- }

procedure TDLTV311ColourRepairTest.Changes;
begin
  Assert.AreEqual(CHANGED, ChangesOf(FPlan));
  ForEachItem(FPlan,
    procedure(pItem: TJSONObject)
    begin
      if not pItem.GetValue<Boolean>('changes') then
        Exit;
      var IsText: Boolean:= EndsText('Font.Color', NameOf(pItem));
      Assert.AreEqual(if IsText then 'clWindowText' else if StartsText('FixFace', NameOf(pItem)) then 'clBtnFace' else 'clWindow', pItem.GetValue<string>('new'), NameOf(pItem));
    end);
end;

procedure TDLTV311ColourRepairTest.Stays(const pColour, pReason: string);
begin
  Assert.AreEqual(pReason, ReasonsOf(FPlan, pColour), FPlan);
end;

procedure TDLTV311ColourRepairTest.Code;
begin
  Assert.AreEqual('CodeOnly.Font.Color CodeSet.Color', ChangesOf(FCodePlan, '.pas'));
  Assert.AreEqual('CodeSet.Color ' + CHANGED, ChangesOf(FCodePlan, '.dfm'));
  Assert.AreEqual('meaning meaning', ReasonsOf(FCodePlan, 'CodeMeant.Color'));
  Assert.AreEqual('real-colour', ReasonsOf(FCodePlan, 'CodeNote.Color'));
end;

procedure TDLTV311ColourRepairTest.Styled;
begin
  Index(STYLED_APP);
  var Plan:= Colours(STYLED_APP, ['--json', '--code']);
  Assert.AreEqual('', ChangesOf(Plan));
  Assert.AreEqual('vcl-style', ReasonsOf(Plan, 'StaySkin.Color'));
  Assert.AreEqual('', ReasonsOf(Plan, 'HiddenSkin.Color'));
end;

procedure TDLTV311ColourRepairTest.WithoutLibrary;
begin
  var Plan:= Colours(APP, ['--json'], 0, 'none');
  Assert.AreEqual(CHANGED, ChangesOf(Plan));
  Assert.AreEqual('class-not-known', ReasonsOf(Plan, 'StayThing.Color'));
  Assert.Contains(Plan, '"unknown_classes": ['#13#10'    "TMyThing"'#13#10'  ]');
  Assert.Contains(Colours(APP, [], 0, 'none'), 'not known, and their own colours and a form they lie on stay: TMyThing'#13#10);
end;

procedure TDLTV311ColourRepairTest.NothingToChange;
begin
  var Said:= Colours(APP, ['--apply', '--form', 'uNavy.dfm']);
  Assert.Contains(Said, 'nothing to change: no file written');
  Assert.DoesNotContain(Said, 'add --apply');
  Said:= Colours(APP, ['--form', 'uNavy.dfm']);
  Assert.Contains(Said, 'preview: nothing to change');
  Assert.DoesNotContain(Said, 'add --apply');
end;

procedure TDLTV311ColourRepairTest.OneForm;
begin
  Assert.AreEqual('FixBase.Color', ChangesOf(Colours(APP, ['--json', '--form', 'uBase.dfm'])));
end;

{ ---------- writing ---------- }

{ Every file of a folder with its content. }
function BytesOf(const pFolder: string): string;
begin
  Result:= '';
  for var Path in TDirectory.GetFiles(pFolder) do
    if MatchText(ExtractFileExt(Path), ['.pas', '.dfm']) then
      Result:= Result + ExtractFileName(Path) + '|' + TEncoding.ANSI.GetString(TFile.ReadAllBytes(Path));
end;

procedure TDLTV311ColourRepairTest.PreviewWritesNothing;
begin
  var Folder:= TPath.Combine(FWork, APP);
  var Before:= BytesOf(Folder);
  Assert.Contains(Colours(APP, []), 'preview: nothing written');
  Assert.Contains(Colours(APP, ['--all']), 'StayYellow.Color: clYellow  STAYS: ');
  Assert.Contains(Colours(APP, ['--preview-json', '--code']), 'CodeSet.Color:= clWindow');
  Assert.AreEqual(Before, BytesOf(Folder));
end;

procedure TDLTV311ColourRepairTest.WriteAndUndo;
begin
  var Folder:= NewCopy('undo');
  Index('undo');
  var Before:= BytesOf(Folder);
  Assert.Contains(Colours('undo', ['--undo'], 1), 'there is no run to take back');
  Assert.Contains(Colours('undo', ['--apply', '--code']), 'applied: ');
  Assert.Contains(TFile.ReadAllText(TPath.Combine(Folder, 'uCode.pas')), '    CodeSet.Color:= clWindow'#13#10'  else'#13#10'    CodeSet.Color:= clRed;');
  Assert.Contains(TFile.ReadAllText(TPath.Combine(Folder, 'uPlain.dfm')), '    Color = clBtnFace'#13#10);
  Assert.AreEqual(Before.Replace('clWhite', 'clWindow').Replace('clBlack', 'clWindowText').Replace('16777215', 'clWindow').Replace('15790320', 'clBtnFace').Length,
    BytesOf(Folder).Replace('clWhite', 'clWindow').Replace('clBlack', 'clWindowText').Length, 'nothing but the words');
  var Written:= BytesOf(Folder);
  Index('undo');
  Assert.AreEqual('', ChangesOf(Colours('undo', ['--json', '--code'])), 'a second run has nothing to do');
  Assert.AreEqual(Written, BytesOf(Folder));
  Assert.Contains(Colours('undo', ['--undo']), 'have their old content again');
  Assert.AreEqual(Before, BytesOf(Folder));
end;

procedure TDLTV311ColourRepairTest.BinaryStaysBinary;
begin
  var Folder:= NewCopy('binary');
  var Form:= TPath.Combine(Folder, 'uPlain.dfm');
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
  Assert.AreEqual(CHANGED, ChangesOf(Colours('binary', ['--json', '--apply'])));
  Assert.AreEqual($FF, Integer(TFile.ReadAllBytes(Form)[0]), 'still binary');
  Assert.AreEqual('', ChangesOf(Colours('binary', ['--json'])), 'the new names are in the file');
end;

procedure TDLTV311ColourRepairTest.Usage;
begin
  Assert.Contains(Colours(APP, ['--apply', '--undo'], 2), 'exclude each other');
  Assert.Contains(Colours(APP, ['--preview-json', '--apply'], 2), '--preview-json shows what would be written');
  Assert.Contains(Colours(APP, ['--undo', '--code'], 2), 'the whole last run');
  Colours(APP, ['--nonsense'], 3);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311ColourRepairTest);

end.
