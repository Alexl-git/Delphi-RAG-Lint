unit DLB.Checks;

/// <summary>The lists of check names: tests\dltester\checks\<category>.txt says which checks a category runs, so a check that is gone or renamed is seen.</summary>
/// <remarks>A provider test takes its cases from a list in the code; a case that drops out of it is no failure anywhere else (2.6 lost nine that way).
/// The lists are data that changes on purpose only: DLBattery.exe run --update-checks writes them, a reviewer reads the diff. File format: '#' starts
/// a comment; a line is one check; '@Fixture.Test' opens a test with cases, each a line that starts with a TAB. The running number DLTester puts
/// behind a case, ' (07)', is left out: a case added in the middle must not rename the ones after it. Pure functions but for the file names.
/// Not thread-safe.</remarks>

interface

type
  /// <summary>What a run did not have or had too much, compared with a list.</summary>
  TDLBCheckDiff = record
    /// <summary>Listed, but no result: lost or renamed.</summary>
    Lost: TArray<string>;
    /// <summary>A result, but not listed: new or the new name.</summary>
    Unlisted: TArray<string>;
  end;

  /// <summary>Reading, writing and comparing the lists.</summary>
  TDLBChecks = class
  public
    /// <summary>The folder of the lists.</summary>
    /// <param name="pRepo">Repo root.</param>
    /// <returns>tests\dltester\checks below it.</returns>
    class function Dir(const pRepo: string): string; static;
    /// <summary>The list of a category.</summary>
    /// <param name="pDir">Folder of the lists.</param>
    /// <param name="pCategory">DUnitX category.</param>
    /// <returns>Its path; the file need not exist.</returns>
    class function FileOf(const pDir, pCategory: string): string; static;
    /// <summary>The name a check has in a list.</summary>
    /// <param name="pName">Name in the result file.</param>
    /// <returns>pName without the running number ' (07)' at its end.</returns>
    class function Key(const pName: string): string; static;
    /// <summary>Key of each name.</summary>
    /// <param name="pNames">Names in the result file.</param>
    /// <returns>Their keys, same order. Not to be applied twice: a label can itself end in a number, 'one row (22) (07)'.</returns>
    class function Keys(const pNames: TArray<string>): TArray<string>; static;
    /// <summary>The text of a list.</summary>
    /// <param name="pNames">Names in the result file, any order.</param>
    /// <returns>Sorted by code unit, CRLF, a comment head; a name that occurs twice is written twice.</returns>
    class function Format(const pNames: TArray<string>): string; static;
    /// <summary>The checks of a list.</summary>
    /// <param name="pText">File text.</param>
    /// <returns>Keys. A line that is no check, such as a conflict mark of a merge, is one too: no run has it, so it is seen.</returns>
    class function Parse(const pText: string): TArray<string>; static;
    /// <summary>Compares a list with a run.</summary>
    /// <param name="pListed">Keys of the list.</param>
    /// <param name="pRan">Keys of what ran (Keys).</param>
    /// <returns>Both differences, sorted. A name listed twice must run twice.</returns>
    class function Compare(const pListed, pRan: TArray<string>): TDLBCheckDiff; static;
    /// <summary>The checks several lists hold together.</summary>
    /// <param name="pLists">One entry per category.</param>
    /// <returns>Each name as often as the list that has it most often: a test of two categories runs once in one process.</returns>
    class function Union(const pLists: TArray<TArray<string>>): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions;

const
  LISTS_DIR = 'tests\dltester\checks';
  COMMENT = '#';
  GROUP_MARK = '@';
  TAB = #9;
  EOL = #13#10;
  HEAD = '# The checks of one DLTester category. One that is listed here and has no result makes the run red.' + EOL +
    '# Written by DLBattery.exe run --update-checks --categories <category>; read the diff before you commit it.' + EOL;
  { Class.Method, then what tells the cases apart }
  RE_TEST = '^(\w+\.\w+)(\W.*)$';
  RE_NUMBER = ' \(\d{2,}\)$';

