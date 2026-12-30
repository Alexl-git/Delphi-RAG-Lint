unit DLT.V315preview.Dialog;

/// <summary>2.15: the dialog "Preview a Change of a Field" of the plugin: when it can start, the arguments it gives to
/// `repo preview-change`, and that every control has its place.</summary>
/// <remarks>The form is built and never shown. Category v315preview.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DragLint.Plugin.PreviewChange.</summary>
  [TestFixture]
  [Category('v315preview')]
  TDLV315PreviewDialogTest = class
  public
    /// <summary>The engine reads every word the box stands for.</summary>
    [Test] procedure D1_EngineKnowsTheWords;
    /// <summary>What is missing keeps the button off and is said; '' = nothing is missing. Columns: field, row of the box, value, start of
    /// the answer.</summary>
    [Test]
    [TestCase('nothing', '|-1||Enter the field', '|')]
    [TestCase('no table', 'TITLE|0|x|Enter the field', '|')]
    [TestCase('no kind', 'ORDERS.TITLE|-1|x|Choose', '|')]
    [TestCase('caption goes', 'ORDERS.TITLE|0||', '|')]
    [TestCase('width is no number', 'ORDERS.TITLE|1|wide|The width', '|')]
    [TestCase('no type', 'ORDERS.TITLE|3||Enter the new value', '|')]
    [TestCase('type', 'ORDERS.TITLE|3|VARCHAR(20)|', '|')]
    [TestCase('not null maybe', 'ORDERS.TITLE|4|maybe|NOT NULL', '|')]
    [TestCase('not null', 'ORDERS.TITLE|4|yes|', '|')]
    [TestCase('check goes', 'ORDERS.TITLE|5||', '|')]
    [TestCase('no name', 'ORDERS.TITLE|6||Enter the new value', '|')]
    procedure D2_Problem(const pField: string; pKind: Integer; const pValue, pStart: string);
    /// <summary>Values reach the engine as one word each, with quotes in them too; the connection only when one is given.</summary>
    [Test] procedure D3_Arguments;
    /// <summary>Another kind takes the value of the old one away; NOT NULL offers yes and no.</summary>
    [Test] procedure D4_KindChanges;
    /// <summary>At 96, 144 and 192 dpi every control is inside the form, none covers another one.</summary>
    [Test]
    [TestCase('96', '96')]
    [TestCase('144', '144')]
    [TestCase('192', '192')]
    procedure D5_Layout(pPpi: Integer);
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  DragLint.Plugin.PreviewChange,
  DRagLint.Report.ChangePreview.Repo;

const
  ROW_NOT_NULL = 4;
  ROW_CHECK = 5;
  CONTROLS_MIN = 11; { five labels, four boxes, two buttons }

function RequestOf(const pField: string; pKind: Integer; const pValue: string): TPreviewRequest;
begin
  Result:= Default(TPreviewRequest);
  Result.Field:= pField;
  Result.Kind:= pKind;
  Result.Value:= pValue;
end;

procedure TDLV315PreviewDialogTest.D1_EngineKnowsTheWords;
begin
  Assert.AreEqual<Integer>(7, Length(PreviewWords));
  for var Word: string in PreviewWords do
  begin
    var Value: string:= if Word = 'not-null' then 'yes' else '5';
    Assert.AreEqual('TITLE', ParseFieldChange('orders.title', Word + '=' + Value).Field, Word);
  end;
  Assert.WillRaise(procedure begin ParseFieldChange('orders.title', 'colour=5'); end, EPreviewRefused);
end;

procedure TDLV315PreviewDialogTest.D2_Problem(const pField: string; pKind: Integer; const pValue, pStart: string);
begin
  var Form: TPreviewChangeForm:= TPreviewChangeForm.CreateFor(RequestOf(pField, pKind, pValue), 0);
  try
    Assert.AreEqual(pValue, Form.Request.Value);
    Assert.AreEqual(pStart = '', Form.ShowButton.Enabled, Form.Status.Caption);
    if pStart = '' then Assert.StartsWith('Nothing is written', Form.Status.Caption) else Assert.StartsWith(pStart, Form.Status.Caption);
  finally
    Form.Free;
  end;
end;

procedure TDLV315PreviewDialogTest.D3_Arguments;
begin
  var Request: TPreviewRequest:= RequestOf('ORDERS.TITLE', ROW_CHECK, 'TITLE <> "x y"');
  Assert.AreEqual('--field "ORDERS.TITLE" --change "check=TITLE <> \"x y\"" --html --output "C:\a b\p.html"', Request.Args('C:\a b\p.html'));
  Request.Connection:= 'Database=c:\d.fdb';
  Assert.EndsWith(' --connection "Database=c:\d.fdb"', Request.Args('p.html'));
end;

procedure TDLV315PreviewDialogTest.D4_KindChanges;
begin
  var Form: TPreviewChangeForm:= TPreviewChangeForm.CreateFor(RequestOf('ORDERS.TITLE', 0, 'Heading'), 0);
  try
    Assert.AreEqual<Integer>(0, Form.ValueBox.Items.Count);
    Form.KindBox.ItemIndex:= ROW_NOT_NULL;
    Form.KindBox.OnChange(Form.KindBox);
    Assert.AreEqual('', Form.Request.Value);
    Assert.AreEqual<Integer>(2, Form.ValueBox.Items.Count);
    Assert.IsFalse(Form.ShowButton.Enabled);
    Form.ValueBox.ItemIndex:= 0;
    Form.ValueBox.OnChange(Form.ValueBox);
    Assert.IsTrue(Form.ShowButton.Enabled, Form.Status.Caption);
  finally
    Form.Free;
  end;
end;

procedure TDLV315PreviewDialogTest.D5_Layout(pPpi: Integer);
var
  Common: TRect;
begin
  var Form: TPreviewChangeForm:= TPreviewChangeForm.CreateFor(RequestOf('', -1, ''), pPpi);
  try
    Assert.IsTrue(Form.ControlCount >= CONTROLS_MIN, 'controls');
    for var I: Integer:= 0 to Form.ControlCount - 1 do
    begin
      var One: TRect:= Form.Controls[I].BoundsRect;
      Assert.IsTrue((One.Left >= 0) and (One.Top >= 0) and (One.Right <= Form.ClientWidth) and (One.Bottom <= Form.ClientHeight), Form.Controls[I].ClassName + ' is outside of the form');
      for var J: Integer:= I + 1 to Form.ControlCount - 1 do
        Assert.IsFalse(IntersectRect(Common, One, Form.Controls[J].BoundsRect), Format('%s at %d and %s overlap', [Form.Controls[I].ClassName, One.Top, Form.Controls[J].ClassName]));
    end;
  finally
    Form.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV315PreviewDialogTest);

end.
