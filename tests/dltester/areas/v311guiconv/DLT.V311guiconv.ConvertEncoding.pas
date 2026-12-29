unit DLT.V311guiconv.ConvertEncoding;

/// <summary>The encoding questions of a conversion: a book that fits ASCII is lowered first, and a unit that cannot hold a name of the rules is raised only when the user says so.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-convert-encoding.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  Winapi.Windows,
  DUnitX.TestFramework,
  DLT.V311guiconv.ConvertTab,
  DLT.V311guiconv.Editor;

type
  /// <summary>The encoding questions of a conversion: a book that fits ASCII is lowered first, and a unit that cannot hold a name of the rules is raised only when the user says so.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiConvertEncodingTest = class(TGuiFixture)
  strict private
    FEd: TGuiEditor;
    FOriginal: string;
    FTab: TConvertTab;
    procedure AskAgain(const pUnit, pFault: string);
    function Backups: Integer;
    procedure Lower(const pOther, pOpen: string);
    procedure Mixed(const pUnit: string);
    function Question(out pBox: HWND; pSec: Double): string;
    procedure Rise(const pUnit: string);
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
    procedure V311ConvertEncodingCheck(const pId: string);
  end;

implementation

uses
  System.Generics.Collections,
  System.IOUtils,
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..28] of string = (
    'fixture.index', 'main.window', 'tab.controls', 'fixunit.added', 'lower.offer.asks', 'lower.notes', 'lower.other.book.bytes',
    'lower.other.book.backup', 'lower.open.book.bytes', 'lower.run.starts', 'lower.asked.once', 'raise.prerun.question', 'raise.prerun.no.stops',
    'raise.prerun.no.notes', 'raise.prerun.no.untouched', 'raise.prerun.cancel.no.notes', 'raise.prerun.status', 'raise.prerun.yes.notes',
    'raise.converted', 'raise.unit.bom', 'raise.backup', 'raise.no.second.question', 'mixed.question.names.only.refused', 'mixed.status.raised.one',
    'mixed.converted.three', 'mixed.batch.note.two', 'mixed.unit.bom', 'mixed.backups', 'mixed.no.second.question');

function TV311GuiConvertEncodingTest.NeedsClipboard: Boolean;
begin
  Result:= True;
end;

const
  COL_STATUS = 2;
  COL_NOTE = 7;
  { declares a name and uses it; %s = a suffix of both names }
  CODE = 'unit %s;'#13#10'interface'#13#10'procedure OldName%1:s;'#13#10'implementation'#13#10'procedure OldName%1:s;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  LOWER_BOOK = '#convert Vcl.StdCtrls.TLabel -> Vcl.StdCtrls.TStaticText, Vcl.StdCtrls'#13#10'#link Caption <- Caption'#13#10;
  RAISE_BOOK = '#use New'#$0414'me'#13#10; // a letter no Western code page has
  RAISED = '^Raised 1 file\(s\) to UTF-8 with BOM \(asked before the run\): FixUnit\.pas\. ';
  PLACE = 'encoding: Raise\.rules 1:9 U\+0414[^,]*FixUnit\.pas \(ASCII-7\)';
  VARIABLE = 'CONVRULES_BATCH';

function Bytes(const pPath: string; pCount: Integer): string;
begin
  Result:= '';
  if TFile.Exists(pPath) then
    for var B: Byte in Copy(TFile.ReadAllBytes(pPath), 0, pCount) do Result:= Result + B.ToHexString(2);
end;

function IsAscii(const pPath: string): Boolean;
begin
  Result:= True;
  for var B: Byte in TFile.ReadAllBytes(pPath) do Result:= Result and (B <= $7F);
end;

{ The content of a file, to compare it later. }
function Whole(const pPath: string): string;
begin
  Result:= Bytes(pPath, MaxInt);
end;

