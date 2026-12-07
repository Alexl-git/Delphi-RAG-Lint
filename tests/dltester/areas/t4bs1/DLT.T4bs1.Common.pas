unit DLT.T4bs1.Common;

/// <summary>Shared helpers of the t4bs1 twins (DTEST4B slice 1, 1.68): fixture text of this area, the runners' case-insensitive -match, and the routine-span bucketing two runners use. Engine calls go through TT3 (DLT.T3s1.Common, spawned engines).</summary>
/// <remarks>Fixtures live in tests\dltester\areas\t4bs1\fixtures as *.txt, extracted verbatim from the runners' here-strings (so the line numbers the runners assert stay valid). Scratch folders come from TC4Fx (deleted at the end of the fixture).</remarks>

interface

uses
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Static helpers shared by the t4bs1 twins.</summary>
  TT4 = class  // dl:ok duplicate-global-decl@3421 -- REVIEWED 2026-12-07 DTEST4B: area-local helper class name; every DLTester area keeps its own TTn helper in its own unit, no unit uses both
  public
    /// <summary>PowerShell -match: a case-INSENSITIVE regular expression search.</summary>
    /// <param name="pText">The text searched.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>True when the pattern matches somewhere.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>PowerShell -cmatch: a case-SENSITIVE regular expression search.</summary>
    /// <param name="pText">The text searched.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>True when the pattern matches somewhere.</returns>
    class function RxC(const pText, pPattern: string): Boolean;
    /// <summary>Reads a fixture of this area (tests\dltester\areas\t4bs1\fixtures) as ASCII text.</summary>
    /// <param name="pName">File name inside fixtures.</param>
    /// <returns>The text.</returns>
    /// <remarks>A missing fixture makes the read raise: the test fails, it never passes vacuously.</remarks>
    class function Fix(const pName: string): string;
    /// <summary>Writes a fixture of this area into a scratch folder under a name (CRLF, ASCII).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pFixName">Fixture file name.</param>
    /// <param name="pTarget">Relative target name in the scratch folder.</param>
    class procedure PutFix(pFx: TC4Fx; const pFixName, pTarget: string);
    /// <summary>Findings of one rule whose start line lies in [pLo, pHi].</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pRule">The rule id.</param>
    /// <param name="pLo">First line of the span.</param>
    /// <param name="pHi">Last line of the span.</param>
    /// <returns>The count.</returns>
    class function CountSpan(const pAll: TArray<TTwinFind>; const pRule: string; pLo, pHi: Integer): Integer;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

class function TT4.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT4.RxC(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

class function TT4.Fix(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4bs1\fixtures\' + pName), TEncoding.ASCII);
end;

class procedure TT4.PutFix(pFx: TC4Fx; const pFixName, pTarget: string);
begin
  pFx.Put(pTarget, Fix(pFixName));
end;

class function TT4.CountSpan(const pAll: TArray<TTwinFind>; const pRule: string; pLo, pHi: Integer): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if (F.Rule = pRule) and (F.Line >= pLo) and (F.Line <= pHi) then
      Inc(Result);
end;

end.
