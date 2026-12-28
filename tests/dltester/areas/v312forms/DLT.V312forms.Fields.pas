unit DLT.V312forms.Fields;

/// <summary>Rich edits, memos that show a part of a text, and the rows of a string grid, compared with the real controls.</summary>
/// <remarks>Live controls on a window station of their own. Category v312forms.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Compares DRagLint.Visual.FieldText with live controls.</summary>
  [TestFixture]
  [Category('v312forms')]
  TDLTV312FieldsTest = class
  strict private
    FWork: string;
  public
    /// <summary>Makes the work folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>TMemo and TRichEdit in three fonts, wrapped and not, in five heights: when the model says that lines are hidden, the last line of the real control
    /// starts below its lower edge; when it is silent, that is at most one line more.</summary>
    [Test] procedure HiddenLinesAsTheVcl;
    /// <summary>The same text is no finding when the user can write in the memo, when it has a scroll bar, and when it fits.</summary>
    /// <param name="pLine">The line of the form file that differs.</param>
    /// <param name="pHidden">Is a finding expected?</param>
    [Test]
    [TestCase('ReadOnly', 'ReadOnly = True,True')]
    [TestCase('CanWrite', 'ReadOnly = False,False')]
    [TestCase('ScrollBar', 'ScrollBars = ssVertical,False')]
    [TestCase('High', 'Height = 400,False')]
    procedure OnlyWhatIsLost(const pLine: string; pHidden: Boolean);
    /// <summary>A line of a rich edit starts one pixel under its edge: a height that is enough for a memo is not enough for it.</summary>
    [Test] procedure RichEditStartsLower;
    /// <summary>The cells of a TStringGrid: rows that are high enough are none, rows of 10 pixels are.</summary>
    /// <param name="pLines">The lines of the grid.</param>
    /// <param name="pCut">Is a finding expected?</param>
    [Test]
    [TestCase('Low', 'DefaultRowHeight = 10,True')]
    [TestCase('Enough', 'DefaultRowHeight = 16,False')]
    [TestCase('Default', 'TabOrder = 0,False')]
    [TestCase('DefaultLargeFont', 'Font.Height = -32,True')]
    [TestCase('DrawsItself', 'DefaultRowHeight = 10;OnDrawCell = GridDrawCell,False')]
    [TestCase('NotDrawn', 'DefaultRowHeight = 10;DefaultDrawing = False,False')]
    procedure Cells(const pLines: string; pCut: Boolean);
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  System.Types,
  Winapi.Messages,
  Winapi.Windows,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  DLT.OwnStation,
  DLT.V300FormV1.Classes,
  DLT.WorkDir,
  DRagLint.Visual.FieldText,
  DRagLint.Visual.Model,
  DRagLint.Visual.Text;

const
  AREA = 'v312fields';
  TESTS = 'DLT.V312forms.Fields.TDLTV312FieldsTest.';
  EOL = #13#10;
  PIXELS = 96;
  LONG_TEXT: array[0..5] of string = ('The order can be sent as soon as every position has a price and a date.', '', 'Press F5 to read the prices again.', 'One', 'A line that is much longer than the memo is wide, so it takes several rows',
    'The last line');

procedure TDLTV312FieldsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
end;

