unit DLT.T2c3.StripDb;

/// <summary>`convert-apply` StripDB value cast (1.27.0 C15): `#link TableName <- TableName : StripDB`
/// removes a trailing `.db` from the linked string value in the .dfm and in `.pas` literal
/// assignments; every other value and every non-literal site is left alone (a check item).</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_strip_db.ps1 (34 checks -> 34 tests, same
/// fixtures, same assertions; fixtures areas\t2c3\fixtures\strip_db). C1 compiles the converted
/// project with dcc64 through TT4eDcc and passes with a note when RAD Studio is absent. Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_strip_db.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3StripDbTest = class
  strict private
    FWork: string;
    FCastlib: string;
    FShipped: string;
    FMain: string;
    FCtl: string;
    FEdge: string;
    FR: TCARuns;
    FDfm: string;
    FPas: string;
    FHashSame: Boolean;
    FCompileOk: Boolean;
    FCompileLog: string;
    FCtlDfm: string;
    FCtlPas: string;
    FEaCode: Integer;
    FEaOut: string;
    FEDfm: string;
    FEPas: string;
    FBaPas: string;
    FBbPas: string;
    FDfmHashEqual: Boolean;
    procedure Fixture(const pDir, pLink, pExtraLine: string);
    class function Cv(const pDir: string; const pExtra: array of string; const pCastlib: string): TArray<string>;
    class function HashPair(const pDir: string): string;
    class function CastAccepts(const pText, pName: string): TArray<string>;
    function DryText: string;
  public
    /// <summary>Builds the fixtures and runs every scenario once, in the runner's order.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>S0: the shipped castlib declares cast StripDB with value strip-db.</summary>
    [Test] procedure S0_ShippedCastlibDeclaresStripDb;
    /// <summary>S0b: StripDB accepts TFileName (string alias).</summary>
    [Test] procedure S0b_AcceptsTFileName;
    /// <summary>S0b control: StripDB still accepts string.</summary>
    [Test] procedure S0b_ControlAcceptsString;
    /// <summary>S0b control: StripDB does not accept TStrings.</summary>
    [Test] procedure S0b_ControlRejectsTStrings;
    /// <summary>S0b control: the parser finds a different cast (non-vacuous).</summary>
    [Test] procedure S0b_ControlParserFindsOtherCast;
    /// <summary>V: the dry run converts all six instances.</summary>
    [Test] procedure V_SixInstancesConverted;
    /// <summary>D1: .dfm t1 MET1.db -> MET1, one item with old_value/value/path/line.</summary>
    [Test] procedure D1_DfmT1Stripped;
    /// <summary>D2: .dfm t2 mixed case X.DB -> X.</summary>
    [Test] procedure D2_DfmT2MixedCase;
    /// <summary>D3: exactly two .dfm items.</summary>
    [Test] procedure D3_DfmExactlyTwoItems;
    /// <summary>P1: .pas rewrites on lines 27, 31, 32 only; quote escaping kept.</summary>
    [Test] procedure P1_PasLiteralsRewritten;
    /// <summary>P2: concatenation (28) and read (29) are warnings naming their line.</summary>
    [Test] procedure P2_NonLiteralAndReadAreChecks;
    /// <summary>P3: a literal without .db (line 30): no edit, no item.</summary>
    [Test] procedure P3_NoDbLiteralNoItem;
    /// <summary>R1: the class-cast refusal does not fire for a value cast.</summary>
    [Test] procedure R1_NoCastNotApplied;
    /// <summary>U1: pas_uses of TableName are all mapped.</summary>
    [Test] procedure U1_PasUsesMapped;
    /// <summary>T1: the text run prints a per-unit value cast count.</summary>
    [Test] procedure T1_TextValueCastCount;
    /// <summary>A1: --apply exit 0; .dfm t1 = MET1, t2 = X, t3..t6 untouched.</summary>
    [Test] procedure A1_ApplyDfmBytes;
    /// <summary>A2: .pas literals rewritten, the rest untouched.</summary>
    [Test] procedure A2_ApplyPasBytes;
    /// <summary>I1: a second --apply changes no byte.</summary>
    [Test] procedure I1_SecondApplyIdempotent;
    /// <summary>C1: the converted unit compiles with dcc64.</summary>
    [Test] procedure C1_ConvertedCompiles;
    /// <summary>PC: positive control without : StripDB keeps MET1.db / X.DB.</summary>
    [Test] procedure PC_PositiveControlKeepsDb;
    /// <summary>L1: a castlib with an unknown value keyword fails with exit 6.</summary>
    [Test] procedure L1_UnknownValueKeywordExit6;
    /// <summary>E0: the edge fixture converts all nine instances.</summary>
    [Test] procedure E0_EdgeConvertsNine;
    /// <summary>E1: a continuation hidden behind a comment line (28) is a check.</summary>
    [Test] procedure E1_HiddenContinuationIsCheck;
    /// <summary>E2: a literal followed by a #nn char code (31) is a check.</summary>
    [Test] procedure E2_CharCodeIsCheck;
    /// <summary>E3: a two-line assignment (32) is a check.</summary>
    [Test] procedure E3_TwoLineIsCheck;
    /// <summary>E4: comment / TAB before := and literal + comment + ; are rewritten (34,35,36,38).</summary>
    [Test] procedure E4_CommentAndTabRewritten;
    /// <summary>E5: a statement ended by else (40) is a check.</summary>
    [Test] procedure E5_ElseEndedIsCheck;
    /// <summary>E6: a with site (37) is exactly one value-cast-check, no edit.</summary>
    [Test] procedure E6_WithSiteOneCheck;
    /// <summary>E7: the .pas checks are exactly lines 28, 31, 32, 37, 40.</summary>
    [Test] procedure E7_PasChecksExactLines;
    /// <summary>E8: .dfm multi-line and char-code values are checks; e3..e9 applied.</summary>
    [Test] procedure E8_DfmChecksAndApplied;
    /// <summary>E9: --apply keeps every checked site byte for byte.</summary>
    [Test] procedure E9_ApplyKeepsCheckedSites;
    /// <summary>B0: the extra line is an UNMAPPED pas_uses row (t6.OldOnly, line 33).</summary>
    [Test] procedure B0_ExtraLineUnmappedPasUses;
    /// <summary>B1: identical .dfm and .pas bytes with and without the pas_uses row.</summary>
    [Test] procedure B1_PasUsesRowChangesNoEdit;
    /// <summary>K: info --json capabilities.value_cast_strip_db is true.</summary>
    [Test] procedure K_CapabilityFlag;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.WorkDir;

