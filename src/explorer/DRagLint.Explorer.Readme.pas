unit DRagLint.Explorer.Readme;

{ drag-lint 2.0 -- Project Explorer: the README that says what the project is. The only part that reads a file beside the index:
  the index holds at most the README in the folder of the project file, and many projects keep theirs further up. }

interface

uses
  DRagLint.Explorer.Types;

type
  /// <summary>What a README says first.</summary>
  TReadmeText = record
    /// <summary>The first heading; '' when there is none.</summary>
    Title: string;
    /// <summary>The first paragraph of prose on one line, shortened at a word; '' when there is none.</summary>
    Text: string;
  end;

/// <summary>Fills the README fields of pModel.Facts from the nearest README.</summary>
/// <param name="pModel">A freshly loaded model that still has its full paths; only the README fields change.</param>
/// <remarks>
/// Looks in the folder of the project file, then in each folder above it up to the version-control root (.git, .hg or .svn).
/// Without such a root only the folder of the project file counts. When that folder is not on this machine, the fields keep
/// what the index gave.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Explorer.BuildExplorerModel (DRagLint.CLI.Explorer.pas)</para>
/// <para>Calls: DRagLint.Explorer.Readme.FoldersFrom, DRagLint.Explorer.Readme.ParseReadme, DRagLint.Explorer.Readme.ReadmeFileText, DRagLint.Explorer.Readme.ReadmeIn, System.SysUtils.ExcludeTrailingPathDelimiter, System.SysUtils.ExtractFileDir</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Explorer.Readme.FoldersFrom"/>
/// <seealso cref="DRagLint.Explorer.Readme.ParseReadme"/>
/// <seealso cref="DRagLint.Explorer.Readme.ReadmeFileText"/>
/// <seealso cref="DRagLint.Explorer.Readme.ReadmeIn"/>
/// <seealso cref="System.SysUtils.ExcludeTrailingPathDelimiter"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure FindReadme(var pModel: TExplorerModel);

/// <summary>The title and the first paragraph of a README.</summary>
/// <param name="pText">The markdown or plain text.</param>
/// <returns>Plain text. Badges, images, quoted notices, code, lists, tables and comments are no paragraph.</returns>
function ParseReadme(const pText: string): TReadmeText;

/// <summary>Reads a text file that people write.</summary>
/// <param name="pFile">The file; it must exist.</param>
/// <returns>Its text as UTF-8, else as Windows-1252: the same result on every machine.</returns>
function ReadmeFileText(const pFile: string): string;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions;

const
  README_NAMES: array[0..3] of string = ('README.md', 'README.markdown', 'README.txt', 'README');
  ROOT_MARKS: array[0..2] of string = ('.git', '.hg', '.svn');
  UP = '../';
  TEXT_CHARS = 600;
  LEAST_WORDS = 3;
  ELLIPSIS = '...';
  WINDOWS_1252 = 1252;

{ one line or paragraph of markdown as plain text }
function Plain(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '!\[[^\]]*\](?:\([^)]*\)|\[[^\]]*\])', '');
  Result:= TRegEx.Replace(Result, '\[([^\]]*)\](?:\([^)]*\)|\[[^\]]*\])', '$1');
  Result:= TRegEx.Replace(Result, '</?[A-Za-z][^>]*>', ' ');
  Result:= TRegEx.Replace(Result, '(?<![\w*])\*([^*\s][^*]*)\*(?![\w*])', '$1');
  Result:= TRegEx.Replace(Result.Replace('**', '').Replace('`', ''), '\s+', ' ').Trim;
end;

function Shortened(const pText: string): string;
begin
  if Length(pText) <= TEXT_CHARS then
    Exit(pText);
  Result:= pText.Substring(0, TEXT_CHARS - Length(ELLIPSIS));
  if Result.LastIndexOf(' ') > 0 then
    Result:= Result.Substring(0, Result.LastIndexOf(' '));
  Result:= Result + ELLIPSIS;
end;