{ Presses Convert; the text of the question that follows, '' = none. }
function TV311GuiConvertEncodingTest.Question(out pBox: HWND; pSec: Double): string;
begin
  FEd.Idle;
  TGuiWin.Click(FTab.ConvertButton);
  pBox:= FEd.WaitCls(CLS_MESSAGE, pSec);
  Result:= FEd.BoxText(pBox);
end;

function TV311GuiConvertEncodingTest.Backups: Integer;
begin
  Result:= Length(TDirectory.GetFiles(P('prj'), 'FixUnit.pas.BCK*'));
end;

procedure TV311GuiConvertEncodingTest.Lower(const pOther, pOpen: string);
const
  NO_LOWER = 'nolower';
var
  Box: HWND;
begin
  var Asked: string:= Question(Box, STEP_SEC) + ' || ';
  if Box <> 0 then FEd.Answer(if Planted(NO_LOWER) then 'No' else 'Yes');
  Box:= FEd.WaitCls(CLS_MESSAGE, ABSENT_SEC * 10);
  if Box <> 0 then
  begin
    Asked:= Asked + FEd.BoxText(Box);
    FEd.Answer(if Planted(NO_LOWER) then 'No' else 'Yes');
  end;
  Check('lower.offer.asks', (Matches(Asked, 'YLower\.rules is saved as UTF-16 with BOM but every character in it fits ASCII-7\.') = 1) and (Matches(Asked, 'ZLower\.rules .* fits ASCII-7') >= 1), Asked);
  var Line: string:= FEd.WaitStatus('Converted \d+ of \d+ unit x book', SLOW_SEC);
  FEd.Idle;
  var Notes: string:= JoinedColumn(FTab.Grid, COL_NOTE);
  var Report: string:= '';
  for var F: string in TDirectory.GetFiles(P('rules'), 'convert-run-*.txt') do Report:= Report + Load(F);
  Check('lower.notes', (Matches(Notes, 'Saved YLower\.rules as ASCII-7 before converting') = 1) and (Matches(Notes, 'Saved ZLower\.rules as ASCII-7 before converting') = 1) and
    Report.Contains('Saved YLower.rules as ASCII-7') and Report.Contains('Saved ZLower.rules as ASCII-7'), Notes);
  Check('lower.other.book.bytes', IsAscii(pOther) and (Bytes(pOther, 1) = '23'), Bytes(pOther, 4));
  Check('lower.other.book.backup', Bytes(pOther + '.bak', 2) = 'FFFE', Bytes(pOther + '.bak', 4));
  Check('lower.open.book.bytes', IsAscii(pOpen) and (Bytes(pOpen, 1) = '23'), Bytes(pOpen, 4));
  Check('lower.run.starts', Match(Line, 'Converted \d+ of 2 unit x book pair'), Line);

  { once per book }
  if Planted('thirdbook') then
  begin
    TFile.WriteAllText(P('rules\XLower.rules'), LOWER_BOOK, TEncoding.Unicode);
    TGuiWin.Click(FTab.Extra('Refresh'));
    FEd.Idle;
    FTab.CheckAll;
  end;
  var Text: string:= Question(Box, ABSENT_SEC * 5);
  Check('lower.asked.once', not Text.Contains('fits ASCII-7'), Text);
  if Box <> 0 then FEd.Answer('No');
  FEd.Idle;
end;

{ The planted fault: the unit is plain again, so Convert has to ask. }
procedure TV311GuiConvertEncodingTest.AskAgain(const pUnit, pFault: string);
begin
  if not Planted(pFault) then Exit;
  TFile.WriteAllText(pUnit, FOriginal, TEncoding.ASCII);
  TGuiWin.Click(FTab.ConvertButton);
  FEd.WaitCls(CLS_MESSAGE, STEP_SEC);
end;

procedure TV311GuiConvertEncodingTest.Rise(const pUnit: string);
var
  Box: HWND;
