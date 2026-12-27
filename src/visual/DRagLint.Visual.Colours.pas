unit DRagLint.Visual.Colours;

{ drag-lint 2.10, lane STYLE300: what the colour rules for forms and code share. A colour is fixed (clWhite, $00C08000, RGB(..)) or belongs to
  Windows (clWindow): a dark style, a skin or a high-contrast theme changes the second kind only. System colours count with the values of the
  standard light theme of Windows 10 and 11; DARK_WINDOW stands for the background a dark style shows. }

interface

uses
  Vcl.Graphics;

const
  /// <summary>WCAG 2.1, 1.4.3: least contrast for large text; below it a text of any size is hard to read.</summary>
  LEAST_CONTRAST = 3.0;
  /// <summary>WCAG 2.1, 1.4.3: least contrast for text of normal size.</summary>
  NORMAL_CONTRAST = 4.5;
  /// <summary>The background of a window in a dark style, #202020.</summary>
  DARK_WINDOW = $202020;

type
  /// <summary>System colours that are made for each other: the background and the text on it.</summary>
  /// <remarks>cpNone: a fixed colour, or a system colour without a partner (clBtnShadow, clGrayText).</remarks>
  TColourPair = (cpNone, cpWindow, cpButton, cpHighlight, cpInfo, cpMenu);

/// <summary>A colour that stays the same when a style, a skin or the user changes the colours of Windows.</summary>
/// <param name="pText">As a form file or code writes it: clRed, $00C08000, 12632256.</param>
/// <param name="pColour">The colour as $BBGGRR; without meaning when the result is False.</param>
/// <returns>False for a system colour, clNone, clDefault and a name nobody knows.</returns>
function FixedColour(const pText: string; out pColour: TColor): Boolean; overload;
/// <summary>A colour that stays the same when a style, a skin or the user changes the colours of Windows.</summary>
/// <param name="pText">As a form file or code writes it.</param>
/// <returns>False for a system colour, clNone, clDefault and a name nobody knows.</returns>
function FixedColour(const pText: string): Boolean; overload;
/// <summary>A system colour, also as the negative number an old form stores.</summary>
/// <param name="pText">As written.</param>
/// <returns>True for clWindow, clBtnFace, -16777211 ...</returns>
function SystemColour(const pText: string): Boolean;
/// <summary>The value of a colour in the standard light theme.</summary>
/// <param name="pText">As written.</param>
/// <param name="pColour">The colour as $BBGGRR; without meaning when the result is False.</param>
/// <returns>False for clNone, clDefault and a name nobody knows.</returns>
function ColourOf(const pText: string; out pColour: TColor): Boolean;
/// <summary>Is a fixed text colour readable on a white and on a dark window?</summary>
/// <param name="pColour">The colour of the text.</param>
/// <returns>True for clRed; False for clBlack, clNavy, clYellow.</returns>
function ReadsOnBoth(pColour: TColor): Boolean;
/// <summary>Is a text that follows the style readable on a fixed background, in a light and in a dark style?</summary>
/// <param name="pBack">The fixed background.</param>
/// <returns>True only for a middle tone, on which black and white can both be read.</returns>
function CarriesBoth(pBack: TColor): Boolean;
/// <summary>Black, white or a grey between them.</summary>
/// <param name="pColour">The colour.</param>
/// <returns>False for a colour that can carry a meaning.</returns>
function IsGrey(pColour: TColor): Boolean;
/// <summary>The pair a background colour belongs to.</summary>
/// <param name="pText">As written.</param>
/// <returns>cpNone for a fixed colour and a system colour without a partner.</returns>
function BackPairOf(const pText: string): TColourPair;
/// <summary>The pair a text colour belongs to.</summary>
/// <param name="pText">As written.</param>
/// <returns>cpNone for a fixed colour and a system colour without a partner.</returns>
function TextPairOf(const pText: string): TColourPair;
/// <summary>The text colour of a pair.</summary>
/// <param name="pPair">The pair.</param>
/// <returns>clHighlightText for cpHighlight; '' for cpNone.</returns>
function TextOfPair(pPair: TColourPair): string;
/// <summary>The system colour that looks like a fixed grey, black or white in the light theme and follows a style.</summary>
/// <param name="pColour">The fixed colour.</param>
/// <param name="pIsText">True for a text or a line, False for a background.</param>
/// <param name="pIsWindow">For a background: a field to type in or a list, not the area of a form.</param>
/// <returns>clWindow for a white field, clBtnFace for a light grey form; '' when none fits, for a real colour for example.</returns>
function SystemColourFor(pColour: TColor; pIsText, pIsWindow: Boolean): string;

