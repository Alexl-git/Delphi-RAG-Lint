unit DRagLint.Core.FormText;

{ 2.7 EXTR27: the text of a form file (.dfm / .fmx) for readers that know only the text form. Delphi 5 saves a form as a
  binary stream unless told otherwise, and a text form with pictures can be larger than the parse limit: both had no rows in
  the index, so their event handlers looked unused. }

interface

uses
  System.SysUtils;

/// <summary>Whether the bytes are a binary form: a resource header (FF 0A 00) or a bare TPF0 stream.</summary>
/// <param name="ABytes">The first bytes of the file, or all of them.</param>
/// <returns>False for a text form and for anything else.</returns>
/// <remarks>Pure.</remarks>
function IsBinaryForm(const ABytes: TBytes): Boolean;

/// <summary>Converts a binary form to the text Delphi itself writes for it (View as Text).</summary>
/// <param name="ABytes">All bytes of the file.</param>
/// <param name="AText">The text as bytes, #13#10 line ends; nil when the result is False.</param>
/// <param name="AError">Why the form cannot be read (a file cut short, damaged data), one line; '' when the result is True.</param>
/// <returns>False when the bytes are no binary form or cannot be read to the end. A part is never returned.</returns>
/// <remarks>The conversion is ObjectBinaryToText of the RTL. No exception leaves the routine. Line numbers of the text are
/// those the IDE shows after View as Text; the file itself has no lines. A 64-bit program reads the ten-byte numbers of the
/// stream as Double: 0.33 can come out as 0.3299999999999999.</remarks>
function BinaryFormToText(const ABytes: TBytes; out AText: TBytes; out AError: string): Boolean;

/// <summary>Leaves out the content of the binary values of a text form (<c>Picture.Data = {..}</c>), which the index never
/// stores.</summary>
/// <param name="AText">A text form in an encoding that keeps ASCII as single bytes.</param>
/// <returns>The text with empty lines in place of the data and the closing brace at its old line and column, so every other
/// place keeps its line and column. A value that never closes is left as it is.</returns>
/// <remarks>Pure. A brace inside a string opens nothing.</remarks>
function WithoutBinaryValues(const AText: TBytes): TBytes;

/// <summary>The bytes of a form file for a reader of the text form.</summary>
/// <param name="APath">An existing .dfm / .fmx file.</param>
/// <returns>The file as it is; for a binary form its text; a binary form that cannot be read unchanged, so the reader's own test
/// for a binary file still finds it.</returns>
/// <remarks>What TSourceFile.ReadAllBytes raises for a file that cannot be opened goes to the caller.</remarks>
function ReadFormBytes(const APath: string): TBytes;

implementation

uses
  System.Classes,
  System.Math,
  DRagLint.Core.Encoding; { TSourceFile }

const
  RESOURCE_MARK: array[0..2] of Byte = ($FF, $0A, $00);
  STREAM_MARK  : array[0..3] of Byte = (Ord('T'), Ord('P'), Ord('F'), Ord('0'));
  { the resource header holds the class name; the stream starts within this many bytes }
  HEADER_LIMIT = 300;

function HasMark(const ABytes: TBytes; AAt: Integer; const AMark: array of Byte): Boolean;
begin
  Result:= (AAt + Length(AMark) <= Length(ABytes)) and CompareMem(@ABytes[AAt], @AMark[0], Length(AMark));
end;

function IsBinaryForm(const ABytes: TBytes): Boolean;
begin
  Result:= HasMark(ABytes, 0, RESOURCE_MARK) or HasMark(ABytes, 0, STREAM_MARK);
end;

{ The RTL puts the property name it stopped at into its message; in a damaged file that name is any bytes. }
function OneReadableLine(const AMessage: string): string;
const
  LIMIT = 200;
begin
  Result:= Copy(AMessage, 1, LIMIT);
  for var I: Integer:= 1 to Length(Result) do
    if (Result[I] < ' ') or ((Result[I] >= #127) and (Result[I] <= #159)) or (Result[I] = #$FFFD) then Result[I]:= '?';
end;

function BinaryFormToText(const ABytes: TBytes; out AText: TBytes; out AError: string): Boolean;
begin
  Result:= False;
  AText := nil;
  AError:= 'not a binary form';
  if not IsBinaryForm(ABytes) then Exit;
  var Start: Integer:= 0;
  while (Start < Min(Length(ABytes), HEADER_LIMIT)) and not HasMark(ABytes, Start, STREAM_MARK) do Inc(Start);
  AError:= 'no TPF0 stream after the resource header';
  if not HasMark(ABytes, Start, STREAM_MARK) then Exit;
  var Source: TBytesStream:= TBytesStream.Create(ABytes);
  var Target: TBytesStream:= TBytesStream.Create;
  try
    Source.Position:= Start;
    try
      ObjectBinaryToText(Source, Target);
      AText := Copy(Target.Bytes, 0, Target.Size);
      AError:= '';
      Result:= True;
    except
      { damaged data: a stream error, a conversion error, a string length no memory can hold }
      on E: Exception do AError:= OneReadableLine(E.Message);
    end;
  finally
    Target.Free;
    Source.Free;
  end;
end;

function ReadFormBytes(const APath: string): TBytes;
begin
  Result:= TSourceFile.ReadAllBytes(APath);
  var Text: TBytes;
  var Error: string;
  if IsBinaryForm(Result) and BinaryFormToText(Result, Text, Error) then Result:= Text;
end;

function WithoutBinaryValues(const AText: TBytes): TBytes;
var
  Used: Integer;

  procedure Keep(AByte: Byte);
  begin
    Result[Used]:= AByte;
    Inc(Used);
  end;

  { The index of the brace that closes the value opened at AOpen; -1 when none does. }
  function ClosingBrace(AOpen: Integer): Integer;
  begin
    for var I: Integer:= AOpen + 1 to High(AText) do
      if AText[I] = Ord('}') then Exit(I);
    Result:= -1;
  end;

  { The index past the last line end before AClose; AOpen + 1 when the value is on one line. }
  function LastLineStart(AOpen, AClose: Integer): Integer;
  begin
    Result:= AClose;
    while (Result > AOpen + 1) and (AText[Result - 1] <> Ord(#10)) do Dec(Result);
  end;

begin
  SetLength(Result, Length(AText));
  Used:= 0;
  var InString: Boolean:= False;
  var I: Integer:= 0;
  while I <= High(AText) do
  begin
    Keep(AText[I]);
    if AText[I] = Ord('''') then InString:= not InString
    else if AText[I] = Ord(#10) then InString:= False;
    var Close: Integer:= if (AText[I] = Ord('{')) and not InString then ClosingBrace(I) else -1;
    if Close > 0 then
    begin
      var Tail: Integer:= LastLineStart(I, Close);
      for var K: Integer:= I + 1 to Tail - 1 do
        if AText[K] in [Ord(#13), Ord(#10)] then Keep(AText[K]);
      for var K: Integer:= Tail to Close - 1 do Keep(Ord(' '));
      I:= Close - 1;
    end;
    Inc(I);
  end;
  SetLength(Result, Used);
end;

end.
