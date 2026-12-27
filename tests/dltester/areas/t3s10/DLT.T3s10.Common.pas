unit DLT.T3s10.Common;

/// <summary>Shared helpers of the t3s10 twins (DTEST3 slice 10, 1.67): the repo / ORM runner helpers (merged engine output, cp1252 unit text, region bodies, the fixture repository made through the product's own text format, the adopt-regions text tools) and the "// FIRE rule" block of the rule runners (RCA / RCB / RCC / RCD / S2a / S2b).</summary>
/// <remarks>Every engine call is a spawned engine (DLT.T3s1.Common TT3.Go, stdin is NUL as the runners' `'' | &amp; $Exe`). The FIRE scan and the finding keys are the t3s9 ones (TT9.Fire / TT9.Keys / TT9.Has / TT9.Extra); only the block of checks (the runners' wording differs from the t3s9 FireCase) lives here. Scratch folders come from TC4Fx.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.T2c4.Common;

type
  /// <summary>One stub-unit compile + run of the ORMT runners (2.2): whether dcc64 built the program, its log, and the program's exit code and output.</summary>
  TStubRun = record
    /// <summary>True when the gated dcc64 build exited 0 and wrote the exe.</summary>
    Built: Boolean;
    /// <summary>The compiler log (the runners' compile.log).</summary>
    Log: string;
    /// <summary>The built program's exit code (-1 when it did not build).</summary>
    Code: Integer;
    /// <summary>The built program's merged output, or BUILD FAILED plus the first error lines when it did not build.</summary>
    Out: string;
  end;

  /// <summary>One engine call of the repo runners: exit code and the output lines joined with LF (the runners' Run).</summary>
  TOrmRun = record
    /// <summary>Exit code.</summary>
    Code: Integer;
    /// <summary>The output lines joined with LF (no CR, no trailing LF).</summary>
    Out: string;
  end;

  /// <summary>Static helpers shared by the t3s10 twins.</summary>
  TT10 = class  // dl:ok high-response@a051 -- REVIEWED 2026-12-06 DTEST3: static helper class shared by the t3s10 twins (same as TT3 in t3s1)
  public
    /// <summary>The runners' Run: spawns the engine in the scratch folder, stdout then stderr, the lines joined with LF.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pArgs">The engine arguments.</param>
    /// <returns>Exit code and the merged output.</returns>
    class function Run(pFx: TC4Fx; const pArgs: array of string): TOrmRun;
    /// <summary>The runners' RunJson: stdout only (stderr dropped as 2&gt;$null does).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pArgs">The engine arguments.</param>
    /// <returns>Exit code and the stdout lines joined with LF.</returns>
    class function RunOut(pFx: TC4Fx; const pArgs: array of string): TOrmRun;
    /// <summary>The runners' compile arm (R1 of ORMT-A1 / A2 / A3): copies tests\fieldrepo\ormgen\&lt;pDpr&gt; alone into a scratch folder, builds it with dcc64 through the DLT.T4e.Dcc gate (one slot) against the stub units of tests\fieldrepo\ormgen and the generated units, and runs the exe.</summary>
    /// <param name="pFx">The scratch folder owner.</param>
    /// <param name="pTag">Scratch sub-folder name (one per compile).</param>
    /// <param name="pDpr">Program file name in tests\fieldrepo\ormgen (OrmEnumRun.dpr, OrmTemplateRun.dpr).</param>
    /// <param name="pUnitDirs">Generated-unit folders for the unit search path, ';' separated.</param>
    /// <returns>Build verdict, compiler log, exit code and output of the program.</returns>
    /// <exception cref="ET4eDcc">The compiler gate could not be entered in time.</exception>
    class function StubRun(pFx: TC4Fx; const pTag, pDpr, pUnitDirs: string): TStubRun;
    /// <summary>Output lines joined with LF: CRLF becomes LF and one trailing line end is dropped.</summary>
    /// <param name="pText">The raw text.</param>
    /// <returns>The normalised text.</returns>
    class function Norm(const pText: string): string;
    /// <summary>The lines of a text (LF separated, as Norm gives it).</summary>
    /// <param name="pText">The text.</param>
    /// <returns>The lines.</returns>
    class function Lines(const pText: string): TArray<string>;
    /// <summary>Number of lines of a text that match a pattern (each line on its own, case-insensitive).</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>The count.</returns>
    class function CountLines(const pText, pPattern: string): Integer;
    /// <summary>Parses a JSON document (the runners' ConvertFrom-Json); nil when the text is not JSON.</summary>
    /// <param name="pArena">Owns the parsed document; free it after the last use of the result.</param>
    /// <param name="pText">The text.</param>
    /// <returns>The root value (owned by pArena), or nil.</returns>
    class function Doc(pArena: TObjectList<TJSONValue>; const pText: string): TJSONValue;
    /// <summary>The object rows of a JSON text (the runners' Rows / `| ForEach-Object { $_ }`): an array gives its objects, one object gives itself, anything else gives none.</summary>
    /// <param name="pArena">Owns the parsed document.</param>
    /// <param name="pText">The text.</param>
    /// <returns>The objects (owned by pArena).</returns>
    class function Rows(pArena: TObjectList<TJSONValue>; const pText: string): TArray<TJSONObject>;
    /// <summary>Whether an object has a member that is not JSON null (PowerShell `$null -ne $o.key`).</summary>
    /// <param name="pO">The object.</param>
    /// <param name="pKey">The member name.</param>
    /// <returns>True when present and not null.</returns>
    class function HasKey(pO: TJSONValue; const pKey: string): Boolean;
    /// <summary>An integer member, -1 when it is absent or not a number (so a wanted 0 never matches an absent member).</summary>
    /// <param name="pO">The object.</param>
    /// <param name="pKey">The member name.</param>
    /// <returns>The value or -1.</returns>
    class function Num(pO: TJSONValue; const pKey: string): Integer;    /// <summary>The first object of the `units` array of a JSON plan whose `file` member ends with a name (the runners' `$j.units | Where file -like '*name'`).</summary>
    /// <param name="pJ">The parsed plan (may be nil).</param>
    /// <param name="pName">The file name ending.</param>
    /// <returns>The unit object (owned by the document), or nil.</returns>
    class function UnitEnding(pJ: TJSONValue; const pName: string): TJSONObject;
    /// <summary>Whether a member is the JSON literal false (PowerShell `$o.key -eq $false`).</summary>
    /// <param name="pJ">The object (may be nil).</param>
    /// <param name="pKey">The member name.</param>
    /// <returns>True for false, False for anything else.</returns>
    class function IsFalse(pJ: TJSONValue; const pKey: string): Boolean;    /// <summary>The runners' ReadText: a file as Windows-1252 text.</summary>
    /// <param name="pFile">Absolute path.</param>
    /// <returns>The text.</returns>
    class function ReadText(const pFile: string): string;
    /// <summary>The runners' WriteText: Windows-1252 text without a BOM.</summary>
    /// <param name="pFile">Absolute path.</param>
    /// <param name="pText">The text.</param>
    class procedure WriteText(const pFile, pText: string);
    /// <summary>The runners' Hash: SHA-256 of a file as hex.</summary>
    /// <param name="pFile">Absolute path.</param>
    /// <returns>The hash text.</returns>
    class function Hash(const pFile: string): string;
    /// <summary>The body of region pId of a unit text ('' when absent), kind DB-RAD or DLFR, hash optional.</summary>
    /// <param name="pText">The unit text.</param>
    /// <param name="pId">The region id (a bare number as written in the marker).</param>
    /// <param name="pKind">Marker kind.</param>
    /// <returns>The body.</returns>
    class function Region(const pText, pId: string; const pKind: string = 'DB-RAD'): string;
    /// <summary>Regex replace with a computing function (Delphi's TMatchEvaluator is a method pointer, so an anonymous function cannot be passed to TRegEx.Replace).</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <param name="pMake">Builds the replacement of one match.</param>
    /// <param name="pOptions">The regex options.</param>
    /// <returns>The text with every match replaced.</returns>
    class function ReplaceEach(const pText, pPattern: string; pMake: TFunc<TMatch, string>; pOptions: TRegExOptions = []): string;    /// <summary>The runners' "a second update-orm writes nothing" check: hashes the unit, runs `repo update-orm --apply` again, and records that the run exits 0, reports " 0 changed, 2 unchanged" and left the unit byte for byte.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pRec">The recorder.</param>
    /// <param name="pId">Check id.</param>
    /// <param name="pRepo">The repository path.</param>
    /// <param name="pDir">The code folder holding u&lt;table&gt;.PAS.</param>
    /// <param name="pTable">The table.</param>
    class procedure SecondUpdateCheck(pFx: TC4Fx; pRec: TC4Rec; const pId, pRepo, pDir, pTable: string);    /// <summary>The runners' stale-region edit: the body of each listed DB-RAD region is replaced by one "// stale" line (the marker hash dropped).</summary>
    /// <param name="pText">The unit text.</param>
    /// <param name="pIds">The region ids.</param>
    /// <returns>The edited text.</returns>
    class function StaleRegions(const pText: string; const pIds: array of string): string;    /// <summary>One DL_FIELDS_INFO block of the A1 / A2 / A3 runners (table, column, enumeration flags), LF terminated lines.</summary>
    /// <param name="pTable">Table.</param>
    /// <param name="pName">Column.</param>
    /// <param name="pVarType">VAR_TYPE.</param>
    /// <param name="pAsType">FIELD_AS_TYPE.</param>
    /// <param name="pPk">PRIMARY_KEY true / false.</param>
    /// <param name="pIsEnum">ISENUM true / false.</param>
    /// <param name="pEnumType">ENUMTYPE or ''.</param>
    /// <param name="pDef">DEFAULTVAL or ''.</param>
    /// <param name="pSize">FIELD_SIZE or ''.</param>
    /// <returns>The block text.</returns>
    class function FieldA(const pTable, pName, pVarType, pAsType, pPk, pIsEnum, pEnumType: string; const pDef: string = ''; const pSize: string = ''): string;
    /// <summary>One DL_FIELDS_INFO block of the adopt-regions runners (table ORDERS), LF terminated lines.</summary>
    /// <param name="pName">Column.</param>
    /// <param name="pPk">PRIMARY_KEY true / false.</param>
    /// <param name="pAs">FIELD_AS_TYPE.</param>
    /// <param name="pVar">VAR_TYPE.</param>
    /// <param name="pSize">FIELD_SIZE.</param>
    /// <returns>The block text.</returns>
    class function FieldB(const pName, pPk, pAs, pVar, pSize: string): string;
    /// <summary>The runners' repository set-up: `repo init`, `repo backup`, the rows spliced into the text, `repo restore` into r.dlrepo.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pRows">The DL_FIELDS_INFO blocks (FieldA / FieldB, LF lines).</param>
    /// <param name="pCount">The row count written after the blocks.</param>
    /// <param name="pStamp">META_VALUE of schema_read_at_utc.</param>
    /// <returns>The repository path.</returns>
    /// <exception cref="EInOutError">`repo restore` exits non-zero (the runners throw "restore failed").</exception>
    class function MakeRepo(pFx: TC4Fx; const pRows: string; pCount: Integer; const pStamp: string): string;
    /// <summary>The adopt-regions runners' fixture: a repository with table ORDERS (ID key, NAME) and the four units gen-orm / gen-dataservice write into folder fresh.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pStamp">META_VALUE of schema_read_at_utc.</param>
    /// <param name="pRepo">The repository path.</param>
    /// <param name="pFresh">The folder with iORDERS / uORDERS / uORDERS_SERVER / uORDERS_CLIENT (.PAS).</param>
    /// <param name="pOk">True when both generators exit 0 and all four units exist (the runners' A0).</param>
    /// <param name="pOut">The generators' output for the failure detail.</param>
    class procedure AdoptFixture(pFx: TC4Fx; const pStamp: string; out pRepo, pFresh: string; out pOk: Boolean; out pOut: string);
    /// <summary>The four unit file names of the adopt-regions fixture.</summary>
    /// <returns>iORDERS.PAS, uORDERS.PAS, uORDERS_SERVER.PAS, uORDERS_CLIENT.PAS.</returns>
    class function UnitNames: TArray<string>;
    /// <summary>The runners' NewCase: a folder with a copy of the fresh units (and optionally uMicStreamFields.PAS).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pFresh">The folder of the fresh units.</param>
    /// <param name="pName">Case folder name.</param>
    /// <param name="pWithHelper">True to copy uMicStreamFields.PAS too.</param>
    /// <returns>The case folder.</returns>
    class function NewCase(pFx: TC4Fx; const pFresh, pName: string; pWithHelper: Boolean): string;
    /// <summary>The text with every adopt-regions marker LINE removed (CRLF or LF line ends).</summary>
    /// <param name="pText">The unit text.</param>
    /// <returns>The stripped text.</returns>
    class function StripAdopt(const pText: string): string;
    /// <summary>The ids (A-...) of the hashed adopt-regions start markers of a unit text.</summary>
    /// <param name="pText">The unit text.</param>
    /// <returns>The ids in text order.</returns>
    class function AdoptIds(const pText: string): TArray<string>;
    /// <summary>Whether an id is in the id list (PowerShell -contains: case-insensitive).</summary>
    /// <param name="pIds">The list.</param>
    /// <param name="pId">The id.</param>
    /// <returns>True when present.</returns>
    class function HasId(const pIds: TArray<string>; const pId: string): Boolean;
    /// <summary>Whether every adopted start marker has its end marker.</summary>
    /// <param name="pText">The unit text.</param>
    /// <returns>True when all are paired.</returns>
    class function Paired(const pText: string): Boolean;
    /// <summary>Whether a text holds a character above 127.</summary>
    /// <param name="pText">The text.</param>
    /// <returns>True when it does.</returns>
    class function NonAscii(const pText: string): Boolean;
    /// <summary>Whether a text holds an LF that no CR precedes.</summary>
    /// <param name="pText">The text.</param>
    /// <returns>True when it does.</returns>
    class function BareLf(const pText: string): Boolean;
    /// <summary>The marker hash and the body of one adopted region.</summary>
    /// <param name="pText">The unit text.</param>
    /// <param name="pId">The region id (A-...).</param>
    /// <param name="pHash">The 16 hex digit hash, '' when absent.</param>
    /// <param name="pBody">The body, '' when absent.</param>
    class procedure BodyOf(const pText, pId: string; out pHash, pBody: string);
    /// <summary>The generator's body hash: SHA-256 of the body without white space, first 16 hex digits.</summary>
    /// <param name="pBody">The body.</param>
    /// <returns>The hash.</returns>
    class function OrmHash(const pBody: string): string;
    /// <summary>The ids of one FIRE block in the runners' order: per rule "has firing controls", "fires file:line rule" per FIRE line, "silent elsewhere".</summary>
    /// <param name="pSrc">Folder of the fixture sources.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pRecurse">True when the runner scans sub folders.</param>
    /// <param name="pFmtSilent">Format of the silent-elsewhere id (%s = rule).</param>
    /// <returns>The ids.</returns>
    class function RuleIds(const pSrc, pRule: string; pRecurse: Boolean; const pFmtSilent: string): TArray<string>;
    /// <summary>The runners' "TRIGGER AND CONTROL CASES" block for one rule: firing controls exist, every FIRE line fires, nothing else reports.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pRec">The recorder.</param>
    /// <param name="pSrc">The copied source folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pCfg">The `--config` file.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pRecurse">True to scan sub folders.</param>
    /// <param name="pEnable">True to add `--enable rule` (the thread runner).</param>
    /// <param name="pFmtSilent">Format of the silent-elsewhere id (%s = rule).</param>
    /// <param name="pMinFire">Least number of FIRE lines (1 = the runners' -gt 0).</param>
    class procedure RuleBlock(pFx: TC4Fx; pRec: TC4Rec; const pSrc, pDb, pCfg, pRule: string; pRecurse, pEnable: Boolean; const pFmtSilent: string; pMinFire: Integer);
    /// <summary>Number of finding keys of one rule (the runners' `-match " $Rule$"`).</summary>
    /// <param name="pKeys">Keys 'file.pas:12 rule'.</param>
    /// <param name="pRule">Rule id.</param>
    /// <returns>The count.</returns>
    class function CountRule(const pKeys: TArray<string>; const pRule: string): Integer;
    /// <summary>The finding keys of a plain `lint-all` (stdout JSON only).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pCfg">The `--config` file.</param>
    /// <returns>The keys.</returns>
    class function PlainKeys(pFx: TC4Fx; const pDb, pCfg: string): TArray<string>;
    /// <summary>The runners' catalogue check: `rules --json` lists the rule once with a category, severity warning and a default.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pRec">The recorder.</param>
    /// <param name="pId">Check id.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pCategory">Wanted category.</param>
    /// <param name="pEnabled">Wanted default_enabled.</param>
    class procedure CatalogCheck(pFx: TC4Fx; pRec: TC4Rec; const pId, pRule, pCategory: string; pEnabled: Boolean);
  end;

