unit DLT.V230xres23f.ScopeAndArgs;

/// <summary>2.3 row XRES23F. A: a bare call whose name a LATER used unit declares that only the platform library
/// holds binds that library routine, not the earlier project unit's (`uses XrfRtl, Winapi.Windows` then
/// `DeleteFile(..)` = Winapi.Windows.DeleteFile, as dcc and DelphiLSP answer). B: a one-character TRUE constant
/// (`KeySep = '='`) or literal is a Char to overload resolution: IndexOf(Char) beside IndexOf(string). C: a
/// TArray&lt;string&gt; argument picks the `array of string` overload beside `array of const` / IEnumerable.</summary>
/// <remarks>Fixture tests\fixtures\v230xres23f-lib (project index with the platform library DB, read only).
/// RED on the base 732e7866b: A1 A2 B1 B2 C1 C2. Controls (green before and after): AC1 (a name the library unit does
/// not declare keeps the project edge), AC2 (the project unit listed AFTER Winapi.Windows wins), AC3 (the
/// implementation uses come after the interface uses), BC1 (a TYPED constant is a string), BC2 (a two-character
/// constant is a string), BC3 (a string variable). Category v230xres23f.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Library units hiding project routines, Char constants and dynamic array arguments (2.3 row XRES23F).</summary>
  [TestFixture]
  [Category('v230xres23f')]
  TDLV230xres23fTest = class
  strict private
    FWork: string;
    FDb: string;
    FSetupError: string;
    function Site(const pFile: string; pLine: Integer; const pName: string): string;
  public
    /// <summary>Indexes the fixture into a scratch DB with the platform library (read only).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A1 `DeleteFile(..)` after `uses XrfRtl, Winapi.Windows`: Winapi.Windows.DeleteFile, no project edge.</summary>
    [Test] procedure A1LaterLibraryUnitHidesDeleteFile;
    /// <summary>A2 `Sleep(10)` in the same unit: Winapi.Windows.Sleep, no project edge.</summary>
    [Test] procedure A2LaterLibraryUnitHidesSleep;
    /// <summary>AC1 CONTROL `XrfOnly('b')` (Winapi.Windows does not declare it): XrfRtl.XrfOnly, certain.</summary>
    [Test] procedure AC1UndeclaredNameKeepsProjectEdge;
    /// <summary>AC2 CONTROL `uses Winapi.Windows, XrfRtl`: XrfRtl.DeleteFile, certain.</summary>
    [Test] procedure AC2LaterProjectUnitWins;
    /// <summary>AC3 CONTROL Winapi.Windows in the interface uses, XrfRtl in the implementation uses: XrfRtl.DeleteFile.</summary>
    [Test] procedure AC3ImplementationUsesComeLater;
    /// <summary>B1 `T.IndexOf(KeySep)` with `KeySep = '='`: IndexOf(Char) (line 13), certain.</summary>
    [Test] procedure B1CharConstantPicksCharOverload;
    /// <summary>B2 `T.IndexOf('x')`: IndexOf(Char) (line 13), certain.</summary>
    [Test] procedure B2CharLiteralPicksCharOverload;
    /// <summary>BC1 CONTROL `T.IndexOf(KeyTyped)` with `KeyTyped: string = '='`: IndexOf(string) (line 14).</summary>
    [Test] procedure BC1TypedConstantIsString;
    /// <summary>BC2 CONTROL `T.IndexOf(KeyLong)` with `KeyLong = '=='`: IndexOf(string) (line 14).</summary>
    [Test] procedure BC2LongConstantIsString;
    /// <summary>BC3 CONTROL `T.IndexOf(S)` with S: string: IndexOf(string) (line 14).</summary>
    [Test] procedure BC3StringVariableIsString;
    /// <summary>C1 `TXrfText.Join(',', Names)` with Names: TArray&lt;string&gt;: Join(.., array of string) (line 11).</summary>
    [Test] procedure C1DynArrayPicksOpenArrayOfElement;
    /// <summary>C2 the same with a var-section variable L: TArray&lt;string&gt;.</summary>
    [Test] procedure C2DynArrayVarPicksOpenArrayOfElement;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 XRES23F: the platform library DB lives at this fixed machine path (as v230xres23b); read only
  MSG_LEN = 900;
  UNIT_LATE = 'XrfLate.pas';
  UNIT_ARGS = 'XrfArgs.pas';
  NO_EDGE = '|-|-';
  RTL_DELETE = '-|certain|XrfRtl.DeleteFile@7';
  CHAR_OVL = '-|certain|XrfStr.TXrfText.IndexOf@13';
  STR_OVL = '-|certain|XrfStr.TXrfText.IndexOf@14';
  LINE_DELETE = 15;
  LINE_SLEEP = 16;
  LINE_ONLY = 17;
  LINE_IMPL_DELETE = 17;
  LINE_KEYSEP = 26;
  LINE_KEYTYPED = 27;
  LINE_KEYLONG = 28;
  LINE_STRVAR = 29;
  LINE_CHARLIT = 30;
  LINE_JOIN = 31;
  LINE_JOIN_VAR = 32;
  JOIN_STR = '-|certain|XrfStr.TXrfText.Join@11';

