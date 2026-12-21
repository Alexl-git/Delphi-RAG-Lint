unit DLT.V220extrnread.Readers;

/// <summary>2.2 EXTRNREAD: five readers of refs.external_target / external_kind -- find-callers (the store's
/// name reader), find-callers --receiver-type, typeat, usages --in/--line/--col and report (excluded.external_calls)
/// -- no longer take a compiler intrinsic (`System.@intrinsic.Length`) or a namespace segment (`Lib` of
/// `X2.Lib.Strs.X2Cmp`) for a call into a library routine. A real library routine row (control database: the
/// `IntToStr` call bound to System.SysUtils.IntToStr) reads as before.</summary>
/// <remarks>Fixture tests\fixtures\extrnread (uExtRd: two spellings of one namespace, `System.Length`, a bare
/// `Length`, `IntToStr`). One RED test per fixed reader and kind on engine 2.1.0; the control tests pass on both.
/// The stored namespace targets keep the source spelling (`X2.Lib` / `x2.LIB`): the readers compare them
/// case-insensitively. Category v220extrnread.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Readers of external_target after the intrinsic / namespace kinds (2.2 EXTRNREAD).</summary>
  [TestFixture]
  [Category('v220extrnread')]
  TDLV220extrnreadReadersTest = class
  strict private
    FWork: string;
    FDb: string;
    FCtlDb: string;
    FSrc: string;
    function Cli(const pDb: string; const pArgs: array of string): string;
    function Typeat(const pDb: string; pLine, pCol: Integer): string;
    function Usages(const pDb, pName: string; pLine, pCol: Integer): string;
    function Callers(const pDb, pName: string): TArray<string>;
  public
    /// <summary>Indexes tests\fixtures\extrnread; the control copy binds the IntToStr call to a library routine.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Fixture sanity: both namespace spellings and the intrinsic are stored with their kinds.</summary>
    [Test] procedure F0FixtureRowsAreStored;
    /// <summary>find-callers --name Lib: the namespace rows are name-only, not external (RED before).</summary>
    [Test] procedure FcNamespaceIsNameOnly;
    /// <summary>find-callers --name Length: the intrinsic keeps resolution external, mode built-in.</summary>
    [Test] procedure FcIntrinsicKeepsBuiltInMode;
    /// <summary>CONTROL find-callers --name IntToStr: a library routine row stays external.</summary>
    [Test] procedure FcLibraryRoutineStillExternal;
    /// <summary>--receiver-type: a namespace segment is not counted as an untyped library caller (RED before).</summary>
    [Test] procedure RtNamespaceNotUntypedCaller;
    /// <summary>--receiver-type: an intrinsic is not counted as an untyped library caller (RED before).</summary>
    [Test] procedure RtIntrinsicNotUntypedCaller;
    /// <summary>CONTROL --receiver-type: a library routine row is still counted.</summary>
    [Test] procedure RtLibraryRoutineStillCounted;
    /// <summary>typeat on `Length` of `System.Length(N)`: no synthetic `@intrinsic` name (RED before).</summary>
    [Test] procedure TaIntrinsicNamesNoPseudoTarget;
    /// <summary>typeat on the namespace segment `Lib`: the dotted name, in either spelling.</summary>
    [Test] procedure TaNamespaceNamesDottedName;
    /// <summary>CONTROL typeat on the library routine row: the library qualified name.</summary>
    [Test] procedure TaLibraryRoutineStillBinds;
    /// <summary>usages at `Length` of `System.Length(N)`: no synthetic `@intrinsic` scope (RED before).</summary>
    [Test] procedure UsIntrinsicNoPseudoScope;
    /// <summary>usages at the namespace segment `Lib`: scope X2.Lib, both spellings counted.</summary>
    [Test] procedure UsNamespaceCountsBothSpellings;
    /// <summary>CONTROL usages at the library routine row: scope the library name.</summary>
    [Test] procedure UsLibraryRoutineScope;
    /// <summary>report: excluded.external_calls does not count the intrinsic call (RED before).</summary>
    [Test] procedure HsIntrinsicNotAnExternalCall;
    /// <summary>CONTROL report: the library routine call counts exactly once.</summary>
    [Test] procedure HsLibraryRoutineCounts;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T5bs1.Common;

