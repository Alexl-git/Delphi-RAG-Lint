unit DLT.V250dofdefines26.LegacyDefines;

/// <summary>DOFDEFINES26 (2.5): a folder / library walk that parses a .dpr / .dpk with NO sibling .dproj
/// preprocesses that program file with the defines of its sibling legacy project options: the .cfg -D switches
/// (what dcc32 reads), else the .dof [Directories] Conditionals= list. A sibling .dproj wins: the legacy
/// files are then ignored. Origin: AsyncPro apfaxcnv.dpr, whose `{$IFNDEF PRNDRV} !! ... {$ENDIF}` guard
/// is live text without the PRNDRV of apfaxcnv.cfg / .dof (GRAMMARGAPS25 gap 2).</summary>
/// <remarks>Black-box: every case writes one fixture folder and SPAWNS the engine (TDLPaths.EngineExe)
/// for `index --all --config &lt;scratch&gt; --jobs 1 --rebuild` into a scratch outDir; no real DB is touched.
/// The fixture library parses only when LEGACYDEF is defined. Positive control: the .cfg case must also
/// index the routine Work (a parse that merely reports 0 with nothing stored would not pass).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Legacy .cfg / .dof defines for a program file in a folder walk.</summary>
  [TestFixture]
  [Category('v250dofdefines26')]
  TDLTV250DofDefinesTest = class
  public
    /// <summary>.dpr + .cfg -DLEGACYDEF: parse-errors=0 and the routine Work is indexed.</summary>
    [Test] procedure Cfg_DefinesSelectTheParseableBranch;
    /// <summary>Control: the same .dpr alone keeps today's walk build: parse-errors=1.</summary>
    [Test] procedure NoLegacyFile_KeepsWalkBuild;
    /// <summary>.dpr + .dof Conditionals=LEGACYDEF (no .cfg): parse-errors=0.</summary>
    [Test] procedure Dof_ConditionalsUsedWithoutCfg;
    /// <summary>.cfg wins over .dof: .cfg defines OTHER only, .dof defines LEGACYDEF: parse-errors=1.</summary>
    [Test] procedure Cfg_WinsOverDof;
    /// <summary>A sibling .dproj wins: .cfg -DLEGACYDEF is ignored when X.dproj exists: parse-errors=1.</summary>
    [Test] procedure Dproj_WinsOverLegacyFiles;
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
  CFG_DEFINES = '-$A+' + CRLF + '-H+' + CRLF + '-DLEGACYDEF;OTHER' + CRLF;
  CFG_OTHER = '-$A+' + CRLF + '-DOTHER' + CRLF;
  DOF_DEFINES = '[Compiler]' + CRLF + 'A=1' + CRLF + '[Directories]' + CRLF + 'OutputDir=' + CRLF +
    'Conditionals=LEGACYDEF;DYNAMIC_LINK' + CRLF + '[Parameters]' + CRLF;
  DPROJ_TEXT = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>LegacyLib.dpr</MainSource><Config Condition="''$(Config)''==''''">Debug</Config>' +
    '<Platform Condition="''$(Platform)''==''''">Win64</Platform></PropertyGroup>' +
    '<PropertyGroup Condition="''$(Base)''!=''''"><DCC_Define>DPROJONLY;$(DCC_Define)</DCC_Define></PropertyGroup></Project>';
  INDEX_TIMEOUT_MS = 180000;

type
  /// <summary>One fixture folder plus its index run.</summary>
  TFixtureRun = record
    /// <summary>The scratch root.</summary>
    Root: string;
    /// <summary>The section's database.</summary>
    Db: string;
    /// <summary>The `=== ... files= ...` summary line, '' when absent.</summary>
    Summary: string;
    /// <summary>The whole merged output.</summary>
    Output: string;
  end;

