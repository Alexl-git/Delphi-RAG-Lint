unit DRagLint.CLI.Sql;

// ---------------------------------------------------------------------------
// The ``sql`` verb (lane v1511 SPLIT T07). Moved verbatim out of DRagLint.CLI.
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.CLI.Common;

/// <summary>drag-lint sql: runs ONE read-only SQL statement against an index
/// and prints the result set as text or JSON. Enforces at the SQLite engine --
/// not by inspecting the query text -- that nothing but a read can happen: an
/// authorizer denies ATTACH/PRAGMA/DDL/writes, a progress handler caps
/// wall-clock time, and the connection is already query_only.</summary>
/// <param name="AArgs">Parsed CLI args. SqlQuery (--query) or InFile (--file)
/// supplies the statement -- exactly one of the two; DbPath/DbPaths[0] names
/// the index; Limit caps rows (default 200, but no cap with --output; an
/// explicit `--limit 0`, i.e. LimitGiven with Limit = 0, prints every row); TimeoutMs caps wall-clock time
/// (default 10000); Format='json' or AsJson selects JSON; Output redirects to
/// a file.</param>
/// <returns>0 on success; 2 for a usage error (no query, both sources, more
/// than one statement, missing or absent --db) and when the time cap stops the query (no
/// answer was produced -- GitHub #17, 1.52); 1 when the guard refuses the query or SQLite
/// rejects it.</returns>
/// <remarks>
/// Strictly read-only. The row cap is REPORTED when it truncates --
/// a silent cap reads as "that is all the data there is" (151 RB-B diffed 200 of
/// 1226 rows). The JSON carries `truncated`, `row_limit` (0 = no cap; `row_cap`
/// is the same value, kept for sql/1 readers) and `total_rows`: the rows past
/// the cap are COUNTED, not fetched into the answer, and `total_rows` is null
/// when the time cap stopped that count. A truncated JSON or --output answer
/// also prints one NOTE on stderr; the text grid says it in its footer.
/// An answer of any size is written block by block, never built as one string (the RTL's string
/// helpers break at 2^30 and 2^31 characters). Nothing reaches stdout or --output before the query has finished; a failure while writing ends with
/// a non-zero exit code and no partial --output file.
/// Pinned by DLTester areas t4bs3 (row cap) and v169sqlcrash (size).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: Cardinal, DRagLint.CLI.Common.AddStalenessPairs, DRagLint.CLI.Common.ExplicitDbsExist, DRagLint.CLI.Common.WriteStdoutDocument/1, DRagLint.CLI.Sql.DoSql.CellJson, DRagLint.CLI.Sql.DoSql.CellText, DRagLint.CLI.Sql.GridSource, DRagLint.CLI.Sql.JsonSource, DRagLint.CLI.Sql.SqlTotalRowsPhrase, DRagLint.CLI.Sql.WriteSqlUsage (+35 more)</para>
/// <para>Returns: 2; 1; 0</para>
/// <para>Complexity: 48 (cyclomatic, outer body), 382 lines (full implementation)</para>
/// <para>Catches: Exception (re-raise); Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.Common.AddStalenessPairs"/>
/// <seealso cref="DRagLint.CLI.Common.ExplicitDbsExist"/>
/// <seealso cref="DRagLint.CLI.Common.WriteStdoutDocument"/>
/// <seealso cref="DRagLint.CLI.Sql.DoSql.CellJson"/>
/// <seealso cref="DRagLint.CLI.Sql.DoSql.CellText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DoSql(const AArgs: TArgs): Integer;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Core.JsonFile, { JsonDocText }
  Winapi.Windows, DRagLint.Core.OutputEncoding, System.SysUtils, System.Classes, System.IOUtils,
  System.JSON, System.DateUtils, System.Generics.Collections, System.SyncObjs, System.Math, Data.DB,
  FireDAC.Comp.Client, FireDAC.Stan.Async, FireDAC.Stan.Param, FireDAC.Stan.Option, FireDAC.DApt, TreeSitter,
  DRagLint.CLI.JsonGuard, DRagLint.CLI.Unreadable, DRagLint.Storage.SQLite, DRagLint.Storage.IndexAge, DRagLint.Sql.Guarded,
  DRagLint.Sql.StoppableFunctions, { instr, replace and trim on a long value, inside the time cap }
  DRagLint.Sql.Deadline,           { LIKE, GLOB and every other call that nothing can stop }
  FireDAC.Phys.SQLiteWrapper;

