unit DRagLint.Graph.DocLinks;

{ drag-lint 2.1 (R01) -- `graph --with-docs <dir|file|glob>`: Markdown and plain-text documents that the index never saw,
  read at export time and linked to the units and symbols they name. Nothing is stored; the index is only read.

  A mention is a backticked identifier or dotted chain, or a dotted chain in prose. A mention links only when the index
  names exactly one entity (one qualified name in one file): an exact qualified name is `certain`, a backticked bare or
  partly qualified name is `inferred`. A backticked name with several candidates is dropped and counted, one with none
  is counted as unknown; nothing is guessed. A prose chain that is not an exact qualified name is ignored.
  2.2 (GRAPHDOCS3): .sql, .ini and .json files are read too, and a bare identifier in them links when the index declares
  exactly one entity of that name (the words of such a file carry no backticks; an ambiguous or unknown word is not counted).
  A .pdf is one document node, file name and /Title only; its text is never read.
  Design: docs\superpowers\specs\2026-12-21-graph-doc-links-design.md. }

interface

uses
  System.SysUtils, // dl:unit System.SysUtils accepted -- PathDelim is the path-separator const that travels with the file-name routines this unit calls
  System.Generics.Collections,
  FireDAC.Comp.Client;

type
  /// <summary>Raised when --with-docs names nothing that exists.</summary>
  EDocLinks = class(Exception);

  /// <summary>How sure a document link is.</summary>
  TDocLinkConfidence = (dcInferred, dcCertain);

  /// <summary>One document or one of its sections.</summary>
  TDocNode = record
    /// <summary>Path relative to the --with-docs base, with '/'.</summary>
    Path: string;
    /// <summary>The file as read, absolute.</summary>
    FullPath: string;
    /// <summary>'document' or 'section'.</summary>
    Kind: string;
    /// <summary>The heading text; the file name for a document.</summary>
    Title: string;
    /// <summary>1-based line of the heading; 0 for a document.</summary>
    Line: Integer;
    /// <summary>The document a section belongs to (index into Nodes); -1 for a document.</summary>
    Parent: Integer;
  end;

  /// <summary>One name written in a document line.</summary>
  TDocName = record
    /// <summary>The identifier or dotted chain as written, without a trailing () or ;.</summary>
    Name: string;
    /// <summary>True when it stood in backticks.</summary>
    Backticked: Boolean;
    /// <summary>True for a bare word of a .sql, .ini or .json file: it links on a unique match and is never counted as
    /// dropped or unknown.</summary>
    Plain: Boolean;
  end;

  /// <summary>One document node -> one indexed entity.</summary>
  TDocLink = record
    /// <summary>Index into Nodes.</summary>
    FromNode: Integer;
    /// <summary>The name as first written.</summary>
    Name: string;
    /// <summary>Line of the first mention.</summary>
    Line: Integer;
    /// <summary>Number of mentions of this entity in this node.</summary>
    Weight: Integer;
    /// <summary>dcCertain = exact qualified name; dcInferred = the only match of a bare or partial name.</summary>
    Confidence: TDocLinkConfidence;
    /// <summary>symbols.id of the target (its first declaration).</summary>
    SymbolId: Int64;
    /// <summary>files.id of the declaring file.</summary>
    FileId: Int64;
    /// <summary>The target's qualified name.</summary>
    QName: string;
    /// <summary>The target's symbol kind.</summary>
    Kind: string;
    /// <summary>files.path of the declaring file, as indexed.</summary>
    TargetPath: string;
  end;

  /// <summary>The documents of one --with-docs argument, their mentions and, after Resolve, their links.</summary>
  /// <remarks>Not thread-safe. Call AddText or Scan, then Resolve once, then read. Same files and same index give the
  /// same nodes, links and JSON text.</remarks>
  TDocLinks = class  // dl:ok high-response@2a51 -- one job: scan, match, write; the response set is the RTL / FireDAC calls of that one pipeline
  strict private
    type
      TMention = record
        Node: Integer;
        Line: Integer;
        Name: TDocName;
      end;
      TOutcome = record
        Found: Boolean;
        Ambiguous: Boolean;
        Link: TDocLink;
      end;
    var
      FNodes: TList<TDocNode>;
      FMentions: TList<TMention>;
      FLinks: TList<TDocLink>;
      FDroppedNames: TList<string>;
      FDocuments: Integer;
      FDropped: Integer;
      FUnknown: Integer;
      FSkipped: Integer;
    class function Lookup(pQuery: TFDQuery; const pName: TDocName): TOutcome; static;
    procedure AddLink(const pMention: TMention; const pOutcome: TOutcome; pAt: TDictionary<string, Integer>);
  public
    /// <summary>Constructor: creates an empty set.</summary>
    constructor Create;
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>Reads the documents pSpec names.</summary>
    /// <param name="pSpec">A folder (searched with its subfolders), one file, or a folder\mask glob (the mask is
    /// applied in the folder and its subfolders).</param>
    /// <exception cref="EDocLinks">Raised when pSpec is neither an existing file, folder nor a glob in one.</exception>
    /// <remarks>Only .md, .markdown, .txt, .sql, .ini, .json and .pdf are read; any other file, one over MAX_DOC_BYTES and
    /// a text file holding a NUL byte is counted in Skipped. A .pdf becomes one document node (file name, /Title when it
    /// has a plain one) and nothing else. Files are read in path order.</remarks>
    procedure Scan(const pSpec: string);
    /// <summary>Adds one document from its text.</summary>
    /// <param name="pPath">Path shown in the output (relative, '/').</param>
    /// <param name="pFullPath">The file as read.</param>
    /// <param name="pText">The document text; Markdown headings make sections unless pPath ends in .txt.</param>
    procedure AddText(const pPath, pFullPath, pText: string);
    /// <summary>Adds one document that has no readable text: a node with a title and no mentions.</summary>
    /// <param name="pPath">Path shown in the output (relative, '/').</param>
    /// <param name="pFullPath">The file as read.</param>
    /// <param name="pTitle">The title shown; the file name when empty.</param>
    procedure AddTitleOnly(const pPath, pFullPath, pTitle: string);  // dl:ok grouped-declaration@31a1, member-could-be-private@31a1 -- REVIEWED 2026-12-21: parameter group of one type is the unit style; splitting adds noise
    /// <summary>The text of the document layer of graph --format html.</summary>
    /// <returns>One section with every document, section and link as a list, or '' when no document was read.</returns>
    function HtmlLayer: string;
    /// <summary>Matches every mention against the index.</summary>
    /// <param name="pDbPath">An existing drag-lint index; opened read-only.</param>
    /// <remarks>Fills Links, Dropped, Unknown and DroppedNames. Call once.</remarks>
    procedure Resolve(const pDbPath: string);
    /// <summary>The JSON members for a drag-lint.graph/1 object.</summary>
    /// <returns>'"doc_nodes":[..],"doc_links":[..],"doc_counts":{..},"doc_dropped":[..]', no braces, no leading comma.</returns>
    function GraphJson: string;
    /// <summary>The counts as one JSON object for a graph header.</summary>
    /// <returns>'{"documents":n,"sections":n,"links":n,"dropped_ambiguous":n,"unknown":n,"skipped_files":n}'.</returns>
    function CountsJson: string;
    /// <summary>One line for stderr, without a line end.</summary>
    /// <returns>The counts in words.</returns>
    function Summary: string;
    /// <summary>Documents and sections in file order.</summary>
    property Nodes: TList<TDocNode> read FNodes;
    /// <summary>The links, in the order of their first mention.</summary>
    property Links: TList<TDocLink> read FLinks;
    /// <summary>Backticked mentions with more than one candidate.</summary>
    property Dropped: Integer read FDropped;
    /// <summary>Backticked mentions the index does not declare.</summary>
    property Unknown: Integer read FUnknown;
    /// <summary>Files not read (extension, size, binary).</summary>
    property Skipped: Integer read FSkipped;
  end;