/// <summary>Writes the fixture files (an empty text skips the file) and indexes the folder once.</summary>
/// <param name="pTag">Scratch tag.</param>
/// <param name="pCfg">.cfg text, '' = none.</param>
/// <param name="pDof">.dof text, '' = none.</param>
/// <param name="pDproj">.dproj text, '' = none.</param>
/// <returns>The run.</returns>
function IndexFixture(const pTag, pCfg, pDof, pDproj: string): TFixtureRun; // dl:ok primitive-obsession@7872 -- REVIEWED 2026-12-23 DOFDEFINES26: test helper; the three texts are the three optional sibling files of one fixture
begin
  Result:= Default(TFixtureRun);
  Result.Root:= TDLWorkDir.New(pTag);
  var Src: string:= TPath.Combine(Result.Root, 'src');
  var OutDir: string:= TPath.Combine(Result.Root, 'out');
  TDirectory.CreateDirectory(Src);
  TDirectory.CreateDirectory(OutDir);
  TFile.WriteAllText(TPath.Combine(Src, 'LegacyLib.dpr'), DPR_TEXT, TEncoding.ASCII);
  if pCfg <> '' then TFile.WriteAllText(TPath.Combine(Src, 'LegacyLib.cfg'), pCfg, TEncoding.ASCII);
  if pDof <> '' then TFile.WriteAllText(TPath.Combine(Src, 'LegacyLib.dof'), pDof, TEncoding.ASCII);
  if pDproj <> '' then TFile.WriteAllText(TPath.Combine(Src, 'LegacyLib.dproj'), pDproj, TEncoding.ASCII);
  var Cfg: string:= TPath.Combine(Result.Root, 'cfg.json');
  TFile.WriteAllText(Cfg, '{ "settings": { "defaultPlatform": "Win64", "maxJobs": 1 }, "indexes": { "outDir": "' +
    OutDir.Replace('\', '\\') + '", "sections": [ { "name": "DOF26", "db": "dof26.sqlite", "include": ["' +
    Src.Replace('\', '\\') + '"] } ] } }', TEncoding.ASCII);
  Result.Db:= TPath.Combine(OutDir, 'dof26.sqlite');
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--all', '--config', Cfg, '--jobs', '1', '--rebuild'],
    Result.Root, INDEX_TIMEOUT_MS);
  Result.Output:= R.Both;
  var SummaryRx: TRegEx:= TRegEx.Create('^===.* files=');
  for var L: string in Result.Output.Split([#10]) do
    if SummaryRx.IsMatch(L) then
    begin
      Result.Summary:= L.Trim;
      Break;
    end;
end;

/// <summary>Asserts the summary line exists and ends with parse-errors=pCount skipped-non-unit=0 (a .dpr is never a non-unit).</summary>
/// <param name="pRun">The run.</param>
/// <param name="pCount">Expected parse-errors value.</param>
procedure AssertParseErrors(const pRun: TFixtureRun; pCount: Integer);
begin
  Assert.IsTrue(pRun.Summary <> '', 'summary line found: ' + pRun.Output);
  Assert.IsTrue(TRegEx.IsMatch(pRun.Summary, 'parse-errors=' + IntToStr(pCount) + ' skipped-non-unit=0 ===$'),
    'expected parse-errors=' + IntToStr(pCount) + ': ' + pRun.Summary);
end;

procedure TDLTV250DofDefinesTest.Cfg_DefinesSelectTheParseableBranch;
begin
  var Run: TFixtureRun:= IndexFixture('v250dof26cfg', CFG_DEFINES, '', '');
  AssertParseErrors(Run, 0);
  var Q: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['query', '--name', 'Work', '--db', Run.Db], Run.Root, INDEX_TIMEOUT_MS);
  Assert.IsTrue(TRegEx.IsMatch(Q.StdOut, '(?m)^procedure\s+Work\b'), 'positive control: Work indexed: ' + Q.Both);
end;

procedure TDLTV250DofDefinesTest.NoLegacyFile_KeepsWalkBuild;
begin
  AssertParseErrors(IndexFixture('v250dof26none', '', '', ''), 1);
end;

procedure TDLTV250DofDefinesTest.Dof_ConditionalsUsedWithoutCfg;
begin
  AssertParseErrors(IndexFixture('v250dof26dof', '', DOF_DEFINES, ''), 0);
end;

procedure TDLTV250DofDefinesTest.Cfg_WinsOverDof;
begin
  AssertParseErrors(IndexFixture('v250dof26both', CFG_OTHER, DOF_DEFINES, ''), 1);
end;

procedure TDLTV250DofDefinesTest.Dproj_WinsOverLegacyFiles;
begin
  AssertParseErrors(IndexFixture('v250dof26dproj', CFG_DEFINES, DOF_DEFINES, DPROJ_TEXT), 1);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV250DofDefinesTest);

end.
