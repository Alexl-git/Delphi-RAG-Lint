unit DLT.V171version20.Sources;

/// <summary>No guard, script or tool needs the "-alpha" suffix, and no product text calls drag-lint alpha software.</summary>
/// <remarks>Reads the repo's sources. A version PATTERN that ends in a fixed "-alpha" stops matching when the suffix goes
/// (the guard then passes or fails for the wrong reason); an optional group is fine. Old release names stay: only the
/// phrases that describe the product are refused. Category v171version20.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The version text in guards, scripts and documents.</summary>
  [TestFixture]
  [Category('v171version20')]
  TDLV171Version20SourcesTest = class
  public
    /// <summary>The plugin version guard finds UsagesForm's literal with and without a suffix.</summary>
    [Test] procedure UsagesFormGuardReads200;
    /// <summary>The 1.54 frame guard accepts 2.0.0, still refuses 1.53 and a missing constant.</summary>
    [Test] procedure FrameGuardAccepts200;
    /// <summary>No .pas/.ps1/.js/.bat/.json pattern requires "-alpha" after the version digits.</summary>
    [Test] procedure NoPatternRequiresAlpha;
    /// <summary>Positive control: the sweep sees a required suffix and passes an optional one.</summary>
    [Test] procedure PatternSweepControl;
    /// <summary>README, INSTALL, AI-USAGE, wiki, changelog head, installer and generator do not call the product alpha.</summary>
    [Test] procedure ProductIsNotCalledAlpha;
    /// <summary>Positive control: the phrases of 1.70 are recognised, an old release name is not.</summary>
    [Test] procedure ProductTextControl;
    /// <summary>drag-lint-config reports DRAGLINT_VERSION, not a number of its own.</summary>
    [Test] procedure ConfigToolHasNoOwnVersion;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T5cs1.Common,
  DLT.T4bs5.V154FrameGuard;

const
  { digits written as a pattern (\d, \d+, [0-9]+, [0-9.]+, [\d.]+) directly followed by a fixed -alpha }
  RX_REQUIRED = '(\\d\+?|\[(0-9|\\d)\.?\]\+)\)?-alpha';
  RX_PRODUCT  = '(?i)(early alpha|alpha software|alpha / work|status: alpha|\bis (an )?\**alpha\b|under active development'
    + '|breaking changes (until|between)|can (still )?change between (versions|releases)|[?]include_prereleases)';
  { the CHANGELOG is history below its head }
  CHANGELOG_HEAD = 400;
  { fewer files than this = the sweep looked in the wrong folder }
  MIN_SWEPT = 1000;

function FilesOf(const pRel, pMask: string): TArray<string>;
begin
  Result:= TDirectory.GetFiles(TDLPaths.Repo(pRel), pMask, TSearchOption.soAllDirectories);
end;

