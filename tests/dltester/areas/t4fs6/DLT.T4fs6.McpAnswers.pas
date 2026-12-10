unit DLT.T4fs6.McpAnswers;

/// <summary>Twin of run_mcp_answers.ps1 (Gitea drag-lint #31, #33, #34; 2026-10-15): what the MCP server answers and that it stays up. M1 find_callers
/// answers from the call graph (TA.Run lists only CallA; Run does not list NoCall whose LOCAL Run is written and read; the CLI find-callers
/// --resolved keeps no [callback] for the local read). M3 a tool that raises answers isError and the next call is still answered. M4 a db argument
/// at an OLD schema is refused with the reason and that DB is not migrated (the runner's byte patch of schema_version is ported, no python). M6
/// get_context_bundle and `context --format json` return the content (slice) and keep the summary keys. M5 a file changed after indexing adds the
/// freshness note as a second text item, naming `index --project` for a project DB and the folder form for a library DB. M7 rename_symbol
/// dry_run=false still rewrites the sources with the store opened read-only and leaves the index DB byte-identical (the dry run is the control).</summary>
/// <remarks>26 tests, 1:1 with the runner's Check lines. Scripted `serve` sessions (TT4fRpc.McpSession, stdin from file) on scratch fixture DBs
/// indexed with `index --project`; DRAGLINT_RENAME_TEST_UNGATED is scoped around the fixture. Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_mcp_answers.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6McpAnswersTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1McpAnswersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common,
  DLT.T4fs6.Common;

const
  ID_SANE = 'SANITY: fixture indexed';
  ID_M1A = 'M1 find_callers TA.Run lists CallA';
  ID_M1B = 'M1 ... and not CallB (the caller of TB.Run)';
  ID_M1C = 'M1 find_callers Run lists both real callers';
  ID_M1D = 'M1 ... and not NoCall, whose LOCAL Run is written and read';
  ID_M1E = 'M1 the CLI''s find-callers --resolved no longer calls the local''s read a [callback]';
  ID_M3A = 'M3 a tool that raises answers isError true';
  ID_M3B = 'M3 ... and the server still answers the next call';
  ID_M6A = 'M6 (#32) get_context_bundle returns the slice, not only its count';
  ID_M6B = 'M6 ... and keeps the summary keys';
  ID_M6C = 'M6 the CLI context --format json carries the same content';
  ID_M4A = 'M4 control: the copy was aged to v22';
  ID_M4B = 'M4 an old-schema db is refused, naming the schema';
  ID_M4C = 'M4 ... and NOT migrated (still v22)';
  ID_M7S = 'M7 SANITY: rename fixture indexed';
  ID_M7A = 'M7 control: the dry run lists edits and applies none';
  ID_M7B = 'M7 control: ... and the sources are untouched';
  ID_M7C = 'M7 rename_symbol dry_run=false answers applied, no error';
  ID_M7D = 'M7 ... the declaring unit is rewritten';
  ID_M7E = 'M7 ... and so is the calling unit';
  ID_M7F = 'M7 ... and the index DB is byte-identical (read-only store)';
  ID_M5A = 'M5 the answer stays the first item';
  ID_M5B = 'M5 the freshness note is a second item';
  ID_M5C = 'M5b the PROJECT db note advises index --project';
  ID_M5D = 'M5b ... and never the folder form';
  ID_M5E = 'M5c control: a LIBRARY (folder) db note keeps the folder form';
  SERVE_MS = 60000;
  TOUCH_PROJECT = 5 / 1440;
  TOUCH_LIBRARY = 7 / 1440;
  MIN_EDITS = 2;
  AGED_VERSION = '22';
  LIB_SRC = 'unit uLib;'#10#10'interface'#10#10'type'#10'  TA = class'#10'  public'#10'    procedure Run;'#10'  end;'#10#10'  TB = class'#10'  public'#10 +
    '    procedure Run;'#10'  end;'#10#10'procedure Helper;'#10#10'implementation'#10#10'procedure TA.Run;'#10'begin'#10'end;'#10#10'procedure TB.Run;'#10 +
    'begin'#10'end;'#10#10'procedure Helper;'#10'begin'#10'end;'#10#10'end.'#10;
  USE_SRC = 'unit uUse;'#10#10'interface'#10#10'uses'#10'  uLib;'#10#10'procedure CallA;'#10'procedure CallB;'#10'procedure NoCall;'#10#10'implementation'#10#10 +
    'procedure CallA;'#10'var'#10'  A: TA;'#10'begin'#10'  A:= TA.Create;'#10'  A.Run;'#10'end;'#10#10'procedure CallB;'#10'var'#10'  B: TB;'#10'begin'#10 +
    '  B:= TB.Create;'#10'  B.Run;'#10'end;'#10#10'procedure NoCall;'#10'var'#10'  Run: Integer;'#10'begin'#10'  Run:= 1;'#10'  if Run > 0 then Helper;'#10'end;'#10#10'end.'#10;
  DPR_SRC = 'program P;'#10#10'uses'#10'  uLib in ''uLib.pas'','#10'  uUse in ''uUse.pas'';'#10#10'begin'#10'end.'#10;
  INIT_LINE = '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}';

