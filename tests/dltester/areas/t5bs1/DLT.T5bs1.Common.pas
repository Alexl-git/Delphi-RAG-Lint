unit DLT.T5bs1.Common;

/// <summary>Shared helpers of the t5bs1 twins (DTEST5B slice 1, 1.68): marker lines of fixtures, findings filtered by rule and file, a sqlite mutation helper (FireDAC, the engine's own driver) for the runners' DlSqlite calls.</summary>
/// <remarks>Engine calls go through TT3 (DLT.T3s1.Common): every call is a SPAWNED engine (DLTESTER_ENGINE_EXE). Fixtures stay in tests\lint-project\... and are copied into scratch folders (TC4Fx), never indexed in place.</remarks>

interface

uses
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Static helpers shared by the t5bs1 twins.</summary>
  TT5 = class
  public
    /// <summary>Copies the *.pas files (and optionally more by mask) of a repo folder into a scratch subfolder.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pRepoRel">Repo-relative source folder.</param>
    /// <param name="pSub">Subfolder of the scratch folder.</param>
    /// <param name="pMask">File mask (default *.pas).</param>
    class procedure Stage(pFx: TC4Fx; const pRepoRel, pSub: string; const pMask: string = '*.pas');  // dl:ok default-parameter@f7a2 -- REVIEWED 2026-12-07 DTEST5B: test helper; callers are all in this area
    /// <summary>Sorted start lines of the findings of one rule whose file name contains a text.</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pFile">Part of the file name; '' for every file.</param>
    /// <returns>The lines, ascending.</returns>
    class function LinesOf(const pAll: TArray<TTwinFind>; const pRule: string; const pFile: string = ''): TArray<Integer>;  // dl:ok default-parameter@7cf4 -- REVIEWED 2026-12-07 DTEST5B: test helper; callers are all in this area
    /// <summary>The findings of one rule.</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pRule">Rule id.</param>
    /// <returns>The matching findings.</returns>
    class function OfRule(const pAll: TArray<TTwinFind>; const pRule: string): TArray<TTwinFind>;
    /// <summary>Joins integers with commas.</summary>
    /// <param name="pLines">The list.</param>
    /// <returns>The text.</returns>
    class function J(const pLines: TArray<Integer>): string;
    /// <summary>Sorted 1-based lines of a text whose line matches a regular expression.</summary>
    /// <param name="pText">The file text.</param>
    /// <param name="pRegex">The pattern.</param>
    /// <returns>The lines, ascending.</returns>
    class function Marks(const pText, pRegex: string): TArray<Integer>;
    /// <summary>The ONE line holding a literal marker; raises when the count is not one (the runners' LineOf).</summary>
    /// <param name="pText">The file text.</param>
    /// <param name="pNeedle">The literal.</param>
    /// <returns>The 1-based line.</returns>
    class function OneLine(const pText, pNeedle: string): Integer;
    /// <summary>Both lists as sorted sets are equal (as the runners' -join comparison of sorted lists).</summary>
    /// <param name="pA">First list.</param>
    /// <param name="pB">Second list.</param>
    /// <returns>True when equal.</returns>
    class function Same(const pA, pB: TArray<Integer>): Boolean;
    /// <summary>Concatenation of two integer lists, sorted.</summary>
    /// <param name="pA">First list.</param>
    /// <param name="pB">Second list.</param>
    /// <returns>The sorted union (with duplicates).</returns>
    class function Cat(const pA, pB: TArray<Integer>): TArray<Integer>;
    /// <summary>Whether a list holds a value.</summary>
    /// <param name="pL">The list.</param>
    /// <param name="pV">The value.</param>
    /// <returns>True when present.</returns>
    class function Has(const pL: TArray<Integer>; pV: Integer): Boolean;
    /// <summary>Runs statements on a sqlite file (separated by semicolons) through FireDAC.</summary>
    /// <param name="pDb">The DB file (a scratch copy).</param>
    /// <param name="pSql">One or more statements.</param>
    class procedure Exec(const pDb, pSql: string);
    /// <summary>First message of a finding at a line ('' when none or several).</summary>
    /// <param name="pSet">The findings.</param>
    /// <param name="pLine">The line.</param>
    /// <returns>The message.</returns>
    class function MsgAt(const pSet: TArray<TTwinFind>; pLine: Integer): string;
    /// <summary>Whether a text matches a PowerShell -like pattern with * wildcards only (case-insensitive).</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pLike">The pattern.</param>
    /// <returns>True on a match.</returns>
    class function Like(const pText, pLike: string): Boolean;
    /// <summary>Spawns `sql --db --query --json --limit` and maps the positional rows onto the column names (JSON null becomes an empty cell).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <param name="pLimit">Row limit.</param>
    /// <returns>The rows; empty when the output is not JSON.</returns>
    class function SqlN(pFx: TC4Fx; const pDb, pQuery, pLimit: string): TTwinRows;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  System.JSON,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DLT.Paths,
  DLT.T3s1.Common;

