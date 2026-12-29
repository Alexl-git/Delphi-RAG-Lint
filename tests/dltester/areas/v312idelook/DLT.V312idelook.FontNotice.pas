unit DLT.V312idelook.FontNotice;

/// <summary>The line in the message view when a form names a font this PC lacks.</summary>
/// <remarks>The lookup is injected: it knows Tahoma and Arial only. Category v312idelook.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DragLint.Plugin.FontNotice.</summary>
  [TestFixture]
  [Category('v312idelook')]
  TDLTV312FontNoticeTest = class
  public
    /// <summary>Every place a form names a font is read, each missing font is told once, and a font that is there is not told.</summary>
    [Test]
    procedure NamesEachMissingFontOnce;
    /// <summary>A form whose fonts are all there gives no line, and neither does a text that only looks like a font name.</summary>
    [Test]
    [TestCase('Installed', '  Font.Name = ''Tahoma''')]
    [TestCase('Vertical', '  Font.Name = ''@Arial''')]
    [TestCase('Empty', '  Font.Name = ''''')]
    [TestCase('Caption', '  Caption = ''Font.Name = Nowhere Sans''')]
    [TestCase('Garbled', '  Font.Name = #203#206#204#229')]
    procedure SaysNothing(const pLine: string);
    /// <summary>A name with a quote and with letters written as numbers is read as the form file means it.</summary>
    [Test]
    procedure ReadsTheWrittenName;
    /// <summary>A form saved as binary is read too; bytes that are no form give an empty text.</summary>
    [Test]
    procedure ReadsABinaryForm;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  DragLint.Plugin.FontNotice;

const
  FORM_FILE = 'C:\Work\uMain.dfm';

function TwoFonts(const pName: string; out pSubstitute: string): Boolean;
begin
  pSubstitute:= '';
  Result:= SameText(pName, 'Tahoma') or SameText(pName, 'Arial');
end;

function FormWith(const pLines: string): string;
begin
  Result:= 'object Main: TMain'#13#10 + pLines + #13#10'end'#13#10;
end;

procedure TDLTV312FontNoticeTest.NamesEachMissingFontOnce;
begin
  var Notice: string:= MissingFontNotice(FORM_FILE, FormWith('  Font.Name = ''Nowhere Sans 312'''#13#10'  TitleFont.Name = ''Nowhere Serif 312'''#13#10
    + '  object L: TLabel'#13#10'    Font.Name = ''nowhere sans 312'''#13#10'    HeaderFontName = ''Arial'''#13#10'  end'), TwoFonts);
  Assert.StartsWith('drag-lint: uMain.dfm names fonts that are not on this PC: Nowhere Sans 312', Notice);
  Assert.Contains(Notice, 'Nowhere Serif 312');
  var Told: Integer:= Length(Notice.ToLower.Split(['nowhere '])) - 1;
  Assert.AreEqual(2, Told, Notice);
  Assert.IsFalse(Notice.Contains(#10), 'one line');
end;

procedure TDLTV312FontNoticeTest.SaysNothing(const pLine: string);
begin
  Assert.AreEqual('', MissingFontNotice(FORM_FILE, FormWith(pLine), TwoFonts));
end;

procedure TDLTV312FontNoticeTest.ReadsTheWrittenName;
begin
  Assert.Contains(MissingFontNotice(FORM_FILE, FormWith('  Font.Name = ''Joe''''s ''#65''bc 312'''), TwoFonts), 'Joe''s Abc 312');
end;

procedure TDLTV312FontNoticeTest.ReadsABinaryForm;
begin
  var Written: TStringStream:= TStringStream.Create(FormWith('  Font.Name = ''Nowhere Sans 312'''));
  var Binary: TBytesStream:= TBytesStream.Create;
  try
    ObjectTextToResource(Written, Binary);
    Assert.Contains(FormFileText(Copy(Binary.Bytes, 0, Binary.Size)), 'Font.Name = ''Nowhere Sans 312''');
  finally
    Binary.Free;
    Written.Free;
  end;
  Assert.AreEqual('', FormFileText(nil));
  Assert.AreEqual('', FormFileText([$FF, $0A, 0]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312FontNoticeTest);

end.
