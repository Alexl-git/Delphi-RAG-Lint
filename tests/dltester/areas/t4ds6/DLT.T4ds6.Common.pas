unit DLT.T4ds6.Common;

/// <summary>Shared helpers of the t4ds6 twins (DTEST4D slice 6, 1.69): the usages / library-binding / lint-rule runners of the 1.51-1.52 waves. Every engine call is a SPAWNED engine.</summary>
/// <remarks>Builds on DLT.T3s1.Common (TT3: spawned engine, hermetic copy, sql rows) and DLT.T2c4.Common (TC4Fx scratch folder, TC4Rec recorder). Fixtures: files under areas\t4ds6\fixtures, or the runners' own fixture folders under tests\ (copied into the scratch folder). No dcc, no real DB.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.TwinKit,
  DLT.T2c4.Common;

type
  /// <summary>Raised when a twin fixture cannot be built (the runners' FATAL).</summary>
  ET46Fixture = class(Exception);

  /// <summary>The three index DBs of the v1511-RES fixture (the runners' Build-ResFixture).</summary>
  TT46Res = record
    /// <summary>The library-only index.</summary>
    Lib: string;
    /// <summary>The project index bound to the library store.</summary>
    Proj: string;
    /// <summary>The same sources indexed with NO library store (positive control).</summary>
    NoLib: string;
    /// <summary>stdout and stderr of the project index run.</summary>
    Log: string;
  end;

  /// <summary>Static helpers shared by the t4ds6 twins.</summary>
  TT46 = class
  public
    /// <summary>Reads a fixture of this area (tests\dltester\areas\t4ds6\fixtures\&lt;pName&gt;) as ASCII text.</summary>
    /// <param name="pName">Path below fixtures.</param>
    /// <returns>The text.</returns>
    class function Fix(const pName: string): string;
    /// <summary>Parses the JSON object of an engine answer (first brace to last brace).</summary>
    /// <param name="pText">The engine output.</param>
    /// <returns>The parsed value (owned by this unit, freed at unit finalization); nil when none.</returns>
    class function Parse(const pText: string): TJSONValue;
    /// <summary>Spawns `index &lt;pPath&gt; --db &lt;pDb&gt;` in the scratch folder.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pPath">Folder (empty = the scratch folder).</param>
    /// <param name="pDb">DB path (empty = fx.sqlite).</param>
    /// <returns>The engine exit code.</returns>
    class function Ix(pFx: TC4Fx; const pPath: string = ''; const pDb: string = ''): Integer;  // dl:ok default-parameter@52fa -- REVIEWED 2026-12-06 DTEST4D: test helper called only by the t4ds6 twins; the defaults mirror the optional arguments of the runner step it replaces
    /// <summary>Like Ix, but raises when the index run fails (the runners' FATAL exit 2 on a fixture that did not index).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pPath">Folder (empty = the scratch folder).</param>
    /// <param name="pDb">DB path (empty = fx.sqlite).</param>
    /// <exception cref="ET46Fixture">The engine exit code was not 0.</exception>
    class procedure IxMust(pFx: TC4Fx; const pPath: string = ''; const pDb: string = '');  // dl:ok default-parameter@1280 -- REVIEWED 2026-12-06 DTEST4D: test helper called only by the t4ds6 twins; the defaults mirror the optional arguments of the runner step it replaces
    /// <summary>Spawns `usages --name N --db D` with extra arguments (stdout only, as the runners' 2&gt;$null) and parses the JSON.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pName">Symbol name.</param>
    /// <param name="pDb">DB path.</param>
    /// <param name="pExtra">Extra arguments (e.g. --format json, --rw --json).</param>
    /// <returns>The document; nil when the answer holds no JSON object.</returns>
    class function Usages(pFx: TC4Fx; const pName, pDb: string; const pExtra: array of string): TJSONValue;
    /// <summary>Number of elements of a JSON array (0 for nil or a non-array).</summary>
    /// <param name="pArr">The member.</param>
    /// <returns>The count.</returns>
    class function Cnt(pArr: TJSONValue): Integer;
    /// <summary>Whether a usages row array holds a row of one file at one line.</summary>
    /// <param name="pArr">The row array (reads, writes, calls).</param>
    /// <param name="pFile">File leaf name.</param>
    /// <param name="pLine">The line.</param>
    /// <returns>True when a row matches.</returns>
    class function RowAt(pArr: TJSONValue; const pFile: string; pLine: Integer): Boolean;
    /// <summary>Builds the v1511-RES fixture: library index, project index bound to it, and the no-library control index.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <returns>The DB paths and the project index log.</returns>
    class function BuildRes(pFx: TC4Fx): TT46Res;
    /// <summary>The refs rows of an index (the runners' Get-ResRefs): encl, file, kind, name, recv, target, xkind, sid, line.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">Index DB.</param>
    /// <returns>The rows.</returns>
    class function ResRefs(pFx: TC4Fx; const pDb: string): TTwinRows;
    /// <summary>Row numbers of refs rows matching file leaf, enclosing routine, kind, name and receiver; a * matches anything.</summary>
    /// <param name="pRows">The rows of ResRefs.</param>
    /// <param name="pFile">File leaf or *.</param>
    /// <param name="pEncl">Enclosing routine or *.</param>
    /// <param name="pKind">Ref kind or *.</param>
    /// <param name="pName">Ref name or *.</param>
    /// <param name="pRecv">Receiver text or *.</param>
    /// <returns>The 0-based row numbers.</returns>
    class function ResSel(const pRows: TTwinRows; const pFile, pEncl, pKind, pName: string; const pRecv: string = '*'): TArray<Integer>;  // dl:ok default-parameter@11cb -- REVIEWED 2026-12-06 DTEST4D: test helper called only by the t4ds6 twins; the defaults mirror the optional arguments of the runner step it replaces
    /// <summary>The ONE refs row of a selection, or -1 when it matches none or several (the runners' Find-ResRef).</summary>
    /// <param name="pRows">The rows of ResRefs.</param>
    /// <param name="pFile">File leaf.</param>
    /// <param name="pEncl">Enclosing routine.</param>
    /// <param name="pKind">Ref kind.</param>
    /// <param name="pName">Ref name.</param>
    /// <param name="pRecv">Receiver text or *.</param>
    /// <returns>The row number or -1.</returns>
    class function ResOne(const pRows: TTwinRows; const pFile, pEncl, pKind, pName: string; const pRecv: string = '*'): Integer;  // dl:ok default-parameter@bb53 -- REVIEWED 2026-12-06 DTEST4D: test helper called only by the t4ds6 twins; the defaults mirror the optional arguments of the runner step it replaces
    /// <summary>Whether a row of ResRefs carries a given external target.</summary>
    /// <param name="pRows">The rows.</param>
    /// <param name="pRow">The row (-1 = none: False).</param>
    /// <param name="pTarget">Wanted external target.</param>
    /// <returns>True when the row exists and its target equals pTarget.</returns>
    class function Tgt(const pRows: TTwinRows; pRow: Integer; const pTarget: string): Boolean;
  end;

