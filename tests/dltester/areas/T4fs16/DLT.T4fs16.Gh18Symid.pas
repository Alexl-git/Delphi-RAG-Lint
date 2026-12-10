unit DLT.T4fs16.Gh18Symid;

/// <summary>Twin of run_v153_GH18_SYMID.ps1 (GitHub #18 slice 2, 1.53.0): symbol-id reuse on an incremental index. A 20-unit fixture, one edit per scenario; for each edit three databases (R = base + incremental with symbol-id reuse, N = base + incremental with DRAGLINT_NO_SYMBOL_ID_REUSE, F = fresh full index) must not differ (tools\measure\index_db_diff.ps1: R = N where N is right, R = F always, A4); ids of the edited file are kept 100 % on position-only / body-only edits (A1, A9), the hatch keeps none (A8), the DRAGLINT_TEST_SYMID_NO_FP seam must show diff rows on fingerprint-only edits (A5 positive control); CHAIN of incremental runs on one DB, R5 rollback, R3 re-issued id.</summary>
/// <remarks>Twin of run_v153_GH18_SYMID.ps1, check for check: the same 26 scenarios with the same edits, the same R / N / F / seam runs and the same arms (N != F prints a NOTE and skips the "reuse = 1.52" check, as the runner). The engine is spawned (TDLProcess on TDLPaths.EngineExe) because the scenarios set per-run environment variables; the runner's pwsh call of index_db_diff.ps1 is a pwsh spawn here too (it is the product's own tool, not part of the runner). The runner's python-turned-PowerShell probes (Gh18SqlHelpers.ps1: keyed ids, R5 digest, top symbol, id state) are native here through TT4fSqlite on scratch DBs only. Checks the runner prints only on failure (the edit applies, POSITIVE CONTROL compared) are asserted positively. Scratch from TC4Fx. Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v153_GH18_SYMID.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16Gh18SymidTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FSrc: string;
    FScratch: string;
    FControlsRun, FControlsShowing: Integer;
    function Engine(const pArgs: array of string; const pEnvName, pEnvVal: string): string;
    function Diff(const pA, pB: string; out pCode: Integer): string; overload;
    function Diff(const pA, pB: string; out pCode: Integer; out pRows: TArray<string>): string; overload;
    procedure Scenario(const pSc: TObject; const pDbBase: string);
    procedure Chain(const pDbBase: string);
    procedure RollbackR5(const pDbBase: string);
    procedure ReissueR3(const pDbBase: string);
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S16Gh18SymidCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs1.Sqlite,
  DLT.T4fs16.Common,
  DLT.T4fs16.SymidFix;

type
  /// <summary>One scenario row of the runner's $scenarios table.</summary>
  TSc = class
  public
    Id, Name, FileName, LogRx: string;
    Edits, Known: TArray<string>;
    Names: Integer;
    KeepAll, Control, Hatch: Boolean;
    constructor Create(const pId, pName, pFile: string; const pEdits: array of string);
    function Tag: string;
  end;

const
  CrLf = #13#10;
  ReuseRx = 'symbol-id reuse: (\d+) kept, (\d+) changed, (\d+) added, (\d+) removed in (\d+) file\(s\); (\d+) name\(s\) in the name scope';
  EngineTimeoutMs = 600000;
  HeadLen = 700;
  MinBaseEdges = 15;
  FieldSep = #31;
  RowSep = #30;
  RuleCacheVar = 'DRAGLINT_RULE_CACHE';
  HatchVar = 'DRAGLINT_NO_SYMBOL_ID_REUSE';
  NoFpVar = 'DRAGLINT_TEST_SYMID_NO_FP';
  KnownRegressedIds = 'S8,S15,S16,S17,S18,S22';
  ChainIds: array[0..6] of string = ('S3', 'S6', 'S9', 'S12', 'S13', 'S14', 'REVERT');
  IdSanity = 'SANITY: the fixture base index holds call edges (an empty A/B proves nothing)';

constructor TSc.Create(const pId, pName, pFile: string; const pEdits: array of string);
begin
  inherited Create;
  Id:= pId;
  Name:= pName;
  FileName:= pFile;
  Edits:= nil;
  for var E: string in pEdits do
    Edits:= Edits + [E];
end;

function TSc.Tag: string;
begin
  Result:= Id + ' ' + Name;
end;