const
  LIMIT_LENGTH    = 0;      { SQLITE_LIMIT_LENGTH }
  JSON_INDENT     = 2;      { the indentation of the whole JSON answer }
  JSON_ROW_INDENT = '    '; { one element of the top-level `rows` array: two levels of JSON_INDENT }

/// <summary>The "how many rows were there" half of the sql row-cap notices.</summary>
/// <param name="ATotalRows">Rows the statement returned in all; -1 when the
/// count past the cap was stopped (time cap).</param>
/// <returns>"1226 in all", or "the total is unknown (the count was stopped by
/// --timeout-ms)".</returns>
function SqlTotalRowsPhrase(ATotalRows: Integer): string;
begin
  Result:= if ATotalRows < 0 then 'the total is unknown (the count was stopped by --timeout-ms)'
           else System.SysUtils.Format('%d in all', [ATotalRows]);
end; // function

{ The text grid: header, rule, one line per row, then the footer. Only the CELLS are held in memory. The padded
  lines are made while they are written, because padding can make the grid far larger than its data: one wide cell
  widens every row, and the whole grid in one string crashed (1.68.3: EIntOverflow past 2^30 characters, an access
  violation past 2^31). }
function GridSource(const AColNames: TArray<string>; ACells: TList<TArray<string>>; const AFooter: string): TTextSource;
var
  Names : TArray<string> ;
  Footer: string         ;
  Widths: TArray<Integer>;
begin
  Names:= AColNames;
  Footer:= AFooter;
  SetLength(Widths, Length(Names));
  for var c:= 0 to High(Names) do Widths[c]:= Length(Names[c]);
  for var Row in ACells do
    for var c:= 0 to High(Row) do
      if Length(Row[c]) > Widths[c] then Widths[c]:= Length(Row[c]);

  Result:= procedure(const pEmit: TTextEmit)
    var
      Line: TStringBuilder;
      Rule: TArray<string>;

      procedure EmitLine(const AValues: TArray<string>);
      begin
        Line.Clear;
        for var c:= 0 to Min(High(AValues), High(Widths)) do { a row has one value per column }
        begin
          if c > 0 then Line.Append('  ');
          Line.Append(AValues[c].PadRight(Widths[c]));
        end;
        pEmit(Line.ToString.TrimRight);
        pEmit(sLineBreak);
      end;

    begin
      Line:= TStringBuilder.Create;
      try
        SetLength(Rule, Length(Widths));
        for var c:= 0 to High(Widths) do Rule[c]:= StringOfChar('-', Widths[c]);
        EmitLine(Names);
        EmitLine(Rule);
        for var Row in ACells do EmitLine(Row);
        pEmit(Footer);
      finally
        Line.Free;
      end;
    end;
end;

{ The JSON answer. AEnvelope is the formatted document whose `rows` array holds the one string ARowsMark (nothing when
  there are no rows); the formatted rows are written in its place. }
function JsonSource(const AEnvelope, ARowsMark: string; ARows: TList<string>): TTextSource;
var
  Before, After, Mark: string;
  At: Integer;
begin
  Before:= AEnvelope;
  After:= '';
  if ARows.Count > 0 then
  begin
    Mark:= '"' + ARowsMark + '"';
    At:= Pos(Mark, AEnvelope);
    { no Assert: the compiler would put the path of this file into the program }
    if At <= 0 then raise EAssertionFailed.Create('sql: the rows mark is missing from the JSON envelope');
    Before:= Copy(AEnvelope, 1, At - 1);
    After:= Copy(AEnvelope, At + Length(Mark), MaxInt);
  end;
  Result:= procedure(const pEmit: TTextEmit)
    begin
      pEmit(Before);
      for var r:= 0 to ARows.Count - 1 do
      begin
        if r > 0 then pEmit(',' + sLineBreak + JSON_ROW_INDENT);
        pEmit(ARows[r]);
      end;
      pEmit(After);
    end;
end;

