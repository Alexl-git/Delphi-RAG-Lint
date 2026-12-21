unit DragLint.Plugin.UnwithSpec;

{ The pure half of the "Remove with Statement" command (2.1 row F11): which with the caret is on, and the
  fields / fixed arguments of the shared refactor dialog (DragLint.Plugin.RefactorDialogModel) for
  `drag-lint unwith`. No VCL and no ToolsAPI here: DLTester links it (area v210f11). The command itself,
  with the caret and the project, is DragLint.Plugin.Cmd.Unwith.

  Scope is carried by the two file fields, not by a separate control: File + Line = the with on that line,
  File alone = every with of the unit, both empty = every with of the project index. }

interface

uses
  DragLint.Plugin.RefactorDialogModel;

/// <summary>Whether a source line holds the keyword `with` (not in a string or a comment, not part of a longer name).</summary>
/// <param name="pText">One line of source text.</param>
/// <returns>True when the line has a `with` statement keyword.</returns>
/// <remarks>A line that starts inside a multi-line block comment is read as code; the engine then reports "nothing to apply".</remarks>
function LineHoldsWith(const pText: string): Boolean;  // dl:ok unused-public-symbol@5d38 -- public for the DLTester twin DLT.V210f11.Unwith (tests\dltester\areas\v210f11)

/// <summary>The fixed arguments of the unwith preview: --db, --project.</summary>
/// <param name="pDb">The project index.</param>
/// <param name="pProject">The active .dproj; Apply needs it for the compile gate (the preview's apply_cmd keeps it).</param>
/// <returns>['--db', pDb, '--project', pProject].</returns>
function UnwithFixedArgs(const pDb, pProject: string): TArray<string>;

/// <summary>The dialog fields of the unwith command: File, Line, Library DB.</summary>
/// <param name="pFile">The unit in the top editor ('' = no editor: the scope is the project).</param>
/// <param name="pCaretLine">The caret's 1-based line.</param>
/// <param name="pCaretLineText">The text of that line.</param>
/// <param name="pLibraryDb">The platform library index ('' = leave --library-db out).</param>
/// <returns>Three fields. Line is prefilled only when the caret line holds a `with` and a file is given.</returns>
function UnwithFields(const pFile: string; pCaretLine: Integer; const pCaretLineText, pLibraryDb: string): TArray<TRefactorField>;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  // string literals, brace and paren-star comments, and a slash-slash tail: none of them can hold the keyword
  NOISE_PATTERN = '''[^'']*''|\{[^}]*\}|\(\*.*?\*\)|//.*$';
  WITH_PATTERN = '(?i)\bwith\b';
  CAPTION_FILE = 'File (empty = whole project)';
  CAPTION_LINE = 'Line of the with (empty = every with in the file)';
  CAPTION_LIBRARY = 'Library index (empty = engine default)';

function LineHoldsWith(const pText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(TRegEx.Replace(pText, NOISE_PATTERN, ' '), WITH_PATTERN);
end;

function UnwithFixedArgs(const pDb, pProject: string): TArray<string>;
begin
  Result:= ['--db', pDb, '--project', pProject];
end;

function UnwithFields(const pFile: string; pCaretLine: Integer; const pCaretLineText, pLibraryDb: string): TArray<TRefactorField>;
begin
  var Line: string:= '';
  if (pFile <> '') and (pCaretLine > 0) and LineHoldsWith(pCaretLineText) then Line:= IntToStr(pCaretLine);
  Result:= [
    TRefactorField.Edit(CAPTION_FILE, '--in', pFile, False),
    TRefactorField.Edit(CAPTION_LINE, '--line', Line, False),
    TRefactorField.Edit(CAPTION_LIBRARY, '--library-db', pLibraryDb, False)];
end;

end.
