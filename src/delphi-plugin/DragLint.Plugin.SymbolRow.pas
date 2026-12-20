unit DragLint.Plugin.SymbolRow;

{ v158 SMALL item 4: the pure row parser of the Symbol Search panel (no VCL, no I/O).
  The panel runs `drag-lint query --name <text>` and reads one result per line. The engine prints
    <kind> <name padded to 30> <qualified name + signature>  (<file>:<line>)[tags]  [forward at line N] [place=<p>]
  The location is NOT the last field: the engine appends `[impl a-b]`, `forward at line N` and (1.56) `place=<p>`
  after it, and the header, separator and `N match(es)` lines carry no location at all.
  tests\PlugPanelTests.dpr pins the parser on lines a real engine printed. }

interface

type
  /// <summary>One parsed result row of `drag-lint query --name`.</summary>
  TSymbolRow = record
    /// <summary>Symbol kind as the engine prints it (first column).</summary>
    Kind: string;
    /// <summary>Qualified name, without the signature (third column, up to its first space).</summary>
    QName: string;
    /// <summary>Absolute path of the declaring file.</summary>
    FilePath: string;
    /// <summary>1-based declaration line; always above 0 for a parsed row.</summary>
    Line: Integer;
  end;

/// <summary>Parses one output line of `drag-lint query --name`.</summary>
/// <param name="pLine">One line, as printed (leading and trailing blanks are ignored).</param>
/// <param name="pRow">The parsed row; unspecified when the result is False.</param>
/// <returns>True when the line is a symbol row with a `(file:line)` location; False for the header,
/// the separator, notes and the `N match(es)` summary.</returns>
/// <remarks>Pure. The location is the LAST `  (file:digits)` group, wherever the suffixes
/// (`[impl a-b]`, `forward at line N`, `place=<p>`) sit after it.</remarks>
function ParseSymbolRow(const pLine: string; out pRow: TSymbolRow): Boolean;

type
  /// <summary>Where the typed letters must sit in a symbol name (Symbol Search selector, 1.70).</summary>
  /// <remarks>smmAnywhere = *A*B*C* (the letters in this order, anything between; the default),
  /// smmContains = *ABC*, smmStarts = ABC*. All case-insensitive; the name is matched, never the unit or path.</remarks>
  TSymbolMatchMode = (smmAnywhere, smmContains, smmStarts);

const
  /// <summary>Rows the Symbol Search list shows; the query asks for one more to know the list was cut.</summary>
  SYMBOL_RESULT_CAP = 100;
  /// <summary>Columns BuildSymbolSql selects: kind, name, qualified_name, path, start_line.</summary>
  SQL_ROW_COLUMNS = 5;
  /// <summary>1.71 NAMESTABLE: rows of the rarest trigram above which a contains scans symbol_names instead.</summary>
  /// <remarks>Measured on the Win64 library (2.36 M symbols, 0.74 M names): the scan of symbol_names costs 60-100 ms
  /// whatever the text; the trigram tier costs about 3.5 ms per 1,000 rows of its trigram (create, 50 k: 140-160 ms).</remarks>
  NAME_SCAN_ABOVE = 20000;

