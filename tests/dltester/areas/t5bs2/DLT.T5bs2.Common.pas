unit DLT.T5bs2.Common;

/// <summary>Shared helpers of the t5bs2 twins (DTEST5B slice 2, 1.68): twins of the lint-project runners. Every engine call is a SPAWNED engine (TT3.Go, DLTESTER_ENGINE_EXE); fixtures are read from the runner folders of the repo (TDLPaths.Repo), never copied into the area.</summary>
/// <remarks>Scratch folders come from TC4Fx (deleted when the fixture ends).</remarks>

interface

uses
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Static helpers shared by the t5bs2 twins.</summary>
  TT5 = class
  public
    /// <summary>Copies the *.pas (and *.dpr) files of a repo folder into a sub folder of the scratch folder.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pRepoRel">Repo-relative folder of the runner.</param>
    /// <param name="pSub">Sub folder of the scratch folder (created).</param>
    /// <param name="pDpr">True to copy *.dpr too.</param>
    class procedure CopySrc(pFx: TC4Fx; const pRepoRel, pSub: string; pDpr: Boolean = False);  // dl:ok default-parameter@e43b -- REVIEWED 2026-12-07 LINT168: static helper API of the t5bs2 twins; every caller wants the same default, an overload per default would add routines for no caller
    /// <summary>Runs an engine verb with --format json and parses the findings of stdout (stderr discarded as 2&gt;$null does).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pArgs">Verb and arguments without --format.</param>
    /// <returns>The findings.</returns>
    class function Json(pFx: TC4Fx; const pArgs: array of string): TArray<TTwinFind>;
    /// <summary>Start lines of the findings of one rule, sorted, optionally only files whose name matches a mask.</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pFileLike">File name wildcard (* and ?); empty for every file.</param>
    /// <returns>The sorted lines.</returns>
    class function RuleLines(const pAll: TArray<TTwinFind>; const pRule: string; const pFileLike: string = ''): TArray<Integer>;  // dl:ok default-parameter@fd22 -- REVIEWED 2026-12-07 LINT168: static helper API of the t5bs2 twins; every caller wants the same default, an overload per default would add routines for no caller
    /// <summary>1-based lines of a file whose text contains a marker (Select-String -SimpleMatch).</summary>
    /// <param name="pFile">File path.</param>
    /// <param name="pMarker">Marker text.</param>
    /// <returns>The sorted lines.</returns>
    class function MarkerLines(const pFile, pMarker: string): TArray<Integer>;
    /// <summary>The findings of one rule, optionally only those of one file (name compared case-insensitively).</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pFileName">File name without folder; empty for every file.</param>
    /// <returns>The matching findings in input order.</returns>
    class function OfRule(const pAll: TArray<TTwinFind>; const pRule: string; const pFileName: string = ''): TArray<TTwinFind>;  // dl:ok default-parameter@31b9 -- REVIEWED 2026-12-07 LINT168: static helper API of the t5bs2 twins; every caller wants the same default, an overload per default would add routines for no caller
    /// <summary>How many findings start on a line, optionally only in one file.</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pLine">1-based line.</param>
    /// <param name="pFileName">File name without folder; empty for every file.</param>
    /// <returns>The count.</returns>
    class function CountAt(const pAll: TArray<TTwinFind>; pLine: Integer; const pFileName: string = ''): Integer;  // dl:ok default-parameter@95c0 -- REVIEWED 2026-12-07 LINT168: static helper API of the t5bs2 twins; every caller wants the same default, an overload per default would add routines for no caller
    /// <summary>How many findings carry a message matching a wildcard mask (PowerShell -like, case-insensitive).</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pMask">The mask (* and ?).</param>
    /// <returns>The count.</returns>
    class function CountLike(const pAll: TArray<TTwinFind>; const pMask: string): Integer;
    /// <summary>1-based lines of a file that match a regular expression, case-insensitive (PowerShell -match / Select-String).</summary>
    /// <param name="pFile">File path.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>The lines in file order.</returns>
    class function RegexLines(const pFile, pPattern: string): TArray<Integer>;
    /// <summary>The single line of a "// marker" comment.</summary>    /// <param name="pFile">File path.</param>
    /// <param name="pMarker">Marker text after the slashes.</param>
    /// <returns>The line.</returns>
    /// <exception cref="EArgumentException">The marker is not found exactly once (the runner's LineOf throws).</exception>
    class function LineOf(const pFile, pMarker: string): Integer;
    /// <summary>The lines as 'a,b,c'.</summary>
    /// <param name="pLines">The list.</param>
    /// <returns>The joined text.</returns>
    class function Show(const pLines: TArray<Integer>): string;
    /// <summary>Sorts a list of lines.</summary>
    /// <param name="pLines">The list.</param>
    /// <returns>The sorted copy.</returns>
    class function Sorted(const pLines: TArray<Integer>): TArray<Integer>;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Masks,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common;