const
  NO_DCC = 'RAD Studio (dcc64) not available on this machine';

function Items(pJ: TJSONValue; const pKind, pExt: string): TArray<TJSONValue>;
begin
  Result:= nil;
  var A: TJSONValue:= TCA.Node(pJ, 'items');
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if SameText(TCA.Str(E, 'kind'), pKind) and ((pExt = '') or EndsText(pExt, TCA.Str(E, 'file'))) then
        Result:= Result + [E];
end;

function LineOf(pItem: TJSONValue): Integer;
begin
  Result:= StrToIntDef(TCA.Str(pItem, 'line'), -1);
end;

function LineSet(const pItems: TArray<TJSONValue>): string;
begin
  var L: TArray<Integer>:= nil;
  for var E: TJSONValue in pItems do
    L:= L + [LineOf(E)];
  TArray.Sort<Integer>(L);
  Result:= '';
  for var N: Integer in L do
    Result:= Result + IfThen(Result = '', '', ',') + N.ToString;
end;

function OnLine(const pItems: TArray<TJSONValue>; pLine: Integer): Integer;
begin
  Result:= 0;
  for var E: TJSONValue in pItems do
    if LineOf(E) = pLine then
      Inc(Result);
end;

function OnInstance(const pItems: TArray<TJSONValue>; const pInst: string): Integer;
begin
  Result:= 0;
  for var E: TJSONValue in pItems do
    if SameText(TCA.Str(E, 'instance'), pInst) then
      Inc(Result);
end;

function Show(const pItems: TArray<TJSONValue>): string;
begin
  Result:= '';
  for var E: TJSONValue in pItems do
    Result:= Result + E.ToString + #10;
end;

