unit DLT.V312idelook.Scaling;

/// <summary>Plugin windows on a screen of 150 and 200 %: no text is cut and no gap grows faster than the text.</summary>
/// <remarks>Category v312idelook. Needs a window station.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The AI page of the options and the parameter grid of Change Signature.</summary>
  [TestFixture]
  [Category('v312idelook')]
  TDLTV312ScalingTest = class
  public
    /// <summary>The two texts of the AI page are as high as their lines after the page was scaled.</summary>
    [Test]
    [TestCase('100', '96')]
    [TestCase('150', '144')]
    [TestCase('200', '192')]
    procedure AiPageTexts(pPPI: Integer);
    /// <summary>The columns of the grid share its width, and a row has room for the text.</summary>
    [Test]
    [TestCase('100', '96')]
    [TestCase('200', '192')]
    procedure ParameterGrid(pPPI: Integer);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Forms,
  DragLint.Plugin.AiOptionsFrame,
  DragLint.Plugin.RefactorDialog,
  DragLint.Plugin.RefactorDialogModel;

const
  DESIGN_PPI = 96;

procedure TDLTV312ScalingTest.AiPageTexts(pPPI: Integer);
const
  LINE_ROOM = 4; { rounding of the line height }
  IDE_FONT_POINTS = 10;
var
  Texts: Integer;

  procedure Look(pParent: TWinControl);
  begin
    for var I: Integer:= 0 to pParent.ControlCount - 1 do
    begin
      if pParent.Controls[I] is TWinControl then Look(TWinControl(pParent.Controls[I]));
      if not (pParent.Controls[I] is TLabel) then Continue;
      var Text: TLabel:= TLabel(pParent.Controls[I]);
      if not Text.WordWrap or (Text.Caption = '') then Continue;
      Text.Canvas.Font:= Text.Font;
      var Room: TRect:= Rect(0, 0, Text.Width, 0);
      DrawText(Text.Canvas.Handle, Text.Caption, -1, Room, DT_CALCRECT or DT_WORDBREAK or DT_EXPANDTABS);
      Assert.IsTrue(Abs(Room.Height - Text.Height) <= LINE_ROOM, Format('%s: %d for a text of %d', [Text.Caption, Text.Height, Room.Height]));
      Inc(Texts);
    end;
  end;

begin
  Texts:= 0;
  var Form: TForm:= TForm.CreateNew(nil);
  try
    Application.Handle:= Form.Handle; { a frame without a parent asks for it, as in RAD Studio }
    Form.Font.Size:= IDE_FONT_POINTS;
    var Page: TDLAiOptionsFrame:= TDLAiOptionsFrame.Create(Form);
    Page.Parent:= Form;
    { the order of the Options window: the larger font comes from the window first, then the page is scaled }
    Form.Font.Height:= MulDiv(Form.Font.Height, pPPI, DESIGN_PPI);
    Page.ScaleForPPI(pPPI);
    Look(Page);
    Assert.AreEqual(2, Texts, 'the key text and the privacy text');
  finally
    Application.Handle:= 0;
    Form.Free;
  end;
end;

procedure TDLTV312ScalingTest.ParameterGrid(pPPI: Integer);
const
  TITLES: array[0..1] of string = ('Parameter', 'Value at every call site');
begin
  var Field: TRefactorField:= Default(TRefactorField);
  Field.Caption:= 'Parameters';
  Field.Kind:= rfkGrid;
  Field.Columns:= [TITLES[0], TITLES[1]];
  Field.Value:= 'pId: Integer';
  Field.RowButtons:= True;
  var Spec: TRefactorDialogSpec:= Default(TRefactorDialogSpec);
  Spec.Title:= 'Change Signature';
  Spec.Fields:= [Field];
  var Dialog: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec,
    procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone)
    begin
      { no run in this test }
    end, nil, pPPI);
  try
    Dialog.RowGrid.Canvas.Font:= Dialog.RowGrid.Font;
    for var C: Integer:= 0 to High(TITLES) do
      Assert.IsTrue(Dialog.RowGrid.ColWidths[C] > Dialog.RowGrid.Canvas.TextWidth(TITLES[C]), TITLES[C]);
    Assert.IsTrue(Dialog.RowGrid.RowHeights[0] > Dialog.RowGrid.Canvas.TextHeight(TITLES[0]), 'height of a row');
    var Before: Integer:= Dialog.RowGrid.ColWidths[0];
    Dialog.Width:= Dialog.Width + MulDiv(200, pPPI, DESIGN_PPI);
    Assert.IsTrue(Dialog.RowGrid.ColWidths[0] > Before, 'the columns follow the window');
  finally
    Dialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312ScalingTest);

end.
