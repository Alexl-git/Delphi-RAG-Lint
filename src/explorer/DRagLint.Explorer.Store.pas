unit DRagLint.Explorer.Store;

{ drag-lint 2.0 -- Project Explorer: reads the model from a project index. All SQL of the explorer is here.

  Where a unit summary comes from, first match: its DocInsight summary; the DocInsight summary of its main class, which
  is the one named like the unit, else its only class; the first sentence of the ordinary comment at its top that describes the
  unit (above the heading, or below it before any code; a comment on a directive or in the uses clause is not about the unit). Banners in capitals, change logs, dates, work items, licences, compiler switches and generated lines are no description:
  no text is better than a wrong one. }

interface

uses
  DRagLint.Explorer.Types;

/// <summary>Reads the own units of a project, their classes and the links between them.</summary>
/// <param name="pDbPath">The project index, full path; opened read-only.</param>
/// <returns>A model with Project (the project's .dproj / .dpr base name, the index's project_tag; the database's file name only when
/// the index holds no tag), Root, Fingerprint, LeftOut, Units, Links, Code and Facts filled; Units[].Area is EXPLORER_NONE and Areas,
/// Maps and Tour are empty.</returns>
/// <exception cref="EExplorerNoUnits">The index holds no unit of the project's own code.</exception>
/// <exception cref="Exception">The file is not a readable index.</exception>
/// <remarks>
/// Own code = the units the .dpr / .dpk or the .dproj names (the .dproj list is stored by the indexer, project_settings setting
/// DCCReference), and every other indexed unit below a folder that holds one of them. A folder above the program file counts
/// without its subfolders: next to the project there can be other people's code. Library and vendored folders (InLibraryFolder)
/// are never own. An index written before 2.1 has no .dproj list: there a unit that only the .dproj names counts only when it
/// stands below the folder of another own unit.
/// A link needs a uses entry with a resolved target or a call of confidence 'certain'; a shared method name is no link.
/// WiredEvents counts every event of the form's .dfm, not only those of its root object. Tables of the database itself
/// (RDB$.., MON$.., SQLITE_..) are no tables of the project. DecisionPoints is the stored cyclomatic number less one. A table counts once for a routine that reads and writes it.
/// Code holds certain calls only; a call through an interface or a virtual method leads to the declared routine.
/// ShownForms looks at Show, ShowModal, Run, Execute and Visible in the project file; a dialog whose class the index cannot tell ends
/// the search, because a later form is not the first one.
/// The result depends on the indexed text only, never on database ids. One exception reads a source file: a header comment below
/// the unit heading counts only when no code comes before it (interface, uses) and no directive follows it on the next line, which
/// the index cannot tell; the file is read only when its SHA-256 equals the index's, else the index alone decides.
/// Change history ("replaced the previous ...", "per-user direction") is no summary either.
/// </remarks>
function LoadExplorerModel(const pDbPath: string): TExplorerModel;  // dl:ok doc-drift@7014 -- REVIEWED 2026-12-20 v200 SELFLINT: the Exception is the index store's, raised when it opens the database below this routine; the rule does not follow it; documented on purpose

implementation

uses
  System.SysUtils, System.StrUtils, System.Character, System.RegularExpressions, System.Generics.Collections, System.Generics.Defaults,
  System.Classes, System.IOUtils, System.Hash,
  DRagLint.Charts.Index, DRagLint.Report.HealthStore, DRagLint.Site.Html;

