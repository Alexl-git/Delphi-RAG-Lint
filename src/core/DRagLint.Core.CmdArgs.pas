unit DRagLint.Core.CmdArgs;

/// <summary>The one reader of the engine's command line: the same arguments as System.ParamStr, and in
/// addition a double quote inside a quoted argument (written \" as other Windows programs read it).</summary>
/// <remarks>A unit that reads arguments names this unit in its uses clause; ParamCount and ParamStr below then
/// stand in front of the ones of System. The Delphi reader knows no escape: a backslash before a quote is a
/// backslash and the quote ends the quoted part. That is what makes "C:\dir\" work, so it stays: an argument is
/// read the other way only when it can not be a path (see IsEscapedQuote).</remarks>

interface

/// <summary>Number of arguments, the program itself not counted. Same as System.ParamCount for a command line
/// without an escaped quote.</summary>
/// <returns>0 when the program was started without arguments.</returns>
function ParamCount: Integer;

/// <summary>One argument, by position.</summary>
/// <param name="AIndex">0 is the full path of the program; 1..ParamCount are the arguments.</param>
/// <returns>'' when AIndex is outside 0..ParamCount.</returns>
function ParamStr(AIndex: Integer): string;

/// <summary>Splits a whole command line into its arguments.</summary>
/// <param name="ALine">The line as Windows gives it, the program first.</param>
/// <param name="AEscaped">Out: True when at least one argument holds an escaped quote; False means
/// System.ParamStr gives the same list.</param>
/// <returns>The program at index 0, then the arguments.</returns>
/// <remarks>An argument counts as escaped when one of its quoted parts has a backslash and a quote
/// (a) after its first character position, a blank or an opening character, with no blank behind it and a second
/// \" before the next plain quote -- "note \"x\" end"; or (b) directly before the closing quote, in a part that
/// holds no other backslash and no drive -- "size 5\"". It is then read by the rule of CommandLineToArgvW from
/// its first character. Every other argument, "C:\dir\" and "C:\a\";"D:\b\" among them, is read as
/// System.ParamStr reads it. A quote behind a letter alone ("ab\"c") stays unread: it can not be told from
/// a folder followed by a file name ("C:\dir\"file.txt).</remarks>
function SplitCommandLine(const ALine: string; out AEscaped: Boolean): TArray<string>;

/// <summary>The arguments of this process with the empty ones ("") in their places. ParamStr leaves an empty argument out, so the
/// argument behind it looks like the value of the option before it.</summary>
/// <returns>The program at index 0, then the arguments; '' for an empty one.</returns>
function ArgumentsWithEmptyOnes: TArray<string>;

implementation

uses
  System.Math,
  System.SysUtils,
  Winapi.Windows;

