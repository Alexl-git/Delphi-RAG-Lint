unit DLT.V1691win32sql.Optimiser;

/// <summary>The Win32 products are built without optimiser (2.13): dcc32 with optimiser made an engine whose font-replace ended with an access
/// violation, while the Win64 engine of the same sources was right.</summary>
/// <remarks>msbuild itself says what each project file comes to, so a later property group that switches the optimiser on again is seen.
/// Category v1691win32sql.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The optimiser switch of every product that dcc32 builds.</summary>
  [TestFixture]
  [Category('v1691win32sql')]
  TDLTV1691Win32OptimiserTest = class
  public
    /// <summary>What msbuild makes of DCC_Optimize: 'false' for a Win32 product, nothing for Win64, where the default stays.</summary>
    [Test]
    [TestCase('Engine32', 'src\cli\drag-lint.dproj,Release,Win32,false')]
    [TestCase('Plugin32', 'src\delphi-plugin\dclDragLintWizard.dproj,Release,Win32,false')]
    [TestCase('Paradox32', 'src\tools\data-modules\paradox\dl-data-paradox.dproj,Debug,Win32,false')]
    [TestCase('Engine64', 'src\cli\drag-lint.dproj,Release,Win64,')]
    [TestCase('Plugin64', 'src\delphi-plugin\dclDragLintWizard.dproj,Release,Win64,')]
    procedure ProjectSays(const pProject, pConfig, pPlatform, pWanted: string);
    /// <summary>dl-project-setup has no project file; its batch passes the switch.</summary>
    [Test] procedure SetupBatchPassesTheSwitch;
    /// <summary>No source or build script of the products switches the optimiser on again.</summary>
    [Test] procedure NothingSwitchesItOnAgain;
    /// <summary>The smallest program with the fault: right without optimiser, wrong with it. Red in the second half = the compiler is repaired.</summary>
    [Test] procedure OptimiserFaultIsStillThere;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Compiler,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.WorkDir;

const
  AREA       = 'v1691win32sql';
  SETUP_BAT  = 'src\tools\project-setup\build.bat';
  FAULT_DIR  = 'tests\dltester\areas\v1691win32sql\fixtures\dcc32-optimiser';
  RIGHT_LINE = 'ok 121';

procedure Put(const pPath, pText: string);
begin
  TFile.WriteAllText(pPath, pText, TEncoding.ASCII);
end;

procedure TDLTV1691Win32OptimiserTest.ProjectSays(const pProject, pConfig, pPlatform, pWanted: string);
begin
  var Dir:= TDLWorkDir.New(AREA);
  try
    Put(TPath.Combine(Dir, 'ask.proj'), '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><Import Project="' + TDLPaths.Repo(pProject) + '"/>' +
      '<Target Name="Ask"><Message Importance="high" Text="OPTIMISER=[$(DCC_Optimize)]"/></Target></Project>');
    Put(TPath.Combine(Dir, 'ask.bat'), '@echo off'#13#10 + StudioCall + #13#10'msbuild /nologo /v:minimal /t:Ask /p:Config=' + pConfig + ' /p:Platform=' + pPlatform + ' ask.proj'#13#10);
    var Answer:= TT4eDcc.GatedRun('cmd.exe', ['/c', TPath.Combine(Dir, 'ask.bat')], Dir);
    Assert.Contains(Answer.Both, 'OPTIMISER=[' + pWanted + ']', pProject + ' ' + pPlatform);
  finally
    TDLWorkDir.Drop(Dir);
  end;
end;

procedure TDLTV1691Win32OptimiserTest.SetupBatchPassesTheSwitch;
begin
  var Calls:= TRegEx.Matches(TFile.ReadAllText(TDLPaths.Repo(SETUP_BAT)), '(?im)^\s*dcc32\s.*$');
  Assert.AreEqual(1, Calls.Count, 'calls of dcc32 in ' + SETUP_BAT);
  Assert.Contains(Calls[0].Value, ' -$O- ');
end;

procedure TDLTV1691Win32OptimiserTest.NothingSwitchesItOnAgain;
const
  SOURCES = '.pas;.dpr;.dpk;.inc';
  SCRIPTS = '.bat;.cmd;.ps1;.cfg';
  { the IDE writes this block into the package; the compiler skips it }
  IDE_BLOCK = '(?is)\{\$IFDEF IMPLICITBUILDING.*?\{\$ENDIF IMPLICITBUILDING\}';
begin
  var InSource:= TRegEx.Create('(?i)\{\$(OPTIMIZATION\s+ON|([A-Z][+-]\s*,\s*)*O\+)');
  var InScript:= TRegEx.Create('(?i)-\$O\+|DCC_Optimize\s*=\s*true');
  var Hits:= '';
  var Seen:= 0;
  for var Root in ['src', 'third_party', 'build'] do
    for var Path in TDirectory.GetFiles(TDLPaths.Repo(Root), '*.*', TSearchOption.soAllDirectories) do
    begin
      var Ext:= LowerCase(TPath.GetExtension(Path));
      if (Ext = '') or ContainsText(Path, '\tests\') or not MatchText(Ext, (SOURCES + ';' + SCRIPTS).Split([';'])) then
        Continue;
      Inc(Seen);
      var Text:= TEncoding.ANSI.GetString(TFile.ReadAllBytes(Path));
      if Ext = '.dpk' then
        Text:= TRegEx.Replace(Text, IDE_BLOCK, '');
      if MatchText(Ext, SOURCES.Split([';'])) and InSource.IsMatch(Text) or MatchText(Ext, SCRIPTS.Split([';'])) and InScript.IsMatch(Text) then
        Hits:= Hits + Path + '; ';
    end;
  Assert.IsTrue(Seen > 500, 'too few files read: ' + Seen.ToString);
  Assert.AreEqual('', Hits);
  Assert.IsTrue(InSource.IsMatch('{$O+}') and InSource.IsMatch('{$Q-,O+}') and InSource.IsMatch('{$optimization on}') and not InSource.IsMatch('{$O-}'), 'the pattern');
end;

procedure TDLTV1691Win32OptimiserTest.OptimiserFaultIsStillThere;

  function Answer(const pDir, pSwitch: string): string;
  begin
    Put(TPath.Combine(pDir, 'try.bat'), '@echo off'#13#10 + StudioCall + #13#10'dcc32 -Q -B ' + pSwitch + ' -NSSystem;Winapi -E. -N. OptimiserFault.dpr'#13#10 +
      'if errorlevel 1 exit /b 1'#13#10'.\OptimiserFault.exe'#13#10);
    Result:= TT4eDcc.GatedRun('cmd.exe', ['/c', TPath.Combine(pDir, 'try.bat')], pDir).Both;
  end;

begin
  var Dir:= TDLWorkDir.New(AREA);
  try
    TFile.Copy(TPath.Combine(TDLPaths.Repo(FAULT_DIR), 'OptimiserFault.dpr'), TPath.Combine(Dir, 'OptimiserFault.dpr'));
    Assert.Contains(Answer(Dir, '-$O-'), RIGHT_LINE, 'without optimiser');
    Assert.Contains(Answer(Dir, '-$O+'), 'FAIL Access violation',
      'dcc32 with optimiser is right here now: the compiler is repaired, and the Win32 products may get their optimiser back');
  finally
    TDLWorkDir.Drop(Dir);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV1691Win32OptimiserTest);

end.