unit DLT.V311tails.Renewal;

/// <summary>lint over a project index of which one file changed reads that one file and no other, however the index was built.</summary>
/// <remarks>Before 2.11 the refresh named the .dpr the index holds and none of the options the index was built with. A project file of
/// another Delphi version, --platform or --build-config then gave another stamp, and every file was read again: by the lint, and once
/// more by the next index run. What a run reads is measured by files.parsed_at: the rows of the other files must keep it.
/// Fixture written by the test: a program with UNIT_COUNT units. Category v311tails.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>What a refresh before lint reads.</summary>
  [TestFixture]
  [Category('v311tails')]
  TDLTV311tailsRenewalTest = class
  strict private
    FTemp: string;
    FOldHome: string;
    function Db: string;
    function UnitFile(pIndex: Integer): string;
    function Run(const pArgs: TArray<string>): TDLRunResult;
    /// <summary>A value of schema_meta, '' without the row.</summary>
    function Meta(const pKey: string): string;
    /// <summary>Changes one unit, so that the index is stale.</summary>
    procedure ChangeOneUnit;
    /// <summary>Marks every file row of the index, so that the files a later run reads can be counted.</summary>
    procedure MarkRows;
    /// <summary>How many files were read since MarkRows.</summary>
    function FilesRead: string;
    procedure WriteProject(const pVersion: string);
    function LibraryDb: string;
    /// <summary>Writes a library with one unit the changed unit calls, and indexes both.</summary>
    procedure IndexWithLibrary;
    /// <summary>The index still says which library all its calls were resolved with, and a call into it is bound.</summary>
    procedure CheckLibraryKept(const pSaid: string);
    /// <summary>What the language server gives the re-index it starts; '' when it started none.</summary>
    function LspReindexCall: string;
    /// <summary>What the MCP tool reindex answers.</summary>
    function McpReindex: string;
  public
    /// <summary>An index resolved with a library is renewed with it, although the lint names none, or none for itself.</summary>
    /// <param name="pLibrary">The value of --library-db of the lint; '' = not given.</param>
    [Test]
    [TestCase('NotNamed', '')]
    [TestCase('None', 'none')]
    procedure Lint_RepeatsTheLibrary(const pLibrary: string);
    /// <summary>The library is gone: one line names it and nothing is renewed.</summary>
    [Test] procedure Lint_LibraryGone;
    /// <summary>The MCP tool renews with the library, and refuses when it is gone.</summary>
    [Test] procedure Mcp_RepeatsTheLibrary;
    /// <summary>The language server names the library, and starts nothing when it is gone.</summary>
    [Test] procedure Lsp_RepeatsTheLibrary;
    /// <summary>Writes the project into a fresh temp folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the temp folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>One changed unit, lint of that unit: one file is read and the stamp of the index stays. Control: without options.</summary>
    /// <param name="pOptions">The options of the index run, separated by a bar; '' = none.</param>
    [Test]
    [TestCase('Plain', '')]
    [TestCase('Platform', '--platform|Win32')]
    [TestCase('Config', '--build-config|Release')]
    [TestCase('Raw', '--no-preprocess')]
    [TestCase('Compiler', '--target-compiler|29')]
    [TestCase('All', '--platform|Win32|--build-config|Release|--target-compiler|29')]
    procedure Lint_ReadsTheChangedFileOnly(const pOptions: string);
    /// <summary>The .dpr named instead of the .dproj beside it: the same stamp, so nothing is read again.</summary>
    [Test] procedure Index_DprAfterDproj;
    /// <summary>Control: what the user changes in the .dproj still counts, and every file is read.</summary>
    [Test] procedure Lint_ChangedDefinesReadAll;
    /// <summary>The hint that names the renewal command repeats the options too.</summary>
    [Test] procedure Hint_NamesTheOptions;
    /// <summary>The MCP tool reindex keeps the stamp and reads the changed file only.</summary>
    [Test] procedure Mcp_ReindexReadsTheChangedFileOnly;
    /// <summary>The re-index the language server starts names the options. The child is a stub that writes its arguments down.</summary>
    [Test] procedure Lsp_ReindexNamesTheOptions;
    /// <summary>A stored value that could leave its quotes is not put into a command line.</summary>
    [Test] procedure Mark_RoundTripAndBadValue;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.T4f.Common,
  DLT.T4fs1.Sqlite,
  DLT.Temp,
  DRagLint.CLI.RenewHint,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Versions;

