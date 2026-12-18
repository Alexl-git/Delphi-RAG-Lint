unit DLT.T2c3.SemanticsControls;

/// <summary>`convert-apply` semantics controls (1.26.1): a converted ParamData loads into the real
/// FireDAC classes (F4), rule scope (F1: block-local #mapping, file-scope #link in .dfm and .pas),
/// published Left/Top of a visual component (F6), and the redeclared default winning over a
/// three-unit and a generic ancestor chain (F2, G1).</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_semantics_controls.ps1 (25 checks -> 25 tests, same
/// fixtures (fixtures\semantics_controls), same engine arguments, same assertions). The checks that the
/// runner does through compiled Delphi helpers are run the same way: powershell.exe dot-sources
/// tests\autotest\lib\FireDacLoad.ps1 / DfmLoadCheck.ps1 (dcc64 builds the helper once into
/// C:\TEMP) and the converted project is compiled with dcc64 through rsvars.bat; the twin asserts the
/// same output. Those need RAD Studio 37.0 installed. Category t2c3.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>run_convert_apply_semantics_controls.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3SemanticsControlsTest = class
  strict private
    FWork: string;
    FIndexOk: Boolean;
    FCheckerOut: string;
    FLoaderOut: string;
    FApplyParCode: Integer;
    FApplyParOut: string;
    FFd: TArray<string>;
    FFdBad: TArray<string>;
    FDry: TJSONValue;
    FDryOut: string;
    FApplyCode: Integer;
    FApplyOut: string;
    FDfm: string;
    FPas: string;
    FBDb: string;
    FBTbl: string;
    FBLbl: string;
    FBLbn: string;
    FBFa: string;
    FBFg: string;
    FLoadOut: string;
    FCompileOut: string;
    function P(const pName: string): string;
    function Ps(const pCommand: string): string;
    class function BlockOf(const pText, pName: string): string;
    class function Cnt(const pBlock, pName: string): Integer;
    function NoteCount(const pPattern: string): Integer;
    class function LinesOf(const pText: string): TArray<string>;
    class function Exact(const pLines: TArray<string>; const pWanted: string): Boolean;
  public
    /// <summary>Indexes the fixtures, applies ParDM then ScopeDM, runs the loaders and the compile once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed JSON and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_FixtureIndexBuilt;
    /// <summary>V: the load checker is available (lib\DfmLoadCheck.ps1).</summary>
    [Test] procedure V_LoadCheckerAvailable;
    /// <summary>V: the FireDAC loader is available (lib\FireDacLoad.ps1).</summary>
    [Test] procedure V_FireDacLoaderAvailable;
    /// <summary>F4-0: --apply of ParDM exits 0.</summary>
    [Test] procedure F4_0_ApplyExitsZero;
    /// <summary>F4-1: the converted ParDM.dfm loads into real FireDAC classes with no reader error.</summary>
    [Test] procedure F4_1_LoadsNoReaderError;
    /// <summary>F4-2: TFDQuery qry has Params.Count = 3.</summary>
    [Test] procedure F4_2_ParamsCountThree;
    /// <summary>F4-3: param 0 CODE.</summary>
    [Test] procedure F4_3_ParamCode;
    /// <summary>F4-4: param 1 ID.</summary>
    [Test] procedure F4_4_ParamId;
    /// <summary>F4-5: param 2 RATE, no value.</summary>
    [Test] procedure F4_5_ParamRate;
    /// <summary>F4-6: positive control: a malformed ParamData item fails the real load.</summary>
    [Test] procedure F4_6_MalformedItemFails;
    /// <summary>S0: dry run: apply/1 JSON, ok.</summary>
    [Test] procedure S0_DryRunOk;
    /// <summary>S1: --apply exits 0.</summary>
    [Test] procedure S1_ApplyExitsZero;
    /// <summary>F1a: the #mapping #apply'd in the TSrcDb block fires there.</summary>
    [Test] procedure F1a_MappingFiresInBlock;
    /// <summary>F1a: ... and not in the TSrcTbl block.</summary>
    [Test] procedure F1a_MappingNotInOtherBlock;
    /// <summary>F1b: the file-scope #link Remark applies in every block.</summary>
    [Test] procedure F1b_FileScopeLinkEveryBlock;
    /// <summary>F1c/d: the file-scope #link rewrites every instance's .pas site, once each.</summary>
    [Test] procedure F1cd_FileScopeLinkPasSites;
    /// <summary>F6a: visual with #link: exactly one Left and one Top.</summary>
    [Test] procedure F6a_VisualLinkedOnce;
    /// <summary>F6b: visual with no #link: the DesignInfo fallback does not carry them.</summary>
    [Test] procedure F6b_VisualNoLinkNotCarried;
    /// <summary>F6c: they are reported unlinked.</summary>
    [Test] procedure F6c_ReportedUnlinked;
    /// <summary>F6d: non-visual control keeps Left/Top once each.</summary>
    [Test] procedure F6d_NonVisualKeepsLeftTop;
    /// <summary>F2a: target chain over three units: no Gen written on fa.</summary>
    [Test] procedure F2a_ThreeUnitChainNoGen;
    /// <summary>F2b: the skip is reported.</summary>
    [Test] procedure F2b_SkipReported;
    /// <summary>G1: generic ancestor: no Gen written on fg, and reported.</summary>
    [Test] procedure G1_GenericAncestorNoGen;
    /// <summary>L: the converted .dfm files LOAD.</summary>
    [Test] procedure L_ConvertedDfmLoad;
    /// <summary>C: the converted ScopeDM and ParDM compile with dcc64.</summary>
    [Test] procedure C_ConvertedCompile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Process,
  DLT.Paths,
  DLT.T2c3.Common,
  DLT.WorkDir;

