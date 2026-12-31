unit DLT.V250doffingerprint25.CfgFreshness;

/// <summary>DOFFINGERPRINT25 (2.5): the legacy .cfg / .dof defines a .dpr (no .dproj) is parsed with are part of
/// that .dpr's freshness, the way the sibling .dproj is (2.1 N28). Editing only the .cfg / .dof must re-parse the
/// .dpr on the next incremental index and the new branch's symbols must appear; an unrelated .cfg elsewhere and a
/// plain re-run must not re-parse anything.</summary>
/// <remarks>Black-box: SPAWNS the engine (TDLPaths.EngineExe) for `index --all --config &lt;scratch&gt; --jobs 1`
/// into a scratch outDir (first run --rebuild, later runs incremental); no real DB is touched. Freshness is read
/// from the summary line's attempted= field (files the run parsed).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Incremental freshness of a .dpr against its legacy .cfg / .dof.</summary>
  [TestFixture]
  [Category('v250doffingerprint25')]
  TDLTV250DofFingerprintTest = class
  public
    /// <summary>.cfg edited from -DOTHER to -DLEGACYDEF: the next incremental run parses the .dpr (attempted=1) and Work appears.</summary>
    [Test] procedure CfgEdit_ReparsesDpr_NewBranchSymbolsAppear;
    /// <summary>.dof Conditionals= edited (no .cfg): the .dpr is re-parsed and parse-errors falls to 0.</summary>
    [Test] procedure DofEdit_ReparsesDpr;
    /// <summary>Control: a re-run with no change parses nothing (attempted=0).</summary>
    [Test] procedure NoChange_ParsesNothing;
    /// <summary>Control: a .cfg change in another folder that holds no .dpr parses nothing (attempted=0).</summary>
    [Test] procedure UnrelatedCfgElsewhere_ParsesNothing;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir;

const
  CRLF = #13#10;
  { The stop text stands behind the first routine: in the head of a program it is no parse error (2.14). }
  DPR_TEXT = 'library LegacyLib;' + CRLF + CRLF +
    'procedure Work;' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF + '{$IFNDEF LEGACYDEF}' + CRLF +
    '  !! Define LEGACYDEF in Project | Options | Directories/Conditionals' + CRLF + '{$ENDIF}' + CRLF + CRLF +
    'exports Work;' + CRLF + CRLF +
    'begin' + CRLF + 'end.' + CRLF;
  CFG_OTHER = '-$A+' + CRLF + '-DOTHER' + CRLF;
  CFG_DEFINES = '-$A+' + CRLF + '-H+' + CRLF + '-DLEGACYDEF;OTHER' + CRLF;
  DOF_OTHER = '[Compiler]' + CRLF + 'A=1' + CRLF + '[Directories]' + CRLF + 'Conditionals=OTHER' + CRLF + '[Parameters]' + CRLF;
  DOF_DEFINES = '[Compiler]' + CRLF + 'A=1' + CRLF + '[Directories]' + CRLF + 'Conditionals=LEGACYDEF;DYNAMIC_LINK' + CRLF +
    '[Parameters]' + CRLF;
  INDEX_TIMEOUT_MS = 180000;

type
  /// <summary>One fixture: a scratch root with a walked src folder and one section DB.</summary>
  TFixture = record
    /// <summary>The scratch root.</summary>
    Root: string;
    /// <summary>The walked folder.</summary>
    Src: string;
    /// <summary>The section's database.</summary>
    Db: string;
    /// <summary>The scratch config naming the section.</summary>
    Cfg: string;
  end;