const
  UNIT_COUNT = 6;
  CHANGED = 3;
  OLD_VERSION = '18.8';  { a .dproj of Delphi 10.3: not the version an index run takes without one }
  NEW_STAMP_S = 20;      { seconds the changed file is newer }
  MARK_SQL = 'UPDATE files SET parsed_at = 1';
  COUNT_SQL = 'SELECT count(*) FROM files WHERE parsed_at <> 1';
  BOUND_SQL = 'SELECT max(external_target) FROM refs WHERE name_text = ''LibCall'' AND kind = ''call''';
  ENV_MARK = 'DRAGLINT_LSP_TEST_MARK_INCOMPLETE';
  ENV_REINDEX = 'DRAGLINT_LSP_REINDEX_EXE';
  CALL_ID = 2;
  SESSION_MS = 180000;
  STUB_WAIT_MS = 10000;
  STUB_SLICE_MS = 100;
  HOVER_LINE = 1;
  HOVER_COL = 0;

function TDLTV311tailsRenewalTest.Db: string;
begin
  Result:= TPath.Combine(FTemp, 'app.sqlite');
end;

function TDLTV311tailsRenewalTest.UnitFile(pIndex: Integer): string;
begin
  Result:= TPath.Combine(FTemp, Format('uMany%d.pas', [pIndex]));
end;

function TDLTV311tailsRenewalTest.Run(const pArgs: TArray<string>): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, FTemp);
end;

