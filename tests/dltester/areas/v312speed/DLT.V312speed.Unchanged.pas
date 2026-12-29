unit DLT.V312speed.Unchanged;

/// <summary>An index run in which nothing changed leaves the calls and the dispatch stage out although a library is named (2.12),
/// and every kind of change still does the whole work.</summary>
/// <remarks>The danger is an index that stays old without a word. So each change is judged by the rows: after the run they must
/// be those of a new index of the same sources with the same library. A real engine process; one fixture folder per test.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Two project units, a unit found by the search path and a small library, each indexed by the engine.</summary>
  [TestFixture]
  [Category('v312speed')]
  TDLTV312UnchangedTest = class
  strict private
    FWork: string;
    function Path(const pName: string): string;
    procedure Put(const pName, pText: string);
    procedure PutProject(const pDefine, pShared: string);
    procedure PutLibrary(const pFolder, pMore: string);
    procedure IndexLibrary(const pFolder, pDb: string);
    function IndexProject(const pDb, pLib: string): string;
    procedure IndexAndStop(const pDb, pLib, pGate: string);
    function Rows(const pDb, pQuery: string): string;
    procedure Alter(const pDb, pSql: string);
    function Derived(const pDb: string): string;
    function EveryTable(const pDb: string): string;
    class function FirstDifference(const pLeft, pRight: string): string;
    procedure Baseline;
    procedure ExpectFullWork(const pLib: string);
  public
    /// <summary>Writes the sources and indexes the library.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The second run says that both stages were left out and changes no row of any table.</summary>
    [Test]
    procedure UnchangedRunLeavesTheCallsOut;
    /// <summary>A unit with another text.</summary>
    [Test]
    procedure ChangedFile;
    /// <summary>A unit that is gone from the project and from the disk.</summary>
    [Test]
    procedure RemovedFile;
    /// <summary>A unit with a new name, its users changed too.</summary>
    [Test]
    procedure RenamedUnit;
    /// <summary>A define of the project file; no source file changed.</summary>
    [Test]
    procedure ChangedDefine;
    /// <summary>A search path of the project file that finds another file of the same unit name.</summary>
    [Test]
    procedure ChangedSearchPath;
    /// <summary>The same project with an index of another library.</summary>
    [Test]
    procedure AnotherLibrary;
    /// <summary>The library was indexed again after its source changed.</summary>
    [Test]
    procedure RebuiltLibrary;
    /// <summary>A run that was ended between the calls and the dispatch stage after the library changed: the calls stage has
    /// already written down the new library.</summary>
    [Test]
    procedure StoppedBeforeTheDispatchStage;
    /// <summary>A run that was ended before the calls stage after a file changed.</summary>
    [Test]
    procedure StoppedBeforeTheCallsStage;
    /// <summary>Edges of an engine with another resolver.</summary>
    [Test]
    procedure EdgesOfAnotherEngine;
    /// <summary>An index without the facts about unit initialisation.</summary>
    [Test]
    procedure NoInitDepsStamp;
    /// <summary>A library whose last index run did not end: its state has no name, so nothing can be said about it.</summary>
    [Test]
    procedure UnfinishedLibrary;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  Winapi.Windows,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.DApt,
  FireDAC.Phys.SQLite,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  LIB_DB        = 'lib.sqlite';
  LIB2_DB       = 'lib2.sqlite';
  PROJECT_DB    = 'p.sqlite';
  CLEAN_DB      = 'clean.sqlite';
  SKIPPED       = 'stage: calls -- skipped, no file changed and the library is the one';
  DISPATCH_RUNS = 'stage: dispatch';
  GATE_WAIT_MS  = 120000;
  GATE_POLL_MS  = 20;
  LIB_UNIT      = 'unit LibBase;~interface~type~  TLibBase = class~  public~    procedure Go; virtual;~    procedure Open;~%s  end;~' +
    '  TLibClass = class of TLibBase;~procedure LibCall(AClass: TLibClass);~implementation~procedure TLibBase.Go;~begin~end;~' +
    'procedure TLibBase.Open;~begin~  Go;~end;~%sprocedure LibCall(AClass: TLibClass);~begin~end;~end.~';
  LIB_EXTRA     = '    procedure Extra; virtual;~';
  LIB_EXTRA_IMP = 'procedure TLibBase.Extra;~begin~end;~';
  MAIN_UNIT     = 'unit UMain;~interface~uses LibBase, UHelp, UShared;~type~  IThing = interface~    procedure Act;~  end;~' +
    '  TMine = class(TLibBase, IThing)~  public~    procedure Act;~    procedure Go; override;~    procedure Run(const AThing: IThing);~  end;~' +
    'implementation~procedure TMine.Act;~begin~  Open;~end;~procedure TMine.Go;~begin~  inherited Go;~end;~' +
    'procedure TMine.Run(const AThing: IThing);~begin~  AThing.Act;~  Open;~  Extra;~  Help(1);~  FromShared;~  LibCall(TMine);~' +
    '{$IFDEF SPECIAL}~  HelpSpecial;~{$ELSE}~  HelpPlain;~{$ENDIF}~end;~initialization~  HelpPlain;~end.~';
  HELP_UNIT     = 'unit UHelp;~interface~procedure Help(A: Integer);~procedure HelpSpecial;~procedure HelpPlain;~implementation~' +
    'procedure Help(A: Integer);~begin~  if A > 0 then Help(A - 1);~end;~procedure HelpSpecial;~begin~  Help(2);~end;~' +
    'procedure HelpPlain;~begin~  Help(3);~end;~end.~';