/// <summary>Creates the scratch root, the walked folder with LegacyLib.dpr and the section config.</summary>
/// <param name="pTag">Scratch tag.</param>
/// <returns>The fixture; nothing is indexed yet.</returns>
function NewFixture(const pTag: string): TFixture;
begin
  Result:= Default(TFixture);
  Result.Root:= TDLWorkDir.New(pTag);
  Result.Src:= TPath.Combine(Result.Root, 'src');
  var OutDir: string:= TPath.Combine(Result.Root, 'out');
  TDirectory.CreateDirectory(Result.Src);
  TDirectory.CreateDirectory(OutDir);
  TFile.WriteAllText(TPath.Combine(Result.Src, 'LegacyLib.dpr'), DPR_TEXT, TEncoding.ASCII);
  Result.Cfg:= TPath.Combine(Result.Root, 'cfg.json');
  TFile.WriteAllText(Result.Cfg, '{ "settings": { "defaultPlatform": "Win64", "maxJobs": 1 }, "indexes": { "outDir": "' +
    OutDir.Replace('\', '\\') + '", "sections": [ { "name": "DOF25", "db": "dof25.sqlite", "include": ["' +
    Result.Src.Replace('\', '\\') + '"] } ] } }', TEncoding.ASCII);
  Result.Db:= TPath.Combine(OutDir, 'dof25.sqlite');
end;

/// <summary>Runs the section index and returns the `=== ... files=` summary line.</summary>
/// <param name="pFx">The fixture.</param>
/// <param name="pRebuild">True for the first (full) run, False for an incremental one.</param>
/// <returns>The summary line; the test fails when absent.</returns>
function RunIndex(const pFx: TFixture; pRebuild: Boolean): string;  // dl:ok boolean-flag-parameter@4aec -- REVIEWED 2026-12-23 INT25: one optional command-line switch of a test helper
begin
  var Args: TArray<string>:= ['index', '--all', '--config', pFx.Cfg, '--jobs', '1'];
  if pRebuild then Args:= Args + ['--rebuild'];
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, Args, pFx.Root, INDEX_TIMEOUT_MS);
  var SummaryRx: TRegEx:= TRegEx.Create('^===.* files=');
  Result:= '';
  for var L: string in R.Both.Split([#10]) do
    if SummaryRx.IsMatch(L) then Exit(L.Trim);
  Assert.Fail('no summary line: ' + R.Both);
end;

/// <summary>Asserts a summary field has the expected value.</summary>
/// <param name="pSummary">The summary line.</param>
/// <param name="pField">Field name, e.g. attempted.</param>
/// <param name="pValue">Expected integer value.</param>
procedure AssertField(const pSummary, pField: string; pValue: Integer);
begin
  Assert.IsTrue(TRegEx.IsMatch(pSummary, '\b' + pField + '=' + IntToStr(pValue) + '\b'),
    'expected ' + pField + '=' + IntToStr(pValue) + ': ' + pSummary);
end;

procedure TDLTV250DofFingerprintTest.CfgEdit_ReparsesDpr_NewBranchSymbolsAppear;
begin
  var Fx: TFixture:= NewFixture('v250dof25cfg');
  var CfgFile: string:= TPath.Combine(Fx.Src, 'LegacyLib.cfg');
  TFile.WriteAllText(CfgFile, CFG_OTHER, TEncoding.ASCII);
  var S1: string:= RunIndex(Fx, True);
  AssertField(S1, 'parse-errors', 1);
  TFile.WriteAllText(CfgFile, CFG_DEFINES, TEncoding.ASCII);
  var S2: string:= RunIndex(Fx, False);
  AssertField(S2, 'attempted', 1);
  AssertField(S2, 'parse-errors', 0);
  var Q: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['query', '--name', 'Work', '--db', Fx.Db], Fx.Root, INDEX_TIMEOUT_MS);
  Assert.IsTrue(TRegEx.IsMatch(Q.StdOut, '(?m)^procedure\s+Work\b'), 'positive control: Work indexed after the .cfg edit: ' + Q.Both);
end;

procedure TDLTV250DofFingerprintTest.DofEdit_ReparsesDpr;
begin
  var Fx: TFixture:= NewFixture('v250dof25dof');
  var DofFile: string:= TPath.Combine(Fx.Src, 'LegacyLib.dof');
  TFile.WriteAllText(DofFile, DOF_OTHER, TEncoding.ASCII);
  AssertField(RunIndex(Fx, True), 'parse-errors', 1);
  TFile.WriteAllText(DofFile, DOF_DEFINES, TEncoding.ASCII);
  var S2: string:= RunIndex(Fx, False);
  AssertField(S2, 'attempted', 1);
  AssertField(S2, 'parse-errors', 0);
end;

procedure TDLTV250DofFingerprintTest.NoChange_ParsesNothing;
begin
  var Fx: TFixture:= NewFixture('v250dof25none');
  TFile.WriteAllText(TPath.Combine(Fx.Src, 'LegacyLib.cfg'), CFG_DEFINES, TEncoding.ASCII);
  AssertField(RunIndex(Fx, True), 'parse-errors', 0);
  AssertField(RunIndex(Fx, False), 'attempted', 0);
end;

procedure TDLTV250DofFingerprintTest.UnrelatedCfgElsewhere_ParsesNothing;
begin
  var Fx: TFixture:= NewFixture('v250dof25other');
  TFile.WriteAllText(TPath.Combine(Fx.Src, 'LegacyLib.cfg'), CFG_DEFINES, TEncoding.ASCII);
  var Other: string:= TPath.Combine(Fx.Src, 'other');
  TDirectory.CreateDirectory(Other);
  TFile.WriteAllText(TPath.Combine(Other, 'Stray.cfg'), CFG_OTHER, TEncoding.ASCII);
  AssertField(RunIndex(Fx, True), 'parse-errors', 0);
  TFile.WriteAllText(TPath.Combine(Other, 'Stray.cfg'), CFG_DEFINES, TEncoding.ASCII);
  AssertField(RunIndex(Fx, False), 'attempted', 0);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV250DofFingerprintTest);

end.