implementation

uses
  System.IOUtils,
  System.Hash,
  System.Character,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- test unit: DLT.T4e.Dcc is the shared compile-support unit every DLTester area may use
  DLT.T3s1.Common,
  DLT.T3s9.Common;

const
  CP_LATIN1 = 1252;
  MAX_ASCII = 127;
  HASH_HEX_LEN = 16;

class function TT10.Norm(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, #10);
  if Result.EndsWith(#10) then
    Result:= Result.Substring(0, Result.Length - 1);
end;

{ A killed child is a NAMED failure (1.68.2 t4e10 hang): the step text leads the output, so a check that greps it fails on the step name, not on a silent empty answer. }
function StepTimedOut(const pR: TDLProcResult; const pArgs: array of string): string;
begin
  Result:= '';
  if pR.TimedOut then
    Result:= 'STEP TIMED OUT after ' + IntToStr(pR.ElapsedMs) + ' ms (engine killed): ' + string.Join(' ', pArgs) + #13#10;
end;

class function TT10.Run(pFx: TC4Fx; const pArgs: array of string): TOrmRun;
begin
  var R: TDLProcResult:= TT3.Go(pFx, pArgs);
  Result.Code:= R.ExitCode;
  Result.Out:= StepTimedOut(R, pArgs) + Norm(R.Both);
end;

class function TT10.RunOut(pFx: TC4Fx; const pArgs: array of string): TOrmRun;
begin
  var R: TDLProcResult:= TT3.Go(pFx, pArgs);
  Result.Code:= R.ExitCode;
  Result.Out:= StepTimedOut(R, pArgs) + Norm(R.StdOut);
end;

class function TT10.StubRun(pFx: TC4Fx; const pTag, pDpr, pUnitDirs: string): TStubRun;
begin
  var Dir: string:= pFx.P('cmp-' + pTag);
  TDirectory.CreateDirectory(Dir);
  TFile.Copy(TDLPaths.Repo('tests\fieldrepo\ormgen\' + pDpr), TPath.Combine(Dir, pDpr), True);
  var Search: string:= TDLPaths.Repo('tests\fieldrepo\ormgen') + ';' + pUnitDirs;
  var B: TDLProcResult:= TT4eDcc.Dcc64(Dir, pDpr, '-NSSystem;Winapi;System.Win;Data;Vcl -U"' + Search + '"');
  Result.Log:= B.Both;
  var Exe: string:= TPath.Combine(Dir, 'bin\' + TPath.ChangeExtension(pDpr, '.exe'));
  Result.Built:= TT4eDcc.BuildOk(B.Both, ['BUILD_EXITCODE=0'], '') and TFile.Exists(Exe);
  Result.Code:= -1;
  Result.Out:= 'BUILD FAILED ' + B.Both;
  if Result.Built then
  begin
    var R: TDLProcResult:= TDLProcess.Run(Exe, [], Dir, T4E_BUILD_TIMEOUT_MS);
    Result.Code:= R.ExitCode;
    Result.Out:= R.Both;
  end;
end;

class function TT10.Doc(pArena: TObjectList<TJSONValue>; const pText: string): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(pText.Trim);
  if Result <> nil then
    pArena.Add(Result);
end;

class function TT10.Rows(pArena: TObjectList<TJSONValue>; const pText: string): TArray<TJSONObject>;
begin
  Result:= nil;
  var J: TJSONValue:= Doc(pArena, pText);
  if J is TJSONArray then
  begin
    for var E: TJSONValue in TJSONArray(J) do
      if E is TJSONObject then
        Result:= Result + [TJSONObject(E)];
  end
  else if J is TJSONObject then
    Result:= [TJSONObject(J)];
end;

class function TT10.HasKey(pO: TJSONValue; const pKey: string): Boolean;
begin
  var V: TJSONValue:= (if pO = nil then nil else pO.FindValue(pKey));
  Result:= (V <> nil) and (V is not TJSONNull);
end;

class function TT10.Num(pO: TJSONValue; const pKey: string): Integer;
begin
  var V: TJSONValue:= (if pO = nil then nil else pO.FindValue(pKey));
  Result:= (if V is TJSONNumber then TJSONNumber(V).AsInt else -1);
end;
class function TT10.UnitEnding(pJ: TJSONValue; const pName: string): TJSONObject;
begin
  Result:= nil;
  for var U: TJSONObject in C4Objs(pJ, 'units') do
    if C4Str(U, 'file').EndsWith(pName, True) then
      Exit(U);
end;

class function TT10.IsFalse(pJ: TJSONValue; const pKey: string): Boolean;
begin
  var V: TJSONValue:= (if pJ = nil then nil else pJ.FindValue(pKey));
  Result:= V is TJSONFalse;
end;
class function TT10.Lines(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13#10, #10).Split([#10]);
end;

class function TT10.CountLines(const pText, pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in Lines(pText) do
    if C4Rx(L, pPattern) then
      Inc(Result);
end;

class function TT10.ReadText(const pFile: string): string;
begin
  Result:= TFile.ReadAllText(pFile, TEncoding.GetEncoding(CP_LATIN1));
end;

class procedure TT10.WriteText(const pFile, pText: string);
begin
  TFile.WriteAllText(pFile, pText, TEncoding.GetEncoding(CP_LATIN1));
end;

class function TT10.Hash(const pFile: string): string;
begin
  Result:= THashSHA2.GetHashStringFromFile(pFile);
end;

class function TT10.Region(const pText, pId, pKind: string): string;
begin
  var E: string:= TRegEx.Escape(pId);
  var M: TMatch:= TRegEx.Match(pText, '(?s)\{\$REGION ''' + pKind + ' ' + E + '(?: hash=[0-9a-f]{16})?''\}\r\n(.*?)\{\$ENDREGION ''' + pKind + ' ' + E + '''\}');
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

class procedure TT10.SecondUpdateCheck(pFx: TC4Fx; pRec: TC4Rec; const pId, pRepo, pDir, pTable: string);
begin
  var F: string:= TPath.Combine(pDir, 'u' + pTable + '.PAS');
  var H: string:= Hash(F);
  var R: TOrmRun:= Run(pFx, ['repo', 'update-orm', '--repo', pRepo, '--code-dir', pDir, '--table', pTable, '--no-backup', '--apply']);
  pRec.Add(pId, (R.Code = 0) and C4Rx(R.Out, ' 0 changed, 2 unchanged') and (Hash(F) = H), R.Out);
end;
class function TT10.ReplaceEach(const pText, pPattern: string; pMake: TFunc<TMatch, string>; pOptions: TRegExOptions): string;
begin
  Result:= '';
  var Pos: Integer:= 0;
  for var M: TMatch in TRegEx.Matches(pText, pPattern, pOptions) do
  begin
    Result:= Result + pText.Substring(Pos, M.Index - 1 - Pos) + pMake(M);
    Pos:= M.Index - 1 + M.Length;
  end;
  Result:= Result + pText.Substring(Pos);
end;
class function TT10.StaleRegions(const pText: string; const pIds: array of string): string;
begin
  Result:= pText;
  for var Id: string in pIds do
    Result:= ReplaceEach(Result, '(?s)(\{\$REGION ''DB-RAD ' + Id + ')(?: hash=[0-9a-f]{16})?(''\}\r\n).*?(\{\$ENDREGION ''DB-RAD ' + Id + '''\})',
      function(pM: TMatch): string
      begin
        Result:= pM.Groups[1].Value + pM.Groups[2].Value + '  // stale'#13#10 + pM.Groups[3].Value;
      end);
end;
class function TT10.FieldA(const pTable, pName, pVarType, pAsType, pPk, pIsEnum, pEnumType, pDef, pSize: string): string;  // dl:ok too-many-parameters@510f -- REVIEWED 2026-12-06 DTEST3: the parameters of the runner per-fixture block, one shared routine for two twins
begin
  Result:= '[DL_FIELDS_INFO ' + pTable + '|' + pName + ']'#10'VISIBLE=true'#10'TRIGGERED=false'#10'BG_COLOR=false'#10'FG_COLOR=false'#10 +
    'UNIQUE_FLAG=false'#10'FIELD_KIND=1'#10'PRIMARY_KEY=' + pPk + #10'CUSTOM_TYPE=false'#10'ISCALCULATED=false'#10'ISLOOKUP=false'#10 +
    'ISENUM=' + pIsEnum + #10'VAR_TYPE=' + pVarType + #10'FIELD_AS_TYPE=' + pAsType + #10;
  if pEnumType <> '' then
    Result:= Result + 'ENUMTYPE=' + pEnumType + #10;
  if pDef <> '' then
    Result:= Result + 'DEFAULTVAL=' + pDef + #10;
  if pSize <> '' then
    Result:= Result + 'FIELD_SIZE=' + pSize + #10;
  Result:= Result + #10;
end;

class function TT10.FieldB(const pName, pPk, pAs, pVar, pSize: string): string;
begin
  Result:= '[DL_FIELDS_INFO ORDERS|' + pName + ']'#10'DISPLAY_LABEL=' + pName + #10'VISIBLE=true'#10'TRIGGERED=false'#10'DISPLAY_WIDTH=10'#10 +
    'FIELD_AS_TYPE=' + pAs + #10'VAR_TYPE=' + pVar + #10'BG_COLOR=false'#10'FG_COLOR=false'#10'DEFAULTVAL='#10'FIELD_SIZE=' + pSize + #10'STRING_SIZE=0'#10 +
    'NULL_FLAG=0'#10'UNIQUE_FLAG=false'#10'FIELD_KIND=1'#10'PRIMARY_KEY=' + pPk + #10'CUSTOM_TYPE=false'#10'ISCALCULATED=false'#10 +
    'ISLOOKUP=false'#10'ISENUM=false'#10#10;
end;

class function TT10.MakeRepo(pFx: TC4Fx; const pRows: string; pCount: Integer; const pStamp: string): string;
begin
  var Empty: string:= pFx.P('r.empty.dlrepo');
  var Bk: string:= pFx.P('r.txt');
  TT3.Go(pFx, ['repo', 'init', '--repo', Empty]);
  TT3.Go(pFx, ['repo', 'backup', '--repo', Empty, '--output', Bk]);
  var Txt: string:= '';
  for var L: string in TFile.ReadAllLines(Bk) do
  begin
    var M: TMatch:= TRegEx.Match(L, '^#end DL_META (\d+)$', [roIgnoreCase]);
    if SameText(L, '#end DL_FIELDS_INFO 0') then
      Txt:= Txt + pRows + '#end DL_FIELDS_INFO ' + IntToStr(pCount) + #10
    else if M.Success then
      Txt:= Txt + '[DL_META schema_read_at_utc]'#10'META_VALUE=' + pStamp + #10#10'#end DL_META ' + IntToStr(StrToInt(M.Groups[1].Value) + 1) + #10
    else
      Txt:= Txt + L + #10;
  end;
  var Sw: TMatch:= TRegEx.Match(Txt, '(?s)(\[DL_META schema_version\].*?\n\n)(\[DL_META schema_read_at_utc\].*?\n\n)');
  if Sw.Success then
    Txt:= Txt.Replace(Sw.Value, Sw.Groups[2].Value + Sw.Groups[1].Value);
  TFile.WriteAllText(Bk, Txt, TEncoding.ASCII);
  Result:= pFx.P('r.dlrepo');
  var R: TOrmRun:= Run(pFx, ['repo', 'restore', '--repo', Result, '--in', Bk]);
  if R.Code <> 0 then
    raise EInOutError.Create('restore failed: ' + R.Out);
end;

class function TT10.UnitNames: TArray<string>;
begin
  Result:= ['iORDERS.PAS', 'uORDERS.PAS', 'uORDERS_SERVER.PAS', 'uORDERS_CLIENT.PAS'];
end;

class procedure TT10.AdoptFixture(pFx: TC4Fx; const pStamp: string; out pRepo, pFresh: string; out pOk: Boolean; out pOut: string);
begin
  pRepo:= MakeRepo(pFx, FieldB('ID', 'true', 'AsLargeInt', 'Int64', '8') + FieldB('NAME', 'false', 'AsString', 'string', '40'), 2, pStamp);
  pFresh:= pFx.P('fresh');
  TDirectory.CreateDirectory(pFresh);
  var R1: TOrmRun:= Run(pFx, ['repo', 'gen-orm', '--stream-form', 'both', '--repo', pRepo, '--code-dir', pFresh, '--table', 'ORDERS', '--apply', '--no-backup']);
  var R2: TOrmRun:= Run(pFx, ['repo', 'gen-dataservice', '--stream-form', 'both', '--repo', pRepo, '--server-dir', pFresh, '--client-dir', pFresh, '--table', 'ORDERS', '--apply', '--no-backup']);
  var N: Integer:= 0;
  for var U: string in UnitNames do
    if TFile.Exists(TPath.Combine(pFresh, U)) then
      Inc(N);
  pOk:= (R1.Code = 0) and (R2.Code = 0) and (N = Length(UnitNames));
  pOut:= R1.Out + #10 + R2.Out;
end;

class function TT10.NewCase(pFx: TC4Fx; const pFresh, pName: string; pWithHelper: Boolean): string;
begin
  Result:= pFx.P(pName);
  TDirectory.CreateDirectory(Result);
  for var U: string in UnitNames do
    TFile.Copy(TPath.Combine(pFresh, U), TPath.Combine(Result, U));
  if pWithHelper then
    TFile.Copy(TPath.Combine(pFresh, 'uMicStreamFields.PAS'), TPath.Combine(Result, 'uMicStreamFields.PAS'));
end;

class function TT10.StripAdopt(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '(?m)^[ \t]*\{\$(?:END)?REGION ''DB-RAD A-[^'']*''\}\r?\n', '');
end;

class function TT10.AdoptIds(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(pText, '\{\$REGION ''DB-RAD (A-[A-Z0-9_.\-]+) hash=[0-9a-f]{16}''\}') do
    Result:= Result + [M.Groups[1].Value];
end;

class function TT10.HasId(const pIds: TArray<string>; const pId: string): Boolean;
begin
  Result:= False;
  for var S: string in pIds do
    if SameText(S, pId) then
      Exit(True);
end;

class function TT10.Paired(const pText: string): Boolean;
begin
  Result:= True;
  for var Id: string in AdoptIds(pText) do
    if not pText.Contains('{$ENDREGION ''DB-RAD ' + Id + '''}') then
      Exit(False);
end;

class function TT10.NonAscii(const pText: string): Boolean;
begin
  Result:= False;
  for var C: Char in pText do
    if Ord(C) > MAX_ASCII then
      Exit(True);
end;

class function TT10.BareLf(const pText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '(?<!\r)\n');
end;

class procedure TT10.BodyOf(const pText, pId: string; out pHash, pBody: string);
begin
  var M: TMatch:= TRegEx.Match(pText, '(?s)\{\$REGION ''DB-RAD ' + pId + ' hash=([0-9a-f]{16})''\}\r?\n(.*?)[ \t]*\{\$ENDREGION ''DB-RAD ' + pId + '''\}');
  pHash:= (if M.Success then M.Groups[1].Value else '');
  pBody:= (if M.Success then M.Groups[2].Value else '');
end;

class function TT10.OrmHash(const pBody: string): string;
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    for var C: Char in pBody do
      if not C.IsWhiteSpace then
        Sb.Append(C);
    Result:= THashSHA2.GetHashString(Sb.ToString).Substring(0, HASH_HEX_LEN);
  finally
    Sb.Free;
  end;
end;

class function TT10.RuleIds(const pSrc, pRule: string; pRecurse: Boolean; const pFmtSilent: string): TArray<string>;
begin
  Result:= [pRule + ' has firing controls'];
  for var W: string in TT9.Fire(pSrc, pRule, pRecurse, False) do
    Result:= Result + ['fires ' + W];
  Result:= Result + [Format(pFmtSilent, [pRule])];
end;

class procedure TT10.RuleBlock(pFx: TC4Fx; pRec: TC4Rec; const pSrc, pDb, pCfg, pRule: string; pRecurse, pEnable: Boolean; const pFmtSilent: string; pMinFire: Integer);  // dl:ok too-many-parameters@1c29 -- REVIEWED 2026-12-06 DTEST3: the parameters of the runner per-fixture block, one shared routine for two twins
begin
  var Want: TArray<string>:= TT9.Fire(pSrc, pRule, pRecurse, False);
  var A: TArray<string>:= ['lint-all', '--db', pDb, '--config', pCfg, '--rule', pRule];
  if pEnable then
    A:= A + ['--enable', pRule];
  var Got: TArray<string>:= TT9.Keys(TT3.Finds(pFx, A));
  pRec.Add(pRule + ' has firing controls', Length(Want) >= pMinFire);
  for var W: string in Want do
    pRec.Add('fires ' + W, TT9.Has(Got, W));
  var Extras: TArray<string>:= TT9.Extra(Got, Want);
  pRec.Add(Format(pFmtSilent, [pRule]), Length(Extras) = 0, string.Join(', ', Extras));
end;

class function TT10.CountRule(const pKeys: TArray<string>; const pRule: string): Integer;
begin
  Result:= 0;
  for var K: string in pKeys do
    if K.EndsWith(' ' + pRule, True) then
      Inc(Result);
end;

class function TT10.PlainKeys(pFx: TC4Fx; const pDb, pCfg: string): TArray<string>;
begin
  Result:= TT9.Keys(TT3.Finds(pFx, ['lint-all', '--db', pDb, '--config', pCfg]));
end;

class procedure TT10.CatalogCheck(pFx: TC4Fx; pRec: TC4Rec; const pId, pRule, pCategory: string; pEnabled: Boolean);
begin
  var Cnt: Integer;
  var Cat, Sev, Raw: string;
  var En: Boolean;
  TT9.RuleRow(pFx, pRule, Cnt, Cat, Sev, En, Raw);
  pRec.Add(pId, (Cnt = 1) and SameText(Cat, pCategory) and SameText(Sev, 'warning') and (En = pEnabled), '(' + Raw + ')');
end;

end.