function TDLTV312UnchangedTest.Path(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLTV312UnchangedTest.Put(const pName, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFileDir(Path(pName)));
  TFile.WriteAllText(Path(pName), pText.Replace('~', #13#10), TEncoding.ASCII);
end;

procedure TDLTV312UnchangedTest.PutProject(const pDefine, pShared: string);
begin
  Put('p\P.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">~  <PropertyGroup>~    <MainSource>P.dpr</MainSource>~' +
    '    <Platform Condition="''$(Platform)''==''''">Win64</Platform>~    <DCC_Define>' + pDefine + '</DCC_Define>~    <DCC_UnitSearchPath>' + pShared +
    '</DCC_UnitSearchPath>~  </PropertyGroup>~  <ItemGroup>~    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>~' +
    '  </ItemGroup>~</Project>~');
end;

procedure TDLTV312UnchangedTest.PutLibrary(const pFolder, pMore: string);
begin
  Put(pFolder + '\LibBase.pas', Format(LIB_UNIT, [(if pMore = '' then '' else LIB_EXTRA), (if pMore = '' then '' else LIB_EXTRA_IMP)]));
end;

procedure TDLTV312UnchangedTest.IndexLibrary(const pFolder, pDb: string);
begin
  var R: TDLRunResult:= TDLEngine.Run(['index', Path(pFolder), '--db', Path(pDb)], FWork);
  Assert.AreEqual(0, R.ExitCode, 'library index: ' + R.StdErr);
end;

function TDLTV312UnchangedTest.IndexProject(const pDb, pLib: string): string;
begin
  var R: TDLRunResult:= TDLEngine.Run(['index', '--project', Path('p\P.dproj'), '--db', Path(pDb), '--library-db', Path(pLib)], FWork);
  Assert.AreEqual(0, R.ExitCode, 'project index: ' + R.StdErr);
  Result:= R.StdOut + R.StdErr;
end;

{ Starts an index run of the project, waits until it stands at the gate pGate and ends the process there. }
procedure TDLTV312UnchangedTest.IndexAndStop(const pDb, pLib, pGate: string);
begin
  var GateVar: string:= 'DRAGLINT_TEST_GATE_' + pGate;
  SetEnvironmentVariable(PChar(GateVar), PChar(FWork));
  var Run: TDLAsyncProcess:= nil;
  try
    Run:= TDLAsyncProcess.Start(TDLPaths.EngineExe, ['index', '--project', Path('p\P.dproj'), '--db', Path(pDb), '--library-db', Path(pLib)], FWork);
    var Since: UInt64:= GetTickCount64;
    while Run.Running and not TFile.Exists(Path(pGate + '.reached')) and (GetTickCount64 - Since < GATE_WAIT_MS) do
      TThread.Sleep(GATE_POLL_MS);
    Assert.IsTrue(TFile.Exists(Path(pGate + '.reached')) and Run.Running, 'the run did not stand at the gate ' + pGate);
    Run.Kill;
  finally
    Run.Free;
    SetEnvironmentVariable(PChar(GateVar), nil);
  end;
end;

{ The rows of one query, sorted by their text. }
function TDLTV312UnchangedTest.Rows(const pDb, pQuery: string): string;
begin
  var Conn: TFDConnection:= TFDConnection.Create(nil);
  var Query: TFDQuery:= TFDQuery.Create(nil);
  var Lines: TStringList:= TStringList.Create;
  try
    Conn.DriverName:= 'SQLite';
    Conn.Params.Values['Database']:= Path(pDb);
    Conn.LoginPrompt:= False;
    Conn.Open;
    Query.Connection:= Conn;
    Query.Open(pQuery);
    while not Query.Eof do
    begin
      var Cells: TArray<string>;
      SetLength(Cells, Query.FieldCount);
      for var I: Integer:= 0 to High(Cells) do Cells[I]:= if Query.Fields[I].IsNull then '<null>' else Query.Fields[I].AsString;
      Lines.Add(string.Join('|', Cells) + '|');
      Query.Next;
    end;
    Lines.CaseSensitive:= True;
    Lines.Sort;
    Result:= Lines.Text;
  finally
    Lines.Free;
    Query.Free;
    Conn.Free;
  end;
end;

procedure TDLTV312UnchangedTest.Alter(const pDb, pSql: string);
begin
  var Conn: TFDConnection:= TFDConnection.Create(nil);
  try
    Conn.DriverName:= 'SQLite';
    Conn.Params.Values['Database']:= Path(pDb);
    Conn.LoginPrompt:= False;
    Conn.Open;
    Conn.ExecSQL(pSql);
  finally
    Conn.Free;
  end;
end;

{ What the link, calls and dispatch stages derived, by names and places instead of row ids. }
function TDLTV312UnchangedTest.Derived(const pDb: string): string;
const
  PLACE = 'f.path, r.start_line, r.start_col, r.name_text, r.kind';
begin
  Result:=
    '[refs]' + Rows(pDb, 'SELECT ' + PLACE + ', t.qualified_name, r.receiver_text, r.external_target, r.receiver_type_text, r.external_kind ' +
      'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols t ON t.id = r.symbol_id') +
    '[edges]' + Rows(pDb, 'SELECT ' + PLACE + ', t.qualified_name, e.confidence FROM call_edges e JOIN refs r ON r.id = e.ref_id ' +
      'JOIN files f ON f.id = r.file_id JOIN symbols t ON t.id = e.target_symbol_id') +
    '[dispatch]' + Rows(pDb, 'SELECT b.qualified_name, i.qualified_name, d.kind, d.confidence FROM dispatch_edges d ' +
      'JOIN symbols b ON b.id = d.base_symbol_id JOIN symbols i ON i.id = d.impl_symbol_id') +
    '[classref]' + Rows(pDb, 'SELECT ' + PLACE + ', c.arg_index, c.class_qname, c.param_qname, c.confidence FROM classref_args c ' +
      'JOIN refs r ON r.id = c.ref_id JOIN files f ON f.id = r.file_id') +
    '[init]' + Rows(pDb, 'SELECT u.qualified_name, d.target_unit, d.via_name FROM init_deps d JOIN symbols u ON u.id = d.unit_symbol_id');
end;

{ The first line in which two texts differ, for the message of a failed test. }
class function TDLTV312UnchangedTest.FirstDifference(const pLeft, pRight: string): string;
begin
  var Left : TArray<string>:= pLeft.Split([#13#10]);
  var Right: TArray<string>:= pRight.Split([#13#10]);
  var Table: string:= '';
  for var I: Integer:= 0 to High(Left) do
  begin
    if Left[I].Contains('|]') then Table:= Left[I].Substring(0, Left[I].IndexOf(']') + 1);
    if I > High(Right) then Exit(Table + ' ends early');
    if Left[I] <> Right[I] then Exit(Format('%s "%s" is now "%s"', [Table, Left[I], Right[I]]));
  end;
  Result:= 'more lines at the end';
end;

{ Every row of every table but three: the key / value table and repo_copy hold the times of the runs, and the closure cache says nothing about the
  sources (a run keeps a unit there once its file is some seconds old). }
function TDLTV312UnchangedTest.EveryTable(const pDb: string): string;
begin
  Result:= '';
  for var Name: string in Rows(pDb, 'SELECT name FROM sqlite_master WHERE type = ''table'' AND name NOT IN (''schema_meta'', ''closure_cache'', ''repo_copy'') AND name NOT LIKE ''%fts%''')
    .Split([#13#10], TStringSplitOptions.ExcludeEmpty) do
    Result:= Result + '[' + Name + ']' + Rows(pDb, 'SELECT * FROM "' + Name.TrimRight(['|']) + '"');
end;

procedure TDLTV312UnchangedTest.Setup;
begin
  FWork:= TDLWorkDir.New('v312speed');
  PutLibrary('lib', '');
  IndexLibrary('lib', LIB_DB);
  Put('p\P.dpr', 'program P;~uses~  UMain in ''UMain.pas'',~  UHelp in ''UHelp.pas'',~  UGone in ''UGone.pas'';~begin~end.~');
  Put('p\UMain.pas', MAIN_UNIT);
  Put('p\UHelp.pas', HELP_UNIT);
  Put('p\UGone.pas', 'unit UGone;~interface~uses UHelp;~procedure Gone;~implementation~procedure Gone;~begin~  Help(4);~end;~end.~');
  Put('one\UShared.pas', 'unit UShared;~interface~procedure FromShared;~implementation~procedure FromShared;~begin~end;~end.~');
  Put('two\UShared.pas', 'unit UShared;~interface~~procedure FromShared;~implementation~uses UHelp;~procedure FromShared;~begin~  Help(5);~end;~end.~');
  PutProject('PLAIN', '..\one');
end;

procedure TDLTV312UnchangedTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ An index of the project, and the control that a run after it leaves the two stages out. }
procedure TDLTV312UnchangedTest.Baseline;
const
  NEXT_SECOND_MS = 1100;
begin
  IndexProject(PROJECT_DB, LIB_DB);
  Sleep(NEXT_SECOND_MS); { a file written in the second it was read in is read once more by the next run: that must be over here, not later }
  Assert.Contains(IndexProject(PROJECT_DB, LIB_DB), SKIPPED, 'control: a run without a change');
end;

{ The run after a change: both stages run, the rows are those of a new index, and the run after it has nothing to do. }
procedure TDLTV312UnchangedTest.ExpectFullWork(const pLib: string);
begin
  var Said: string:= IndexProject(PROJECT_DB, pLib);
  Assert.IsFalse(Said.Contains('stage: calls -- skipped'), 'the calls stage was left out: ' + Said);
  Assert.Contains(Said, DISPATCH_RUNS);
  IndexProject(CLEAN_DB, pLib);
  Assert.AreEqual(Derived(CLEAN_DB), Derived(PROJECT_DB), 'the rows are not those of a new index');
  Assert.Contains(IndexProject(PROJECT_DB, pLib), SKIPPED, 'the run after it has nothing to do');
end;

procedure TDLTV312UnchangedTest.UnchangedRunLeavesTheCallsOut;
begin
  Baseline;  { its second run also settles the sizes of files that were written in the second of the first run }
  var Before: string:= EveryTable(PROJECT_DB);
  Assert.Contains(Before, 'LibBase.TLibBase.Open', 'control: the library is bound');
  Assert.Contains(Derived(PROJECT_DB), 'UMain.TMine.Act|', 'control: edges are there');
  var Said: string:= IndexProject(PROJECT_DB, LIB_DB);
  Assert.Contains(Said, SKIPPED);
  Assert.IsFalse(Said.Contains(DISPATCH_RUNS), Said);
  var After: string:= EveryTable(PROJECT_DB);
  Assert.IsTrue(Before = After, FirstDifference(Before, After));
end;

procedure TDLTV312UnchangedTest.ChangedFile;
begin
  Baseline;
  Put('p\UHelp.pas', HELP_UNIT.Replace('  Help(3);', '  HelpSpecial; Help(3);'));
  ExpectFullWork(LIB_DB);
end;

procedure TDLTV312UnchangedTest.RemovedFile;
begin
  Baseline;
  TFile.Delete(Path('p\UGone.pas'));
  Put('p\P.dpr', 'program P;~uses~  UMain in ''UMain.pas'',~  UHelp in ''UHelp.pas'';~begin~end.~');
  ExpectFullWork(LIB_DB);
  Assert.IsFalse(Derived(PROJECT_DB).Contains('UGone'), 'rows of the removed unit are left');
end;

procedure TDLTV312UnchangedTest.RenamedUnit;
begin
  Baseline;
  TFile.Delete(Path('p\UHelp.pas'));
  Put('p\UAid.pas', HELP_UNIT.Replace('unit UHelp', 'unit UAid'));
  Put('p\UMain.pas', MAIN_UNIT.Replace('UHelp', 'UAid'));
  Put('p\UGone.pas', 'unit UGone;~interface~uses UAid;~procedure Gone;~implementation~procedure Gone;~begin~  Help(4);~end;~end.~');
  Put('p\P.dpr', 'program P;~uses~  UMain in ''UMain.pas'',~  UAid in ''UAid.pas'',~  UGone in ''UGone.pas'';~begin~end.~');
  ExpectFullWork(LIB_DB);
  Assert.Contains(Derived(PROJECT_DB), 'UAid.HelpPlain');
end;

procedure TDLTV312UnchangedTest.ChangedDefine;
begin
  Baseline;
  PutProject('SPECIAL', '..\one');
  ExpectFullWork(LIB_DB);
end;

procedure TDLTV312UnchangedTest.ChangedSearchPath;
begin
  Baseline;
  PutProject('PLAIN', '..\two');
  ExpectFullWork(LIB_DB);
  Assert.Contains(Derived(PROJECT_DB), 'two\UShared.pas');
end;

procedure TDLTV312UnchangedTest.AnotherLibrary;
begin
  Baseline;
  PutLibrary('lib2', LIB_EXTRA);
  IndexLibrary('lib2', LIB2_DB);
  ExpectFullWork(LIB2_DB);
  Assert.Contains(Derived(PROJECT_DB), 'LibBase.TLibBase.Extra');
end;

procedure TDLTV312UnchangedTest.RebuiltLibrary;
begin
  Baseline;
  PutLibrary('lib', LIB_EXTRA);
  TThread.Sleep(1100);  { the time stamp of the library counts seconds }
  IndexLibrary('lib', LIB_DB);
  ExpectFullWork(LIB_DB);
  Assert.Contains(Derived(PROJECT_DB), 'LibBase.TLibBase.Extra');
end;

procedure TDLTV312UnchangedTest.StoppedBeforeTheDispatchStage;
begin
  Baseline;
  PutLibrary('lib2', LIB_EXTRA);
  IndexLibrary('lib2', LIB2_DB);
  IndexAndStop(PROJECT_DB, LIB2_DB, 'dispatch');
  Alter(PROJECT_DB, 'DELETE FROM dispatch_edges');  { so that a dispatch stage that does not run is seen }
  ExpectFullWork(LIB2_DB);
end;

procedure TDLTV312UnchangedTest.StoppedBeforeTheCallsStage;
begin
  Baseline;
  Put('p\UHelp.pas', HELP_UNIT.Replace('  Help(3);', '  HelpSpecial; Help(3);'));
  IndexAndStop(PROJECT_DB, LIB_DB, 'calls');
  ExpectFullWork(LIB_DB);
end;

procedure TDLTV312UnchangedTest.EdgesOfAnotherEngine;
begin
  Baseline;
  Alter(PROJECT_DB, 'UPDATE schema_meta SET value = replace(value, ''r='', ''r=0.'') WHERE key = ''resolver_fingerprint''');
  Alter(PROJECT_DB, 'DELETE FROM call_edges WHERE ref_id IN (SELECT max(ref_id) FROM call_edges)');
  ExpectFullWork(LIB_DB);
end;

procedure TDLTV312UnchangedTest.NoInitDepsStamp;
begin
  Baseline;
  Alter(PROJECT_DB, 'DELETE FROM init_deps');
  Alter(PROJECT_DB, 'DELETE FROM schema_meta WHERE key = ''init_deps_format''');
  ExpectFullWork(LIB_DB);
end;

procedure TDLTV312UnchangedTest.UnfinishedLibrary;
begin
  Baseline;
  Alter(LIB_DB, 'UPDATE schema_meta SET value = '''' WHERE key = ''resolver_fingerprint''');
  for var Turn: Integer:= 1 to 2 do
    Assert.IsFalse(IndexProject(PROJECT_DB, LIB_DB).Contains('stage: calls -- skipped'), 'run ' + Turn.ToString);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312UnchangedTest);

end.