{ How often each name occurs. The caller frees the result. }
function Tally(const pNames: TArray<string>): TDictionary<string, Integer>;
begin
  Result:= TDictionary<string, Integer>.Create;
  for var N: string in pNames do
  begin
    var Count: Integer:= 0;
    Result.TryGetValue(N, Count);
    Result.AddOrSetValue(N, Count + 1);
  end;
end;

function Sorted(const pNames: TArray<string>): TArray<string>;
begin
  Result:= Copy(pNames);
  TArray.Sort<string>(Result, TStringComparer.Ordinal);
end;

{ The names pA has more often than pB. }
function Surplus(pA, pB: TDictionary<string, Integer>): TArray<string>;
begin
  Result:= nil;
  for var P: TPair<string, Integer> in pA do
  begin
    var Other: Integer:= 0;
    pB.TryGetValue(P.Key, Other);
    while Other < P.Value do
    begin
      Result:= Result + [P.Key];
      Inc(Other);
    end;
  end;
  Result:= Sorted(Result);
end;

class function TDLBChecks.Dir(const pRepo: string): string;
begin
  Result:= TPath.Combine(pRepo, LISTS_DIR);
end;

class function TDLBChecks.FileOf(const pDir, pCategory: string): string;
begin
  Result:= TPath.Combine(pDir, pCategory + '.txt');
end;

class function TDLBChecks.Key(const pName: string): string;
begin
  Result:= TRegEx.Replace(pName.TrimRight, RE_NUMBER, '');
end;

class function TDLBChecks.Keys(const pNames: TArray<string>): TArray<string>;
begin
  Result:= Copy(pNames);
  for var I: Integer:= 0 to High(Result) do Result[I]:= Key(Result[I]);
end;

class function TDLBChecks.Format(const pNames: TArray<string>): string;
begin
  var Lines: TStringBuilder:= TStringBuilder.Create(HEAD);
  var Re: TRegEx:= TRegEx.Create(RE_TEST);
  try
    var Open: string:= '';
    for var K: string in Sorted(Keys(pNames)) do
    begin
      var M: TMatch:= Re.Match(K);
      if not M.Success then
      begin
        Lines.Append(K).Append(EOL);
        Continue;
      end;
      if M.Groups[1].Value <> Open then
      begin
        Open:= M.Groups[1].Value;
        Lines.Append(GROUP_MARK).Append(Open).Append(EOL);
      end;
      Lines.Append(TAB).Append(M.Groups[2].Value).Append(EOL);
    end;
    Result:= Lines.ToString;
  finally
    Lines.Free;
  end;
end;

class function TDLBChecks.Parse(const pText: string): TArray<string>;
begin
  var Names: TList<string>:= TList<string>.Create;
  try
    var Open: string:= '';
    for var L: string in pText.Replace(#13, '').Split([#10]) do
    begin
      if (L.Trim = '') or L.StartsWith(COMMENT) then Continue;
      if L.StartsWith(GROUP_MARK) then Open:= L.Substring(1)
      else if not L.StartsWith(TAB) then Names.Add(L)
      else Names.Add(Open + L.Substring(1));
    end;
    Result:= Names.ToArray;
  finally
    Names.Free;
  end;
end;

class function TDLBChecks.Compare(const pListed, pRan: TArray<string>): TDLBCheckDiff;
begin
  var Listed: TDictionary<string, Integer>:= Tally(pListed);
  var Ran: TDictionary<string, Integer>:= Tally(pRan);
  try
    Result.Lost:= Surplus(Listed, Ran);
    Result.Unlisted:= Surplus(Ran, Listed);
  finally
    Ran.Free;
    Listed.Free;
  end;
end;

class function TDLBChecks.Union(const pLists: TArray<TArray<string>>): TArray<string>;
begin
  Result:= nil;
  for var L: TArray<string> in pLists do Result:= Result + Compare(L, Result).Lost;
end;

end.