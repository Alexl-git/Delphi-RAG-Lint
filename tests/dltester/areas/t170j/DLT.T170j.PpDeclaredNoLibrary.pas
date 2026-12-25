unit DLT.T170j.PpDeclaredNoLibrary;

/// <summary>Twin of run_pp_declared_no_library.ps1 (YADF6-DECLARED-BRANCH, 1.43): {$IF DECLARED(X)} when the run has NO library to ask. With no library DB and
/// the newest target DECLARED(X) reads True (shape A takes THEN, shape B takes ELSE, shape C keeps its only branch); with a library DB that holds the used units and System, or target 12, a miss is
/// a real False; a BARE unknown name in an IF stays False; the assumption is reported by pp-unresolved-if, and only where it was made.</summary>
/// <remarks>All 21 checks of the runner, one test case each (the ids are the runner's messages). The engine copy is the hermetic one (no drag-lint.json);
/// only a scratch folder is written. Category t170j.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_pp_declared_no_library.ps1 twin.</summary>
  [TestFixture]
  [Category('t170j')]
  TDLT170jPpDeclaredNoLibraryTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1PpDeclaredCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CTimeoutMs = 600000;

type
  /// <summary>The scratch of one run: the hermetic engine, the folders and the project files.</summary>
  TPpRun = class
  strict private
    FExe: string;
    FCwd: string;
    FWork: string;
    FDpr: string;
    FPas: string;
    FRec: TS8Rec;
  public
    /// <summary>Creates the scratch folders.</summary>
    /// <param name="pWork">The scratch root.</param>
    /// <param name="pRec">The check recorder.</param>
    constructor Create(const pWork: string; pRec: TS8Rec);
    /// <summary>The engine in a neutral cwd (stdout and stderr merged as the runner's 2>&amp;1).</summary>
    /// <param name="pArgs">Engine arguments.</param>
    /// <param name="pOut">Merged output.</param>
    /// <returns>Exit code.</returns>
    function Exec(const pArgs: array of string; out pOut: string): Integer;
    /// <summary>The names of the const symbols of a DB (sql --json rows are positional).</summary>
    /// <param name="pDb">The DB.</param>
    /// <returns>The names.</returns>
    function Names(const pDb: string): TArray<string>;
    /// <summary>Indexes the project into a DB named after the tag and records the exit check.</summary>
    /// <param name="pTag">Tag of the run.</param>
    /// <param name="pExtra">Extra index arguments.</param>
    /// <returns>The DB path.</returns>
    function IndexRun(const pTag: string; const pExtra: array of string): string;
    /// <summary>Start line and message of the pp-unresolved-if findings of the unit.</summary>
    /// <param name="pDb">The DB.</param>
    /// <param name="pExtra">Extra lint arguments.</param>
    /// <returns>The findings as line / message pairs.</returns>
    function HintRows(const pDb: string; const pExtra: array of string): TArray<TPair<Integer, string>>;
    /// <summary>The scratch folder.</summary>
    property Work: string read FWork;
    /// <summary>The project file.</summary>
    property Dpr: string read FDpr;
    /// <summary>The unit file.</summary>
    property Pas: string read FPas;
    /// <summary>The library folder.</summary>
    function LibDir: string;
  end;

constructor TPpRun.Create(const pWork: string; pRec: TS8Rec);
begin
  inherited Create;
  FWork:= pWork;
  FRec:= pRec;
  FExe:= TT3.HermeticExe;
  FCwd:= TPath.Combine(pWork, 'cwd');
  TDirectory.CreateDirectory(TPath.Combine(pWork, 'app'));
  TDirectory.CreateDirectory(TPath.Combine(pWork, 'lib'));
  TDirectory.CreateDirectory(FCwd);
  FDpr:= TPath.Combine(pWork, 'app\Shapes.dpr');
  FPas:= TPath.Combine(pWork, 'app\UShapes.pas');
end;

function TPpRun.LibDir: string;
begin
  Result:= TPath.Combine(FWork, 'lib');
end;

function TPpRun.Exec(const pArgs: array of string; out pOut: string): Integer;
begin
  var R: TDLProcResult:= TDLProcess.Run(FExe, pArgs, FCwd, CTimeoutMs);
  pOut:= R.Both;
  Result:= R.ExitCode;
end;

function TPpRun.Names(const pDb: string): TArray<string>;
begin
  Result:= nil;
  var O: string;
  Exec(['sql', '--db', pDb, '--query', 'SELECT name FROM symbols WHERE kind = ''const''', '--json'], O);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(O);
  if V = nil then
    Exit;
  try
    var Rows: TJSONArray:= nil;
    if V is TJSONObject then
      Rows:= TJSONObject(V).GetValue('rows') as TJSONArray;
    if Rows <> nil then
      for var Row: TJSONValue in Rows do
        if (Row is TJSONArray) and (TJSONArray(Row).Count > 0) then
          Result:= Result + [TJSONArray(Row).Items[0].Value];
  finally
    V.Free;
  end;
end;

