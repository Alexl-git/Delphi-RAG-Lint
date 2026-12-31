unit DLT.T4fs1.CondRead;

/// <summary>Twin of run_cond_read.ps1 (1.67 COND-READ, SPEC-COND-INDEX section 3): the shadow rule of the MERGING readers. `index --project` may hold a library unit as a conditional COPY (project_copies): a reader that merges every database it reads answers a copied unit ONCE, from the project copy, and keeps the library's answers for every other file. R1-R13 ProjA + library (query, find-callers plain and --resolved, usages, hover, typeat, context, outline, MCP find_symbol, LSP definition and workspace/symbol), B1-B5 ProjB + library (no copy: the library answers once), C1-C4 control (the same ProjA index with its project_copies rows deleted answers twice again), P1 / P2 setting off, A1 A/B with an old engine, I3 the real platform libraries are untouched.</summary>
/// <remarks>Same checks as the runner (1:1; the three A1 checks are SKIP-ONLY without DRAGLINT_COND_OLD_EXE, as the runner). The runner was listed as realdb-blocked by a keyword match: its "library" is a scratch index of lib\ named library-Win32.sqlite (+ a copy named library-Win64.sqlite so the LSP never reaches a real library whatever platform is active); the runner's C# P/Invoke DELETE of project_copies is a raw sqlite3.dll call here (DLT.T4fs1.Sqlite) on a scratch copy. Fixture tests\fixtures\cond_read in a TC4Fx folder (DLT.T4fs1.CondCommon); spawned engine; MCP / LSP probes are scripted sessions. Category t4fs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cond_read.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs1')]
  TDLT4fs1CondReadTest = class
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
    procedure T1CondReadCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DLT.T4fs1.CondCommon,
  DLT.T4fs1.Sqlite;

const
  DbOpt = '--db';
  Json_ = '--json';  // dl:ok const-casing@08bc -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
  Fmt = '--format';
  AutoManifest = '{ "settings": { "conditionalCopies": "auto" } }';
  LibNameRx = 'LibUnit\.TLibThing(?![.\w])';
  IdDef = 11;
  IdWs = 12;

type
  /// <summary>What the runner's Lsp helper collected.</summary>
  TLspAnswer = record
    /// <summary>The definition locations (a null result counts as one empty element, as PowerShell's @($null)).</summary>
    DefCount: Integer;
    /// <summary>The uri of the first definition location.</summary>
    DefUri: string;
    /// <summary>The workspace/symbol entries named TLibThing.</summary>
    WsCount: Integer;
  end;

/// <summary>A string array from an open array (nested array literals need typed elements).</summary>
function StrArr(const pA: array of string): TArray<string>;
begin
  Result:= nil;
  for var S: string in pA do
    Result:= Result + [S];
end;

/// <summary>pArgs plus a --db for every database.</summary>
function WithDbs(const pArgs: array of string; const pDbs: array of string): TArray<string>;
begin
  Result:= nil;
  for var A: string in pArgs do
    Result:= Result + [A];
  for var D: string in pDbs do
    Result:= Result + [DbOpt, D];
end;

/// <summary>The runner's QueryRows.</summary>
function QueryRows(pW: TCondWorld; const pDbs: array of string; const pName: string; out pKeep: TJSONValue): TArray<TJSONValue>;
begin
  Result:= TT4s1.Rows(pW.Run(WithDbs(['query', '--name', pName, '--exact', Json_], pDbs)).Out, pKeep);
end;

/// <summary>Number of rows whose place is pPlace.</summary>
function PlaceIs(const pRows: TArray<TJSONValue>; const pPlace: string): Boolean;
begin
  Result:= (Length(pRows) = 1) and (TT4s1.Str(pRows[0], 'place') = pPlace);
end;

/// <summary>How many times pRx matches pText.</summary>
function Count(const pText, pRx: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pRx).Count;
end;