/// <summary>Builds the read-only SQL the Symbol Search box runs (`drag-lint sql --query ... --json`).</summary>
/// <param name="pText">What the user typed; trimmed, quotes dropped. Blank gives an empty string.</param>
/// <param name="pMode">Match position; one typed letter always means smmStarts.</param>
/// <param name="pNames">True (default): the slow tiers scan symbol_names (1.71, one row per distinct name) instead
/// of symbols. False: the 1.70 statement, for an index without that table (see SymbolSqlNeedsFallback).</param>
/// <returns>One SELECT of kind, name, qualified_name, path, start_line over the symbols whose NAME matches, ranked
/// BEFORE the limit: exact name, starts with, contains, letters at word starts (OT finds OrderTotal), the rest;
/// shorter names first inside a group, then the name, then the symbol id; LIMIT SYMBOL_RESULT_CAP + 1.</returns>
/// <remarks>Pure. The LIKE wildcards % and _ in the text are escaped (escape character !), so they match themselves.
/// The SQL has no double quote, so it survives a quoted command-line argument.
/// 1.70 LIBSPEED2: one tier per rank instead of one scan of every name (2.36 M in the Win64 library): starts-with
/// reads the name index, contains of 3+ letters reads symbol_trigrams (a scan while its fill is owed), and the scan
/// for the remaining rows runs only when those tiers leave the list short. Same rows as the single scan
/// (tests\dltester\areas\v170blibspeed2, DLT.V170blibspeed2.SymbolSql).
/// 1.71 NAMESTABLE: the letters-in-order tier, two-letter text and a contains whose rarest trigram is common (above
/// NAME_SCAN_ABOVE rows, or the trigram fill is owed) pick at most SYMBOL_RESULT_CAP + 1 names from symbol_names
/// (0.74 M rows in the library, not 2.36 M) and then read their symbols through the name index. Same rows: each name
/// has at least one symbol, so the first SYMBOL_RESULT_CAP + 1 rows lie within the first that many names
/// (tests\dltester\areas\v170bnamestable).
/// 2.0 FACTSPEED: the table is believed only while schema_meta.symbol_names_upto is the highest symbols.id; an engine
/// that does not know it (1.70) may have written the index since. A tier that reads the table then ends the statement
/// with an error, and the caller asks the fallback statement (SymbolSqlNeedsFallback): slower, never short.</remarks>
function BuildSymbolSql(const pText: string; pMode: TSymbolMatchMode; pNames: Boolean = True): string;

/// <summary>True when a `drag-lint sql` answer says the index has no symbol_names table (built before 1.71), or one
/// that an engine not knowing it has left behind the symbols.</summary>
/// <param name="pOutput">The engine's output (stdout + stderr) for a BuildSymbolSql statement.</param>
/// <returns>True when the caller must run BuildSymbolSql(.., False) on that index instead.</returns>
/// <remarks>Pure. Matches SQLite's "no such table: symbol_names" and the "malformed JSON" BuildSymbolSql provokes.</remarks>
function SymbolSqlNeedsFallback(const pOutput: string): Boolean;

/// <summary>Reads the rows of a `drag-lint sql --json` answer built by BuildSymbolSql.</summary>
/// <param name="pJson">The engine's sql/1 document.</param>
/// <param name="pRows">The parsed rows, in the engine's (ranked) order.</param>
/// <returns>True when pJson is a sql/1 document (also with zero rows); False otherwise.</returns>
function ParseSymbolSqlRows(const pJson: string; out pRows: TArray<TSymbolRow>): Boolean;
/// <summary>The qualified name of the one symbol a `query --name <x> --exact --json` answer lists.</summary>
/// <param name="pOutput">Standard output of the verb; text around the JSON array (notes) is ignored.</param>
/// <returns>The qualified_name when every row carries the same one; an empty string for no row, several different
/// qualified names (ambiguous: the caller keeps the bare name) or output that is no JSON array.</returns>
/// <remarks>Pure. 1.70 SAFEDELETE-PREFILL: Safe Delete and Enum Helper prefill this instead of the bare identifier.</remarks>
function ParseUniqueQName(const pOutput: string): string;
/// <summary>The rule of the first finding on one line in a `drag-lint lint --json` answer.</summary>
/// <param name="pOutput">Standard output of `lint <file> --json` (a bare JSON array; text around it is ignored).</param>
/// <param name="pLine">1-based source line.</param>
/// <returns>The `rule` of the first finding whose start_line is pLine; an empty string when there is none.</returns>
/// <remarks>Pure. 1.70 ALLOW-PREFILL: the fallback when the editor's diagnostic cache holds no finding for the caret line.</remarks>
function RuleAtLineFromLintJson(const pOutput: string; pLine: Integer): string;
/// <summary>Every database named in a ` --db "a" --db "b"` argument tail, project databases first, library last.</summary>
/// <param name="pDbArgs">The argument tail the Symbol Search box was given.</param>
/// <returns>The paths in the order they are searched: the non-library databases in their given order, then the
/// platform libraries (file name starting `library`), which are slow and shown late. Empty when there is no --db.</returns>
/// <remarks>Pure. 1.70: the box searches every database the old `query --name` call passed, one `sql` run each.</remarks>
function SplitSearchDbs(const pDbArgs: string): TArray<string>;

/// <summary>The short label shown in the Index column for a database path (its file name without extension).</summary>
function SearchDbLabel(const pDbPath: string): string;
implementation