function TPpRun.IndexRun(const pTag: string; const pExtra: array of string): string;
begin
  Result:= TPath.Combine(FWork, pTag + '.sqlite');
  var Args: TArray<string>:= ['index', '--project', FDpr, '--db', Result];
  for var E: string in pExtra do
    Args:= Args + [E];
  var O: string;
  var Code: Integer:= Exec(Args, O);
  FRec.Add(pTag + ' index exit 0', Code = 0, 'exit=' + IntToStr(Code));
end;

function TPpRun.HintRows(const pDb: string; const pExtra: array of string): TArray<TPair<Integer, string>>;
begin
  Result:= nil;
  var Args: TArray<string>:= ['lint', FPas, '--db', pDb, '--json', '--rule', 'pp-unresolved-if'];
  for var E: string in pExtra do
    Args:= Args + [E];
  var O: string;
  Exec(Args, O);
  var B: Integer:= O.IndexOf('[');
  if B < 0 then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(O.Substring(B));
  if V = nil then
    Exit;
  try
    if V is TJSONArray then
      for var I: TJSONValue in TJSONArray(V) do
        if (I is TJSONObject) and (TJSONObject(I).GetValue<string>('rule', '') = 'pp-unresolved-if') then
          Result:= Result + [TPair<Integer, string>.Create(TJSONObject(I).GetValue<Integer>('start_line', 0), TJSONObject(I).GetValue<string>('message', ''))];
  finally
    V.Free;
  end;
end;

function Picks(const pSet, pWant, pNotWant: array of string): Boolean;
begin
  Result:= True;
  for var W: string in pWant do
    if not TArray.Contains<string>(pSet, W) then
      Exit(False);
  for var W: string in pNotWant do
    if TArray.Contains<string>(pSet, W) then
      Exit(False);
end;

function Joined(const pSet: array of string): string;
begin
  Result:= string.Join(',', pSet);
end;

function Lines(const pRows: TArray<TPair<Integer, string>>): string;
begin
  var S: TArray<string>:= nil;
  for var P: TPair<Integer, string> in pRows do
    S:= S + [IntToStr(P.Key) + ': ' + P.Value];
  Result:= string.Join(' | ', S);
end;

function CountAt(const pRows: TArray<TPair<Integer, string>>; pLine: Integer; out pMsg: string): Integer;
begin
  Result:= 0;
  pMsg:= '';
  for var P: TPair<Integer, string> in pRows do
    if P.Key = pLine then
    begin
      Inc(Result);
      pMsg:= P.Value;
    end;
end;

function LineOf(const pLines: TArray<string>; const pText: string): Integer;
begin
  Result:= TArray.IndexOf<string>(pLines, pText) + 1;
end;

