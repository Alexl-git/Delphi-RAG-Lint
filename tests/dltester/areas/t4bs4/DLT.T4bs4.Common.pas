unit DLT.T4bs4.Common;

/// <summary>Shared helpers of the t4bs4 twins (DTEST4B slice 4, 1.68): finding JSON with severity and apply flags, top-level-only fixture copies, byte comparison, the runners' case-insensitive -match and fixture text of this area. Engine calls go through TT3 (DLT.T3s1.Common, spawned engines).</summary>
/// <remarks>Fixtures of this area live in tests\dltester\areas\t4bs4\fixtures as *.txt. Scratch folders come from TC4Fx (deleted at the end of the fixture).</remarks>

interface

uses
  System.SysUtils,
  DLT.T2c4.Common;

type
  /// <summary>One finding row of a lint / lint-all --json run.</summary>
  TS4Find = record
    /// <summary>Rule id.</summary>
    Rule: string;
    /// <summary>Full file path.</summary>
    FilePath: string;
    /// <summary>First line.</summary>
    Line: Integer;
    /// <summary>Severity text.</summary>
    Severity: string;
    /// <summary>Message text.</summary>
    Msg: string;
    /// <summary>The row's applied flag (fix runs).</summary>
    Applied: Boolean;
    /// <summary>The row's declined flag (fix runs).</summary>
    Declined: Boolean;
  end;

  /// <summary>Static helpers shared by the t4bs4 twins.</summary>
  TT4s = class
  public
    /// <summary>PowerShell -match: a case-INSENSITIVE regular expression search.</summary>
    /// <param name="pText">The text searched.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>True when the pattern matches somewhere.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>Reads a fixture of this area as ASCII text.</summary>
    /// <param name="pName">File name inside fixtures.</param>
    /// <returns>The text.</returns>
    /// <remarks>A missing fixture raises: the test fails, never passes vacuously.</remarks>
    class function Fix(const pName: string): string;
    /// <summary>Parses the bare finding array of a --json run from its first bracket on.</summary>
    /// <param name="pText">Process stdout.</param>
    /// <param name="pRule">Only rows of this rule ('' keeps every row).</param>
    /// <returns>The rows (unparsable output gives none).</returns>
    class function Parse(const pText, pRule: string): TArray<TS4Find>;
    /// <summary>Spawns lint-all --json and returns the findings of one rule.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pRule">The rule id.</param>
    /// <param name="pWithRule">False: no --rule flag (the run an OFF-by-default rule cannot opt into).</param>
    /// <param name="pExtra">Arguments appended after --json.</param>
    /// <returns>The rows of pRule.</returns>
    class function LintAll(pFx: TC4Fx; const pDb, pRule: string; pWithRule: Boolean; const pExtra: array of string): TArray<TS4Find>;
    /// <summary>Rows of one file name (no folder), case-insensitive.</summary>
    /// <param name="pAll">The rows.</param>
    /// <param name="pName">File name.</param>
    /// <returns>The matches.</returns>
    class function InFile(const pAll: TArray<TS4Find>; const pName: string): TArray<TS4Find>;
    /// <summary>Rows whose file name matches a regular expression.</summary>
    /// <param name="pAll">The rows.</param>
    /// <param name="pPattern">Pattern against the full path.</param>
    /// <returns>The matches.</returns>
    class function FileMatch(const pAll: TArray<TS4Find>; const pPattern: string): TArray<TS4Find>;
    /// <summary>Copies the top-level FILES of a repo folder (not its sub-folders) into a scratch sub-folder.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pRepoRel">Repo-relative source folder.</param>
    /// <param name="pSub">Scratch sub-folder (created).</param>
    class procedure CopyTop(pFx: TC4Fx; const pRepoRel, pSub: string);
    /// <summary>Byte-for-byte equality of two files.</summary>
    /// <param name="pA">First path.</param>
    /// <param name="pB">Second path.</param>
    /// <returns>True when both exist and are identical.</returns>
    class function SameBytes(const pA, pB: string): Boolean;
    /// <summary>Absolute path of a repo-relative file.</summary>
    /// <param name="pRel">Repo-relative path.</param>
    /// <returns>The absolute path.</returns>
    class function Repo(const pRel: string): string;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common;

class function TT4s.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT4s.Fix(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4bs4\fixtures\' + pName), TEncoding.ASCII);
end;

class function TT4s.Parse(const pText, pRule: string): TArray<TS4Find>;
begin
  Result:= nil;
  var B: Integer:= pText.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(B));
  try
    if J is not TJSONArray then
      Exit;
    for var E: TJSONValue in TJSONArray(J) do
      if (pRule = '') or (E.GetValue<string>('rule', '') = pRule) then
      begin
        var F: TS4Find;
        F.Rule:= E.GetValue<string>('rule', '');
        F.FilePath:= E.GetValue<string>('file_path', E.GetValue<string>('file', ''));
        F.Line:= E.GetValue<Integer>('start_line', -1);
        F.Severity:= E.GetValue<string>('severity', '');
        F.Msg:= E.GetValue<string>('message', '');
        F.Applied:= E.GetValue<Boolean>('applied', False);
        F.Declined:= E.GetValue<Boolean>('declined', False);
        Result:= Result + [F];
      end;
  finally
    J.Free;
  end;
end;

class function TT4s.LintAll(pFx: TC4Fx; const pDb, pRule: string; pWithRule: Boolean; const pExtra: array of string): TArray<TS4Find>;  // dl:ok boolean-flag-parameter@93ee -- REVIEWED 2026-12-06 DTEST4B: helper mirrors the runner switch (-AllRules / plus-minus marker); a split adds nothing
begin
  var A: TArray<string>:= ['lint-all', '--db', pDb];
  if pWithRule then
    A:= A + ['--rule', pRule];
  A:= A + ['--json'];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= Parse(TT3.Go(pFx, A).StdOut, pRule);
end;

class function TT4s.InFile(const pAll: TArray<TS4Find>; const pName: string): TArray<TS4Find>;
begin
  Result:= nil;
  for var F: TS4Find in pAll do
    if SameText(TPath.GetFileName(F.FilePath), pName) then
      Result:= Result + [F];
end;

class function TT4s.FileMatch(const pAll: TArray<TS4Find>; const pPattern: string): TArray<TS4Find>;
begin
  Result:= nil;
  for var F: TS4Find in pAll do
    if Rx(F.FilePath, pPattern) then
      Result:= Result + [F];
end;

class procedure TT4s.CopyTop(pFx: TC4Fx; const pRepoRel, pSub: string);
begin
  TDirectory.CreateDirectory(pFx.P(pSub));
  for var Src: string in TDirectory.GetFiles(TDLPaths.Repo(pRepoRel)) do
    TFile.Copy(Src, TPath.Combine(pFx.P(pSub), TPath.GetFileName(Src)), True);
end;

class function TT4s.SameBytes(const pA, pB: string): Boolean;
begin
  Result:= TFile.Exists(pA) and TFile.Exists(pB);
  if Result then
  begin
    var X: TBytes:= TFile.ReadAllBytes(pA);
    var Y: TBytes:= TFile.ReadAllBytes(pB);
    Result:= (Length(X) = Length(Y)) and ((Length(X) = 0) or CompareMem(@X[0], @Y[0], Length(X)));
  end;
end;

class function TT4s.Repo(const pRel: string): string;
begin
  Result:= TDLPaths.Repo(pRel);
end;

end.