begin
  var Before: string:= Whole(pUnit);
  var Count: Integer:= Backups;
  var Text: string:= Question(Box, STEP_SEC);
  Check('raise.prerun.question', Text.Contains('FixUnit.pas is ASCII-7') and Text.Contains('Raise.rules 1:9') and Text.Contains('U+0414') and Text.Contains('#use New') and Text.Contains('Yes = raise'), Text + ' ' + FEd.Status);
  if Box <> 0 then FEd.Answer(if Planted('raiseatonce') then 'Yes' else 'No');
  var Line: string:= FEd.WaitStatus('Convert not started', ABSENT_SEC * 10);
  FEd.Idle;
  Check('raise.prerun.no.stops', Line.Contains('Convert not started: change the rule text'), Line);
  var Notes: string:= JoinedColumn(FTab.Grid, COL_NOTE);
  Check('raise.prerun.no.notes', (Matches(Notes, PLACE) = 1), Notes);
  Check('raise.prerun.no.untouched', (Whole(pUnit) = Before) and (Backups = Count), Bytes(pUnit, 4));

  Question(Box, STEP_SEC);
  if Box <> 0 then FEd.Answer(if Planted('no') then 'No' else 'Cancel');
  Line:= FEd.WaitStatus('^Convert cancelled', ABSENT_SEC * 10);
  FEd.Idle;
  Notes:= JoinedColumn(FTab.Grid, COL_NOTE);
  Check('raise.prerun.cancel.no.notes', Line.StartsWith('Convert cancelled') and not Notes.Contains('encoding:') and (Whole(pUnit) = Before), Line + ' ' + Notes);

  Question(Box, STEP_SEC);
  if Box <> 0 then FEd.Answer(if Planted('neverraise') then 'Cancel' else 'Yes');
  Line:= FEd.WaitStatus('^Raised |cancelled', SLOW_SEC);
  FEd.Idle;
  Check('raise.prerun.status', Match(Line, RAISED), Line);
  Notes:= JoinedColumn(FTab.Grid, COL_NOTE);
  Check('raise.prerun.yes.notes', Matches(Notes, PLACE) = 1, Notes);
  Check('raise.converted', JoinedColumn(FTab.Grid, COL_STATUS).Contains('converted'), JoinedColumn(FTab.Grid, COL_STATUS));
  Check('raise.unit.bom', Bytes(pUnit, 3) = 'EFBBBF', Bytes(pUnit, 4));
  Check('raise.backup', Backups > Count, Format('before=%d after=%d', [Count, Backups]));
  AskAgain(pUnit, 'questionafter');
  Check('raise.no.second.question', FEd.WaitCls(CLS_MESSAGE, ABSENT_SEC) = 0, FEd.Forms);
  if Planted('questionafter') then FEd.Answer('Cancel');
  FEd.Idle;
end;

procedure TV311GuiConvertEncodingTest.Mixed(const pUnit: string);
var
  Box: HWND;