procedure TDLTV312FieldsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function FormWith(const pClass, pFont: string; pHeight: Integer; const pLines: TArray<string>): string;
begin
  Result:= 'object Host: TForm' + EOL + Format('  ClientHeight = 500'#13#10'  ClientWidth = 500'#13#10'  Font.Height = %d'#13#10'  Font.Name = ''%s'''#13#10'  PixelsPerInch = 96', [pHeight, pFont]) + EOL +
    Format('  object Field: %s', [pClass]) + EOL + '    ' + string.Join(EOL + '    ', pLines) + EOL + '  end' + EOL + 'end' + EOL;
end;

function TextLines: string;
begin
  Result:= 'Lines.Strings = (';
  for var Line in LONG_TEXT do
    Result:= Result + EOL + '      ''' + Line + '''';
  Result:= Result + ')';
end;

{ How many pixels the last line of the real control starts below its lower edge. }
function BelowTheEdge(const pText: string): Integer;
begin
  var Source:= TStringStream.Create(pText, TEncoding.ASCII);
  var Binary:= TMemoryStream.Create;
  var Host:= TForm.CreateNew(nil);
  try
    ObjectTextToBinary(Source, Binary);
    Binary.Position:= 0;
    Binary.ReadComponent(Host);
    var Memo:= Host.FindComponent('Field') as TCustomMemo;
    Memo.HandleNeeded;
    var First:= Memo.Perform(EM_LINEINDEX, Memo.Perform(EM_GETLINECOUNT, 0, 0) - 1, 0);
    var Place: TPoint;
    { a rich edit that got its text stands at the end of it }
    if Memo is TCustomRichEdit then
    begin
      Memo.Perform(WM_VSCROLL, SB_TOP, 0);
      SendMessage(Memo.Handle, EM_POSFROMCHAR, WPARAM(@Place), First);
    end
    else
    begin
      { an edit control gives no place for a line under its edge: the lines are counted }
      Host.Canvas.Font.Assign(Host.Font);
      Place.Y:= (Memo.Perform(EM_GETLINECOUNT, 0, 0) - 1) * Host.Canvas.TextHeight('A');
    end;
    Result:= Place.Y - Memo.ClientHeight;
  finally
    Host.Free;
    Binary.Free;
    Source.Free;
  end;
end;

function LossOf(const pWork, pText: string; pCells: Boolean = False): TVisualTextLoss;
begin
  var Path:= TPath.Combine(pWork, 'uField.dfm');
  TFile.WriteAllText(Path, pText, TEncoding.ASCII);
  var Meter:= TVisualTextMeter.Create;
  var Form:= TVisualForm.Read(Path, TDLVisualTable.Create);
  try
    Result:= if pCells then TVisualFieldText.OfCells(Meter, Form.Find('Field'), PIXELS, 1) else TVisualFieldText.OfHiddenLines(Meter, Form.Find('Field'), PIXELS);
    Assert.AreEqual('', Result.NotJudged);
  finally
    Form.Free;
    Meter.Free;
  end;
end;

procedure TDLTV312FieldsTest.HiddenLinesAsTheVcl;
const
  FONTS: array[0..2] of string = ('Tahoma', 'Segoe UI', 'MS Sans Serif');
  HEIGHTS: array[0..2] of Integer = (-11, -12, -16);
  BOXES: array[0..4] of Integer = (40, 70, 110, 150, 260);
begin
  if TDLOwnStation.Delegated(TESTS + 'HiddenLinesAsTheVcl') then
    Exit;
  var Wrong:= '';
  var Hidden:= 0;
  var Seen:= 0;
  for var Kind in ['TMemo', 'TRichEdit'] do
    for var I:= 0 to High(FONTS) do
      for var Box in BOXES do
        for var Wraps in [True, False] do
        begin
          var Lines: TArray<string>:= ['Left = 0', 'Top = 0', 'Width = 200', Format('Height = %d', [Box]), TextLines, 'ReadOnly = True'];
          if not Wraps then
            Lines:= Lines + ['WordWrap = False'];
          var Text:= FormWith(Kind, FONTS[I], HEIGHTS[I], Lines);
          var Below:= BelowTheEdge(Text);
          var Said: Boolean:= LossOf(FWork, Text).Text <> '';
          Inc(Hidden, Ord(Said));
          Inc(Seen, Ord(not Said));
          if Said and (Below < 0) or not Said and (Below > Abs(HEIGHTS[I]) + 6) then
            Wrong:= Wrong + Format('%s %s %d high, wraps %s: said %s, the last line starts %d px below the edge'#10, [Kind, FONTS[I], Box, BoolToStr(Wraps, True), BoolToStr(Said, True), Below]);
        end;
  Assert.AreEqual('', Wrong);
  Assert.IsTrue((Hidden > 15) and (Seen > 10), Format('%d hidden, %d not', [Hidden, Seen]));
end;

procedure TDLTV312FieldsTest.OnlyWhatIsLost(const pLine: string; pHidden: Boolean);
begin
  var Lines: TArray<string>:= ['Left = 0', 'Top = 0', 'Width = 200', TextLines];
  if not pLine.StartsWith('Height') then
    Lines:= Lines + ['Height = 60'];
  if not pLine.StartsWith('ReadOnly') then
    Lines:= Lines + ['ReadOnly = True'];
  var Loss:= LossOf(FWork, FormWith('TMemo', 'Tahoma', -11, Lines + [pLine]));
  Assert.AreEqual(pHidden, Loss.Text <> '', Loss.Text);
end;

procedure TDLTV312FieldsTest.RichEditStartsLower;
begin
  var Path:= TPath.Combine(FWork, 'uRich.dfm');
  var Meter:= TVisualTextMeter.Create;
  try
    for var Kind in ['TMemo', 'TRichEdit'] do
    begin
      { Tahoma 8 is 13 high, its lowest letters end in row 13; the border takes 4 }
      TFile.WriteAllText(Path, FormWith(Kind, 'Tahoma', -11, ['Left = 0', 'Top = 0', 'Width = 200', 'Height = 17']), TEncoding.ASCII);
      var Form:= TVisualForm.Read(Path, TDLVisualTable.Create);
      try
        Assert.AreEqual(Kind = 'TRichEdit', TVisualFieldText.OfLine(Meter, Form.Find('Field'), PIXELS, 1).Text <> '', Kind);
      finally
        Form.Free;
      end;
    end;
  finally
    Meter.Free;
  end;
end;

procedure TDLTV312FieldsTest.Cells(const pLines: string; pCut: Boolean);
begin
  var Loss:= LossOf(FWork, FormWith('TStringGrid', 'Tahoma', -11, ['Left = 0', 'Top = 0', 'Width = 200', 'Height = 100'] + pLines.Split([';'])), True);
  Assert.AreEqual(pCut, Loss.Text <> '', Loss.Text);
end;

initialization
  RegisterClasses([TMemo, TRichEdit]);
  TDUnitX.RegisterTestFixture(TDLTV312FieldsTest);

end.