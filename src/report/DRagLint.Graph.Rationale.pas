unit DRagLint.Graph.Rationale;

{ drag-lint 2.2 (G15) -- rationale notes in the graph: the comments that say WHY (NOTE, WHY, HACK ...) or what is open
  (TODO, FIXME, BUG), read from the comment rows the index already stores (comment_facts) and drawn as note nodes next to
  the code they explain. Nothing is extracted or stored here; the index is only read.

  A comment row is a note when its FIRST word (after the delimiter, blanks and the DocInsight tags summary / remarks /
  para) is one of RATIONALE_MARKERS, written in ALL CAPITALS or followed by ':' or '(', and at least 3 characters of text
  follow it. Secret-looking tokens in the text are masked by default; a comment that holds DL:UNMASK keeps its text.
  Design: docs\superpowers\specs\2026-12-21-graph-rationale-nodes-design.md; user page docs\wiki\Graph-Rationale-Nodes.md. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  FireDAC.Comp.Client;

type
  /// <summary>One rationale note: one comment row of the index.</summary>
  TRationaleNote = record
    /// <summary>files.id of the file the comment lies in.</summary>
    FileId: Int64;
    /// <summary>files.path as indexed.</summary>
    Path: string;
    /// <summary>The file's base name without extension: the unit node of the dot, mermaid, json and html graphs.</summary>
    UnitName: string;
    /// <summary>First line of the comment (1-based).</summary>
    Line: Integer;
    /// <summary>Last line of the comment.</summary>
    EndLine: Integer;
    /// <summary>The marker in capitals: NOTE, WHY, TODO ...</summary>
    Marker: string;
    /// <summary>'rationale' (NOTE WHY RATIONALE IMPORTANT HACK WARNING) or 'work' (TODO FIXME BUG).</summary>
    MarkerClass: string;
    /// <summary>The comment from the marker on, white space collapsed, at most 600 characters, secrets masked unless asked.</summary>
    Text: string;
    /// <summary>comment_facts.anchor_kind: next-declaration, end-of-line, statement or block.</summary>
    AnchorKind: string;
    /// <summary>symbols.id the comment is anchored to; 0 = none (a block comment: the unit).</summary>
    AnchorSymbol: Int64;
    /// <summary>Qualified name of the anchor symbol; '' = none.</summary>
    AnchorQName: string;
  end;

  /// <summary>Every note of an index, in file and line order.</summary>
  TRationaleNotes = TArray<TRationaleNote>;

/// <summary>Tests one comment against the marker rule.</summary>
/// <param name="pComment">The comment as comment_facts stores it, delimiters included.</param>
/// <param name="pMarker">The marker in capitals; '' when the result is False.</param>
/// <param name="pText">The note text from the marker on, delimiters and closer removed, white space collapsed, at most 600
/// characters, NOT yet masked.</param>
/// <returns>True when the comment is a note. A comment with a review marker (dl:ok, dl:bk), one inside an autodoc block,
/// and a TODO written by a tool (-oYADF, -cMM) are never notes.</returns>
function RationaleMarker(const pComment: string; out pMarker, pText: string): Boolean;

/// <summary>Replaces secret-looking tokens by ***.</summary>
/// <param name="pText">Note text.</param>
/// <returns>The text with the value of password / secret / token / key / credential assignments, the password of a URL, well
/// known token shapes (AWS, GitHub, Slack, OpenAI-style keys, JWT) and long hex strings masked.</returns>
function MaskSecrets(const pText: string): string;

/// <summary>Reads every note of an index.</summary>
/// <param name="pConn">An open read-only connection.</param>
/// <param name="pMask">True masks secret-looking tokens (the default of the verb); a comment holding DL:UNMASK is kept as written.</param>
/// <returns>The notes; empty when the index has no comment rows.</returns>
function LoadRationaleNotes(pConn: TFDConnection; pMask: Boolean): TRationaleNotes;

/// <summary>The JSON members of the drag-lint.graph/1 document: rationale_nodes and rationale_edges.</summary>
/// <param name="pNotes">The notes.</param>
/// <param name="pUnits">The unit names the graph draws; a note of any other unit is left out.</param>
/// <returns>Two members without a leading comma; '' when no note is left.</returns>
function RationaleJson(const pNotes: TRationaleNotes; pUnits: TDictionary<string, Boolean>): string;

/// <summary>The notes as an HTML list with a "Show rationale" check box (pure CSS).</summary>
/// <param name="pNotes">The notes.</param>
/// <param name="pUnits">The unit names the graph draws.</param>
/// <returns>HTML; '' when no note is left.</returns>
function RationaleHtml(const pNotes: TRationaleNotes; pUnits: TDictionary<string, Boolean>): string;

/// <summary>The notes as Mermaid lines: a note node and a dotted link to its unit.</summary>
/// <param name="pNotes">The notes.</param>
/// <param name="pUnits">The unit names the graph draws, already made Mermaid ids.</param>
/// <returns>One string per line, without a line end.</returns>
function RationaleMermaid(const pNotes: TRationaleNotes; pUnits: TDictionary<string, Boolean>): TArray<string>;

implementation

uses
  System.Classes,
  System.Character,
  System.StrUtils,
  System.RegularExpressions,
  System.NetEncoding,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DRagLint.Core.Model;

const
  RATIONALE_MARKERS: array[0..8] of string = ('NOTE', 'WHY', 'RATIONALE', 'IMPORTANT', 'HACK', 'WARNING', 'TODO', 'FIXME', 'BUG');
  WORK_MARKERS: array[0..2] of string = ('TODO', 'FIXME', 'BUG');
  TEXT_MAX = 600;
  ELLIPSIS = '...';
  MIN_TEXT = 3;
  UNMASK_TOKEN = 'DL:UNMASK';
  MASK = '***';
  DOC_TAGS: array[0..2] of string = ('<summary>', '<remarks>', '<para>');
  SKIP_TEXT: array[0..2] of string = ('dl:ok', 'dl:bk', 'drag-lint:auto');
  LAST_ASCII = #126;
  CLASS_RATIONALE = 'rationale';
  CLASS_WORK = 'work';
  { a marker word in any case, so a row is read only when it can hold one }
  NOTES_SQL = 'SELECT c.file_id, f.path, c.line, c.end_line, c.text, c.anchor_kind, COALESCE(c.anchor_symbol_id, 0), ' +
    'COALESCE(s.qualified_name, '''') FROM comment_facts c JOIN files f ON f.id = c.file_id ' +
    'LEFT JOIN symbols s ON s.id = c.anchor_symbol_id WHERE c.text LIKE ''%note%'' OR c.text LIKE ''%why%'' ' +
    'OR c.text LIKE ''%rationale%'' OR c.text LIKE ''%important%'' OR c.text LIKE ''%hack%'' OR c.text LIKE ''%warning%'' ' +
    'OR c.text LIKE ''%todo%'' OR c.text LIKE ''%fixme%'' OR c.text LIKE ''%bug%'' ' +
    'ORDER BY f.path COLLATE NOCASE, f.path, c.line, c.ordinal';
  HAS_FACTS_SQL = 'SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = ''comment_facts''';

var
  GSecretValue: TRegEx;
  GUrlPassword: TRegEx;
  GTokenShape: TRegEx;
  GLongHex: TRegEx;
  GStub: TRegEx;
  GMasksReady: Boolean;

procedure PrepareMasks;
begin
  if GMasksReady then Exit;
  GSecretValue:= TRegEx.Create('(pass(?:word|wd)?|pwd|secret|token|api[_-]?key|auth(?:orization)?|credentials?|private[_-]?key|' +
    'access[_-]?key)(\s*[=:]\s*)("[^"]*"|''[^'']*''|[^\s;,]+)', [roIgnoreCase]);
  GUrlPassword:= TRegEx.Create('(://[^/\s:@]+:)[^/\s@]+@');
  GTokenShape:= TRegEx.Create('\b(?:AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{20,}|sk-[A-Za-z0-9_-]{16,}|xox[abprs]-[A-Za-z0-9-]{10,}|' +
    'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{5,}(?:\.[A-Za-z0-9_-]*)?)');
  GLongHex:= TRegEx.Create('\b[0-9A-Fa-f]{32,}\b');
  GStub:= TRegEx.Create('-o\s*YADF\b|-c\s*MM\b', [roIgnoreCase]);
  GMasksReady:= True;
end;

function MaskSecrets(const pText: string): string;
begin
  PrepareMasks;
  Result:= GSecretValue.Replace(pText, '$1$2' + MASK);
  Result:= GUrlPassword.Replace(Result, '$1' + MASK + '@');
  Result:= GTokenShape.Replace(Result, MASK);
  Result:= GLongHex.Replace(Result, MASK);
end;

{ White space collapsed to single blanks. }
function Collapsed(const pText: string): string;
begin
  Result:= string.Join(' ', pText.Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty));
