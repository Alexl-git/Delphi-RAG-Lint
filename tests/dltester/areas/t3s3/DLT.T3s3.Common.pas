unit DLT.T3s3.Common;

/// <summary>Shared helpers of the t3s3 twins (DTEST3 slice 3, 1.67): the V163Lib.ps1 of the 1.63 extraction runners (V163-Index, V163-Sql, the DIAG parse-error scan) and the FIRE-marker scan of the 1.64 rule runners. Every engine call is a SPAWNED engine (DLT.T3s1.Common, DLTESTER_ENGINE_EXE).</summary>
/// <remarks>Scratch folders come from TC4Fx (deleted at the end of the fixture / run).</remarks>

interface

uses
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>What V163-Index returns: the copied fixture folder, its DB and log, the exit code and the "Done. Files:" summary line.</summary>
  TT3Idx = record
    /// <summary>The scratch copy of the fixture folder.</summary>
    Dir: string;
    /// <summary>The index DB (beside the copy).</summary>
    Db: string;
    /// <summary>The merged stdout and stderr of the index run.</summary>
    Log: string;
    /// <summary>The last line starting "Done. Files:" ('' when none).</summary>
    Summary: string;
    /// <summary>The exit code of the index run.</summary>
    Rc: Integer;
  end;

  /// <summary>Static helpers shared by the t3s3 twins.</summary>
  TT3s3 = class
  public
    /// <summary>The runners' V163-Index: copies a fixture folder to a fresh sub folder of the scratch folder and spawns `index &lt;copy&gt; --db &lt;copy&gt;.sqlite`.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pFixtureRel">Repo-relative fixture folder.</param>
    /// <param name="pName">Name of the copy (and of its DB, without extension).</param>
    /// <param name="pExtra">Extra index arguments (for example --library-db).</param>
    /// <returns>Copy folder, DB, log, summary line and exit code.</returns>
    class function Idx(pFx: TC4Fx; const pFixtureRel, pName: string; const pExtra: array of string): TT3Idx; overload;
    /// <summary>Idx without extra arguments.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pFixtureRel">Repo-relative fixture folder.</param>
    /// <param name="pName">Name of the copy.</param>
    /// <returns>Copy folder, DB, log, summary line and exit code.</returns>
    class function Idx(pFx: TC4Fx; const pFixtureRel, pName: string): TT3Idx; overload;
    /// <summary>The summary line of an index log: the last line starting "Done. Files:".</summary>
    /// <param name="pLog">The merged index output.</param>
    /// <returns>The line; '' when there is none.</returns>
    class function SummaryOf(const pLog: string): string;
    /// <summary>The runners' V163-Sql: spawns `sql --query --db --json`; a failed query (exit code, no JSON) reads as "not ok", never as an empty answer.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pQuery">The SQL text.</param>
    /// <param name="pOk">True when the query ran (the runners' $script:V163SqlOk).</param>
    /// <returns>The rows with their column names; empty when not ok.</returns>
    class function Q(pFx: TC4Fx; const pDb, pQuery: string; out pOk: Boolean): TTwinRows; overload;
    /// <summary>Q when only the rows matter.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pQuery">The SQL text.</param>
    /// <returns>The rows.</returns>
    class function Q(pFx: TC4Fx; const pDb, pQuery: string): TTwinRows; overload;
    /// <summary>One column of all rows joined (the runners' `($r | % { $_.col }) -join sep`).</summary>
    /// <param name="pRows">The rows.</param>
    /// <param name="pCol">The column.</param>
    /// <param name="pSep">The separator.</param>
    /// <returns>The joined text; '' for no rows.</returns>
    class function Col(const pRows: TTwinRows; const pCol: string; const pSep: string = ','): string;
    /// <summary>Several columns of every row, each row joined by pSep (the runners' "$($_.qn)/$($_.k)/$($_.ln)") and the rows joined by pRowSep.</summary>
    /// <param name="pRows">The rows.</param>
    /// <param name="pCols">The columns of one row text.</param>
    /// <param name="pSep">The separator inside a row.</param>
    /// <param name="pRowSep">The separator between rows.</param>
    /// <returns>The text.</returns>
    class function Cols(const pRows: TTwinRows; const pCols: array of string; const pSep, pRowSep: string): string;
    /// <summary>The runners' `At`: the text of the columns of the ONE row matching a filter, or "rows=N" when the filter matches none or several.</summary>
    /// <param name="pRows">The rows.</param>
    /// <param name="pFilter">Alternating column name and wanted value.</param>
    /// <param name="pCols">The columns to show.</param>
    /// <param name="pSep">The separator of the shown columns.</param>
    /// <returns>The text.</returns>
    class function At(const pRows: TTwinRows; const pFilter, pCols: array of string; const pSep: string = ' '): string;
    /// <summary>The first DIAG line of an index log that reports a parse error in a host file (the runners' `Where-Object { $_ -match 'DIAG:' -and ... 'parse error' }`).</summary>
    /// <param name="pLog">The index log.</param>
    /// <param name="pHost">The host file name.</param>
    /// <returns>The trimmed line; '' when there is none.</returns>
    class function ParseErrorOf(const pLog, pHost: string): string;
    /// <summary>The FIRE lines of a fixture folder for one rule, over *.pas and *.dpr (the runners' Get-Wanted), as "File:line rule".</summary>
    /// <param name="pDir">The folder.</param>
    /// <param name="pRule">The rule id.</param>
    /// <returns>The keys in file name order.</returns>
    class function Wanted(const pDir, pRule: string): TArray<string>;
    /// <summary>The keys of `lint-all --db [--config] [--project] [extra]` findings as "File:line rule" (the runners' Get-Found).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pArgs">The lint-all arguments after the verb.</param>
    /// <returns>The keys in finding order.</returns>
    class function Found(pFx: TC4Fx; const pArgs: array of string): TArray<string>;
    /// <summary>The rows of one rule of `rules --json` (id, category, default_severity, default_enabled).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pRule">The rule id.</param>
    /// <param name="pCount">Number of rows with that id.</param>
    /// <param name="pCategory">Category of the last row.</param>
    /// <param name="pSeverity">Default severity of the last row.</param>
    /// <param name="pEnabled">default_enabled of the last row ('true' / 'false' / '' when absent).</param>
    /// <param name="pRaw">The row as JSON text for a failure detail.</param>
    class procedure CatalogRow(pFx: TC4Fx; const pRule: string; out pCount: Integer; out pCategory, pSeverity, pEnabled, pRaw: string);
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s2.Common;