/// <summary>The runner's Lsp: didOpen the file, definition at (line, col), workspace/symbol TLibThing.</summary>
function LspAt(pW: TCondWorld; const pDbs: array of string; const pFile: string; pLine, pCol: Integer): TLspAnswer;
begin
  var Uri: string:= 'file:///' + pFile.Replace('\', '/');
  var Extra: TArray<string>:= nil;
  for var I: Integer:= 1 to High(pDbs) do
    Extra:= Extra + [DbOpt, pDbs[I]];
  var R: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, pW.Work, pDbs[0], [TT4fLspReq.Note('textDocument/didOpen',
    '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(TFile.ReadAllText(pFile)) + '}}'),
    TT4fLspReq.Req('textDocument/definition', TT4fRpc.PosParams(Uri, pLine, pCol)), TT4fLspReq.Req('workspace/symbol', '{"query":"TLibThing"}')], Extra);
  try
    var D: TJSONValue:= R.ResultOf(IdDef);
    Result.DefUri:= '';
    if D is TJSONArray then
    begin
      Result.DefCount:= TJSONArray(D).Count;
      if Result.DefCount > 0 then
        Result.DefUri:= TT4s1.Str(TJSONArray(D).Items[0], 'uri');
    end
    else if D is TJSONObject then
    begin
      Result.DefCount:= 1;
      Result.DefUri:= TT4s1.Str(D, 'uri');
    end
    else
      Result.DefCount:= 1;
    Result.WsCount:= 0;
    var Ws: TJSONValue:= R.ResultOf(IdWs);
    if Ws is TJSONArray then
      for var E: TJSONValue in TJSONArray(Ws) do
        if TT4s1.Str(E, 'name') = 'TLibThing' then
          Inc(Result.WsCount);
  finally
    R.Free;
  end;
end;