function Norm(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, #10);
end;

procedure TDLT2c3StripDbTest.Fixture(const pDir, pLink, pExtraLine: string);
const
  OBJ: array[0..5] of string = ('t1', 't2', 't3', 't4', 't5', 't6');
  VAL: array[0..5] of string = ('''MET1.db''', '''X.DB''', '''A.dbf''', '''A.db.bak''', '''MET1''', '''''');
begin
  TDirectory.CreateDirectory(pDir);
  TCA.Put(pDir, 'strip_db', ['LibTbl.pas']);
  var Sform: string:= TCA.Fixture('strip_db', 'SForm.pas');
  if pExtraLine <> '' then
    Sform:= Sform.Replace('  if S = '''' then Exit;', pExtraLine + #10 + '  if S = '''' then Exit;');
  TCA.Write(TPath.Combine(pDir, 'SForm.pas'), Sform);
  var D: string:= 'object SForm: TSForm'#10;
  for var I: Integer:= 0 to 5 do  // dl:ok magic-literal@c816 -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
    D:= D + '  object ' + OBJ[I] + ': TOldTable'#10'    TableName = ' + VAL[I] + #10'  end'#10;
  TCA.Write(TPath.Combine(pDir, 'SForm.dfm'), D + 'end'#10);
  TCA.Write(TPath.Combine(pDir, 'P.dpr'), 'program P;'#10#10'uses'#10'  LibTbl, SForm;'#10#10'begin'#10'end.'#10);
  TCA.Write(TPath.Combine(pDir, 's.rules'), '#convert TOldTable -> TNewTable'#10 + pLink + #10);
  TCA.Run(['index', '--project', TPath.Combine(pDir, 'P.dpr'), '--db', TPath.Combine(pDir, 'fx.sqlite')], FWork);
end;

class function TDLT2c3StripDbTest.Cv(const pDir: string; const pExtra: array of string; const pCastlib: string): TArray<string>;
begin
  Result:= ['convert-apply', '--unit', TPath.Combine(pDir, 'SForm.pas'), '--rules', TPath.Combine(pDir, 's.rules'),
    '--db', TPath.Combine(pDir, 'fx.sqlite'), '--castlib', pCastlib];
  for var E: string in pExtra do
    Result:= Result + [E];
end;

class function TDLT2c3StripDbTest.HashPair(const pDir: string): string;
begin
  Result:= TCA.Hash(TPath.Combine(pDir, 'SForm.pas')) + TCA.Hash(TPath.Combine(pDir, 'SForm.dfm'));
end;

class function TDLT2c3StripDbTest.CastAccepts(const pText, pName: string): TArray<string>;
begin
  Result:= nil;
  var M: TMatch:= TRegEx.Match(pText, '(?ms)^cast ' + pName + '\s*\r?\n(.*?)^end');
  if not M.Success then
    Exit;
  var A: TMatch:= TRegEx.Match(M.Groups[1].Value, '(?m)^\s*accepts\s+(.+?)\s*\r?$');
  if not A.Success then
    Exit;
  Result:= TRegEx.Split(A.Groups[1].Value, '\s*,\s*');
end;

function TDLT2c3StripDbTest.DryText: string;
begin
  Result:= Norm(FR.Out('main.text'));
end;

procedure TDLT2c3StripDbTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-stripdb');
  FR:= TCARuns.Create;
  FCastlib:= TDLPaths.Repo('docs\examples\convrules\casts.castlib');
  FShipped:= TFile.ReadAllText(FCastlib);
  FMain:= TPath.Combine(FWork, 'main');
  Fixture(FMain, '#link TableName <- TableName : StripDB', '');
  FCtl:= TPath.Combine(FWork, 'ctl');
  Fixture(FCtl, '#link TableName <- TableName', '');
  // dry run, text run, --apply
  FR.Run('main.dry', Cv(FMain, ['--format', 'json'], FCastlib), FWork);
  FR.Run('main.text', Cv(FMain, [], FCastlib), FWork);
  FR.Run('main.apply', Cv(FMain, ['--apply', '--no-backup', '--no-reindex'], FCastlib), FWork);
  FDfm:= TCA.Text(TPath.Combine(FMain, 'SForm.dfm'));
  FPas:= TCA.Text(TPath.Combine(FMain, 'SForm.pas'));
  // idempotence
  TCA.Run(['index', '--project', TPath.Combine(FMain, 'P.dpr'), '--db', TPath.Combine(FMain, 'fx.sqlite')], FWork);
  var H1: string:= HashPair(FMain);
  FR.Run('main.apply2', Cv(FMain, ['--apply', '--no-backup', '--no-reindex'], FCastlib), FWork);
  FHashSame:= H1 = HashPair(FMain);
  // compile
  FCompileOk:= False;
  if TT4eDcc.Available then
  begin
    FCompileLog:= TT4eDcc.Dcc64(FMain, 'P.dpr', '-NSSystem').Both;
    FCompileOk:= TCA.Rx(FCompileLog, 'BUILD_EXITCODE=0') and not TCA.Rx(FCompileLog, '(?m)\bError\b');
  end;
  // positive control
  FR.Run('ctl.apply', Cv(FCtl, ['--apply', '--no-backup', '--no-reindex'], FCastlib), FWork);
  FCtlDfm:= TCA.Text(TPath.Combine(FCtl, 'SForm.dfm'));
  FCtlPas:= TCA.Text(TPath.Combine(FCtl, 'SForm.pas'));
  // unknown value keyword
  var Bad: string:= TPath.Combine(FWork, 'bad.castlib');
  TCA.Write(Bad, 'cast StripZip'#10'  value strip-zip'#10'end'#10);
  FR.Run('bad', Cv(FCtl, ['--format', 'json'], Bad), FWork);
  // edge fixture
  FEdge:= TPath.Combine(FWork, 'edge');
  TDirectory.CreateDirectory(FEdge);
  TCA.Put(FEdge, 'strip_db', ['LibTbl.pas']);
  TCA.Write(TPath.Combine(FEdge, 'EForm.pas'), TCA.Fixture('strip_db', 'EForm.pas').Replace('<TAB>', #9));
  var Ed: string:= 'object EForm: TEForm'#10'  object e1: TOldTable'#10'    TableName = ''A'' +'#10'      ''B.db'''#10'  end'#10 +
    '  object e2: TOldTable'#10'    TableName = ''X.db''#0'#10'  end'#10;
  for var N: Integer:= 3 to 9 do  // dl:ok magic-literal@231f -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
    Ed:= Ed + '  object e' + N.ToString + ': TOldTable'#10'    TableName = ''Q' + N.ToString + '.db'''#10'  end'#10;
  TCA.Write(TPath.Combine(FEdge, 'EForm.dfm'), Ed + 'end'#10);
  TCA.Write(TPath.Combine(FEdge, 'P.dpr'), 'program P;'#10#10'uses'#10'  LibTbl, EForm;'#10#10'begin'#10'end.'#10);
  TCA.Write(TPath.Combine(FEdge, 's.rules'), '#convert TOldTable -> TNewTable'#10'#link TableName <- TableName : StripDB'#10);
  TCA.Run(['index', '--project', TPath.Combine(FEdge, 'P.dpr'), '--db', TPath.Combine(FEdge, 'fx.sqlite')], FWork);
  var EdgeArgs: TArray<string>:= ['convert-apply', '--unit', TPath.Combine(FEdge, 'EForm.pas'), '--rules', TPath.Combine(FEdge, 's.rules'),
    '--db', TPath.Combine(FEdge, 'fx.sqlite'), '--castlib', FCastlib];
  FR.Run('edge.json', EdgeArgs + ['--format', 'json'], FWork);
  var Ea: TDLRunResult:= TCA.Run(EdgeArgs + ['--apply', '--no-backup', '--no-reindex'], FWork);
  FEaCode:= Ea.ExitCode;
  FEaOut:= Ea.Both;
  FEDfm:= TCA.Text(TPath.Combine(FEdge, 'EForm.dfm'));
  FEPas:= TCA.Text(TPath.Combine(FEdge, 'EForm.pas'));
  // pas_uses rows never change an edit
  var Ba: string:= TPath.Combine(FWork, 'ba');
  Fixture(Ba, '#link TableName <- TableName : StripDB', '');
  var Bb: string:= TPath.Combine(FWork, 'bb');
  Fixture(Bb, '#link TableName <- TableName : StripDB', '  t6.OldOnly;');
  FR.Run('bb.json', Cv(Bb, ['--format', 'json'], FCastlib), FWork);
  FR.Run('ba.apply', Cv(Ba, ['--apply', '--no-backup', '--no-reindex'], FCastlib), FWork);
  FR.Run('bb.apply', Cv(Bb, ['--apply', '--no-backup', '--no-reindex'], FCastlib), FWork);
  FBaPas:= TCA.Text(TPath.Combine(Ba, 'SForm.pas'));
  FBbPas:= TCA.Text(TPath.Combine(Bb, 'SForm.pas')).Replace('  t6.OldOnly;'#13#10, '');
  FDfmHashEqual:= TCA.Hash(TPath.Combine(Ba, 'SForm.dfm')) = TCA.Hash(TPath.Combine(Bb, 'SForm.dfm'));
  FR.Run('info', ['info', '--json'], FWork);
end;

procedure TDLT2c3StripDbTest.TearDownFixture;
begin
  FR.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3StripDbTest.S0_ShippedCastlibDeclaresStripDb;
begin
  Assert.IsTrue(TCA.Rx(FShipped, '(?ms)^cast StripDB\s*\r?\n.*?^\s*value\s+strip-db\s*\r?\n.*?^end'), 'casts.castlib');
end;

procedure TDLT2c3StripDbTest.S0b_AcceptsTFileName;
begin
  var Acc: string:= TCA.Join(CastAccepts(FShipped, 'StripDB'), ',');
  Assert.IsTrue(TCA.Rx(',' + Acc + ',', ',TFileName,'), 'accepts: ' + Acc);
end;

procedure TDLT2c3StripDbTest.S0b_ControlAcceptsString;
begin
  var Acc: string:= TCA.Join(CastAccepts(FShipped, 'StripDB'), ',');
  Assert.IsTrue(TCA.Rx(',' + Acc + ',', ',string,'), 'accepts: ' + Acc);
end;

procedure TDLT2c3StripDbTest.S0b_ControlRejectsTStrings;
begin
  var Acc: string:= TCA.Join(CastAccepts(FShipped, 'StripDB'), ',');
  Assert.IsFalse(TCA.Rx(',' + Acc + ',', ',TStrings,'), 'accepts: ' + Acc);
end;

procedure TDLT2c3StripDbTest.S0b_ControlParserFindsOtherCast;
begin
  Assert.IsTrue((Length(CastAccepts(FShipped, 'StripDB')) > 0) and TCA.Rx(FShipped, '(?m)^cast (?!StripDB)\w+'), 'parser non-vacuous');
end;

procedure TDLT2c3StripDbTest.V_SixInstancesConverted;
begin
  Assert.IsTrue((FR.Code('main.dry') = 0) and (TCA.Count(FR.J('main.dry'), 'converted') = 6), FR.Out('main.dry'));  // dl:ok magic-literal@5f8a -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
end;

procedure TDLT2c3StripDbTest.D1_DfmT1Stripped;
begin
  var Dfm: TArray<TJSONValue>:= Items(FR.J('main.dry'), 'value-cast-applied', '.dfm');
  Assert.AreEqual(1, OnInstance(Dfm, 't1'), Show(Dfm));
  var T: TJSONValue:= nil;
  for var E: TJSONValue in Dfm do
    if SameText(TCA.Str(E, 'instance'), 't1') then
      T:= E;
  Assert.AreEqual('''MET1.db''', TCA.Str(T, 'old_value'), Show(Dfm));
  Assert.AreEqual('''MET1''', TCA.Str(T, 'value'), Show(Dfm));
  Assert.AreEqual('TableName', TCA.Str(T, 'path'), Show(Dfm));
  Assert.AreEqual(3, LineOf(T), Show(Dfm));  // dl:ok magic-literal@4244 -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
end;

procedure TDLT2c3StripDbTest.D2_DfmT2MixedCase;
begin
  var Dfm: TArray<TJSONValue>:= Items(FR.J('main.dry'), 'value-cast-applied', '.dfm');
  Assert.AreEqual(1, OnInstance(Dfm, 't2'), Show(Dfm));
  for var E: TJSONValue in Dfm do
    if SameText(TCA.Str(E, 'instance'), 't2') then
      Assert.AreEqual('''X''', TCA.Str(E, 'value'), Show(Dfm));
end;

procedure TDLT2c3StripDbTest.D3_DfmExactlyTwoItems;
begin
  var Dfm: TArray<TJSONValue>:= Items(FR.J('main.dry'), 'value-cast-applied', '.dfm');
  Assert.AreEqual(2, Integer(Length(Dfm)), Show(Dfm));
end;

procedure TDLT2c3StripDbTest.P1_PasLiteralsRewritten;
begin
  var Pas: TArray<TJSONValue>:= Items(FR.J('main.dry'), 'value-cast-applied', '.pas');
  Assert.AreEqual('27,31,32', LineSet(Pas), Show(Pas));
  var N: Integer:= 0;
  for var E: TJSONValue in Pas do
    if (LineOf(E) = 32) and (TCA.Str(E, 'value') = '''O''''Neil''') and (TCA.Str(E, 'old_value') = '''O''''Neil.db''') then  // dl:ok magic-literal@3335 -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
      Inc(N);
  Assert.AreEqual(1, N, Show(Pas));
end;

procedure TDLT2c3StripDbTest.P2_NonLiteralAndReadAreChecks;
begin
  var Chk: TArray<TJSONValue>:= Items(FR.J('main.dry'), 'value-cast-check', '');
  Assert.AreEqual(2, Integer(Length(Chk)), Show(Chk));
  var N28, N29, NotWarn: Integer;
  N28:= 0;
  N29:= 0;
  NotWarn:= 0;
  for var E: TJSONValue in Chk do
  begin
    if (LineOf(E) = 28) and TCA.Rx(TCA.Str(E, 'text'), 'value cast StripDB: non-literal assignment, check by hand') then  // dl:ok large-magic-number@9927, magic-literal@9927 -- REVIEWED 2026-12-18 TESTCONVAD: fixture line number in the converted DFM; asserted in place; REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
      Inc(N28);
    if (LineOf(E) = 29) and TCA.Rx(TCA.Str(E, 'text'), 'value cast StripDB: read of TableName, check by hand') then  // dl:ok large-magic-number@99e2, magic-literal@99e2 -- REVIEWED 2026-12-18 TESTCONVAD: fixture line number in the converted DFM; asserted in place; REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
      Inc(N29);
    if TCA.Str(E, 'field') <> 'warnings' then
      Inc(NotWarn);
  end;
  Assert.AreEqual(1, N28, Show(Chk));
  Assert.AreEqual(1, N29, Show(Chk));
  Assert.AreEqual(0, NotWarn, Show(Chk));
end;

procedure TDLT2c3StripDbTest.P3_NoDbLiteralNoItem;
begin
  var N: Integer:= 0;
  var A: TJSONValue:= TCA.Node(FR.J('main.dry'), 'items');
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if (LineOf(E) = 30) and EndsText('.pas', TCA.Str(E, 'file')) then  // dl:ok magic-literal@a87f -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
        Inc(N);
  Assert.AreEqual(0, N, 'items on line 30 of the .pas');
end;

procedure TDLT2c3StripDbTest.R1_NoCastNotApplied;
begin
  var C: TArray<TJSONValue>:= Items(FR.J('main.dry'), 'cast-not-applied', '');
  Assert.AreEqual(0, Integer(Length(C)), Show(C));
end;

procedure TDLT2c3StripDbTest.U1_PasUsesMapped;
begin
  var Total, Unmapped: Integer;
  Total:= 0;
  Unmapped:= 0;
  var A: TJSONValue:= TCA.Node(FR.J('main.dry'), 'pas_uses');
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if SameText(TCA.Str(E, 'member'), 'TableName') then
      begin
        Inc(Total);
        if TCA.Str(E, 'status') <> 'mapped' then
          Inc(Unmapped);
      end;
  Assert.IsTrue(Total >= 1, 'pas_uses rows for TableName: ' + Total.ToString);
  Assert.AreEqual(0, Unmapped, 'unmapped TableName rows');
end;

procedure TDLT2c3StripDbTest.T1_TextValueCastCount;
begin
  Assert.IsTrue(TCA.Rx(DryText, '(?m)^value casts: 5 value\(s\) changed \(\.dfm 2, \.pas 3\), 2 site\(s\) to check by hand\s*$'), DryText);
end;

procedure TDLT2c3StripDbTest.A1_ApplyDfmBytes;
begin
  Assert.AreEqual(0, FR.Code('main.apply'), FR.Out('main.apply'));
  Assert.IsTrue(TCA.Rx(FDfm, 'object t1: TNewTable\r\n    TableName = ''MET1''\r\n'), FDfm);
  Assert.IsTrue(TCA.Rx(FDfm, 'object t2: TNewTable\r\n    TableName = ''X''\r\n'), FDfm);
  Assert.IsTrue(TCA.Rx(FDfm, 'TableName = ''A\.dbf'''), FDfm);
  Assert.IsTrue(TCA.Rx(FDfm, 'TableName = ''A\.db\.bak'''), FDfm);
  Assert.IsTrue(TCA.Rx(FDfm, 'object t5: TNewTable\r\n    TableName = ''MET1''\r\n'), FDfm);
  Assert.IsTrue(TCA.Rx(FDfm, 'object t6: TNewTable\r\n    TableName = ''''\r\n'), FDfm);
end;

procedure TDLT2c3StripDbTest.A2_ApplyPasBytes;
begin
  Assert.IsTrue(FPas.Contains('  t1.TableName := ''MET1'';'), FPas);
  Assert.IsTrue(FPas.Contains('  t5.TableName := ''Q'';'), FPas);
  Assert.IsTrue(FPas.Contains('  t4.TableName := ''O''''Neil'';'), FPas);
  Assert.IsTrue(FPas.Contains('  t2.TableName := ''Pre'' + ''X.db'';'), FPas);
  Assert.IsTrue(FPas.Contains('  S := t1.TableName;'), FPas);
  Assert.IsTrue(FPas.Contains('  t3.TableName := ''A.dbf'';'), FPas);
end;

procedure TDLT2c3StripDbTest.I1_SecondApplyIdempotent;
begin
  Assert.IsTrue(FHashSame, FR.Out('main.apply2'));
end;

procedure TDLT2c3StripDbTest.C1_ConvertedCompiles;
begin
  if not TT4eDcc.Available then
    Assert.Pass(NO_DCC);
  Assert.IsTrue(FCompileOk, FCompileLog);
end;

procedure TDLT2c3StripDbTest.PC_PositiveControlKeepsDb;
begin
  Assert.AreEqual(0, FR.Code('ctl.apply'), FR.Out('ctl.apply'));
  Assert.IsTrue(TCA.Rx(FCtlDfm, 'object t1: TNewTable\r\n    TableName = ''MET1\.db'''), FCtlDfm);
  Assert.IsTrue(TCA.Rx(FCtlDfm, 'TableName = ''X\.DB'''), FCtlDfm);
  Assert.IsTrue(FCtlPas.Contains('  t1.TableName := ''MET1.db'';'), FCtlPas);
end;

procedure TDLT2c3StripDbTest.L1_UnknownValueKeywordExit6;
begin
  var O: string:= Norm(FR.Out('bad'));
  Assert.AreEqual(6, FR.Code('bad'), O);  // dl:ok magic-literal@b95e -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
  Assert.IsTrue(TCA.Rx(O, 'bad\.castlib'), O);
  Assert.IsTrue(TCA.Rx(O, 'line 2'), O);
  Assert.IsTrue(TCA.Rx(O, 'strip-zip'), O);
end;

procedure TDLT2c3StripDbTest.E0_EdgeConvertsNine;
begin
  Assert.AreEqual(0, FR.Code('edge.json'), FR.Out('edge.json'));
  Assert.AreEqual(9, TCA.Count(FR.J('edge.json'), 'converted'), FR.Out('edge.json'));  // dl:ok magic-literal@4b0e -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
end;

procedure TDLT2c3StripDbTest.E1_HiddenContinuationIsCheck;
begin
  var Chk: TArray<TJSONValue>:= Items(FR.J('edge.json'), 'value-cast-check', '.pas');
  var App: TArray<TJSONValue>:= Items(FR.J('edge.json'), 'value-cast-applied', '.pas');
  Assert.AreEqual(1, OnLine(Chk, 28), Show(Chk));  // dl:ok large-magic-number@a7f9, magic-literal@a7f9 -- REVIEWED 2026-12-18 TESTCONVAD: fixture line number in the converted DFM; asserted in place; REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
  Assert.AreEqual(0, OnLine(App, 28), Show(App));  // dl:ok large-magic-number@c64c, magic-literal@c64c -- REVIEWED 2026-12-18 TESTCONVAD: fixture line number in the converted DFM; asserted in place; REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
end;

procedure TDLT2c3StripDbTest.E2_CharCodeIsCheck;
begin
  var Chk: TArray<TJSONValue>:= Items(FR.J('edge.json'), 'value-cast-check', '.pas');
  Assert.AreEqual(1, OnLine(Chk, 31), Show(Chk));  // dl:ok large-magic-number@c099, magic-literal@c099 -- REVIEWED 2026-12-18 TESTCONVAD: fixture line number in the converted DFM; asserted in place; REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
end;

procedure TDLT2c3StripDbTest.E3_TwoLineIsCheck;
begin
  var Chk: TArray<TJSONValue>:= Items(FR.J('edge.json'), 'value-cast-check', '.pas');
  Assert.AreEqual(1, OnLine(Chk, 32), Show(Chk));  // dl:ok magic-literal@f456 -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
end;

procedure TDLT2c3StripDbTest.E4_CommentAndTabRewritten;
begin
  var App: TArray<TJSONValue>:= Items(FR.J('edge.json'), 'value-cast-applied', '.pas');
  Assert.AreEqual('34,35,36,38', LineSet(App), Show(App));
end;

procedure TDLT2c3StripDbTest.E5_ElseEndedIsCheck;
begin
  var Chk: TArray<TJSONValue>:= Items(FR.J('edge.json'), 'value-cast-check', '.pas');
  Assert.AreEqual(1, OnLine(Chk, 40), Show(Chk));  // dl:ok large-magic-number@ca02, magic-literal@ca02 -- REVIEWED 2026-12-18 TESTCONVAD: fixture line number in the converted DFM; asserted in place; REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
end;

procedure TDLT2c3StripDbTest.E6_WithSiteOneCheck;
begin
  var Chk: TArray<TJSONValue>:= Items(FR.J('edge.json'), 'value-cast-check', '.pas');
  var App: TArray<TJSONValue>:= Items(FR.J('edge.json'), 'value-cast-applied', '.pas');
  Assert.AreEqual(1, OnLine(Chk, 37), Show(Chk));  // dl:ok large-magic-number@ce63, magic-literal@ce63 -- REVIEWED 2026-12-18 TESTCONVAD: fixture line number in the converted DFM; asserted in place; REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
  for var E: TJSONValue in Chk do
    if LineOf(E) = 37 then  // dl:ok large-magic-number@e268, magic-literal@e268 -- REVIEWED 2026-12-18 TESTCONVAD: fixture line number in the converted DFM; asserted in place; REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
    begin
      Assert.IsTrue(TCA.Rx(TCA.Str(E, 'text'), 'EForm\.pas:37'), Show(Chk));
      Assert.AreEqual('warnings', TCA.Str(E, 'field'), Show(Chk));
    end;
  Assert.AreEqual(0, OnLine(App, 37), Show(App));  // dl:ok large-magic-number@665d, magic-literal@665d -- REVIEWED 2026-12-18 TESTCONVAD: fixture line number in the converted DFM; asserted in place; REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
end;

procedure TDLT2c3StripDbTest.E7_PasChecksExactLines;
begin
  var Chk: TArray<TJSONValue>:= Items(FR.J('edge.json'), 'value-cast-check', '.pas');
  Assert.AreEqual('28,31,32,37,40', LineSet(Chk), Show(Chk));
end;

procedure TDLT2c3StripDbTest.E8_DfmChecksAndApplied;
begin
  var Chk: TArray<TJSONValue>:= Items(FR.J('edge.json'), 'value-cast-check', '.dfm');
  var App: TArray<TJSONValue>:= Items(FR.J('edge.json'), 'value-cast-applied', '.dfm');
  Assert.AreEqual(1, OnInstance(Chk, 'e1'), Show(Chk));
  Assert.AreEqual(1, OnInstance(Chk, 'e2'), Show(Chk));
  Assert.AreEqual(2, Integer(Length(Chk)), Show(Chk));
  Assert.AreEqual(7, Integer(Length(App)), Show(App));  // dl:ok magic-literal@da7f -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
  Assert.AreEqual(0, OnInstance(App, 'e1') + OnInstance(App, 'e2'), Show(App));
end;

procedure TDLT2c3StripDbTest.E9_ApplyKeepsCheckedSites;
begin
  Assert.AreEqual(0, FEaCode, FEaOut);
  Assert.IsTrue(TCA.Rx(FEDfm, '    TableName = ''A'' \+\r\n +''B\.db''\r\n'), FEDfm);
  Assert.IsTrue(FEDfm.Contains('    TableName = ''X.db''#0'#13#10), FEDfm);
  Assert.IsTrue(FEPas.Contains('  e1.TableName := ''A.db'''#13#10'    // note'#13#10'    + ''x'';'), FEPas);
  Assert.IsTrue(FEPas.Contains('  e2.TableName := ''B.db''#0;'), FEPas);
  Assert.IsTrue(FEPas.Contains('  e3.TableName :='#13#10'    ''C.db'';'), FEPas);
  Assert.IsTrue(FEPas.Contains('  with e7 do TableName := ''W.db'';'), FEPas);
  Assert.IsTrue(FEPas.Contains('    e9.TableName := ''H.db'''#13#10), FEPas);
  Assert.IsTrue(FEPas.Contains('  e4.TableName {c} := ''D'';'), FEPas);
  Assert.IsTrue(FEPas.Contains('  e5.TableName'#9':= ''E'';'), FEPas);
  Assert.IsTrue(FEPas.Contains('  e6.TableName := ''F'' { c } ; // tail'), FEPas);
end;

procedure TDLT2c3StripDbTest.B0_ExtraLineUnmappedPasUses;
begin
  var N: Integer:= 0;
  var A: TJSONValue:= TCA.Node(FR.J('bb.json'), 'pas_uses');
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if SameText(TCA.Str(E, 'instance'), 't6') and SameText(TCA.Str(E, 'member'), 'OldOnly') and
        (TCA.Str(E, 'status') = 'unmapped') then
      begin
        var Lines: string:= '';
        var L: TJSONValue:= TCA.Node(E, 'lines');
        if L is TJSONArray then
          for var X: TJSONValue in TJSONArray(L) do
            Lines:= Lines + IfThen(Lines = '', '', ',') + X.Value;
        if Lines = '33' then
          Inc(N);
      end;
  Assert.AreEqual(1, N, FR.Out('bb.json'));
end;

procedure TDLT2c3StripDbTest.B1_PasUsesRowChangesNoEdit;
begin
  Assert.AreEqual(0, FR.Code('ba.apply'), FR.Out('ba.apply'));
  Assert.AreEqual(0, FR.Code('bb.apply'), FR.Out('bb.apply'));
  Assert.IsTrue(FBaPas = FBbPas, '.pas bytes differ beyond the extra line');
  Assert.IsTrue(FDfmHashEqual, '.dfm bytes differ');
end;

procedure TDLT2c3StripDbTest.K_CapabilityFlag;
begin
  Assert.IsNotNull(FR.J('info'), FR.Out('info'));
  Assert.IsTrue(SameText(TCA.Str(FR.J('info'), 'capabilities.value_cast_strip_db'), 'true'), 'capabilities.value_cast_strip_db');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3StripDbTest);

end.