const
  SET_NAME = 'semantics_controls';
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-18 TESTCONVAD: RAD Studio install path; the runner hard-codes the same rsvars.bat
  HELPER_TIMEOUT_MS = 600000;

function TDLT2c3SemanticsControlsTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

/// Runs a PowerShell command line and returns stdout+stderr.
function TDLT2c3SemanticsControlsTest.Ps(const pCommand: string): string;
begin
  var R: TDLProcResult:= TDLProcess.Run('powershell.exe', ['-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-Command', pCommand],
    FWork, HELPER_TIMEOUT_MS);
  Result:= R.StdOut + R.StdErr;
end;

class function TDLT2c3SemanticsControlsTest.BlockOf(const pText, pName: string): string;
begin
  Result:= '';
  var M: TMatch:= TRegEx.Match(pText, '(?ms)^  object ' + pName + '\b.*?^  end\r?$');
  if M.Success then
    Result:= M.Value;
end;

class function TDLT2c3SemanticsControlsTest.Cnt(const pBlock, pName: string): Integer;
begin
  Result:= TCA.RxCount(pBlock, '(?m)^\s+' + pName + ' = ');
end;

/// Number of reemit_notes whose text matches a pattern.
function TDLT2c3SemanticsControlsTest.NoteCount(const pPattern: string): Integer;
begin
  Result:= 0;
  var V: TJSONValue:= TCA.Node(FDry, 'reemit_notes');
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if TCA.Rx(E.Value, pPattern) then
        Inc(Result);
end;