/// <summary>The runner's $scenarios table (Id, Name, File, Edits as find / replace pairs, flags).</summary>
function BuildScenarios: TObjectList<TSc>;
begin
  var List: TObjectList<TSc>:= TObjectList<TSc>.Create(True);
  var Add: TFunc<string, string, string, TArray<string>, TSc>:=
    function(pId, pName, pFile: string; pEdits: TArray<string>): TSc
    begin
      Result:= TSc.Create(pId, pName, pFile, pEdits);
      List.Add(Result);
    end;
  Add('S1', 'blank line at the top of a leaf unit', 'uLeaf.pas', ['unit uLeaf;', CrLf + 'unit uLeaf;']).KeepAll:= True;
  Add('S2', 'body-only edit of a routine another unit calls', 'uLeaf.pas', ['Result := Total + Ord(mdOne);', 'Result := Total + Ord(mdOne) + 0;']).KeepAll:= True;
  Add('S3', 'overload inserted before a called overload', 'uUtil.pas', ['function Over(AValue: Integer): Integer; overload;',
    'function Over(AValue: Double): Integer; overload;' + CrLf + 'function Over(AValue: Integer): Integer; overload;',
    'function Over(AValue: Integer): Integer;' + CrLf + 'begin',
    'function Over(AValue: Double): Integer;' + CrLf + 'begin' + CrLf + '  Result := 0;' + CrLf + 'end;' + CrLf + CrLf + 'function Over(AValue: Integer): Integer;' + CrLf + 'begin']);
  Add('S4', 'parameter type change of a called routine', 'uUtil.pas', ['function Helper(AValue: Integer): Integer;', 'function Helper(AValue: Int64): Integer;']);
  Add('S5', 'field type change under X.Field.Method', 'uUtil.pas', ['    Field: TData;', '    Field: TOther;']);
  Add('S6', 'property accessor renamed', 'uUtil.pas', ['property A: TData read FA;', 'property A: TData read GetA;']);
  Add('S6b', 'property type change under X.P.Method', 'uUtil.pas', ['property P: TData read FA;', 'property P: TOther read FA;']).Control:= True;
  Add('S7', 'routine renamed that other units call', 'uUtil.pas', ['Doomed', 'Doomed2']);
  Add('S8', 'type withdrawn', 'uKid.pas', ['  TGone = class' + CrLf + '  public' + CrLf + '    procedure Bye;' + CrLf + '  end;' + CrLf, '',
    'procedure TGone.Bye;' + CrLf + 'begin' + CrLf + 'end;' + CrLf, '']);
  Add('S9', 'type added with an ancestor in another unit', 'uKid.pas', ['  TGone = class', '  TKid2 = class(TBase)' + CrLf + '  end;' + CrLf + CrLf + '  TGone = class']);
  Add('S10a', 'edit of an include host', 'uHost.pas', ['Shared := AValue;', 'Shared := AValue + 0;']);
  Add('S10b', 'edit of the include', 'uBody.inc', ['Helper(AValue);', 'Helper(AValue) + 0;']);
  Add('S11', 'blank line over a redeclared property Foo;', 'uDesc.pas', ['unit uDesc;', CrLf + 'unit uDesc;']);
  Add('S12', 'enum value added', 'uUtil.pas', ['(mdOne, mdTwo)', '(mdOne, mdTwo, mdThree)']);
  Add('S13', 'routine deleted whose callers stay', 'uUtil.pas', ['function Doomed(AValue: Integer): Integer;' + CrLf + CrLf, CrLf,
    'function Doomed(AValue: Integer): Integer;' + CrLf + 'begin' + CrLf + '  Result := AValue - 1;' + CrLf + 'end;' + CrLf, '']);
  Add('S14', 'hub body-only edit', 'uUtil.pas', ['Result := AValue * 2;', 'Result := AValue * 3;']).KeepAll:= True;
  Add('S15', 'class ancestor changed under K.Method', 'uKid.pas', ['TKid = class(TBase)', 'TKid = class(TOther)']).Control:= True;
  Add('S16', 'head of a 12-hop receiver chain changes type', 'uChain.pas', ['    N2: TC2;', '    N2: Integer;']);
  var S17: TSc:= Add('S17', 'field type change under an inline var, a with, an overload argument', 'uChain.pas',
    ['    Item: TDt;', '    Item: TOt;', '    List: TArray<TDt>;', '    List: TArray<TOt>;']);
  S17.LogRx:= 'by typed use in [1-9]';
  Add('S18', 'function result change under an inline var', 'uChain.pas', ['function Make: TDt;', 'function Make: TOt;', 'function TBox.Make: TDt;', 'function TBox.Make: TOt;']);
  Add('S19', 'ancestor changed, both ancestors in the file', 'uChain.pas', ['TLocalKid = class(TLocalAnc)', 'TLocalKid = class(TLocalAnc2)']);
  Add('S20', 'class helper retargeted', 'uChain.pas', ['class helper for TDt', 'class helper for TOt']);
  Add('S21', 'type alias retargeted', 'uChain.pas', ['TAlias = TDt;', 'TAlias = TOt;']);
  var S22: TSc:= Add('S22', 'added field hides an inherited one', 'uChain.pas', ['  public' + CrLf + '    procedure Dummy;',
    '  public' + CrLf + '    Field: TOt;' + CrLf + '    Items: TArray<TOt>;' + CrLf + '    procedure Dummy;']);
  S22.LogRx:= 'follow-up pass 1';
  Add('S23', 'field with a common name added', 'uChain.pas', ['    Item: TDt;', '    Item: TDt;' + CrLf + '    Count: Integer;']).Names:= 1;
  Add('HATCH', 'blank line, DRAGLINT_NO_SYMBOL_ID_REUSE=1', 'uLeaf.pas', ['unit uLeaf;', CrLf + 'unit uLeaf;']).Hatch:= True;
  Result:= List;