/// <summary>The runners' Call: a tools/call line.</summary>
function Call(pId: Integer; const pTool, pArgsJson: string): string;
begin
  Result:= Format('{"jsonrpc":"2.0","id":%d,"method":"tools/call","params":{"name":"%s","arguments":%s}}', [pId, pTool, pArgsJson]);
end;

/// <summary>The runners' Invoke-Serve: initialize + the requests in one scripted serve session.</summary>
function Serve(pFx: TC4Fx; const pDb: string; const pReqs: array of string): TT4fRpcResult;
begin
  var L: TArray<string>:= [INIT_LINE];
  for var R: string in pReqs do
    L:= L + [R];
  Result:= TT4fRpc.McpSession(TS2.Exe, pFx.Work, TT4fDb.Guard(pDb), L, [], SERVE_MS);
end;

/// <summary>The runners' Text: result.content[pItem].text of reply pId ('' when absent).</summary>
function ReplyText(pR: TT4fRpcResult; pId, pItem: Integer): string;
begin
  Result:= '';
  var Res: TJSONValue:= pR.ResultOf(pId);
  if Res is not TJSONObject then
    Exit;
  var C: TJSONArray:= TJSONObject(Res).GetValue<TJSONArray>('content', nil);
  if (C <> nil) and (C.Count > pItem) then
    Result:= C.Items[pItem].GetValue<string>('text', '');
end;

function IsErrorTrue(pR: TT4fRpcResult; pId: Integer): Boolean;
begin
  var Res: TJSONValue:= pR.ResultOf(pId);
  Result:= (Res is TJSONObject) and TJSONObject(Res).GetValue<Boolean>('isError', False);
end;

/// <summary>The runners' Get-SchemaVersionText: the two digits after the single `schema_version` key, else matches=N.</summary>
function SchemaVersionText(const pPath: string): string;
begin
  var S: string:= TEncoding.GetEncoding(28591).GetString(TFile.ReadAllBytes(pPath));  // dl:ok large-magic-number@138a, magic-literal@138a -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  var M: TMatchCollection:= TRegEx.Matches(S, 'schema_version(\d{2})');
  Result:= (if M.Count = 1 then M[0].Groups[1].Value else 'matches=' + IntToStr(M.Count));
end;

function Sha(const pPath: string): string;
begin
  Result:= THashSHA2.GetHashStringFromFile(pPath);
end;

function IndexProject(pFx: TC4Fx; const pSrc, pDb: string): Integer;
begin
  TS4.SetEnv('DRAGLINT_RULE_CACHE', '0');
  try
    Result:= TS2.Go(pFx, ['index', '--project', pSrc + '\P.dpr', '--db', TT4fDb.Guard(pDb)]).ExitCode;
  finally
    TS4.SetEnv('DRAGLINT_RULE_CACHE', '');
  end;
end;

