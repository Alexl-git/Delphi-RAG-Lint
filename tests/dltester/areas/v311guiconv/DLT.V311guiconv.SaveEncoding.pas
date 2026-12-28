unit DLT.V311guiconv.SaveEncoding;

/// <summary>The text encoding of a rule book: found on Open, asked for before a character is lost, kept by Save As, UTF-16 with its mark.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-save-encoding.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V311guiconv.Editor;

type
  /// <summary>The text encoding of a rule book: found on Open, asked for before a character is lost, kept by Save As, UTF-16 with its mark.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiSaveEncodingTest = class(TGuiFixture)
  strict private
    procedure OtherFiles(pEd: TGuiEditor);
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
    /// <summary>It copies and pastes.</summary>
    /// <returns>True.</returns>
    function NeedsClipboard: Boolean; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311SaveEncodingCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.DateUtils,
  System.IOUtils,
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..14] of string = (
    'main.window', 'encoding.menu', 'load.status.ascii7', 'save.ascii.wrote', 'save.ascii.silent', 'nonascii.invoke', 'nonascii.picker',
    'nonascii.in.model', 'save.nonascii.asks', 'save.cancel.keeps.bytes', 'save.yes.writes.utf8', 'save.again.silent', 'saveas.keeps.level',
    'reopen.detects.utf8', 'utf16.bom.added');

function TV311GuiSaveEncodingTest.NeedsClipboard: Boolean;
begin
  Result:= True;
end;

const
  O_UMLAUT = Char($00F6);
  NAME = 'Gr' + O_UMLAUT + 'sse';
  BOOK_TEXT = '#convert Unit.TFrom -> Unit.TTo, Unit'#13#10'#link Text <- Text'#13#10'#default Caption = ''untitled'''#13#10;
  OLD_HOURS = -2;

function RawBytes(const pPath: string): string;
begin
  Result:= '';
  if not TFile.Exists(pPath) then Exit;
  for var B: Byte in TFile.ReadAllBytes(pPath) do Result:= Result + Char(B);
end;

function HoldsUtf8Umlaut(const pPath: string): Boolean;
begin
  Result:= RawBytes(pPath).Contains('Gr' + Char($00C3) + Char($00B6));
end;

{ File > Save on a book with an old time; answers a question with pButton. '' in pAsked = it asked nothing. }
function SaveBook(pEd: TGuiEditor; const pPath, pButton: string; out pAsked: string): Boolean;
begin
  var Old: TDateTime:= IncHour(Now, OLD_HOURS);
  TFile.SetLastWriteTime(pPath, Old);
  Old:= TFile.GetLastWriteTime(pPath);
  pEd.Menu('File|Save');
  pAsked:= '';
  var Box: HWND:= pEd.WaitCls(CLS_MESSAGE, ABSENT_SEC * 2);
  if Box <> 0 then
  begin
    pAsked:= pEd.BoxText(Box);
    if pAsked = '' then pAsked:= 'a question whose text could not be read';
    pEd.Answer(pButton);
  end;
  pEd.Idle;
  Result:= TFile.GetLastWriteTime(pPath) <> Old;
end;

procedure TV311GuiSaveEncodingTest.OtherFiles(pEd: TGuiEditor);
var
  Asked: string;
