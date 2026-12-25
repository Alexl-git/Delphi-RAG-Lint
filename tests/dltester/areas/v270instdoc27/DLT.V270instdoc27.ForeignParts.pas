unit DLT.V270instdoc27.ForeignParts;

/// <summary>Guard: a program, plugin or library named in the code or the docs is either in the setup or in
/// installer\foreign-parts.tsv with the reason it is not (owner 2026-12-24: the setup is complete).</summary>
/// <remarks>Static. Scanned: quoted texts of src\*.pas and *.dpr (featuregen excluded), the .md files of the root
/// and docs\wiki, and the VS Code extension's scripts; a name is a file name ending .exe, .dll, .bpl or .vsix.
/// A name is satisfied by a [Files] "Source:" line of drag-lint.iss or by a row of the list. Parts without a file
/// name (WebView2 Runtime, Firebird client, ...) are rows only: this guard cannot discover them.
/// Category v270instdoc27.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Foreign parts against the setup and the list.</summary>
  [TestFixture]
  [Category('v270instdoc27')]
  TDLV270ForeignPartsTest = class
  public
    /// <summary>Positive control: an unlisted name is reported, a shipped and a listed one are not.</summary>
    [Test] procedure ControlPlantedName;
    /// <summary>Every name in the code and the docs is shipped or listed.</summary>
    [Test] procedure EveryNamedPartIsShippedOrListed;
    /// <summary>Every row has a reason, and a "setup" row's proof is really in the .iss.</summary>
    [Test] procedure ListRowsAreTrue;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths;

const
  NAME_RX = '(?i)(?<![A-Za-z0-9_.*-])[A-Za-z0-9_][A-Za-z0-9_.-]*\.(?:exe|dll|bpl|vsix)\b';
  QUOTED_RX = '''[^''\r\n]*''';

function IssText: string;
begin
  Result := TFile.ReadAllText(TDLPaths.Repo('installer\drag-lint.iss'));
end;

/// <summary>The rows of the list as name, status, proof.</summary>
function ListRows: TArray<TArray<string>>;
var
  Line: string;
begin
  Result := [];
  for Line in TFile.ReadAllLines(TDLPaths.Repo('installer\foreign-parts.tsv')) do
    if (Line <> '') and not Line.StartsWith('#') then
      Result := Result + [Line.Split([#9])];
end;

/// <summary>The names of pText that neither a Source line nor the list covers, sorted, one line each.</summary>
function Unknown(const pText: string): string;
var
  Known: TDictionary<string, Boolean>;
  Found: TStringList;
  Row: TArray<string>;
  Source: TMatch;
  Match: TMatch;
begin
  Known := TDictionary<string, Boolean>.Create;
  Found := TStringList.Create;
  try
    for Source in TRegEx.Matches(IssText, '(?m)^Source:\s*"([^"]+)"') do
      Known.AddOrSetValue(TPath.GetFileName(Source.Groups[1].Value).ToLower, True);
    for Row in ListRows do
      Known.AddOrSetValue(Row[0].ToLower, True);
    Found.Sorted := True;
    Found.Duplicates := dupIgnore;
    for Match in TRegEx.Matches(pText, NAME_RX) do
      if not Known.ContainsKey(Match.Value.ToLower) then
        Found.Add(Match.Value.ToLower);
    Result := Trim(Found.Text);
  finally
    Found.Free;
    Known.Free;
  end;
end;

/// <summary>All scanned text: the quoted texts of the sources, and the docs and scripts whole.</summary>
function ScannedText: string;
var
  Parts: TStringList;
  FileName: string;
  Match: TMatch;
  Quoted: TRegEx;
begin
  Quoted := TRegEx.Create(QUOTED_RX);
  Parts := TStringList.Create;
  try
    for FileName in TDirectory.GetFiles(TDLPaths.Repo('src'), '*.*', TSearchOption.soAllDirectories) do
      if (FileName.EndsWith('.pas', True) or FileName.EndsWith('.dpr', True)) and not FileName.Contains('\featuregen\') then
        for Match in Quoted.Matches(TFile.ReadAllText(FileName)) do
          Parts.Add(Match.Value);
    for FileName in TDirectory.GetFiles(TDLPaths.Repo(''), '*.md', TSearchOption.soTopDirectoryOnly) +
      TDirectory.GetFiles(TDLPaths.Repo('docs\wiki'), '*.md') +
      TDirectory.GetFiles(TDLPaths.Repo('editors\vscode\drag-lint\lib'), '*.js') +
      [TDLPaths.Repo('editors\vscode\drag-lint\extension.js')] do
      if not FileName.EndsWith('CHANGELOG.md', True) then
        Parts.Add(TFile.ReadAllText(FileName));
    Result := Parts.Text;
  finally
    Parts.Free;
  end;
end;

procedure TDLV270ForeignPartsTest.ControlPlantedName;
begin
  Assert.AreEqual('brandnewtool.exe', Unknown('start BrandNewTool.exe, drag-lint.exe and pwsh.exe'));
end;

procedure TDLV270ForeignPartsTest.EveryNamedPartIsShippedOrListed;
var
  Text: string;
  Found: string;
begin
  Text := ScannedText;
  Assert.IsTrue(Text.Contains('drag-lint.exe'), 'nothing scanned');
  Found := Unknown(Text);
  Assert.AreEqual('', Found, sLineBreak + 'neither in the setup nor in installer\foreign-parts.tsv:' + sLineBreak + Found);
end;

procedure TDLV270ForeignPartsTest.ListRowsAreTrue;
var
  Iss: string;
  Row: TArray<string>;
begin
  Iss := IssText;
  Assert.IsTrue(Length(ListRows) > 0, 'the list is empty');
  for Row in ListRows do
  begin
    Assert.AreEqual(3, Integer(Length(Row)), string.Join('|', Row));
    Assert.IsTrue(Trim(Row[2]) <> '', Row[0] + ': no reason');
    if SameText(Row[1], 'setup') then
      Assert.IsTrue(Iss.Contains(Row[2]), Row[0] + ': not in drag-lint.iss: ' + Row[2]);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270ForeignPartsTest);

end.