const
  LINE_NS_A    = 17;
  COL_LIB      = 10;
  LINE_NS_B    = 18;
  LINE_INTR    = 19;
  COL_LENGTH   = 20;
  LINE_LIBCALL = 20;
  COL_INTTOSTR = 8;
  LIB_TARGET   = 'System.SysUtils.IntToStr';

function TDLV220extrnreadReadersTest.Cli(const pDb: string; const pArgs: array of string): string;
begin
  var A: TArray<string>:= [];
  for var X: string in pArgs do A:= A + [X];
  A:= A + ['--db', pDb];
  var R: TDLRunResult:= TDLEngine.Run(A, FWork);
  Result:= R.StdOut + #10 + R.StdErr;
end;

function TDLV220extrnreadReadersTest.Typeat(const pDb: string; pLine, pCol: Integer): string;
begin
  Result:= Cli(pDb, ['typeat', Format('%s:%d:%d', [FSrc, pLine, pCol])]);
end;

function TDLV220extrnreadReadersTest.Usages(const pDb, pName: string; pLine, pCol: Integer): string;
begin
  Result:= Cli(pDb, ['usages', '--name', pName, '--in', FSrc, '--line', IntToStr(pLine), '--col', IntToStr(pCol)]);
end;

{ One string per find-callers --json row: resolution|mode|line. }
function TDLV220extrnreadReadersTest.Callers(const pDb, pName: string): TArray<string>;
begin
  Result:= [];
  var Txt: string:= Cli(pDb, ['query', 'find-callers', '--name', pName, '--json']);
  var Arr: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(Txt.IndexOf('['), Txt.LastIndexOf(']') - Txt.IndexOf('[') + 1));
  try
    Assert.IsTrue(Arr is TJSONArray, 'find-callers --json is an array: ' + Txt);
    for var E: TJSONValue in TJSONArray(Arr) do
      Result:= Result + [Format('%s|%s|%d', [E.GetValue<string>('resolution', ''), E.GetValue<string>('mode', ''),
        E.GetValue<Integer>('start_line', 0)])];
  finally
    Arr.Free;
  end;
end;

procedure TDLV220extrnreadReadersTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v220extrnread');
  FSrc:= TDLPaths.Repo('tests\fixtures\extrnread\uExtRd.pas');
  FDb:= TPath.Combine(FWork, 'plain.sqlite');
  FCtlDb:= TPath.Combine(FWork, 'control.sqlite');
  Assert.AreEqual(0, TCR.Index(TDLPaths.Repo('tests\fixtures\extrnread'), FDb, FWork).ExitCode, 'index exit');
  TFile.Copy(FDb, FCtlDb);
  TT5.Exec(FCtlDb, 'UPDATE refs SET external_target = ''' + LIB_TARGET + ''' WHERE name_text = ''IntToStr'' AND kind = ''call'''); // dl:ok sql-injection-concat@fde1 -- REVIEWED 2026-12-21 EXTRNREAD: LIB_TARGET is a unit constant, never input
end;

procedure TDLV220extrnreadReadersTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV220extrnreadReadersTest.F0FixtureRowsAreStored;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT group_concat(r.name_text || ''='' || COALESCE(r.external_kind, ''-'') || ''>'' || COALESCE(r.external_target, ''-''), '' '') AS s ' +
    'FROM refs r WHERE r.external_kind IS NOT NULL AND r.kind = ''member-access'' ORDER BY r.start_line');
  var S: string:= R.Cell(0, 's');
  Assert.IsTrue(S.Contains('Lib=namespace>X2.Lib') and S.Contains('LIB=namespace>x2.LIB') and S.Contains('Length=intrinsic>System.@intrinsic.Length'),
    'stored rows: ' + S);
end;

procedure TDLV220extrnreadReadersTest.FcNamespaceIsNameOnly;
begin
  var Rows: TArray<string>:= Callers(FDb, 'Lib');
  Assert.IsTrue(High(Rows) = 1, 'two spellings: ' + string.Join(' ', Rows));
  for var S: string in Rows do
    Assert.IsTrue(S.StartsWith('name-only|'), 'namespace row is name-only: ' + S);
end;

