unit DLT.T210psf14.Common;

/// <summary>Shared helpers of the t210psf14 twins (2.1 PS filler lane PSF14): marker lines of a fixture, membership of a line list, the "0 row" reading of the `sql` verb.</summary>
/// <remarks>Static helpers only; no state. Category t210psf14.</remarks>

interface

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T2c4.Common;

type
  /// <summary>A fixture marker was found a number of times other than once.</summary>
  EP14Marker = class(Exception);

  /// <summary>Static helpers shared by the t210psf14 twins.</summary>
  TP14 = class
  public
    /// <summary>1-based line of the single line of a fixture holding the text "// pMarker" (the runner's LineOf).</summary>
    /// <param name="pFile">Fixture path.</param>
    /// <param name="pMarker">Marker word.</param>
    /// <returns>The line.</returns>
    /// <exception cref="EP14Marker">The marker is missing or occurs more than once.</exception>
    class function MarkerLine(const pFile, pMarker: string): Integer;
    /// <summary>True when a line list holds a line.</summary>
    /// <param name="pLines">The lines.</param>
    /// <param name="pLine">The line to look for.</param>
    /// <returns>Membership.</returns>
    class function Has(const pLines: TArray<Integer>; pLine: Integer): Boolean;
    /// <summary>True when the text of a `sql` verb run says "0 row(s)" (the runner's -match '\b0 row').</summary>
    /// <param name="pText">stdout and stderr of the run.</param>
    /// <returns>True for zero rows.</returns>
    class function ZeroRows(const pText: string): Boolean;
    /// <summary>"file:line" of a finding (the runner's Pos).</summary>
    /// <param name="pFind">The finding.</param>
    /// <returns>File name, colon, start line.</returns>
    class function PosOf(const pFind: TTwinFind): string;
    /// <summary>The "file:line" positions of findings, sorted (ordinal).</summary>
    /// <param name="pFinds">The findings.</param>
    /// <returns>The sorted positions.</returns>
    class function Positions(const pFinds: TArray<TTwinFind>): TArray<string>;
    /// <summary>The "file:line" of every line of the *.pas files of a folder that ends in "// pPrefix" or "// pPrefix-X" (the runner's MarkerLines), sorted.</summary>
    /// <param name="pDir">Folder.</param>
    /// <param name="pPrefix">Marker prefix, e.g. TRIGGER-QF.</param>
    /// <returns>The sorted positions.</returns>
    class function Markers(const pDir, pPrefix: string): TArray<string>;
    /// <summary>The findings whose position is pPos.</summary>
    /// <param name="pFinds">The findings.</param>
    /// <param name="pPos">A "file:line" position.</param>
    /// <returns>The matching findings.</returns>
    class function At(const pFinds: TArray<TTwinFind>; const pPos: string): TArray<TTwinFind>;
    /// <summary>Strings joined with a comma (PowerShell -join ',').</summary>
    /// <param name="pItems">The items.</param>
    /// <returns>The joined text.</returns>
    class function Join(const pItems: TArray<string>): string;
    /// <summary>Concatenation of two string lists.</summary>
    /// <param name="pA">First list.</param>
    /// <param name="pB">Second list.</param>
    /// <returns>pA followed by pB.</returns>
    class function Cat(const pA, pB: TArray<string>): TArray<string>;
    /// <summary>Copies the *.pas files of repo folder pRepoRel\pSub into pSub of the scratch folder.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pRepoRel">Repo-relative runner folder.</param>
    /// <param name="pSubs">Sub folders (e.g. src, lib).</param>
    class procedure CopySubs(pFx: TC4Fx; const pRepoRel: string; const pSubs: array of string);
    /// <summary>The findings of one rule of a lint-all over some DBs (the runner's Findings): stderr discarded.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDbs">DB paths, each passed as --db.</param>
    /// <param name="pExtra">Extra arguments after --format json.</param>
    /// <param name="pRule">Rule id the result is filtered to.</param>
    /// <returns>The findings of that rule.</returns>
    class function RuleFinds(pFx: TC4Fx; const pDbs, pExtra: array of string; const pRule: string): TArray<TTwinFind>;
  end;

implementation

uses
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T5bs2.Common;

class function TP14.MarkerLine(const pFile, pMarker: string): Integer;
begin
  var L: TArray<Integer>:= TT5.MarkerLines(pFile, '// ' + pMarker);
  if Length(L) <> 1 then
    raise EP14Marker.CreateFmt('marker ''%s'' found %d times in the fixture', [pMarker, Length(L)]);
  Result:= L[0];
end;

class function TP14.Has(const pLines: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var N: Integer in pLines do
    if N = pLine then
      Exit(True);
end;

class function TP14.ZeroRows(const pText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '\b0 row');
end;

class function TP14.PosOf(const pFind: TTwinFind): string;
begin
  Result:= pFind.FileName + ':' + IntToStr(pFind.Line);
end;

class function TP14.Positions(const pFinds: TArray<TTwinFind>): TArray<string>;
begin
  Result:= nil;
  for var F: TTwinFind in pFinds do
    Result:= Result + [PosOf(F)];
  TArray.Sort<string>(Result, TStringComparer.Ordinal);
end;

class function TP14.Markers(const pDir, pPrefix: string): TArray<string>;
begin
  Result:= nil;
  var Re: TRegEx:= TRegEx.Create('// ' + TRegEx.Escape(pPrefix) + '(-[A-Z0-9-]+)?\s*$', [roIgnoreCase]);
  var Files: TArray<string>:= TDirectory.GetFiles(pDir, '*.pas');
  for var F: string in Files do
  begin
    var Lines: TArray<string>:= TFile.ReadAllLines(F);
    for var I: Integer:= 0 to High(Lines) do
      if Re.IsMatch(Lines[I]) then
        Result:= Result + [ExtractFileName(F) + ':' + IntToStr(I + 1)];
  end;
  TArray.Sort<string>(Result, TStringComparer.Ordinal);
end;

class function TP14.At(const pFinds: TArray<TTwinFind>; const pPos: string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pFinds do
    if PosOf(F) = pPos then
      Result:= Result + [F];
end;

class function TP14.Join(const pItems: TArray<string>): string;
begin
  Result:= string.Join(',', pItems);
end;

class function TP14.Cat(const pA, pB: TArray<string>): TArray<string>;
begin
  Result:= pA + pB;
end;

class procedure TP14.CopySubs(pFx: TC4Fx; const pRepoRel: string; const pSubs: array of string);
begin
  for var S: string in pSubs do
    TT5.CopySrc(pFx, pRepoRel + '\' + S, S);
end;

class function TP14.RuleFinds(pFx: TC4Fx; const pDbs, pExtra: array of string; const pRule: string): TArray<TTwinFind>;
begin
  var A: TArray<string>:= ['lint-all'];
  for var D: string in pDbs do
    A:= A + ['--db', D];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= TT5.OfRule(TT5.Json(pFx, A), pRule);
end;

end.