implementation

uses
  System.Math,
  System.SysUtils,
  DRagLint.Hover.Contrast;

const
  ONLY_RGB = $FFFFFF;
  BYTE_BITS = 8;
  LOW_BYTE = $FF;
  { how far the three parts of a grey may lie apart }
  GREY_SPREAD = 6;
  WHITE_FROM = $FA;
  LIGHT_FROM = $D4;
  { the button faces of Windows 95 and XP }
  SILVER = $C0;
  OLD_FACE = $C8D0D4;
  TEXT_UP_TO = $20;
  DIMMED_FROM = $60;
  DIMMED_UP_TO = $A0;

type
  TSystemColour = record
    Name: string;
    Value: TColor;
    Back, Text: TColourPair;
  end;

const
  { Windows 10 and 11 with the standard light theme, $BBGGRR }
  SYSTEM_COLOURS: array[0..25] of TSystemColour = (
    (Name: 'clWindow'; Value: $FFFFFF; Back: cpWindow; Text: cpNone),
    (Name: 'clWindowText'; Value: 0; Back: cpNone; Text: cpWindow),
    (Name: 'clBtnFace'; Value: $F0F0F0; Back: cpButton; Text: cpNone),
    (Name: 'clBtnText'; Value: 0; Back: cpNone; Text: cpButton),
    (Name: 'clHighlight'; Value: $D77800; Back: cpHighlight; Text: cpNone),
    (Name: 'clHighlightText'; Value: $FFFFFF; Back: cpNone; Text: cpHighlight),
    (Name: 'clInfoBk'; Value: $E1FFFF; Back: cpInfo; Text: cpNone),
    (Name: 'clInfoText'; Value: 0; Back: cpNone; Text: cpInfo),
    (Name: 'clMenu'; Value: $F0F0F0; Back: cpMenu; Text: cpNone),
    (Name: 'clMenuText'; Value: 0; Back: cpNone; Text: cpMenu),
    (Name: 'clGrayText'; Value: $6D6D6D; Back: cpNone; Text: cpNone),
    (Name: 'clBtnShadow'; Value: $A0A0A0; Back: cpNone; Text: cpNone),
    (Name: 'clBtnHighlight'; Value: $FFFFFF; Back: cpNone; Text: cpNone),
    (Name: 'clAppWorkSpace'; Value: $ABABAB; Back: cpNone; Text: cpNone),
    (Name: 'cl3DLight'; Value: $E3E3E3; Back: cpNone; Text: cpNone),
    (Name: 'cl3DDkShadow'; Value: $696969; Back: cpNone; Text: cpNone),
    (Name: 'clCaptionText'; Value: 0; Back: cpNone; Text: cpNone),
    (Name: 'clActiveCaption'; Value: $D1B499; Back: cpNone; Text: cpNone),
    (Name: 'clInactiveCaption'; Value: $DBCDBF; Back: cpNone; Text: cpNone),
    (Name: 'clInactiveCaptionText'; Value: 0; Back: cpNone; Text: cpNone),
    (Name: 'clScrollBar'; Value: $C8C8C8; Back: cpNone; Text: cpNone),
    (Name: 'clHotLight'; Value: $CC6600; Back: cpNone; Text: cpNone),
    (Name: 'clMenuHighlight'; Value: $D77800; Back: cpNone; Text: cpNone),
    (Name: 'clMenuBar'; Value: $F0F0F0; Back: cpNone; Text: cpNone),
    (Name: 'clWindowFrame'; Value: $646464; Back: cpNone; Text: cpNone),
    (Name: 'clBackground'; Value: 0; Back: cpNone; Text: cpNone));

