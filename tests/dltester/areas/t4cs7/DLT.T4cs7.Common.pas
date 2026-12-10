unit DLT.T4cs7.Common;

/// <summary>Shared helpers of the t4cs7 twins (DTEST4C slice 7, 1.69): the v168 extraction runners (run_v168_EXT_*.ps1) all copy a fixture folder of tests\fixtures\v168, index it into a scratch DB and read the stored rows with `sql --json`; this unit holds that shared plumbing.</summary>
/// <remarks>Every engine call is a spawned process (TT3.Go): the checks depend on fresh-process state (index log, rule loading). The runner's Sql function maps positional rows onto the column names; S7Sql does the same with --limit 0.</remarks>

interface

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T2c4.Common;

/// <summary>Copies a repo fixture folder into the scratch folder (subfolder fx) and spawns `index` into the scratch DB, as the EXT runners do.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pRepoRel">Repo-relative fixture folder, e.g. tests\fixtures\v168\anonrec.</param>
/// <param name="pIndexLog">The merged output of the index run.</param>
/// <returns>True when the index DB exists afterwards (the runner's 'index built').</returns>
function S7IndexFixture(pFx: TC4Fx; const pRepoRel: string; out pIndexLog: string): Boolean;

/// <summary>Spawns `sql --db --json --limit 0 --query` on the scratch DB and maps the positional rows onto the column names.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pQuery">The SELECT.</param>
/// <returns>The rows; empty when the answer is not JSON.</returns>
function S7Sql(pFx: TC4Fx; const pQuery: string): TTwinRows;

/// <summary>Like S7Sql, on any index DB.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pDb">The index DB path.</param>
/// <param name="pQuery">The SELECT.</param>
/// <returns>The rows; empty when the answer is not JSON.</returns>
function S7SqlDb(pFx: TC4Fx; const pDb, pQuery: string): TTwinRows;

/// <summary>The row number of the single row whose cells equal all the name/value pairs.</summary>
/// <param name="pRows">The rows.</param>
/// <param name="pPairs">Alternating column name and wanted value.</param>
/// <returns>The 0-based row; -1 when zero or several rows match.</returns>
function S7One(const pRows: TTwinRows; const pPairs: array of string): Integer;

/// <summary>Splits a directive list on blanks, commas and semicolons.</summary>
/// <param name="pText">The list text.</param>
/// <returns>The non-empty words.</returns>
function S7Words(const pText: string): TArray<string>;

/// <summary>Whether a word list holds a word (case-insensitive, like -contains).</summary>
/// <param name="pWords">The words.</param>
/// <param name="pWord">The wanted word.</param>
/// <returns>True when present.</returns>
function S7HasWord(const pWords: TArray<string>; const pWord: string): Boolean;

/// <summary>The runner's Want: exactly one row with the given name at the given line, whose sym column equals the expected qualified name (and, when asked, whose sline column equals the declaration line).</summary>
/// <param name="pRec">The recorder.</param>
/// <param name="pId">Check id.</param>
/// <param name="pAcc">Rows with the columns name, line, sym (and sline).</param>
/// <param name="pName">The ref name.</param>
/// <param name="pLine">The ref line.</param>
/// <param name="pSym">The expected qualified name.</param>
/// <param name="pDeclLine">Expected declaration line; -1 skips that part.</param>
procedure S7Want(pRec: TC4Rec; const pId: string; const pAcc: TTwinRows; const pName: string; pLine: Integer; const pSym: string; pDeclLine: Integer); overload;

/// <summary>S7Want without a declaration line check.</summary>
/// <param name="pRec">The recorder.</param>
/// <param name="pId">Check id.</param>
/// <param name="pAcc">Rows with the columns name, line, sym.</param>
/// <param name="pName">The ref name.</param>
/// <param name="pLine">The ref line.</param>
/// <param name="pSym">The expected qualified name.</param>
procedure S7Want(pRec: TC4Rec; const pId: string; const pAcc: TTwinRows; const pName: string; pLine: Integer; const pSym: string); overload;
implementation

uses
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common;

function S7IndexFixture(pFx: TC4Fx; const pRepoRel: string; out pIndexLog: string): Boolean;
begin
  pFx.CopyFixture(pRepoRel, 'fx');
  pIndexLog:= TT3.Go(pFx, ['index', pFx.P('fx'), '--db', pFx.Db]).Both;
  Result:= TFile.Exists(pFx.Db);
end;

function S7Sql(pFx: TC4Fx; const pQuery: string): TTwinRows;
begin
  Result:= S7SqlDb(pFx, pFx.Db, pQuery);
end;

function S7SqlDb(pFx: TC4Fx; const pDb, pQuery: string): TTwinRows;  // dl:ok duplicate-code@9065 -- REVIEWED 2026-12-07 LINT168: twin of a runner script: the repeated block is the runner check shape transcribed 1:1, extracting it would break the map to the runner and couple unrelated twins
begin
  Result.Cols:= nil;
  Result.Rows:= nil;
  var Txt: string:= TT3.Go(pFx, ['sql', '--query', pQuery, '--db', pDb, '--json', '--limit', '0']).StdOut;
  var B: Integer:= Txt.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    if J = nil then
      Exit;
    var Cs: TJSONValue:= J.GetValue<TJSONValue>('columns', nil);
    if Cs is TJSONArray then
      for var C: TJSONValue in TJSONArray(Cs) do
        Result.Cols:= Result.Cols + [C.GetValue<string>('name', '')];
    var Rs: TJSONValue:= J.GetValue<TJSONValue>('rows', nil);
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

function S7One(const pRows: TTwinRows; const pPairs: array of string): Integer;
begin
  var Hit: TArray<Integer>:= pRows.Idx(pPairs);
  Result:= (if Length(Hit) = 1 then Hit[0] else -1);
end;

function S7Words(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var W: string in pText.Split([' ', #9, #13, #10, ',', ';'], TStringSplitOptions.ExcludeEmpty) do
    Result:= Result + [W];
end;

function S7HasWord(const pWords: TArray<string>; const pWord: string): Boolean;
begin
  Result:= False;
  for var W: string in pWords do
    if SameText(W, pWord) then
      Exit(True);
end;

procedure S7Want(pRec: TC4Rec; const pId: string; const pAcc: TTwinRows; const pName: string; pLine: Integer; const pSym: string; pDeclLine: Integer);
begin
  var Hit: TArray<Integer>:= pAcc.Idx(['name', pName, 'line', IntToStr(pLine)]);
  var Ok: Boolean:= (Length(Hit) = 1) and SameText(pAcc.Cell(Hit[0], 'sym'), pSym);
  if Ok and (pDeclLine >= 0) then
    Ok:= StrToIntDef(pAcc.Cell(Hit[0], 'sline'), -1) = pDeclLine;
  pRec.Add(pId, Ok, 'rows=' + IntToStr(Length(Hit)) + (if Length(Hit) > 0 then ' sym=''' + pAcc.Cell(Hit[0], 'sym') + ''' decl line=' + pAcc.Cell(Hit[0], 'sline') else '') + ' expected ''' + pSym + '''');
end;
procedure S7Want(pRec: TC4Rec; const pId: string; const pAcc: TTwinRows; const pName: string; pLine: Integer; const pSym: string);
begin
  S7Want(pRec, pId, pAcc, pName, pLine, pSym, -1);
end;

end.