const
  /// <summary>A document larger than this is not read.</summary>
  MAX_DOC_BYTES = 4 * 1024 * 1024;

/// <summary>The names one document line mentions.</summary>
/// <param name="pLine">One line of text.</param>
/// <returns>Backticked identifiers and dotted chains (Backticked = True), then dotted chains outside the backticks
/// (Backticked = False), each in order of appearance. A backticked span that is not an identifier or a dotted chain
/// (code, an expression) gives nothing.</returns>
function DocNames(const pLine: string): TArray<TDocName>;  // dl:ok unused-public-symbol@56fd -- public for the white-box test area v210doclinks (NamesOfALine)

implementation

uses
  System.Classes,
  System.NetEncoding,
  System.IOUtils,
  System.StrUtils,
  System.Character,
  System.Generics.Defaults,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DRagLint.Core.Model,
  DRagLint.Storage.FileMembership;

const
  DOC_EXTENSIONS: array[0..6] of string = ('.md', '.markdown', '.txt', '.sql', '.ini', '.json', '.pdf');
  MARKDOWN_EXTENSIONS: array[0..1] of string = ('.md', '.markdown');
  PLAIN_EXTENSIONS: array[0..2] of string = ('.sql', '.ini', '.json');
  PDF_EXTENSION = '.pdf';
  PDF_TITLE_KEY = '/Title';
  PDF_TITLE_MAX = 200;
  KIND_DOCUMENT = 'document';
  KIND_SECTION = 'section';
  FENCE = '```';
  HEADING_MAX = 6;
  BYTE_ORDER_MARK = #$FEFF;
  CONFIDENCE_WORDS: array[TDocLinkConfidence] of string = ('inferred', 'certain');
  SYMBOL_COLUMNS = 'SELECT s.id, s.file_id, s.qualified_name, s.kind, f.path FROM symbols s JOIN files f ON f.id = s.file_id WHERE ';
  SYMBOL_ORDER = ' AND s.kind NOT IN (''local_var'', ''param'') ORDER BY f.path COLLATE NOCASE, f.path, s.start_line, s.start_col';
  BY_QNAME_SQL = SYMBOL_COLUMNS + 's.qualified_name = :n COLLATE NOCASE' + SYMBOL_ORDER;
  BY_NAME_SQL = SYMBOL_COLUMNS + 's.name = :n COLLATE NOCASE' + SYMBOL_ORDER;