{ external target|edge confidence|edge target qname@target line -- or '<n refs>' when the site is not unique. }
function TDLV230xres23fTest.Site(const pFile: string; pLine: Integer; const pName: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(r.external_target,''-'') AS et, COALESCE(ce.confidence,''-'') AS c, ' +
    'COALESCE(t.qualified_name || ''@'' || t.start_line,''-'') AS tq FROM refs r JOIN files f ON f.id=r.file_id ' +
    'LEFT JOIN call_edges ce ON ce.ref_id=r.id LEFT JOIN symbols t ON t.id=ce.target_symbol_id ' +
    'WHERE f.path LIKE ''%\' + pFile + ''' AND r.start_line=' + IntToStr(pLine) +
    ' AND r.name_text=''' + pName + ''' AND r.kind=''call''');
  if R.RowCount <> 1 then Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'et') + '|' + R.Cell(0, 'c') + '|' + R.Cell(0, 'tq');
end;

procedure TDLV230xres23fTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230xres23f');
  FDb:= TPath.Combine(FWork, 'xrf.sqlite');
  var Ix: TDLRunResult:= TDLEngine.Run(['index', '--project', TDLPaths.Repo('tests\fixtures\v230xres23f-lib\XrfLib.dpr'),
    '--db', FDb, '--library-db', LIBRARY_DB], FWork);
  if not TFile.Exists(FDb) then
    FSetupError:= 'library index made no db: ' + Copy(Ix.StdOut + Ix.StdErr, 1, MSG_LEN);
end;

procedure TDLV230xres23fTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV230xres23fTest.A1LaterLibraryUnitHidesDeleteFile;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('Winapi.Windows.DeleteFile' + NO_EDGE, Site(UNIT_LATE, LINE_DELETE, 'DeleteFile'), 'DeleteFile');
end;

procedure TDLV230xres23fTest.A2LaterLibraryUnitHidesSleep;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('Winapi.Windows.Sleep' + NO_EDGE, Site(UNIT_LATE, LINE_SLEEP, 'Sleep'), 'Sleep');
end;

procedure TDLV230xres23fTest.AC1UndeclaredNameKeepsProjectEdge;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('-|certain|XrfRtl.XrfOnly@9', Site(UNIT_LATE, LINE_ONLY, 'XrfOnly'), 'XrfOnly');
end;

procedure TDLV230xres23fTest.AC2LaterProjectUnitWins;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(RTL_DELETE, Site('XrfEarly.pas', LINE_DELETE, 'DeleteFile'), 'DeleteFile');
end;

procedure TDLV230xres23fTest.AC3ImplementationUsesComeLater;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(RTL_DELETE, Site('XrfImpl.pas', LINE_IMPL_DELETE, 'DeleteFile'), 'DeleteFile');
end;

procedure TDLV230xres23fTest.B1CharConstantPicksCharOverload;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(CHAR_OVL, Site(UNIT_ARGS, LINE_KEYSEP, 'IndexOf'), 'IndexOf(KeySep)');
end;

procedure TDLV230xres23fTest.B2CharLiteralPicksCharOverload;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(CHAR_OVL, Site(UNIT_ARGS, LINE_CHARLIT, 'IndexOf'), 'IndexOf(''x'')');
end;

procedure TDLV230xres23fTest.BC1TypedConstantIsString;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(STR_OVL, Site(UNIT_ARGS, LINE_KEYTYPED, 'IndexOf'), 'IndexOf(KeyTyped)');
end;

procedure TDLV230xres23fTest.BC2LongConstantIsString;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(STR_OVL, Site(UNIT_ARGS, LINE_KEYLONG, 'IndexOf'), 'IndexOf(KeyLong)');
end;

procedure TDLV230xres23fTest.BC3StringVariableIsString;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(STR_OVL, Site(UNIT_ARGS, LINE_STRVAR, 'IndexOf'), 'IndexOf(S)');
end;

procedure TDLV230xres23fTest.C1DynArrayPicksOpenArrayOfElement;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(JOIN_STR, Site(UNIT_ARGS, LINE_JOIN, 'Join'), 'Join(.., Names)');
end;

procedure TDLV230xres23fTest.C2DynArrayVarPicksOpenArrayOfElement;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(JOIN_STR, Site(UNIT_ARGS, LINE_JOIN_VAR, 'Join'), 'Join(.., L)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230xres23fTest);
end.
