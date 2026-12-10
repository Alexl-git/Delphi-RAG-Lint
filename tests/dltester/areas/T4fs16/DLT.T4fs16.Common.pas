unit DLT.T4fs16.Common;

/// <summary>Shared helpers of the T4fs16 twins (DTEST4F slice 16, 1.68/1.69): PowerShell-faithful regex matching and ConvertFrom-Json style access.</summary>
/// <remarks>Pure functions over text and parsed JSON; no process, no file. PowerShell's -match is case-insensitive, so Rx is too; the patterns are the runners' own, verbatim. Category T4fs16.</remarks>

interface

uses
  System.JSON,
  DLT.Engine;

type
  /// <summary>Static helpers shared by the T4fs16 twins.</summary>
  TT16 = class
  public
    /// <summary>PowerShell -match: a case-insensitive regex search.</summary>
    /// <param name="pText">The text searched.</param>
    /// <param name="pPattern">The runner's pattern, inline options such as (?m) included.</param>
    /// <returns>True when the pattern matches somewhere.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>PowerShell -match over an array: true when at least one element matches.</summary>
    /// <param name="pItems">The elements (strings of a JSON array).</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>True when any element matches.</returns>
    class function AnyRx(const pItems: TArray<string>; const pPattern: string): Boolean;
    /// <summary>The number of matches of a pattern (the runners' [regex]::Matches(...).Count; case-sensitive like .NET's default).</summary>
    /// <param name="pText">The text searched.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>The match count.</returns>
    class function CountRx(const pText, pPattern: string): Integer;
    /// <summary>The runners' stdout capture: the lines joined by LF (a trailing newline dropped), stderr not included.</summary>
    /// <param name="pRes">The engine run.</param>
    /// <returns>The joined text.</returns>
    class function OutText(const pRes: TDLRunResult): string;
    /// <summary>ConvertFrom-Json of a run's output.</summary>
    /// <param name="pRaw">The JSON text.</param>
    /// <returns>The parsed value (the caller frees it); nil when it does not parse.</returns>
    class function Json(const pRaw: string): TJSONValue;
    /// <summary>A dotted member path (a.b.c) over objects; a missing member gives nil (PowerShell $null).</summary>
    /// <param name="pV">The root (may be nil).</param>
    /// <param name="pPath">The path.</param>
    /// <returns>The member (owned by pV) or nil.</returns>
    class function Get(pV: TJSONValue; const pPath: string): TJSONValue;
    /// <summary>A member as text ('' when missing); a scalar's JSON text without quotes.</summary>
    /// <param name="pV">The root (may be nil).</param>
    /// <param name="pPath">The dotted path.</param>
    /// <returns>The text.</returns>
    class function Str(pV: TJSONValue; const pPath: string): string;
    /// <summary>The runners' @(x | Where-Object { $null -ne $_ }): the non-null elements of an array member (a scalar or object is one element; a missing member none).</summary>
    /// <param name="pV">The root (may be nil).</param>
    /// <param name="pPath">The dotted path.</param>
    /// <returns>The elements (owned by pV).</returns>
    class function Items(pV: TJSONValue; const pPath: string): TArray<TJSONValue>;
    /// <summary>The string elements of an array member (the runners' @($j.report.notes)).</summary>
    /// <param name="pV">The root (may be nil).</param>
    /// <param name="pPath">The dotted path.</param>
    /// <returns>The element texts.</returns>
    class function Strs(pV: TJSONValue; const pPath: string): TArray<string>;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

class function TT16.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT16.AnyRx(const pItems: TArray<string>; const pPattern: string): Boolean;
begin
  Result:= False;
  for var S: string in pItems do
    if Rx(S, pPattern) then
      Exit(True);
end;

class function TT16.CountRx(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern).Count;
end;

class function TT16.OutText(const pRes: TDLRunResult): string;
begin
  Result:= string.Join(#10, pRes.OutLines);
end;

class function TT16.Json(const pRaw: string): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(pRaw);
end;

class function TT16.Get(pV: TJSONValue; const pPath: string): TJSONValue;
begin
  Result:= pV;
  for var Part: string in pPath.Split(['.']) do
  begin
    if Result is not TJSONObject then
      Exit(nil);
    Result:= TJSONObject(Result).GetValue(Part);
  end;
  if Result is TJSONNull then
    Result:= nil;
end;

class function TT16.Str(pV: TJSONValue; const pPath: string): string;
begin
  var V: TJSONValue:= Get(pV, pPath);
  if V = nil then
    Result:= ''
  else if V is TJSONString then
    Result:= TJSONString(V).Value
  else
    Result:= V.ToString;
end;

class function TT16.Items(pV: TJSONValue; const pPath: string): TArray<TJSONValue>;
begin
  Result:= nil;
  var V: TJSONValue:= Get(pV, pPath);
  if V = nil then
    Exit;
  if V is TJSONArray then
  begin
    for var E: TJSONValue in TJSONArray(V) do
      if E is not TJSONNull then
        Result:= Result + [E];
  end
  else
    Result:= [V];
end;

class function TT16.Strs(pV: TJSONValue; const pPath: string): TArray<string>;
begin
  Result:= nil;
  for var E: TJSONValue in Items(pV, pPath) do
    Result:= Result + [(if E is TJSONString then TJSONString(E).Value else E.ToString)];
end;

end.
