unit DLT.V314small.WithFonts;

/// <summary>2.14 SMALL314. Which component a font belongs to when code sets it inside a `with`: a font has no font of its own,
/// so `with FActiveFont do FFont.Size:= 7` is about FFont of the object itself, and `with Label1 do with Font do Size:= 7` about
/// Label1.</summary>
/// <remarks>RED on the base: the rows that name FActiveFont, Label1.Font, or Self for a nested `with`. Category v314small.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The owner of a font inside `with`.</summary>
  [TestFixture]
  [Category('v314small')]
  TDLTV314smallWithFontsTest = class
  public
    /// <summary>The component and property of the one size a statement sets.</summary>
    /// <param name="pCode">The statement.</param>
    /// <param name="pExpected">Component and property with a blank between them.</param>
    [Test]
    [TestCase('FontInFont', 'with FActiveFont do FFont.Size := 7;|Self FFont', '|')]
    [TestCase('FontOfFormInFont', 'with Label1.Font do Font.Size := 7;|Self Font', '|')]
    [TestCase('NestedComponent', 'with Label1 do with FActiveFont do FFont.Size := 7;|Label1 FFont', '|')]
    [TestCase('NestedFont', 'with Label1 do with Font do Size := 7;|Label1 Font', '|')]
    [TestCase('Height', 'with FActiveFont do FFont.Height := -7;|Self FFont', '|')]
    [TestCase('KeepComponent', 'with Label1 do Font.Size := 7;|Label1 Font', '|')]
    [TestCase('KeepFont', 'with Label1.Font do Size := 7;|Label1 Font', '|')]
    [TestCase('KeepOwnFont', 'with FActiveFont do Size := 7;|Self FActiveFont', '|')]
    [TestCase('KeepWritten', 'with FActiveFont do Label2.Font.Size := 7;|Label2 Font', '|')]
    [TestCase('KeepPlain', 'FFont.Size := 7;|Self FFont', '|')]
    procedure SizeOwner(const pCode, pExpected: string);
    /// <summary>The same for the name of a font, set or copied.</summary>
    /// <param name="pCode">The statement.</param>
    /// <param name="pExpected">Component and property with a blank between them.</param>
    [Test]
    [TestCase('FontInFont', 'with FActiveFont do FFont.Name := ''Arial'';|Self FFont', '|')]
    [TestCase('NestedFont', 'with Label1 do with Font do Name := ''Arial'';|Label1 Font', '|')]
    [TestCase('CopyInFont', 'with FActiveFont do FFont.Assign(Other);|Self FFont', '|')]
    [TestCase('KeepComponent', 'with Label1 do Font.Name := ''Arial'';|Label1 Font', '|')]
    [TestCase('KeepFont', 'with Label1.Font do Name := ''Arial'';|Label1 Font', '|')]
    procedure NameOwner(const pCode, pExpected: string);
    /// <summary>`Name` inside a `with` that is no font sets no font.</summary>
    [Test]
    procedure KeepNoFont;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  DRagLint.Report.FontCode;

const
  UNIT_TEXT = 'unit uOne;' + sLineBreak + 'interface' + sLineBreak + 'implementation' + sLineBreak + 'procedure TForm1.Go;' + sLineBreak + 'begin' +
    sLineBreak + '  %s' + sLineBreak + 'end;' + sLineBreak + 'end.' + sLineBreak;

{ Every place of the one statement as `component property`, joined with commas. }
function Owners(const pCode: string; pOfSize: Boolean): string;
begin
  Result:= '';
  var Units: TObjectList<TFontCodeUnit>:= TObjectList<TFontCodeUnit>.Create;
  var Constants: TFontConstants:= TFontConstants.Create(Units);
  try
    var CodeUnit: TFontCodeUnit:= TFontCodeUnit.Create('uOne.pas', Format(UNIT_TEXT, [pCode]));
    Units.Add(CodeUnit);
    var All: TArray<string>:= nil;
    if pOfSize then
      for var Size: TFontSizePlace in CodeUnit.SizePlaces(Constants) do All:= All + [Size.Component + ' ' + Size.Prop]
    else
      for var Name: TFontCodePlace in CodeUnit.FontPlaces(Constants) do All:= All + [Name.Component + ' ' + Name.Prop];
    Result:= string.Join(', ', All);
  finally
    Constants.Free;
    Units.Free;
  end;
end;

procedure TDLTV314smallWithFontsTest.SizeOwner(const pCode, pExpected: string);
begin
  Assert.AreEqual(pExpected, Owners(pCode, True));
end;

procedure TDLTV314smallWithFontsTest.NameOwner(const pCode, pExpected: string);
begin
  Assert.AreEqual(pExpected, Owners(pCode, False));
end;

procedure TDLTV314smallWithFontsTest.KeepNoFont;
begin
  Assert.AreEqual('', Owners('with Label1 do Name := ''Arial'';', False));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV314smallWithFontsTest);

end.