function IsIdentStart(pCh: Char): Boolean;
begin
  Result:= pCh.IsLetter or (pCh = '_');
end;

function IsIdentPart(pCh: Char): Boolean;
begin
  Result:= pCh.IsLetterOrDigit or (pCh = '_');
end;

{ True when pText is an identifier or identifiers joined by single dots. }
function IsNameChain(const pText: string): Boolean;
begin
  Result:= pText <> '';
  var AtStart: Boolean:= True;
  for var Ch: Char in pText do
  begin
    if AtStart then
    begin
      if not IsIdentStart(Ch) then Exit(False);
      AtStart:= False;
    end
    else if Ch = '.' then AtStart:= True
    else if not IsIdentPart(Ch) then Exit(False);
  end;
  if AtStart then Result:= False;
end;

{ The dotted chains of prose text: at least two identifiers joined by dots; a dot at the end (full stop) is not part. }
procedure ProseChains(const pText: string; pOut: TList<TDocName>; pPlain: Boolean = False);  // dl:ok boolean-flag-parameter@9f4f -- REVIEWED 2026-12-21: pPlain only switches the name filter of one scanner; a split would duplicate the loop
begin
  var i: Integer:= 1;
  while i <= Length(pText) do
  begin
    if IsIdentStart(pText[i]) and ((i = 1) or not (IsIdentPart(pText[i - 1]) or (pText[i - 1] = '.'))) then
    begin
      var Start: Integer:= i;
      var Dots: Integer:= 0;
      var Stop: Integer:= i;
      while (Stop <= Length(pText)) and IsIdentPart(pText[Stop]) do Inc(Stop);
      while (Stop < Length(pText)) and (pText[Stop] = '.') and IsIdentStart(pText[Stop + 1]) do
      begin
        Inc(Dots);
        Inc(Stop);
        while (Stop <= Length(pText)) and IsIdentPart(pText[Stop]) do Inc(Stop);
      end;
      if (Dots > 0) or pPlain then
      begin
        var Name: TDocName:= Default(TDocName);
        Name.Name:= Copy(pText, Start, Stop - Start);
        Name.Plain:= pPlain;
        pOut.Add(Name);
      end;
      i:= Stop;
    end
    else Inc(i);
  end;