procedure TDLT170jPpDeclaredNoLibraryTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1PpDeclaredCheck');
  var Work: string:= TDLWorkDir.New('ppdecl');
  try
    var Run: TPpRun:= TPpRun.Create(Work, FRec);
    try
      TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Run.LibDir, 'LibU.pas'),
        string.Join(#10, ['unit LibU;', '', 'interface', '', 'type', '  TLibThing = class', '  end;', '', 'implementation', '', 'end.']) + #10);
      { every unit uses System; a library without it could not know a name of System, so nothing would be proven absent (2.6 DECLAREDIF26) }
      TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Run.LibDir, 'System.pas'), string.Join(#10, ['unit System;', '', 'interface', '', 'implementation', '', 'end.']) + #10);
      var UnitLines: TArray<string>:= ['unit UShapes;', '', 'interface', '', 'uses', '  LibU;', '', 'const', '  LOCAL_K = 1;', '',
        '{$IF DECLARED(DragLintNoSuchName)}', 'const A_THEN = 1;', '{$ELSE}', 'const A_ELSE = 1;', '{$IFEND}', '',
        '{$IF NOT DECLARED(DragLintNoSuchName)}', 'const B_THEN = 1;', '{$ELSE}', 'const B_ELSE = 1;', '{$IFEND}', '',
        '{$IF DECLARED(DragLintNoSuchName)}', 'const C_ONLY = 1;', '{$IFEND}', '',
        '{$IF DECLARED(LOCAL_K)}', 'const D_LOCAL = 1;', '{$IFEND}', '',
        '{$IF DECLARED(TLibThing)}', 'const E_LIBTHING = 1;', '{$IFEND}', '',
        '{$IF DragLintBareUnknown}', 'const F_BARE = 1;', '{$ELSE}', 'const F_BARE_ELSE = 1;', '{$IFEND}', '', 'implementation', '', 'end.'];
      TDLWorkDir.WriteAsciiCrlf(Run.Pas, string.Join(#10, UnitLines) + #10);
      TDLWorkDir.WriteAsciiCrlf(Run.Dpr, string.Join(#10, ['program Shapes;', '', 'uses', '  UShapes in ''UShapes.pas'';', '', 'begin', 'end.']) + #10);
      var LineA: Integer:= LineOf(UnitLines, '{$IF DECLARED(DragLintNoSuchName)}');
      var LineF: Integer:= LineOf(UnitLines, '{$IF DragLintBareUnknown}');
      var LibDb: string:= TPath.Combine(Work, 'lib.sqlite');
      var O: string;
      var Code: Integer:= Run.Exec(['index', Run.LibDir, '--db', LibDb, '--library-db', 'none'], O);
      FRec.Add('library DB built', (Code = 0) and TFile.Exists(LibDb), 'exit=' + IntToStr(Code));
      // 1 no library at all
      var N: TArray<string>:= Run.Names(Run.IndexRun('nolib', []));
      FRec.Add('1 no library, shape A takes THEN', Picks(N, ['A_THEN'], ['A_ELSE']), Joined(N));
      FRec.Add('1 no library, shape B takes ELSE (consistent with A)', Picks(N, ['B_ELSE'], ['B_THEN']), Joined(N));
      FRec.Add('1 no library, shape C keeps its only branch', Picks(N, ['C_ONLY'], []), Joined(N));
      FRec.Add('1 same-file constant still answered', Picks(N, ['D_LOCAL'], []), Joined(N));
      FRec.Add('1 a BARE unknown name stays False', Picks(N, ['F_BARE_ELSE'], ['F_BARE']), Joined(N));
      // 2 an explicit --library-db none
      var N2: TArray<string>:= Run.Names(Run.IndexRun('none', ['--library-db', 'none']));
      FRec.Add('2 --library-db none: same branches as no library', Picks(N2, ['A_THEN', 'B_ELSE', 'C_ONLY'], ['A_ELSE', 'B_THEN']), Joined(N2));
      // 3 CONTROL with a library
      var DbLib: string:= Run.IndexRun('withlib', ['--library-db', LibDb]);
      var N3: TArray<string>:= Run.Names(DbLib);
      FRec.Add('3 CONTROL library: shape A takes ELSE', Picks(N3, ['A_ELSE'], ['A_THEN']), Joined(N3));
      FRec.Add('3 CONTROL library: shape B takes THEN', Picks(N3, ['B_THEN'], ['B_ELSE']), Joined(N3));
      FRec.Add('3 CONTROL library: shape C is dropped', Picks(N3, [], ['C_ONLY']), Joined(N3));
      FRec.Add('3 CONTROL library: a library symbol is declared', Picks(N3, ['E_LIBTHING'], []), Joined(N3));
      // 4 CONTROL no library, older target
      var N4: TArray<string>:= Run.Names(Run.IndexRun('old', ['--target-compiler', '12']));
      FRec.Add('4 CONTROL target 12, no library: shape A takes ELSE', Picks(N4, ['A_ELSE'], ['A_THEN']), Joined(N4));
      FRec.Add('4 CONTROL target 12, no library: shape B takes THEN', Picks(N4, ['B_THEN'], ['B_ELSE']), Joined(N4));
      // 5 the assumption is reported, and only where it was made
      var H: TArray<TPair<Integer, string>>:= Run.HintRows(TPath.Combine(Work, 'none.sqlite'), ['--library-db', 'none']);
      var Msg: string;
      var Cnt: Integer:= CountAt(H, LineA, Msg);
      FRec.Add('5 no library: pp-unresolved-if names the assumption', (Cnt = 1) and Msg.Contains('assumed') and Msg.Contains('DragLintNoSuchName'), Lines(H));
      Cnt:= CountAt(H, LineF, Msg);
      FRec.Add('5 CONTROL the bare unknown keeps its "cannot resolve" hint', (Cnt = 1) and Msg.Contains('cannot resolve'), '');
      var H2: TArray<TPair<Integer, string>>:= Run.HintRows(DbLib, ['--library-db', LibDb]);
      var Assumed2: Integer:= 0;
      for var P: TPair<Integer, string> in H2 do
        if P.Value.Contains('assumed') then
          Inc(Assumed2);
      FRec.Add('5 CONTROL library: no assumption reported', Assumed2 = 0, Lines(H2));
      FRec.Add('5 CONTROL library: the rule is on (bare hint fires)', CountAt(H2, LineF, Msg) = 1, '');
    finally
      Run.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170jPpDeclaredNoLibraryTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170jPpDeclaredNoLibraryTest.T1PpDeclaredCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PpDeclaredCheck', ['library DB built', 'nolib index exit 0', '1 no library, shape A takes THEN',
    '1 no library, shape B takes ELSE (consistent with A)', '1 no library, shape C keeps its only branch', '1 same-file constant still answered',
    '1 a BARE unknown name stays False', 'none index exit 0', '2 --library-db none: same branches as no library', 'withlib index exit 0',
    '3 CONTROL library: shape A takes ELSE', '3 CONTROL library: shape B takes THEN', '3 CONTROL library: shape C is dropped',
    '3 CONTROL library: a library symbol is declared', 'old index exit 0', '4 CONTROL target 12, no library: shape A takes ELSE',
    '4 CONTROL target 12, no library: shape B takes THEN', '5 no library: pp-unresolved-if names the assumption',
    '5 CONTROL the bare unknown keeps its "cannot resolve" hint', '5 CONTROL library: no assumption reported', '5 CONTROL library: the rule is on (bare hint fires)']);
  TDUnitX.RegisterTestFixture(TDLT170jPpDeclaredNoLibraryTest);

end.