function FixedColour(const pText: string; out pColour: TColor): Boolean;
begin
  var Value: Integer;
  { clNone and clDefault are large positive numbers and no colour }
  Result:= (IdentToColor(pText, Value) or TryStrToInt(pText, Value)) and (Value >= 0) and (Value < clNone);
  pColour:= Value and ONLY_RGB;
end;

function FixedColour(const pText: string): Boolean;
begin
  var Colour: TColor;
  Result:= FixedColour(pText, Colour);
end;

{ The row of a system colour; False for everything else. }
function FindSystem(const pText: string; out pRow: TSystemColour): Boolean;
begin
  var Value, Known: Integer;
  var IsNumber:= TryStrToInt(pText, Value) and (Value < 0);
  for var Row in SYSTEM_COLOURS do
    if SameText(Row.Name, pText) or (IsNumber and IdentToColor(Row.Name, Known) and (Known = Value)) then
    begin
      pRow:= Row;
      Exit(True);
    end;
  Result:= False;
end;

function SystemColour(const pText: string): Boolean;
begin
  var Value: Integer;
  Result:= (IdentToColor(pText, Value) or TryStrToInt(pText, Value)) and (Value < 0);
end;

function ColourOf(const pText: string; out pColour: TColor): Boolean;
begin
  var Row: TSystemColour;
  if FindSystem(pText, Row) then
  begin
    pColour:= Row.Value;
    Exit(True);
  end;
  Result:= FixedColour(pText, pColour);
end;

function ReadsOnBoth(pColour: TColor): Boolean;
begin
  Result:= (ContrastRatio(pColour, clWhite) >= LEAST_CONTRAST) and (ContrastRatio(pColour, DARK_WINDOW) >= LEAST_CONTRAST);
end;

function CarriesBoth(pBack: TColor): Boolean;
begin
  Result:= (ContrastRatio(clWhite, pBack) >= LEAST_CONTRAST) and (ContrastRatio(clBlack, pBack) >= LEAST_CONTRAST);
end;

function BackPairOf(const pText: string): TColourPair;
begin
  var Row: TSystemColour;
  Result:= if FindSystem(pText, Row) then Row.Back else cpNone;
end;

function TextPairOf(const pText: string): TColourPair;
begin
  var Row: TSystemColour;
  Result:= if FindSystem(pText, Row) then Row.Text else cpNone;
end;

function TextOfPair(pPair: TColourPair): string;
begin
  Result:= '';
  if pPair <> cpNone then
    for var Row in SYSTEM_COLOURS do
      if Row.Text = pPair then
        Exit(Row.Name);
end;

procedure SplitColour(pColour: TColor; out pRed, pGreen, pBlue: Integer);
begin
  pRed:= pColour and LOW_BYTE;
  pGreen:= (pColour shr BYTE_BITS) and LOW_BYTE;
  pBlue:= (pColour shr (2 * BYTE_BITS)) and LOW_BYTE;
end;

function IsGrey(pColour: TColor): Boolean;
begin
  var Red, Green, Blue: Integer;
  SplitColour(pColour, Red, Green, Blue);
  Result:= (Abs(Red - Green) <= GREY_SPREAD) and (Abs(Green - Blue) <= GREY_SPREAD) and (Abs(Red - Blue) <= GREY_SPREAD);
end;

function SystemColourFor(pColour: TColor; pIsText, pIsWindow: Boolean): string;
begin
  if not pIsText and (pColour = OLD_FACE) then
    Exit('clBtnFace');
  if not IsGrey(pColour) then
    Exit('');
  var Tone: Integer:= pColour and LOW_BYTE;
  if pIsText then
    Result:= if Tone <= TEXT_UP_TO then 'clWindowText' else if InRange(Tone, DIMMED_FROM, DIMMED_UP_TO) then 'clGrayText' else ''
  else if Tone >= WHITE_FROM then
    Result:= 'clWindow'
  else if not pIsWindow and ((Tone >= LIGHT_FROM) or (Tone = SILVER)) then
    Result:= 'clBtnFace'
  else
    Result:= '';
end;

end.