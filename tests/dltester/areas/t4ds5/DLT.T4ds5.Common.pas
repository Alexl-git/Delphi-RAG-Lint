unit DLT.T4ds5.Common;

/// <summary>Shared helpers of the DTEST4D slice 5 twins (area t4ds5): spawned-engine calls with the runners' 2>&1 merge, PowerShell -match semantics, JSON array parse.</summary>
/// <remarks>Static helpers only; no state. Engine calls spawn DLTESTER_ENGINE_EXE through TT3; scratch folders come from TC4Fx.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.T2c4.Common;

type
  /// <summary>Static helpers for the t4ds5 twins.</summary>
  TT5 = class
  public
    /// <summary>PowerShell -match: .NET regex, case-insensitive, unanchored.</summary>
    /// <param name="pText">Subject text.</param>
    /// <param name="pPattern">Regex pattern.</param>
    /// <returns>True when the pattern matches anywhere.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>Spawns the engine in the scratch folder and returns stdout followed by stderr (the runners' 2&gt;&amp;1).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pArgs">Engine arguments.</param>
    /// <returns>The merged text.</returns>
    /// <summary>Multiline PowerShell -match with (?m) semantics (^ and $ per line), case-insensitive.</summary>
    /// <param name="pText">Subject text.</param>
    /// <param name="pPattern">Regex pattern.</param>
    /// <returns>True when the pattern matches anywhere.</returns>
    class function RxM(const pText, pPattern: string): Boolean;
    /// <summary>Spawns the engine in the scratch folder and returns stdout only, CRLF folded to LF (the runners' stderr-to-file Ask).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pArgs">Engine arguments.</param>
    /// <returns>The stdout text.</returns>
    class function Out(pFx: TC4Fx; const pArgs: array of string): string;
    class function Both(pFx: TC4Fx; const pArgs: array of string): string;
    /// <summary>Spawns the engine and returns the exit code.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pArgs">Engine arguments.</param>
    /// <returns>The exit code.</returns>
    class function Code(pFx: TC4Fx; const pArgs: array of string): Integer;
    /// <summary>Spawns the engine with stdout only and parses the JSON array that starts at the first '[' (the runners' IndexOf('[') + ConvertFrom-Json).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pArgs">Engine arguments (include --format json).</param>
    /// <returns>The parsed array, or nil when none parsed; the caller owns it.</returns>
    class function JsonArray(pFx: TC4Fx; const pArgs: array of string): TJSONArray;
    /// <summary>String field of a JSON object, empty when absent or null.</summary>
    /// <param name="pObj">The object.</param>
    /// <param name="pName">Field name.</param>
    /// <returns>The text.</returns>
    class function Str(pObj: TJSONValue; const pName: string): string;
    /// <summary>Writes ASCII text with CRLF line ends into the scratch folder, creating folders.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pName">Relative name.</param>
    /// <param name="pText">Text.</param>
    class procedure Put(pFx: TC4Fx; const pName, pText: string);
    /// <summary>Joins source lines with LF (Put turns them into CRLF).</summary>
    /// <param name="pLines">The lines.</param>
    /// <returns>The joined text.</returns>
    class function Src(const pLines: array of string): string;
    /// <summary>1-based number of the first line of a file equal to pLine, 0 when absent (the runners' [Array]::IndexOf + 1).</summary>
    /// <param name="pPath">The file.</param>
    /// <param name="pLine">The exact line text.</param>
    /// <returns>The 1-based line, or 0.</returns>
    class function LineNo(const pPath, pLine: string): Integer;
    /// <summary>The lines of a text that match a regex (the runners' -split newline | Where-Object -match).</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">Regex, case-insensitive.</param>
    /// <returns>The matching lines.</returns>
    class function Grep(const pText, pPattern: string): TArray<string>;
    /// <summary>Lines joined with ' | ' (the runners' detail text).</summary>
    /// <param name="pLines">The lines.</param>
    /// <returns>The joined text.</returns>
    class function Bar(const pLines: TArray<string>): string;
    /// <summary>Number of regex matches in a text.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">Regex, case-insensitive.</param>
    /// <returns>The match count.</returns>
    class function Cnt(const pText, pPattern: string): Integer;
    /// <summary>Records one check per unit name: whether the lint output names `Unit '&lt;name&gt;'` must equal the wanted flag.</summary>
    /// <param name="pRec">The recorder.</param>
    /// <param name="pIds">Check ids, one per unit.</param>
    /// <param name="pOut">The lint output.</param>
    /// <param name="pUnits">Unit names (regex fragments), parallel to pIds.</param>
    /// <param name="pWanted">True when the unit must be named, False when it must not, parallel to pIds.</param>
    class procedure AddNamed(pRec: TC4Rec; const pIds: array of string; const pOut: string; const pUnits: array of string; const pWanted: array of Boolean);
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.Math,
  DLT.T3s1.Common;

class function TT5.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT5.RxM(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase, roMultiLine]);
end;

class function TT5.Out(pFx: TC4Fx; const pArgs: array of string): string;
begin
  Result:= TT3.Go(pFx, pArgs).StdOut.Replace(#13#10, #10);
end;

class function TT5.Both(pFx: TC4Fx; const pArgs: array of string): string;
begin
  Result:= TT3.Go(pFx, pArgs).Both;
end;

class function TT5.Code(pFx: TC4Fx; const pArgs: array of string): Integer;
begin
  Result:= TT3.Go(pFx, pArgs).ExitCode;
end;

class function TT5.JsonArray(pFx: TC4Fx; const pArgs: array of string): TJSONArray;
begin
  Result:= nil;
  var Txt: string:= TT3.Go(pFx, pArgs).StdOut;
  var B: Integer:= Txt.IndexOf('[');
  if B < 0 then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  if V is TJSONArray then
    Result:= TJSONArray(V)
  else
    V.Free;
end;

class function TT5.Str(pObj: TJSONValue; const pName: string): string;
begin
  Result:= '';
  if pObj is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pObj).GetValue(pName);
    if (V <> nil) and (V is not TJSONNull) then
      Result:= V.Value;
  end;
end;

class procedure TT5.Put(pFx: TC4Fx; const pName, pText: string);
begin
  pFx.Put(pName, pText);
end;

class function TT5.Src(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + #10;
end;

class function TT5.LineNo(const pPath, pLine: string): Integer;
begin
  Result:= 0;
  var All: TArray<string>:= TFile.ReadAllLines(pPath);
  for var I: Integer:= 0 to High(All) do
    if All[I] = pLine then
      Exit(I + 1);
end;

class function TT5.Grep(const pText, pPattern: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if Rx(L, pPattern) then
      Result:= Result + [L];
end;

class function TT5.Bar(const pLines: TArray<string>): string;
begin
  Result:= string.Join(' | ', pLines);
end;

class function TT5.Cnt(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern, [roIgnoreCase]).Count;
end;

class procedure TT5.AddNamed(pRec: TC4Rec; const pIds: array of string; const pOut: string; const pUnits: array of string; const pWanted: array of Boolean);
begin
  for var I: Integer:= 0 to Min(High(pIds), Min(High(pUnits), High(pWanted))) do
    pRec.Add(pIds[I], Rx(pOut, 'Unit ''' + pUnits[I] + '''') = pWanted[I], pOut);
end;

end.
