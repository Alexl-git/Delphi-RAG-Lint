unit DRagLint.Explorer.Share;

{ drag-lint 2.0 -- Project Explorer: makes the model safe for a file that leaves the team (--no-source-links). }

interface

uses
  DRagLint.Explorer.Types;

/// <summary>Removes every full path from a freshly loaded model.</summary>
/// <param name="pModel">What LoadExplorerModel returned; Root and all Path fields become '', and a drive or network path inside a
/// summary or the README text becomes '[path]'.</param>
/// <remarks>
/// Runs before the areas, the maps and the tour, so nothing they write can hold a path. RelPath stays: it has no
/// drive letter. A new free-text field of the model must be added here.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Explorer.BuildExplorerModel (DRagLint.CLI.Explorer.pas)</para>
/// <para>Calls: DRagLint.Explorer.Share.WithoutPaths</para>
/// <seealso cref="DRagLint.Explorer.Share.WithoutPaths"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure MakeShareable(var pModel: TExplorerModel);

/// <summary>Replaces the drive and network paths in a text.</summary>
/// <param name="pText">Any text.</param>
/// <returns>The text with '[path]' for each path up to the next blank, quote, bracket or comma; a web address stays.</returns>
function WithoutPaths(const pText: string): string;  // dl:ok unused-public-symbol@96db -- REVIEWED 2026-12-20 v200 SELFLINT: public so the DLTester test DLT.Explframe.Verb can call it; the index covers drag-lint.dproj only, not the test project

implementation

uses
  System.RegularExpressions;

const
  PATH_PATTERN = '(?:(?<![A-Za-z])[A-Za-z]:[\\/]|\\\\[A-Za-z0-9_.$?-]+\\)[^\s"''<>|,;()\[\]]*';
  PATH_TEXT = '[path]';

function WithoutPaths(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, PATH_PATTERN, PATH_TEXT);
end;

procedure MakeShareable(var pModel: TExplorerModel);
begin
  pModel.Root:= '';
  pModel.Facts.ReadmeTitle:= WithoutPaths(pModel.Facts.ReadmeTitle);
  pModel.Facts.ReadmeText:= WithoutPaths(pModel.Facts.ReadmeText);
  for var U:= 0 to High(pModel.Units) do
  begin
    pModel.Units[U].Path:= '';
    pModel.Units[U].Summary.Text:= WithoutPaths(pModel.Units[U].Summary.Text);
    for var C:= 0 to High(pModel.Units[U].Classes) do
      pModel.Units[U].Classes[C].Summary.Text:= WithoutPaths(pModel.Units[U].Classes[C].Summary.Text);
  end;
end;

end.
