unit DLT.T2c3.SemanticsCore;

/// <summary>`convert-apply` semantics of four formerly silent behaviour breaks: F1 #ignore/#link
/// scope per #convert block, F2 a target's redeclared default, F6 designer Left/Top carried,
/// F4 ParamData carried item by item, F5 .pas access sites use their own block's #link;
/// plus the convert-validate "only parsed" note and the converted .dfm LOADS.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_semantics.ps1 (25 checks -> 25 tests, same
/// fixtures, same assertions; fixtures areas\t2c3\fixtures\semantics). F5c compiles with dcc64
/// through TT4eDcc; V (load checker available) and L (DfmLoadCheck) run the same
/// tests\autotest\lib\DfmLoadCheck.ps1 through Windows PowerShell. All three pass with a note when
/// RAD Studio is absent. Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_semantics.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3SemanticsCoreTest = class
  strict private
    FWork: string;
    FR: TCARuns;
    FIndexOk: Boolean;
    FIndexOut: string;
    FApplyCode: Integer;
    FApplyOut: string;
    FBDb: string;
    FBTbl: string;
    FBA: string;
    FBO: string;
    FBQ: string;
    FSitePas: string;
    FSiteCode: Integer;
    FSiteOut: string;
    FCompileOk: Boolean;
    FCompileErrors: string;
    FLoadOut: string;
    function P(const pName: string): string;
    class function BlockOf(const pText, pName: string): string;
    procedure Put(const pName: string);
    procedure RunLoadCheck;
  public
    /// <summary>Builds the fixture and runs every scenario once, in the runner's order.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_IndexBuilt;
    /// <summary>V: the load checker (lib\DfmLoadCheck.ps1) is available.</summary>
    [Test] procedure V_LoadCheckerAvailable;
    /// <summary>A0: the dry run parses as apply/1 JSON.</summary>
    [Test] procedure A0_DryRunJson;
    /// <summary>A1: --apply exits 0.</summary>
    [Test] procedure A1_ApplyExit0;
    /// <summary>F1a: positive control, the TSrcDb block's own #ignore ReadOnly still suppresses.</summary>
    [Test] procedure F1a_OwnIgnoreSuppresses;
    /// <summary>F1b: another block's #ignore does not suppress: tbl keeps UpdateOptions.ReadOnly.</summary>
    [Test] procedure F1b_OtherBlockIgnoreDoesNotSuppress;
    /// <summary>F1c: the TSrcAuto block's own #link wins.</summary>
    [Test] procedure F1c_OwnLinkWins;
    /// <summary>F1d: an #ignore of one block is not reported as ignored for another.</summary>
    [Test] procedure F1d_IgnoreNotReportedForOtherBlock;
    /// <summary>F2a: the target's redeclared default wins (no Gen / Flags line on fldA).</summary>
    [Test] procedure F2a_TargetRedeclaredDefaultWins;
    /// <summary>F2b: a shared declaration is still written (Level = 3).</summary>
    [Test] procedure F2b_SharedDeclarationWritten;
    /// <summary>F2c: a default the source redeclared is written (fldO Gen = gkMan).</summary>
    [Test] procedure F2c_SourceRedeclaredWritten;
    /// <summary>F2d: the skipped default is reported in the reemit notes.</summary>
    [Test] procedure F2d_SkippedDefaultReported;
    /// <summary>F6a: Left/Top carried on converted non-visual components.</summary>
    [Test] procedure F6a_LeftTopCarried;
    /// <summary>F6b: Left/Top are not reported as unlinked.</summary>
    [Test] procedure F6b_LeftTopNotUnlinked;
    /// <summary>F4a: ParamData carried: both items, Name and Value kept.</summary>
    [Test] procedure F4a_ParamDataCarried;
    /// <summary>F4b: an item member is mapped through the block's renaming #link.</summary>
    [Test] procedure F4b_ItemMemberRenamed;
    /// <summary>F4c: a member the target item lacks (Size) is not carried.</summary>
    [Test] procedure F4c_MissingMemberNotCarried;
    /// <summary>F4d: ... and is reported item by item.</summary>
    [Test] procedure F4d_MissingMemberReported;
    /// <summary>F4e: ParamData is no longer reported unlinked.</summary>
    [Test] procedure F4e_ParamDataNotUnlinked;
    /// <summary>F5a: exactly one access-site rewrite per site (db, tbl).</summary>
    [Test] procedure F5a_OneRewritePerSite;
    /// <summary>F5b: each instance gets its own block's target (db.Locked, tbl.Frozen).</summary>
    [Test] procedure F5b_OwnBlockTarget;
    /// <summary>F5c: the converted SemDM and SiteDM compile with dcc64.</summary>
    [Test] procedure F5c_ConvertedCompile;
    /// <summary>V1: convert-validate with no --from/--to prints OK and a NOTE that it only parsed.</summary>
    [Test] procedure V1_ValidateNotesParseOnly;
    /// <summary>V2: ... and no such NOTE when both are given.</summary>
    [Test] procedure V2_ValidateNoNoteWithFromTo;
    /// <summary>L: the converted .dfm LOADS (text -> binary -> text -> binary).</summary>
    [Test] procedure L_ConvertedDfmLoads;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.WorkDir;

