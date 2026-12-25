unit DLT.V260ps2610a.Doctests;

/// <summary>Twin of tests\run_doctests_v021.ps1, which drove tests\run_v021_doctests.bat: the 27 doctest sections T1..T27 (schema, doc-comment parsers, storage, CLI doc queries, MCP and LSP answers), one test per section, plus the runner's section-count control.</summary>
/// <remarks>27 sections + 1 control = 28 tests. The runner had 3 checks over the whole chain (driver exits 0, 27 sections ran, no FAIL line); here every section is its own verdict, so "driver exits 0" and "no section reported FAIL" are the 27 section tests. T12 / T24 / T25 / T26 build their LSP frames here (the .bat fixtures ran lsp_send.ps1). T2..T7 and T27 are compiled with the gated dcc64 and judged by the compile guard. Listed, not a test: the driver's last step (self-corpus index of src with the deployed engine) printed one count and checked nothing. The sections share t8.sqlite and t14.sqlite, so the whole chain runs once in SetupFixture. Category v260ps2610a.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.V260ps2610a.Common;

type
  /// <summary>run_doctests_v021.ps1 twin.</summary>
  [TestFixture]
  [Category('v260ps2610a')]
  TDLPs2610aDoctestsTest = class
  strict private
    FRec: TC4Rec;
    FTree: TPs2610aTree;
    FRan: Integer;
    procedure Section(const pId: string; const pBody: TProc);
    procedure CompiledSection(const pId, pName: string);
    procedure SchemaAndParsers;
    procedure DocQueries;
    procedure Navigation;
    procedure ContextAndTypes;
    procedure McpAnswers;
    procedure LspAnswers;
    procedure LspClient;
  public
    /// <summary>Runs the whole chain once in a private copy of the fixtures.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch tree.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per doctest section, plus the section count.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2610aDoctestCheck(const pId: string);
  end;

implementation

uses
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s8.Common,
  DLT.T4e7.Common;

const
  SECTION_COUNT = 27;
  ID_COUNT = 'POSITIVE CONTROL: all 27 sections actually ran';
  IDS: array[0..SECTION_COUNT - 1] of string = (
    'T1: schema v4', 'T2: typecheck', 'T3: region scanner', 'T4: XMLDoc parser', 'T5: PasDoc parser', 'T6: dispatch', 'T7: storage roundtrip',
    'T8: end-to-end indexing', 'T9: CLI hover', 'T10: CLI find', 'T11: MCP tools', 'T12: LSP hover', 'T13: docs config', 'T14: impact', 'T15: surface', 'T16: slice',
    'T17: find-callers --context', 'T18: MCP v0.17 tools', 'T19: context bundle', 'T20: bench-context', 'T21: MCP get_context_bundle', 'T22: typeat',
    'T23: MCP get_type_at_position', 'T24: LSP completion', 'T25: LSP signatureHelp', 'T26: LSP publishDiagnostics', 'T27: LSP client standalone');
  SECTION_SWITCHES = '-NSSystem;Xml;Data;Datasnap;Web;Soap;Winapi;System.Win;Data.Win;Xml.Win -U' + PS2610A_ENGINE_DIRS + ';..\third_party\delphi-tree-sitter';
  DB_DOCS = 't8.sqlite';
  DB_CALLS = 't14.sqlite';
  DOCS_CLASS = 'Docs.TDocDemo';
  LSP_INIT = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"capabilities":{}}}';
  LSP_SHUTDOWN = '{"jsonrpc":"2.0","id":3,"method":"shutdown","params":{}}';

