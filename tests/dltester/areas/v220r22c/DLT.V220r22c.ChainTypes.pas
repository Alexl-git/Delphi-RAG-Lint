unit DLT.V220r22c.ChainTypes;

/// <summary>2.2 lane R22C (N34 rows X10 / X12 / X14 + the N44 inline-var row): a receiver typed through a call
/// chain. A helper method's simple-type result is the next step's receiver (`S.Trimmed.Upper.Len`), an overload
/// set whose members all return one type types the chain (`H.Mid.Step(1).Step('a').Leaf`), the intrinsics
/// `Low` / `High` (an ordinal type argument) and `Copy` (a string argument) give their argument's type, and an
/// inline `var X :=` local is typed by a function result, a unit-qualified function result, and a typecast
/// followed by a helper chain.</summary>
/// <remarks>Two fixtures. Project-only: tests\fixtures\v220r22c (project string / Integer / enum helpers),
/// directory index. Library: one fixture program written to the scratch folder, indexed with the platform
/// library (read only), for the RTL TStringHelper / TEncoding shapes the N34 count found in real code.
/// R* are RED on resolver 2.1.0; C* are positive controls (bound before and after); N* negative controls
/// (an overload set with two result types, and a member no helper declares, stay unbound). Category v220r22c.
/// </remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  /// <summary>Raised when a fixture index could not be made.</summary>
  ER22CSetup = class(Exception);

  /// <summary>Receivers typed through call chains, helper results, intrinsic results and inline locals.</summary>
  [TestFixture]
  [Category('v220r22c')]
  TDLV220r22cChainTypesTest = class
  strict private
    FWork: string;
    FDb: string;
    FLibDb: string;
    FSetupError: string;
    function Bound(const pDb, pFile: string; pLine: Integer; const pName: string; const pRcv: string = ''): string;  // dl:ok primitive-obsession@61dc -- REVIEWED 2026-12-21 LZ22-8: test helper with named string params; a record type would add nothing to a single fixture
    function Proj(pLine: Integer; const pName: string; const pRcv: string = ''): string;
    function Lib(pLine: Integer; const pName: string; const pRcv: string = ''): string;
  public
    /// <summary>Indexes the project fixture (directory) and the library fixture (with the platform library).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>R1 X10 `S.Trimmed.Upper.Len`: each helper step's string result types the next step.</summary>
    [Test] procedure R1HelperResultChain;
    /// <summary>R2 X14 `R22Text(2).Upper.Len` and `S.Part(1).Trimmed.Len`: a call result, then helper steps.</summary>
    [Test] procedure R2CallThenHelperChain;
    /// <summary>R3 N44 `var T:= R22Text(1); T.Len`: an inline local typed by a string function result.</summary>
    [Test] procedure R3InlineFunctionResult;
    /// <summary>R4 X14 `H.Mid.Step(1).Step('a').Leaf.Touch`: an overload set with one result type types the chain.</summary>
    [Test] procedure R4SameResultOverloadChain;
    /// <summary>R5 X12 `var C:= uR22CTypes.R22MakeHolder; C.Mid.Leaf.Touch`: unit-qualified function result.</summary>
    [Test] procedure R5InlineUnitQualifiedFunction;
    /// <summary>R6 X14 `Low(TR22Mode).Code` / `High(TR22Mode).Code`: the intrinsic gives the enum type.</summary>
    [Test] procedure R6LowHighEnumHelper;
    /// <summary>R7 X14 `Copy(S, 1, 2).Trimmed.Len`: Copy of a string is a string.</summary>
    [Test] procedure R7CopyResultHelper;
    /// <summary>R8 N44 `var Y:= string(pV).Trimmed; Y.Len`: a typecast then a helper chain types the local.</summary>
    [Test] procedure R8InlineCastHelperChain;
    /// <summary>R9 library `Copy(S, 1, 2).Trim` binds TStringHelper.Trim.</summary>
    [Test] procedure R9LibCopyTrim;
    /// <summary>R10 library `for var Q in TEncoding.UTF8.GetString(B).Split([',']) do Q.Trim`.</summary>
    [Test] procedure R10LibForInOverLibraryChain;
    /// <summary>R11 library `var Z:= string(V).Trim.ToUpper; Z.IsEmpty`.</summary>
    [Test] procedure R11LibInlineCastHelperChain;
    /// <summary>R12 library-fixture `L.Enter(L, 'x').P('a', 1).P('b', 'c').C`: overloads with one result type.</summary>
    [Test] procedure R12LibOverloadChain;
    /// <summary>C1 CONTROL class chains and an inline local from a helper chain bind before and after.</summary>
    [Test] procedure C1ClassChainControls;
    /// <summary>C2 CONTROL library `S.Substring(1).Trim.ToUpper` binds before and after.</summary>
    [Test] procedure C2LibHelperChainControl;
    /// <summary>N1 NEGATIVE `H.Mid.Mixed(pV).Name`: two overload results -- the chain stays untyped.</summary>
    [Test] procedure N1MixedResultOverloadStaysUnbound;
    /// <summary>N2 NEGATIVE `Low(TR22Mode).Missing`: no helper declares it -- stays unbound.</summary>
    [Test] procedure N2UndeclaredHelperMemberStaysUnbound;
  end;