const
  NO_DCC = 'RAD Studio (dcc64) not available on this machine';
  SITE_FILES: array[0..7] of string = ('LibS.pas', 'LibT.pas', 'SemDM.pas', 'SemDM.dfm', 'sem.rules', 'SiteDM.pas', 'SiteDM.dfm', 'sites.rules');

/// <summary>Elements of an array of the report as text (a string element by value, any other as JSON).</summary>
function Texts(pRoot: TJSONValue; const pPath: string): TArray<string>;
begin
  Result:= nil;
  var A: TJSONValue:= TCA.Node(pRoot, pPath);
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      Result:= Result + [if E is TJSONString then E.Value else E.ToString];
end;

function CountRx(const pTexts: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var S: string in pTexts do
    if TCA.Rx(S, pPattern) then
      Inc(Result);
end;

function TDLT2c3SemanticsCoreTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

const
  CompileGateTimeoutMs = 600000;

class function TDLT2c3SemanticsCoreTest.BlockOf(const pText, pName: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '(?ms)^  object ' + pName + '\b.*?^  end\r?$');
  Result:= if M.Success then M.Value else '';
end;

procedure TDLT2c3SemanticsCoreTest.Put(const pName: string);
begin
  TCA.Put(FWork, 'semantics', [pName]);
end;

procedure TDLT2c3SemanticsCoreTest.RunLoadCheck;
begin
  FLoadOut:= '';
  if not TT4eDcc.Available then
    Exit;
  var Script: string:= TPath.Combine(FWork, 'loadchk.ps1');
  TCA.Write(Script, '. ''' + TDLPaths.Repo('tests\autotest\lib\DfmLoadCheck.ps1') + ''''#10 +
    'Write-Output (''CHK='' + (Test-DfmLoadsChecker))'#10 +
    '$f = @(Test-DfmLoads @(''' + P('SemDM.dfm') + ''', ''' + P('SiteDM.dfm') + '''))'#10 +
    'Write-Output (''FAILS='' + $f.Count)'#10 +
    '$f | ForEach-Object { Write-Output "$_" }'#10);
  var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-18 TESTCONVAD: the reference IS the held compile-gate slot; dropping it releases the slot
  FLoadOut:= TDLProcess.Run('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', Script], FWork, CompileGateTimeoutMs).Both;
  Held:= nil;
end;

procedure TDLT2c3SemanticsCoreTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-semantics');
  FR:= TCARuns.Create;
  for var N: string in SITE_FILES do
    Put(N);
  var Db: string:= P('fx.sqlite');
  var Idx: TDLRunResult:= TCA.Run(['index', FWork, '--db', Db], FWork);
  FIndexOk:= (Idx.ExitCode = 0) and TFile.Exists(Db);
  FIndexOut:= 'exit=' + Idx.ExitCode.ToString + '; ' + Idx.Both;
  FR.Run('dry', ['convert-apply', '--unit', P('SemDM.pas'), '--rules', P('sem.rules'), '--db', Db, '--format', 'json'], FWork);
  var Ap: TDLRunResult:= TCA.Run(['convert-apply', '--unit', P('SemDM.pas'), '--rules', P('sem.rules'), '--db', Db, '--apply', '--no-backup'], FWork);
  FApplyCode:= Ap.ExitCode;
  FApplyOut:= Ap.Both;
  var T: string:= TCA.Text(P('SemDM.dfm'));
  FBDb:= BlockOf(T, 'db');
  FBTbl:= BlockOf(T, 'tbl');
  FBA:= BlockOf(T, 'fldA');
  FBO:= BlockOf(T, 'fldO');
  FBQ:= BlockOf(T, 'qry');
  // F5
  FR.Run('sites.dry', ['convert-apply', '--unit', P('SiteDM.pas'), '--rules', P('sites.rules'), '--db', Db, '--format', 'json'], FWork);
  var Sa: TDLRunResult:= TCA.Run(['convert-apply', '--unit', P('SiteDM.pas'), '--rules', P('sites.rules'), '--db', Db, '--apply', '--no-backup'], FWork);
  FSiteCode:= Sa.ExitCode;
  FSiteOut:= Sa.Both;
  FSitePas:= TCA.Text(P('SiteDM.pas'));
  // compile
  TCA.Write(P('P.dpr'), 'program P;'#10#10'uses'#10'  LibS, LibT, SemDM, SiteDM;'#10#10'begin'#10'end.'#10);
  FCompileOk:= False;
  if TT4eDcc.Available then
  begin
    var Cl: string:= TT4eDcc.Dcc64(FWork, 'P.dpr', '-NSSystem').Both;
    FCompileErrors:= '';
    for var Line: string in Cl.Replace(#13#10, #10).Split([#10]) do
      if TCA.Rx(Line, 'Error|Fatal') then
        FCompileErrors:= FCompileErrors + IfThen(FCompileErrors = '', '', ' | ') + Line;
    FCompileOk:= TCA.Rx(Cl, 'BUILD_EXITCODE=0') and (FCompileErrors = '');
  end;
  // convert-validate
  FR.Run('val1', ['convert-validate', '--rules', P('sites.rules'), '--db', Db], FWork);
  FR.Run('val2', ['convert-validate', '--rules', P('sites.rules'), '--from', 'LibS.TSrcDb', '--to', 'LibT.TDstConn', '--db', Db], FWork);
  RunLoadCheck;
end;

procedure TDLT2c3SemanticsCoreTest.TearDownFixture;
begin
  FR.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3SemanticsCoreTest.V_IndexBuilt;
begin
  Assert.IsTrue(FIndexOk, FIndexOut);
end;

procedure TDLT2c3SemanticsCoreTest.V_LoadCheckerAvailable;
begin
  if not TT4eDcc.Available then
    Assert.Pass(NO_DCC);
  Assert.IsTrue(TCA.Rx(FLoadOut, '(?m)^CHK=True'), FLoadOut);
end;

procedure TDLT2c3SemanticsCoreTest.A0_DryRunJson;
begin
  Assert.IsNotNull(FR.J('dry'), FR.Out('dry'));
end;

procedure TDLT2c3SemanticsCoreTest.A1_ApplyExit0;
begin
  Assert.AreEqual(0, FApplyCode, FApplyOut);
end;

procedure TDLT2c3SemanticsCoreTest.F1a_OwnIgnoreSuppresses;
begin
  Assert.IsTrue(TCA.Rx(FBDb, 'object db: TDstConn'), FBDb);
  Assert.IsFalse(TCA.Rx(FBDb, 'ReadOnly'), FBDb);
end;

procedure TDLT2c3SemanticsCoreTest.F1b_OtherBlockIgnoreDoesNotSuppress;
begin
  Assert.IsTrue(TCA.Rx(FBTbl, '(?m)^\s+UpdateOptions\.ReadOnly = True\r?$'), FBTbl);
end;

procedure TDLT2c3SemanticsCoreTest.F1c_OwnLinkWins;
begin
  Assert.IsTrue(TCA.Rx(FBA, '(?m)^\s+ReadOnly = True\r?$'), FBA);
  Assert.IsFalse(TCA.Rx(FBA, 'UpdateOptions'), FBA);
end;

procedure TDLT2c3SemanticsCoreTest.F1d_IgnoreNotReportedForOtherBlock;
begin
  var W: TArray<string>:= Texts(FR.J('dry'), 'warnings');
  Assert.IsFalse(TCA.Rx(FBTbl, 'Note'), FBTbl);
  Assert.AreEqual(0, CountRx(W, 'ReadOnly'), TCA.Join(W, ' | '));
end;

procedure TDLT2c3SemanticsCoreTest.F2a_TargetRedeclaredDefaultWins;
begin
  Assert.IsFalse(TCA.Rx(FBA, 'Gen ='), FBA);
  Assert.IsFalse(TCA.Rx(FBA, 'Flags ='), FBA);
end;

procedure TDLT2c3SemanticsCoreTest.F2b_SharedDeclarationWritten;
begin
  Assert.IsTrue(TCA.Rx(FBA, '(?m)^\s+Level = 3\r?$'), FBA);
end;

procedure TDLT2c3SemanticsCoreTest.F2c_SourceRedeclaredWritten;
begin
  Assert.IsTrue(TCA.Rx(FBO, '(?m)^\s+Gen = gkMan\r?$'), FBO);
end;

procedure TDLT2c3SemanticsCoreTest.F2d_SkippedDefaultReported;
begin
  var N: TArray<string>:= Texts(FR.J('dry'), 'reemit_notes');
  Assert.AreEqual(1, CountRx(N, '^fldA: .*Gen.*Flags|^fldA: .*Flags.*Gen'), TCA.Join(N, ' | '));
end;

procedure TDLT2c3SemanticsCoreTest.F6a_LeftTopCarried;
begin
  Assert.IsTrue(TCA.Rx(FBDb, '(?m)^\s+Left = 24\r?$'), FBDb);
  Assert.IsTrue(TCA.Rx(FBDb, '(?m)^\s+Top = 16\r?$'), FBDb);
  Assert.IsTrue(TCA.Rx(FBTbl, '(?m)^\s+Left = 120\r?$'), FBTbl);
  Assert.IsTrue(TCA.Rx(FBQ, '(?m)^\s+Left = 200\r?$'), FBQ);
  Assert.IsTrue(TCA.Rx(FBQ, '(?m)^\s+Top = 64\r?$'), FBQ);
end;

procedure TDLT2c3SemanticsCoreTest.F6b_LeftTopNotUnlinked;
begin
  var U: TArray<string>:= Texts(FR.J('dry'), 'unlinked');
  Assert.AreEqual(0, CountRx(U, '\bLeft\b|\bTop\b'), TCA.Join(U, ' | '));
end;

procedure TDLT2c3SemanticsCoreTest.F4a_ParamDataCarried;
begin
  Assert.IsTrue(TCA.Rx(FBQ, 'ParamData = <'), FBQ);
  Assert.IsTrue(TCA.Rx(FBQ, 'Name = ''ID'''), FBQ);
  Assert.IsTrue(TCA.Rx(FBQ, 'Name = ''CODE'''), FBQ);
  Assert.IsTrue(TCA.Rx(FBQ, 'Value = ''ab'''), FBQ);
  Assert.IsTrue(TCA.Rx(FBQ, 'Value = 0'), FBQ);