end;

function RationaleMarker(const pComment: string; out pMarker, pText: string): Boolean;
begin
  Result:= False;
  pMarker:= '';
  pText:= '';
  PrepareMasks;
  var N: Integer:= Length(pComment);
  var I: Integer;
  if pComment.StartsWith('//') or pComment.StartsWith('(*') then I:= Length('//') + 1
  else if pComment.StartsWith('{') then I:= Length('{') + 1
  else Exit;
  var Closer: Integer:= 0;
  if pComment.StartsWith('{') and pComment.EndsWith('}') then Closer:= 1
  else if pComment.StartsWith('(*') and pComment.EndsWith('*)') then Closer:= 2;
  while (I <= N) and CharInSet(pComment[I], ['/', '*', '!']) do Inc(I);
  var Again: Boolean:= True;
  while Again do
  begin
    Again:= False;
    while (I <= N) and CharInSet(pComment[I], [' ', #9]) do Inc(I);
    for var Tag: string in DOC_TAGS do
      if SameText(Copy(pComment, I, Length(Tag)), Tag) then
      begin
        Inc(I, Length(Tag));
        Again:= True;
      end;
  end;
  var J: Integer:= I;
  while (J <= N) and pComment[J].IsLetter do Inc(J);
  var Word: string:= Copy(pComment, I, J - I);
  var At: Integer:= -1;
  for var k: Integer:= 0 to High(RATIONALE_MARKERS) do
    if SameText(Word, RATIONALE_MARKERS[k]) then At:= k;
  if At < 0 then Exit;
  { prose such as "Note that ..." is no marker: capitals, or a colon / parenthesis right after the word }
  if not ((Word = UpperCase(Word)) or ((J <= N) and CharInSet(pComment[J], [':', '(']))) then Exit;
  var Body: string:= Collapsed(Copy(pComment, I, N - I + 1 - Closer));
  var Rest: string:= Trim(Copy(pComment, J, N - J + 1 - Closer));
  if Rest.StartsWith('(') then
  begin
    var Close: Integer:= Rest.IndexOf(')');
    if Close >= 0 then Rest:= Trim(Rest.Substring(Close + 1));
  end;
  if Rest.StartsWith(':') then Rest:= Trim(Rest.Substring(1));
  if Length(Collapsed(Rest)) < MIN_TEXT then Exit;
  for var Skip: string in SKIP_TEXT do
    if ContainsText(pComment, Skip) then Exit;
  if GStub.IsMatch(Body) then Exit;
  if Length(Body) > TEXT_MAX then Body:= Copy(Body, 1, TEXT_MAX - Length(ELLIPSIS)) + ELLIPSIS;
  pMarker:= UpperCase(Word);
  pText:= Body;
  Result:= True;
end;

function LoadRationaleNotes(pConn: TFDConnection; pMask: Boolean): TRationaleNotes;
begin
  Result:= nil;
  var Query: TFDQuery:= TFDQuery.Create(nil);
  var List: TList<TRationaleNote>:= TList<TRationaleNote>.Create;
  try
    Query.Connection:= pConn;
    Query.Open(HAS_FACTS_SQL);
    var Has: Boolean:= not Query.Eof;
    Query.Close;
    if not Has then Exit;
    Query.FetchOptions.Unidirectional:= True;
    Query.Open(NOTES_SQL);
    while not Query.Eof do
    begin
      var Marker, Text: string;
      if RationaleMarker(Query.Fields[4].AsString, Marker, Text) then
      begin
        var Note: TRationaleNote:= Default(TRationaleNote);
        Note.FileId:= Query.Fields[0].AsLargeInt;
        Note.Path:= Query.Fields[1].AsString;
        Note.UnitName:= ChangeFileExt(ExtractFileName(Note.Path), '');
        Note.Line:= Query.Fields[2].AsInteger;
        Note.EndLine:= Query.Fields[3].AsInteger;
        Note.Marker:= Marker;
        Note.MarkerClass:= if MatchStr(Marker, WORK_MARKERS) then CLASS_WORK else CLASS_RATIONALE;
        var Unmasked: Boolean:= ContainsText(Text, UNMASK_TOKEN);
        if Unmasked then Text:= Collapsed(ReplaceText(Text, UNMASK_TOKEN, ''))
        else if pMask then Text:= MaskSecrets(Text);
        Note.Text:= Text;
        Note.AnchorKind:= Query.Fields[5].AsString;
        Note.AnchorSymbol:= Query.Fields[6].AsLargeInt;
        Note.AnchorQName:= Query.Fields[7].AsString;
        List.Add(Note);
      end;
      Query.Next;
    end;
    Result:= List.ToArray;
  finally
    List.Free;
    Query.Free;
  end;
end;

{ pText as an ASCII JSON string. }
function Quoted(const pText: string): string;
begin
  var Escaped: string:= JsonEscape(pText);
  Result:= '"';
  var Start: Integer:= 1;
  for var i: Integer:= 1 to Length(Escaped) do
    if Escaped[i] > LAST_ASCII then
    begin
      Result:= Result + Copy(Escaped, Start, i - Start) + Format('\u%.4x', [Ord(Escaped[i])]);
      Start:= i + 1;
    end;
  Result:= Result + Copy(Escaped, Start, MaxInt) + '"';
end;

function NoteId(const pNote: TRationaleNote): string;
begin
  Result:= Format('%s:rationale:L%d', [pNote.UnitName, pNote.Line]);
end;

function RationaleJson(const pNotes: TRationaleNotes; pUnits: TDictionary<string, Boolean>): string;
begin
  var Nodes, Edges: TArray<string>;
  for var Note: TRationaleNote in pNotes do
  begin
    if not pUnits.ContainsKey(Note.UnitName) then Continue;
    Nodes:= Nodes + [Format('{"id":%s,"file":%s,"line":%d,"end_line":%d,"marker":"%s","class":"%s","text":%s,"anchor":"%s"}',
      [Quoted(NoteId(Note)), Quoted(Note.Path), Note.Line, Note.EndLine, Note.Marker, Note.MarkerClass, Quoted(Note.Text), Note.AnchorKind])];
    Edges:= Edges + [Format('{"from":%s,"to":%s,"anchor":%s}', [Quoted(NoteId(Note)), Quoted(Note.UnitName), Quoted(Note.AnchorQName)])];
  end;
  if Nodes = nil then Exit('');
  Result:= '"rationale_nodes":[' + string.Join(',', Nodes) + '],"rationale_edges":[' + string.Join(',', Edges) + ']';
end;

function RationaleHtml(const pNotes: TRationaleNotes; pUnits: TDictionary<string, Boolean>): string;
begin
  var Items: string:= '';
  for var Note: TRationaleNote in pNotes do
    if pUnits.ContainsKey(Note.UnitName) then
      Items:= Items + Format('<li class="note"><b>%s</b> %s <i>(%s line %d)</i></li>', [Note.Marker,
        TNetEncoding.HTML.Encode(Note.Text), TNetEncoding.HTML.Encode(Note.UnitName), Note.Line]) + sLineBreak;
  if Items = '' then Exit('');
  Result:= '<style>#show-rationale:not(:checked) ~ ul.rationale{display:none}ul.rationale li.note{background:#fff8c4;list-style:none;margin:2px 0}</style>' +
    sLineBreak + '<p><input type="checkbox" id="show-rationale" checked> <label for="show-rationale">Show rationale</label> ' +
    '(note box = a NOTE / WHY / HACK / TODO comment of the unit named beside it)</p>' + sLineBreak +
    '<ul class="rationale">' + sLineBreak + Items + '</ul>' + sLineBreak;
end;

{ A unit name as a Mermaid id: letters, digits and '_' only, not starting with a digit (the rule of the edges). }
function MermaidId(const pName: string): string;
begin
  Result:= '';
  for var Ch: Char in pName do
    Result:= if CharInSet(Ch, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then Result + Ch else Result + '_';
  if (Result = '') or CharInSet(Result[1], ['0'..'9']) then Result:= '_' + Result;
end;

function RationaleMermaid(const pNotes: TRationaleNotes; pUnits: TDictionary<string, Boolean>): TArray<string>;
begin
  Result:= nil;
  var Number: Integer:= 0;
  for var Note: TRationaleNote in pNotes do
  begin
    if not pUnits.ContainsKey(Note.UnitName) then Continue;
    Inc(Number);
    var Caption: string:= Note.Text.Replace('"', '''').Replace('<', '(').Replace('>', ')');
    Result:= Result + [Format('  note%d["%s"]', [Number, Caption]), Format('  note%d -.- %s', [Number, MermaidId(Note.UnitName)])];
  end;
end;

end.
