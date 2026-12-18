unit DLT.T170d.Common;

/// <summary>Shared helpers of the t170d twins (TESTCONVD, 1.70): the findings of a `lint` / `lint-all` JSON answer, a recursive fixture-folder copy and
/// the third line of a `sql` text answer.</summary>
/// <remarks>Only the files and folders handed in are touched; no real database is opened. Category t170d.</remarks>

interface

type
  /// <summary>One finding of a lint JSON answer.</summary>
  TD170Find = record
    /// <summary>The rule id.</summary>
    Rule: string;
    /// <summary>The message text.</summary>
    Msg: string;
    /// <summary>The file path of the finding.</summary>
    FilePath: string;
    /// <summary>The severity word.</summary>
    Severity: string;
    /// <summary>The first line of the finding.</summary>
    StartLine: Integer;
    /// <summary>The first column of the finding.</summary>
    StartCol: Integer;
    /// <summary>The end column of the finding.</summary>
    EndCol: Integer;
  end;

  /// <summary>Helpers of the t170d twins.</summary>
  TD170 = class
  public
    /// <summary>Findings of one rule in a lint JSON answer; an unparsable answer is no finding (the runners' try / catch).</summary>
    /// <param name="pText">The answer text (stdout only).</param>
    /// <param name="pRule">The rule id to keep; empty keeps every finding.</param>
    /// <param name="pFromBracket">True to skip text before the first '[' (lint-all prints a banner first).</param>
    /// <returns>The kept findings in answer order.</returns>
    class function Findings(const pText, pRule: string; pFromBracket: Boolean): TArray<TD170Find>;
    /// <summary>Copies the files of a folder (not its sub-folders) into another, creating it.</summary>
    /// <param name="pFrom">The source folder.</param>
    /// <param name="pTo">The destination folder.</param>
    class procedure CopyFiles(const pFrom, pTo: string);
    /// <summary>The third line of a text answer (the first data row of an engine `sql` table), trimmed.</summary>
    /// <param name="pText">The answer text.</param>
    /// <returns>The line, empty when the answer has fewer than three lines.</returns>
    class function ThirdLine(const pText: string): string;
    /// <summary>Number of findings whose message matches a pattern (case-insensitive).</summary>
    /// <param name="pFinds">The findings.</param>
    /// <param name="pPattern">A regular expression.</param>
    /// <returns>The count.</returns>
    class function CountMsg(const pFinds: TArray<TD170Find>; const pPattern: string): Integer;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions;

class function TD170.Findings(const pText, pRule: string; pFromBracket: Boolean): TArray<TD170Find>;
begin
  Result:= nil;
  var T: string:= pText;
  if pFromBracket then
  begin
    var B: Integer:= T.IndexOf('[');
    if B < 0 then
      Exit;
    T:= T.Substring(B);
  end;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(T);
  if V = nil then
    Exit;
  try
    if V is TJSONArray then
      for var I: TJSONValue in TJSONArray(V) do
        if (I is TJSONObject) and ((pRule = '') or (TJSONObject(I).GetValue<string>('rule', '') = pRule)) then
        begin
          var F: TD170Find;
          F.Rule:= TJSONObject(I).GetValue<string>('rule', '');
          F.Msg:= TJSONObject(I).GetValue<string>('message', '');
          F.FilePath:= TJSONObject(I).GetValue<string>('file_path', '');
          F.Severity:= TJSONObject(I).GetValue<string>('severity', '');
          F.StartLine:= TJSONObject(I).GetValue<Integer>('start_line', 0);
          F.StartCol:= TJSONObject(I).GetValue<Integer>('start_col', 0);
          F.EndCol:= TJSONObject(I).GetValue<Integer>('end_col', 0);
          Result:= Result + [F];
        end;
  finally
    V.Free;
  end;
end;

class procedure TD170.CopyFiles(const pFrom, pTo: string);
begin
  TDirectory.CreateDirectory(pTo);
  for var F: string in TDirectory.GetFiles(pFrom) do
    TFile.Copy(F, TPath.Combine(pTo, ExtractFileName(F)), True);
end;

class function TD170.ThirdLine(const pText: string): string;
begin
  var Ls: TArray<string>:= pText.Replace(#13#10, #10).Split([#10]);
  Result:= '';
  if Length(Ls) >= 3 then  // dl:ok magic-literal@c948 -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
    Result:= Ls[2].Trim;
end;

class function TD170.CountMsg(const pFinds: TArray<TD170Find>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var F: TD170Find in pFinds do
    if TRegEx.IsMatch(F.Msg, pPattern, [roIgnoreCase]) then
      Inc(Result);
end;

end.