procedure TDLT4fs1CondReadTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var W: TCondWorld:= TCondWorld.Create('cond_read');
  try
    var Root: string:= W.Root;
    var LibDb: string:= TPath.Combine(Root, 'library-Win32.sqlite');
    var RL: TCondRun:= W.Run(['index', W.Lib, DbOpt, TT4fDb.Guard(LibDb)]);
    FRec.Add('I1 private library index over lib\ built', RL.Code = 0, RL.Out);
    W.SetManifest(AutoManifest);
    var DbA: string:= TPath.Combine(Root, 'projA.sqlite');
    var DbB: string:= TPath.Combine(Root, 'projB.sqlite');
    var RA: TCondRun:= W.Run(['index', '--project', TPath.Combine(W.Work, 'ProjA.dproj'), DbOpt, TT4fDb.Guard(DbA), '--library-db', LibDb]);
    var RB: TCondRun:= W.Run(['index', '--project', TPath.Combine(W.Work, 'ProjB.dproj'), DbOpt, TT4fDb.Guard(DbB), '--library-db', LibDb]);
    FRec.Add('I2 ProjA holds LibUnit as a copy (copies=1), ProjB none (copies=0)', TRegEx.IsMatch(RA.Out, '(?m)copies=1\s*$') and TRegEx.IsMatch(RB.Out, '(?m)copies=0\s*$'), RA.Out + #10 + RB.Out);
    var ProjAdpr: string:= TPath.Combine(W.Work, 'ProjA.dpr');
    var LibUnitPas: string:= TPath.Combine(W.Lib, 'LibUnit.pas');
    var LibDb64: string:= TPath.Combine(Root, 'library-Win64.sqlite');
    TFile.Copy(LibDb, LibDb64, True);
    var K: TJSONValue;
    var Q: TArray<TJSONValue>;
    // ---- R: ProjA + library
    Q:= QueryRows(W, [DbA, LibDb], 'TLibThing', K);
    FRec.Add('R1 query --name TLibThing (ProjA + library): ONE row, place project', PlaceIs(Q, 'project'), 'rows=' + IntToStr(Length(Q)));
    FreeAndNil(K);
    Q:= QueryRows(W, [DbA, LibDb], 'XOnly', K);
    FRec.Add('R2 query --name XOnly: the PROJ_X-only member is answered (from the copy)', PlaceIs(Q, 'project'), 'rows=' + IntToStr(Length(Q)));
    FreeAndNil(K);
    Q:= QueryRows(W, [DbA, LibDb], 'Foo', K);
    FRec.Add('R3 query --name Foo: one declaration, not one per database', PlaceIs(Q, 'project'), 'rows=' + IntToStr(Length(Q)));
    FreeAndNil(K);
    var Fc: string:= W.Run(WithDbs(['query', 'find-callers', '--name', 'Foo'], [DbA, LibDb])).Out;
    FRec.Add('R4 find-callers Foo (plain): the call inside the copied unit once; the library-only caller (LibUser) kept; 4 in all',
      (Count(Fc, 'LibUnit\.pas:39:7') = 1) and (Count(Fc, 'LibUser\.pas:20:7') = 1) and TRegEx.IsMatch(Fc, '(?m)^4 caller\(s\)'), Fc);
    var Fr: TArray<TJSONValue>:= TT4s1.Rows(W.Run(WithDbs(['query', 'find-callers', '--name', 'Foo', '--resolved', Json_], [DbA, LibDb])).Out, K);
    var FrRun: Integer:= 0;
    var FrUse: Integer:= 0;
    for var E: TJSONValue in Fr do
    begin
      if TT4s1.Str(E, 'caller_qname') = 'LibUnit.LibRun' then Inc(FrRun);
      if TT4s1.Str(E, 'caller_qname') = 'LibUser.UseThing' then Inc(FrUse);
    end;
    FRec.Add('R5 find-callers Foo --resolved: 4 rows, LibRun once, LibUser.UseThing kept', (Length(Fr) = 4) and (FrRun = 1) and (FrUse = 1),  // dl:ok magic-literal@dfea -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
      'rows=' + IntToStr(Length(Fr)) + ' librun=' + IntToStr(FrRun) + ' usething=' + IntToStr(FrUse));
    FreeAndNil(K);
    var U: TJSONValue:= TJSONObject.ParseJSONValue(W.Run(WithDbs(['usages', '--name', 'Foo', '--scope', 'everywhere', Json_], [DbA, LibDb])).Out);
    try
      FRec.Add('R6 usages Foo --scope everywhere: one declaration, 4 call sites',
        (U <> nil) and (Length(TT4s1.Arr(U, 'declarations')) = 1) and (Length(TT4s1.Arr(U, 'calls')) = 4),  // dl:ok magic-literal@b4de -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
        'decls=' + IntToStr(Length(TT4s1.Arr(U, 'declarations'))) + ' calls=' + IntToStr(Length(TT4s1.Arr(U, 'calls'))));
    finally
      U.Free;
    end;
    var H: TCondRun:= W.Run(['hover', '--qname', 'LibUnit.TLibThing.XOnly', DbOpt, DbA, DbOpt, LibDb, Fmt, 'json']);
    FRec.Add('R7 hover LibUnit.TLibThing.XOnly (first-hit): answered from the project copy', (H.Code = 0) and TRegEx.IsMatch(H.Out, '"qname":"LibUnit\.TLibThing\.XOnly"'), H.Out);
    var Ta: TCondRun:= W.Run(['typeat', ProjAdpr + ':18:7', DbOpt, DbA, DbOpt, LibDb, Fmt, 'json']);
    FRec.Add('R8 typeat ProjA.dpr:18:7 (first-hit) resolves the copy-only XOnly', TRegEx.IsMatch(Ta.Out, '"resolved":"LibUnit\.TLibThing\.XOnly"'), Ta.Out);
    var Cx: TCondRun:= W.Run(['context', '--task', 'modify LibUnit.TLibThing', DbOpt, DbA, '--library-db', LibDb, Fmt, 'json']);
    FRec.Add('R9 context modify LibUnit.TLibThing: the class surface is the project build (XOnly)', (Cx.Code = 0) and Cx.Out.Contains('XOnly'), Copy(Cx.Out, 1, 400));  // dl:ok large-magic-number@8b79, magic-literal@8b79 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
    var Ol: TCondRun:= W.Run(['outline', '--file', LibUnitPas, DbOpt, DbA, DbOpt, LibDb]);
    FRec.Add('R13 outline --file LibUnit.pas (first-hit, membership order): the project build (XOnly listed)', (Ol.Code = 0) and Ol.Out.Contains('XOnly'), Ol.Out);
    var Mc: string:= W.McpText([DbA, LibDb], 'find_symbol', '{"name":"TLibThing"}');
    FRec.Add('R10 MCP find_symbol TLibThing: one row', Count(Mc, LibNameRx) = 1, Mc);
    var Ls: TLspAnswer:= LspAt(W, [DbA, LibDb, LibDb64], ProjAdpr, 15, 6);  // dl:ok magic-literal@a38d -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
    FRec.Add('R11 LSP definition on T.Foo: one location (the copy), not one per database', (Ls.DefCount = 1) and TRegEx.IsMatch(Ls.DefUri, 'LibUnit\.pas$'), 'def=' + IntToStr(Ls.DefCount));
    FRec.Add('R12 LSP workspace/symbol TLibThing: one entry (both library names shadowed)', Ls.WsCount = 1, 'ws=' + IntToStr(Ls.WsCount));
    // ---- B: ProjB + library (no copy)
    Q:= QueryRows(W, [DbB, LibDb], 'TLibThing', K);
    FRec.Add('B1 ProjB: query --name TLibThing = one row, place library', PlaceIs(Q, 'library'), 'rows=' + IntToStr(Length(Q)));
    FreeAndNil(K);
    Q:= QueryRows(W, [DbB, LibDb], 'XOnly', K);
    FRec.Add('B2 ProjB: XOnly does not exist in the library build', Length(Q) = 0, 'rows=' + IntToStr(Length(Q)));  // dl:ok duplicate-code@a8e1 -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
    FreeAndNil(K);
    var FcB: string:= W.Run(WithDbs(['query', 'find-callers', '--name', 'Foo'], [DbB, LibDb])).Out;
    FRec.Add('B3 ProjB: find-callers Foo keeps the library call sites (LibRun, UseThing) and the project one: 3',
      (Count(FcB, 'LibUnit\.pas:39:7') = 1) and (Count(FcB, 'LibUser\.pas:20:7') = 1) and TRegEx.IsMatch(FcB, '(?m)^3 caller\(s\)'), FcB);
    var McB: string:= W.McpText([DbB, LibDb], 'find_symbol', '{"name":"TLibThing"}');
    FRec.Add('B4 ProjB: MCP find_symbol TLibThing = one row', Count(McB, LibNameRx) = 1, McB);
    var LsB: TLspAnswer:= LspAt(W, [DbB, LibDb, LibDb64], TPath.Combine(W.Work, 'ProjB.dpr'), 15, 6);  // dl:ok magic-literal@4954 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
    FRec.Add('B5 ProjB: LSP definition on T.Foo = one location, in the library unit', (LsB.DefCount = 1) and TRegEx.IsMatch(LsB.DefUri, 'LibUnit\.pas$'), 'def=' + IntToStr(LsB.DefCount));
    // ---- C: control -- the same ProjA index without its project_copies rows
    var DbAc: string:= TPath.Combine(Root, 'projA-norow.sqlite');
    TFile.Copy(DbA, DbAc, True);
    var Rc: Integer:= 0;
    try
      TT4fSqlite.Exec(DbAc, 'DELETE FROM project_copies');
    except  // dl:ok bare-except@2396 -- REVIEWED 2026-12-06 DTEST4F: a failed sqlite probe is reported as the runner reports it (ERR); the check then fails by value
      Rc:= -1;
    end;
    Q:= QueryRows(W, [DbAc, LibDb], 'TLibThing', K);
    FRec.Add('C1 control (row deleted): query --name TLibThing answers twice again (project + library)', (Rc = 0) and (Length(Q) = 2), 'rc=' + IntToStr(Rc) + ' rows=' + IntToStr(Length(Q)));
    FreeAndNil(K);
    var FcC: string:= W.Run(WithDbs(['query', 'find-callers', '--name', 'Foo'], [DbAc, LibDb])).Out;
    FRec.Add('C2 control: find-callers Foo lists the LibRun site twice again (5)', (Count(FcC, 'LibUnit\.pas:39:7') = 2) and TRegEx.IsMatch(FcC, '(?m)^5 caller\(s\)'), FcC);
    var McC: string:= W.McpText([DbAc, LibDb], 'find_symbol', '{"name":"TLibThing"}');
    FRec.Add('C3 control: MCP find_symbol TLibThing = 2 rows', Count(McC, LibNameRx) = 2, McC);
    { the type name on line 11: T.Foo is found by the type of T since 2.16, with one location in either case }
    const TYPE_LINE = 11;
    const TYPE_COL = 6;
    var LsA: TLspAnswer:= LspAt(W, [DbA, LibDb, LibDb64], ProjAdpr, TYPE_LINE, TYPE_COL);
    var LsC: TLspAnswer:= LspAt(W, [DbAc, LibDb, LibDb64], ProjAdpr, TYPE_LINE, TYPE_COL);
    FRec.Add('C4 control: LSP definition = 2 locations', (LsA.DefCount = 1) and (LsC.DefCount = 2), 'with the row ' + IntToStr(LsA.DefCount) + ', without it ' + IntToStr(LsC.DefCount));
    // ---- P: setting off
    W.SetManifest('{ "settings": { "conditionalCopies": "off" } }');
    var DbAo: string:= TPath.Combine(Root, 'projA-off.sqlite');
    var RAo: TCondRun:= W.Run(['index', '--project', TPath.Combine(W.Work, 'ProjA.dproj'), DbOpt, TT4fDb.Guard(DbAo), '--library-db', LibDb]);
    Q:= QueryRows(W, [DbAo, LibDb], 'TLibThing', K);
    FRec.Add('P1 conditionalCopies off: no copy (copies=off), query --name TLibThing = the library row', TRegEx.IsMatch(RAo.Out, '(?m)copies=off\s*$') and PlaceIs(Q, 'library'),
      'rows=' + IntToStr(Length(Q)) + #10 + RAo.Out);
    FreeAndNil(K);
    Q:= QueryRows(W, [DbAo, LibDb], 'XOnly', K);
    FRec.Add('P2 conditionalCopies off: XOnly is not found (the library build answers)', Length(Q) = 0, 'rows=' + IntToStr(Length(Q)));
    FreeAndNil(K);
    // ---- A: A/B against the pre-COND-READ engine on indexes with NO copy
    var OldExe: string:= GetEnvironmentVariable('DRAGLINT_COND_OLD_EXE');
    var Tags: TArray<string>:= ['ProjB', 'ProjA-off', 'ProjA-norow'];
    var Sets: TArray<TArray<string>>:= [StrArr([DbB, LibDb]), StrArr([DbAo, LibDb]), StrArr([DbAc, LibDb])];
    var Verbs: TArray<TArray<string>>:= [StrArr(['query', '--name', 'TLibThing', Json_]), StrArr(['query', '--name', 'Foo', Json_]), StrArr(['query', 'find-callers', '--name', 'Foo']),
      StrArr(['query', 'find-callers', '--name', 'Foo', '--resolved', Json_]), StrArr(['usages', '--name', 'Foo', '--scope', 'everywhere', Json_]), StrArr(['query', '--name-like', 'Lib', Json_]),
      StrArr(['query', '--all', '--kind', 'class', Json_]), StrArr(['resolve-uses', '--name', 'TLibThing'])];
    for var S: Integer:= 0 to High(Tags) do
    begin
      var Id: string:= 'A1 ' + Tags[S] + ': 8 reader answers byte-identical to the pre-COND-READ engine';
      if (OldExe = '') or not TFile.Exists(OldExe) then
      begin
        FRec.Add(Id, True, 'SKIP: no DRAGLINT_COND_OLD_EXE');
        Continue;
      end;
      var Diff: string:= '';
      for var V: TArray<string> in Verbs do
      begin
        var A: TArray<string>:= WithDbs(V, Sets[S]);
        var N: TCondRun:= W.Run(A);
        var O: TCondRun:= W.RunWith(OldExe, A);
        if (N.Out <> O.Out) or (N.Code <> O.Code) then
          Diff:= Diff + (if Diff = '' then '' else ' | ') + string.Join(' ', V)
        else if Length(N.Out.Trim) < 20 then  // dl:ok magic-literal@866a -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
          Diff:= Diff + (if Diff = '' then '' else ' | ') + 'EMPTY ' + string.Join(' ', V);
      end;
      FRec.Add(Id, Diff = '', Diff);
    end;
    FRec.Add('I3 real platform libraries untouched (size + mtime)', W.RealLibsUntouched);
  finally
    W.Free;
  end;
end;

procedure TDLT4fs1CondReadTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs1CondReadTest.T1CondReadCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CondReadCheck', ['I1 private library index over lib\ built', 'I2 ProjA holds LibUnit as a copy (copies=1), ProjB none (copies=0)',
    'R1 query --name TLibThing (ProjA + library): ONE row, place project', 'R2 query --name XOnly: the PROJ_X-only member is answered (from the copy)',
    'R3 query --name Foo: one declaration, not one per database',
    'R4 find-callers Foo (plain): the call inside the copied unit once; the library-only caller (LibUser) kept; 4 in all',
    'R5 find-callers Foo --resolved: 4 rows, LibRun once, LibUser.UseThing kept', 'R6 usages Foo --scope everywhere: one declaration, 4 call sites',
    'R7 hover LibUnit.TLibThing.XOnly (first-hit): answered from the project copy', 'R8 typeat ProjA.dpr:18:7 (first-hit) resolves the copy-only XOnly',
    'R9 context modify LibUnit.TLibThing: the class surface is the project build (XOnly)',
    'R13 outline --file LibUnit.pas (first-hit, membership order): the project build (XOnly listed)', 'R10 MCP find_symbol TLibThing: one row',
    'R11 LSP definition on T.Foo: one location (the copy), not one per database', 'R12 LSP workspace/symbol TLibThing: one entry (both library names shadowed)',
    'B1 ProjB: query --name TLibThing = one row, place library', 'B2 ProjB: XOnly does not exist in the library build',
    'B3 ProjB: find-callers Foo keeps the library call sites (LibRun, UseThing) and the project one: 3', 'B4 ProjB: MCP find_symbol TLibThing = one row',
    'B5 ProjB: LSP definition on T.Foo = one location, in the library unit',
    'C1 control (row deleted): query --name TLibThing answers twice again (project + library)', 'C2 control: find-callers Foo lists the LibRun site twice again (5)',
    'C3 control: MCP find_symbol TLibThing = 2 rows', 'C4 control: LSP definition = 2 locations',
    'P1 conditionalCopies off: no copy (copies=off), query --name TLibThing = the library row', 'P2 conditionalCopies off: XOnly is not found (the library build answers)',
    'A1 ProjB: 8 reader answers byte-identical to the pre-COND-READ engine', 'A1 ProjA-off: 8 reader answers byte-identical to the pre-COND-READ engine',
    'A1 ProjA-norow: 8 reader answers byte-identical to the pre-COND-READ engine', 'I3 real platform libraries untouched (size + mtime)']);
  TDUnitX.RegisterTestFixture(TDLT4fs1CondReadTest);

end.