class function TDLT2c3SemanticsControlsTest.LinesOf(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13, '').Split([#10]);
end;

class function TDLT2c3SemanticsControlsTest.Exact(const pLines: TArray<string>; const pWanted: string): Boolean;
begin
  Result:= False;
  for var L: string in pLines do
    if SameText(L, pWanted) then
      Exit(True);
end;

procedure TDLT2c3SemanticsControlsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-semctl');
  TCA.Put(FWork, SET_NAME, ['LibS.pas', 'LibM.pas', 'LibT.pas', 'ScopeDM.pas', 'ScopeDM.dfm', 'scope.rules', 'BdeStub.pas', 'FdStub.pas',
    'ParDM.pas', 'ParDM.dfm', 'par.rules']);
  var Db: string:= P('fx.sqlite');
  TCA.Run(['index', FWork, '--db', Db], FWork);
  FIndexOk:= TFile.Exists(Db);

  var Lib: string:= TDLPaths.Repo('tests\autotest\lib');
  FCheckerOut:= Ps('. ''' + TPath.Combine(Lib, 'DfmLoadCheck.ps1') + '''; if (Test-DfmLoadsChecker) { ''AVAILABLE'' } else { ''MISSING'' }');
  FLoaderOut:= Ps('. ''' + TPath.Combine(Lib, 'FireDacLoad.ps1') + '''; if (Test-FireDacLoader) { ''AVAILABLE'' } else { ''MISSING'' }');

  // F4: the real FireDAC load
  var R: TDLRunResult:= TCA.Run(['convert-apply', '--unit', P('ParDM.pas'), '--rules', P('par.rules'), '--db', Db, '--apply', '--no-backup'], FWork);
  FApplyParCode:= R.ExitCode;
  FApplyParOut:= R.Both;
  FFd:= LinesOf(Ps('. ''' + TPath.Combine(Lib, 'FireDacLoad.ps1') + '''; Invoke-FireDacLoad @(''' + P('ParDM.dfm') + ''') | ForEach-Object { $_ }'));
  var Bad: string:= TRegEx.Replace(TFile.ReadAllText(P('ParDM.dfm')), '(?m)^(\s+)Name = ''ID''\r?$', '$1Name = ''ID'''#13#10'$1Bogus = 1');
  TFile.WriteAllText(P('ParBad.dfm'), Bad, TEncoding.ASCII);
  FFdBad:= LinesOf(Ps('. ''' + TPath.Combine(Lib, 'FireDacLoad.ps1') + '''; Invoke-FireDacLoad @(''' + P('ParBad.dfm') + ''') | ForEach-Object { $_ }'));

  // F1 / F6 / F2 on ScopeDM
  R:= TCA.Run(['convert-apply', '--unit', P('ScopeDM.pas'), '--rules', P('scope.rules'), '--db', Db, '--format', 'json'], FWork);
  FDryOut:= R.Both;
  FDry:= TCA.Json(FDryOut);
  R:= TCA.Run(['convert-apply', '--unit', P('ScopeDM.pas'), '--rules', P('scope.rules'), '--db', Db, '--apply', '--no-backup'], FWork);
  FApplyCode:= R.ExitCode;
  FApplyOut:= R.Both;
  FDfm:= TCA.Text(P('ScopeDM.dfm'));
  FPas:= TCA.Text(P('ScopeDM.pas'));
  FBDb:= BlockOf(FDfm, 'db');
  FBTbl:= BlockOf(FDfm, 'tbl');
  FBLbl:= BlockOf(FDfm, 'lbl');
  FBLbn:= BlockOf(FDfm, 'lbn');
  FBFa:= BlockOf(FDfm, 'fa');
  FBFg:= BlockOf(FDfm, 'fg');

  // L: the converted .dfm files load
  FLoadOut:= Ps('. ''' + TPath.Combine(Lib, 'DfmLoadCheck.ps1') + '''; Test-DfmLoads @(''' + P('ScopeDM.dfm') + ''', ''' + P('ParDM.dfm') +
    ''') | ForEach-Object { $_ }; ''LOADDONE''');

  // C: compile with dcc64
  TCA.Write(P('P.dpr'), 'program P;'#10#10'uses'#10'  LibS, LibM, LibT, BdeStub, FdStub, ScopeDM, ParDM;'#10#10'begin'#10'end.'#10);
  TDirectory.CreateDirectory(P('bin'));
  TDirectory.CreateDirectory(P('dcu'));
  var Bat: string:= P('compile.bat');
  TFile.WriteAllText(Bat, '@echo off'#13#10'call "' + RSVARS + '"'#13#10'cd /d "' + FWork + '"'#13#10 +
    'dcc64 -Q -B -NSSystem;Data -E"' + FWork + '\bin" -NU"' + FWork + '\dcu" P.dpr'#13#10'echo BUILD_EXITCODE=%ERRORLEVEL%'#13#10, TEncoding.ASCII);
  var C: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', Bat], FWork, HELPER_TIMEOUT_MS);
  FCompileOut:= C.StdOut + C.StdErr;
end;

procedure TDLT2c3SemanticsControlsTest.TearDownFixture;
begin
  FDry.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3SemanticsControlsTest.V_FixtureIndexBuilt;
begin
  Assert.IsTrue(FIndexOk, 'the fixture index was built');
end;

procedure TDLT2c3SemanticsControlsTest.V_LoadCheckerAvailable;
begin
  Assert.IsTrue(TCA.Rx(FCheckerOut, '(?m)^AVAILABLE\s*$'), FCheckerOut);
end;

procedure TDLT2c3SemanticsControlsTest.V_FireDacLoaderAvailable;
begin
  Assert.IsTrue(TCA.Rx(FLoaderOut, '(?m)^AVAILABLE\s*$'), FLoaderOut);
end;

procedure TDLT2c3SemanticsControlsTest.F4_0_ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyParCode, FApplyParOut);
end;

procedure TDLT2c3SemanticsControlsTest.F4_1_LoadsNoReaderError;
begin
  var Fails: Integer:= 0;
  var Done: Integer:= 0;
  for var L: string in FFd do
  begin
    if TCA.Rx(L, '^FAIL ') then
      Inc(Fails);
    if TCA.Rx(L, '^DONE ParDM\.dfm errors=0') then
      Inc(Done);
  end;
  Assert.IsTrue((Fails = 0) and (Done = 1), string.Join(' | ', FFd));
end;

procedure TDLT2c3SemanticsControlsTest.F4_2_ParamsCountThree;
begin
  Assert.IsTrue(Exact(FFd, 'PARAMS ParDM.dfm qry 3'), string.Join(' | ', FFd));
end;

procedure TDLT2c3SemanticsControlsTest.F4_3_ParamCode;
begin
  Assert.IsTrue(Exact(FFd, 'PARAM ParDM.dfm qry 0 Name=CODE DataType=ftString ParamType=ptInput Value=ab'), string.Join(' | ', FFd));
end;

procedure TDLT2c3SemanticsControlsTest.F4_4_ParamId;
begin
  Assert.IsTrue(Exact(FFd, 'PARAM ParDM.dfm qry 1 Name=ID DataType=ftInteger ParamType=ptInput Value=7'), string.Join(' | ', FFd));
end;

procedure TDLT2c3SemanticsControlsTest.F4_5_ParamRate;
begin
  Assert.IsTrue(Exact(FFd, 'PARAM ParDM.dfm qry 2 Name=RATE DataType=ftFloat ParamType=ptInputOutput Value='), string.Join(' | ', FFd));
end;

procedure TDLT2c3SemanticsControlsTest.F4_6_MalformedItemFails;
begin
  var N: Integer:= 0;
  for var L: string in FFdBad do
    if TCA.Rx(L, '^FAIL ParBad\.dfm: .*Bogus') then
      Inc(N);
  Assert.IsTrue(N >= 1, string.Join(' | ', FFdBad));
end;

procedure TDLT2c3SemanticsControlsTest.S0_DryRunOk;
begin
  Assert.IsTrue((FDry <> nil) and (TCA.Str(FDry, 'ok') = 'true'), FDryOut);
end;

procedure TDLT2c3SemanticsControlsTest.S1_ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyCode, FApplyOut);
end;

procedure TDLT2c3SemanticsControlsTest.F1a_MappingFiresInBlock;
begin
  Assert.IsTrue(TCA.Rx(FBDb, '(?m)^\s+Kind = gkMan\r?$'), FBDb);
end;

procedure TDLT2c3SemanticsControlsTest.F1a_MappingNotInOtherBlock;
begin
  Assert.IsTrue(TCA.Rx(FBTbl, 'object tbl: TDstTbl') and not TCA.Rx(FBTbl, 'Kind'), FBTbl);
end;

procedure TDLT2c3SemanticsControlsTest.F1b_FileScopeLinkEveryBlock;
begin
  Assert.IsTrue(TCA.Rx(FBDb, '(?m)^\s+Remark = ''dh''\r?$') and TCA.Rx(FBTbl, '(?m)^\s+Remark = ''th''\r?$'), FBDb + FBTbl);
end;

procedure TDLT2c3SemanticsControlsTest.F1cd_FileScopeLinkPasSites;
begin
  var Texts: string:= '';
  var N: Integer:= 0;
  var V: TJSONValue:= TCA.Node(FDry, 'items');
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if TCA.Str(E, 'kind') = 'access-site-rewritten' then
      begin
        Inc(N);
        Texts:= Texts + TCA.Str(E, 'text') + ' | ';
      end;
  Assert.IsTrue((N = 2) and TCA.Rx(FPas, 'db\.Remark := ''x'';') and TCA.Rx(FPas, 'tbl\.Remark := ''y'';') and not TCA.Rx(FPas, '\.Hint'), Texts);
end;

procedure TDLT2c3SemanticsControlsTest.F6a_VisualLinkedOnce;
begin
  Assert.IsTrue((Cnt(FBLbl, 'Left') = 1) and (Cnt(FBLbl, 'Top') = 1) and TCA.Rx(FBLbl, '(?m)^\s+Left = 5\r?$') and TCA.Rx(FBLbl, '(?m)^\s+Top = 6\r?$'), FBLbl);
end;

procedure TDLT2c3SemanticsControlsTest.F6b_VisualNoLinkNotCarried;
begin
  Assert.IsTrue(TCA.Rx(FBLbn, 'Caption = ''b''') and (Cnt(FBLbn, 'Left') = 0) and (Cnt(FBLbn, 'Top') = 0), FBLbn);
end;

procedure TDLT2c3SemanticsControlsTest.F6c_ReportedUnlinked;
begin
  var N: Integer:= 0;
  var V: TJSONValue:= TCA.Node(FDry, 'unlinked');
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if (TCA.Str(E, 'from_type') = 'TSrcLblN') and ((TCA.Str(E, 'path') = 'Left') or (TCA.Str(E, 'path') = 'Top')) then
        Inc(N);
  Assert.AreEqual(2, N, if V = nil then '<no unlinked>' else V.ToJSON);
end;

procedure TDLT2c3SemanticsControlsTest.F6d_NonVisualKeepsLeftTop;
begin
  Assert.IsTrue((Cnt(FBDb, 'Left') = 1) and (Cnt(FBDb, 'Top') = 1) and TCA.Rx(FBDb, 'Left = 10') and TCA.Rx(FBDb, 'Top = 20'), FBDb);
end;

procedure TDLT2c3SemanticsControlsTest.F2a_ThreeUnitChainNoGen;
begin
  Assert.IsTrue(TCA.Rx(FBFa, 'object fa: TDstAuto2') and not TCA.Rx(FBFa, 'Gen ='), FBFa);
end;

procedure TDLT2c3SemanticsControlsTest.F2b_SkipReported;
begin
  Assert.AreEqual(1, NoteCount('^fa: 1 resolved default\(s\) not written -- Gen: TDstAuto2 redeclares'), FDryOut);
end;

procedure TDLT2c3SemanticsControlsTest.G1_GenericAncestorNoGen;
begin
  Assert.IsTrue(TCA.Rx(FBFg, 'object fg: TDstG') and not TCA.Rx(FBFg, 'Gen =')
    and (NoteCount('^fg: 1 resolved default\(s\) not written -- Gen: TDstG redeclares') = 1), FBFg + ' || ' + FDryOut);
end;

procedure TDLT2c3SemanticsControlsTest.L_ConvertedDfmLoad;
begin
  Assert.IsTrue(TCA.Rx(FLoadOut, '(?m)^LOADDONE\s*$') and not TCA.Rx(FLoadOut, '(?m)^FAIL '), FLoadOut);
end;

procedure TDLT2c3SemanticsControlsTest.C_ConvertedCompile;
begin
  var Errs: string:= '';
  for var L: string in LinesOf(FCompileOut) do
    if TCA.Rx(L, 'Error|Fatal') then
      Errs:= Errs + L + ' | ';
  Assert.IsTrue(TCA.Rx(FCompileOut, 'BUILD_EXITCODE=0') and (Errs = ''), Errs);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3SemanticsControlsTest);

end.