implementation

uses
  System.IOUtils,
  DLT.CR,
  DLT.Json,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 v220 R22C: the platform library DB lives at this fixed machine path; read only
  MS_PER_MIN = 60000;
  STEP_TIMEOUT_MS = 5 * MS_PER_MIN;
  MSG_LEN = 900;
  USE_UNIT = 'uR22CUse.pas';
  LIB_UNIT = 'R22Cases.pas';
  { project fixture lines (tests\fixtures\v220r22c\uR22CUse.pas) }
  LN_CLASS_CHAIN = 20;
  LN_HELPER_CHAIN = 28;
  LN_CALL_HELPER = 29;
  LN_PART_HELPER = 30;
  LN_INLINE_MEMBER = 34;
  LN_INLINE_TEXT = 36;
  LN_INLINE_HELPER = 38;
  LN_STEP_CHAIN = 50;
  LN_UNIT_QUAL = 52;
  LN_LOW = 53;
  LN_HIGH = 54;
  LN_COPY = 55;
  LN_INLINE_CAST = 57;
  LN_MIXED = 58;
  LN_MISSING = 59;
  { library fixture lines (R22Cases.pas, below) }
  LL_COPY = 35;
  LL_FORIN = 37;
  LL_CAST = 39;
  LL_OVERLOAD = 40;
  LL_CONTROL = 41;
  LIB_DPR =
    'program R22Fx;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10'  R22Cases in ''R22Cases.pas'';'#10 +
    'begin'#10'end.'#10;
  LIB_CASES =
    'unit R22Cases;'#10 +                                                            {  1 }
    'interface'#10 +                                                                 {  2 }
    'uses'#10'  System.SysUtils, System.Classes;'#10 +                               {  3  4 }
    'type'#10 +                                                                      {  5 }
    '  TR22Log = class'#10'  public'#10 +                                            {  6  7 }
    '    function Enter(const A: string): TR22Log; overload;'#10 +                   {  8 }
    '    function Enter(const A: TObject; const B: string = ''''): TR22Log; overload;'#10 + {  9 }
    '    function P(const N: string; V: Integer): TR22Log; overload;'#10 +           { 10 }
    '    function P(const N: string; const V: string): TR22Log; overload;'#10 +      { 11 }
    '    procedure C;'#10'  end;'#10 +                                               { 12 13 }
    'procedure R22LibRun(L: TR22Log; const S: string; B: TBytes; V: Variant);'#10 + { 14 }
    'implementation'#10 +                                                            { 15 }
    'function TR22Log.Enter(const A: string): TR22Log;'#10'begin'#10'  Result:= Self;'#10'end;'#10 + { 16-19 }
    'function TR22Log.Enter(const A: TObject; const B: string): TR22Log;'#10'begin'#10'  Result:= Self;'#10'end;'#10 + { 20-23 }
    'function TR22Log.P(const N: string; V: Integer): TR22Log;'#10'begin'#10'  Result:= Self;'#10'end;'#10 + { 24-27 }
    'procedure TR22Log.C;'#10'begin'#10'end;'#10 +                                   { 28-30 }
    'procedure R22LibRun(L: TR22Log; const S: string; B: TBytes; V: Variant);'#10 + { 31 }
    'var'#10'  K: string;'#10'begin'#10 +                                            { 32-34 }
    '  K:= Copy(S, 1, 2).Trim;'#10 +                                                 { 35 }
    '  for var Q in TEncoding.UTF8.GetString(B).Split([''.'']) do'#10 +              { 36 }
    '    K:= Q.Trim;'#10 +                                                           { 37 }
    '  var Z:= string(V).Trim.ToUpper;'#10 +                                         { 38 }
    '  if Z.IsEmpty then Exit;'#10 +                                                 { 39 }
    '  L.Enter(L, ''x'').P(''a'', 1).P(''b'', ''c'').C;'#10 +                        { 40 }
    '  K:= S.Substring(1).Trim.ToUpper + K;'#10 +                                    { 41 }
    'end;'#10 +
    'function TR22Log.P(const N: string; const V: string): TR22Log;'#10'begin'#10'  Result:= Self;'#10'end;'#10 +
    'end.'#10;

function Engine(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, '', STEP_TIMEOUT_MS);
end;

{ the symbol (or library external target) a call / member-access ref named pName binds; a resolved ref wins when
  the name has several refs on the line; '' when none binds }
function TDLV220r22cChainTypesTest.Bound(const pDb, pFile: string; pLine: Integer; const pName: string;
  const pRcv: string): string;
begin
  var Q: string:=
    'SELECT MAX(COALESCE((SELECT qualified_name FROM symbols WHERE id=r.symbol_id), r.external_target, '''')) AS b ' +
    'FROM refs r JOIN files f ON f.id=r.file_id WHERE f.path LIKE ''%\' + pFile + ''' AND r.start_line=' +  // dl:ok sql-like-leading-wildcard@710e -- REVIEWED 2026-12-21 LZ22-8: fixture value: SQL text is the query under test against a tiny copy DB
    IntToStr(pLine) + ' AND r.name_text=''' + pName + ''' AND r.kind IN (''call'', ''member-access'')';
  if pRcv <> '' then
    Q:= Q + ' AND r.receiver_text=''' + pRcv.Replace('''', '''''') + '''';
  var R: TDLSqlResult:= TCR.Sql(pDb, FWork, Q);
  Result:= if R.RowCount = 1 then R.Cell(0, 'b') else '<' + IntToStr(R.RowCount) + ' rows>';
end;

function TDLV220r22cChainTypesTest.Proj(pLine: Integer; const pName, pRcv: string): string;
begin
  Result:= Bound(FDb, USE_UNIT, pLine, pName, pRcv);
end;

function TDLV220r22cChainTypesTest.Lib(pLine: Integer; const pName, pRcv: string): string;
begin
  Assert.AreEqual('', FSetupError, 'library fixture setup');
  Result:= Bound(FLibDb, LIB_UNIT, pLine, pName, pRcv);
end;

procedure TDLV220r22cChainTypesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v220r22c');
  FDb:= TPath.Combine(FWork, 'v220r22c.sqlite');
  Assert.AreEqual(0, TCR.Index(TDLPaths.Repo('tests\fixtures\v220r22c'), FDb, FWork).ExitCode, 'index exit');
  try
    var LibDir: string:= TPath.Combine(FWork, 'lib');
    TDirectory.CreateDirectory(LibDir);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(LibDir, 'R22Fx.dpr'), LIB_DPR);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(LibDir, LIB_UNIT), LIB_CASES);
    FLibDb:= TPath.Combine(FWork, 'r22lib.sqlite');
    var Ix: TDLProcResult:= Engine(['index', '--project', TPath.Combine(LibDir, 'R22Fx.dpr'), '--db', FLibDb,
      '--library-db', LIBRARY_DB]);
    if not TFile.Exists(FLibDb) then
      raise ER22CSetup.Create('index made no db: ' + Copy(Ix.Both, 1, MSG_LEN));
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-21 v220 R22C: not swallowed: FSetupError keeps the message and every library test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV220r22cChainTypesTest.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