end;

function DocNames(const pLine: string): TArray<TDocName>;
begin
  var Ticked: TList<TDocName>:= TList<TDocName>.Create;
  var Prose: TList<TDocName>:= TList<TDocName>.Create;
  var Outside: TStringBuilder:= TStringBuilder.Create(Length(pLine));
  try
    var i: Integer:= 1;
    while i <= Length(pLine) do
    begin
      var Close: Integer:= if pLine[i] = '`' then PosEx('`', pLine, i + 1) else 0;
      if Close = 0 then
      begin
        Outside.Append(pLine[i]);
        Inc(i);
        Continue;
      end;
      var Span: string:= Copy(pLine, i + 1, Close - i - 1).Trim;
      if Span.EndsWith(';') then Span:= Span.Substring(0, Length(Span) - 1);
      if Span.EndsWith('()') then Span:= Span.Substring(0, Length(Span) - 2);
      if IsNameChain(Span) then
      begin
        var Name: TDocName:= Default(TDocName);
        Name.Name:= Span;
        Name.Backticked:= True;
        Ticked.Add(Name);
      end;
      Outside.Append(' ');
      i:= Close + 1;
    end;
    ProseChains(Outside.ToString, Prose);
    Result:= Ticked.ToArray + Prose.ToArray;
  finally
    Outside.Free;
    Prose.Free;
    Ticked.Free;
  end;
end;

{ The bare words of a line of a .sql, .ini or .json file: identifiers and dotted chains, each one name. }
function PlainNames(const pLine: string): TArray<TDocName>;
begin
  var Words: TList<TDocName>:= TList<TDocName>.Create;
  try
    ProseChains(pLine, Words, True);
    Result:= Words.ToArray;
  finally
    Words.Free;
  end;
end;