class procedure TT5.CopySrc(pFx: TC4Fx; const pRepoRel, pSub: string; pDpr: Boolean);  // dl:ok boolean-flag-parameter@5634 -- REVIEWED 2026-12-07 LINT168: static helper API of the t5bs2 twins: the flag only picks the project file extension of the copied runner fixture, a split would duplicate the copy routine
begin
  var Dest: string:= pFx.P(pSub);
  TDirectory.CreateDirectory(Dest);
  var Src: string:= TDLPaths.Repo(pRepoRel);
  for var F: string in TDirectory.GetFiles(Src) do
    if SameText(ExtractFileExt(F), '.pas') or (pDpr and SameText(ExtractFileExt(F), '.dpr')) then
      TFile.Copy(F, TPath.Combine(Dest, ExtractFileName(F)), True);
end;

class function TT5.Json(pFx: TC4Fx; const pArgs: array of string): TArray<TTwinFind>;
begin
  var A: TArray<string>:= nil;
  for var S: string in pArgs do
    A:= A + [S];
  A:= A + ['--format', 'json'];
  Result:= TTwinKit.FindsOf(TT3.Go(pFx, A).StdOut);
end;

class function TT5.RuleLines(const pAll: TArray<TTwinFind>; const pRule, pFileLike: string): TArray<Integer>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if (F.Rule = pRule) and ((pFileLike = '') or MatchesMask(F.FileName, pFileLike)) then
      Result:= Result + [F.Line];
  Result:= Sorted(Result);
end;

class function TT5.MarkerLines(const pFile, pMarker: string): TArray<Integer>;
begin
  Result:= nil;
  var Ls: TArray<string>:= TFile.ReadAllLines(pFile, TEncoding.ASCII);
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].Contains(pMarker) then
      Result:= Result + [I + 1];
end;

class function TT5.OfRule(const pAll: TArray<TTwinFind>; const pRule, pFileName: string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if (F.Rule = pRule) and ((pFileName = '') or SameText(F.FileName, pFileName)) then
      Result:= Result + [F];
end;

class function TT5.CountAt(const pAll: TArray<TTwinFind>; pLine: Integer; const pFileName: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if (F.Line = pLine) and ((pFileName = '') or SameText(F.FileName, pFileName)) then
      Inc(Result);
end;

class function TT5.CountLike(const pAll: TArray<TTwinFind>; const pMask: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if MatchesMask(F.Msg, pMask) then
      Inc(Result);
end;

class function TT5.RegexLines(const pFile, pPattern: string): TArray<Integer>;
begin
  Result:= nil;
  var Ls: TArray<string>:= TFile.ReadAllLines(pFile, TEncoding.ASCII);
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], pPattern, [roIgnoreCase]) then
      Result:= Result + [I + 1];
end;

class function TT5.LineOf(const pFile, pMarker: string): Integer;
begin
  var M: TArray<Integer>:= MarkerLines(pFile, '// ' + pMarker);
  if Length(M) <> 1 then
    raise EArgumentException.CreateFmt('marker ''%s'' found %d times', [pMarker, Length(M)]);
  Result:= M[0];
end;

class function TT5.Show(const pLines: TArray<Integer>): string;
begin
  Result:= TT3.Show(pLines);
end;

class function TT5.Sorted(const pLines: TArray<Integer>): TArray<Integer>;
begin
  Result:= Copy(pLines);
  TArray.Sort<Integer>(Result);
end;

end.