end;

/// <summary>The check label the runner prints for "$tag: ..." plus a suffix.</summary>
function Lbl(const pSc: TSc; const pText: string): string;
begin
  Result:= pSc.Tag + ': ' + pText;
end;

/// <summary>Every check id the twin registers (the runner's PASS lines of the 1.67 battery log plus the failure-only arms asserted positively).</summary>
function BuildIds: TArray<string>;
begin
  var Ids: TArray<string>:= nil;
  var Add: TProc<string>:= procedure(pLabel: string) begin Ids:= Ids + [pLabel]; end;
  var Sc: TObjectList<TSc>:= BuildScenarios;
  try
    Add(IdSanity);
    for var S: TSc in Sc do
    begin
      Add(Lbl(S, 'the edit applies'));
      Add(Lbl(S, 'run R took the SCOPED path'));
      if not (',' + KnownRegressedIds + ',').Contains(',' + S.Id + ',') then
        Add(Lbl(S, 'reuse = 1.52 delete + insert (0 diff rows)'));
      Add(Lbl(S, 'reuse incremental = full reindex (0 diff rows)'));
      if S.Names > 0 then
        Add(Lbl(S, IntToStr(S.Names) + ' name(s) in the name scope (no closure over names)'));
      if S.LogRx <> '' then
        Add(Lbl(S, 'the log says /' + S.LogRx + '/'));
      if S.KeepAll then
      begin
        Add(Lbl(S, 'A1 every symbol id of the file kept'));
        Add(Lbl(S, 'A9 shape -- 0 changed / added / removed, 0 names in the name scope'));
      end;
      if S.Hatch then
      begin
        Add(Lbl(S, 'A8 the hatch keeps no id (delete + insert)'));
        Add(Lbl(S, 'A8 the hatch prints no reuse line'));
      end;
      if S.Control then
        Add(Lbl(S, 'POSITIVE CONTROL compared'));
    end;
  finally
    Sc.Free;
  end;
  for var Id: string in ChainIds do
  begin
    if Id <> 'REVERT' then
      Add('CHAIN ' + Id + ': the edit applies');
    Add('CHAIN after ' + Id + ': cumulative reuse = full reindex (0 diff rows)');
  end;
  Add('R5: the edit applies');
  Add('R5: the write of uChain failed and was reported (else nothing rolled back)');
  Add('R5: the rolled-back file kept its symbols, ids, foreign refs and call edges byte for byte; no FK violation');
  Add('R5: the run after the failed one = full reindex (0 diff rows)');
  Add('R3: the highest symbol id of the base is uZLast.ZLast');
  Add('R3: the run took the SCOPED path');
  Add('R3: the id was handed out again in the same run (else this proves nothing)');
  Add('R3: no row of the untouched caller, no ORM link and no ancestor edge names the re-issued id');
  Add('R3: incremental = full reindex (0 diff rows)');
  Add('POSITIVE CONTROL (A5): the NO_FP seam shows diff rows on at least one fingerprint-only edit (2 of 2)');
  Result:= Ids;
end;

/// <summary>Removes a DB with its WAL / SHM side files (the runner's Remove-Db).</summary>
procedure RemoveDb(const pDb: string);
begin
  for var Suffix: string in ['', '-wal', '-shm'] do
    if TFile.Exists(pDb + Suffix) then
      TFile.Delete(pDb + Suffix);  // dl:ok stat-gated-destructive@c727 -- REVIEWED 2026-12-09 DTEST4F: the runner's own Test-Path + Delete of its scratch DB side files; TFile.Delete raises on a real failure
end;

/// <summary>The runner's Copy-Db: the main file only, over a removed target.</summary>
procedure CopyDb(const pFrom, pTo: string);
begin
  RemoveDb(pTo);
  TFile.Copy(pFrom, pTo, True);
end;