procedure TDLV220r22cChainTypesTest.R1HelperResultChain;
begin
  Assert.AreEqual('uR22CTypes.TR22StrHelper.Upper', Proj(LN_HELPER_CHAIN, 'Upper'), 'Upper');
  Assert.AreEqual('uR22CTypes.TR22StrHelper.Len', Proj(LN_HELPER_CHAIN, 'Len'), 'Len');
end;

procedure TDLV220r22cChainTypesTest.R2CallThenHelperChain;
begin
  Assert.AreEqual('uR22CTypes.TR22StrHelper.Len', Proj(LN_CALL_HELPER, 'Len'), 'R22Text(2).Upper.Len');
  Assert.AreEqual('uR22CTypes.TR22StrHelper.Trimmed', Proj(LN_PART_HELPER, 'Trimmed'), 'S.Part(1).Trimmed');
  Assert.AreEqual('uR22CTypes.TR22StrHelper.Len', Proj(LN_PART_HELPER, 'Len'), 'S.Part(1).Trimmed.Len');
end;

procedure TDLV220r22cChainTypesTest.R3InlineFunctionResult;
begin
  Assert.AreEqual('uR22CTypes.TR22StrHelper.Len', Proj(LN_INLINE_TEXT, 'Len', 'T'), 'T.Len');
end;