function ParseReadme(const pText: string): TReadmeText;
const
  NO_PROSE = '(?s)\A\x{FEFF}?---\n.*?\n---\n|<!--.*?-->|(?m:^[ \t]*(```|~~~)).*?(?:(?m:^[ \t]*)\1[^\n]*|\z)';
  HTML_HEADING = '(?is)<h[1-6][^>]*>(.*?)</h[1-6]>';
  UNDERLINE = '(?m)^([^\s#>|*+-][^\n]*)\n(?:=+|-{3,})[ \t]*$';
  HEADING = '^ {0,3}#{1,6}\s+(.*?)\s*#*$';
  OTHER_BLOCK = '^(?:>|\||[-*+]\s|\d+[.)]\s|\[[^\]]+\]:|[-*_=]{3,}$| {4}|\t)';
  WORD = '\S*\p{L}\S*';
begin
  Result:= Default(TReadmeText);
  var Text:= TRegEx.Replace(pText.Replace(#13#10, #10).Replace(#13, #10), NO_PROSE, #10);
  Text:= TRegEx.Replace(Text, HTML_HEADING, #10'# $1'#10);
  Text:= TRegEx.Replace(Text, UNDERLINE, '# $1'#10);
  { a block ends at an empty line or a heading; only a block that does not start like a list, a quote or a table is prose }
  var Block:= '';
  var Other:= False;
  for var Line in (Text + #10#10).Split([#10]) do
  begin
    var Head:= TRegEx.Match(Line, HEADING);
    if (Line.Trim = '') or Head.Success then
    begin
      Block:= Plain(Block);
      if not Other and (TRegEx.Matches(Block, WORD).Count >= LEAST_WORDS) then
      begin
        Result.Text:= Shortened(Block);
        Exit;
      end;
      Block:= '';
      Other:= False;
      if Head.Success and (Result.Title = '') then
        Result.Title:= Plain(Head.Groups[1].Value);
      Continue;
    end;
    if Block = '' then
      Other:= TRegEx.IsMatch(Line, OTHER_BLOCK);
    Block:= Block + Line + ' ';
  end;
end;

function ReadmeFileText(const pFile: string): string;
begin
  var Bytes:= TFile.ReadAllBytes(pFile);
  if TEncoding.UTF8.IsBufferValid(Bytes) then
    Exit(TEncoding.UTF8.GetString(Bytes));
  var Ansi:= TMBCSEncoding.Create(WINDOWS_1252);
  try
    Result:= Ansi.GetString(Bytes);
  finally
    Ansi.Free;
  end;
end;

function ReadmeIn(const pFolder: string): string;
begin
  for var Name in README_NAMES do
    if TFile.Exists(TPath.Combine(pFolder, Name)) then
      Exit(Name);
  Result:= '';
end;

function IsVersionRoot(const pFolder: string): Boolean;
begin
  for var Mark in ROOT_MARKS do
  begin
    var Path:= TPath.Combine(pFolder, Mark);
    if TDirectory.Exists(Path) or TFile.Exists(Path) then { .git is a file in a worktree }
      Exit(True);
  end;
  Result:= False;
end;

{ the folders to look in, nearest first }
function FoldersFrom(const pStart: string): TArray<string>;
begin
  Result:= nil;
  var Folder:= pStart;
  repeat
    Result:= Result + [Folder];
    if IsVersionRoot(Folder) then
      Exit;
    var Parent:= ExtractFileDir(Folder);
    if Parent = Folder then
      Break;
    Folder:= Parent;
  until Folder = '';
  SetLength(Result, 1);
end;

procedure FindReadme(var pModel: TExplorerModel);
begin
  var Start:= if pModel.Facts.ProgramUnit = EXPLORER_NONE then ExcludeTrailingPathDelimiter(pModel.Root)
    else ExtractFileDir(pModel.Units[pModel.Facts.ProgramUnit].Path);
  if (Start = '') or not TDirectory.Exists(Start) then
    Exit;
  pModel.Facts.ReadmeFile:= '';
  pModel.Facts.ReadmeTitle:= '';
  pModel.Facts.ReadmeText:= '';
  var Above:= '';
  for var Folder in FoldersFrom(Start) do
  begin
    var Name:= ReadmeIn(Folder);
    if Name <> '' then
    begin
      var Found:= ParseReadme(ReadmeFileText(TPath.Combine(Folder, Name)));
      pModel.Facts.ReadmeFile:= Above + Name;
      pModel.Facts.ReadmeTitle:= Found.Title;
      pModel.Facts.ReadmeText:= Found.Text;
      Exit;
    end;
    Above:= Above + UP;  // dl:ok concat-in-loop@f85f -- REVIEWED 2026-12-20 v200 SELFLINT: one ..\ per folder level walked up, a handful at most
  end;
end;

end.