uses
  System.SysUtils, System.StrUtils, System.JSON;

function ParseSymbolRow(const pLine: string; out pRow: TSymbolRow): Boolean;
const
  LOC_OPEN = '  (';
var
  LText    : string;
  LHead    : string;
  LInside  : string;
  LOpen    : Integer;
  LMark    : Integer;
  LClose   : Integer;
  LColon   : Integer;
  LLine    : Integer;
  LGap     : Integer;
begin
  pRow:= Default(TSymbolRow);
  Result:= False;
  LText:= Trim(pLine);
  LOpen:= Length(LText) + 1;
  while LOpen > 1 do
  begin
    LOpen:= LastDelimiter('(', Copy(LText, 1, LOpen - 1));
    if LOpen = 0 then Exit;
    LMark:= LOpen - Length(LOC_OPEN) + 1;
    if (LMark < 1) or (Copy(LText, LMark, Length(LOC_OPEN)) <> LOC_OPEN) then Continue;
    LClose:= PosEx(')', LText, LOpen);
    if LClose = 0 then Continue;
    LInside:= Copy(LText, LOpen + 1, LClose - LOpen - 1);
    LColon:= LastDelimiter(':', LInside);
    if LColon <= 1 then Continue;
    LLine:= StrToIntDef(Copy(LInside, LColon + 1, MaxInt), -1);
    if LLine < 0 then Continue;
    LHead:= Trim(Copy(LText, 1, LMark - 1));
    LGap:= Pos(' ', LHead);
    if LGap = 0 then Exit;
    pRow.Kind:= Copy(LHead, 1, LGap - 1);
    LHead:= TrimLeft(Copy(LHead, LGap + 1, MaxInt));
    LGap:= Pos(' ', LHead);
    if LGap = 0 then Exit;
    LHead:= TrimLeft(Copy(LHead, LGap + 1, MaxInt));
    LGap:= Pos(' ', LHead);
    pRow.QName:= if LGap = 0 then LHead else Copy(LHead, 1, LGap - 1);
    pRow.FilePath:= Copy(LInside, 1, LColon - 1);
    pRow.Line:= LLine;
    Exit(pRow.QName <> '');
  end;
end;

