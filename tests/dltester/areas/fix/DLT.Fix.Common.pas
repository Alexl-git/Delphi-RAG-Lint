unit DLT.Fix.Common;

/// <summary>Shared helpers of the "fix" twins (DTEST1b): the `lint --fix --json` row reader with tri-state flags,
/// byte compare, scratch-file read and a dcc64 compile probe.</summary>
/// <remarks>Rows are read the way the old runners read them (ConvertFrom-Json, flattened): a bare array of objects,
/// found between the first '[' and the last ']' of stdout. A flag that is missing is NOT the same as false
/// (PowerShell `-eq $false` on a missing property is False), so flags are tri-state.</remarks>

interface

uses
  System.JSON;

type
  /// <summary>A JSON boolean property that may be absent.</summary>
  TFixTri = (ftAbsent, ftFalse, ftTrue);

  /// <summary>One finding / fix row of a `lint --json` or `lint-all --json` run.</summary>
  TFixRow = record
    /// <summary>"rule".</summary>
    Rule: string;
    /// <summary>"line" or else "start_line" (0 when neither).</summary>
    Line: Integer;
    /// <summary>"file" or else "file_path".</summary>
    FileName: string;
    /// <summary>"message".</summary>
    Message: string;
    /// <summary>"fixable".</summary>
    Fixable: TFixTri;
    /// <summary>"applied".</summary>
    Applied: TFixTri;
    /// <summary>"preview".</summary>
    Preview: TFixTri;
    /// <summary>"risky".</summary>
    Risky: TFixTri;
    /// <summary>"deferred".</summary>
    Deferred: TFixTri;
  end;

  /// <summary>The rows of one run.</summary>
  TFixRows = record
    /// <summary>Rows in output order; empty when none or unparseable.</summary>
    Items: TArray<TFixRow>;
    /// <summary>True when stdout held a JSON array.</summary>
    Parsed: Boolean;
    /// <summary>Number of rows with this rule id.</summary>
    /// <param name="pRule">Rule id, compared exactly.</param>
    /// <returns>The count.</returns>
    function CountOf(const pRule: string): Integer;
    /// <summary>The first row with this rule id.</summary>
    /// <param name="pRule">Rule id, compared exactly.</param>
    /// <param name="pRow">Out: the row (blank when absent).</param>
    /// <returns>True when a row was found.</returns>
    function First(const pRule: string; out pRow: TFixRow): Boolean;
    /// <summary>'rule:line' list for an assertion message.</summary>
    /// <returns>The keys joined with ', ', or '(none)'.</returns>
    function Summary: string;
  end;

  /// <summary>Static helpers for the fix twins.</summary>
  TFix = class
  public
    /// <summary>Parses the rows of a JSON-array stdout.</summary>
    /// <param name="pText">Raw stdout; text before the first '[' and after the last ']' is ignored.</param>
    /// <returns>The rows; Parsed is False when no array could be read.</returns>
    class function Rows(const pText: string): TFixRows;
    /// <summary>Parses the JSON value that starts at the first opening bracket of a stdout.</summary>
    /// <param name="pText">Raw stdout.</param>
    /// <param name="pOpen">'[' or '{'.</param>
    /// <returns>The value (caller frees), or nil when the text holds none.</returns>
    class function JsonFrom(const pText: string; pOpen: Char): TJSONValue;
    /// <summary>Joins a fixed argument head with an optional tail.</summary>
    /// <param name="pHead">The leading arguments.</param>
    /// <param name="pTail">The trailing arguments (may be nil).</param>
    /// <returns>Head followed by tail.</returns>
    class function Args(const pHead: array of string; const pTail: TArray<string>): TArray<string>;
    /// <summary>All bytes of a file.</summary>
    /// <param name="pPath">File path.</param>
    /// <returns>The bytes.</returns>
    class function Bytes(const pPath: string): TArray<Byte>;
    /// <summary>Byte-for-byte equality of two files.</summary>
    /// <param name="pPathA">First file.</param>
    /// <param name="pPathB">Second file.</param>
    /// <returns>True when both have the same length and bytes.</returns>
    class function SameFile(const pPathA, pPathB: string): Boolean;
    /// <summary>Describes the first differing line of two files.</summary>
    /// <param name="pPathA">Got file.</param>
    /// <param name="pPathB">Want file.</param>
    /// <returns>'line N: got ... want ...' or a note about line endings.</returns>
    class function FirstDiff(const pPathA, pPathB: string): string;
    /// <summary>File text (UTF-8, BOM-aware).</summary>
    /// <param name="pPath">File path.</param>
    /// <returns>The whole text.</returns>
    class function Text(const pPath: string): string;
    /// <summary>Compiles one unit with dcc64 through rsvars.bat.</summary>
    /// <param name="pDir">Folder holding the unit; the dcu goes there too.</param>
    /// <param name="pUnit">File name of the unit.</param>
    /// <param name="pFlags">Extra dcc64 flags (e.g. '-B').</param>
    /// <param name="pDetail">Out: the error lines (or the tail of the output).</param>
    /// <returns>True when the unit compiles, or when rsvars.bat does not exist (skipped, as the old runners).</returns>
    class function Compiles(const pDir, pUnit, pFlags: string; out pDetail: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  DLT.Process;

const
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-03 DTEST1b: the installed Delphi rsvars.bat as in the old runner; the compile check passes when it is absent
  COMPILE_TIMEOUT_MS = 180000;

function Tri(pObj: TJSONObject; const pName: string): TFixTri;
begin
  var V: TJSONValue:= pObj.GetValue(pName);
  if V = nil then
    Result:= ftAbsent
  else if V is TJSONTrue then
    Result:= ftTrue
  else if V is TJSONFalse then
    Result:= ftFalse
  else
    Result:= ftAbsent;
end;

function Str(pObj: TJSONObject; const pName: string): string;
begin
  var V: TJSONValue:= pObj.GetValue(pName);
  Result:= (if V = nil then '' else V.Value);
end;

function TFixRows.CountOf(const pRule: string): Integer;
begin
  Result:= 0;
  for var R: TFixRow in Items do
    if R.Rule = pRule then
      Inc(Result);
end;

function TFixRows.First(const pRule: string; out pRow: TFixRow): Boolean;
begin
  pRow:= Default(TFixRow);
  Result:= False;
  for var R: TFixRow in Items do
    if R.Rule = pRule then
    begin
      pRow:= R;
      Exit(True);
    end;
end;

function TFixRows.Summary: string;
begin
  Result:= '';
  for var R: TFixRow in Items do
    Result:= Result + (if Result = '' then '' else ', ') + R.Rule + ':' + IntToStr(R.Line);
  if Result = '' then
    Result:= '(none)';
end;

class function TFix.JsonFrom(const pText: string; pOpen: Char): TJSONValue;
begin
  Result:= nil;
  var B: Integer:= pText.IndexOf(pOpen);
  if B < 0 then
    Exit;
  var E: Integer:= pText.LastIndexOf(if pOpen = '[' then ']' else '}');
  if E <= B then
    Exit;
  Result:= TJSONObject.ParseJSONValue(pText.Substring(B, E - B + 1));
end;

class function TFix.Rows(const pText: string): TFixRows;
begin
  Result.Items:= nil;
  Result.Parsed:= False;
  var Root: TJSONValue:= JsonFrom(pText, '[');
  try
    if Root is not TJSONArray then
      Exit;
    Result.Parsed:= True;
    for var N: TJSONValue in TJSONArray(Root) do
    begin
      if N is not TJSONObject then
        Continue;
      var O: TJSONObject:= TJSONObject(N);
      var R: TFixRow;
      R.Rule:= Str(O, 'rule');
      R.Line:= StrToIntDef(Str(O, 'line'), StrToIntDef(Str(O, 'start_line'), 0));
      R.FileName:= (if O.GetValue('file') <> nil then Str(O, 'file') else Str(O, 'file_path'));
      R.Message:= Str(O, 'message');
      R.Fixable:= Tri(O, 'fixable');
      R.Applied:= Tri(O, 'applied');
      R.Preview:= Tri(O, 'preview');
      R.Risky:= Tri(O, 'risky');
      R.Deferred:= Tri(O, 'deferred');
      Result.Items:= Result.Items + [R];
    end;
  finally
    Root.Free;
  end;
end;

class function TFix.Args(const pHead: array of string; const pTail: TArray<string>): TArray<string>;
begin
  SetLength(Result, Length(pHead));
  for var I: Integer:= 0 to High(pHead) do
    Result[I]:= pHead[I];
  Result:= Result + pTail;
end;

class function TFix.Bytes(const pPath: string): TArray<Byte>;
begin
  Result:= TFile.ReadAllBytes(pPath);
end;

class function TFix.SameFile(const pPathA, pPathB: string): Boolean;
begin
  var A: TArray<Byte>:= Bytes(pPathA);
  var B: TArray<Byte>:= Bytes(pPathB);
  Result:= (Length(A) = Length(B)) and ((Length(A) = 0) or CompareMem(@A[0], @B[0], Length(A)));
end;

class function TFix.FirstDiff(const pPathA, pPathB: string): string;
begin
  var A: TArray<string>:= TFile.ReadAllLines(pPathA);
  var B: TArray<string>:= TFile.ReadAllLines(pPathB);
  for var I: Integer:= 0 to Max(Length(A), Length(B)) - 1 do
  begin
    var X: string:= (if I < Length(A) then A[I] else '<eof>');
    var Y: string:= (if I < Length(B) then B[I] else '<eof>');
    if X <> Y then
      Exit(Format('line %d: got ''%s'' want ''%s''', [I + 1, X, Y]));
  end;
  Result:= 'same lines, different bytes (line endings / trailing newline / encoding)';
end;

class function TFix.Text(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath);
end;

class function TFix.Compiles(const pDir, pUnit, pFlags: string; out pDetail: string): Boolean;
begin
  pDetail:= '';
  if not TFile.Exists(RSVARS) then
    Exit(True);
  var Bat: string:= TPath.Combine(pDir, '_dcc.bat');
  TFile.WriteAllText(Bat, '@echo off' + sLineBreak + 'call "' + RSVARS + '" >nul' + sLineBreak +
    'cd /d "' + pDir + '"' + sLineBreak +
    'dcc64 ' + pFlags + ' -NSSystem;Winapi;Vcl -NU"' + pDir + '" "' + pUnit + '"' + sLineBreak, TEncoding.ASCII);
  var R: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', Bat], pDir, COMPILE_TIMEOUT_MS);
  var Output: string:= R.Both;
  Result:= not TRegEx.IsMatch(Output, '(?m)\b(Error|Fatal)\b|[EF]\d{4}');
  if not Result then
    for var L: string in Output.Split([#10]) do
      if TRegEx.IsMatch(L, 'Error|Fatal|[EF]\d{4}') then
        pDetail:= pDetail + L.Trim + ' | ';
end;

end.
