unit DRagLint.Visual.MissingFonts;

{ drag-lint 2.12 -- lane FONTSIZE312: the fonts a form file names that are not on this PC. Form Check says so at the top of its answer, because every
  text was then measured with another font; the rule font-not-on-this-pc makes a finding of it. Which font is there is decided by
  LookAtFont alone. }

interface

uses
  DRagLint.Report.Fonts,
  DRagLint.Visual.Model;

type
  /// <summary>One place of a form file that names a font which is not on this PC.</summary>
  TMissingFont = record
    /// <summary>The font, without the @ of vertical text.</summary>
    Font: string;
    /// <summary>The font Windows draws instead; '' when it does not tell.</summary>
    DrawnWith: string;
    /// <summary>1-based line of the name in the form file.</summary>
    Line: Integer;
    /// <summary>The Height written beside the name, 0 = none.</summary>
    Height: Integer;
  end;

/// <summary>Finds the places.</summary>
/// <param name="pForm">A form; only what its own file writes counts, not what comes from an ancestor form.</param>
/// <param name="pLookup">Says which fonts are installed.</param>
/// <returns>The places in the order of the file. A Chinese or Japanese name saved in another code page is left out: it does not tell the font.</returns>
function MissingFontsOf(const pForm: TVisualForm; const pLookup: TFontLookup): TArray<TMissingFont>;

/// <summary>Is a font name a Chinese or Japanese one whose bytes were read as Latin letters?</summary>
/// <param name="pName">The name.</param>
/// <returns>True when at least every third character is one that such a reading leaves behind; nobody can tell the font from it.</returns>
function IsGarbledFontName(const pName: string): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DRagLint.Report.FontsInstalled;

const
  FONT_NAME_ENDS: array[0..1] of string = ('Font.Name', 'FontName');
  NAME_WORD = 'Name';
  { Latin letters with a sign, and the signs of the Windows code page: what is left of double-byte letters read one by one }
  ODD_FIRST = $80;
  ODD_LAST = $2122;
  ODD_SHARE = 3;

function IsGarbledFontName(const pName: string): Boolean;
begin
  var Odd:= 0;
  for var Letter in pName do
    if (Ord(Letter) >= ODD_FIRST) and (Ord(Letter) <= ODD_LAST) then
      Inc(Odd);
  Result:= (Odd > 0) and (Odd * ODD_SHARE >= pName.Length);
end;

function MissingFontsOf(const pForm: TVisualForm; const pLookup: TFontLookup): TArray<TMissingFont>;
begin
  Result:= nil;
  for var Obj in pForm.Objects do
    for var Prop in Obj.Props do
    begin
      if not SameText(Prop.Path, pForm.Path) or not (EndsText(FONT_NAME_ENDS[0], Prop.Name) or EndsText(FONT_NAME_ENDS[1], Prop.Name)) then
        Continue;
      var Name:= Prop.Text.TrimLeft(['@']);
      if (Name = '') or IsGarbledFontName(Name) then
        Continue;
      var Here:= LookAtFont(pLookup, Name);
      if Here.State <> fstMissing then
        Continue;
      var Place:= Default(TMissingFont);
      Place.Font:= Name;
      Place.DrawnWith:= Here.DrawnWith;
      Place.Line:= Prop.Line;
      Place.Height:= StrToIntDef(Obj.Text(Prop.Name.Substring(0, Prop.Name.Length - Length(NAME_WORD)) + 'Height'), 0);
      Result:= Result + [Place];
    end;
end;

end.