begin
  { two units that hold UTF-8 already beside the one that does not }
  for var U: string in ['Second', 'Third'] do
    if Planted('alone') then Break
    else FTab.Add(P('prj\' + U + '.pas'));
  if Planted('raisedbefore') then TFile.WriteAllText(pUnit, FOriginal, TEncoding.UTF8);
  if Planted('othertoo') then TFile.WriteAllText(P('prj\Second.pas'), Format(CODE, ['Second', '2']), TEncoding.ASCII);
  var Count: Integer:= Length(TDirectory.GetFiles(P('rules'), 'convert-run-*.txt'));
  var Text: string:= Question(Box, STEP_SEC);
  Check('mixed.question.names.only.refused', Text.Contains('FixUnit.pas is ASCII-7') and not Text.Contains('Second.pas') and not Text.Contains('Third.pas') and Text.Contains('Raise.rules 1:9'), Text);
  if Box <> 0 then FEd.Answer(if Planted('neverraise') then 'Cancel' else 'Yes');
  var Line: string:= FEd.WaitStatus('^Raised |cancelled', SLOW_SEC);
  FEd.Idle;
  Check('mixed.status.raised.one', Match(Line, RAISED), Line);
  Check('mixed.converted.three', (Matches(JoinedColumn(FTab.Grid, COL_STATUS), '\bconverted\b') = 3) and Line.Contains('Converted 3 of 3 unit x book pair'), JoinedColumn(FTab.Grid, COL_STATUS) + ' ' + Line);
  var Reports: TArray<string>:= TDirectory.GetFiles(P('rules'), 'convert-run-*.txt');
  TArray.Sort<string>(Reports);
  var Report: string:= if Reports = nil then '' else Load(Reports[High(Reports)]);
  Check('mixed.batch.note.two', (Length(Reports) > Count) and Match(Report, '^\t\tnote\t+batch: 2 unit\(s\) -- 2 ok'), Flat(Report));
  Check('mixed.unit.bom', Bytes(pUnit, 3) = 'EFBBBF', Bytes(pUnit, 4));
  Check('mixed.backups', TFile.Exists(P('prj\Second.pas.BCK1')) and TFile.Exists(P('prj\Third.pas.BCK1')) and (Backups > 0));
  AskAgain(pUnit, 'mixedafter');
  Check('mixed.no.second.question', FEd.WaitCls(CLS_MESSAGE, ABSENT_SEC) = 0, FEd.Forms);
end;

procedure TV311GuiConvertEncodingTest.Drive;
const
  UNITS: array[0..1] of string = ('Second', 'Third');
begin
  for var Folder: string in ['prj', 'rules'] do TDirectory.CreateDirectory(P(Folder));
  for var I: Integer:= 0 to High(UNITS) do TFile.WriteAllText(P('prj\' + UNITS[I] + '.pas'), Format(CODE, [UNITS[I], (I + 2).ToString]), TEncoding.UTF8);
  var Db: string:= TGuiStage.Project(P('prj'), Format(CODE, ['FixUnit', '']), '', 'Second,Third');
  TFile.Delete(P('prj\FixUnit.dfm'));
  Check('fixture.index', TFile.Exists(Db));
  var Pas: string:= P('prj\FixUnit.pas');
  FOriginal:= Load(Pas);
  var Other: string:= P('rules\YLower.rules');
  var Open: string:= P('rules\ZLower.rules');
  for var Book: string in [Other, Open] do TFile.WriteAllText(Book, LOWER_BOOK, if Planted('ascii') then TEncoding.ASCII else TEncoding.Unicode);
  if Planted('perunit') then SetEnvironmentVariable(VARIABLE, 'off');
  try
    FEd:= TGuiEditor.Create([Open, '--project-db', Db]);
  finally
    SetEnvironmentVariable(VARIABLE, nil);
  end;
  try
    if not Check('main.window', FEd.Main <> 0) then Exit;
    FEd.Idle;
    FTab:= TConvertTab.Open(FEd);
    var Refresh: HWND:= FTab.Extra('Refresh');
    if not Check('tab.controls', FTab.Found and (Refresh <> 0), FTab.Text) then Exit;
    FTab.CheckAll;
    var Why: string:= FTab.Add(Pas);
    Check('fixunit.added', Why = '', Why);
    Lower(Other, Open);

    { only the book with the letter stays in the folder }
    for var Book: string in [Other, Open] do TFile.Move(Book, Book + '.off');
    TFile.WriteAllText(P('rules\Raise.rules'), if Planted('ascii') then '#use NewName'#13#10 else RAISE_BOOK, TEncoding.UTF8);
    TGuiWin.Click(Refresh);
    FEd.Idle;
    FTab.CheckAll;
    Rise(Pas);
    TFile.WriteAllText(Pas, FOriginal, TEncoding.ASCII);
    Mixed(Pas);
  finally
    FreeAndNil(FEd);
  end;
end;

procedure TV311GuiConvertEncodingTest.V311ConvertEncodingCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311ConvertEncodingCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiConvertEncodingTest);

end.