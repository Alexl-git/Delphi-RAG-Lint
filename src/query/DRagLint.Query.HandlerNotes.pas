unit DRagLint.Query.HandlerNotes;

/// <summary>Handler notes (1.69 FPORM-B, owner ruling 2026-12-14): the optional 1-2 line notes a form
/// class keeps for its event handlers, in one comment block right above the first visibility section
/// that follows the published part of the class, or right above the class's `end;`.</summary>
/// <remarks>
/// The owner's words: "exempt them [published form event handlers from missing-doc], but there might be
/// an option to add some comment section where we could keep one-two line comments about those. Say a
/// section on top of the first section that comes right after published." missing-doc no longer asks for
/// a doc comment on those handlers (DRagLint.Lint.DocRules); this unit reads the notes so a doc reader
/// (MCP get_symbol_doc) can still show one. Recognised form (the exact text is the lane's proposal):
/// <code>
///   TfrmMain = class(TForm)
///     btnOK: TButton;
///     procedure btnOKClick(Sender: TObject);
///     procedure FormCreate(Sender: TObject);
///     // Handler notes:
///     // btnOKClick: closes the dialog and saves the grid
///     // FormCreate: loads the saved layout;
///     //   falls back to the default layout when none is saved
///   private
/// </code>
/// The block is the run of plain `//` lines (not `///`) directly above the first `private`,
/// `protected`, `public`, `strict private` or `strict protected` line of the class (an explicit
/// `published` line is passed over), or -- owner ruling 2026-12-15, so a class with no later section can
/// carry one -- directly above the class's own `end;` line. The block above the visibility keyword is
/// read first; the one above `end;` answers when that names no such handler. A line `// Name: text` starts the note of handler Name; a line
/// whose text after `//` starts with two or more blanks continues the note before it (one continuation
/// line: a note is at most two lines). Any other line (the optional `// Handler notes:` header) ends
/// the note before it. Read at query time from the source file: nothing is indexed, so no re-parse.
/// Pure text; never raises on a missing or unreadable file (the answer is then '').
/// </remarks>

interface

uses
  System.Classes,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model;

type
  /// <summary>Reads handler notes (see the unit remarks for the block's form).</summary>
  THandlerNotes = class
  public
    /// <summary>The note of one handler from the lines of a source file: the notes block above the first
    /// non-published visibility keyword of the class, else the one directly above the class's `end;`.</summary>
    /// <param name="ALines">The whole source file, one line per item; nil yields ''.</param>
    /// <param name="AClassStartLine">1-based line of the class header (`TX = class(...)`).</param>
    /// <param name="AClassEndLine">1-based line of the class's `end;`; lines past it are never read.</param>
    /// <param name="AHandler">The handler name, compared without case.</param>
    /// <returns>The note text, its two lines joined by one blank; '' when the class has no notes
    /// block or the block names no such handler.</returns>
    class function NoteFromLines(const ALines: TStrings; AClassStartLine, AClassEndLine: Integer;
      const AHandler: string): string;
    /// <summary>The note of a method symbol, read from its class's source file.</summary>
    /// <param name="AStore">The store that holds ASym; nil yields ''.</param>
    /// <param name="ASym">A method (its ParentId names the class).</param>
    /// <returns>The note, or '' (no class, no file, no block, no line for this name).</returns>
    /// <remarks>
    /// Reads the file each call; meant for single-symbol readers (get_symbol_doc), not for a
    /// whole-store sweep.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
    /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllText/2, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Query.HandlerNotes.THandlerNotes.NoteFromLines, System.Classes.TStringList.Create/0, System.Classes.TStrings.SetTextStr, System.SysUtils.FileExists, System.SysUtils.TEncoding.GetANSI</para>
    /// <para>Returns: ''; NoteFromLines(Lines, Cls.StartLine, Cls.EndLine, ASym.Name)</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.Query.HandlerNotes.THandlerNotes.NoteFromLines"/>
    /// <seealso cref="System.Classes.TStringList.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function NoteFor(const AStore: ISymbolStore; const ASym: TSymbol): string;
  end;

implementation

uses
  DRagLint.Core.Encoding,
  System.SysUtils;

