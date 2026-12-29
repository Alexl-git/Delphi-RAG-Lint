unit DragLint.Plugin.FontNotice;

{ drag-lint 2.12, lane IDELOOK312: the line in the message view when a form is opened that names a font this PC lacks. No ToolsAPI: the test
  project uses it; DragLint.Plugin.ProjectNotifier calls it from a worker thread. LookAtFont decides which font is there, as for Form Check. }

interface

uses
  System.SysUtils,
  DRagLint.Report.FontsInstalled;

/// <summary>The text of a form file.</summary>
/// <param name="pBytes">The bytes of the file, saved as text or as binary.</param>
/// <returns>The form as text; '' when it cannot be read.</returns>
function FormFileText(const pBytes: TBytes): string;

/// <summary>Says which fonts of a form are not on this PC.</summary>
/// <param name="pFormFile">The form file; its name without the folder goes into the line.</param>
/// <param name="pFormText">Its text. What an ancestor form writes is not in it and does not count.</param>
/// <param name="pLookup">Says which fonts are installed.</param>
/// <returns>One line that names each such font once and what Windows draws instead; '' when every font is there.</returns>
/// <remarks>Any thread. A Chinese or Japanese name saved in another code page is left out, as in Form Check.</remarks>
function MissingFontNotice(const pFormFile, pFormText: string; const pLookup: TFontLookup): string;

implementation

uses
  DRagLint.Core.Encoding,
  System.Classes,
  System.StrUtils,
  DragLint.Plugin.GhostDfm;

const
  BINARY_SIGNATURE = 'TPF0';
  BINARY_HEAD = $FF; { the first byte of a form saved as a resource }
  FONT_NAME = 'Font.Name';   { also TitleFont.Name }
  FONT_NAME_PROPERTY = 'FontName';
  QUOTE = '''';

function FormFileText(const pBytes: TBytes): string;
begin
  if pBytes = nil then Exit('');
  var Head: string:= TSourcePage.ByteText(pBytes, 0, if Length(pBytes) < Length(BINARY_SIGNATURE) then Length(pBytes) else Length(BINARY_SIGNATURE));
  Result:= if (pBytes[0] = BINARY_HEAD) or (Head = BINARY_SIGNATURE) then BinaryDfmToText(pBytes) else TSourcePage.ByteText(pBytes);
end;

{ The value of a string property as the form file writes it: 'Arial', 'It''s', #1055#1088. }
function ValueOf(const pWritten: string): string;
begin
  Result:= '';
  var Place:= 1;
  while Place <= pWritten.Length do
  begin
    var Start:= Place;
    if pWritten[Place] = '#' then
    begin
      Inc(Place);
      while (Place <= pWritten.Length) and CharInSet(pWritten[Place], ['0'..'9']) do Inc(Place);
      Result:= Result + Char(StrToIntDef(Copy(pWritten, Start + 1, Place - Start - 1), Ord('?')));  // dl:ok concat-in-loop@d096 -- REVIEWED 2026-12-29 IDELOOK312: the few letters of one font name
    end
    else if pWritten[Place] = QUOTE then
    begin
      Place:= PosEx(QUOTE, pWritten, Start + 1);
      if Place = 0 then Exit;
      Result:= Result + Copy(pWritten, Start + 1, Place - Start - 1);  // dl:ok concat-in-loop@f5ff -- REVIEWED 2026-12-29 IDELOOK312: the few letters of one font name
      Inc(Place);
      if (Place <= pWritten.Length) and (pWritten[Place] = QUOTE) then Result:= Result + QUOTE; { a doubled quote: the next round reads what follows }  // dl:ok concat-in-loop@70df -- REVIEWED 2026-12-29 IDELOOK312: the few letters of one font name
    end
    else Exit;
  end;
end;

function MissingFontNotice(const pFormFile, pFormText: string; const pLookup: TFontLookup): string;
begin
  Result:= '';
  var Seen:= TStringList.Create(dupIgnore, True, False);
  try
    for var Line in pFormText.Split([#10]) do
    begin
      var Cut:= Pos(' = ', Line);
      if (Cut = 0) or not (EndsText(FONT_NAME, Copy(Line, 1, Cut - 1)) or EndsText(FONT_NAME_PROPERTY, Copy(Line, 1, Cut - 1))) then Continue;
      var Name:= ValueOf(Trim(Copy(Line, Cut + Length(' = '), MaxInt))).TrimLeft(['@']);
      if (Name = '') or (Seen.IndexOf(Name) >= 0) then Continue;
      Seen.Add(Name);
      if IsGarbledFontName(Name) then Continue;
      var Here:= LookAtFont(pLookup, Name);
      if Here.State <> fstMissing then Continue;
      Result:= Result + (if Result = '' then '' else ', ') + Name + (if Here.DrawnWith = '' then '' else ' (drawn with ' + Here.DrawnWith + ')');  // dl:ok concat-in-loop@a275 -- REVIEWED 2026-12-29 IDELOOK312: at most a few font names
    end;
  finally
    Seen.Free;
  end;
  if Result <> '' then
    Result:= Format('drag-lint: %s names fonts that are not on this PC: %s. Form Check shows the places.', [ExtractFileName(pFormFile), Result]);
end;

end.