procedure TDLV220extrnreadReadersTest.FcIntrinsicKeepsBuiltInMode;
begin
  var Rows: TArray<string>:= Callers(FDb, 'Length');
  Assert.IsTrue(string.Join(' ', Rows).Contains('external|built-in|' + IntToStr(LINE_INTR)), 'rows: ' + string.Join(' ', Rows));
end;

procedure TDLV220extrnreadReadersTest.FcLibraryRoutineStillExternal;
begin
  var Rows: TArray<string>:= Callers(FCtlDb, 'IntToStr');
  Assert.IsTrue(string.Join(' ', Rows).Contains('external||' + IntToStr(LINE_LIBCALL)), 'rows: ' + string.Join(' ', Rows));
end;

procedure TDLV220extrnreadReadersTest.RtNamespaceNotUntypedCaller;
begin
  var O: string:= Cli(FDb, ['query', 'find-callers', '--name', 'Lib', '--receiver-type', '*']);
  Assert.IsTrue(O.Contains('0 untyped'), O);
end;

procedure TDLV220extrnreadReadersTest.RtIntrinsicNotUntypedCaller;
begin
  var O: string:= Cli(FDb, ['query', 'find-callers', '--name', 'Length', '--receiver-type', '*']);
  Assert.IsTrue(O.Contains('0 untyped'), O);
end;

procedure TDLV220extrnreadReadersTest.RtLibraryRoutineStillCounted;
begin
  var O: string:= Cli(FCtlDb, ['query', 'find-callers', '--name', 'IntToStr', '--receiver-type', '*']);
  Assert.IsTrue(O.Contains('1 untyped'), O);
end;

procedure TDLV220extrnreadReadersTest.TaIntrinsicNamesNoPseudoTarget;
begin
  var O: string:= Typeat(FDb, LINE_INTR, COL_LENGTH);
  Assert.IsFalse(O.Contains('@intrinsic'), O);
  Assert.IsTrue(O.Contains('Resolved:'), O);
end;

procedure TDLV220extrnreadReadersTest.TaNamespaceNamesDottedName;
begin
  Assert.IsTrue(Typeat(FDb, LINE_NS_A, COL_LIB + 1).Contains('Resolved:     X2.Lib'), 'spelling A');
  Assert.IsTrue(Typeat(FDb, LINE_NS_B, COL_LIB + 1).Contains('Resolved:     x2.LIB'), 'spelling B');
end;

procedure TDLV220extrnreadReadersTest.TaLibraryRoutineStillBinds;
begin
  var O: string:= Typeat(FCtlDb, LINE_LIBCALL, COL_INTTOSTR);
  Assert.IsTrue(O.Contains('Resolved:     ' + LIB_TARGET), O);
end;

procedure TDLV220extrnreadReadersTest.UsIntrinsicNoPseudoScope;
begin
  var O: string:= Usages(FDb, 'Length', LINE_INTR, COL_LENGTH);
  Assert.IsFalse(O.Contains('@intrinsic'), O);
end;

procedure TDLV220extrnreadReadersTest.UsNamespaceCountsBothSpellings;
begin
  var O: string:= Usages(FDb, 'Lib', LINE_NS_A, COL_LIB);
  Assert.IsTrue(O.Contains('scope: symbol (X2.Lib)') and O.Contains('reads: 2'), O);
end;

procedure TDLV220extrnreadReadersTest.UsLibraryRoutineScope;
begin
  var O: string:= Usages(FCtlDb, 'IntToStr', LINE_LIBCALL, COL_INTTOSTR);
  Assert.IsTrue(O.Contains('scope: symbol (' + LIB_TARGET + ')'), O);
end;

procedure TDLV220extrnreadReadersTest.HsIntrinsicNotAnExternalCall;
begin
  var O: string:= Cli(FDb, ['report', '--format', 'json']);
  Assert.IsTrue(O.Contains('"external_calls": 0'), O);
end;

procedure TDLV220extrnreadReadersTest.HsLibraryRoutineCounts;
begin
  var O: string:= Cli(FCtlDb, ['report', '--format', 'json']);
  Assert.IsTrue(O.Contains('"external_calls": 1'), O);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220extrnreadReadersTest);

end.