{ The title of a PDF: the literal string after the first /Title key, printable ASCII only, '' when there is none. }
function PdfTitle(const pBytes: TBytes): string;
begin
  Result:= '';
  var Text: string:= TEncoding.ANSI.GetString(pBytes);
  var At: Integer:= Pos(PDF_TITLE_KEY, Text);
  if At = 0 then Exit;  // dl:ok missing-begin-end@5f4d -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  Inc(At, Length(PDF_TITLE_KEY));
  while (At <= Length(Text)) and Text[At].IsWhiteSpace do Inc(At);  // dl:ok missing-begin-end@fd5c -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  if (At > Length(Text)) or (Text[At] <> '(') then Exit;  // dl:ok missing-begin-end@2ce8 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  Inc(At);
  var Depth: Integer:= 1;
  var Title: TStringBuilder:= TStringBuilder.Create;
  try
    while (At <= Length(Text)) and (Title.Length < PDF_TITLE_MAX) do
    begin
      var Ch: Char:= Text[At];
      if (Ch = '\') and (At < Length(Text)) then
      begin
        Inc(At);
        Ch:= Text[At];
      end
      else if Ch = '(' then Inc(Depth)  // dl:ok missing-begin-end@b6e2 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
      else if Ch = ')' then
      begin
        Dec(Depth);
        if Depth = 0 then Break;  // dl:ok missing-begin-end@d842 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
      end;
      if (Ch >= ' ') and (Ch <= '~') then Title.Append(Ch);  // dl:ok missing-begin-end@abce -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
      Inc(At);
    end;
    Result:= Title.ToString.Trim;
  finally
    Title.Free;
  end;
end;

{ The heading text of a Markdown heading line, or '' when pLine is none. }
function HeadingText(const pLine: string): string;
begin
  Result:= '';
  var Level: Integer:= 0;
  while (Level < Length(pLine)) and (pLine[Level + 1] = '#') do Inc(Level);
  if (Level = 0) or (Level > HEADING_MAX) or ((Level < Length(pLine)) and (pLine[Level + 1] <> ' ')) then Exit;
  Result:= pLine.Substring(Level).Trim.TrimRight(['#']).Trim;
  if Result = '' then Result:= StringOfChar('#', Level);
end;

{ TDocLinks }

constructor TDocLinks.Create;
begin
  inherited Create;
  FNodes:= TList<TDocNode>.Create;
  FMentions:= TList<TMention>.Create;
  FLinks:= TList<TDocLink>.Create;
  FDroppedNames:= TList<string>.Create;
end;

destructor TDocLinks.Destroy;
begin
  FDroppedNames.Free;
  FLinks.Free;
  FMentions.Free;
  FNodes.Free;
  inherited Destroy;
end;

procedure TDocLinks.AddText(const pPath, pFullPath, pText: string);
begin
  var Doc: TDocNode:= Default(TDocNode);
  Doc.Path:= pPath;
  Doc.FullPath:= pFullPath;
  Doc.Kind:= KIND_DOCUMENT;
  Doc.Title:= ExtractFileName(pPath.Replace('/', PathDelim));
  Doc.Parent:= -1;
  var DocAt: Integer:= FNodes.Add(Doc);
  Inc(FDocuments);
  var Ext: string:= ExtractFileExt(pPath);
  var WithSections: Boolean:= MatchText(Ext, MARKDOWN_EXTENSIONS);
  var IsPlain: Boolean:= MatchText(Ext, PLAIN_EXTENSIONS);
  var Current: Integer:= DocAt;
  var InFence: Boolean:= False;
  var Lines: TArray<string>:= pText.Replace(#13, '').Split([#10]);
  for var i: Integer:= 0 to High(Lines) do
  begin
    var Line: string:= Lines[i];
    if not IsPlain and Line.TrimLeft.StartsWith(FENCE) then
    begin
      InFence:= not InFence;
      Continue;
    end;
    if InFence then Continue;
    var Heading: string:= if WithSections then HeadingText(Line) else '';
    if Heading <> '' then
    begin
      var Section: TDocNode:= Doc;
      Section.Kind:= KIND_SECTION;
      Section.Title:= Heading;
      Section.Line:= i + 1;
      Section.Parent:= DocAt;
      Current:= FNodes.Add(Section);  // dl:ok assignment-narrows@d760 -- REVIEWED 2026-12-21 v210 INTLINT: a list/collection Count of an in-memory structure, far below MaxInt; the narrowing cannot truncate here
    end;
    for var Name: TDocName in (if IsPlain then PlainNames(Line) else DocNames(Line)) do
    begin
      var Mention: TMention;
      Mention.Node:= Current;
      Mention.Line:= i + 1;
      Mention.Name:= Name;
      FMentions.Add(Mention);
    end;
  end;
end;

procedure TDocLinks.AddTitleOnly(const pPath, pFullPath, pTitle: string);  // dl:ok grouped-declaration@d7af -- REVIEWED 2026-12-21: parameter group of one type is the unit style; splitting adds noise
begin
  var Doc: TDocNode:= Default(TDocNode);
  Doc.Path:= pPath;
  Doc.FullPath:= pFullPath;
  Doc.Kind:= KIND_DOCUMENT;
  Doc.Title:= if pTitle <> '' then pTitle else ExtractFileName(pPath.Replace('/', PathDelim));
  Doc.Parent:= -1;
  FNodes.Add(Doc);
  Inc(FDocuments);
end;

procedure TDocLinks.Scan(const pSpec: string);
begin
  var Base, Mask: string;
  var Files: TArray<string>;
  if TDirectory.Exists(pSpec) then
  begin
    Base:= pSpec;
    Files:= TDirectory.GetFiles(pSpec, '*', TSearchOption.soAllDirectories);
  end
  else if TFile.Exists(pSpec) then
  begin
    Base:= ExtractFilePath(ExpandFileName(pSpec));
    Files:= [ExpandFileName(pSpec)];
  end
  else
  begin
    Mask:= ExtractFileName(pSpec);
    Base:= ExtractFilePath(pSpec);
    if Base = '' then Base:= GetCurrentDir;
    if not (Mask.Contains('*') or Mask.Contains('?')) or not TDirectory.Exists(Base) then
      raise EDocLinks.CreateFmt('--with-docs: no such file or folder: %s', [pSpec]);
    Files:= TDirectory.GetFiles(Base, Mask, TSearchOption.soAllDirectories);
  end;
  Base:= IncludeTrailingPathDelimiter(ExpandFileName(Base));
  TArray.Sort<string>(Files, TComparer<string>.Construct(function(const pLeft, pRight: string): Integer
    begin
      Result:= CompareText(pLeft, pRight);
      if Result = 0 then Result:= CompareStr(pLeft, pRight);
    end));
  for var FileName: string in Files do
  begin
    var Full: string:= ExpandFileName(FileName);
    if not MatchText(ExtractFileExt(Full), DOC_EXTENSIONS) or (TFile.GetSize(Full) > MAX_DOC_BYTES) then
    begin
      Inc(FSkipped);
      Continue;
    end;
    var Bytes: TBytes:= TFile.ReadAllBytes(Full);
    var Path: string:= (if Full.StartsWith(Base, True) then Full.Substring(Length(Base)) else Full).Replace(PathDelim, '/');
    if SameText(ExtractFileExt(Full), PDF_EXTENSION) then
    begin
      AddTitleOnly(Path, Full, PdfTitle(Bytes));
      Continue;
    end;
    var Binary: Boolean:= False;
    for var B: Byte in Bytes do
      if B = 0 then
      begin
        Binary:= True;
        Break;
      end;
    if Binary then
    begin
      Inc(FSkipped);
      Continue;
    end;
    AddText(Path, Full, TEncoding.UTF8.GetString(Bytes).TrimLeft([BYTE_ORDER_MARK]));
  end;
end;

{ The one entity pName names, or why there is none. Entity = (qualified name, file): overloads and a forward class with
  its body are one entity, the first declaration stands for it. }
class function TDocLinks.Lookup(pQuery: TFDQuery; const pName: TDocName): TOutcome;

  { Reads the candidates of pSql into pOut; pTail <> '' keeps only qualified names ending in '.' + pTail. }
  procedure Take(const pSql, pValue, pTail: string; pConfidence: TDocLinkConfidence; var pOut: TOutcome);
  begin
    var Entity: string:= '';
    pQuery.SQL.Text:= pSql;
    pQuery.ParamByName('n').AsString:= pValue;
    pQuery.Open;
    try
      while not pQuery.Eof do
      begin
        var QName: string:= pQuery.Fields[2].AsString;
        var Key: string:= QName.ToLowerInvariant + '|' + pQuery.Fields[1].AsString;
        var Wanted: Boolean:= (pTail = '') or EndsText('.' + pTail, QName);
        if Wanted and (Entity = '') then
        begin
          Entity:= Key;
          pOut.Found:= True;
          pOut.Link.SymbolId:= pQuery.Fields[0].AsLargeInt;
          pOut.Link.FileId:= pQuery.Fields[1].AsLargeInt;
          pOut.Link.QName:= QName;
          pOut.Link.Kind:= pQuery.Fields[3].AsString;
          pOut.Link.TargetPath:= pQuery.Fields[4].AsString;
          pOut.Link.Confidence:= pConfidence;
        end
        else if Wanted and (Key <> Entity) then pOut.Ambiguous:= True;
        pQuery.Next;
      end;
    finally
      pQuery.Close;
    end;
  end;

begin
  Result:= Default(TOutcome);
  if pName.Name.Contains('.') then
  begin
    Take(BY_QNAME_SQL, pName.Name, '', dcCertain, Result);
    if Result.Found then Exit;
  end;
  if not (pName.Backticked or pName.Plain) then Exit;  // dl:ok missing-begin-end@999c -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  var Chain: string:= if pName.Name.Contains('.') then pName.Name else '';
  Take(BY_NAME_SQL, pName.Name.Substring(pName.Name.LastIndexOf('.') + 1), Chain, dcInferred, Result);
end;

procedure TDocLinks.AddLink(const pMention: TMention; const pOutcome: TOutcome; pAt: TDictionary<string, Integer>);
begin
  var Key: string:= IntToStr(pMention.Node) + '>' + pOutcome.Link.QName.ToLowerInvariant + '|' + IntToStr(pOutcome.Link.FileId);
  var At: Integer;
  if pAt.TryGetValue(Key, At) then
  begin
    var Known: TDocLink:= FLinks[At];
    Inc(Known.Weight);
    FLinks[At]:= Known;
    Exit;
  end;
  var Link: TDocLink:= pOutcome.Link;
  Link.FromNode:= pMention.Node;
  Link.Name:= pMention.Name.Name;
  Link.Line:= pMention.Line;
  Link.Weight:= 1;
  pAt.Add(Key, FLinks.Add(Link));
end;

procedure TDocLinks.Resolve(const pDbPath: string);
begin
  var Seen: TDictionary<string, TOutcome>:= TDictionary<string, TOutcome>.Create;
  var At: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var Conn: TFDConnection:= TFDConnection.Create(nil);
  var Query: TFDQuery:= TFDQuery.Create(nil);
  try
    ConnectReadOnly(Conn, pDbPath);
    Query.Connection:= Conn;
    for var Mention: TMention in FMentions do
    begin
      var Key: string:= (if Mention.Name.Backticked then '`' else if Mention.Name.Plain then '~' else '') + Mention.Name.Name.ToLowerInvariant;
      var Outcome: TOutcome;
      if not Seen.TryGetValue(Key, Outcome) then
      begin
        Outcome:= Lookup(Query, Mention.Name);
        Seen.Add(Key, Outcome);
      end;
      if Outcome.Ambiguous and Mention.Name.Plain then Continue  { a bare word of a data file that names several: silent }  // dl:ok missing-begin-end@ad1a -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
      else if Outcome.Ambiguous then  // dl:ok else-after-exit@29cd -- REVIEWED 2026-12-21: the then-branch is a Continue in a case chain; the else keeps the three outcomes in one chain
      begin
        Inc(FDropped);
        if not FDroppedNames.Contains(Mention.Name.Name) then FDroppedNames.Add(Mention.Name.Name);
      end
      else if Outcome.Found then AddLink(Mention, Outcome, At)
      else if Mention.Name.Backticked then Inc(FUnknown);
    end;
  finally
    Query.Free;
    Conn.Free;
    At.Free;
    Seen.Free;
  end;
  FDroppedNames.Sort;
end;

function TDocLinks.CountsJson: string;
begin
  Result:= Format('{"documents":%d,"sections":%d,"links":%d,"dropped_ambiguous":%d,"unknown":%d,"skipped_files":%d}',
    [FDocuments, FNodes.Count - FDocuments, FLinks.Count, FDropped, FUnknown, FSkipped]);
end;

function NodeId(const pNode: TDocNode): string;
begin
  Result:= 'doc:' + pNode.Path + (if pNode.Line > 0 then '#L' + IntToStr(pNode.Line) else '');
end;

function TDocLinks.GraphJson: string;
begin
  var Parts: TStringList:= TStringList.Create;
  try
    Parts.LineBreak:= ',';
    Parts.TrailingLineBreak:= False;
    for var Node: TDocNode in FNodes do
      Parts.Add(Format('{"id":"%s","kind":"%s","path":"%s","title":"%s","line":%d%s}', [JsonEscape(NodeId(Node)), Node.Kind,
        JsonEscape(Node.Path), JsonEscape(Node.Title), Node.Line,
        (if Node.Parent >= 0 then ',"parent":"' + JsonEscape(NodeId(FNodes[Node.Parent])) + '"' else '')]));
    Result:= '"doc_nodes":[' + Parts.Text + '],';
    Parts.Clear;
    for var Link: TDocLink in FLinks do
      Parts.Add(Format('{"from":"%s","to":"%s","unit":"%s","qname":"%s","kind":"%s","name":"%s","confidence":"%s","line":%d,"weight":%d}',
        [JsonEscape(NodeId(FNodes[Link.FromNode])), JsonEscape(Link.TargetPath),
        JsonEscape(ChangeFileExt(ExtractFileName(Link.TargetPath), '')), JsonEscape(Link.QName), JsonEscape(Link.Kind),
        JsonEscape(Link.Name), CONFIDENCE_WORDS[Link.Confidence], Link.Line, Link.Weight]));
    Result:= Result + '"doc_links":[' + Parts.Text + '],"doc_counts":' + CountsJson + ',';
    Parts.Clear;
    for var Name: string in FDroppedNames do Parts.Add('"' + JsonEscape(Name) + '"');
    Result:= Result + '"doc_dropped":[' + Parts.Text + ']';
  finally
    Parts.Free;
  end;
end;

function TDocLinks.HtmlLayer: string;
begin
  Result:= '';
  if FNodes.Count = 0 then Exit;  // dl:ok missing-begin-end@c077 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    Sb.AppendLine('<section class="dl-docs">');
    Sb.Append('<h2>').Append(FDocuments).Append(' document(s), ').Append(FNodes.Count - FDocuments).Append(' section(s), ')
      .Append(FLinks.Count).AppendLine(' link(s) to code</h2><ul>');
    for var Index: Integer:= 0 to FNodes.Count - 1 do
    begin
      var Node: TDocNode:= FNodes[Index];
      Sb.Append('<li><code>').Append(TNetEncoding.HTML.Encode(NodeId(Node))).Append('</code> ').Append(Node.Kind).Append(' ')
        .Append(TNetEncoding.HTML.Encode(Node.Title));
      var Sep: string:= ' &rarr; ';
      for var Link: TDocLink in FLinks do
        if Link.FromNode = Index then  // dl:ok missing-begin-end@56b4 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
        begin
          Sb.Append(Sep).Append(TNetEncoding.HTML.Encode(Link.QName + ' (' + Link.Name + ', ' + CONFIDENCE_WORDS[Link.Confidence] + ')'));
          Sep:= ', ';
        end;
      Sb.AppendLine('</li>');
    end;
    Sb.AppendLine('</ul></section>');
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

function TDocLinks.Summary: string;
begin
  Result:= Format('with-docs: %d document(s), %d section(s), %d link(s); no link for %d ambiguous and %d unknown name(s); ' +
    '%d file(s) not read', [FDocuments, FNodes.Count - FDocuments, FLinks.Count, FDropped, FUnknown, FSkipped]);
end;

end.