const
  UNIT_KINDS = '''unit'', ''program'', ''library'', ''package''';
  SQL_INDEXED = 'SELECT MAX(parsed_at) AS t FROM files';
  SQL_FINGERPRINT = 'SELECT value FROM schema_meta WHERE key = ''indexer_fingerprint''';
  SQL_PROJECT_TAG = 'SELECT value FROM schema_meta WHERE key = ''project_tag''';
  { 2.1 N28: the units the .dproj names, as the indexer stored them on the .dpr / .dpk (full paths) }
  SQL_DPROJ_MEMBERS = 'SELECT f.id AS fid FROM project_settings p JOIN files f ON LOWER(f.path) = LOWER(p.value) ' +
    'WHERE p.setting = ''DCCReference''';
  SQL_UNITS = 'SELECT f.id AS fid, f.path AS path, s.name AS name, s.qualified_name AS qname, s.start_line AS line, ' +
    's.end_line AS last, f.form_file_id AS form, s.kind AS kind FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind IN (' + UNIT_KINDS + ') ORDER BY f.path, s.start_line';
  SQL_USES = 'SELECT file_id AS src, target_file_id AS dst, COUNT(*) AS n, MIN(start_line) AS line FROM unit_uses ' +
    'WHERE target_file_id IS NOT NULL AND target_file_id <> file_id GROUP BY file_id, target_file_id';
  { a class and its forward declaration have one qualified name: the row with most members comes first }
  SQL_CLASSES = 'SELECT s.file_id AS fid, s.kind AS kind, s.name AS name, s.qualified_name AS qname, s.start_line AS line, ' +
    '(SELECT COUNT(*) FROM symbols c WHERE c.parent_id = s.id) AS members FROM symbols s WHERE s.kind IN (''class'', ''interface'') ' +
    'ORDER BY s.file_id, s.qualified_name, members DESC, s.start_line';
  { the address of a routine is an edge too, but no call }
  SQL_CALLS = 'SELECT r.file_id AS src, t.file_id AS dst, COUNT(*) AS n FROM call_edges e JOIN refs r ON r.id = e.ref_id ' +
    'JOIN symbols t ON t.id = e.target_symbol_id WHERE e.confidence = ''certain'' AND COALESCE(e.edge_kind, '''') <> ''address'' ' +
    'AND t.file_id <> r.file_id GROUP BY r.file_id, t.file_id';
  { only DocInsight counts: the other formats are ordinary comments }
  SQL_DOCS = 'SELECT s.file_id AS fid, s.kind AS kind, s.qualified_name AS qname, d.summary AS summary FROM symbol_docs d ' +
    'JOIN symbols s ON s.id = d.symbol_id WHERE d.format = ''xmldoc'' AND d.summary <> '''' AND s.kind IN (''class'', ''interface'', ' +
    UNIT_KINDS + ') ORDER BY s.file_id, s.start_line';
  { the comments above the first uses entry and the first declaration }
  SQL_HEADERS = 'SELECT c.file_id AS fid, c.line AS line, c.col AS col, c.end_line AS last, c.kind AS kind, c.text AS text, ' +
    'u.start_line AS uline, f.path AS path, f.sha256 AS sha FROM comment_facts c JOIN files f ON f.id = c.file_id ' +
    'JOIN symbols u ON u.file_id = c.file_id AND u.kind IN (' + UNIT_KINDS + ') WHERE c.line <= u.start_line + 15 ' +
    'AND (c.anchor_kind = ''block'' OR c.line < u.start_line) AND c.anchor_kind <> ''end-of-line'' ' +
    'AND c.line < COALESCE((SELECT MIN(n.start_line) FROM unit_uses n WHERE n.file_id = c.file_id), c.line + 1) ' +
    'AND c.line < COALESCE((SELECT MIN(n.start_line) FROM symbols n WHERE n.file_id = c.file_id AND n.start_line > u.start_line), ' +
    'c.line + 1) ORDER BY c.file_id, c.ordinal';
  SQL_README = 'SELECT f.path AS path, t.kind AS kind, t.text AS text FROM string_literals t JOIN files f ON f.id = t.file_id ' +
    'WHERE t.source = ''md'' AND LOWER(f.path) LIKE ''%\readme.md'' ORDER BY f.path, t.start_line, t.start_col';
  { calls and the names behind them in the program file, in source order }
  SQL_PROGRAM = 'SELECT r.kind AS kind, r.name_text AS name, r.receiver_text AS recv, r.receiver_type_text AS rtype, r.access_mode AS mode, s.kind AS skind, s.name AS sname, ' +
    's.file_id AS fid FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind IN (''call'', ''read'', ''member-access'') AND r.file_id = %d ' +
    'ORDER BY r.start_line, r.start_col, r.kind';
  SQL_HERITAGE = 'SELECT heritage AS h FROM symbols WHERE kind = ''class'' AND heritage <> '''' AND name = ''%s'' COLLATE NOCASE ORDER BY heritage';
  { of the whole form, menus and buttons too: a main window often has only two events on its root object }
  SQL_EVENTS = 'SELECT file_id AS form, COUNT(*) AS n FROM refs WHERE kind = ''event-binding'' GROUP BY file_id';
  SQL_TABLES = 'SELECT s.file_id AS fid, f.sql_reads AS r, f.sql_writes AS w FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id ' +
    'WHERE f.sql_reads IS NOT NULL OR f.sql_writes IS NOT NULL';
  SQL_ROUTINES = 'SELECT s.file_id AS fid, s.qualified_name AS qname, COALESCE(NULLIF(s.impl_start_line, 0), s.start_line) AS line, ' +
    'f.cyclomatic AS n FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id JOIN files p ON p.id = s.file_id ' +
    'WHERE f.cyclomatic > 1 ORDER BY f.cyclomatic DESC, s.qualified_name, p.path, line';
  { all routines with their own numbers; their order is made in code. v210 TAILS21B (G12): impl_start_line is 0, not NULL,
    for a routine without a body here (an interface method) and for initialization / finalization: NULLIF, or line 0 }
  SQL_CODE = 'SELECT s.id AS id, s.file_id AS fid, s.qualified_name AS qname, s.start_line AS decl, COALESCE(NULLIF(s.impl_start_line, 0), s.start_line) AS line, ' +
    'f.body_loc AS loc, f.cyclomatic AS n FROM symbols s LEFT JOIN symbol_facts f ON f.symbol_id = s.id WHERE s.kind IN (''method'', ' +
    '''function'', ''procedure'', ''constructor'', ''destructor'', ''operator'', ''initialization'', ''finalization'')';
  SQL_CODE_CALLS = 'SELECT DISTINCT r.enclosing_symbol_id AS src, e.target_symbol_id AS dst FROM call_edges e JOIN refs r ON r.id = e.ref_id ' +
    'WHERE e.confidence = ''certain'' AND COALESCE(e.edge_kind, '''') <> ''address'' AND r.enclosing_symbol_id <> e.target_symbol_id';
  SYSTEM_TABLE = '^(?:RDB\$|MON\$|SEC\$|SQLITE_)';
  GENERATED_MARK = 'drag-lint:auto';
  KIND_DOC = '///';
  KIND_LINE = '//';
type
  TFileMap = TDictionary<Integer, Integer>;

  { where a class stands in the model }
  TClassPlace = record
    UnitIndex, ClassIndex: Integer;
  end;

  { all that the readers share: the open index and the maps from its ids to positions in the model }
  TModelReader = class  // dl:ok high-response@ba90 -- REVIEWED 2026-12-20 all SQL of the explorer in one reader, one private method for each part of the model
  private
    FIndex: TChartsIndex;
    FFiles: TFileMap;                              { file id -> unit }
    FForms: TFileMap;                              { file id of a .dfm -> unit }
    FClasses: TDictionary<string, TClassPlace>;    { ClassKey -> class }
    FProgramFile: Integer;
    procedure Each(const pSql: string; const pTake: TProc<TIndexRow>);
    procedure ReadUnits(var pModel: TExplorerModel);
    procedure ReadClasses(var pModel: TExplorerModel);
    procedure ReadLinks(var pModel: TExplorerModel);
    procedure ReadDocs(var pModel: TExplorerModel);
    procedure ReadHeaders(var pModel: TExplorerModel);
    procedure ReadReadme(var pModel: TExplorerModel);
    function IsDataModule(const pClass: string): Boolean;
    function ShownForm(const pRow: TIndexRow; const pModel: TExplorerModel; out pForm: TExplorerForm): Boolean;
    procedure ReadForms(var pModel: TExplorerModel);
    procedure ReadTables(var pModel: TExplorerModel);
    procedure ReadRoutines(var pModel: TExplorerModel);
    function CodePlace(const pUnit: TExplorerUnit; pUnitIndex: Integer; const pQName: string): TExplorerCode;
    procedure ReadCode(var pModel: TExplorerModel);
    procedure ReadCodeCalls(var pModel: TExplorerModel; const pPlaces: TFileMap);
  public
    constructor Create(const pDbPath: string);
    destructor Destroy; override;
    procedure Fill(var pModel: TExplorerModel);
  end;
function RelativePath(const pPath, pRoot: string): string;
begin
  Result:= if (pRoot <> '') and pPath.StartsWith(pRoot, True) then pPath.Substring(Length(pRoot)) else pPath.Replace(':', '');
  Result:= Result.Replace('\', '/').TrimLeft(['/']);
end;

function ComparePaths(const pLeft, pRight: string): Integer;
begin
  Result:= CompareStr(LowerCase(pLeft), LowerCase(pRight));
  if Result = 0 then
    Result:= CompareStr(pLeft, pRight);
end;

function HasLetter(const pText: string): Boolean;
begin
  for var C in pText do
    if C.IsLetter then
      Exit(True);
  Result:= False;
end;

function MakeSummary(pKind: TExplorerSummaryKind; const pText, pSource: string): TExplorerSummary;
begin
  Result.Kind:= pKind;
  Result.Text:= pText;
  Result.Source:= pSource;
end;

const
  { what names a work item: wave, lane, phase, a version, a date, a code such as G-77 or Q21 }
  WORK_ITEM = '(?i:\b(?:wave|lanes?|phase|tier|track|task|batch|slice|milestone)\b)|\bv?\d+\.\d+|\d{4}-\d\d-\d\d|\b[A-Z]{1,2}-?\d+\b|' +
    '\b(?:PLAN|SPEC|INBOX|XERJ|[A-Z]+-[A-Z]+)\b';
  { ... inside brackets, where a code can also be the name of a table }
  WORK_NOTE = '(?i:\b(?:wave|lanes?|phase|task|slice|milestone|spec|plan|owner|ruling|gap|docs\\)\b)|\d{4}-\d\d-\d\d|\b\d+\.\d+|' +
    '^[A-Z]{1,2}-?\d+[a-z]?(?:\W+[A-Z]{1,2}-?\d+[a-z]?)*$';
  LEAD = '^((?:(?!\.\s)[^:]){1,90}?)(?:\s--?\s|:\s+)(?=\S)';
  BRACKETS = '\s*\(((?:[^()]|\([^()]*\))*)\)';
  MOST_LEADS = 3;
  WORK_LOG = '(?i)\b(?:wave|lane|autofix wave|owner|checked (?:in|out))\b|\b(?:PLAN|SPEC|INBOX|BACKLOG)-|docs\\|\.md\b|\d{4}-\d\d-\d\d|' +
    '\d{1,2}/\d{1,2}/\d{2,4}|(?:\b\d+\b.*){5}|^(?:moved|split|renamed|rewritten|ported|fixed|added|changed)\b|' +
    '\bper-(?:user|owner) (?:direction|request|ruling)\b|\b(?:replaced|replaces|supersedes) the (?:previous|old|former|earlier)\b';

{ the text without the work items around it: 'drag-lint 1.56 -- lane X (gap G-1): the risk question (owner, 2026-11-02).' becomes
  'The risk question.' }
function WithoutWorkItems(const pText: string): string;
begin
  Result:= pText;
  var Notes:= TRegEx.Matches(pText, BRACKETS);
  for var I:= Notes.Count - 1 downto 0 do
    if TRegEx.IsMatch(Notes[I].Groups[1].Value, WORK_NOTE) then
      Result:= Result.Remove(Notes[I].Index - 1, Notes[I].Length);
  Result:= Result.Trim;
  for var I:= 1 to MOST_LEADS do
  begin
    Result:= TRegEx.Replace(Result, '^(?:#\d+|[A-Z]{1,2}\d+,)\s+', '');
    var Found:= TRegEx.Match(Result, LEAD);
    if not Found.Success or not TRegEx.IsMatch(Found.Groups[1].Value, WORK_ITEM) then
      Break;
    Result:= Result.Substring(Found.Length);
  end;
  if (Length(Result) < Length(pText)) and TRegEx.IsMatch(Result, '^[a-z]+\s') then
    Result:= UpperCase(Result.Substring(0, 1)) + Result.Substring(1);
end;

function Shortened(const pText: string): string;
const
  ELLIPSIS = '...';
begin
  Result:= pText;
  if Length(Result) > EXPLORER_SUMMARY_CHARS then
    Result:= Result.Substring(0, EXPLORER_SUMMARY_CHARS - Length(ELLIPSIS)).TrimRight + ELLIPSIS;
end;

{ a DocInsight summary as plain text; '' for a generated one and for one without a letter (a frame line) }
function DocText(const pXml: string): string;
const
  TWICE = '^(.{12,}?)\s+\1$'; { some tools write the text a second time in a para }
begin
  if pXml.Contains(GENERATED_MARK) then
    Exit('');
  Result:= WithoutWorkItems(TRegEx.Replace(PlainSummary(pXml, MaxInt), TWICE, '$1'));
  Result:= if HasLetter(Result) then Shortened(Result) else '';
end;

{ ---- the ordinary comment at the top of a unit }

{ the text between the comment marks; '' for a compiler directive }
function WithoutMarks(const pKind, pText: string): string;
begin
  Result:= pText.Trim;
  if pKind.StartsWith(KIND_LINE) then
    Exit(Result.TrimLeft(['/']));
  var Mark:= if Result.StartsWith('(*') then 2 else 1;
  Result:= Result.Substring(Mark, Length(Result) - 2 * Mark);
  if Result.StartsWith('$') then
    Result:= '';
end;

{ the first sentence of a paragraph, '' when it does not describe the unit. pLog = it is a work log: what follows is one too }
function FirstSentence(const pParagraph, pUnit: string; out pLog: Boolean): string;
const
  NAME_LABEL = '^(?:unit\s+)?%s(?:\.pas\b\s*(?:--?|:)?|\s*(?:--?|:)\s)\s*';
  SENTENCE = '^(.+?(?<!e\.g)(?<!i\.e)(?<!etc)(?<!vs)(?<!cf)(?<!No)(?<!resp)[.!?])\s+(?:[A-Z`"''(]|v?\d+\.\d)';
  BANNER = '^(?:[^a-z\s]*[A-Z]{2}[^a-z\s]*\s+){2}[^a-z\s]*[A-Z]{2}[^a-z\s]*(?:\s|$)';
  COMPILER = '(?i)conditional defines?|compiler (?:switch|option|directive)|\byou can (?:add|define|enable|disable)\b|\{\$';
  GENERATED = '(?i)^generated\b|\b(?:was|were) generated\b';
  LIST_INTRO = ':\s*$';
  NO_TEXT = '(?i):=|;\s*$|drag-lint:auto|^(?:todo\b|fixme\b|(?:author|date|created|modified|version|history|file|project)s?\s*:)';
  WORD = '\S*[A-Za-z]\S*';
  LEAST_WORDS = 3;
begin
  Result:= TRegEx.Replace(pParagraph, '\s+', ' ').Trim;
  Result:= TRegEx.Replace(Result, Format(NAME_LABEL, [TRegEx.Escape(pUnit)]), '', [roIgnoreCase]);
  Result:= WithoutWorkItems(Result);
  var Found:= TRegEx.Match(Result, SENTENCE);
  if Found.Success then
    Result:= Found.Groups[1].Value;
  pLog:= False;
  if TRegEx.Matches(Result, WORD).Count < LEAST_WORDS then
    Exit('');
  pLog:= TRegEx.IsMatch(Result, WORK_LOG) or TRegEx.IsMatch(Result, LIST_INTRO);
  if pLog then
    Exit('');
  for var Pattern in TArray<string>.Create(BANNER, COMPILER, GENERATED, NO_TEXT) do
    if TRegEx.IsMatch(Result, Pattern) then
      Exit('');
  Result:= Shortened(Result);
end;

{ one comment block without its marks: the first paragraph that describes something; '' for a licence text }
function BlockSentence(const pBlock, pUnit: string; out pLog: Boolean): string;
const
  LICENCE = '(?i)copyright|all rights reserved|spdx|\(c\)\s*(?:\d|by\b)|licensed under|public licen[cs]e|without warrant';
  LINT_MARK = '^dl:(?:ok|unit|shared)\b';
  FRAME: array of Char = [' ', #9, '*', '=', '-', '#', '+', '|', '~', '_'];
begin
  Result:= '';
  pLog:= False;
  if TRegEx.IsMatch(pBlock, LICENCE) then
    Exit;
  var Paragraph:= '';
  for var Line in (pBlock.Replace(#13, '') + #10).Split([#10]) do
  begin
    var Text:= Line.Trim(FRAME);
    if HasLetter(Text) and not TRegEx.IsMatch(Text, LINT_MARK) then
      Paragraph:= Paragraph + ' ' + Text
    else if Paragraph <> '' then
    begin
      Result:= FirstSentence(Paragraph, pUnit, pLog);
      if pLog or (Result <> '') then
        Exit;
      Paragraph:= '';
    end;
  end;
end;

{ True when code comes after the unit heading (the first ';' outside a comment) before line pLine, column pCol (both from 1): a
  comment there stands in a section (interface, uses), not above the unit. A directive is a comment here }
function CodeAfterHeading(const pLines: TArray<string>; pLine, pCol: Integer): Boolean;
type
  TLexState = (lsCode, lsBrace, lsParen);
begin
  var State:= lsCode;
  var HeadingDone:= False;
  var Lines:= if pLine < Length(pLines) then pLine else Length(pLines);
  for var L:= 0 to Lines - 1 do
  begin
    var S:= pLines[L];
    var Stop:= if (L = pLine - 1) and (pCol - 1 < Length(S)) then pCol - 1 else Length(S);
    var I:= 1;
    while I <= Stop do
    begin
      var Next:= if I < Length(S) then S[I + 1] else #0;
      case State of
        lsBrace:
          if S[I] = '}' then
            State:= lsCode;
        lsParen:
          if (S[I] = '*') and (Next = ')') then
          begin
            State:= lsCode;
            Inc(I);
          end;
      else
        if S[I] = '{' then
          State:= lsBrace
        else if (S[I] = '(') and (Next = '*') then
        begin
          State:= lsParen;
          Inc(I);
        end
        else if (S[I] = '/') and (Next = '/') then
          Break
        else if S[I] = ';' then
          HeadingDone:= True
        else if HeadingDone and (S[I].IsLetter or (S[I] = '_')) then
          Exit(True);
      end;
      Inc(I);
    end;
  end;
  Result:= False;
end;

{ True when line pLine (from 1) starts with a compiler directive }
function DirectiveAt(const pLines: TArray<string>; pLine: Integer): Boolean;
begin
  if (pLine < 1) or (pLine > Length(pLines)) then
    Exit(False);
  var S:= pLines[pLine - 1].TrimLeft;
  Result:= S.StartsWith('{$') or S.StartsWith('(*$');
end;

type
  { joins the comment rows of one unit to blocks and looks for its summary }
  THeaderReader = record
    UnitName: string;
    Path: string;
    Sha: string;
    UnitLine: Integer;
    Source: TArray<string>;
    SourceRead: Boolean;
    Kind: string;
    Block: string;
    FirstLine: Integer;
    FirstCol: Integer;
    LastLine: Integer;
    Closed: Boolean;
    Found: TExplorerSummary;
    procedure Start(const pUnitName: string; const pRow: TIndexRow);
    procedure ReadSource;
    function HeadsTheUnit: Boolean;
    procedure Flush;
    procedure Add(const pRow: TIndexRow);
  end;

procedure THeaderReader.Start(const pUnitName: string; const pRow: TIndexRow);
begin
  Self:= Default(THeaderReader);
  UnitName:= pUnitName;
  Path:= pRow.S('path');
  Sha:= pRow.S('sha');
  UnitLine:= pRow.I('uline');
end;

{ the source lines, only when the file still holds the indexed text (same SHA-256); else none }
procedure THeaderReader.ReadSource;
begin
  if SourceRead then
    Exit;
  SourceRead:= True;
  try
    if FileExists(Path) and SameText(THashSHA2.GetHashStringFromFile(Path), Sha) then
      Source:= TFile.ReadAllLines(Path);  // dl:ok taint-path-traversal@0164 -- REVIEWED 2026-12-20 v210 N02: the path is files.path of the index the user opened, read only when its SHA-256 matches; the 15-hop weak chain runs through the store, not user input
  except  // dl:ok try-except-swallowed@f5ce -- REVIEWED 2026-12-20 v210 N02: the source is optional; without it the index alone decides, as when the file is missing
    on EStreamError do
      Source:= nil; { locked or unreadable: the index alone decides }
    on EInOutError do
      Source:= nil;
  end;
end;

{ a block above the unit heading is a header; one below it only while no code came before it (interface, uses) and no directive
  follows it on the next line (then it is about that directive). Without the source the index alone decides, as before }
function THeaderReader.HeadsTheUnit: Boolean;
begin
  if FirstLine <= UnitLine then
    Exit(True);
  ReadSource;
  Result:= (Source = nil) or not (CodeAfterHeading(Source, FirstLine, FirstCol) or DirectiveAt(Source, LastLine + 1));
end;

procedure THeaderReader.Flush;
begin
  if (Block <> '') and not HeadsTheUnit then
    Block:= '';
  if (Block <> '') and (Found.Kind <> eskDoc) then
    if Kind = KIND_DOC then
    begin
      var Doc:= TRegEx.Match(Block, '(?s)<summary>(.*?)</summary>');
      if Doc.Success and (DocText(Doc.Groups[1].Value) <> '') then
        Found:= MakeSummary(eskDoc, DocText(Doc.Groups[1].Value), '');
    end
    else if (Found.Kind = eskNone) and not Closed then
    begin
      var Text:= BlockSentence(Block, UnitName, Closed);
      if Text <> '' then
        Found:= MakeSummary(eskHeader, Text, '');
    end;
  Block:= '';
end;

procedure THeaderReader.Add(const pRow: TIndexRow);
begin
  if (pRow.S('kind') <> Kind) or (pRow.I('line') <> LastLine + 1) then
  begin
    Flush;
    FirstLine:= pRow.I('line');
    FirstCol:= pRow.I('col');
  end;
  Kind:= pRow.S('kind');
  LastLine:= pRow.I('last');
  Block:= Block + WithoutMarks(Kind, pRow.S('text')) + #10;
end;

{ ---- TModelReader }

constructor TModelReader.Create(const pDbPath: string);
begin
  inherited Create;
  FFiles:= TFileMap.Create;
  FForms:= TFileMap.Create;
  FClasses:= TDictionary<string, TClassPlace>.Create;
  FProgramFile:= EXPLORER_NONE;
  FIndex:= TChartsIndex.Create(pDbPath);
end;

destructor TModelReader.Destroy;
begin
  FIndex.Free;
  FClasses.Free;
  FForms.Free;
  FFiles.Free;
  inherited;
end;

{ every reader of rows goes through here, so each result is freed in one place }
procedure TModelReader.Each(const pSql: string; const pTake: TProc<TIndexRow>);
begin
  var Rows:= FIndex.Query(pSql);
  try
    for var R in Rows do
      pTake(R);
  finally
    Rows.Free;
  end;
end;

function ClassKey(pUnit: Integer; const pQName: string): string;
begin
  Result:= IntToStr(pUnit) + '|' + LowerCase(pQName);
end;

type
  { the folders of the units that the program files name }
  TOwnFolders = class
  private
    FFolders: TDictionary<string, Boolean>;   { small letters, closing backslash -> its subfolders belong to it }
    FPrograms: TList<string>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(const pPath: string; pIsProgram: Boolean);
    procedure Close;
    function Holds(const pPath: string): Boolean;
  end;

constructor TOwnFolders.Create;
begin
  inherited Create;
  FFolders:= TDictionary<string, Boolean>.Create;
  FPrograms:= TList<string>.Create;
end;

destructor TOwnFolders.Destroy;
begin
  FPrograms.Free;
  FFolders.Free;
  inherited;
end;

procedure TOwnFolders.Add(const pPath: string; pIsProgram: Boolean);
begin
  var Folder:= LowerCase(ExtractFilePath(pPath));
  FFolders.AddOrSetValue(Folder, True);
  if pIsProgram then
    FPrograms.Add(Folder);
end;

{ after the last Add: a folder above a program file loses its subfolders }
procedure TOwnFolders.Close;
begin
  for var Folder in FFolders.Keys.ToArray do
    for var Start in FPrograms do
      if (Folder <> Start) and Start.StartsWith(Folder) then
        FFolders[Folder]:= False;
end;

function TOwnFolders.Holds(const pPath: string): Boolean;
begin
  Result:= True;
  var Folder:= LowerCase(ExtractFilePath(pPath));
  for var Pair in FFolders do
    if (Folder = Pair.Key) or (Pair.Value and Folder.StartsWith(Pair.Key)) then
      Exit;
  Result:= False;
end;

{ the own units in their final order; FFiles maps a file id of the index to the position in Units }
procedure TModelReader.ReadUnits(var pModel: TExplorerModel);
type
  TOwn = record
    FileId, FormId: Integer;
    Kind: string;
    Item: TExplorerUnit;
  end;
begin
  var Own:= TList<TOwn>.Create;
  var Paths:= TList<string>.Create;
  var Members:= TDictionary<Integer, Boolean>.Create;
  var Folders:= TOwnFolders.Create;
  try
    Each(PROJECT_MEMBERS_SQL,
      procedure(pRow: TIndexRow)
      begin
        Members.AddOrSetValue(pRow.I('fid'), True);
      end);
    Each(SQL_DPROJ_MEMBERS,
      procedure(pRow: TIndexRow)
      begin
        Members.AddOrSetValue(pRow.I('fid'), True);
      end);
    Each(SQL_UNITS,
      procedure(pRow: TIndexRow)
      begin
        if Members.ContainsKey(pRow.I('fid')) and not InLibraryFolder(pRow.S('path')) then
          Folders.Add(pRow.S('path'), pRow.S('kind') <> 'unit');
      end);
    Folders.Close;
    var LeftOut:= 0;
    Each(SQL_UNITS,
      procedure(pRow: TIndexRow)
      begin
        var Path:= pRow.S('path');
        if InLibraryFolder(Path) or ((Members.Count > 0) and not Folders.Holds(Path)) then
        begin
          Inc(LeftOut);
          Exit;
        end;
        var Entry:= Default(TOwn);
        Entry.FileId:= pRow.I('fid');
        Entry.FormId:= pRow.I('form');
        Entry.Kind:= pRow.S('kind');
        Entry.Item.Name:= if pRow.S('qname') <> '' then pRow.S('qname') else pRow.S('name');
        Entry.Item.Path:= Path;
        Entry.Item.Line:= pRow.I('line');
        Entry.Item.Measures.Lines:= pRow.I('last');
        Entry.Item.Area:= EXPLORER_NONE;
        Own.Add(Entry);
        Paths.Add(Path);
      end);
    pModel.LeftOut:= LeftOut;
    if Own.Count = 0 then
      raise EExplorerNoUnits.Create('the index holds no unit of the project''s own code');
    pModel.Root:= CommonFolder(Paths);
    Own.Sort(TComparer<TOwn>.Construct(
      function(const pLeft, pRight: TOwn): Integer
      begin
        Result:= ComparePaths(pLeft.Item.Path, pRight.Item.Path);
        if Result = 0 then
          Result:= pLeft.Item.Line - pRight.Item.Line;
      end));
    SetLength(pModel.Units, Own.Count);
    for var Entry in Own do
      if not FFiles.ContainsKey(Entry.FileId) then
      begin
        var U:= FFiles.Count;
        pModel.Units[U]:= Entry.Item;
        pModel.Units[U].RelPath:= RelativePath(Entry.Item.Path, pModel.Root);
        FFiles.Add(Entry.FileId, U);
        if Entry.FormId <> 0 then
          FForms.AddOrSetValue(Entry.FormId, U);
        { the program file: the one named like the index, else the first by path }
        if (Entry.Kind <> 'unit') and ((pModel.Facts.ProgramUnit = EXPLORER_NONE) or
          (SameText(ChangeFileExt(ExtractFileName(Entry.Item.Path), ''), pModel.Project) and
          not SameText(ChangeFileExt(ExtractFileName(pModel.Units[pModel.Facts.ProgramUnit].Path), ''), pModel.Project))) then
        begin
          pModel.Facts.ProgramUnit:= U;
          FProgramFile:= Entry.FileId;
        end;
      end;
    SetLength(pModel.Units, FFiles.Count);
    pModel.Facts.FormCount:= FForms.Count;  // dl:ok assignment-narrows@9a25 -- REVIEWED 2026-12-20 v200 SELFLINT: the form count of one project, far below High(Integer)
  finally
    Folders.Free;
    Members.Free;
    Paths.Free;
    Own.Free;
  end;
end;

procedure TModelReader.ReadClasses(var pModel: TExplorerModel);
type
  TFound = record
    UnitIndex: Integer;
    Key: string;
    Item: TExplorerClass;
  end;
begin
  var Found:= TList<TFound>.Create;
  var Seen:= TDictionary<string, Boolean>.Create;
  try
    Each(SQL_CLASSES,
      procedure(pRow: TIndexRow)
      begin
        var Entry:= Default(TFound);
        if not FFiles.TryGetValue(pRow.I('fid'), Entry.UnitIndex) then
          Exit;
        Entry.Key:= ClassKey(Entry.UnitIndex, pRow.S('qname'));
        if not Seen.TryAdd(Entry.Key, True) then
          Exit;
        Entry.Item.Name:= pRow.S('name');
        Entry.Item.Kind:= pRow.S('kind');
        Entry.Item.Line:= pRow.I('line');
        Entry.Item.Members:= pRow.I('members');
        Found.Add(Entry);
      end);
    Found.Sort(TComparer<TFound>.Construct(
      function(const pLeft, pRight: TFound): Integer
      begin
        Result:= pLeft.UnitIndex - pRight.UnitIndex;
        if Result = 0 then
          Result:= pLeft.Item.Line - pRight.Item.Line;
        if Result = 0 then
          Result:= CompareStr(pLeft.Key, pRight.Key);
      end));
    for var Entry in Found do
    begin
      var Place: TClassPlace;
      Place.UnitIndex:= Entry.UnitIndex;
      Place.ClassIndex:= Length(pModel.Units[Entry.UnitIndex].Classes);
      FClasses.Add(Entry.Key, Place);
      pModel.Units[Entry.UnitIndex].Classes:= pModel.Units[Entry.UnitIndex].Classes + [Entry.Item];
    end;
  finally
    Seen.Free;
    Found.Free;
  end;
end;

procedure TModelReader.ReadLinks(var pModel: TExplorerModel);
begin
  var Links:= TDictionary<Int64, TExplorerLink>.Create;
  try
    var Count:= Length(pModel.Units);
    { adds one row to the link of its pair; a pair with a library unit is left out }
    var Merge: TProc<TIndexRow, Boolean>:=
      procedure(pRow: TIndexRow; pIsUses: Boolean)
      begin
        var F, T: Integer;
        if not (FFiles.TryGetValue(pRow.I('src'), F) and FFiles.TryGetValue(pRow.I('dst'), T)) then
          Exit;
        var Link: TExplorerLink;
        if not Links.TryGetValue(Int64(F) * Count + T, Link) then
        begin
          Link:= Default(TExplorerLink);
          Link.FromUnit:= F;
          Link.ToUnit:= T;
        end;
        if pIsUses then
        begin
          Link.UsesCount:= pRow.I('n');
          Link.FirstLine:= pRow.I('line');
        end
        else
          Link.Calls:= pRow.I('n');
        Links.AddOrSetValue(Int64(F) * Count + T, Link);
      end;
    Each(SQL_USES,
      procedure(pRow: TIndexRow)
      begin
        Merge(pRow, True);
      end);
    Each(SQL_CALLS,
      procedure(pRow: TIndexRow)
      begin
        Merge(pRow, False);
      end);
    pModel.Links:= Links.Values.ToArray;
  finally
    Links.Free;
  end;
  TArray.Sort<TExplorerLink>(pModel.Links, TComparer<TExplorerLink>.Construct(
    function(const pLeft, pRight: TExplorerLink): Integer
    begin
      Result:= pLeft.FromUnit - pRight.FromUnit;
      if Result = 0 then
        Result:= pLeft.ToUnit - pRight.ToUnit;
    end));
  for var Link in pModel.Links do
    if Link.UsesCount > 0 then
      Inc(pModel.Units[Link.ToUnit].Users);
end;

procedure TModelReader.ReadDocs(var pModel: TExplorerModel);
begin
  var Units:= pModel.Units; { the same array: a closure cannot hold a var parameter }
  Each(SQL_DOCS,
    procedure(pRow: TIndexRow)
    begin
      var U: Integer;
      if not FFiles.TryGetValue(pRow.I('fid'), U) then
        Exit;
      var Text:= DocText(pRow.S('summary'));
      if Text = '' then
        Exit;
      var Place: TClassPlace;
      if FClasses.TryGetValue(ClassKey(U, pRow.S('qname')), Place) then
      begin
        if Units[U].Classes[Place.ClassIndex].Summary.Kind = eskNone then
          Units[U].Classes[Place.ClassIndex].Summary:= MakeSummary(eskDoc, Text, '');
      end
      else if (Units[U].Summary.Kind = eskNone) and SameText(Units[U].Name, pRow.S('qname')) then
        Units[U].Summary:= MakeSummary(eskDoc, Text, '');
    end);
end;

procedure TModelReader.ReadHeaders(var pModel: TExplorerModel);
begin
  var Units:= pModel.Units;
  var Reader:= Default(THeaderReader);
  var Current:= EXPLORER_NONE;
  var Finish: TProc:=
    procedure
    begin
      if Current = EXPLORER_NONE then
        Exit;
      Reader.Flush;
      if Units[Current].Summary.Kind = eskNone then
        Units[Current].Summary:= Reader.Found;
    end;
  Each(SQL_HEADERS,
    procedure(pRow: TIndexRow)
    begin
      var U: Integer;
      if not FFiles.TryGetValue(pRow.I('fid'), U) then
        Exit;
      if U <> Current then
      begin
        Finish();
        Current:= U;
        Reader.Start(Units[U].Name, pRow);
      end;
      Reader.Add(pRow);
    end);
  Finish();
end;

{ the position of the class that a unit is about: named like the unit (TfrmOrders in uOrders, TStockList in Shop.Stock), an equal
  name first; else the only class. EXPLORER_NONE when there is none. An exception class says what went wrong, not what the unit does }
function MainClass(const pUnit: TExplorerUnit): Integer;
const
  LEAST_CORE = 4;
begin
  Result:= EXPLORER_NONE;
  var Core:= TRegEx.Replace(pUnit.Name.Substring(pUnit.Name.LastIndexOf('.') + 1), '^[a-z]{1,3}(?=[A-Z])', '');
  var Count:= 0;
  var Only:= EXPLORER_NONE;
  for var C:= 0 to High(pUnit.Classes) do
  begin
    var Name:= pUnit.Classes[C].Name;
    if TRegEx.IsMatch(Name, '^E[A-Z]') then
      Continue;
    Inc(Count);
    Only:= C;
    if SameText(TRegEx.Replace(Name, '^[TI](?:frm|dlg|dm|mc)?', ''), Core) then
      Exit(C);
    if (Result = EXPLORER_NONE) and (Length(Core) >= LEAST_CORE) and LowerCase(Name).Contains(LowerCase(Core)) then
      Result:= C;
  end;
  if (Result = EXPLORER_NONE) and (Count = 1) then
    Result:= Only;
end;

procedure SummariesFromClasses(var pModel: TExplorerModel);
const
  INNER_CLASS = '^(?:one|the state of one) (?:run|walk)\b'; { a helper with the name of its unit: 'One run of the question.' }
begin
  for var U:= 0 to High(pModel.Units) do
  begin
    var C:= MainClass(pModel.Units[U]);
    if (C = EXPLORER_NONE) or (pModel.Units[U].Summary.Kind = eskDoc) then
      Continue;
    var Item:= pModel.Units[U].Classes[C];
    if (Item.Summary.Kind = eskDoc) and not TRegEx.IsMatch(Item.Summary.Text, WORK_LOG) and
      not TRegEx.IsMatch(Item.Summary.Text, INNER_CLASS, [roIgnoreCase]) then
      pModel.Units[U].Summary:= MakeSummary(eskClass, Item.Summary.Text, Item.Name);
  end;
end;

{ markdown as plain text on one line }
function PlainMarkdown(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '!\[[^\]]*\]\([^)]*\)', '');
  Result:= TRegEx.Replace(Result, '\[([^\]]*)\]\([^)]*\)', '$1');
  Result:= TRegEx.Replace(Result, '</?[A-Za-z][^>]*>', ' ');
  Result:= TRegEx.Replace(Result.Replace('**', '').Replace('`', ''), '\s+', ' ').Trim([' ', '#']);
end;

procedure TModelReader.ReadReadme(var pModel: TExplorerModel);
begin
  var Folder:= if pModel.Facts.ProgramUnit = EXPLORER_NONE then pModel.Root
    else ExtractFilePath(pModel.Units[pModel.Facts.ProgramUnit].Path);
  var Title:= '';
  var Text:= '';
  var Closed:= False;
  Each(SQL_README,
    procedure(pRow: TIndexRow)
    begin
      if Closed or not SameText(ExtractFilePath(pRow.S('path')), Folder) then
        Exit;
      if pRow.S('kind') = 'md-heading' then
      begin
        Closed:= Title <> '';
        if not Closed then
          Title:= PlainMarkdown(pRow.S('text'));
      end
      else if Title <> '' then
      begin
        Text:= PlainMarkdown(pRow.S('text'));
        if HasLetter(Text) then
          Closed:= True
        else
          Text:= ''; { only pictures }
      end;
    end);
  pModel.Facts.ReadmeFile:= if Title <> '' then 'README.md' else '';
  pModel.Facts.ReadmeTitle:= Title;
  pModel.Facts.ReadmeText:= Text;
end;

{ whether the class descends from TDataModule, as far as the index knows its ancestors }
function TModelReader.IsDataModule(const pClass: string): Boolean;
const
  DATA_MODULE = 'TDataModule';
  MOST_LEVELS = 16;
begin
  var Name:= pClass;
  for var Level:= 1 to MOST_LEVELS do
  begin
    if SameText(Name, DATA_MODULE) then
      Exit(True);
    var Parent:= '';
    Each(Format(SQL_HERITAGE, [TChartsIndex.SqlText(Name)]),
      procedure(pRow: TIndexRow)
      begin
        if Parent = '' then
          Parent:= pRow.S('h').Split([','])[0].Trim(['(', ')', ' ']);
      end);
    if Parent = '' then
      Break;
    Name:= Parent.Substring(Parent.LastIndexOf('.') + 1);
  end;
  Result:= False;
end;

{ for a row that shows or runs something: the form, when exactly one own class with a .dfm has the name of the receiver }
function TModelReader.ShownForm(const pRow: TIndexRow; const pModel: TExplorerModel; out pForm: TExplorerForm): Boolean;
const
  CREATED = '^\(*\s*(?:\w+\.)*(\w+)\.Create\b';
begin
  pForm:= Default(TExplorerForm);
  pForm.UnitIndex:= EXPLORER_NONE;
  var TypeName:= pRow.S('rtype');
  if TypeName = '' then
  begin
    var Made:= TRegEx.Match(pRow.S('recv'), CREATED, [roIgnoreCase]);
    if Made.Success then
      TypeName:= Made.Groups[1].Value;
  end;
  TypeName:= TypeName.Substring(TypeName.LastIndexOf('.') + 1);
  for var U in FForms.Values.ToArray do
    for var C in pModel.Units[U].Classes do
      if SameText(C.Name, TypeName) then
      begin
        if pForm.UnitIndex <> EXPLORER_NONE then
          Exit(False);
        pForm.Name:= C.Name;
        pForm.UnitIndex:= U;
      end;
  Result:= pForm.UnitIndex <> EXPLORER_NONE;
end;

procedure TModelReader.ReadForms(var pModel: TExplorerModel);  // dl:ok too-many-exit-points@724b -- REVIEWED 2026-12-20 v200 SELFLINT: (6): each Exit declines one form kind before the window is counted; one flat guard sequence
const
  SHOW_MODAL = 'ShowModal';
  SHOWS: TArray<string> = [SHOW_MODAL, 'Show', 'Run', 'Execute'];
begin
  if FProgramFile = EXPLORER_NONE then
    Exit;
  var Events: TArray<Integer>;
  SetLength(Events, Length(pModel.Units));
  Each(SQL_EVENTS,
    procedure(pRow: TIndexRow)
    begin
      var U: Integer;
      if FForms.TryGetValue(pRow.I('form'), U) then
        Events[U]:= pRow.I('n');
    end);
  var Forms: TArray<TExplorerForm>;
  var Shown: TArray<TExplorerForm>;
  var ShownDone:= False;
  var Model:= pModel; { a closure cannot hold a var parameter }
  var Waiting:= False; { after Application.CreateForm( : the next name is the class }
  Each(Format(SQL_PROGRAM, [FProgramFile]),
    procedure(pRow: TIndexRow)
    begin
      var Name:= pRow.S('name');
      var Shows:= MatchText(Name, SHOWS) or (SameText(Name, 'Visible') and SameText(pRow.S('mode'), 'write'));
      if Shows and not ShownDone then
      begin
        var First: TExplorerForm;
        if ShownForm(pRow, Model, First) then
        begin
          First.WiredEvents:= Events[First.UnitIndex];
          Shown:= [First];
          ShownDone:= True;
        end
        else if SameText(Name, SHOW_MODAL) then
          ShownDone:= True; { a window opens here, but the index cannot say which }
      end;
      if pRow.S('kind') = 'member-access' then
        Exit;
      if pRow.S('kind') = 'call' then
      begin
        Waiting:= SameText(pRow.S('name'), 'CreateForm') and SameText(pRow.S('recv'), 'Application');
        Exit;
      end;
      if not Waiting or (pRow.S('skind') = '') then
        Exit;
      Waiting:= False;
      var Form:= Default(TExplorerForm);
      if (pRow.S('skind') <> 'class') or not FFiles.TryGetValue(pRow.I('fid'), Form.UnitIndex) then
        Exit;
      Form.Name:= pRow.S('sname');
      Form.WiredEvents:= Events[Form.UnitIndex];
      for var Known in Forms do
        if (Known.UnitIndex = Form.UnitIndex) and SameText(Known.Name, Form.Name) then
          Exit;
      Forms:= Forms + [Form];
    end);
  for var F:= 0 to High(Forms) do
    Forms[F].IsDataModule:= IsDataModule(Forms[F].Name);
  pModel.Facts.CreatedForms:= Forms;
  pModel.Facts.ShownForms:= Shown;
end;

{ the keys of a count, the largest count first, ties by position }
function MostUsed(const pCounts: TDictionary<Integer, Integer>; pMost: Integer): TArray<Integer>;
begin
  var Pairs:= pCounts.ToArray;
  TArray.Sort<TPair<Integer, Integer>>(Pairs, TComparer<TPair<Integer, Integer>>.Construct(
    function(const pLeft, pRight: TPair<Integer, Integer>): Integer
    begin
      Result:= pRight.Value - pLeft.Value;
      if Result = 0 then
        Result:= pLeft.Key - pRight.Key;
    end));
  Result:= nil;
  for var Pair in Copy(Pairs, 0, pMost) do
    Result:= Result + [Pair.Key];
end;

procedure TModelReader.ReadTables(var pModel: TExplorerModel);
begin
  var Users:= TObjectDictionary<string, TDictionary<Integer, Integer>>.Create([doOwnsValues]); { table -> unit -> routines }
  try
    Each(SQL_TABLES,
      procedure(pRow: TIndexRow)
      begin
        var U: Integer;
        if not FFiles.TryGetValue(pRow.I('fid'), U) then
          Exit;
        { since 2.1 a fact names every table; an older index names eight and ends with (+N more) }
        var Names:= TRegEx.Replace(pRow.S('r') + ',' + pRow.S('w'), '\(\+\d+ more\)', '').Split([',']);
        for var I:= 0 to High(Names) do
        begin
          Names[I]:= Names[I].Trim;
          if (Names[I] = '') or TRegEx.IsMatch(Names[I], SYSTEM_TABLE, [roIgnoreCase]) or
            (TArray.IndexOf<string>(Names, Names[I]) < I) then
            Continue;
          var Units: TDictionary<Integer, Integer>;
          if not Users.TryGetValue(Names[I], Units) then
          begin
            Units:= TDictionary<Integer, Integer>.Create;
            Users.Add(Names[I], Units);
          end;
          var Count: Integer;
          if not Units.TryGetValue(U, Count) then
            Count:= 0;
          Units.AddOrSetValue(U, Count + 1);
        end;
      end);
    var Tables: TArray<TExplorerTable>;
    for var Pair in Users do
    begin
      var Table: TExplorerTable;
      Table.Name:= Pair.Key;
      Table.Routines:= 0;
      for var Count in Pair.Value.Values do
        Inc(Table.Routines, Count);
      Table.Units:= MostUsed(Pair.Value, EXPLORER_TABLE_UNITS);
      Tables:= Tables + [Table];
    end;
    TArray.Sort<TExplorerTable>(Tables, TComparer<TExplorerTable>.Construct(
      function(const pLeft, pRight: TExplorerTable): Integer
      begin
        Result:= pRight.Routines - pLeft.Routines;
        if Result = 0 then
          Result:= CompareStr(pLeft.Name, pRight.Name);
      end));
    pModel.Facts.Tables:= Copy(Tables, 0, EXPLORER_TOP_FACTS);
  finally
    Users.Free;
  end;
end;

procedure TModelReader.ReadRoutines(var pModel: TExplorerModel);
begin
  var Found: TArray<TExplorerRoutine>;
  Each(SQL_ROUTINES,
    procedure(pRow: TIndexRow)
    begin
      var Routine: TExplorerRoutine;
      if (Length(Found) = EXPLORER_TOP_FACTS) or not FFiles.TryGetValue(pRow.I('fid'), Routine.UnitIndex) then
        Exit;
      Routine.Name:= pRow.S('qname');
      Routine.Line:= pRow.I('line');
      Routine.DecisionPoints:= pRow.I('n') - 1;
      Found:= Found + [Routine];
    end);
  pModel.Facts.Routines:= Found;
end;

{ the class of a routine is the longest part of its qualified name that is one; the rest is its name }
function TModelReader.CodePlace(const pUnit: TExplorerUnit; pUnitIndex: Integer; const pQName: string): TExplorerCode;
begin
  Result:= Default(TExplorerCode);
  Result.UnitIndex:= pUnitIndex;
  Result.ClassIndex:= EXPLORER_NONE;
  var Owner:= if pQName.StartsWith(pUnit.Name + '.', True) then pUnit.Name else '';
  var Cut:= pQName.LastIndexOf('.');
  while Cut > Length(Owner) do
  begin
    var Place: TClassPlace;
    if FClasses.TryGetValue(ClassKey(pUnitIndex, pQName.Substring(0, Cut)), Place) then
    begin
      Result.ClassIndex:= Place.ClassIndex;
      Owner:= pQName.Substring(0, Cut);
      Break;
    end;
    Cut:= pQName.LastIndexOf('.', Cut - 1);
  end;
  Result.Name:= (if Owner = '' then pQName else pQName.Substring(Length(Owner) + 1)).Replace(' ', '');
end;

procedure TModelReader.ReadCode(var pModel: TExplorerModel);
type
  TFound = record
    Id, Declared: Integer;
    Item: TExplorerCode;
  end;
begin
  var Units:= pModel.Units; { the same array: a closure cannot hold a var parameter }
  var Found:= TList<TFound>.Create;
  var Places:= TFileMap.Create; { symbol id -> position in Code }
  try
    Each(SQL_CODE,
      procedure(pRow: TIndexRow)
      begin
        var U: Integer;
        if not FFiles.TryGetValue(pRow.I('fid'), U) then
          Exit;
        var Entry: TFound;
        Entry.Id:= pRow.I('id');
        Entry.Declared:= pRow.I('decl');
        Entry.Item:= CodePlace(Units[U], U, pRow.S('qname'));
        Entry.Item.Line:= pRow.I('line');
        Entry.Item.BodyLines:= pRow.I('loc');
        Entry.Item.DecisionPoints:= if pRow.I('n') > 0 then pRow.I('n') - 1 else EXPLORER_NONE;
        if Entry.Item.DecisionPoints <> EXPLORER_NONE then
          Inc(Units[U].Measures.Routines);
        if Entry.Item.DecisionPoints > EXPLORER_MANY_DECISIONS then
          Inc(Units[U].Measures.Complex);
        Found.Add(Entry);
      end);
    Found.Sort(TComparer<TFound>.Construct(
      function(const pLeft, pRight: TFound): Integer
      begin
        Result:= pLeft.Item.UnitIndex - pRight.Item.UnitIndex;
        if Result = 0 then
          Result:= pLeft.Declared - pRight.Declared;
        if Result = 0 then
          Result:= pLeft.Item.Line - pRight.Item.Line;
        if Result = 0 then
          Result:= CompareStr(pLeft.Item.Name, pRight.Item.Name);
      end));
    SetLength(pModel.Code, Found.Count);
    for var I:= 0 to Found.Count - 1 do
    begin
      pModel.Code[I]:= Found[I].Item;
      Places.Add(Found[I].Id, I);
    end;
    ReadCodeCalls(pModel, Places);
  finally
    Places.Free;
    Found.Free;
  end;
end;

procedure TModelReader.ReadCodeCalls(var pModel: TExplorerModel; const pPlaces: TFileMap);
begin
  var Code:= pModel.Code;
  Each(SQL_CODE_CALLS,
    procedure(pRow: TIndexRow)
    begin
      var Source, Target: Integer;
      if pPlaces.TryGetValue(pRow.I('src'), Source) and pPlaces.TryGetValue(pRow.I('dst'), Target) then
        Code[Source].Calls:= Code[Source].Calls + [Target];
    end);
  for var I:= 0 to High(Code) do  // dl:ok index-loop-to-for-in@8793 -- REVIEWED 2026-12-20 Sort needs a variable; a for-in element is read-only
    TArray.Sort<Integer>(Code[I].Calls);
end;

procedure TModelReader.Fill(var pModel: TExplorerModel);
begin
  { INTROFIX: the project is named after its .dproj / .dpr (the index's project_tag), not after the database file }
  var Tag:= '';
  Each(SQL_PROJECT_TAG,
    procedure(pRow: TIndexRow)
    begin
      Tag:= Trim(pRow.S('value'));
    end);
  if Tag <> '' then pModel.Project:= Tag;
  var Fingerprint:= '';
  Each(SQL_FINGERPRINT,
    procedure(pRow: TIndexRow)
    begin
      Fingerprint:= pRow.S('value');
    end);
  pModel.Fingerprint:= Fingerprint;
  var Indexed: Int64:= 0;
  Each(SQL_INDEXED,
    procedure(pRow: TIndexRow)
    begin
      Indexed:= StrToInt64Def(pRow.S('t'), 0);
    end);
  pModel.IndexedUnix:= Indexed;
  ReadUnits(pModel);
  ReadClasses(pModel);
  ReadLinks(pModel);
  ReadCode(pModel);
  ReadDocs(pModel);
  ReadHeaders(pModel);
  SummariesFromClasses(pModel); { goes before an ordinary comment, not before the unit's own DocInsight text }
  ReadReadme(pModel);
  ReadForms(pModel);
  ReadTables(pModel);
  ReadRoutines(pModel);
end;

function LoadExplorerModel(const pDbPath: string): TExplorerModel;
begin
  Result:= Default(TExplorerModel);
  Result.Project:= ChangeFileExt(ExtractFileName(pDbPath), '');
  Result.Facts.ProgramUnit:= EXPLORER_NONE;
  var Reader:= TModelReader.Create(pDbPath);
  try
    Reader.Fill(Result);
  finally
    Reader.Free;
  end;
end;

end.