procedure TDLT4fs6McpAnswersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs6an');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  TS4.SetEnv('DRAGLINT_RENAME_TEST_UNGATED', '1');  // these fixtures do not compile; run_rename_precise proves the gate
  try
    Fx.Put('src\uLib.pas', LIB_SRC);
    Fx.Put('src\uUse.pas', USE_SRC);
    Fx.Put('src\P.dpr', DPR_SRC);
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('p.sqlite');
    FRec.Add(ID_SANE, IndexProject(Fx, Src, Db) = 0);
    // M1 / M3 / M6
    var Garbage: string:= Fx.P('not-a-db.sqlite');
    TFile.WriteAllText(Garbage, 'this is not a sqlite database', TEncoding.ASCII);
    var R: TT4fRpcResult:= Serve(Fx, Db, [Call(1, 'find_callers', '{"name":"TA.Run"}'), Call(2, 'find_callers', '{"name":"Run"}'),
      Call(4, 'get_impact', '{"qname":"uLib.TA.Run","db":' + TT4fRpc.JStr(Garbage) + '}'), Call(5, 'find_symbol', '{"name":"Helper"}'),
      Call(6, 'get_context_bundle', '{"qname":"uUse.CallA"}')]);
    try
      var T1: string:= ReplyText(R, 1, 0);
      FRec.Add(ID_M1A, T1.Contains('CallA'), T1);
      FRec.Add(ID_M1B, not T1.Contains('CallB'), T1);
      var T2: string:= ReplyText(R, 2, 0);
      FRec.Add(ID_M1C, T2.Contains('CallA') and T2.Contains('CallB'), T2);
      FRec.Add(ID_M1D, not T2.Contains('NoCall'), T2);
      var Cli: TDLProcResult:= TS2.Go(Fx, ['query', 'find-callers', '--name', 'Run', '--resolved', '--db', Db]);
      var CliTxt: string:= Cli.StdOut + Cli.StdErr;
      FRec.Add(ID_M1E, CliTxt.Contains('CallA') and not TS6.Has(CliTxt, '(?i)NoCall[^\r\n]*\[callback\]'), CliTxt);
      FRec.Add(ID_M3A, IsErrorTrue(R, 4));  // dl:ok magic-literal@f61b -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_M3B, ReplyText(R, 5, 0).Contains('Helper'), ReplyText(R, 5, 0));  // dl:ok magic-literal@9fac -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var T6: string:= ReplyText(R, 6, 0);  // dl:ok magic-literal@ad8b -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var J6: TJSONObject:= TS6.ObjIn(T6);
      try
        FRec.Add(ID_M6A, (TS6.ArrCount(J6, 'slice') > 0) and TS6.Has(J6.GetValue('slice').ToJSON, 'A\.Run'), T6);
        FRec.Add(ID_M6B, (J6 <> nil) and J6.GetValue<Boolean>('resolved', False) and (J6.GetValue('slice_chunks') <> nil), T6);
      finally
        J6.Free;
      end;
    finally
      R.Free;
    end;
    var C6: string:= TS2.Txt(Fx, ['context', '--task', 'modify uUse.CallA', '--format', 'json', '--db', Db]);
    var K6: TJSONObject:= TS6.ObjIn(C6);
    try
      FRec.Add(ID_M6C, TS6.ArrCount(K6, 'slice') > 0, C6);
    finally
      K6.Free;
    end;
    // M4: an aged COPY is refused and not migrated
    var Old: string:= Fx.P('old.sqlite');
    TFile.Copy(Db, Old, True);
    var Enc: TEncoding:= TEncoding.GetEncoding(28591);  // dl:ok large-magic-number@9f60, magic-literal@9f60 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    TFile.WriteAllBytes(Old, Enc.GetBytes(TRegEx.Replace(Enc.GetString(TFile.ReadAllBytes(Old)), 'schema_version\d{2}', 'schema_version' + AGED_VERSION)));
    FRec.Add(ID_M4A, SchemaVersionText(Old) = AGED_VERSION, SchemaVersionText(Old));
    var R4: TT4fRpcResult:= Serve(Fx, Db, [Call(1, 'get_impact', '{"qname":"uLib.TA.Run","db":' + TT4fRpc.JStr(Old) + '}')]);
    try
      var Err: TJSONObject:= R4.ErrorOf(1);
      var Msg: string:= (if Err <> nil then Err.GetValue<string>('message', '') else ReplyText(R4, 1, 0));
      FRec.Add(ID_M4B, TS6.Has(Msg, '(?i)schema v22 < v\d+'), Msg);
    finally
      R4.Free;
    end;
    FRec.Add(ID_M4C, SchemaVersionText(Old) = AGED_VERSION, SchemaVersionText(Old));
    // M7: rename_symbol still writes sources while the store is read-only
    var Src7: string:= Fx.P('src7');
    Fx.Put('src7\uLib.pas', LIB_SRC);
    Fx.Put('src7\uUse.pas', USE_SRC);
    Fx.Put('src7\P.dpr', DPR_SRC);
    var Db7: string:= Fx.P('p7.sqlite');
    FRec.Add(ID_M7S, IndexProject(Fx, Src7, Db7) = 0);
    var DbHash: string:= Sha(Db7);
    var R7d: TT4fRpcResult:= Serve(Fx, Db7, [Call(1, 'rename_symbol', '{"qname":"uLib.Helper","to":"HelperRenamed","dry_run":true}')]);
    try
      var J7d: TJSONObject:= TS6.ObjIn(ReplyText(R7d, 1, 0));
      try
        FRec.Add(ID_M7A, (J7d <> nil) and (J7d.GetValue('applied') is TJSONFalse) and (TS6.ArrCount(J7d, 'edits') >= MIN_EDITS), ReplyText(R7d, 1, 0));
      finally
        J7d.Free;
      end;
    finally
      R7d.Free;
    end;
    FRec.Add(ID_M7B, not TFile.ReadAllText(Src7 + '\uLib.pas').Contains('HelperRenamed') and not TFile.ReadAllText(Src7 + '\uUse.pas').Contains('HelperRenamed'));
    var R7: TT4fRpcResult:= Serve(Fx, Db7, [Call(1, 'rename_symbol', '{"qname":"uLib.Helper","to":"HelperRenamed","dry_run":false}')]);
    try
      var T7: string:= ReplyText(R7, 1, 0);
      var J7: TJSONObject:= TS6.ObjIn(T7);
      try
        FRec.Add(ID_M7C, (R7.ResultOf(1) <> nil) and (R7.ErrorOf(1) = nil) and not IsErrorTrue(R7, 1) and (J7 <> nil) and (J7.GetValue('applied') is TJSONTrue) and  // dl:ok boolean-expression-complexity@aa02 -- REVIEWED 2026-12-08 DTEST4F: one transcribed token predicate of the runner
          (J7.GetValue('error') = nil) and (J7.GetValue<Integer>('files_touched', 0) >= MIN_EDITS), T7);
      finally
        J7.Free;
      end;
    finally
      R7.Free;
    end;
    var Lib7: string:= TFile.ReadAllText(Src7 + '\uLib.pas');
    FRec.Add(ID_M7D, TS6.Has(Lib7, '(?i)procedure HelperRenamed;') and not TS6.Has(Lib7, '(?i)\bHelper;'), Lib7);
    FRec.Add(ID_M7E, TS6.Has(TFile.ReadAllText(Src7 + '\uUse.pas'), '(?i)then HelperRenamed;'));
    FRec.Add(ID_M7F, Sha(Db7) = DbHash);
    // M5: a changed file adds the freshness note as a second item
    TFile.SetLastWriteTime(Src + '\uUse.pas', Now + TOUCH_PROJECT);
    var R5: TT4fRpcResult:= Serve(Fx, Db, [Call(1, 'find_symbol', '{"name":"Helper"}')]);
    try
      FRec.Add(ID_M5A, ReplyText(R5, 1, 0).Contains('Helper'), ReplyText(R5, 1, 0));
      FRec.Add(ID_M5B, TS6.Has(ReplyText(R5, 1, 1), '(?i)uUse\.pas|changed|stale|refresh'), ReplyText(R5, 1, 1));
      var N5: string:= ReplyText(R5, 1, 1);
      FRec.Add(ID_M5C, TS6.Has(N5, '(?i)index --project'), N5);
      FRec.Add(ID_M5D, not TS6.Has(N5, '(?i)index <dir>'), N5);
    finally
      R5.Free;
    end;
    var LibDb5: string:= Fx.P('lib5.sqlite');
    TS2.Index(Fx, Src, TT4fDb.Guard(LibDb5));
    TFile.SetLastWriteTime(Src + '\uLib.pas', Now + TOUCH_LIBRARY);
    var R5l: TT4fRpcResult:= Serve(Fx, LibDb5, [Call(1, 'find_symbol', '{"name":"Helper"}')]);
    try
      FRec.Add(ID_M5E, TS6.Has(ReplyText(R5l, 1, 1), '(?i)index <dir> --db'), ReplyText(R5l, 1, 1));
    finally
      R5l.Free;
    end;
  finally
    TS4.SetEnv('DRAGLINT_RENAME_TEST_UNGATED', '');
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs6McpAnswersTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6McpAnswersTest.T1McpAnswersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1McpAnswersCheck', [ID_SANE, ID_M1A, ID_M1B, ID_M1C, ID_M1D, ID_M1E, ID_M3A, ID_M3B, ID_M6A, ID_M6B, ID_M6C, ID_M4A, ID_M4B, ID_M4C,
    ID_M7S, ID_M7A, ID_M7B, ID_M7C, ID_M7D, ID_M7E, ID_M7F, ID_M5A, ID_M5B, ID_M5C, ID_M5D, ID_M5E]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6McpAnswersTest);

end.