end;

procedure TDLT2c3SemanticsCoreTest.F4b_ItemMemberRenamed;
begin
  Assert.AreEqual(2, TCA.RxCount(FBQ, '(?m)^\s+Kind = pkInput\r?$'), FBQ);
  Assert.IsFalse(TCA.Rx(FBQ, 'ParamType'), FBQ);
end;

procedure TDLT2c3SemanticsCoreTest.F4c_MissingMemberNotCarried;
begin
  Assert.IsFalse(TCA.Rx(FBQ, 'Size ='), FBQ);
end;

procedure TDLT2c3SemanticsCoreTest.F4d_MissingMemberReported;
begin
  var N: TArray<string>:= Texts(FR.J('dry'), 'reemit_notes') + Texts(FR.J('dry'), 'warnings');
  Assert.IsTrue(CountRx(N, 'ParamData item 2 \(CODE\): Size = 4 not carried') >= 1, TCA.Join(N, ' | '));
end;

procedure TDLT2c3SemanticsCoreTest.F4e_ParamDataNotUnlinked;
begin
  var U: TArray<string>:= Texts(FR.J('dry'), 'unlinked');
  Assert.AreEqual(0, CountRx(U, 'ParamData'), TCA.Join(U, ' | '));
end;

procedure TDLT2c3SemanticsCoreTest.F5a_OneRewritePerSite;
begin
  var Total, NDb, NTbl: Integer;
  Total:= 0;
  NDb:= 0;
  NTbl:= 0;
  var A: TJSONValue:= TCA.Node(FR.J('sites.dry'), 'items');
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if SameText(TCA.Str(E, 'kind'), 'access-site-rewritten') then
      begin
        Inc(Total);
        if SameText(TCA.Str(E, 'instance'), 'db') then
          Inc(NDb);
        if SameText(TCA.Str(E, 'instance'), 'tbl') then
          Inc(NTbl);
      end;
  Assert.AreEqual(2, Total, FR.Out('sites.dry'));
  Assert.AreEqual(1, NDb, 'db rewrites');
  Assert.AreEqual(1, NTbl, 'tbl rewrites');
