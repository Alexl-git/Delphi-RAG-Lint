unit DLT.T210c212.Common;

/// <summary>Shared helpers of the t210c212 twins (2.1 lane R12: lint-project runners ref-type-rules, ui-thread-typed, quit-from-thread): fixture marker lines as "file:line" keys, findings of one rule as keys, sorted-set text.</summary>
/// <remarks>Engine calls go through TT3 (DLT.T3s1.Common). Fixtures stay in tests\lint-project\... and are copied into scratch folders (TC4Fx).</remarks>

interface

uses
  DLT.TwinKit;

type
  /// <summary>Static helpers shared by the t210c212 twins.</summary>
  TT212 = class
  public
    /// <summary>The sorted "file:line" keys of every line of the *.pas files of a folder that matches a regular expression (case-insensitive, as Select-String).</summary>
    /// <param name="pDir">Folder.</param>
    /// <param name="pRegex">Line pattern.</param>
    /// <returns>The sorted keys.</returns>
    class function Marks(const pDir, pRegex: string): TArray<string>;
    /// <summary>The key "file:line" of a finding.</summary>
    /// <param name="pFind">The finding.</param>
    /// <returns>The key.</returns>
    class function KeyOf(const pFind: TTwinFind): string;
    /// <summary>The sorted keys of the findings of one rule (optionally only files whose name contains a text).</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pFile">Part of the file name; '' for all files.</param>
    /// <returns>The sorted keys.</returns>
    class function Keys(const pAll: TArray<TTwinFind>; const pRule, pFile: string): TArray<string>;
    /// <summary>Joins sorted keys with a comma.</summary>
    /// <param name="pKeys">The keys.</param>
    /// <returns>The text.</returns>
    class function J(const pKeys: TArray<string>): string;
    /// <summary>The findings of one rule.</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pRule">Rule id.</param>
    /// <returns>The matches.</returns>
    class function OfRule(const pAll: TArray<TTwinFind>; const pRule: string): TArray<TTwinFind>;
    /// <summary>The findings of one rule at the first (sorted) marker of a prefix.</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pKey">The "file:line" key.</param>
    /// <returns>The findings at that key.</returns>
    class function AtKey(const pAll: TArray<TTwinFind>; const pKey: string): TArray<TTwinFind>;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions;

class function TT212.Marks(const pDir, pRegex: string): TArray<string>;
begin
  var Rx: TRegEx:= TRegEx.Create(pRegex, [roIgnoreCase]);
  var L: TList<string>:= TList<string>.Create;
  try
    for var F: string in TDirectory.GetFiles(pDir, '*.pas') do
    begin
      var Lines: TArray<string>:= TFile.ReadAllLines(F, TEncoding.ASCII);
      for var I: Integer:= 0 to High(Lines) do
        if Rx.IsMatch(Lines[I]) then
          L.Add(ExtractFileName(F) + ':' + IntToStr(I + 1));
    end;
    L.Sort;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

class function TT212.KeyOf(const pFind: TTwinFind): string;
begin
  Result:= pFind.FileName + ':' + IntToStr(pFind.Line);
end;

class function TT212.Keys(const pAll: TArray<TTwinFind>; const pRule, pFile: string): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var F: TTwinFind in pAll do
      if (F.Rule = pRule) and ((pFile = '') or F.FileName.ToLower.Contains(pFile.ToLower)) then
        L.Add(KeyOf(F));
    L.Sort;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

class function TT212.J(const pKeys: TArray<string>): string;
begin
  Result:= string.Join(',', pKeys);
end;

class function TT212.OfRule(const pAll: TArray<TTwinFind>; const pRule: string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if F.Rule = pRule then
      Result:= Result + [F];
end;

class function TT212.AtKey(const pAll: TArray<TTwinFind>; const pKey: string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if KeyOf(F) = pKey then
      Result:= Result + [F];
end;

end.