implementation

uses
  System.IOUtils,
  System.Generics.Collections,
  DLT.Paths,
  DLT.T3s1.Common;

var
  GDocs: TObjectList<TJSONValue>;

class function TT46.Fix(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4ds6\fixtures\' + pName), TEncoding.ASCII);
end;

class function TT46.Parse(const pText: string): TJSONValue;
begin
  Result:= nil;
  var A: Integer:= pText.IndexOf('{');
  var B: Integer:= pText.LastIndexOf('}');
  if (A >= 0) and (B > A) then
    Result:= TJSONObject.ParseJSONValue(pText.Substring(A, B - A + 1));
  if Result <> nil then
  begin
    if GDocs = nil then
      GDocs:= TObjectList<TJSONValue>.Create(True);
    GDocs.Add(Result);
  end;
end;

class function TT46.Ix(pFx: TC4Fx; const pPath, pDb: string): Integer;
begin
  Result:= TT3.Go(pFx, ['index', (if pPath = '' then pFx.Work else pPath), '--db', (if pDb = '' then pFx.Db else pDb)]).ExitCode;
end;

class procedure TT46.IxMust(pFx: TC4Fx; const pPath, pDb: string);
begin
  var C: Integer:= Ix(pFx, pPath, pDb);
  if C <> 0 then
    raise ET46Fixture.CreateFmt('fixture index failed (exit %d)', [C]);
end;

class function TT46.Usages(pFx: TC4Fx; const pName, pDb: string; const pExtra: array of string): TJSONValue;
begin
  var A: TArray<string>:= ['usages', '--name', pName, '--db', pDb];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= Parse(TT3.Go(pFx, A).StdOut);
end;

class function TT46.Cnt(pArr: TJSONValue): Integer;
begin
  Result:= (if pArr is TJSONArray then TJSONArray(pArr).Count else 0);
end;

class function TT46.RowAt(pArr: TJSONValue; const pFile: string; pLine: Integer): Boolean;
begin
  Result:= False;
  if pArr is TJSONArray then
    for var V: TJSONValue in TJSONArray(pArr) do
      if C4Str(V, 'file').Replace('/', '\').EndsWith('\' + pFile, True) and (C4Int(V, 'line') = pLine) then
        Exit(True);
end;

class function TT46.BuildRes(pFx: TC4Fx): TT46Res;
begin
  pFx.CopyFixture('tests\autotest\fixtures\v1511-RES\lib', 'lib');
  pFx.CopyFixture('tests\autotest\fixtures\v1511-RES\proj', 'code');
  pFx.CopyFixture('tests\autotest\fixtures\v1511-RES\prog', 'code');
  Result.Lib:= pFx.P('lib.sqlite');
  Result.Proj:= pFx.P('proj.sqlite');
  Result.NoLib:= pFx.P('nolib.sqlite');
  TT3.Go(pFx, ['index', pFx.P('lib'), '--db', Result.Lib]);
  Result.Log:= TT3.Go(pFx, ['index', pFx.P('code'), '--db', Result.Proj, '--library-db', Result.Lib]).Both;
  TT3.Go(pFx, ['index', pFx.P('code'), '--db', Result.NoLib]);
end;

class function TT46.ResRefs(pFx: TC4Fx; const pDb: string): TTwinRows;
begin
  Result:= TT3.Sql(pFx, pDb, 'select coalesce(s.name, '''') as encl, f.path as path, r.kind as kind, r.name_text as name, ' +
    'coalesce(r.receiver_text, '''') as recv, coalesce(r.external_target, '''') as target, coalesce(r.external_kind, '''') as xkind, ' +
    'coalesce(r.symbol_id, 0) as sid, r.start_line as line ' +
    'from refs r join files f on f.id = r.file_id left join symbols s on s.id = r.enclosing_symbol_id ' +
    'order by f.path, r.start_line, r.start_col');
end;

/// <summary>Whether a cell equals a wanted value (case-insensitive); a * wants anything.</summary>
function Same(const pCell, pWant: string): Boolean;
begin
  Result:= (pWant = '*') or SameText(pCell, pWant);
end;

class function TT46.ResSel(const pRows: TTwinRows; const pFile, pEncl, pKind, pName, pRecv: string): TArray<Integer>;
begin
  Result:= nil;
  for var R: Integer:= 0 to pRows.Count - 1 do
    if Same(ExtractFileName(pRows.Cell(R, 'path').Replace('/', '\')), pFile) and Same(pRows.Cell(R, 'encl'), pEncl) and
       Same(pRows.Cell(R, 'kind'), pKind) and Same(pRows.Cell(R, 'name'), pName) and Same(pRows.Cell(R, 'recv'), pRecv) then
      Result:= Result + [R];
end;

class function TT46.ResOne(const pRows: TTwinRows; const pFile, pEncl, pKind, pName, pRecv: string): Integer;
begin
  var S: TArray<Integer>:= ResSel(pRows, pFile, pEncl, pKind, pName, pRecv);
  Result:= (if Length(S) = 1 then S[0] else -1);
end;

class function TT46.Tgt(const pRows: TTwinRows; pRow: Integer; const pTarget: string): Boolean;
begin
  Result:= (pRow >= 0) and SameText(pRows.Cell(pRow, 'target'), pTarget);
end;

initialization

finalization
  GDocs.Free;

end.