end;

procedure TDLT2c3SemanticsCoreTest.F5b_OwnBlockTarget;
begin
  Assert.AreEqual(0, FSiteCode, FSiteOut);
  Assert.IsTrue(TCA.Rx(FSitePas, 'db\.Locked := True;'), FSitePas);
  Assert.IsTrue(TCA.Rx(FSitePas, 'tbl\.Frozen := True;'), FSitePas);
  Assert.IsFalse(TCA.Rx(FSitePas, 'ReadOnly'), FSitePas);
end;

procedure TDLT2c3SemanticsCoreTest.F5c_ConvertedCompile;
begin
  if not TT4eDcc.Available then
    Assert.Pass(NO_DCC);
  Assert.IsTrue(FCompileOk, FCompileErrors);
end;

procedure TDLT2c3SemanticsCoreTest.V1_ValidateNotesParseOnly;
begin
  var O: string:= FR.Out('val1').Replace(#13#10, #10);
  Assert.IsTrue(TCA.Rx(O, '(?m)^OK\r?$'), O);
  Assert.IsTrue(TCA.Rx(O, 'NOTE: --from and --to not both given -- the book was PARSED only'), O);
end;

procedure TDLT2c3SemanticsCoreTest.V2_ValidateNoNoteWithFromTo;
begin
  var O: string:= FR.Out('val2');
  Assert.IsFalse(O.Contains('NOTE: --from and --to'), O);
end;

procedure TDLT2c3SemanticsCoreTest.L_ConvertedDfmLoads;
begin
  if not TT4eDcc.Available then
    Assert.Pass(NO_DCC);
  Assert.IsTrue(TCA.Rx(FLoadOut, '(?m)^FAILS=0\r?$'), FLoadOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3SemanticsCoreTest);

end.