/// <summary>The runner's $want = @($x | Sort-Object) joined by LF (the KNOWN-difference comparison).</summary>
function SortedJoin(const pRows: TArray<string>): string;
begin
  var L: TArray<string>:= Copy(pRows);
  TArray.Sort<string>(L);
  Result:= string.Join(#10, L);
end;

/// <summary>A prefix of a long engine output for a failure detail.</summary>
function Head(const pText: string): string;
begin
  Result:= Copy(pText, 1, HeadLen);
end;

/// <summary>The runner's Get-GhKeyedIds: id by identity key (kind, lower(qname), signature unless a property, occurrence) of one file's symbols.</summary>
function KeyedIds(const pDb, pSuffix: string): TDictionary<string, Int64>;
begin
  Result:= TDictionary<string, Int64>.Create;
  var Esc: string:= pSuffix.ToLowerInvariant.Replace('''', '''''');
  var Raw: string:= TT4fSqlite.Scalar(TT4fDb.Guard(pDb),
    'select coalesce(group_concat(x, char(30)), '''') from (select s.id || char(31) || coalesce(s.kind, '''') || char(31) || lower(coalesce(s.qualified_name, '''')) || char(31) || ' +
    'coalesce(s.signature, '''') as x from symbols s join files f on f.id = s.file_id where lower(f.path) like ''%' + Esc + ''' order by s.id)');
  var Occ: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    if Raw <> '' then
      for var Row: string in Raw.Split([RowSep]) do
      begin
        var F: TArray<string>:= Row.Split([FieldSep]);
        var Sg: string:= (if SameText(F[1], 'property') then '' else F[3]);
        var T: string:= F[1] + #9 + F[2] + #9 + Sg;
        var N: Integer:= 0;
        if not Occ.TryGetValue(T, N) then
          N:= 0;
        Occ.AddOrSetValue(T, N + 1);
        Result.AddOrSetValue(T + #9 + IntToStr(N), StrToInt64(F[0]));
      end;
  finally
    Occ.Free;
  end;
end;

/// <summary>The runner's Get-IdKeep: kept / both / base / after counts of a file's ids between two DBs.</summary>
procedure IdKeep(const pA, pB, pFile: string; out pKept, pBase, pAfter: Integer; out pText: string);
begin
  var Ka: TDictionary<string, Int64>:= KeyedIds(pA, pFile);
  var Kb: TDictionary<string, Int64>:= KeyedIds(pB, pFile);
  try
    var Both: Integer:= 0;
    pKept:= 0;
    for var K: string in Ka.Keys do
    begin
      var V: Int64;
      if Kb.TryGetValue(K, V) then
      begin
        Inc(Both);
        if V = Ka[K] then
          Inc(pKept);
      end;
    end;
    pBase:= Ka.Count;
    pAfter:= Kb.Count;
    pText:= Format('kept=%d both=%d base=%d after=%d', [pKept, Both, pBase, pAfter]);
  finally
    Ka.Free;
    Kb.Free;
  end;
end;

/// <summary>The runner's Get-GhRowText digest part: every row of a query as quote()d columns, ordered as given, in one string.</summary>
function RowsText(const pDb, pTable, pAlias, pRest: string): string;
begin
  var Cols: string:= TT4fSqlite.Scalar(TT4fDb.Guard(pDb), 'select group_concat(''quote(' + pAlias + '.'' || name || '')'', '' || char(31) || '') from pragma_table_info(''' + pTable + ''')');
  Result:= TT4fSqlite.Scalar(TT4fDb.Guard(pDb), 'select coalesce(group_concat(x, char(30)), '''') from (select ' + Cols + ' as x from ' + pRest + ')');  // dl:ok sql-injection-concat@ebdc -- REVIEWED 2026-12-09 DTEST4F: table, alias and clause are literals of this unit, queried on a scratch DB with the staged sqlite3.dll
end;

/// <summary>The runner's Get-GhR5Show: a digest of the rows a rolled-back transaction must leave untouched, plus the foreign-key violation count.</summary>
function R5Show(const pDb: string): string;
begin
  var Txt: string:=
    RowsText(pDb, 'symbols', 's', 'symbols s join files f on f.id = s.file_id where lower(f.path) like ''%uchain.pas'' order by s.id') + #10 +
    RowsText(pDb, 'refs', 'r', 'refs r join files f on f.id = r.file_id where lower(f.path) like ''%uchainuse.pas'' order by r.id') + #10 +
    RowsText(pDb, 'call_edges', 'e', 'call_edges e join refs r on r.id = e.ref_id join files f on f.id = r.file_id where lower(f.path) like ''%uchainuse.pas'' order by e.ref_id');
  var Fk: string:= TT4fSqlite.Scalar(TT4fDb.Guard(pDb), 'select count(*) from pragma_foreign_key_check');
  Result:= 'rows=' + IntToStr(Txt.Length) + ' text=' + Txt + ' fk=' + Fk;
end;

/// <summary>The runner's Get-GhTopSymbol: "id qualified_name" of the highest symbol id.</summary>
function TopSymbol(const pDb: string): string;
begin
  Result:= TT4fSqlite.Scalar(TT4fDb.Guard(pDb), 'select id || '' '' || qualified_name from symbols order by id desc limit 1');
end;

/// <summary>The runner's Get-GhIdState: what an id names now and how many stale rows of uZCall / ORM links / ancestor edges still point at it.</summary>
function IdState(const pDb: string; pId: Int64): string;
begin
  var Db: string:= TT4fDb.Guard(pDb);
  var N: Int64:= 0;
  var Q: string:= TT4fSqlite.Scalar(Db, 'select qualified_name from symbols where id = ' + IntToStr(pId));
  N:= N + StrToInt64(TT4fSqlite.Scalar(Db, 'select count(*) from refs x join refs r on r.id = x.id join files f on f.id = r.file_id where x.symbol_id = ' + IntToStr(pId) + ' and lower(f.path) like ''%uzcall.pas'''));
  N:= N + StrToInt64(TT4fSqlite.Scalar(Db, 'select count(*) from call_edges x join refs r on r.id = x.ref_id join files f on f.id = r.file_id where x.target_symbol_id = ' + IntToStr(pId) + ' and lower(f.path) like ''%uzcall.pas'''));
  if TT4fSqlite.Scalar(Db, 'select count(*) from sqlite_master where name = ''orm_links''') <> '0' then
    N:= N + StrToInt64(TT4fSqlite.Scalar(Db, 'select count(*) from orm_links where delphi_symbol_id = ' + IntToStr(pId) + ' or sql_symbol_id = ' + IntToStr(pId)));
  N:= N + StrToInt64(TT4fSqlite.Scalar(Db, 'select count(*) from type_ancestors where ancestor_symbol_id = ' + IntToStr(pId)));
  Result:= 'now=' + (if Q <> '' then Q else '-') + ' stale=' + IntToStr(N);
end;

/// <summary>Writes a fixture file ASCII with CRLF (the runner's Write-Ascii).</summary>
procedure WriteAscii(const pPath, pText: string);
begin
  TFile.WriteAllText(pPath, pText.Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.ASCII);
end;

/// <summary>Sets or clears one environment variable of this process (nil value clears).</summary>
procedure SetEnv(const pName, pValue: string);
begin
  if pValue = '' then
    Win32Check(SetEnvironmentVariable(PChar(pName), nil))
  else
    Win32Check(SetEnvironmentVariable(PChar(pName), PChar(pValue)));
end;

function TDLT4fs16Gh18SymidTest.Engine(const pArgs: array of string; const pEnvName, pEnvVal: string): string;
begin
  if pEnvName <> '' then
    SetEnv(pEnvName, pEnvVal);
  try
    Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, FFx.Work, EngineTimeoutMs).Both;
  finally
    if pEnvName <> '' then
      SetEnv(pEnvName, '');
  end;
end;

function TDLT4fs16Gh18SymidTest.Diff(const pA, pB: string; out pCode: Integer): string;
begin
  var Rows: TArray<string>;
  Result:= Diff(pA, pB, pCode, Rows);
end;

function TDLT4fs16Gh18SymidTest.Diff(const pA, pB: string; out pCode: Integer; out pRows: TArray<string>): string;
begin
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tools\measure\index_db_diff.ps1'), pA, pB], FFx.Work, EngineTimeoutMs);
  pCode:= R.ExitCode;
  pRows:= nil;
  for var Line: string in R.Both.Split([#10]) do
    if TT16.Rx(Line, '^\s+[AB] \(') then
      pRows:= pRows + [Line.Trim];
  Result:= Head(R.Both);
  if (pCode <> 0) and (pCode <> 1) then
    Result:= 'index_db_diff exit ' + IntToStr(pCode) + ' -- NOT a comparison ' + Result;
end;

procedure TDLT4fs16Gh18SymidTest.Scenario(const pSc: TObject; const pDbBase: string);
begin
  var Sc: TSc:= TSc(pSc);
  var FileP: string:= TPath.Combine(FSrc, Sc.FileName);
  var Keep: string:= TPath.Combine(FScratch, Sc.FileName + '.orig');
  TFile.Copy(FileP, Keep, True);
  var Text: string:= TFile.ReadAllText(FileP, TEncoding.ASCII);
  var Applies: Boolean:= True;
  for var P: Integer:= 0 to Length(Sc.Edits) div 2 - 1 do
  begin
    if not Text.Contains(Sc.Edits[P * 2]) then
    begin
      Applies:= False;
      Break;
    end;
    Text:= Text.Replace(Sc.Edits[P * 2], Sc.Edits[P * 2 + 1]);
  end;
  FRec.Add(Lbl(Sc, 'the edit applies'), Applies, 'an edit text is not in ' + Sc.FileName);
  if not Applies then
    Exit;
  WriteAscii(FileP, Text);
  var DbR: string:= TPath.Combine(FScratch, 'r.sqlite');
  var DbN: string:= TPath.Combine(FScratch, 'n.sqlite');
  var DbF: string:= TPath.Combine(FScratch, 'f.sqlite');
  CopyDb(pDbBase, DbR);
  CopyDb(pDbBase, DbN);
  RemoveDb(DbF);
  var OutR: string:= (if Sc.Hatch then Engine(['index', FSrc, '--db', TT4fDb.Guard(DbR)], HatchVar, '1') else Engine(['index', FSrc, '--db', TT4fDb.Guard(DbR)], '', ''));
  Engine(['index', FSrc, '--db', TT4fDb.Guard(DbN)], HatchVar, '1');
  Engine(['index', FSrc, '--db', TT4fDb.Guard(DbF)], '', '');

  FRec.Add(Lbl(Sc, 'run R took the SCOPED path'), TT16.Rx(OutR, 'starting SCOPED pass'), Head(OutR));
  var CodeRN, CodeRF, CodeNF: Integer;
  var RowsRF: TArray<string>;
  var TextRN: string:= Diff(DbR, DbN, CodeRN);
  var TextRF: string:= Diff(DbR, DbF, CodeRF, RowsRF);
  Diff(DbN, DbF, CodeNF);
  if CodeNF = 0 then
    FRec.Add(Lbl(Sc, 'reuse = 1.52 delete + insert (0 diff rows)'), CodeRN = 0, TextRN);
  if Length(Sc.Known) > 0 then
    FRec.Add(Lbl(Sc, 'KNOWN DIFFERENCE (a 1.52 incremental defect) is exactly the pinned ' + IntToStr(Length(Sc.Known)) + ' row(s)'), (CodeRF = 1) and (SortedJoin(Sc.Known) = SortedJoin(RowsRF)), SortedJoin(RowsRF))
  else
    FRec.Add(Lbl(Sc, 'reuse incremental = full reindex (0 diff rows)'), CodeRF = 0, TextRF);
  var M: TMatch:= TRegEx.Match(OutR, ReuseRx, [roIgnoreCase]);
  if Sc.Names > 0 then
  begin
    var N: Integer:= -1;
    if M.Success then
      N:= StrToInt(M.Groups[6].Value);
    FRec.Add(Lbl(Sc, IntToStr(Sc.Names) + ' name(s) in the name scope (no closure over names)'), N = Sc.Names, IntToStr(N));
  end;
  if Sc.LogRx <> '' then
    FRec.Add(Lbl(Sc, 'the log says /' + Sc.LogRx + '/'), TT16.Rx(OutR, Sc.LogRx), Head(OutR));

  var Kept, Base, After: Integer;
  var KText: string;
  IdKeep(pDbBase, DbR, Sc.FileName, Kept, Base, After, KText);
  if Sc.KeepAll then
  begin
    FRec.Add(Lbl(Sc, 'A1 every symbol id of the file kept'), (Base > 0) and (Kept = Base) and (After = Base), KText);
    var Ok: Boolean:= False;
    var M2: TMatch:= TRegEx.Match(OutR, ReuseRx, [roIgnoreCase]);
    if M2.Success then
      Ok:= (StrToInt(M2.Groups[2].Value) = 0) and (StrToInt(M2.Groups[3].Value) = 0) and (StrToInt(M2.Groups[4].Value) = 0) and (StrToInt(M2.Groups[6].Value) = 0);
    FRec.Add(Lbl(Sc, 'A9 shape -- 0 changed / added / removed, 0 names in the name scope'), Ok, Head(OutR));
  end;
  if Sc.Hatch then
  begin
    FRec.Add(Lbl(Sc, 'A8 the hatch keeps no id (delete + insert)'), (Base > 0) and (Kept = 0), KText);
    FRec.Add(Lbl(Sc, 'A8 the hatch prints no reuse line'), not TT16.Rx(OutR, 'symbol-id reuse:'), Head(OutR));
  end;
  if Sc.Control then
  begin
    var DbC: string:= TPath.Combine(FScratch, 'c.sqlite');
    CopyDb(pDbBase, DbC);
    Engine(['index', FSrc, '--db', TT4fDb.Guard(DbC)], NoFpVar, '1');
    var CodeC: Integer;
    var TextC: string:= Diff(DbC, DbN, CodeC);
    Inc(FControlsRun);
    if CodeC = 1 then
      Inc(FControlsShowing);
    FRec.Add(Lbl(Sc, 'POSITIVE CONTROL compared'), (CodeC = 0) or (CodeC = 1), TextC);
  end;
  TFile.Copy(Keep, FileP, True);
end;

procedure TDLT4fs16Gh18SymidTest.Chain(const pDbBase: string);
begin
  var DbK: string:= TPath.Combine(FScratch, 'k.sqlite');
  var DbF: string:= TPath.Combine(FScratch, 'f.sqlite');
  CopyDb(pDbBase, DbK);
  var Orig: TDictionary<string, string>:= TDictionary<string, string>.Create;
  var Sc: TObjectList<TSc>:= BuildScenarios;
  try
    for var Id: string in ChainIds do
    begin
      if Id = 'REVERT' then
      begin
        for var Pair: TPair<string, string> in Orig do
          TFile.WriteAllText(Pair.Key, Pair.Value, TEncoding.ASCII);
      end
      else
      begin
        var S: TSc:= nil;
        for var C: TSc in Sc do
          if C.Id = Id then
            S:= C;
        var FileP: string:= TPath.Combine(FSrc, S.FileName);
        var Text: string:= TFile.ReadAllText(FileP, TEncoding.ASCII);
        if not Orig.ContainsKey(FileP) then
          Orig.Add(FileP, Text);
        var Applies: Boolean:= True;
        for var P: Integer:= 0 to Length(S.Edits) div 2 - 1 do
        begin
          if not Text.Contains(S.Edits[P * 2]) then
            Applies:= False;
          Text:= Text.Replace(S.Edits[P * 2], S.Edits[P * 2 + 1]);
        end;
        FRec.Add('CHAIN ' + Id + ': the edit applies', Applies, 'an edit text is not in ' + S.FileName);
        WriteAscii(FileP, Text);
      end;
      Engine(['index', FSrc, '--db', TT4fDb.Guard(DbK)], '', '');
      RemoveDb(DbF);
      Engine(['index', FSrc, '--db', TT4fDb.Guard(DbF)], '', '');
      var Code: Integer;
      var DText: string:= Diff(DbK, DbF, Code);
      FRec.Add('CHAIN after ' + Id + ': cumulative reuse = full reindex (0 diff rows)', Code = 0, DText);
    end;
  finally
    Sc.Free;
    Orig.Free;
  end;
end;

procedure TDLT4fs16Gh18SymidTest.RollbackR5(const pDbBase: string);
begin
  var DbK: string:= TPath.Combine(FScratch, 'k.sqlite');
  var DbF: string:= TPath.Combine(FScratch, 'f.sqlite');
  CopyDb(pDbBase, DbK);
  var FChain: string:= TPath.Combine(FSrc, 'uChain.pas');
  var FKid: string:= TPath.Combine(FSrc, 'uKid.pas');
  var OChain: string:= TFile.ReadAllText(FChain, TEncoding.ASCII);
  var OKid: string:= TFile.ReadAllText(FKid, TEncoding.ASCII);
  var Before: string:= R5Show(DbK);
  TT4fSqlite.Exec(TT4fDb.Guard(DbK), 'create trigger symid_boom before insert on refs when new.name_text = ''Boom'' begin select raise(abort, ''symid r5 boom''); end');
  var NChain: string:= OChain.Replace('AncPing', 'AncPang').Replace('TLocalKid = class(TLocalAnc)', 'TLocalKid = class(TLocalAnc2)').Replace('    Item: TDt;', '    Item: TOt;').
    Replace('procedure TSub.Dummy;' + CrLf + 'begin' + CrLf, 'procedure TSub.Dummy;' + CrLf + 'begin' + CrLf + '  Boom;' + CrLf);
  FRec.Add('R5: the edit applies', NChain.Contains('Boom;') and NChain.Contains('AncPang'), '');
  WriteAscii(FChain, NChain);
  WriteAscii(FKid, OKid.Replace('  TGone = class', '  TKid2 = class(TBase)' + CrLf + '  end;' + CrLf + CrLf + '  TGone = class'));
  var OutK: string:= Engine(['index', FSrc, '--db', TT4fDb.Guard(DbK)], '', '');
  FRec.Add('R5: the write of uChain failed and was reported (else nothing rolled back)', TT16.Rx(OutK, 'symid r5 boom'), Head(OutK));
  var After: string:= R5Show(DbK);
  FRec.Add('R5: the rolled-back file kept its symbols, ids, foreign refs and call edges byte for byte; no FK violation', SameText(Before, After) and TT16.Rx(After, ' fk=0$'), Head(Before) + ' / ' + Head(After));
  TT4fSqlite.Exec(TT4fDb.Guard(DbK), 'drop trigger symid_boom');
  Engine(['index', FSrc, '--db', TT4fDb.Guard(DbK)], '', '');
  RemoveDb(DbF);
  Engine(['index', FSrc, '--db', TT4fDb.Guard(DbF)], '', '');
  var Code: Integer;
  var DText: string:= Diff(DbK, DbF, Code);
  FRec.Add('R5: the run after the failed one = full reindex (0 diff rows)', Code = 0, DText);
  TFile.WriteAllText(FChain, OChain, TEncoding.ASCII);
  TFile.WriteAllText(FKid, OKid, TEncoding.ASCII);
end;

procedure TDLT4fs16Gh18SymidTest.ReissueR3(const pDbBase: string);
begin
  var DbK: string:= TPath.Combine(FScratch, 'k.sqlite');
  var DbF: string:= TPath.Combine(FScratch, 'f.sqlite');
  CopyDb(pDbBase, DbK);
  var FLast: string:= TPath.Combine(FSrc, 'uZLast.pas');
  var FNew: string:= TPath.Combine(FSrc, 'uZNew.pas');
  var OLast: string:= TFile.ReadAllText(FLast, TEncoding.ASCII);
  var Top: string:= TopSymbol(DbK);
  FRec.Add('R3: the highest symbol id of the base is uZLast.ZLast', TT16.Rx(Top, '^\d+ uZLast\.ZLast$'), Top);
  WriteAscii(FLast, OLast.Replace('function ZLast: Integer;' + CrLf + CrLf + 'impl', 'impl').Replace('function ZLast: Integer;' + CrLf + 'begin' + CrLf + '  Result := 0;' + CrLf + 'end;' + CrLf, ''));
  WriteAscii(FNew, 'unit uZNew;' + CrLf + CrLf + 'interface' + CrLf + CrLf + 'function ZNew: Integer;' + CrLf + CrLf + 'implementation' + CrLf + CrLf + 'function ZNew: Integer;' + CrLf + 'begin' + CrLf + '  Result := 1;' + CrLf + 'end;' + CrLf + CrLf + 'end.' + CrLf);
  var OutK: string:= Engine(['index', FSrc, '--db', TT4fDb.Guard(DbK)], '', '');
  FRec.Add('R3: the run took the SCOPED path', TT16.Rx(OutK, 'starting SCOPED pass'), Head(OutK));
  var St: string:= IdState(DbK, StrToInt64(Top.Split([' '])[0]));
  FRec.Add('R3: the id was handed out again in the same run (else this proves nothing)', TT16.Rx(St, '^now=uZNew'), St);
  FRec.Add('R3: no row of the untouched caller, no ORM link and no ancestor edge names the re-issued id', TT16.Rx(St, ' stale=0$'), St);
  RemoveDb(DbF);
  Engine(['index', FSrc, '--db', TT4fDb.Guard(DbF)], '', '');
  var Code: Integer;
  var DText: string:= Diff(DbK, DbF, Code);
  FRec.Add('R3: incremental = full reindex (0 diff rows)', Code = 0, DText);
  TFile.WriteAllText(FLast, OLast, TEncoding.ASCII);
  TFile.Delete(FNew);
end;

procedure TDLT4fs16Gh18SymidTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t16gh18');
  FScratch:= FFx.Work;
  FSrc:= FFx.P('src');
  TDirectory.CreateDirectory(FSrc);
  FControlsRun:= 0;
  FControlsShowing:= 0;
  var OldCache: string:= GetEnvironmentVariable(RuleCacheVar);
  SetEnv(RuleCacheVar, '0');
  var Sc: TObjectList<TSc>:= BuildScenarios;
  try
    WriteSymidFixture(FSrc);
    var DbBase: string:= TPath.Combine(FScratch, 'base.sqlite');
    Engine(['index', FSrc, '--db', TT4fDb.Guard(DbBase)], '', '');
    var Cnt: string:= Engine(['sql', '--query', 'SELECT count(*) AS n FROM call_edges', '--db', TT4fDb.Guard(DbBase), '--json'], '', '');
    var BaseEdges: Integer:= 0;
    var Mt: TMatch:= TRegEx.Match(Cnt, '"rows"\s*:\s*\[\s*\[\s*(\d+)', [roIgnoreCase]);
    if Mt.Success then
      BaseEdges:= StrToInt(Mt.Groups[1].Value);
    FRec.Add(IdSanity, BaseEdges >= MinBaseEdges, 'edges=' + IntToStr(BaseEdges));
    for var S: TSc in Sc do
      Scenario(S, DbBase);
    Chain(DbBase);
    RollbackR5(DbBase);
    ReissueR3(DbBase);
    if FControlsRun > 0 then
      FRec.Add('POSITIVE CONTROL (A5): the NO_FP seam shows diff rows on at least one fingerprint-only edit (' + IntToStr(FControlsShowing) + ' of ' + IntToStr(FControlsRun) + ')',
        FControlsShowing >= 1, 'seam not honoured, or index_db_diff cannot see a stale binding');
  finally
    SetEnv(RuleCacheVar, OldCache);
    Sc.Free;
  end;
end;

procedure TDLT4fs16Gh18SymidTest.TearDownFixture;
begin
  FRec.Free;
  FFx.Free;
end;

procedure TDLT4fs16Gh18SymidTest.T1S16Gh18SymidCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S16Gh18SymidCheck', BuildIds);
  TDUnitX.RegisterTestFixture(TDLT4fs16Gh18SymidTest);

end.