function IsFrozenOrOwn(const pFile: string): Boolean;
begin
  Result:= pFile.Contains('\fixtures\') or pFile.Contains('\node_modules\') or pFile.Contains('\v171version20\');
end;

procedure TDLV171Version20SourcesTest.UsagesFormGuardReads200;
begin
  Assert.AreEqual('v2.0.0', string.Join(',', TT5.UsagesFormVersions('Result:= ''v2.0.0 (BPL built '' + X;')));
  Assert.AreEqual('v1.70.0-alpha', string.Join(',', TT5.UsagesFormVersions('Result:= ''v1.70.0-alpha (BPL built '' + X;')));
  Assert.AreEqual('', string.Join(',', TT5.UsagesFormVersions('Result:= ''built'';')), 'POSITIVE CONTROL: no literal');
end;

procedure TDLV171Version20SourcesTest.FrameGuardAccepts200;
var
  Got: string;
begin
  Assert.IsTrue(HasFrameVersion('  DRAGLINT_VERSION = ''2.0.0'';', Got), '2.0.0');
  Assert.AreEqual('2.0.0', Got);
  Assert.IsTrue(HasFrameVersion('  DRAGLINT_VERSION = ''1.70.0-alpha'';', Got), '1.70.0-alpha');
  Assert.IsFalse(HasFrameVersion('  DRAGLINT_VERSION = ''1.53.9-alpha'';', Got), 'POSITIVE CONTROL: 1.53.9');
  Assert.IsFalse(HasFrameVersion('nothing', Got), 'POSITIVE CONTROL: no constant');
end;

procedure TDLV171Version20SourcesTest.NoPatternRequiresAlpha;
begin
  var Hits: string:= '';
  var Seen: Integer:= 0;
  for var Dir: string in ['src', 'tests', 'tools', 'build', 'installer', 'editors', 'features\schema'] do
    for var Mask: string in ['*.pas', '*.ps1', '*.js', '*.bat', '*.schema.json'] do
      for var F: string in FilesOf(Dir, Mask) do
      begin
        if IsFrozenOrOwn(F) then Continue;
        Inc(Seen);
        if TRegEx.IsMatch(TFile.ReadAllText(F, TEncoding.ANSI), RX_REQUIRED) then Hits:= Hits + sLineBreak + F;
      end;
  Assert.IsTrue(Seen > MIN_SWEPT, 'the sweep read the tree, files=' + IntToStr(Seen));
  Assert.AreEqual('', Hits);
end;

procedure TDLV171Version20SourcesTest.PatternSweepControl;
begin
  Assert.IsTrue(TRegEx.IsMatch('''(v\d+\.\d+\.\d+-alpha)[ '']''', RX_REQUIRED));
  Assert.IsTrue(TRegEx.IsMatch('r=[0-9.]+-alpha', RX_REQUIRED));
  Assert.IsFalse(TRegEx.IsMatch('^## v(\d+\.\d+\.\d+(?:-alpha)?)', RX_REQUIRED));
  Assert.IsFalse(TRegEx.IsMatch('since 1.70.0-alpha', RX_REQUIRED));
end;

procedure TDLV171Version20SourcesTest.ProductIsNotCalledAlpha;
begin
  var Files: TArray<string>:= [TDLPaths.Repo('README.md'), TDLPaths.Repo('INSTALL.md'), TDLPaths.Repo('docs\AI-USAGE.md'),
    TDLPaths.Repo('docs\EDITORS.md'), TDLPaths.Repo('installer\drag-lint.iss'), TDLPaths.Repo('src\tools\featuregen\FeatureGen.Wiki.pas'),
    TDLPaths.Repo('editors\vscode\drag-lint\package.json')] + FilesOf('docs\wiki', '*.md') + FilesOf('features\templates', '*.*');
  var Hits: string:= '';
  for var F: string in Files do
    for var M: TMatch in TRegEx.Matches(TFile.ReadAllText(F, TEncoding.ANSI), RX_PRODUCT) do
      Hits:= Hits + sLineBreak + F + ': ' + M.Value;
  var Head: string:= TFile.ReadAllText(TDLPaths.Repo('CHANGELOG.md'), TEncoding.ANSI).Substring(0, CHANGELOG_HEAD);
  if TRegEx.IsMatch(Head, RX_PRODUCT) then Hits:= Hits + sLineBreak + 'CHANGELOG.md head';
  Assert.AreEqual('', Hits);
end;

procedure TDLV171Version20SourcesTest.ProductTextControl;
begin
  Assert.IsTrue(TRegEx.IsMatch('drag-lint is **alpha** -- expect rough edges', RX_PRODUCT));
  Assert.IsTrue(TRegEx.IsMatch('**Status: alpha** (current release', RX_PRODUCT));
  Assert.IsFalse(TRegEx.IsMatch('Since 1.64.0-alpha. Enum tools', RX_PRODUCT));
end;

procedure TDLV171Version20SourcesTest.ConfigToolHasNoOwnVersion;
begin
  var Text: string:= TFile.ReadAllText(TDLPaths.Repo('src\config\drag-lint-config.dpr'), TEncoding.ANSI);
  Assert.IsFalse(TRegEx.IsMatch(Text, '''\d+\.\d+\.\d+'), 'a version literal');
  Assert.Contains(Text, 'DRAGLINT_VERSION');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171Version20SourcesTest);

end.