const
  QUOTE      = '"';
  BACKSLASH  = '\';
  LAST_BLANK = ' '; { the Delphi reader takes every character up to the space as a separator }
  PAIR_LEN   = 2;   { \" or "" }

var
  GRead   : Boolean = False;
  GEscaped: Boolean = False;
  GArgs   : TArray<string>;

function CharAt(const ALine: string; APos: Integer): Char;
begin
  Result:= if InRange(APos, 1, Length(ALine)) then ALine[APos] else #0;
end;

function IsBlankOrEnd(C: Char): Boolean;
begin
  Result:= C <= LAST_BLANK;
end;

{ A drive letter and its colon end at APos: "C:" at the start of the part or behind a separator. }
function IsDriveColon(const ALine: string; AFirst, APos: Integer): Boolean;
begin
  if (APos <= AFirst) or (ALine[APos] <> ':') or not CharInSet(ALine[APos - 1], ['A'..'Z', 'a'..'z']) then Exit(False);
  Result:= (APos - 1 = AFirst) or CharInSet(ALine[APos - PAIR_LEN], [LAST_BLANK, ';', ',', '=']);
end;

{ The next quote behind APos has a backslash in front of it: the pair of an escaped quote. }
function HasEscapedPartner(const ALine: string; APos: Integer): Boolean;
begin
  var Next: Integer:= Pos(QUOTE, ALine, APos);
  Result:= (Next > APos) and (ALine[Next - 1] = BACKSLASH);
end;

{ ASlash is a backslash with a quote behind it, inside the quoted part that begins at AFirst. }
function IsEscapedQuote(const ALine: string; AFirst, ASlash: Integer): Boolean;
var
  Before: Char;
  After : Char;
begin
  After:= CharAt(ALine, ASlash + PAIR_LEN);
  if (After = QUOTE) and IsBlankOrEnd(CharAt(ALine, ASlash + PAIR_LEN + 1)) and (ASlash > AFirst) then
  begin
    for var I: Integer:= AFirst to ASlash - 1 do
      if (ALine[I] = BACKSLASH) or IsDriveColon(ALine, AFirst, I) then Exit(False);
    Exit(True);
  end;
  if IsBlankOrEnd(After) or (After = ';') or (After = ',') then Exit(False);
  if ASlash > AFirst then
  begin
    Before:= ALine[ASlash - 1];
    if not CharInSet(Before, [LAST_BLANK, #9, '(', '[', '{', '=', '<', '>', ',', ':', '''']) then Exit(False);
    if IsDriveColon(ALine, AFirst, ASlash - 1) then Exit(False);
  end;
  Result:= HasEscapedPartner(ALine, ASlash + PAIR_LEN);
end;

{ One argument as System.ParamStr reads it; AEscape = True as soon as a quoted part holds an escaped quote. }
procedure ReadPlain(const ALine: string; var APos: Integer; AText: TStringBuilder; out AEscape: Boolean);
begin
  AText.Clear;
  AEscape:= False;
  while not IsBlankOrEnd(CharAt(ALine, APos)) do
  begin
    if ALine[APos] <> QUOTE then
    begin
      AText.Append(ALine[APos]);
      Inc(APos);
      Continue;
    end;
    Inc(APos);
    var First: Integer:= APos;
    while (APos <= Length(ALine)) and (ALine[APos] <> QUOTE) do
    begin
      if (ALine[APos] = BACKSLASH) and (CharAt(ALine, APos + 1) = QUOTE) and IsEscapedQuote(ALine, First, APos) then
      begin
        AEscape:= True;
        Exit;
      end;
      AText.Append(ALine[APos]);
      Inc(APos);
    end;
    if APos <= Length(ALine) then Inc(APos);
  end;
end;

{ One argument by the rule of CommandLineToArgvW: 2n backslashes and a quote are n backslashes and the end of the
  quoted part, one backslash more makes the quote a character; "" inside a quoted part is a quote. }
procedure ReadStandard(const ALine: string; var APos: Integer; AText: TStringBuilder);
var
  Inside : Boolean;
  Slashes: Integer;
begin
  AText.Clear;
  Inside:= False;
  while (APos <= Length(ALine)) and (Inside or not IsBlankOrEnd(ALine[APos])) do
  begin
    Slashes:= 0;
    while CharAt(ALine, APos) = BACKSLASH do
    begin
      Inc(Slashes);
      Inc(APos);
    end;
    if CharAt(ALine, APos) <> QUOTE then
    begin
      AText.Append(BACKSLASH, Slashes);
      if Slashes > 0 then Continue; { the character behind them is read by the next pass }
      AText.Append(ALine[APos]);
    end
    else
    begin
      AText.Append(BACKSLASH, Slashes div PAIR_LEN);
      if Odd(Slashes) then AText.Append(QUOTE)
      else if Inside and (CharAt(ALine, APos + 1) = QUOTE) then
      begin
        AText.Append(QUOTE);
        Inc(APos);
      end
      else Inside:= not Inside;
    end;
    Inc(APos);
  end;
end;

{ SplitCommandLine; AKeepEmpty = a pair of quotes between blanks is an argument too }
function Split(const ALine: string; AKeepEmpty: Boolean; out AEscaped: Boolean): TArray<string>;
var
  At    : Integer;
  Start : Integer;
  Escape: Boolean;
  Arg   : TStringBuilder;
begin
  Result  := nil;
  AEscaped:= False;
  At      := 1;
  Arg     := TStringBuilder.Create;
  try
    while True do
    begin
      { an empty pair of quotes between blanks is no argument for System.ParamStr either }
      while (At <= Length(ALine)) and ((ALine[At] <= LAST_BLANK) or ((ALine[At] = QUOTE) and (CharAt(ALine, At + 1) = QUOTE))) do
      begin
        var Pair: Boolean:= ALine[At] = QUOTE;
        Inc(At, if Pair then PAIR_LEN else 1);
        if Pair and AKeepEmpty and IsBlankOrEnd(CharAt(ALine, At)) then Result:= Result + [''];
      end;
      if At > Length(ALine) then Break;
      Start:= At;
      ReadPlain(ALine, At, Arg, Escape);
      if Escape and (Length(Result) > 0) then { the program's own path is never read this way }
      begin
        AEscaped:= True;
        At:= Start;
        ReadStandard(ALine, At, Arg);
      end;
      if Arg.Length = 0 then Break; { System.ParamStr stops here too }
      Result:= Result + [Arg.ToString];
    end;
  finally
    Arg.Free;
  end;
end;

function SplitCommandLine(const ALine: string; out AEscaped: Boolean): TArray<string>;
begin
  Result:= Split(ALine, False, AEscaped);
end;

function ArgumentsWithEmptyOnes: TArray<string>;
var
  Escaped: Boolean;
begin
  Result:= Split(GetCommandLine, True, Escaped);
end;

procedure ReadOnce;
begin
  if GRead then Exit;
  GArgs:= SplitCommandLine(GetCommandLine, GEscaped);
  GRead:= True;
end;

function ParamCount: Integer;
begin
  ReadOnce;
  Result:= if GEscaped then High(GArgs) else System.ParamCount;
end;

function ParamStr(AIndex: Integer): string;
begin
  ReadOnce;
  if (AIndex = 0) or not GEscaped then Exit(System.ParamStr(AIndex));
  Result:= if (AIndex > 0) and (AIndex <= High(GArgs)) then GArgs[AIndex] else '';
end;

end.