{ A file:/// URI of a scratch path. }
function UriOf(const pPath: string): string;
begin
  Result:= 'file:///' + pPath.Replace('\', '/').Replace(' ', '%20');
end;

{ A position request of the LSP sections. }
function Ask(const pMethod, pPath: string; pLine, pCharacter: Integer): string;
begin
  Result:= Format('{"jsonrpc":"2.0","id":2,"method":"textDocument/%s","params":{"textDocument":{"uri":"%s"},"position":{"line":%d,"character":%d}}}', [pMethod, UriOf(pPath), pLine, pCharacter]);
end;

{ The Content-Length framed bytes of a message sequence (ex lsp_send.ps1). }
function Frames(const pMessages: array of string): TBytes;
begin
  Result:= [];
  for var M: string in pMessages do
  begin
    var Body: TBytes:= TEncoding.UTF8.GetBytes(M);
    Result:= Result + TEncoding.ASCII.GetBytes(Format('Content-Length: %d'#13#10#13#10, [Length(Body)])) + Body;
  end;
end;

procedure TDLPs2610aDoctestsTest.Section(const pId: string; const pBody: TProc);
begin
  FTree.Start;
  pBody();
  FRec.Add(pId, FTree.Problem = '', FTree.Problem);
  Inc(FRan);
end;

procedure TDLPs2610aDoctestsTest.CompiledSection(const pId, pName: string);
begin
  Section(pId,
    procedure
    begin
      var Fault: string:= TPs2610a.CompileFault(FTree.Compile(pName, SECTION_SWITCHES));
      FTree.Need(Fault = '', Fault);
      if Fault <> '' then
        Exit;
      var R: TDLProcResult:= FTree.RunProgram(pName);
      FTree.Need(R.ExitCode = 0, Format('exit=%d; %s', [R.ExitCode, TT4e7.Tail(R.Both, 6)]));
      FTree.Need(not R.Both.Contains('FAIL:'), TT4e7.Tail(R.Both, 6));
    end);
end;

procedure TDLPs2610aDoctestsTest.SchemaAndParsers;
const
  T1_SQL = 'SELECT name FROM sqlite_master WHERE type=''table'' AND name=''symbol_docs''';
begin
  Section(IDS[0],
    procedure
    begin
      var Db: string:= FTree.Fix('t1.sqlite');
      FTree.Engine(['index', FTree.Fix('Smoke.pas'), '--db', Db]);
      FTree.Need(TPs2610a.HasLine(FTree.Engine(['sql', '--query', T1_SQL, '--db', Db]).StdOut, 'symbol_docs'), 'symbol_docs table missing');
    end);
  { T7_storage loads sqlite3.dll and the tree-sitter DLLs from its own folder }
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('third_party\dll-win64'), '*.dll') do
    TFile.Copy(F, FTree.Fix(TPath.GetFileName(F)), True);
  CompiledSection(IDS[1], 'T2_typecheck');
  CompiledSection(IDS[2], 'T3_regions');
  CompiledSection(IDS[3], 'T4_xmldoc');
  CompiledSection(IDS[4], 'T5_pasdoc');
  CompiledSection(IDS[5], 'T6_dispatch');
  CompiledSection(IDS[6], 'T7_storage');
end;

procedure TDLPs2610aDoctestsTest.DocQueries;
const
  T8_SQL = 'SELECT s.qualified_name || ''|'' || COALESCE(d.format,'''') || ''|'' || COALESCE(d.summary,'''') FROM symbols s JOIN symbol_docs d ON d.symbol_id = s.id ORDER BY s.qualified_name';
  T13_SQL = 'SELECT s.name || ''|'' || COALESCE(d.format,'''') || ''|'' || COALESCE(d.summary,'''') FROM symbols s LEFT JOIN symbol_docs d ON d.symbol_id = s.id WHERE s.name IN (''A'',''B'') ORDER BY s.name';
begin
  var Db: string:= FTree.Fix(DB_DOCS);
  Section(IDS[7],
    procedure
    begin
      FTree.Engine(['index', FTree.Fix('Docs.pas'), '--db', Db]);
      var T: string:= FTree.Engine(['sql', '--query', T8_SQL, '--db', Db]).StdOut;
      FTree.NeedText(T, 'Docs.TDocDemo.GetBaz|xmldoc|Computes the baz', 'GetBaz doc not stored');
      FTree.NeedText(T, 'Docs.TDocDemo.Add|pasdoc|Adds two numbers.', 'Add PasDoc not stored');
      FTree.NeedText(T, 'Docs.TDocDemo.DoOne|oneline|One-liner doc above this method', 'DoOne oneliner not stored');
    end);
  Section(IDS[8],
    procedure
    begin
      var T: string:= FTree.Engine(['hover', '--qname', DOCS_CLASS + '.GetBaz', '--db', Db]).StdOut;
      FTree.NeedText(T, 'Computes the baz', 'summary missing');
      FTree.NeedText(T, 'value', 'param missing');
      FTree.NeedText(T, 'Returns:', 'returns label missing');
    end);
  Section(IDS[9],
    procedure
    begin
      FTree.NeedText(FTree.Engine(['query', 'find', '--doc-tag', 'deprecated', '--db', Db]).StdOut, 'OldProc', 'deprecated not found');
      FTree.NeedText(FTree.Engine(['query', 'find', '--doc-contains', 'baz', '--db', Db]).StdOut, 'GetBaz', 'doc-contains miss');
      FTree.Engine(['query', 'find', '--no-docs', '--kind', 'method', '--db', Db]);
    end);
  Section(IDS[12],
    procedure
    begin
      var CfgDb: string:= FTree.Fix('t13.sqlite');
      FTree.EngineIn('tests\fixtures\T13_config', ['index', 'sample.pas', '--db', CfgDb]);
      var T: string:= FTree.EngineIn('tests\fixtures\T13_config', ['sql', '--query', T13_SQL, '--db', CfgDb]).StdOut;
      FTree.NeedText(T, 'A|loose|loose preceding doc', 'A loose not captured');
      FTree.NeedText(T, 'B||', 'B should have no doc with gap=0');
    end);
end;

procedure TDLPs2610aDoctestsTest.Navigation;
begin
  var Db: string:= FTree.Fix(DB_DOCS);
  var CallsDb: string:= FTree.Fix(DB_CALLS);
  Section(IDS[13],
    procedure
    begin
      FTree.Engine(['index', FTree.Fix('Calls.pas'), '--db', CallsDb]);
      FTree.NeedText(FTree.Engine(['impact', '--qname', 'Calls.TWidget.Compute', '--db', CallsDb, '--depth', '2']).StdOut, 'Depth 1:', 'no depth 1 output');
    end);
  Section(IDS[14],
    procedure
    begin
      var T: string:= FTree.Engine(['surface', '--qname', DOCS_CLASS, '--db', Db]).StdOut;
      FTree.NeedText(T, 'TDocDemo = class', 'class decl missing');
      FTree.NeedText(T, 'function GetBaz', 'method sig missing');
      FTree.Need(not T.Contains('begin Result :='), 'impl leaked into surface');
    end);
  Section(IDS[15],
    procedure
    begin
      var T: string:= FTree.Engine(['slice', '--qname', DOCS_CLASS, '--db', Db]).StdOut;
      FTree.NeedText(T, 'unit Docs', 'unit header missing');
      FTree.NeedText(T, 'TDocDemo = class', 'class decl missing');
      FTree.NeedText(T, 'function TDocDemo.GetBaz', 'impl method missing');
    end);
  Section(IDS[16],
    procedure
    begin
      var T: string:= FTree.Engine(['query', 'find-callers', '--name', 'Compute', '--context', '2', '--db', CallsDb]).StdOut;
      FTree.NeedText(T, 'Compute', 'no callers');
      FTree.NeedText(T, ' 16:', 'no context lines');
    end);
end;

procedure TDLPs2610aDoctestsTest.ContextAndTypes;
begin
  var Db: string:= FTree.Fix(DB_DOCS);
  Section(IDS[18],
    procedure
    begin
      var R: TDLProcResult:= FTree.Engine(['context', '--task', 'modify Docs.TDocDemo.GetBaz', '--db', Db]);
      FTree.Need(R.ExitCode = 0, 'context command failed: ' + TT4e7.Tail(R.Both, 6));
      FTree.NeedText(R.Both, 'Token count', 'no token estimate');
      FTree.NeedText(R.Both, 'GetBaz', 'target symbol missing');
    end);
  Section(IDS[19],
    procedure
    begin
      var R: TDLProcResult:= FTree.Engine(['bench-context', '--db', Db, '--n', '3']);
      FTree.Need(R.ExitCode = 0, 'bench-context command failed: ' + TT4e7.Tail(R.Both, 6));
      FTree.NeedText(R.Both, 'Reduction', 'no reduction line');
    end);
  Section(IDS[21],
    procedure
    begin
      FTree.NeedText(FTree.Engine(['typeat', FTree.Fix('Calls.pas') + ':17:8', '--db', FTree.Fix(DB_CALLS)]).StdOut, 'Compute', 'Compute not resolved');
    end);
end;

procedure TDLPs2610aDoctestsTest.McpAnswers;
begin
  Section(IDS[10],
    procedure
    begin
      var T: string:= FTree.EngineFed(['serve'], FTree.Fix('T11_mcp.json'));
      FTree.NeedText(T, 'get_symbol_doc', 'tool not advertised');
      FTree.NeedText(T, 'Computes the baz', 'doc not returned');
      FTree.NeedText(T, 'OldProc', 'deprecated not returned');
      FTree.NeedText(T, 'run_compile_check', 'run_compile_check tool not advertised');
    end);
  Section(IDS[17],
    procedure
    begin
      var T: string:= FTree.EngineFed(['serve'], FTree.Fix('T18_mcp_v017.json'));
      FTree.NeedText(T, 'get_impact', 'get_impact not advertised');
      FTree.NeedText(T, 'get_surface', 'get_surface not advertised');
      FTree.NeedText(T, 'get_slice', 'get_slice not advertised');
      FTree.NeedText(T, 'TDocDemo', 'response missing TDocDemo');
    end);
  Section(IDS[20],
    procedure
    begin
      var T: string:= FTree.EngineFed(['serve'], FTree.Fix('T21_mcp_context.json'));
      FTree.NeedText(T, 'get_context_bundle', 'get_context_bundle not advertised');
      FTree.NeedText(T, 'token_estimate', 'no token_estimate in response');
    end);
  Section(IDS[22],
    procedure
    begin
      var T: string:= FTree.EngineFed(['serve'], FTree.Fix('T23_mcp_typeat.json'));
      FTree.NeedText(T, 'get_type_at_position', 'tool not advertised');
      FTree.NeedText(T, 'Compute', 'Compute not resolved');
    end);
end;

procedure TDLPs2610aDoctestsTest.LspAnswers;
const
  DOCS_LINE = 13; { 0-based line of GetBaz in Docs.pas }
  DOCS_CHAR = 15;
  CALL_LINE = 15; { 0-based line of "  Compute(10);" in Calls.pas }
  CALL_CHAR = 9;
begin
  var Lsp: TFunc<TArray<string>, string>:=
    function(pMessages: TArray<string>): string
    begin
      var InFile: string:= FTree.Fix('lsp_in.bin');
      TFile.WriteAllBytes(InFile, Frames(pMessages));
      Result:= FTree.EngineFed(['lsp', '--db', FTree.Fix(DB_DOCS)], InFile);
    end;
  Section(IDS[11],
    procedure
    begin
      var T: string:= Lsp([LSP_INIT, Ask('hover', FTree.Fix('Docs.pas'), DOCS_LINE, DOCS_CHAR), '{"jsonrpc":"2.0","method":"exit"}']);
      FTree.NeedText(T, 'Computes the baz', 'enriched hover missing');
      FTree.NeedText(T, 'value', 'param missing');
    end);
  Section(IDS[23],
    procedure
    begin
      FTree.NeedText(Lsp([LSP_INIT, Ask('completion', FTree.Fix('Docs.pas'), DOCS_LINE, DOCS_CHAR), LSP_SHUTDOWN]), 'GetBaz', 'GetBaz not in completion');
    end);
  Section(IDS[24],
    procedure
    begin
      FTree.NeedText(Lsp([LSP_INIT, Ask('signatureHelp', FTree.Fix('Calls.pas'), CALL_LINE, CALL_CHAR), LSP_SHUTDOWN]), 'signatures', 'signatureHelp response missing');
    end);
  Section(IDS[25],
    procedure
    begin
      var Open: string:= Format('{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"%s","languageId":"pascal","version":1,"text":""}}}', [UriOf(FTree.Fix('LoopFBN.pas'))]);
      FTree.NeedText(Lsp([LSP_INIT, Open, LSP_SHUTDOWN]), 'publishDiagnostics', 'no publishDiagnostics notification');
    end);
end;

procedure TDLPs2610aDoctestsTest.LspClient;
const
  CLIENT = 'T27_lsp_client';
begin
  Section(IDS[26],
    procedure
    begin
      var Fault: string:= TPs2610a.CompileFault(FTree.Compile(CLIENT, '-Udelphi-plugin;core'));
      FTree.Need(Fault = '', Fault);
      if Fault <> '' then
        Exit;
      var Old: string:= TT3s8.SwapEnv('EXE', TT3.Exe);
      try
        FTree.NeedText(FTree.RunProgram(CLIENT).StdOut, 'OK', 'client did not roundtrip');
      finally
        TT3s8.SwapEnv('EXE', Old);
      end;
    end);
end;

procedure TDLPs2610aDoctestsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FTree:= TPs2610aTree.Create('ps2610adoc');
  SchemaAndParsers;
  DocQueries;
  Navigation;
  ContextAndTypes;
  McpAnswers;
  LspAnswers;
  LspClient;
  FRec.Add(ID_COUNT, FRan = SECTION_COUNT, Format('sections run=%d want=%d', [FRan, SECTION_COUNT]));
end;

procedure TDLPs2610aDoctestsTest.TearDownFixture;
begin
  FTree.Free;
  FRec.Free;
end;

procedure TDLPs2610aDoctestsTest.TPs2610aDoctestCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= [];
  for var S: string in IDS do
    Result:= Result + [S];
  Result:= Result + [ID_COUNT];
end;

initialization
  TC4Registry.Add('TPs2610aDoctestCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLPs2610aDoctestsTest);

end.
