unit DLT.T4e3.GoldenDrift;

/// <summary>The known-drift exception file of the golden tests and the comparison against it.</summary>
/// <remarks>File format (tests\fieldrepo\<name>-golden-known-drift.txt), ASCII, one entry per line: `# comment`, `key reason` or `@kind key reason`.
/// The reason is required, a key may occur once per kind, keys compare case-insensitively. A difference that is not listed fails; a listed
/// one that no longer happens fails too (delete the line). Stateless.</remarks>

interface

type
  /// <summary>Reads and applies a known-drift file.</summary>
  TT4e3GoldenDrift = class
  public
    /// <summary>The upper-cased keys of one kind.</summary>
    /// <param name="pFile">The known-drift file.</param>
    /// <param name="pKind">Kind in lower case; '' = the entries without one.</param>
    /// <param name="pErrors">Number of malformed lines: unreadable, without a reason, or a key given twice.</param>
    /// <returns>The keys in file order.</returns>
    class function Keys(const pFile, pKind: string; out pErrors: Integer): TArray<string>; static;
    /// <summary>Whether the drift that happened is exactly the drift that is listed.</summary>
    /// <param name="pListed">Keys of the file.</param>
    /// <param name="pActual">Keys that differ now.</param>
    /// <param name="pNew">Differences that are not listed, each after a blank.</param>
    /// <param name="pStale">Listed ones that no longer happen, each after a blank.</param>
    /// <returns>True when both are empty.</returns>
    class function Same(const pListed, pActual: TArray<string>; out pNew, pStale: string): Boolean; static;
    /// <summary>Positive control, run before a golden is trusted: both failure directions and every malformed line are seen.</summary>
    /// <param name="pWork">Scratch folder for the planted file.</param>
    /// <returns>True when the comparison fails where it must and passes where it must.</returns>
    class function ControlOk(const pWork: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections;

class function TT4e3GoldenDrift.Keys(const pFile, pKind: string; out pErrors: Integer): TArray<string>;
const
  REASON_GROUP = 3;
begin
  pErrors:= 0;
  Result:= [];
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var Line: string in TFile.ReadAllLines(pFile) do  // dl:ok multiple-loop-jumps@060a -- REVIEWED 2026-12-24 SELFLZ26: line filter: the lines or parts to pass over are skipped one after the other
    begin
      if TRegEx.IsMatch(Line, '^\s*(#|$)') then  // dl:ok regex-created-in-loop@f6f9 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
        Continue;
      var M: TMatch:= TRegEx.Match(Line, '^(?:@(?<kind>\w+)\s+)?(?<key>\S+)(?:\s+(?<reason>\S.*?))?\s*$');  // dl:ok regex-created-in-loop@a7a3 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
      if not M.Success then
      begin
        Inc(pErrors);
        Continue;
      end;
      var Kind: string:= M.Groups['kind'].Value.ToLower;
      var Key: string:= M.Groups['key'].Value.ToUpper;
      // a group that took part in no match is not in the list, so its name raises
      if M.Groups.Count <= REASON_GROUP then
      begin
        Inc(pErrors);
        Continue;
      end;
      if Seen.ContainsKey(Kind + '|' + Key) then
      begin
        Inc(pErrors);
        Continue;
      end;
      Seen.Add(Kind + '|' + Key, True);
      if Kind = pKind then
        Result:= Result + [Key];
    end;
  finally
    Seen.Free;
  end;
end;

class function TT4e3GoldenDrift.Same(const pListed, pActual: TArray<string>; out pNew, pStale: string): Boolean;
begin
  pNew:= '';
  pStale:= '';
  var L: TList<string>:= TList<string>.Create;
  var A: TList<string>:= TList<string>.Create;
  try
    for var S: string in pListed do
      L.Add(S.ToUpper);
    for var S: string in pActual do
      A.Add(S.ToUpper);
    for var S: string in A do
      if not L.Contains(S) then
        pNew:= pNew + ' ' + S;  // dl:ok concat-in-loop@c98b -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: builds a short fixture or diagnostic string from a handful of items
    for var S: string in L do
      if not A.Contains(S) then
        pStale:= pStale + ' ' + S;  // dl:ok concat-in-loop@3d38 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: builds a short fixture or diagnostic string from a handful of items
  finally
    A.Free;
    L.Free;
  end;
  Result:= (pNew = '') and (pStale = '');
end;

class function TT4e3GoldenDrift.ControlOk(const pWork: string): Boolean;
const
  PLANTED = '# c'#13#10'u1 why'#13#10'@region 2 the change'#13#10'bad'#13#10'u1 again'#13#10;
  BAD_LINES = 2;
begin
  var N, S: string;
  Result:= Same(['a', 'B'], ['A', 'b'], N, S);
  Result:= not Same(['A'], ['A', 'X'], N, S) and (N = ' X') and (S = '') and Result;
  Result:= not Same(['A', 'Y'], ['A'], N, S) and (N = '') and (S = ' Y') and Result;
  var F: string:= TPath.Combine(pWork, 'golden-drift-control.txt');
  TFile.WriteAllText(F, PLANTED, TEncoding.ASCII);
  try
    var Errs: Integer;
    Result:= (string.Join(',', Keys(F, '', Errs)) = 'U1') and (Errs = BAD_LINES) and Result;
    Result:= (string.Join(',', Keys(F, 'region', Errs)) = '2') and Result;
  finally
    TFile.Delete(F);
  end;
end;

end.