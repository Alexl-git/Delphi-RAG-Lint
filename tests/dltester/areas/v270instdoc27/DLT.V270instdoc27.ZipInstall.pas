unit DLT.V270instdoc27.ZipInstall;

/// <summary>Guard: what INSTALL.md (shipped inside both zips) tells the user to use is in the zip.</summary>
/// <remarks>Static: the package list is the text of build\pack-lint-release.ps1 and of the data-module layout it
/// reads, comment lines dropped. A file name INSTALL.md mentions must be named there or be in NOT_IN_ZIP with the
/// reason; a relative link must be a path the pack copies. Absolute links are not checked.
/// Category v270instdoc27.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>INSTALL.md against the package.</summary>
  [TestFixture]
  [Category('v270instdoc27')]
  TDLV270ZipInstallTest = class
  public
    /// <summary>Positive control: a script that is not packed and a link to an unpacked page are reported.</summary>
    [Test] procedure ControlPlantedText;
    /// <summary>Every file name and relative link of INSTALL.md is satisfied by the package.</summary>
    [Test] procedure EveryNamedFileIsPacked;
    /// <summary>The plugin and Graphviz sections send zip users to the setup.</summary>
    [Test] procedure PluginAndGraphvizNameTheSetup;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  FILE_RX = '(?<![A-Za-z0-9_.*<>-])[A-Za-z0-9_][A-Za-z0-9_.-]*\.(?:exe|dll|bpl|ps1|bat|castlib)\b';
  LINK_RX = '\]\((?!https?://|#)([^)#\s]+)';
  SETUP_NAME = 'drag-lint-setup';
  { not in the zips, and INSTALL.md says where it comes from:
    dclDragLintWizard.bpl and dot.exe from the setup (dot.exe also from an own Graphviz);
    cmd.exe and where.exe are Windows; vcruntime140.dll is added by the pack's C runtime step }
  NOT_IN_ZIP: array[0..4] of string = ('dclDragLintWizard.bpl', 'dot.exe', 'cmd.exe', 'where.exe', 'vcruntime140.dll');

/// <summary>The pack script and the module layout without their comment lines.</summary>
function PackText: string;
begin
  Result := TFile.ReadAllText(TDLPaths.Repo('build\pack-lint-release.ps1')) + sLineBreak +
    TFile.ReadAllText(TDLPaths.Repo('build\PipeModLayout.ps1'));
  Result := TRegEx.Replace(Result, '(?m)^\s*#.*$', '');
end;

/// <summary>The findings of an install text, one line each; pSeen counts the names and links looked at.</summary>
function Findings(const pText, pPack: string; var pSeen: Integer): string;
var
  Match: TMatch;
  Name: string;
  Allowed: string;
  Found: TArray<string>;
  Excused: Boolean;
begin
  Found := [];
  for Match in TRegEx.Matches(pText, FILE_RX) do
  begin
    Name := Match.Value;
    Inc(pSeen);
    Excused := False;
    for Allowed in NOT_IN_ZIP do
      if SameText(Allowed, Name) then
        Excused := True;
    if not Excused and not TRegEx.IsMatch(pPack, '(?i)(?<![A-Za-z0-9_-])' + TRegEx.Escape(Name)) then
      Found := Found + ['not packed: ' + Name];
  end;
  for Match in TRegEx.Matches(pText, LINK_RX) do
  begin
    Name := Match.Groups[1].Value.Replace('/', '\').TrimRight(['\']);
    Inc(pSeen);
    if not pPack.Contains(Name) then
      Found := Found + ['link to a page that is not packed: ' + Match.Groups[1].Value];
  end;
  Result := string.Join(sLineBreak, Found);
end;

procedure TDLV270ZipInstallTest.ControlPlantedText;
var
  Seen: Integer;
  Found: string;
begin
  Seen := 0;
  Found := Findings('run Ask-Report.ps1 and drag-lint.exe, see [a](docs/EDITORS.md), [b](docs/AI-USAGE.md) and ' +
    '[c](https://example.org/x.md)', PackText, Seen);
  Assert.AreEqual(4, Seen, Found);
  Assert.Contains(Found, 'not packed: Ask-Report.ps1');
  Assert.Contains(Found, 'link to a page that is not packed: docs/EDITORS.md');
  Assert.DoesNotContain(Found, 'drag-lint.exe');
  Assert.DoesNotContain(Found, 'AI-USAGE');
end;

procedure TDLV270ZipInstallTest.EveryNamedFileIsPacked;
var
  Seen: Integer;
  Found: string;
begin
  Seen := 0;
  Found := Findings(TFile.ReadAllText(TDLPaths.Repo('INSTALL.md')), PackText, Seen);
  Assert.IsTrue(Seen > 0, 'nothing looked at: the patterns are broken');
  Assert.AreEqual('', Found, sLineBreak + Found);
end;

procedure TDLV270ZipInstallTest.PluginAndGraphvizNameTheSetup;
var
  Text: string;
  Heading: string;
  Section: string;
begin
  Text := TFile.ReadAllText(TDLPaths.Repo('INSTALL.md'));
  for Heading in TArray<string>.Create('## 5\. ', '## 7\. ') do
  begin
    Section := TRegEx.Match(Text, '(?ms)^' + Heading + '.*?(?=^## )').Value;
    Assert.Contains(Section, SETUP_NAME, Heading);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270ZipInstallTest);

end.