const
  MAX_NOTE_LINES = 2;          { the owner's "one-two line comments" }
  CONTINUATION_INDENT = '  ';  { `//   more text`: two or more blanks after the slashes }

/// <summary>True when a trimmed, comment-stripped line is a visibility keyword that ends the
/// published part (anything but `published`).</summary>
function IsNonPublishedVisibility(const ALine: string): Boolean;
var
  T: string ;
  P: Integer;
begin
  T:= ALine;
  P:= Pos('//', T);
  if P > 0 then T:= Copy(T, 1, P - 1);
  P:= Pos('{', T);
  if P > 0 then T:= Copy(T, 1, P - 1);
  T:= LowerCase(Trim(T));
  Result:= (T = 'private') or (T = 'protected') or (T = 'public') or (T = 'strict private') or (T = 'strict protected');
end;

/// <summary>Splits `Name: text`; False when the text does not start with an identifier and a colon.</summary>
function SplitNoteHead(const AText: string; out AName, ARest: string): Boolean;
var
  I: Integer;
begin
  Result:= False;
  AName := '';
  ARest := '';
  if (AText = '') or not CharInSet(AText[1], ['A'..'Z', 'a'..'z', '_']) then Exit;
  I:= 2;
  while (I <= Length(AText)) and CharInSet(AText[I], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do Inc(I);
  AName:= Copy(AText, 1, I - 1);
  while (I <= Length(AText)) and (AText[I] = ' ') do Inc(I);
  if (I > Length(AText)) or (AText[I] <> ':') then Exit;
  ARest := Trim(Copy(AText, I + 1, MaxInt));
  Result:= True;
end;

/// <summary>True when a trimmed, comment-stripped line is the `end` that closes a class.</summary>
function IsClassEnd(const ALine: string): Boolean;
var
  T: string ;
  P: Integer;
begin
  T:= ALine;
  P:= Pos('//', T);
  if P > 0 then T:= Copy(T, 1, P - 1);
  T:= LowerCase(Trim(T));
  Result:= (T = 'end;') or (T = 'end');
end;

/// <summary>The note of AHandler in the run of plain `//` lines directly above line AKeyLine; lines at or
/// above AFloor are never read. '' when the run names no such handler.</summary>
function NoteInBlockAbove(const ALines: TStrings; AFloor, AKeyLine: Integer; const AHandler: string): string;
var
  First   : Integer;
  I       : Integer;
  T       : string ;
  Body    : string ;
  Name    : string ;
  Rest    : string ;
  InNote  : Boolean;
  NoteLines: Integer;
begin
  Result:= '';
  First:= AKeyLine;
  while First - 1 > AFloor do
  begin
    T:= TrimLeft(ALines[First - 2]);
    if (not T.StartsWith('//')) or T.StartsWith('///') then Break;
    Dec(First);
  end;
  InNote   := False;
  NoteLines:= 0;
  for I:= First to AKeyLine - 1 do
  begin
    Body:= Copy(TrimLeft(ALines[I - 1]), Length('//') + 1, MaxInt);
    if InNote and Body.StartsWith(CONTINUATION_INDENT) and (Trim(Body) <> '') then
    begin
      if NoteLines < MAX_NOTE_LINES then
      begin
        Result:= Result + ' ' + Trim(Body);
        Inc(NoteLines);
      end;
      Continue;
    end;
    if InNote then Exit;
    if SplitNoteHead(Trim(Body), Name, Rest) and SameText(Name, AHandler) and (Rest <> '') then
    begin
      Result   := Rest;
      InNote   := True;
      NoteLines:= 1;
    end;
  end;
end;

class function THandlerNotes.NoteFromLines(const ALines: TStrings; AClassStartLine, AClassEndLine: Integer;
  const AHandler: string): string;
var
  KeyLine: Integer;
  I      : Integer;
begin
  Result:= '';
  if (ALines = nil) or (ALines.Count = 0) or (AHandler = '') or (AClassStartLine <= 0) then Exit;
  if (AClassEndLine <= 0) or (AClassEndLine > ALines.Count) then AClassEndLine:= ALines.Count;
  KeyLine:= 0;
  for I:= AClassStartLine + 1 to AClassEndLine - 1 do
    if IsNonPublishedVisibility(ALines[I - 1]) then
    begin
      KeyLine:= I;
      Break;
    end;
  if KeyLine > 0 then
    Result:= NoteInBlockAbove(ALines, AClassStartLine, KeyLine, AHandler);
  { owner ruling 2026-12-15: the block may also sit right above the class's `end;` }
  if (Result = '') and IsClassEnd(ALines[AClassEndLine - 1]) then
    Result:= NoteInBlockAbove(ALines, if KeyLine > 0 then KeyLine else AClassStartLine, AClassEndLine, AHandler);
end;

class function THandlerNotes.NoteFor(const AStore: ISymbolStore; const ASym: TSymbol): string;
var
  Cls  : TSymbol    ;
  Path : string     ;
  Lines: TStringList;
begin
  Result:= '';
  if (AStore = nil) or (ASym.ParentId <= 0) then Exit;
  Cls:= AStore.GetSymbolById(ASym.ParentId);
  if Cls.Id <= 0 then Exit;
  Path:= AStore.GetFilePath(Cls.FileId);
  if (Path = '') or not FileExists(Path) then Exit;
  Lines:= TStringList.Create;
  try
    try
      Lines.Text:= TSourceFile.ReadAllText(Path, TSourcePage.Machine);  { .pas sources are 7-bit ANSI; a BOM still wins }
    except  // dl:ok bare-except@8f3b, try-except-swallowed@8f3b --REVIEWED 2026-12-14 FPORM-B: tolerant reader by contract; an unreadable file has no notes (the answer is '', never an error)
      Exit;
    end;
    Result:= NoteFromLines(Lines, Cls.StartLine, Cls.EndLine, ASym.Name);
  finally
    Lines.Free;
  end;
end;

end.