class procedure TT5.Stage(pFx: TC4Fx; const pRepoRel, pSub, pMask: string);
begin
  var Src: string:= TDLPaths.Repo(pRepoRel);
  var Dst: string:= pFx.P(pSub);
  ForceDirectories(Dst);  // dl:ok ignored-must-use-result@78b3 -- REVIEWED 2026-12-07 DTEST5B: best-effort scratch cleanup / setup; failure surfaces in the asserting check
  for var F: string in TDirectory.GetFiles(Src, pMask) do
    TFile.Copy(F, TPath.Combine(Dst, ExtractFileName(F)), True);
end;

class function TT5.LinesOf(const pAll: TArray<TTwinFind>; const pRule, pFile: string): TArray<Integer>;
begin
  var L: TList<Integer>:= TList<Integer>.Create;
  try
    for var F: TTwinFind in pAll do
      if (F.Rule = pRule) and ((pFile = '') or F.FileName.ToLower.Contains(pFile.ToLower)) then
        L.Add(F.Line);
    L.Sort;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

class function TT5.OfRule(const pAll: TArray<TTwinFind>; const pRule: string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if F.Rule = pRule then
      Result:= Result + [F];
end;

class function TT5.J(const pLines: TArray<Integer>): string;
begin
  Result:= '';
  for var L: Integer in pLines do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
end;

class function TT5.Marks(const pText, pRegex: string): TArray<Integer>;
begin
  Result:= nil;
  var Ls: TStringList:= TStringList.Create;
  try
    Ls.Text:= pText;
    for var I: Integer:= 0 to Ls.Count - 1 do
      if TRegEx.IsMatch(Ls[I], pRegex) then
        Result:= Result + [I + 1];
  finally
    Ls.Free;
  end;
end;

class function TT5.OneLine(const pText, pNeedle: string): Integer;
begin
  Result:= 0;
  var N: Integer:= 0;
  var Ls: TStringList:= TStringList.Create;
  try
    Ls.Text:= pText;
    for var I: Integer:= 0 to Ls.Count - 1 do
      if Ls[I].Contains(pNeedle) then
      begin
        Inc(N);
        Result:= I + 1;
      end;
  finally
    Ls.Free;
  end;
  if N <> 1 then
    raise EArgumentException.Create('marker ''' + pNeedle + ''' found ' + IntToStr(N) + ' times');
end;

class function TT5.Same(const pA, pB: TArray<Integer>): Boolean;
begin
  Result:= J(pA) = J(pB);
end;

class function TT5.Cat(const pA, pB: TArray<Integer>): TArray<Integer>;
begin
  var L: TList<Integer>:= TList<Integer>.Create;
  try
    L.AddRange(pA);
    L.AddRange(pB);
    L.Sort;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

class function TT5.Has(const pL: TArray<Integer>; pV: Integer): Boolean;
begin
  Result:= False;
  for var X: Integer in pL do
    if X = pV then
      Exit(True);
end;

class procedure TT5.Exec(const pDb, pSql: string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    for var S: string in pSql.Split([';']) do
      if S.Trim <> '' then
        C.ExecSQL(S);
    C.Close;
  finally
    C.Free;
  end;
end;

class function TT5.MsgAt(const pSet: TArray<TTwinFind>; pLine: Integer): string;
begin
  Result:= '';
  var N: Integer:= 0;
  for var F: TTwinFind in pSet do
    if F.Line = pLine then
    begin
      Inc(N);
      Result:= F.Msg;
    end;
  if N <> 1 then
    Result:= '';
end;

class function TT5.Like(const pText, pLike: string): Boolean;
begin
  var Rx: string:= '^' + TRegEx.Escape(pLike).Replace('\*', '.*') + '$';
  Result:= TRegEx.IsMatch(pText, Rx, [roIgnoreCase, roSingleLine]);
end;


class function TT5.SqlN(pFx: TC4Fx; const pDb, pQuery, pLimit: string): TTwinRows;
begin
  Result.Cols:= nil;
  Result.Rows:= nil;
  var Txt: string:= TT3.Go(pFx, ['sql', '--db', pDb, '--json', '--limit', pLimit, '--query', pQuery]).StdOut;  // dl:ok duplicate-code@bb91 -- REVIEWED 2026-12-07 LINT168: twin of a runner script: the repeated block is the runner check shape transcribed 1:1, extracting it would break the map to the runner and couple unrelated twins
  var B: Integer:= Txt.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    if J = nil then
      Exit;
    var Cs: TJSONValue:= J.FindValue('columns');
    if Cs is TJSONArray then
      for var C: TJSONValue in TJSONArray(Cs) do
        Result.Cols:= Result.Cols + [C4Str(C, 'name')];
    var Rs: TJSONValue:= J.FindValue('rows');
    if Rs is TJSONArray then
      for var R: TJSONValue in TJSONArray(Rs) do
      begin
        var Row: TArray<string>:= nil;
        if R is TJSONArray then
          for var V: TJSONValue in TJSONArray(R) do
            Row:= Row + [(if V is TJSONNull then '' else V.Value)];
        Result.Rows:= Result.Rows + [Row];
      end;
  finally
    J.Free;
  end;
end;

end.