function TDLTV311tailsRenewalTest.Meta(const pKey: string): string;
begin
  Result:= TT4fSqlite.Scalar(Db, 'SELECT value FROM schema_meta WHERE key = ''' + pKey + '''');  // dl:ok sql-injection-concat@9ba9 -- REVIEWED 2026-12-28 TAILS311: a test; the key is a constant of this unit
end;

procedure TDLTV311tailsRenewalTest.WriteProject(const pVersion: string);
begin
  TFile.WriteAllText(TPath.Combine(FTemp, 'App.dproj'),
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><ProjectVersion>' + pVersion + '</ProjectVersion>' +
    '<MainSource>App.dpr</MainSource><Config Condition="''$(Config)''==''''">Debug</Config><Platform Condition="''$(Platform)''==''''">Win64</Platform>' +
    '</PropertyGroup><PropertyGroup><DCC_Define>APPDEF;$(DCC_Define)</DCC_Define></PropertyGroup></Project>', TEncoding.ASCII);
end;

procedure TDLTV311tailsRenewalTest.Setup;
begin
  FTemp:= TDLTemp.NewTestDir('v311tails', 'Renewal');
  TDirectory.CreateDirectory(FTemp);
  { the refresh is a child engine started from ParamStr(0): in this process that must be the real engine }
  FOldHome:= TDLEngine.EngineHome;
  TDLEngine.SetEngineHome(TDLPaths.EngineExe);
  WriteProject(OLD_VERSION);
  var UsesList: TArray<string>:= nil;
  for var I: Integer:= 1 to UNIT_COUNT do
  begin
    UsesList:= UsesList + [Format('uMany%d in ''uMany%d.pas''', [I, I])];
    TFile.WriteAllText(UnitFile(I), Format('unit uMany%d;'#13#10'interface'#13#10'procedure P%d;'#13#10'implementation'#13#10 +
      'procedure P%d;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10, [I, I, I]), TEncoding.ASCII);
  end;
  TFile.WriteAllText(TPath.Combine(FTemp, 'App.dpr'), 'program App;'#13#10'uses'#13#10'  ' + string.Join(','#13#10'  ', UsesList) +
    ';'#13#10'begin'#13#10'  P1;'#13#10'end.'#13#10, TEncoding.ASCII);
end;

procedure TDLTV311tailsRenewalTest.TearDown;
begin
  TDLEngine.SetEngineHome(FOldHome);
  if TDirectory.Exists(FTemp) then
    TDirectory.Delete(FTemp, True);
end;

procedure TDLTV311tailsRenewalTest.ChangeOneUnit;
begin
  var F: string:= UnitFile(CHANGED);
  var Stamp: TDateTime:= TFile.GetLastWriteTime(F);
  TFile.WriteAllText(F, TFile.ReadAllText(F).Replace('begin'#13#10, 'begin'#13#10'  P3;'#13#10), TEncoding.ASCII);
  TFile.SetLastWriteTime(F, Stamp + NEW_STAMP_S / SecsPerDay);
end;

procedure TDLTV311tailsRenewalTest.MarkRows;
begin
  TT4fSqlite.Exec(Db, MARK_SQL);
  Assert.AreEqual('0', FilesRead, 'premise: every row is marked');
end;

function TDLTV311tailsRenewalTest.FilesRead: string;
begin
  Result:= TT4fSqlite.Scalar(Db, COUNT_SQL);
end;

procedure TDLTV311tailsRenewalTest.Lint_ReadsTheChangedFileOnly(const pOptions: string);
begin
  var Args: TArray<string>:= ['index', '--project', 'App.dproj', '--db', Db, '--library-db', 'none'];
  if pOptions <> '' then
    Args:= Args + pOptions.Split(['|']);
  var R: TDLRunResult:= Run(Args);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  var Stamp: string:= Meta(INDEXER_FINGERPRINT_META_KEY);
  MarkRows;
  ChangeOneUnit;
  R:= Run(['lint', UnitFile(CHANGED), '--db', Db, '--library-db', 'none']);
  Assert.IsTrue(R.StdErr.Contains('reindexed incrementally'), 'the index was refreshed: ' + R.StdErr);
  Assert.AreEqual(Stamp, Meta(INDEXER_FINGERPRINT_META_KEY), 'the index describes the same build as before');
  Assert.AreEqual('1', FilesRead, 'files read: ' + R.StdErr);
  { and the user's own next run finds nothing to do }
  MarkRows;
  Run(Args);
  Assert.AreEqual('0', FilesRead, 'files read by the next index run');
end;

procedure TDLTV311tailsRenewalTest.Index_DprAfterDproj;
begin
  Run(['index', '--project', 'App.dproj', '--db', Db, '--library-db', 'none']);
  var Stamp: string:= Meta(INDEXER_FINGERPRINT_META_KEY);
  Assert.IsTrue(Stamp.Contains(';cv='), 'premise: the .dproj names another compiler version: ' + Stamp);
  MarkRows;
  Run(['index', '--project', 'App.dpr', '--db', Db, '--library-db', 'none']);
  Assert.AreEqual(Stamp, Meta(INDEXER_FINGERPRINT_META_KEY));
  Assert.AreEqual('0', FilesRead);
end;

procedure TDLTV311tailsRenewalTest.Lint_ChangedDefinesReadAll;
begin
  Run(['index', '--project', 'App.dproj', '--db', Db, '--library-db', 'none']);
  MarkRows;
  ChangeOneUnit;
  var Proj: string:= TPath.Combine(FTemp, 'App.dproj');
  TFile.WriteAllText(Proj, TFile.ReadAllText(Proj).Replace('APPDEF;', 'APPDEF;OTHERDEF;'), TEncoding.ASCII);
  Run(['lint', UnitFile(CHANGED), '--db', Db, '--library-db', 'none']);
  Assert.AreEqual(IntToStr(UNIT_COUNT + 1), FilesRead, 'every unit and the program');
end;

procedure TDLTV311tailsRenewalTest.Hint_NamesTheOptions;
begin
  Run(['index', '--project', 'App.dproj', '--db', Db, '--library-db', 'none', '--platform', 'Win32']);
  ChangeOneUnit;
  var R: TDLRunResult:= Run(['query', '--name', 'P1', '--db', Db]);
  Assert.IsTrue(R.StdErr.Contains('App.dproj" --db') and R.StdErr.Contains(' --platform "Win32"'), R.StdErr);
end;

function TDLTV311tailsRenewalTest.LibraryDb: string;
begin
  Result:= TPath.Combine(FTemp, 'lib.sqlite');
end;

procedure TDLTV311tailsRenewalTest.IndexWithLibrary;
begin
  var Folder: string:= TPath.Combine(FTemp, 'lib');
  TDirectory.CreateDirectory(Folder);
  TFile.WriteAllText(TPath.Combine(Folder, 'LibUnit.pas'), 'unit LibUnit;'#13#10'interface'#13#10'procedure LibCall;'#13#10'implementation'#13#10 +
    'procedure LibCall;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
  Run(['index', Folder, '--db', LibraryDb]);
  TFile.WriteAllText(UnitFile(CHANGED), TFile.ReadAllText(UnitFile(CHANGED)).Replace('interface'#13#10, 'interface'#13#10'uses LibUnit;'#13#10)
    .Replace('begin'#13#10, 'begin'#13#10'  LibCall;'#13#10), TEncoding.ASCII);
  Run(['index', '--project', 'App.dproj', '--db', Db, '--library-db', LibraryDb]);
  CheckLibraryKept('premise');
  MarkRows;
  ChangeOneUnit;
end;

procedure TDLTV311tailsRenewalTest.CheckLibraryKept(const pSaid: string);
begin
  var Stores: string:= Meta(EXTERNAL_STORES_META_KEY);
  Assert.IsTrue(Stores.Contains('lib.sqlite') and not Stores.Contains('"partial"'), pSaid + ': ' + Stores);
  Assert.AreEqual('LibUnit.LibCall', TT4fSqlite.Scalar(Db, BOUND_SQL), pSaid);
end;

procedure TDLTV311tailsRenewalTest.Lint_RepeatsTheLibrary(const pLibrary: string);
begin
  IndexWithLibrary;
  var Args: TArray<string>:= ['lint', UnitFile(CHANGED), '--db', Db];
  if pLibrary <> '' then
    Args:= Args + ['--library-db', pLibrary];
  var R: TDLRunResult:= Run(Args);
  Assert.IsTrue(R.StdErr.Contains('reindexed incrementally'), R.StdErr);
  Assert.AreEqual('1', FilesRead, R.StdErr);
  CheckLibraryKept(R.StdErr);
end;

procedure TDLTV311tailsRenewalTest.Lint_LibraryGone;
begin
  IndexWithLibrary;
  TFile.Delete(LibraryDb);
  var R: TDLRunResult:= Run(['lint', UnitFile(CHANGED), '--db', Db]);
  Assert.IsTrue(R.StdErr.Contains('NOT reindexed (its library ' + LibraryDb + ' does not exist any more'), R.StdErr);
  Assert.AreEqual('0', FilesRead, R.StdErr);
end;

procedure TDLTV311tailsRenewalTest.Mcp_RepeatsTheLibrary;
begin
  IndexWithLibrary;
  var Said: string:= McpReindex;
  Assert.AreEqual('1', FilesRead, Said);
  CheckLibraryKept(Said);
  TFile.Delete(LibraryDb);
  MarkRows;
  ChangeOneUnit;
  Said:= McpReindex;
  Assert.IsTrue(Said.Contains('does not exist any more'), Said);
  Assert.AreEqual('0', FilesRead, Said);
end;

procedure TDLTV311tailsRenewalTest.Lsp_RepeatsTheLibrary;
begin
  IndexWithLibrary;
  var Said: string:= LspReindexCall;
  Assert.IsTrue(Said.Contains(' --library-db "' + LibraryDb + '"'), Said);
  TFile.Delete(LibraryDb);
  Assert.AreEqual('', LspReindexCall);
end;

procedure TDLTV311tailsRenewalTest.Mcp_ReindexReadsTheChangedFileOnly;
begin
  Run(['index', '--project', 'App.dproj', '--db', Db, '--library-db', 'none', '--platform', 'Win32']);
  var Stamp: string:= Meta(INDEXER_FINGERPRINT_META_KEY);
  MarkRows;
  ChangeOneUnit;
  var Said: string:= McpReindex;
  Assert.AreEqual(Stamp, Meta(INDEXER_FINGERPRINT_META_KEY), Said);
  Assert.AreEqual('1', FilesRead, Said);
end;

function TDLTV311tailsRenewalTest.McpReindex: string;
begin
  var Answers: TT4fRpcResult:= TT4fRpc.McpSession(TDLPaths.EngineExe, FTemp, Db, [
    TT4fRpc.Msg(1, 'initialize', '{}'),
    TT4fRpc.Msg(CALL_ID, 'tools/call', '{"name":"reindex","arguments":{"project":' + TT4fRpc.JStr(TPath.Combine(FTemp, 'App.dproj')) + '}}')], [], SESSION_MS);
  try
    Assert.IsNotNull(Answers.ResultOf(CALL_ID), 'the tool answers');
    Result:= Answers.ResultOf(CALL_ID).ToJSON;
  finally
    Answers.Free;
  end;
end;

procedure TDLTV311tailsRenewalTest.Lsp_ReindexNamesTheOptions;
begin
  Run(['index', '--project', 'App.dproj', '--db', Db, '--library-db', 'none', '--platform', 'Win32', '--build-config', 'Release']);
  var Said: string:= LspReindexCall;
  Assert.IsTrue(Said.Contains(' --platform "Win32" --build-config "Release"'), Said);
end;

function TDLTV311tailsRenewalTest.LspReindexCall: string;
begin
  var Stub: string:= TPath.Combine(FTemp, 'stub.cmd');
  var Calls: string:= TPath.Combine(FTemp, 'calls.txt');
  if TFile.Exists(Calls) then
    TFile.Delete(Calls);
  TFile.WriteAllText(Stub, '@echo %*>>"%~dp0calls.txt"'#13#10'@exit /b 0'#13#10, TEncoding.ASCII);
  SetEnvironmentVariable(ENV_MARK, PChar(Db));
  SetEnvironmentVariable(ENV_REINDEX, PChar(Stub));
  try
    var Uri: string:= TT4fRpc.FileUri(UnitFile(CHANGED));
    TT4fRpc.LspSession(TDLPaths.EngineExe, FTemp, Db, [
      TT4fLspReq.Req('initialize', '{"processId":null,"rootUri":null,"capabilities":{}}'),
      TT4fLspReq.Note('textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + ',"languageId":"pascal","version":1,"text":' +
        TT4fRpc.JStr(TFile.ReadAllText(UnitFile(CHANGED))) + '}}'),
      TT4fLspReq.Req('textDocument/hover', TT4fRpc.PosParams(Uri, HOVER_LINE, HOVER_COL))], [], SESSION_MS).Free;
  finally
    SetEnvironmentVariable(ENV_MARK, nil);
    SetEnvironmentVariable(ENV_REINDEX, nil);
  end;
  { the stub is not a child the session waits for }
  var Limit: UInt64:= GetTickCount64 + STUB_WAIT_MS;
  while not TFile.Exists(Calls) and (GetTickCount64 < Limit) do
    Sleep(STUB_SLICE_MS);
  Result:= if TFile.Exists(Calls) then TFile.ReadAllText(Calls) else '';
end;

procedure TDLTV311tailsRenewalTest.Mark_RoundTripAndBadValue;
begin
  var O: TIndexBuildOptions:= Default(TIndexBuildOptions);
  Assert.AreEqual('', O.AsMark);
  Assert.AreEqual('', TIndexBuildOptions.OfMark('').AsArgs);
  O.ProjectExt:= '.DPROJ';
  O.Platform:= 'Win32';
  O.Config:= 'My Release';
  O.TargetCompiler:= '29';
  O.NoPreprocess:= True;
  Assert.AreEqual('ext=.dproj;platform=Win32;config=My Release;target=29;pp=0', O.AsMark);
  Assert.AreEqual(' --platform "Win32" --build-config "My Release" --target-compiler "29" --no-preprocess', TIndexBuildOptions.OfMark(O.AsMark).AsArgs);
  Assert.AreEqual(' --platform "Win32"', TIndexBuildOptions.OfMark('platform=Win32;config=x" --db "other').AsArgs);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311tailsRenewalTest);

end.