procedure TDLV220r22cChainTypesTest.R4SameResultOverloadChain;
begin
  Assert.AreEqual('uR22CTypes.TR22Mid.Step', Proj(LN_STEP_CHAIN, 'Step', 'H.Mid.Step(1)'), 'second Step');
  Assert.AreEqual('uR22CTypes.TR22Mid.Leaf', Proj(LN_STEP_CHAIN, 'Leaf'), 'Leaf');
  Assert.AreEqual('uR22CTypes.TR22Leaf.Touch', Proj(LN_STEP_CHAIN, 'Touch'), 'Touch');
end;

procedure TDLV220r22cChainTypesTest.R5InlineUnitQualifiedFunction;
begin
  Assert.AreEqual('uR22CTypes.TR22BaseHolder.Mid', Proj(LN_UNIT_QUAL, 'Mid', 'C'), 'C.Mid');
  Assert.AreEqual('uR22CTypes.TR22Leaf.Touch', Proj(LN_UNIT_QUAL, 'Touch'), 'C.Mid.Leaf.Touch');
end;

procedure TDLV220r22cChainTypesTest.R6LowHighEnumHelper;
begin
  Assert.AreEqual('uR22CTypes.TR22ModeHelper.Code', Proj(LN_LOW, 'Code'), 'Low(TR22Mode).Code');
  Assert.AreEqual('uR22CTypes.TR22ModeHelper.Code', Proj(LN_HIGH, 'Code'), 'High(TR22Mode).Code');
end;

procedure TDLV220r22cChainTypesTest.R7CopyResultHelper;
begin
  Assert.AreEqual('uR22CTypes.TR22StrHelper.Trimmed', Proj(LN_COPY, 'Trimmed'), 'Copy(..).Trimmed');
  Assert.AreEqual('uR22CTypes.TR22StrHelper.Len', Proj(LN_COPY, 'Len'), 'Copy(..).Trimmed.Len');
end;

procedure TDLV220r22cChainTypesTest.R8InlineCastHelperChain;
begin
  Assert.AreEqual('uR22CTypes.TR22StrHelper.Len', Proj(LN_INLINE_CAST, 'Len', 'Y'), 'Y.Len');
end;

procedure TDLV220r22cChainTypesTest.R9LibCopyTrim;
begin
  Assert.AreEqual('System.SysUtils.TStringHelper.Trim', Lib(LL_COPY, 'Trim'), 'Copy(S, 1, 2).Trim');
end;

procedure TDLV220r22cChainTypesTest.R10LibForInOverLibraryChain;
begin
  Assert.AreEqual('System.SysUtils.TStringHelper.Trim', Lib(LL_FORIN, 'Trim', 'Q'), 'Q.Trim');
end;

procedure TDLV220r22cChainTypesTest.R11LibInlineCastHelperChain;
begin
  Assert.AreEqual('System.SysUtils.TStringHelper.IsEmpty', Lib(LL_CAST, 'IsEmpty', 'Z'), 'Z.IsEmpty');
end;

procedure TDLV220r22cChainTypesTest.R12LibOverloadChain;
begin
  Assert.AreEqual('R22Cases.TR22Log.P', Lib(LL_OVERLOAD, 'P', 'L.Enter(L,''x'')'), 'first P');
  Assert.AreEqual('R22Cases.TR22Log.C', Lib(LL_OVERLOAD, 'C'), 'C');
end;

procedure TDLV220r22cChainTypesTest.C1ClassChainControls;
begin
  Assert.AreEqual('uR22CTypes.TR22Leaf.Touch', Proj(LN_CLASS_CHAIN, 'Touch'), 'H.Mid.Leaf.Touch');
  Assert.AreEqual('uR22CTypes.TR22Mid.Leaf', Proj(LN_INLINE_MEMBER, 'Leaf', 'M'), 'M.Leaf');
  Assert.AreEqual('uR22CTypes.TR22StrHelper.Len', Proj(LN_INLINE_HELPER, 'Len', 'U'), 'U.Len');
  Assert.AreEqual('uR22CTypes.TR22StrHelper.Upper', Proj(LN_CALL_HELPER, 'Upper'), 'R22Text(2).Upper');
end;

procedure TDLV220r22cChainTypesTest.C2LibHelperChainControl;
begin
  Assert.AreEqual('System.SysUtils.TStringHelper.ToUpper', Lib(LL_CONTROL, 'ToUpper'), 'S.Substring(1).Trim.ToUpper');
end;

procedure TDLV220r22cChainTypesTest.N1MixedResultOverloadStaysUnbound;
begin
  Assert.AreEqual('', Proj(LN_MIXED, 'Name'), 'Name after a two-result overload');
end;

procedure TDLV220r22cChainTypesTest.N2UndeclaredHelperMemberStaysUnbound;
begin
  Assert.AreEqual('', Proj(LN_MISSING, 'Missing'), 'Low(TR22Mode).Missing');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220r22cChainTypesTest);

end.
