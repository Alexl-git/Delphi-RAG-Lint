unit uFontCode;

interface

uses
  Vcl.StdCtrls;

procedure SetFonts(pLabel: TLabel; pSheet: Variant);

implementation

uses
  uFontNames;

procedure SetFonts(pLabel: TLabel; pSheet: Variant);
begin
  pLabel.Font.Name := 'Segoe Fluent Icons'; // NEW
  pLabel.Font.Name := FONT_TITLE; // NEW
  pLabel.Font.Name := FONT_TEXT;
  pLabel.Font.Name := 'Garamond'; // OFFICE
  pLabel.Font.Name := 'Century Gothic Bold'; // OFFICE
  pLabel.Font.Name := 'Arial Nova Cond'; // OPTIONAL
  pLabel.Font.Name := '@Yu Mincho'; // OPTIONAL
  pLabel.Font.Name := 'Comic Neue'; // UNLISTED
  pLabel.Font.Name := 'SegoeUI'; // UNLISTED
  pLabel.Font.Name := 'Bahnschrift SemiBold SemiConden';
  pLabel.Font.Name := 'MS Shell Dlg 2';
  pLabel.Font.Name := 'Default';
  pLabel.Font.Name := 'Courier New Bold';
  { the unit uFontChecked asks for this one }
  pLabel.Font.Name := 'Cascadia Code';
  pLabel.Font.Name := 'Aptos Display'; // OFFICE
  { Excel is running, so its fonts are there }
  pSheet.Range['A1', 'B2'].Font.Name := 'Arial Narrow';
  { the Japanese name of a font }
  pLabel.Font.Name := 'MS '#$30B4#$30B7#$30C3#$30AF;
end;

end.
