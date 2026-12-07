unit DLT.T4as4.Common;

/// <summary>Shared helpers of the t4as4 twins (DTEST4A slice 4, 1.68): used-before-assignment finding parsing and trimmed-line lookup. The spawned-engine helpers (TT4) come from DLT.T4as1.Common.</summary>
/// <remarks>Every engine call of these twins is a SPAWNED engine (DLTESTER_ENGINE_EXE), as in the runners. Scratch folders come from TC4Fx and are deleted at the end of the fixture.</remarks>

interface

type
  /// <summary>Static helpers shared by the t4as4 twins.</summary>
  TT44 = class
  public
    /// <summary>The names of the locals named by `used-before-assignment: Local "x"` findings of a text-mode lint output.</summary>
    /// <param name="pText">The lint output.</param>
    /// <returns>The lower-case names, sorted, without duplicates (the runners' Sort-Object -Unique).</returns>
    class function Reported(const pText: string): TArray<string>;
    /// <summary>Whether a name list holds a name (case-insensitive, as the runners' -contains).</summary>
    /// <param name="pList">The list.</param>
    /// <param name="pName">The name.</param>
    /// <returns>True when present.</returns>
    class function Has(const pList: TArray<string>; const pName: string): Boolean;
    /// <summary>The list as 'a,b,c' for a check detail; '(none)' when empty.</summary>
    /// <param name="pList">The list.</param>
    /// <returns>The joined text.</returns>
    class function Show(const pList: TArray<string>): string;
    /// <summary>1-based line of the first line whose trimmed text equals a needle; -1 when absent.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pNeedle">The trimmed line to find.</param>
    /// <returns>The line or -1.</returns>
    class function LineEq(const pText, pNeedle: string): Integer;
    /// <summary>The lines of a text-mode lint output that name a rule and sit on a source line.</summary>
    /// <param name="pText">The lint output.</param>
    /// <param name="pRule">The rule id (substring of the line).</param>
    /// <param name="pLine">The 1-based source line (matches `:LINE:col `).</param>
    /// <returns>The matching lines.</returns>
    class function RuleAt(const pText, pRule: string; pLine: Integer): TArray<string>;
    /// <summary>Joins lines with ' | ' for a check detail.</summary>
    /// <param name="pLines">The lines.</param>
    /// <returns>The joined text.</returns>
    class function Bar(const pLines: TArray<string>): string;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.RegularExpressions;

class function TT44.Reported(const pText: string): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(pText, 'used-before-assignment: Local "(\w+)"', [roIgnoreCase]) do
    begin
      var N: string:= LowerCase(M.Groups[1].Value);
      if not L.Contains(N) then
        L.Add(N);
    end;
    L.Sort;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

class function TT44.Has(const pList: TArray<string>; const pName: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pName) then
      Exit(True);
end;

class function TT44.Show(const pList: TArray<string>): string;
begin
  Result:= '';
  for var S: string in pList do
    Result:= Result + (if Result = '' then '' else ',') + S;
  if Result = '' then
    Result:= '(none)';
end;

class function TT44.LineEq(const pText, pNeedle: string): Integer;
begin
  Result:= -1;
  var Ls: TArray<string>:= pText.Split([#10]);
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].Trim = pNeedle then
      Exit(I + 1);
end;

class function TT44.RuleAt(const pText, pRule: string; pLine: Integer): TArray<string>;
begin
  Result:= nil;
  var Re: TRegEx:= TRegEx.Create(Format(':%d:\d+\s', [pLine]));
  for var L: string in pText.Split([#10]) do
    if L.Contains(pRule) and Re.IsMatch(L) then
      Result:= Result + [L.Trim];
end;

class function TT44.Bar(const pLines: TArray<string>): string;
begin
  Result:= string.Join(' | ', pLines);
end;

end.