{ Escapes one typed character for a LIKE pattern with ESCAPE '!'; a single quote is doubled for the SQL literal. }
function LikeChar(pCh: Char): string;
begin
  if CharInSet(pCh, ['%', '_', '!']) then Result:= '!' + pCh
  else if pCh = '''' then Result:= ''''''
  else Result:= pCh;
end;

function SymbolSqlNeedsFallback(const pOutput: string): Boolean;
begin
  Result:= ContainsText(pOutput, 'no such table: symbol_names') or ContainsText(pOutput, 'malformed JSON');
end;

function BuildSymbolSql(const pText: string; pMode: TSymbolMatchMode; pNames: Boolean): string;
const
  LIMIT_ONE_MORE = SYMBOL_RESULT_CAP + 1;
  TRIGRAM_LEN    = 3;
  OWED           = 'EXISTS (SELECT 1 FROM schema_meta WHERE key = ''trigram_fill_pending'')';
  UPTO           = '(SELECT value FROM schema_meta WHERE key = ''symbol_names_upto'')';
  HIGHEST        = '(SELECT CAST(coalesce(max(id), 0) AS TEXT) FROM symbols)';
  { 1, or the statement ends with the error 'malformed JSON': SQL has no other way to refuse an answer. A subquery,
    so it is asked once and not per name }
  SETTLED        = '(SELECT CASE WHEN ' + UPTO + ' IS ' + HIGHEST + ' THEN 1 ELSE json(''symbol_names is not settled'') END)';
  ORDER_KEY      = ' ORDER BY r, length(name), name, id LIMIT ';
  NAME_KEY       = ' ORDER BY r, length(name), name LIMIT ';
var
  LText    : string;
  LLike    : string;
  LRaw     : string;
  LGlob    : string;
  LAnywhere: string;
  LCh      : Char;
  LCap     : string;
  LTier    : string;
  LPrefix  : string;
  LGrams   : string;
  LGram    : string;
  LTiers   : string;
  LCounted : string;
  LCol     : string;
  LScan    : string;
  LRare    : string;
  LScanned : string;
  LAFull   : string;

  { The rank of a name: exact, starts with, contains, letters at word starts (GLOB), the rest. }
  function RankOf(const pCol: string): string;
  begin
    Result:= 'CASE WHEN ' + pCol + ' = ''' + LRaw + ''' COLLATE NOCASE THEN 0'
      + ' WHEN ' + pCol + ' LIKE ''' + LLike + '%'' ESCAPE ''!'' THEN 1'
      + ' WHEN ' + pCol + ' LIKE ''%' + LLike + '%'' ESCAPE ''!'' THEN 2'
      + ' WHEN ' + pCol + ' GLOB ''' + LGlob + ''' THEN 3 ELSE 4 END';
  end;

  { One scan tier named pName (r, id, name rows): over symbol_names, its best names then their symbols; without
    pNames over symbols. pWhere tests LCol, pLimit is the tier's LIMIT expression. }
  function ScanTier(const pName, pWhere, pLimit: string): string;
  begin
    if not pNames then Exit(', ' + pName + ' AS (' + LTier + pWhere + ORDER_KEY + pLimit + ')');
    Result:= ', ' + pName + 'names AS (SELECT ' + RankOf('n.name') + ' AS r, n.name FROM symbol_names n WHERE ' + SETTLED
      + ' AND' + pWhere + NAME_KEY + pLimit + '), ' + pName + ' AS (SELECT x.r, s.id, s.name FROM ' + pName + 'names x'
      + ' JOIN symbols s ON s.name = x.name)';
  end;

begin
  LText:= LowerCase(Trim(StringReplace(pText, '"', '', [rfReplaceAll])));
  if LText = '' then Exit('');
  if Length(LText) = 1 then pMode:= smmStarts;
  LLike:= '';
  LRaw:= StringReplace(LText, '''', '''''', [rfReplaceAll]);
  LAnywhere:= '%';
  LGlob:= '*';
  for LCh in LText do
  begin
    LLike:= LLike + LikeChar(LCh);  // dl:ok concat-in-loop@f95b -- REVIEWED 2026-12-17 NITS: the loop runs over the typed text (a few characters), not over data
    LAnywhere:= LAnywhere + LikeChar(LCh) + '%';
    LGlob:= LGlob + (if CharInSet(LCh, ['a'..'z']) then UpperCase(LCh) else '[' + (if LCh = '''' then '''''' else LCh) + ']') + '*';
  end;
  { 1.70 LIBSPEED2: tiers instead of one scan of every name. LIKE and = COLLATE NOCASE fold ASCII case exactly as
    lower() did, so the ranks are the old ones; LIKE 'x%' reads idx_symbols_name_nocase. Each tier keeps its best
    LIMIT_ONE_MORE rows; a scan tier's LIMIT is 0 (SQLite then skips it) when the tiers above already fill the list. }
  LCap:= IntToStr(LIMIT_ONE_MORE);
  LTier:= 'SELECT ' + RankOf('s.name') + ' AS r, s.id, s.name FROM symbols s WHERE ';
  LPrefix:= 's.name LIKE ''' + LLike + '%'' ESCAPE ''!''';
  { 1.71 NAMESTABLE: a scan tier reads symbol_names (its best LIMIT_ONE_MORE names) and then their symbols through
    idx_symbols_name; without pNames it scans symbols as 1.70 did. LCol is the scanned name column. }
  LCol:= if pNames then 'n.name' else 's.name';
  LScan:= ' ' + LCol + ' LIKE ''';
  Result:= 'WITH a AS (' + LTier + LPrefix + ORDER_KEY + LCap + ')';
  LTiers:= 'SELECT * FROM a';
  if pMode <> smmStarts then
    if Length(LText) >= TRIGRAM_LEN then
    begin
      { contains: the names holding the rarest trigram of the text; a scan while the trigram fill is owed, and
        (pNames) when that trigram is common enough for the names scan to be cheaper }
      LGrams:= '';
      for var I: Integer:= 1 to Length(LText) - TRIGRAM_LEN + 1 do
      begin
        LGram:= '(''' + StringReplace(Copy(LText, I, TRIGRAM_LEN), '''', '''''', [rfReplaceAll]) + ''')';
        if not LGrams.Contains(LGram) then LGrams:= LGrams + (if LGrams = '' then '' else ',') + LGram;
      end;
      if pNames then
      begin
        Result:= Result + ', g AS (SELECT column1 AS tg, (SELECT count(*) FROM symbol_trigrams WHERE trigram = column1)'
          + ' AS n FROM (VALUES ' + LGrams + ') ORDER BY n LIMIT 1)';
        LRare:= '(SELECT tg FROM g)';
        LScanned:= '(' + OWED + ' OR (SELECT n FROM g) > ' + IntToStr(NAME_SCAN_ABOVE) + ')';
      end
      else
      begin
        LRare:= '(SELECT column1 FROM (VALUES ' + LGrams + ') ORDER BY (SELECT count(*) FROM symbol_trigrams'
          + ' WHERE trigram = column1) LIMIT 1)';
        LScanned:= OWED;
      end;
      { 1.71 NAMESTABLE: every row of a ranks before every contains row, so a full a leaves no room for b or o }
      LAFull:= '(SELECT count(*) FROM a) >= ' + LCap;
      Result:= Result + ', b AS (' + LTier + 's.id IN (SELECT symbol_id FROM symbol_trigrams WHERE trigram = ' + LRare + ')'
        + ' AND s.name LIKE ''%' + LLike + '%'' ESCAPE ''!'' AND NOT ' + LPrefix
        + ORDER_KEY + '(CASE WHEN ' + LAFull + ' OR ' + LScanned + ' THEN 0 ELSE ' + LCap + ' END))'
        + ScanTier('o', LScan + '%' + LLike + '%'' ESCAPE ''!'' AND NOT' + LScan + LLike + '%'' ESCAPE ''!''',
                   '(CASE WHEN ' + LAFull + ' THEN 0 WHEN ' + LScanned + ' THEN ' + LCap + ' ELSE 0 END)');
      LTiers:= LTiers + ' UNION ALL SELECT * FROM b UNION ALL SELECT * FROM o';
      if pMode = smmAnywhere then
      begin
        { the letters in order, not adjacent: a scan, only when the list is not full yet }
        LCounted:= '(SELECT count(*) FROM a) + (SELECT count(*) FROM b) + (SELECT count(*) FROM o)';
        Result:= Result + ScanTier('c', LScan + LAnywhere + ''' ESCAPE ''!'' AND NOT' + LScan + '%' + LLike + '%'' ESCAPE ''!''',
          '(CASE WHEN ' + LCounted + ' < ' + LCap + ' THEN ' + LCap + ' ELSE 0 END)');
        LTiers:= LTiers + ' UNION ALL SELECT * FROM c';
      end;
    end
    else
    begin
      { two letters have no trigram: one scan for every row that does not start with them }
      Result:= Result + ScanTier('c', LScan + (if pMode = smmContains then '%' + LLike + '%' else LAnywhere)
        + ''' ESCAPE ''!'' AND NOT' + LScan + LLike + '%'' ESCAPE ''!''',
        '(CASE WHEN (SELECT count(*) FROM a) < ' + LCap + ' THEN ' + LCap + ' ELSE 0 END)');
      LTiers:= LTiers + ' UNION ALL SELECT * FROM c';
    end;
  Result:= Result + ', m AS (SELECT * FROM (' + LTiers + ')' + ORDER_KEY + LCap + ')'
    + ' SELECT s.kind, s.name, s.qualified_name, f.path, s.start_line FROM m JOIN symbols s ON s.id = m.id'
    + ' JOIN files f ON f.id = s.file_id ORDER BY m.r, length(m.name), m.name, m.id';