const
  /// <summary>ISO 8859-1, the code page the FIRE scan reads fixtures with (every byte is a character, so line numbers cannot shift).</summary>
  Latin1CodePage = 28591;

class function TT3s3.SummaryOf(const pLog: string): string;
begin
  Result:= '';
  var Ls: TStringList:= TStringList.Create;
  try
    Ls.Text:= pLog;
    for var I: Integer:= 0 to Ls.Count - 1 do
      if Ls[I].StartsWith('Done. Files:', True) then
        Result:= Ls[I];
  finally
    Ls.Free;
  end;
end;

class function TT3s3.Idx(pFx: TC4Fx; const pFixtureRel, pName: string; const pExtra: array of string): TT3Idx;
begin
  pFx.CopyFixture(pFixtureRel, pName);
  Result.Dir:= pFx.P(pName);
  Result.Db:= pFx.P(pName + '.sqlite');
  var A: TArray<string>:= ['index', Result.Dir, '--db', Result.Db];
  for var S: string in pExtra do
    A:= A + [S];
  var R: TDLProcResult:= TT3.Go(pFx, A);
  Result.Rc:= R.ExitCode;
  Result.Log:= R.Both;
  Result.Summary:= SummaryOf(R.Both);
end;

class function TT3s3.Idx(pFx: TC4Fx; const pFixtureRel, pName: string): TT3Idx;
begin
  Result:= Idx(pFx, pFixtureRel, pName, []);
end;

class function TT3s3.Q(pFx: TC4Fx; const pDb, pQuery: string; out pOk: Boolean): TTwinRows;
begin
  Result.Cols:= nil;
  Result.Rows:= nil;
  pOk:= False;
  var R: TDLProcResult:= TT3.Go(pFx, ['sql', '--query', pQuery, '--db', pDb, '--json']);
  if R.ExitCode <> 0 then
    Exit;
  var J: TJSONValue:= TT3s2.Json(R.StdOut);
  try
    if J = nil then
      Exit;
    pOk:= True;
    var Cs: TJSONValue:= J.FindValue('columns');
    if Cs is TJSONArray then
      for var C: TJSONValue in TJSONArray(Cs) do
        Result.Cols:= Result.Cols + [(if C is TJSONString then C.Value else C4Str(C, 'name'))];  // dl:ok duplicate-code@68a4 -- REVIEWED 2026-12-05 DTEST3: the helper mirrors a sibling helper of ANOTHER area (a lane edits only its own area folder, tests\dltester\README.md, Slicing); sharing it would mean editing that area
    var Rs: TJSONValue:= J.FindValue('rows');
    if Rs is TJSONArray then
      for var Rw: TJSONValue in TJSONArray(Rs) do
      begin
        var Row: TArray<string>:= nil;
        if Rw is TJSONArray then
          for var V: TJSONValue in TJSONArray(Rw) do
            Row:= Row + [(if V is TJSONNull then '' else V.Value)];
        Result.Rows:= Result.Rows + [Row];
      end;
  finally
    J.Free;
  end;