{ The usage text of a call without a statement; names the missing --query when the statement stands there without it. }
procedure WriteSqlUsage(const AArgs: TArgs);
begin
  if (AArgs.Path <> '') and not AArgs.PathFromConfig then
    Writeln(ErrOutput, 'ERROR: --query is missing before the statement (or --file before the name of a file): ', AArgs.Path);
  Writeln(ErrOutput, 'Usage: drag-lint sql --query "SELECT ..." --db <file.sqlite> [--json] [--limit N | --max-rows N] [--timeout-ms N] [--output <file>]');
  Writeln(ErrOutput, '       drag-lint sql --file <q.sql>       --db <file.sqlite> [--json] [--limit N | --max-rows N] [--timeout-ms N]');
  Writeln(ErrOutput, 'Read-only: ONE SELECT. ATTACH, PRAGMA, DDL and every write are refused by an sqlite3 authorizer.');
end;

{ The sentence of a statement that the time cap stopped. }
function StoppedText(pTimeoutMs: Integer; const pCap: string): string;
begin
  Result:= System.SysUtils.Format('stopped after %s s, no complete answer -- %s', [FormatFloat('0.###', pTimeoutMs / MSecsPerSec, TFormatSettings.Invariant), pCap]);
end;

{ 2.17: what --json writes to stdout for a stopped statement; empty output read as "no rows". Without `rows` on purpose: an
  empty list would read the same. }
function NoAnswerJson(const pDb, pMessage: string; pTimeoutMs: Integer): string;
begin
  var Doc:= TJSONObject.Create;
  try
    Doc.AddPair('schema', 'sql/1');
    Doc.AddPair('db', pDb);
    Doc.AddPair('error', 'time-cap');
    Doc.AddPair('message', pMessage);
    Doc.AddPair('timeout_ms', TJSONNumber.Create(pTimeoutMs));
    Result:= Doc.ToJSON;
  finally
    Doc.Free;
  end;
end;

function DoSql(const AArgs: TArgs): Integer;  // dl:ok cyclomatic-complexity@02fa, method-too-long@c951, too-many-exit-points@be02, cognitive-complexity@734a -- REVIEWED 2026-12-26 W5-3: 307 lines, cyclomatic 46 and cognitive 66 after the merge of two changes, the reason stands; REVIEWED 2026-12-15 SQL-CRASH: cyclomatic-complexity measured cyclomatic complexity 43 (max 30), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a); method-too-long measured 297 lines (max 250), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a); too-many-exit-points measured 10 Exit statements (max 5), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a); REVIEWED 2026-12-23 DLSELFFIX24: re-read after the routine/line changed, the reasoning above still holds
const
  DEFAULT_ROW_CAP    = 200  ;
  DEFAULT_TIMEOUT_MS = 10000;
  DEADLINE_GRACE_MS  = 500; { how long SQLite may take to stop by itself before the process is ended }
  EXIT_STOPPED       = 2;