end;

function ParseSymbolSqlRows(const pJson: string; out pRows: TArray<TSymbolRow>): Boolean;
var
  LDoc : TJSONValue;
  LRows: TJSONArray;
  LRow : TJSONArray;
  I    : Integer;
begin
  SetLength(pRows, 0);
  Result:= False;
  LDoc:= TJSONObject.ParseJSONValue(pJson);
  try
    if LDoc is not TJSONObject then Exit;
    if not TJSONObject(LDoc).TryGetValue<TJSONArray>('rows', LRows) then Exit;
    Result:= True;
    for I:= 0 to LRows.Count - 1 do  // dl:ok index-loop-to-for-in@3db8 -- REVIEWED 2026-12-17 NITS: the index is used to fill pRows[High]
    begin
      if LRows.Items[I] is not TJSONArray then Continue;
      LRow:= TJSONArray(LRows.Items[I]);
      if LRow.Count < SQL_ROW_COLUMNS then Continue;
      SetLength(pRows, Length(pRows) + 1);  // dl:ok setlength-in-loop@9178 -- REVIEWED 2026-12-17 NITS: one row per result, at most SYMBOL_RESULT_CAP + 1 rows
      pRows[High(pRows)].Kind    := LRow.Items[0].Value;
      pRows[High(pRows)].QName   := LRow.Items[2].Value;
      pRows[High(pRows)].FilePath:= LRow.Items[3].Value;
      pRows[High(pRows)].Line    := StrToIntDef(LRow.Items[4].Value, 0);
    end;
  finally
    LDoc.Free;
  end;
