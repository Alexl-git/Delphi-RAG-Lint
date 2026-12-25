unit DLT.V270instdoc27.Licences;

/// <summary>Guard: every foreign binary the setup ships is named in installer\licenses\THIRD-PARTY-NOTICES.txt,
/// in a block whose licence texts exist in the same folder.</summary>
/// <remarks>Static. Shipped binaries are dot.exe and *.dll of the Graphviz folder named by
/// installer\Build-Installer.ps1 (it must be there: an unread folder is a failure, not a skip) and every .dll of a
/// [Files] line of drag-lint.iss. A notices block is a "files:" line followed by a "text:" line: file names of the
/// licences folder, or "none:" and the reason. A new DLL has no block and fails. Category v270instdoc27.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Shipped foreign binaries against the notices.</summary>
  [TestFixture]
  [Category('v270instdoc27')]
  TDLV270LicencesTest = class
  public
    /// <summary>Positive control: a DLL without a block and a block without its text are reported.</summary>
    [Test] procedure ControlPlantedDll;
    /// <summary>Every shipped foreign binary has a block and every block has its texts.</summary>
    [Test] procedure EveryShippedBinaryHasALicenceText;
    /// <summary>The zips take the whole licences folder, as the setup does.</summary>
    [Test] procedure ZipsAndSetupTakeTheWholeFolder;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  LICENCE_DIR = 'installer\licenses';

/// <summary>The problems of pNames against the blocks of pNotices, one line each; empty when there are none.</summary>
function Problems(const pNotices: string; const pNames: TArray<string>): string;
var
  Listed: string;
  Name: string;
  Block: TMatch;
  Text: string;
begin
  Result := '';
  Listed := ' ';
  for Block in TRegEx.Matches(pNotices, '(?m)^  files: ([^\r\n]+)\r?\n  text: ([^\r\n]+)') do
  begin
    Listed := Listed + Block.Groups[1].Value.ToLower + ' ';  // dl:ok concat-in-loop@95d8 -- REVIEWED 2026-12-25 failure message of a test, a few lines
    if not Block.Groups[2].Value.StartsWith('none:') then
      for Text in Block.Groups[2].Value.Split([' '], TStringSplitOptions.ExcludeEmpty) do
        if not TFile.Exists(TPath.Combine(TDLPaths.Repo(LICENCE_DIR), Text)) then
          Result := Result + Block.Groups[1].Value + ': no such text ' + Text + sLineBreak;
  end;
  for Name in pNames do
    if not Listed.Contains(' ' + Name.ToLower + ' ') then
      Result := Result + Name + ': no block in the notices' + sLineBreak;  // dl:ok concat-in-loop@fd77 -- REVIEWED 2026-12-25 failure message of a test, a few lines
end;

function Notices: string;
begin
  Result := TFile.ReadAllText(TDLPaths.Repo(LICENCE_DIR + '\THIRD-PARTY-NOTICES.txt'));
end;

/// <summary>The foreign binaries the setup ships.</summary>
function Shipped: TArray<string>;
var
  Folder: string;
  FileName: string;
  Source: TMatch;
begin
  Folder := TRegEx.Match(TFile.ReadAllText(TDLPaths.Repo('installer\Build-Installer.ps1')),
    '\$GraphvizBin\s*=\s*''([^'']+)''').Groups[1].Value;
  Assert.IsTrue(TDirectory.Exists(Folder), 'the Graphviz folder of Build-Installer.ps1 is not there: ' + Folder);
  Result := ['dot.exe'];
  for FileName in TDirectory.GetFiles(Folder, '*.dll') do
    Result := Result + [TPath.GetFileName(FileName)];
  for Source in TRegEx.Matches(TFile.ReadAllText(TDLPaths.Repo('installer\drag-lint.iss')),
    '(?m)^Source:\s*"[^"]*\\([A-Za-z0-9_.+-]+\.dll)"') do
    Result := Result + [Source.Groups[1].Value];
end;

procedure TDLV270LicencesTest.ControlPlantedDll;
begin
  Assert.AreEqual('brandnew.dll: no block in the notices', Trim(Problems(Notices, ['zlib1.dll', 'brandnew.dll'])));
  Assert.AreEqual('a.dll: no such text gone.txt', Trim(Problems('  files: a.dll' + sLineBreak + '  text: gone.txt', ['a.dll'])));
end;

procedure TDLV270LicencesTest.EveryShippedBinaryHasALicenceText;
var
  Names: TArray<string>;
  Found: string;
begin
  Names := Shipped;
  Assert.IsTrue(Length(Names) > 50, 'too few shipped binaries read');
  Found := Trim(Problems(Notices, Names));
  Assert.AreEqual('', Found, sLineBreak + Found);
end;

procedure TDLV270LicencesTest.ZipsAndSetupTakeTheWholeFolder;
begin
  Assert.IsTrue(TFile.ReadAllText(TDLPaths.Repo('installer\drag-lint.iss')).Contains('\installer\licenses\*.txt"'), 'setup');
  Assert.IsTrue(TFile.ReadAllText(TDLPaths.Repo('build\pack-lint-release.ps1')).Contains('"installer\licenses\*.txt"'), 'zips');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270LicencesTest);

end.
