unit DLT.T4gs2.Common;

/// <summary>Shared helpers of the t4gs2 twins (DTEST4G slice 2, 1.68): fixture text of this area, the runners' type-name-prefix finding reader and a line-ending joiner. Engine calls go through TT3 (DLT.T3s1.Common, spawned engines); the case-insensitive match is TT4g.Rx (DLT.T4gs1.Common).</summary>
/// <remarks>Fixtures of this area live in tests\dltester\areas\t4gs2\fixtures as *.txt. Scratch folders come from TC4Fx (deleted at the end of the fixture).</remarks>

interface

type
  /// <summary>One finding of `lint --json` (the fields the type-name-prefix twins read).</summary>
  TT4sFind = record
    /// <summary>First line.</summary>
    Line: Integer;
    /// <summary>Severity text.</summary>
    Severity: string;
    /// <summary>Message text.</summary>
    Msg: string;
  end;

  /// <summary>Static helpers shared by the t4gs2 twins.</summary>
  TT4s = class
  public
    /// <summary>Reads a fixture of this area as ASCII text.</summary>
    /// <param name="pName">File name inside fixtures.</param>
    /// <returns>The text.</returns>
    /// <remarks>A missing fixture raises: the test fails, never passes vacuously.</remarks>
    class function Fix(const pName: string): string;
    /// <summary>Joins source lines with CRLF and a trailing CRLF (the runners' `-join` plus one line end).</summary>
    /// <param name="pLines">The lines.</param>
    /// <returns>The text.</returns>
    class function Src(const pLines: array of string): string;
    /// <summary>Parses a bare `lint --json` / `lint-all --json` array, keeping the findings of one rule.</summary>
    /// <param name="pText">The stdout text; lines starting with "(loaded" or "lint-all:" are dropped first.</param>
    /// <param name="pRule">Rule id kept.</param>
    /// <returns>The findings (unparsable output gives none).</returns>
    class function Findings(const pText, pRule: string): TArray<TT4sFind>;
    /// <summary>Findings starting on one line.</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pLine">Start line.</param>
    /// <returns>The matches.</returns>
    class function AtLine(const pAll: TArray<TT4sFind>; pLine: Integer): TArray<TT4sFind>;
    /// <summary>Comma-joined start lines (the runners' "lines: ..." detail).</summary>
    /// <param name="pAll">The findings.</param>
    /// <returns>The text.</returns>
    class function LinesText(const pAll: TArray<TT4sFind>): string;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths;

class function TT4s.Fix(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4gs2\fixtures\' + pName), TEncoding.ASCII);
end;

class function TT4s.Src(const pLines: array of string): string;
begin
  Result:= '';
  for var S: string in pLines do
    Result:= Result + S + #13#10;
end;

class function TT4s.Findings(const pText, pRule: string): TArray<TT4sFind>;
begin
  Result:= nil;
  var Kept: string:= '';
  for var L: string in pText.Split([#10]) do
  begin
    var T: string:= L.TrimRight([#13]);
    if not (T.StartsWith('(loaded') or T.StartsWith('lint-all:')) then
      Kept:= Kept + T + #10;
  end;
  var B: Integer:= Kept.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Kept.Substring(B));
  try
    if J is not TJSONArray then
      Exit;
    for var E: TJSONValue in TJSONArray(J) do
      if E.GetValue<string>('rule', '') = pRule then
      begin
        var F: TT4sFind;
        F.Line:= E.GetValue<Integer>('start_line', -1);
        F.Severity:= E.GetValue<string>('severity', '');
        F.Msg:= E.GetValue<string>('message', '');
        Result:= Result + [F];
      end;
  finally
    J.Free;
  end;
end;

class function TT4s.AtLine(const pAll: TArray<TT4sFind>; pLine: Integer): TArray<TT4sFind>;
begin
  Result:= nil;
  for var F: TT4sFind in pAll do
    if F.Line = pLine then
      Result:= Result + [F];
end;

class function TT4s.LinesText(const pAll: TArray<TT4sFind>): string;
begin
  Result:= '';
  for var F: TT4sFind in pAll do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(F.Line);
end;

end.
