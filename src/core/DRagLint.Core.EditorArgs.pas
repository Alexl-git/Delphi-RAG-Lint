unit DRagLint.Core.EditorArgs;

/// <summary>File names that the Tools menu of an editor puts on a command line: quoted twice, not quoted at all, with a stray
/// quote, or as a short 8.3 name.</summary>
/// <remarks>No VCL. A line that names an existing file is taken as it is; only another one is repaired.</remarks>

interface

type
  /// <summary>Gives one argument of a command line, as ParamStr does.</summary>
  /// <param name="pIndex">1-based index.</param>
  TArgOf = reference to function(pIndex: Integer): string;

/// <summary>The full long name of a file.</summary>
/// <param name="pFile">A file name, also relative or with short 8.3 parts.</param>
/// <returns>The name with every part as it is on disk; the full name when the file does not exist; '' for ''.</returns>
function LongFileName(const pFile: string): string;  // dl:ok unused-public-symbol@cb7f -- REVIEWED 2026-12-25 INBOX28: called by the DL Console, which this index does not hold

/// <summary>Finds the file part of a raw command line, whatever its quotes look like.</summary>
/// <param name="pLine">The command line as the program received it.</param>
/// <param name="pFileSwitch">The switch in front of the file, for example --file. Not found inside a quoted value.</param>
/// <param name="pSwitches">The switches of the program; the first one after the file ends it.</param>
/// <param name="pBefore">The line before the switch.</param>
/// <param name="pFile">The file without any quote and without blanks around it; it need not exist.</param>
/// <param name="pAfter">The line from the next switch on; '' when there is none.</param>
/// <returns>False when the switch is not there.</returns>
function CutFileOut(const pLine, pFileSwitch: string; const pSwitches: TArray<string>; out pBefore, pFile, pAfter: string): Boolean;  // dl:ok unused-public-symbol@adca -- REVIEWED 2026-12-25 INBOX28: called by the DL Console, which this index does not hold

/// <summary>Reads a file name out of arguments that a blank in the name may have cut into several.</summary>
/// <param name="pArg">The arguments.</param>
/// <param name="pCount">Their number.</param>
/// <param name="pIndex">In: the argument after the switch. Out: the last one that belongs to the name.</param>
/// <returns>The argument itself when it names a file, or when no joined name does either; else the joined name that exists.</returns>
/// <remarks>Joining stops at the next argument that begins with '-'. Several blanks in a row count as one.</remarks>
function FileFromArgs(const pArg: TArgOf; pCount: Integer; var pIndex: Integer): string;

implementation

uses
  System.StrUtils,
  System.SysUtils,
  Winapi.Windows;

const
  QUOTE = '"';
  BLANKS = [' ', #9];
  SHORT_NAME_MARK = '~';

function LongFileName(const pFile: string): string;
var
  Size: DWORD;
begin
  if pFile = '' then
    Exit('');
  Result := ExpandFileName(pFile);
  if not Result.Contains(SHORT_NAME_MARK) then
    Exit;
  Size := GetLongPathName(PChar(Result), nil, 0);
  if Size = 0 then
    Exit;
  var Long: string := StringOfChar(#0, Size);
  Size := GetLongPathName(PChar(Result), PChar(Long), Size);
  if Size > 0 then
    Result := Copy(Long, 1, Size);
end;

{ True when a switch stands at the 1-based place, as a word of its own }
function SwitchAt(const pLine: string; pAt: Integer; const pSwitches: TArray<string>): Boolean;
begin
  var Stop: Integer := pAt;
  while (Stop <= Length(pLine)) and not CharInSet(pLine[Stop], BLANKS) do
    Inc(Stop);
  Result := ((pAt = 1) or CharInSet(pLine[pAt - 1], BLANKS)) and MatchText(Copy(pLine, pAt, Stop - pAt), pSwitches);
end;

{ The first place of a switch from pFrom on; 0 = none. With pOutside only outside quotes. }
function FindSwitch(const pLine: string; pFrom: Integer; const pSwitches: TArray<string>; pOutside: Boolean): Integer;
begin
  var Quoted: Boolean := False;
  for var I: Integer := pFrom to Length(pLine) do
  begin
    if pOutside and (pLine[I] = QUOTE) and ((I = 1) or (pLine[I - 1] <> '\')) then
      Quoted := not Quoted;
    if not Quoted and SwitchAt(pLine, I, pSwitches) then
      Exit(I);
  end;
  Result := 0;
end;

function CutFileOut(const pLine, pFileSwitch: string; const pSwitches: TArray<string>; out pBefore, pFile, pAfter: string): Boolean;
begin
  pBefore := pLine;
  pFile := '';
  pAfter := '';
  var At: Integer := FindSwitch(pLine, 1, [pFileSwitch], True);
  Result := At > 0;
  if not Result then
    Exit;
  var Start: Integer := At + Length(pFileSwitch);
  var Stop: Integer := FindSwitch(pLine, Start, pSwitches, False);
  if Stop = 0 then
    Stop := Length(pLine) + 1;
  pBefore := Copy(pLine, 1, At - 1);
  pFile := Trim(Copy(pLine, Start, Stop - Start).Replace(QUOTE, ''));
  pAfter := Copy(pLine, Stop);
end;

function FileFromArgs(const pArg: TArgOf; pCount: Integer; var pIndex: Integer): string;
begin
  Result := pArg(pIndex);
  if FileExists(Result) then
    Exit(if Result.Contains(SHORT_NAME_MARK) then LongFileName(Result) else Result);
  var Joined: string := Result;
  for var I: Integer := pIndex + 1 to pCount do
  begin
    var Part: string := pArg(I);
    if Part.StartsWith('-') then
      Exit;
    Joined := Trim(Joined + ' ' + Part);
    if FileExists(Joined.Replace(QUOTE, '')) then
    begin
      pIndex := I;
      Exit(LongFileName(Joined.Replace(QUOTE, '')));
    end;
  end;
end;

end.