var
  DbPath   : string            ;
  SqlText  : string            ;
  Reason   : string            ;
  RowCap   : Integer           ;
  TimeoutMs: Integer           ;
  UseJson  : Boolean           ;
  Store    : TSQLiteSymbolStore;
  Conn     : TFDConnection     ;
  Guard    : TSqlGuard         ;
  Functions: TStoppableSqlFunctions;
  Q        : TFDQuery          ;
  Cells    : TList<TArray<string>>; { the text answer }
  RowTexts : TList<string>     ; { the JSON answer: each row formatted at its final indentation }
  RowVals  : TArray<string>    ;
  ColNames : TArray<string>    ;
  ColTypes : TArray<string>    ;
  c        : Integer           ;
  r        : Integer           ;
  Source   : TTextSource       ;
  Footer   : string            ;
  RowsMark : string            ;
  Truncated: Boolean           ;
  TotalRows: Integer           ; { -1 = the count past the cap was stopped }
  ElapsedMs: Int64             ;
  Failure  : string            ;
  Refused  : Boolean           ;
  TimedOut : Boolean           ;
  JRoot    : TJSONObject       ;
  JCols    : TJSONArray        ;
  JCol     : TJSONObject       ;
  JRows    : TJSONArray        ;
  JRow     : TJSONArray        ;

  { One cell, rendered for the TEXT grid. Newlines and tabs are escaped rather
    than emitted, so one row stays one line and the column alignment below
    means what it looks like. NULL is spelled out, not blanked -- '' and NULL
    are different answers and a blank cell cannot tell them apart. }
  function CellText(AField: TField): string;
  begin
    if AField.IsNull then Exit('NULL');
    if AField.DataType in [ftBlob, ftBytes, ftVarBytes, ftGraphic] then
      Exit(System.SysUtils.Format('<blob %d bytes>', [Length(AField.AsBytes)]));
    Result:= AField.AsString;
    Result:= StringReplace(Result, #13#10, '\n', [rfReplaceAll]);
    Result:= StringReplace(Result, #10   , '\n', [rfReplaceAll]);
    Result:= StringReplace(Result, #13   , '\n', [rfReplaceAll]);
    Result:= StringReplace(Result, #9    , '\t', [rfReplaceAll]);
  end;

  { The same cell as JSON. The TYPE is preserved: an id that comes back as the
    string "12" instead of the number 12 is exactly the difference that makes a
    consumer's join silently match nothing. }
  function CellJson(AField: TField): TJSONValue;
  begin
    if AField.IsNull then Exit(TJSONNull.Create);
    case AField.DataType of
      ftShortint, ftByte, ftSmallint, ftWord, ftInteger, ftLongWord, ftLargeint:
        Result:= TJSONNumber.Create(AField.AsLargeInt);
      ftFloat, ftSingle, ftExtended, ftCurrency, ftBCD, ftFMTBcd:
        Result:= TJSONNumber.Create(AField.AsFloat);
      ftBoolean:
        Result:= TJSONBool.Create(AField.AsBoolean);
      ftBlob, ftBytes, ftVarBytes, ftGraphic:
        Result:= TJSONString.Create(System.SysUtils.Format('<blob %d bytes>', [Length(AField.AsBytes)]));
    else
      Result:= TJSONString.Create(AField.AsString);
    end;
  end;

begin
  if AArgs.TimeoutMs < 0 then
  begin
    Writeln(ErrOutput, 'ERROR: --timeout-ms must be a whole number of milliseconds, 1 or more.');
    Exit(2);
  end;
  if not ExplicitDbsExist(AArgs, 'sql') then Exit(2);
  { ---- the statement: exactly one source ---------------------------------- }
  SqlText:= AArgs.SqlQuery;
  if (SqlText <> '') and (AArgs.InFile <> '') then
  begin
    Writeln(ErrOutput, 'ERROR: pass either --query or --file, not both.');
    Exit(2);
  end;
  if (SqlText = '') and (AArgs.InFile <> '') then
  begin
    if not TFile.Exists(AArgs.InFile) then
    begin
      Writeln(ErrOutput, 'ERROR: query file not found: ', AArgs.InFile);
      Exit(2);
    end;
    SqlText:= TSourceFile.ReadAllText(AArgs.InFile);
  end;
  if Trim(SqlText) = '' then
  begin
    WriteSqlUsage(AArgs);
    Exit(2);
  end;

  if not IsSingleStatement(SqlText, Reason) then
  begin
    Writeln(ErrOutput, 'ERROR: ', Reason, '. drag-lint sql runs exactly one statement.');
    Exit(2);
  end;

  { ---- the index ---------------------------------------------------------- }
  DbPath:= if Length(AArgs.DbPaths) > 0 then AArgs.DbPaths[0] else AArgs.DbPath;
  if DbPath = '' then
  begin
    Writeln(ErrOutput, 'ERROR: --db is required. Resolve it with "drag-lint resolve-dbs --project <x.dproj>" or "--in <x.pas>".');
    Exit(2);
  end;

  { A reader's open no longer CREATES an absent file (ConnectReadOnly opens
    READWRITE without CREATE, FireDAC.Phys.SQLiteWrapper.pas:2040), but it
    RAISES "unable to open database file", an unhelpful message for a wrong
    --db. Before that open mode it created one -- the trap that left a 4096-byte
    drag-lint.sqlite in an arbitrary directory and reported it as a valid,
    empty index. This existence check turns both into the actionable
    "database not found", exit 2. }
  if not TFile.Exists(DbPath) then
  begin
    Writeln(ErrOutput, 'ERROR: database not found: ', DbPath);
    Writeln(ErrOutput, 'Resolve it with "drag-lint resolve-dbs --project <x.dproj>" or "--in <x.pas>".');
    Exit(2);
  end;

  UseJson:= AArgs.AsJson or SameText(AArgs.Format, 'json');
  RowCap := if (AArgs.MaxRows > 0) and not AArgs.LimitGiven then AArgs.MaxRows else AArgs.Limit; // 2.11: --max-rows, as the other commands call it
  { O8: an EXPLICIT `--limit 0` lifts the cap; a missing or negative --limit
    keeps the default. RowCap = 0 is reported as "no cap". }
  if (RowCap < 0) or ((RowCap = 0) and not AArgs.LimitGiven) then RowCap:= DEFAULT_ROW_CAP;
  { --output is the full-dump route (GR3 FOUND-152b): without --limit it writes
    EVERY row; the 200 cap protects a terminal, not a file. }
  if (AArgs.Output <> '') and not AArgs.LimitGiven then RowCap:= 0;
  TimeoutMs:= AArgs.TimeoutMs;
  if TimeoutMs <= 0 then TimeoutMs:= DEFAULT_TIMEOUT_MS;

  Truncated:= False;
  TotalRows:= 0;
  Failure  := '';
  Refused  := False;
  TimedOut := False;
  SetLength(ColNames, 0);
  SetLength(ColTypes, 0);
  r:= 0;
  RowTexts:= TList<string>.Create;
  Cells:= TList<TArray<string>>.Create;
  try
    Functions:= nil;
    Store:= TSQLiteSymbolStore.Create(DbPath, {AReadOnly=}True);
    try
      Conn:= Store.GetConnection;

      { FAIL CLOSED. If the authorizer cannot be installed the query does not
        run -- proceeding would be a silent downgrade of the only control that
        blocks ATTACH. }
      Guard:= nil;
      var Deadline: TSqlDeadline:= nil;
      try
        try
          Guard:= TSqlGuard.Create(Conn, TimeoutMs);
          var CapText: string:= StoppedText(TimeoutMs, Guard.CapMessage);
          Deadline:= TSqlDeadline.Create(Cardinal(TimeoutMs) + DEADLINE_GRACE_MS, 'ERROR: ' + CapText, EXIT_STOPPED,
            procedure { stdout is held in two files until the command ends (Unreadable inside JsonGuard): the end of the process would throw them away }
            begin
              if UseJson then Writeln(NoAnswerJson(DbPath, CapText, TimeoutMs));
              EndJsonGuard(EndReadWatch(EXIT_STOPPED));
            end);
          { SQLite asks the guard between its steps, never inside a function: one instr on a long value ran past the cap. }
          var Native: TSQLiteDatabase:= TObject(Conn.CliObj) as TSQLiteDatabase;
          Functions:= TStoppableSqlFunctions.Create(Native, Native.Limits[LIMIT_LENGTH],
            function: Boolean begin Result:= Guard.Expired; end);
        except
          on E: Exception do
          begin
            if (E is not ESqlGuardError) and (E is not ENotSupportedException) then raise;
            Writeln(ErrOutput, 'ERROR: ', E.Message);
            Writeln(ErrOutput, 'Refusing to run the query without its guard.');
            Exit(1);
          end;
        end; // try

        Q:= TFDQuery.Create(nil);
        try
          Q.Connection:= Conn;
          { fmOnDemand is the row cap ENFORCED AT THE ENGINE. FireDAC's default
            fmAll would materialise the whole result set before the first row
            was ever seen, which is precisely the case the cap exists for; on
            demand, the loop below simply stops asking and the rest is never
            fetched.

            RecsMax IS NOT USED, and that is a correctness fix rather than a
            preference. Setting it makes FireDAC append its OWN "LIMIT n" to the
            statement, so a query that already ends in LIMIT compiles as
            "... LIMIT 2 LIMIT 201" and dies with `near "LIMIT": syntax error`.
            LIMIT is the first thing anyone writes in an ad-hoc query, so that
            would have broken the common case while every test without a LIMIT
            passed. Measured, not reasoned about. }
          Q.FetchOptions.Mode      := fmOnDemand;
          Q.FetchOptions.RowsetSize:= 100;
          { One pass forward: without this the query keeps every row it has fetched, a second copy of the answer. }
          Q.FetchOptions.Unidirectional:= True;
          { v156 IDX-U: the text is the caller's SQL, verbatim. FireDAC's preprocessor would read `&name` as a macro (and
            replace it with its empty value) and `:name` as a parameter; a LIKE '%a&b%' came back as '%ab%'. }
          Q.ResourceOptions.MacroCreate:= False;
          Q.ResourceOptions.MacroExpand:= False;
          Q.SQL.Text:= SqlText;
          try
            Q.Open;

            SetLength(ColNames, Q.FieldCount);
            SetLength(ColTypes, Q.FieldCount);
            for c:= 0 to Q.FieldCount - 1 do
            begin
              ColNames[c]:= Q.Fields[c].FieldName;
              ColTypes[c]:= FieldTypeNames[Q.Fields[c].DataType];
            end;

            r:= 0;
            while (not Q.Eof) and ((RowCap = 0) or (r < RowCap)) do
            begin
              if UseJson then
              begin
                JRow:= TJSONArray.Create;
                try
                  for c:= 0 to Q.FieldCount - 1 do JRow.AddElement(CellJson(Q.Fields[c]));
                  { a line break INSIDE a value is escaped, so every sLineBreak here is the formatter's own }
                  RowTexts.Add(JsonDocText(JRow, JSON_INDENT).Replace(sLineBreak, sLineBreak + JSON_ROW_INDENT));
                finally
                  JRow.Free;
                end; // try
              end
              else
              begin
                RowVals:= nil; { a fresh array: the list keeps the previous one }
                SetLength(RowVals, Q.FieldCount);
                for c:= 0 to Q.FieldCount - 1 do RowVals[c]:= CellText(Q.Fields[c]);
                Cells.Add(RowVals);
              end;
              Inc(r);
              Q.Next;
            end;
            Truncated:= not Q.Eof;
            TotalRows:= r;
            { O8: COUNT the rest so the answer can say how much it left out.
              Rows are stepped over, never added to the answer. The guard's
              time cap still applies; if it stops the count, the rows already
              read stand and total_rows is reported unknown (-1 -> null). }
            if Truncated then
            try
              while not Q.Eof do
              begin
                Inc(TotalRows);
                Q.Next;
              end;
            except
              on Exception do TotalRows:= -1; { best effort: reported as total_rows null }
            end; // try
          except
            on E: Exception do
            begin
              TimedOut:= Guard.TimedOut;
              Refused := Guard.Denied or TimedOut;
              Failure:= if Refused then Guard.Explain
                        else if E is EIndexTooOld then EIndexTooOld(E).SqlError + ' -- ' + E.Message { the caller's own SQL: name the table too }
                        else E.Message;
            end;
          end; // try
        finally
          Q.Free;
        end; // try

        ElapsedMs:= Guard.ElapsedMs;
      finally
        Deadline.Free; { first: the answer is written after this block }
        Guard.Free;
      end; // try
    finally
      Store.Free;
      Functions.Free; { SQLite calls into it as long as the connection lives }
    end; // try

    { ---- failure ---------------------------------------------------------- }
    if Failure <> '' then
    begin
      if TimedOut then Failure:= StoppedText(TimeoutMs, Failure);
      if Refused then
      begin
        { A time cap and an authorizer denial are DIFFERENT answers and must not
          share a footer: telling someone whose slow query was interrupted that
          "drag-lint sql is read-only" sends them looking for a write they never
          wrote. }
        if TimedOut then
          Writeln(ErrOutput, 'ERROR: ', Failure)
        else
        begin
          Writeln(ErrOutput, 'ERROR: refused -- ', Failure);
          Writeln(ErrOutput, 'drag-lint sql is read-only: ONE SELECT, no ATTACH, no PRAGMA, no DDL, no writes.');
        end;
      end
      else
      begin
        Writeln(ErrOutput, 'ERROR: ', Failure);
        Writeln(ErrOutput, System.SysUtils.Format(
          'Run "drag-lint schema --db %s --format json" for the real tables, columns and their allowed values.', [DbPath]));
      end;
      if TimedOut and UseJson then Writeln(NoAnswerJson(DbPath, Failure, TimeoutMs));
      { GitHub #17 (owner ruling 1.52): a query stopped by the time cap produced NO answer --
        exit 2, the convention's "nothing was answered" code (docs\AI-USAGE.md, exit-code table),
        never 1, which a script reads as "nothing matched". }
      if TimedOut then Exit(2);
      Exit(1);
    end;

    { ---- success ---------------------------------------------------------- }
    if UseJson then
    begin
      JRoot:= TJSONObject.Create;
      try
        JRoot.AddPair('schema', 'sql/1');
        JRoot.AddPair('db'    , DbPath  );
        JCols:= TJSONArray.Create;
        for c:= 0 to High(ColNames) do
        begin
          JCol:= TJSONObject.Create;
          JCol.AddPair('name', ColNames[c]);
          JCol.AddPair('type', ColTypes[c]);
          JCols.AddElement(JCol);
        end;
        JRoot.AddPair('columns', JCols);

        { Rows are ARRAYS, positionally matching `columns`, not objects. Two
          reasons, both load-bearing: a query may legitimately return two
          columns with the same name (SELECT a.id, b.id) and an object would
          silently lose one; and repeating every key on every row is pure token
          cost for the consumer this verb exists to serve. }
        JRows:= TJSONArray.Create;
        JRoot.AddPair('rows', JRows);
        { The rows are not put into the document: as one string they have the size limit GridSource avoids. A mark
          no value can equal holds their place and JsonSource writes them there. }
        RowsMark:= TGUID.NewGuid.ToString;
        if r > 0 then JRows.Add(RowsMark);

        JRoot.AddPair('row_count' , TJSONNumber.Create(r));
        JRoot.AddPair('truncated' , TJSONBool  .Create(Truncated)    );
        if TotalRows >= 0 then JRoot.AddPair('total_rows', TJSONNumber.Create(TotalRows))
        else JRoot.AddPair('total_rows', TJSONNull.Create);
        JRoot.AddPair('row_limit' , TJSONNumber.Create(RowCap)       );
        AddStalenessPairs(JRoot, DbPath); { ENG-3 }
        JRoot.AddPair('row_cap'   , TJSONNumber.Create(RowCap)       );
        JRoot.AddPair('timeout_ms', TJSONNumber.Create(TimeoutMs)    );
        JRoot.AddPair('elapsed_ms', TJSONNumber.Create(ElapsedMs)    );
        Source:= JsonSource(JsonDocText(JRoot, JSON_INDENT), RowsMark, RowTexts);
      finally
        JRoot.Free;
      end; // try
    end
    else
    begin
      Footer:= System.SysUtils.Format('%d row(s) in %d ms', [r, ElapsedMs]) + sLineBreak;
      { NEVER a silent cap: a truncated answer that does not say so reads as
        the complete answer, and the reader draws a conclusion from data that
        was cut off. }
      if Truncated then
        Footer:= Footer + System.SysUtils.Format(
          '-- ROW CAP REACHED at %d rows; %s. Pass --limit N (--limit 0 = every row).',
          [RowCap, SqlTotalRowsPhrase(TotalRows)]) + sLineBreak;
      Source:= GridSource(ColNames, Cells, Footer);
    end; // else

    { O8: a JSON or --output answer is read by a program or lands in a file, so
      its truncation is ALSO said on stderr, where a human running it sees it. }
    if Truncated and (UseJson or (AArgs.Output <> '')) then
      Writeln(ErrOutput, System.SysUtils.Format(
        'NOTE: sql row cap reached -- %d row(s) printed; %s. Pass --limit N (--limit 0 = every row).',
        [RowCap, SqlTotalRowsPhrase(TotalRows)]));
    if AArgs.Output <> '' then WriteOutputFile(AArgs.Output, Source)
    else WriteStdoutDocument( // after every stderr byte (T2i R18)
      procedure(const pEmit: TTextEmit)
      begin
        Source(pEmit);
        pEmit(sLineBreak);
      end);
  finally
    RowTexts.Free;
    Cells.Free;
  end; // try
  Result:= 0;
end; // function

end.