end;
function ParseUniqueQName(const pOutput: string): string;
var
  LFrom: Integer;
  LTo  : Integer;
  LDoc : TJSONValue;
  LArr : TJSONArray;
  LName: string;
  I    : Integer;
begin
  Result:= '';
  LFrom:= Pos('[', pOutput);
  LTo:= LastDelimiter(']', pOutput);
  if (LFrom = 0) or (LTo <= LFrom) then Exit;
  LDoc:= TJSONObject.ParseJSONValue(Copy(pOutput, LFrom, LTo - LFrom + 1));
  try
    if LDoc is not TJSONArray then Exit;
    LArr:= TJSONArray(LDoc);
    for I:= 0 to LArr.Count - 1 do  // dl:ok index-loop-to-for-in@ebac -- REVIEWED 2026-12-17 NITS: the index is compared with the previous element
    begin
      if LArr.Items[I] is not TJSONObject then Exit('');
      LName:= TJSONObject(LArr.Items[I]).GetValue<string>('qualified_name', '');
      if LName = '' then Exit('');
      if Result = '' then Result:= LName
      else if not SameText(Result, LName) then Exit('');
    end;
  finally
    LDoc.Free;
  end;
end;
function RuleAtLineFromLintJson(const pOutput: string; pLine: Integer): string;
var
  LFrom: Integer;
  LTo  : Integer;
  LDoc : TJSONValue;
  LArr : TJSONArray;
  LObj : TJSONObject;
  I    : Integer;
begin
  Result:= '';
  LFrom:= Pos('[', pOutput);
  LTo:= LastDelimiter(']', pOutput);
  if (LFrom = 0) or (LTo <= LFrom) then Exit;
  LDoc:= TJSONObject.ParseJSONValue(Copy(pOutput, LFrom, LTo - LFrom + 1));
  try
    if LDoc is not TJSONArray then Exit;
    LArr:= TJSONArray(LDoc);
    for I:= 0 to LArr.Count - 1 do  // dl:ok index-loop-to-for-in@ebac -- REVIEWED 2026-12-17 NITS: the index is the loop bound of a multi-position scan
    begin
      if LArr.Items[I] is not TJSONObject then Continue;
      LObj:= TJSONObject(LArr.Items[I]);
      if LObj.GetValue<Integer>('start_line', 0) = pLine then Exit(LObj.GetValue<string>('rule', ''));
    end;
  finally
    LDoc.Free;
  end;
end;
function SearchDbLabel(const pDbPath: string): string;
begin
  Result:= ChangeFileExt(ExtractFileName(pDbPath), '');
end;

function SplitSearchDbs(const pDbArgs: string): TArray<string>;
const
  DB_OPEN = '--db "';
var
  LAt   : Integer;
  LEnd  : Integer;
  LPath : string;
  LLibs : TArray<string>;
begin
  SetLength(Result, 0);
  SetLength(LLibs, 0);
  LAt:= Pos(DB_OPEN, pDbArgs);
  while LAt > 0 do
  begin
    Inc(LAt, Length(DB_OPEN));
    LEnd:= PosEx('"', pDbArgs, LAt);
    if LEnd = 0 then Break;
    LPath:= Copy(pDbArgs, LAt, LEnd - LAt);
    if LPath <> '' then
      if StartsText('library', SearchDbLabel(LPath)) then LLibs:= LLibs + [LPath]
      else Result:= Result + [LPath];
    LAt:= PosEx(DB_OPEN, pDbArgs, LEnd);
  end;
  Result:= Result + LLibs;
end;
end.