begin
  var Saved: string:= P('Saved.rules');
  if Planted('level') then pEd.Menu('File|Encoding|ASCII-7');
  pEd.Menu('File|Save As...');
  var Why: string:= pEd.SaveTo(Saved);
  pEd.Wait(STEP_SEC,
    function: Boolean
    begin
      Result:= TFile.Exists(Saved) or (pEd.WaitCls(CLS_MESSAGE, 0) <> 0);
    end);
  var Silent: Boolean:= pEd.WaitCls(CLS_MESSAGE, 1) = 0;
  if not Silent then pEd.Answer('Cancel');
  pEd.Idle;
  Check('saveas.keeps.level', (Why = '') and Silent and HoldsUtf8Umlaut(Saved), Format('%s asked=%s', [Why, BoolToStr(not Silent, True)]));
  if Planted('reopen') then TFile.WriteAllText(Saved, BOOK_TEXT, TEncoding.ASCII);

  pEd.Menu('File|Open...');
  Why:= pEd.OpenFrom(Saved);
  var Line: string:= pEd.WaitStatus('Loaded Saved\.rules', STEP_SEC);
  Check('reopen.detects.utf8', (Why = '') and Line.Contains('Loaded Saved.rules (UTF-8)'), Why + ' ' + Line);
  pEd.Idle;

  { UTF-16 without its mark }
  var Wide: string:= P('U16.rules');
  if Planted('utf16') then TFile.WriteAllText(Wide, BOOK_TEXT, TEncoding.ASCII) else TFile.WriteAllBytes(Wide, TEncoding.Unicode.GetBytes(BOOK_TEXT));
  pEd.Menu('File|Open...');
  Why:= pEd.OpenFrom(Wide);
  Line:= pEd.WaitStatus('Loaded U16\.rules', STEP_SEC);
  pEd.Idle;
  SaveBook(pEd, Wide, 'Cancel', Asked);
  Check('utf16.bom.added', (Why = '') and Line.Contains('Loaded U16.rules (UTF-16)') and (Asked = '') and RawBytes(Wide).StartsWith(Char($00FF) + Char($00FE)) and
    pEd.StatusIs('saved with a BOM'), Format('%s %s asked=%s status %s', [Why, Line, Asked, pEd.Status]));
end;

procedure TV311GuiSaveEncodingTest.Drive;
var
  Asked: string;
begin
  var Db: string:= TGuiStage.Project(P('prj'), FIX_PAS, FIX_DFM);
  var Book: string:= Put('Start.rules', BOOK_TEXT);
  if Planted('notascii') then TFile.WriteAllText(Book, BOOK_TEXT, TEncoding.UTF8);
  var Ed: TGuiEditor:= TGuiEditor.Create([Book, '--project-db', Db]);
  try
    if not Check('main.window', Ed.Main <> 0) then Exit;
    Ed.Idle;
    Check('encoding.menu', TGuiWin.MenuCaptions(Ed.Main).Contains('File|Encoding'), TGuiWin.MenuCaptions(Ed.Main));
    Check('load.status.ascii7', Ed.StatusIs('ASCII-7'), Ed.Status);
    var Wrote: Boolean:= SaveBook(Ed, Book, 'Cancel', Asked);
    Check('save.ascii.wrote', Wrote);
    Check('save.ascii.silent', (Asked = '') and (RawBytes(Book) = BOOK_TEXT), Asked + ' ' + Flat(RawBytes(Book)));

    { the view of the raw text cannot be edited: the character comes in through the name of a unit }
    Check('nonascii.invoke', Ed.Menu('Uses Units|Add unit...'));
    var Why: string:= Ed.PickTyped('Add unit (#use)', if Planted('plainname') then 'Grosse' else NAME);
    Check('nonascii.picker', Why = '', Why);
    Ed.Idle;
    var Raw: string:= Ed.Raw;
    Check('nonascii.in.model', Raw.Contains(NAME), Flat(Raw));

    Wrote:= SaveBook(Ed, Book, 'Cancel', Asked);
    Check('save.nonascii.asks', Asked.Contains('cannot be saved as ASCII-7') and Asked.Contains('U+00F6'), Asked);
    Check('save.cancel.keeps.bytes', (Asked <> '') and not Wrote and (RawBytes(Book) = BOOK_TEXT) and Ed.StatusIs('cancelled'), Ed.Status);
    Wrote:= SaveBook(Ed, Book, 'Yes', Asked);
    Check('save.yes.writes.utf8', (Asked <> '') and Wrote and RawBytes(Book).StartsWith('#') and HoldsUtf8Umlaut(Book) and Ed.StatusIs('as UTF-8'), Ed.Status);
    if Planted('again') then
    begin
      Ed.Menu('File|Encoding|ASCII-7');
      Ed.Idle;
    end;
    SaveBook(Ed, Book, 'Cancel', Asked);
    Check('save.again.silent', Asked = '', Asked);
    OtherFiles(Ed);
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiSaveEncodingTest.V311SaveEncodingCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311SaveEncodingCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiSaveEncodingTest);

end.