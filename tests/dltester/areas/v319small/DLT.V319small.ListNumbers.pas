unit DLT.V319small.ListNumbers;

/// <summary>EditDfmValues changes one number of a list, DesignSize of a tab page, in the text form and in the binary form.</summary>
/// <remarks>Category v319small.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DRagLint.Refactor.DfmValueEdit;

type
  /// <summary>A page with DesignSize = (292 120) and a second one.</summary>
  [TestFixture]
  [Category('v319small')]
  TDLTV319ListNumbersTest = class
  strict private
    function Edited(const pBytes: TBytes; const pEdits: TArray<TDfmValueEdit>): TBytes;
    function Refusal(const pBytes: TBytes; const pEdit: TDfmValueEdit): string;
  public
    /// <summary>Both numbers of one list and one of the next; the height passes 127, so it needs more bytes in the binary form. Every other byte of
    /// the text stays, and the binary form reads as the changed text.</summary>
    [Test] procedure BothNumbers;
    /// <summary>Refused: another old number, a place behind the end of the list, a property that is no list.</summary>
    /// <param name="pIsBinary">The form of the file.</param>
    [Test]
    [TestCase('text', 'False')]
    [TestCase('binary', 'True')]
    procedure WhatDoesNotFit(pIsBinary: Boolean);
  end;

implementation

uses
  System.Classes;

const
  EOL = #13#10;
  LINE_FIRST = 7;
  LINE_SECOND = 13;
  LINE_WIDTH = 4;
  { %s = the numbers }
  FORM = 'object F: TF' + EOL + '  Left = 0' + EOL + '  object Pages: TPageControl' + EOL + '    Width = 300' + EOL + '    object One: TTabSheet' + EOL +
    '      Caption = ''DesignSize = (''' + EOL + '      DesignSize = (' + EOL + '        %s' + EOL + '        %s)' + EOL + '    end' + EOL +
    '    object Two: TTabSheet' + EOL + '      Caption = ''Two''' + EOL + '      DesignSize = (' + EOL + '        %s' + EOL + '        120)' + EOL + '    end' + EOL +
    '  end' + EOL + 'end' + EOL;

function TextOf(const pWidth, pHeight, pOther: string): TBytes;
begin
  Result:= TEncoding.ASCII.GetBytes(Format(FORM, [pWidth, pHeight, pOther]));
end;

function Converted(const pBytes: TBytes; pToBinary: Boolean): TBytes;
begin
  var Source:= TBytesStream.Create(pBytes);
  var Target:= TBytesStream.Create;
  try
    if pToBinary then
      ObjectTextToBinary(Source, Target)
    else
      ObjectBinaryToText(Source, Target);
    Result:= Copy(Target.Bytes, 0, Target.Size);
  finally
    Target.Free;
    Source.Free;
  end;
end;

function Number(pLine, pItem: Integer; const pOld, pNew: string; const pProp: string = 'DesignSize'): TDfmValueEdit;
begin
  Result:= Default(TDfmValueEdit);
  Result.Line:= pLine;
  Result.Prop:= pProp;
  Result.Item:= pItem;
  Result.IsNumber:= True;
  Result.OldValue:= pOld;
  Result.NewValue:= pNew;
end;

function TDLTV319ListNumbersTest.Edited(const pBytes: TBytes; const pEdits: TArray<TDfmValueEdit>): TBytes;
begin
  Result:= EditDfmValues(pBytes, pEdits);
end;

function TDLTV319ListNumbersTest.Refusal(const pBytes: TBytes; const pEdit: TDfmValueEdit): string;
begin
  Result:= '';
  try
    Edited(pBytes, [pEdit]);
  except
    on E: EDfmValueEdit do
      Result:= E.Message;
  end;
end;

procedure TDLTV319ListNumbersTest.BothNumbers;
begin
  var Edits: TArray<TDfmValueEdit>:= [Number(LINE_FIRST, 2, '120', '163'), Number(LINE_FIRST, 1, '292', '305'), Number(LINE_SECOND, 1, '292', '90')];
  var Wanted: string:= TEncoding.ASCII.GetString(TextOf('305', '163', '90'));
  Assert.AreEqual(Wanted, TEncoding.ASCII.GetString(Edited(TextOf('292', '120', '292'), Edits)), 'text');
  var Binary:= Edited(Converted(TextOf('292', '120', '292'), True), Edits);
  Assert.AreEqual(Wanted, TEncoding.ASCII.GetString(Converted(Binary, False)), 'binary');
  Assert.AreEqual(Converted(TextOf('305', '163', '90'), True), Binary, 'the bytes Delphi writes');
end;

procedure TDLTV319ListNumbersTest.WhatDoesNotFit(pIsBinary: Boolean);
begin
  var Form:= TextOf('292', '120', '292');
  if pIsBinary then
    Form:= Converted(Form, True);
  Assert.AreEqual('', Refusal(Form, Number(LINE_FIRST, 2, '120', '163')), 'control');
  Assert.Contains(Refusal(Form, Number(LINE_FIRST, 2, '121', '163')), 'the value is not ''121''');
  Assert.AreNotEqual('', Refusal(Form, Number(LINE_FIRST, 3, '120', '163')), 'there is no third number');
  Assert.Contains(Refusal(Form, Number(LINE_WIDTH, 1, '300', '301', 'Width')), 'the value is no list');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV319ListNumbersTest);

end.