end;

class function TT3s3.Q(pFx: TC4Fx; const pDb, pQuery: string): TTwinRows;
begin
  var Ok: Boolean;
  Result:= Q(pFx, pDb, pQuery, Ok);
end;

class function TT3s3.Col(const pRows: TTwinRows; const pCol, pSep: string): string;
begin
  Result:= '';
  for var I: Integer:= 0 to pRows.Count - 1 do
    Result:= Result + (if I = 0 then '' else pSep) + pRows.Cell(I, pCol);
end;

class function TT3s3.Cols(const pRows: TTwinRows; const pCols: array of string; const pSep, pRowSep: string): string;
begin
  Result:= '';
  for var I: Integer:= 0 to pRows.Count - 1 do
  begin
    var One: string:= '';
    for var C: Integer:= 0 to High(pCols) do
      One:= One + (if C = 0 then '' else pSep) + pRows.Cell(I, pCols[C]);
    Result:= Result + (if I = 0 then '' else pRowSep) + One;
  end;
end;

class function TT3s3.At(const pRows: TTwinRows; const pFilter, pCols: array of string; const pSep: string): string;
begin
  var Hit: TArray<Integer>:= pRows.Idx(pFilter);
  if Length(Hit) <> 1 then
    Exit('rows=' + IntToStr(Length(Hit)));
  Result:= '';
  for var C: Integer:= 0 to High(pCols) do
    Result:= Result + (if C = 0 then '' else pSep) + pRows.Cell(Hit[0], pCols[C]);
end;

class function TT3s3.ParseErrorOf(const pLog, pHost: string): string;
begin
  Result:= '';
  var Ls: TStringList:= TStringList.Create;
  try
    Ls.Text:= pLog;
    for var I: Integer:= 0 to Ls.Count - 1 do
      if ContainsText(Ls[I], 'DIAG:') and ContainsText(Ls[I], pHost) and ContainsText(Ls[I], 'parse error') then
        Exit(Ls[I].Trim);
  finally
    Ls.Free;
  end;
end;

class function TT3s3.Wanted(const pDir, pRule: string): TArray<string>;
begin
  Result:= nil;
  var Files: TArray<string>:= TDirectory.GetFiles(pDir, '*.pas');
  Files:= Files + TDirectory.GetFiles(pDir, '*.dpr');  // dl:ok duplicate-code@e60d -- REVIEWED 2026-12-05 DTEST3: the helper mirrors a sibling helper of ANOTHER area (a lane edits only its own area folder, tests\dltester\README.md, Slicing); sharing it would mean editing that area
  var Rx: TRegEx:= TRegEx.Create('// FIRE ' + TRegEx.Escape(pRule) + '\b', [roIgnoreCase]);
  var Enc: TEncoding:= TEncoding.GetEncoding(Latin1CodePage);
  try
    for var F: string in Files do
    begin
      var Lines: TArray<string>:= TFile.ReadAllLines(F, Enc);
      for var N: Integer:= 0 to High(Lines) do
        if Rx.IsMatch(Lines[N]) then
          Result:= Result + [TPath.GetFileName(F) + ':' + IntToStr(N + 1) + ' ' + pRule];
    end;
  finally
    Enc.Free;
  end;
end;

class function TT3s3.Found(pFx: TC4Fx; const pArgs: array of string): TArray<string>;
begin
  var A: TArray<string>:= ['lint-all'];
  for var S: string in pArgs do
    A:= A + [S];
  Result:= TTwinKit.Keys(TT3.Finds(pFx, A));
end;

class procedure TT3s3.CatalogRow(pFx: TC4Fx; const pRule: string; out pCount: Integer; out pCategory, pSeverity, pEnabled, pRaw: string);
begin
  pCount:= 0;
  pCategory:= '';
  pSeverity:= '';
  pEnabled:= '';
  pRaw:= '';
  var Cat: TJSONValue:= TT3s2.Json(TT3.Go(pFx, ['rules', '--json']).StdOut);
  try
    for var O: TJSONObject in C4Objs(Cat, 'rules') do
      if SameText(C4Str(O, 'id'), pRule) then
      begin
        Inc(pCount);
        pCategory:= C4Str(O, 'category');
        pSeverity:= C4Str(O, 'default_severity');
        pEnabled:= C4Str(O, 'default_enabled');
        pRaw:= O.ToJSON;
      end;
  finally
    Cat.Free;
  end;
end;

end.
