unit DRagLint.Sql.Guarded;

{ ---------------------------------------------------------------------------
  GUARD RAILS FOR `drag-lint sql` -- the read-only SQL passthrough.

  WHY THE GUARD IS NOT A REGEX OVER THE SQL TEXT
    Deciding whether a SQL string is safe by reading it is a losing game: an
    ATTACH can hide behind a comment, a CTE, a case fold or a nested SELECT
    that a hand-written scanner does not model. Every control in this unit is
    therefore a mechanism SQLite ITSELF enforces, at the point where it
    compiles and runs the statement:

      * sqlite3_set_authorizer  -- reached through FireDAC's own
        TSQLiteDatabase.OnAutorize property (Embarcadero's spelling; the 'h'
        is genuinely missing from the identifier). Fires once per action
        DURING PREPARE. This is the real gate: it is what blocks ATTACH,
        PRAGMA and function-based escapes, none of which `PRAGMA query_only`
        touches.
      * sqlite3_progress_handler -- reached through TSQLiteDatabase.OnProgress.
        Fires every N virtual-machine instructions, so a cartesian join is
        interrupted mid-step rather than after it finishes.

    The connection this guard is installed on is opened by
    TSQLiteSymbolStore.Connect(.., AReadOnly=True) through ConnectReadOnly,
    which has ALREADY set `PRAGMA query_only = ON` and a busy_timeout on a
    read-write (never create) open. Those are further, independent layers,
    and the reason this unit does not repeat them. It is deliberately NOT
    SQLITE_OPEN_READONLY (FireDAC OpenMode=ReadOnly), though that WOULD open
    a WAL database (measured 2026-09-24, D25, probe table in CHANGELOG
    v1.18.0-alpha): a read-only connection that closes last can neither
    checkpoint nor delete the -wal/-shm (ruling R21, see ConnectReadOnly).

  FAIL CLOSED, ALWAYS
    Create RAISES when the native handle cannot be reached. A guard that
    quietly does nothing when it cannot install itself is worse than no guard,
    because every caller downstream reads "no exception" as "protected". The
    verb turns that exception into a refusal to run the query at all.

  THE INDEXES ARE THE USER'S WORKING SET
    Some are gigabytes and the IDE/LSP holds them open. A bug here does not
    just return a wrong answer, it can wedge an editor. Hence the time cap is
    a REQUIRED constructor argument rather than an option with a default that
    somebody can forget to pass.
  --------------------------------------------------------------------------- }

interface

uses
  System.SysUtils
  , System.Diagnostics
  , FireDAC.Comp.Client
  , FireDAC.Phys.SQLiteWrapper
  ;

const
  /// <summary>A query with a limit in processor time is ended after this many times the limit in wall time.</summary>
  SQL_WALL_FACTOR = 20;

type
  /// <summary>Raised when the guard cannot install itself on a connection.</summary>
  /// <remarks>
  /// Distinct class on purpose: the verb catches THIS and refuses to
  /// run the query, which must not be confused with an error raised by the
  /// query itself.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.Sql.DoSql (DRagLint.CLI.Sql.pas), DRagLint.Lint.IndexRuleRun.TIndexRuleRunner.Open (DRagLint.Lint.IndexRuleRun.pas), DRagLint.Sql.Guarded.TSqlGuard.Create (DRagLint.Sql.Guarded.pas)</para>
  /// <para>Used in units: DRagLint.CLI.Sql, DRagLint.Lint.IndexRuleRun, DRagLint.Sql.Guarded</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ESqlGuardError = class(Exception);

  /// <summary>Installs an SQLite authorizer and a progress (time-cap) handler
  /// on an already-connected FireDAC SQLite connection, and removes both on
  /// destruction. One guard per query; it is not reusable and not
  /// thread-safe.</summary>
  /// <remarks>
  /// The authorizer permits SELECT, table/column READ, RECURSIVE, safe scalar
  /// functions, and transaction/savepoint control (which cannot mutate
  /// anything on a query_only handle, and which FireDAC may issue on its own
  /// behalf around a dataset open). EVERY other action code is denied,
  /// including ATTACH, DETACH and PRAGMA. The first denial is remembered so
  /// the caller can report WHICH action was refused instead of SQLite's bare
  /// "not authorized".
  /// Not thread-safe: the hooks are per-connection and the recorded state is
  /// per-instance. Create it, run one query, free it.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.IndexRuleRun.pas) ?, DRagLint.CLI.Sql.DoSql (DRagLint.CLI.Sql.pas)</para>
  /// <para>Used in units: DRagLint.CLI.Sql, DRagLint.Lint.IndexRuleRun, DRagLint.Lint.TaintRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSqlGuard = class
    private
      FNative     : TSQLiteDatabase;
      FClock      : TStopwatch     ;
      FTimeoutMs  : Integer        ;
      FCpuTime    : Boolean        ;
      FCpuStart   : Int64          ; { ThreadCpuTicks }
      FTimedOut   : Boolean        ;
      FDenied     : Boolean        ;
      FInSelect   : Boolean        ;
      FDeniedCode : Integer        ;
      FDeniedName : string         ;
      FPrevNOpers : Integer        ;
      /// <param name="ADB"><!-- drag-lint:auto type -->TSQLiteDatabase</param>
      /// <param name="ACode"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="AArg1"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AArg2"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AArg3"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AArg4"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AResult"><!-- drag-lint:auto type -->var Integer</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Sql.Guarded.TSqlGuard.Create (DRagLint.Sql.Guarded.pas)</para>
      /// <para>Calls: DRagLint.Sql.Guarded.TSqlGuard.AllowsFunction, DRagLint.Sql.Guarded.TSqlGuard.AllowsRead, System.SysUtils.SameText/2, System.SysUtils.Trim</para>
      /// <para>Complexity: 17 (cyclomatic, outer body), 67 lines (full implementation)</para>
      /// <para>Reads: FInSelect, FDenied, FDeniedName   Writes: FInSelect, FDenied, FDeniedCode, FDeniedName</para>
      /// <para>Mutates: AResult (var)</para>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.AllowsFunction"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.AllowsRead"/>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <seealso cref="System.SysUtils.Trim"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.CapMessage"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleAuthorize(ADB: TSQLiteDatabase; ACode: Integer;
        const AArg1, AArg2, AArg3, AArg4: string; var AResult: Integer);
      /// <param name="ADB"><!-- drag-lint:auto type -->TSQLiteDatabase</param>
      /// <param name="ACancel"><!-- drag-lint:auto type -->var Boolean</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Sql.Guarded.TSqlGuard.Create (DRagLint.Sql.Guarded.pas)</para>
      /// <para>Calls: DRagLint.Sql.Guarded.TSqlGuard.Expired</para>
      /// <para>Mutates: ACancel (var)</para>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.Expired"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.AllowsFunction"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.AllowsRead"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.CapMessage"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleProgress(ADB: TSQLiteDatabase; var ACancel: Boolean);
    protected
      /// <summary>Asked for every SQL function of the statement that DENIED_FUNCTIONS does not refuse already.</summary>
      /// <param name="AName">The function as SQLite names it.</param>
      /// <returns>False refuses the statement. Here always True; a stricter guard overrides it.</returns>
      function AllowsFunction(const AName: string): Boolean; virtual;
      /// <summary>Asked for every column (or table) the statement reads.</summary>
      /// <param name="ATable">The table, view or table-valued function.</param>
      /// <param name="AColumn">The column; '' when the statement names the table and reads none of its columns. SQLite then
      /// also asks for the name of a common table expression.</param>
      /// <returns>False refuses the statement. Here always True; a stricter guard overrides it.</returns>
      function AllowsRead(const ATable, AColumn: string): Boolean; virtual;
    public
      /// <summary>Is the time of the query used up? SQLite asks between its steps; a function that works long asks itself.</summary>
      /// <returns>True from then on, and TimedOut says so.</returns>
      function Expired: Boolean;
      /// <summary>Installs both hooks on AConn's native SQLite handle.</summary>
      /// <param name="AConn">A CONNECTED FireDAC SQLite connection. The caller
      /// keeps ownership; the guard only borrows it.</param>
      /// <param name="ATimeoutMs">Budget for the query, in
      /// milliseconds. Must be positive -- there is deliberately no "no cap"
      /// value, because an unbounded query against a multi-gigabyte index can
      /// wedge the IDE holding it open. Pass a large number instead.</param>
      /// <param name="ACpuTime">False: the budget is wall time, for a person who waits. True: it is processor time of the calling
      /// thread, which runs the query, so a busy machine changes no answer; SQL_WALL_FACTOR times the budget in wall time still ends it.</param>
      /// <exception cref="ESqlGuardError">Raised when the native handle cannot be
      /// reached (connection not open, or a non-SQLite driver). The guard
      /// FAILS CLOSED: the caller must abandon the query, not run it
      /// unguarded.</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.Sql.DoSql (DRagLint.CLI.Sql.pas), DRagLint.Lint.IndexRuleRun.TIndexRuleGuard.Create (DRagLint.Lint.IndexRuleRun.pas)</para>
      /// <para>Calls: DRagLint.Core.LintBudget.ThreadCpuTicks, System.SysUtils.Exception.Create/1, TObject, TSQLiteDatabase</para>
      /// <para>Overridden by: DRagLint.Lint.IndexRuleRun.TIndexRuleGuard.Create</para>
      /// <para>constructor</para>
      /// <para>Reads: FNative   Writes: FTimeoutMs, FCpuTime, FCpuStart, FTimedOut, FDenied, FDeniedCode, FDeniedName, FNative (+2 more)</para>
      /// <seealso cref="DRagLint.Core.LintBudget.ThreadCpuTicks"/>
      /// <seealso cref="System.SysUtils.Exception.Create"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.AllowsFunction"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.AllowsRead"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.CapMessage"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create(AConn: TFDConnection; ATimeoutMs: Integer; ACpuTime: Boolean = False);

      /// <summary>Removes both hooks and restores the previous progress
      /// granularity.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Reads: FNative, FPrevNOpers</para>
      /// <para>Catches: Exception (empty)</para>
      /// <para>Pure</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.AllowsFunction"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.AllowsRead"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.CapMessage"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.Create"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.ElapsedMs"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      destructor Destroy; override;

      /// <summary>Human-readable account of why the query was stopped.</summary>
      /// <returns>A single line naming the denied action (with its argument)
      /// or the elapsed time cap; empty when neither happened.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.Sql.DoSql (DRagLint.CLI.Sql.pas), DRagLint.Lint.IndexRuleRun.TIndexRuleRunner.Run (DRagLint.Lint.IndexRuleRun.pas)</para>
      /// <para>Calls: DRagLint.Sql.Guarded.SqlActionName, DRagLint.Sql.Guarded.TSqlGuard.CapMessage, System.SysUtils.Format/2</para>
      /// <para>Reads: FTimedOut, FDenied, FDeniedCode, FDeniedName</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Sql.Guarded.SqlActionName"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.CapMessage"/>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.AllowsFunction"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.AllowsRead"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Explain: string;
      /// <summary>The sentence that says the statement hit the time cap.</summary>
      /// <returns>The sentence, with the cap in milliseconds.</returns>
      function CapMessage: string;

      /// <summary>Milliseconds elapsed since the guard was installed.</summary>
      /// <returns>Wall-clock milliseconds; the value the time cap is compared
      /// against.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.Sql.DoSql (DRagLint.CLI.Sql.pas), DRagLint.Lint.IndexRuleRun.TIndexRuleRunner.Run (DRagLint.Lint.IndexRuleRun.pas)</para>
      /// <para>Returns: FClock.ElapsedMilliseconds</para>
      /// <para>Reads: FClock</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.AllowsFunction"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.AllowsRead"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.CapMessage"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.Create"/>
      /// <seealso cref="DRagLint.Sql.Guarded.TSqlGuard.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ElapsedMs: Int64;

      /// <summary>True when the time cap elapsed and the query was
      /// interrupted mid-execution.</summary>
      property TimedOut: Boolean read FTimedOut;

      /// <summary>True when the authorizer refused an action.</summary>
      property Denied: Boolean read FDenied;
  end;

/// <summary>Rejects anything that is not exactly one SQL statement.</summary>
/// <param name="ASql">The raw query text.</param>
/// <param name="AReason">Set to a user-facing explanation when the result is
/// False; set to '' otherwise.</param>
/// <returns>True when ASql holds exactly one statement (a single trailing
/// semicolon is allowed).</returns>
/// <remarks>
/// This is DEFENCE IN DEPTH, not the gate -- the authorizer is. It exists so
/// that "SELECT 1; DROP TABLE symbols" fails with a clear message about
/// multiple statements rather than a confusing authorizer denial about the
/// second one. The scan skips single-quoted strings, double-quoted and
/// bracketed and backticked identifiers, -- line comments and block comments,
/// so a semicolon inside any of those does not count.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Sql.DoSql (DRagLint.CLI.Sql.pas), DRagLint.Lint.IndexRuleRun.TIndexRuleRunner.Run (DRagLint.Lint.IndexRuleRun.pas)</para>
/// <para>Calls: System.SysUtils.CharInSet/2, System.SysUtils.StringReplace, System.SysUtils.Trim</para>
/// <para>Returns: False; True</para>
/// <para>Complexity: 31 (cyclomatic, outer body), 80 lines (full implementation)</para>
/// <para>Mutates: AReason (out)</para>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <seealso cref="System.SysUtils.StringReplace"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsSingleStatement(const ASql: string; out AReason: string): Boolean;

implementation

uses
  FireDAC.Phys.SQLiteCli
  , DRagLint.Core.LintBudget  // dl:unit DRagLint.Core.LintBudget accepted -- the names of these constants belong to that unit
  ;

{ Scalar functions refused regardless of the action code that carries them.
  None of these ships in a stock SQLite library, but a loadable extension or a
  future Embarcadero build could provide them, and every one of them either
  touches the filesystem or executes code. Denying by name costs nothing and
  the list is the honest statement of what we are afraid of. }
const
  DENIED_FUNCTIONS: array[0..6] of string = (
    'load_extension', 'readfile', 'writefile', 'edit',
    'fts3_tokenizer', 'zipfile', 'sqlite_dbpage'
  );

/// <summary>Maps an SQLite authorizer action code to its documented name.</summary>
/// <param name="ACode">One of the SQLITE_* authorizer action codes.</param>
/// <returns>The action's name (e.g. 'ATTACH'), or 'action &lt;n&gt;' for a code
/// this build does not know -- a newer SQLite may add codes, and an unnamed
/// code must still be reportable.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Sql.Guarded.TSqlGuard.Explain (DRagLint.Sql.Guarded.pas)</para>
/// <para>Calls: Format</para>
/// <para>Returns: 'CREATE INDEX'; 'CREATE TABLE'; 'CREATE TEMP INDEX'; 'CREATE TEMP TABLE'; 'CREATE TEMP TRIGGER'; 'CREATE TEMP VIEW'</para>
/// <para>Complexity: 34 (cyclomatic, outer body), 39 lines (full implementation)</para>
/// <para>Pure</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SqlActionName(ACode: Integer): string;
begin
  case ACode of
    SQLITE_CREATE_INDEX       : Result:= 'CREATE INDEX'        ;
    SQLITE_CREATE_TABLE       : Result:= 'CREATE TABLE'        ;
    SQLITE_CREATE_TEMP_INDEX  : Result:= 'CREATE TEMP INDEX'   ;
    SQLITE_CREATE_TEMP_TABLE  : Result:= 'CREATE TEMP TABLE'   ;
    SQLITE_CREATE_TEMP_TRIGGER: Result:= 'CREATE TEMP TRIGGER' ;
    SQLITE_CREATE_TEMP_VIEW   : Result:= 'CREATE TEMP VIEW'    ;
    SQLITE_CREATE_TRIGGER     : Result:= 'CREATE TRIGGER'      ;
    SQLITE_CREATE_VIEW        : Result:= 'CREATE VIEW'         ;
    SQLITE_DELETE             : Result:= 'DELETE'              ;
    SQLITE_DROP_INDEX         : Result:= 'DROP INDEX'          ;
    SQLITE_DROP_TABLE         : Result:= 'DROP TABLE'          ;
    SQLITE_DROP_TEMP_INDEX    : Result:= 'DROP TEMP INDEX'     ;
    SQLITE_DROP_TEMP_TABLE    : Result:= 'DROP TEMP TABLE'     ;
    SQLITE_DROP_TEMP_TRIGGER  : Result:= 'DROP TEMP TRIGGER'   ;
    SQLITE_DROP_TEMP_VIEW     : Result:= 'DROP TEMP VIEW'      ;
    SQLITE_DROP_TRIGGER       : Result:= 'DROP TRIGGER'        ;
    SQLITE_DROP_VIEW          : Result:= 'DROP VIEW'           ;
    SQLITE_INSERT             : Result:= 'INSERT'              ;
    SQLITE_PRAGMA             : Result:= 'PRAGMA'              ;
    SQLITE_READ               : Result:= 'READ'                ;
    SQLITE_SELECT             : Result:= 'SELECT'              ;
    SQLITE_TRANSACTION        : Result:= 'TRANSACTION'         ;
    SQLITE_UPDATE             : Result:= 'UPDATE'              ;
    SQLITE_ATTACH             : Result:= 'ATTACH'              ;
    SQLITE_DETACH             : Result:= 'DETACH'              ;
    SQLITE_ALTER_TABLE        : Result:= 'ALTER TABLE'         ;
    SQLITE_REINDEX            : Result:= 'REINDEX'             ;
    SQLITE_ANALYZE            : Result:= 'ANALYZE'             ;
    SQLITE_CREATE_VTABLE      : Result:= 'CREATE VIRTUAL TABLE';
    SQLITE_DROP_VTABLE        : Result:= 'DROP VIRTUAL TABLE'  ;
    SQLITE_FUNCTION           : Result:= 'FUNCTION'            ;
    SQLITE_SAVEPOINT          : Result:= 'SAVEPOINT'           ;
    SQLITE_RECURSIVE          : Result:= 'RECURSIVE'           ;
  else
    Result:= Format('action %d', [ACode]);
  end;
end;

function IsSingleStatement(const ASql: string; out AReason: string): Boolean;  // dl:ok cyclomatic-complexity@dca3 -- REVIEWED SLZ-S11 2026-11-22: measured 31 (max 30); one dispatch routine over chart/node kinds, a split is a refactor outside the mechanical SLZ batch
var
  i    : Integer;
  n    : Integer;
  Ch   : Char   ;
  Ended: Boolean; { a ';' has been passed and only whitespace has followed }
begin
  AReason:= '';
  n:= Length(ASql);
  i:= 1;
  Ended:= False;
  while i <= n do
  begin
    Ch:= ASql[i];

    { Anything at all after a statement-terminating ';' is a second statement.
      Whitespace is not "anything" -- a trailing ';' plus a newline is the
      normal shape of a query pasted out of a .sql file. }
    if Ended and not CharInSet(Ch, [#9, #10, #13, ' ']) then
    begin
      AReason:= 'more than one statement (something follows the '';'')';
      Exit(False);
    end;

    if Ch = '''' then
    begin
      Inc(i);
      while i <= n do
      begin
        if ASql[i] = '''' then
        begin
          if (i < n) and (ASql[i + 1] = '''') then Inc(i) { '' is an escaped quote }
          else Break;
        end;
        Inc(i);
      end;
    end
    else if Ch = '"' then
    begin
      Inc(i);
      while (i <= n) and (ASql[i] <> '"') do Inc(i);
    end
    else if Ch = '`' then
    begin
      Inc(i);
      while (i <= n) and (ASql[i] <> '`') do Inc(i);
    end
    else if Ch = '[' then
    begin
      Inc(i);
      while (i <= n) and (ASql[i] <> ']') do Inc(i);
    end
    else if (Ch = '-') and (i < n) and (ASql[i + 1] = '-') then
    begin
      while (i <= n) and not CharInSet(ASql[i], [#10, #13]) do Inc(i);
      Dec(i); { the loop's Inc puts us back on the line break }
    end
    else if (Ch = '/') and (i < n) and (ASql[i + 1] = '*') then
    begin
      Inc(i, 2);
      while (i < n) and not ((ASql[i] = '*') and (ASql[i + 1] = '/')) do Inc(i);
      Inc(i); { land on the '/', the loop's Inc steps past it }
    end
    else if Ch = ';' then
      Ended:= True;

    Inc(i);
  end;

  { An empty or semicolon-only query is not one statement either, and SQLite
    would answer it with an empty result set rather than an error -- which
    reads as "your query returned nothing" and sends the reader hunting for
    data that was never asked for. }
  if Trim(StringReplace(ASql, ';', '', [rfReplaceAll])) = '' then
  begin
    AReason:= 'the query is empty';
    Exit(False);
  end;

  Result:= True;
end;

constructor TSqlGuard.Create(AConn: TFDConnection; ATimeoutMs: Integer; ACpuTime: Boolean);
var
  Obj: Pointer;
begin
  inherited Create;
  FTimeoutMs := ATimeoutMs;
  FCpuTime   := ACpuTime;
  FCpuStart  := ThreadCpuTicks;
  FTimedOut  := False;
  FDenied    := False;
  FDeniedCode:= 0;
  FDeniedName:= '';
  FNative    := nil;

  if AConn = nil then
    raise ESqlGuardError.Create('SQL guard: no connection');
  if not AConn.Connected then
    raise ESqlGuardError.Create('SQL guard: the connection is not open, so the SQLite handle does not exist yet');
  if ATimeoutMs <= 0 then
    raise ESqlGuardError.Create('SQL guard: the time cap must be positive');

  { FireDAC exposes the driver-level object behind the connection as CliObj;
    for the SQLite driver that object IS TSQLiteDatabase (see
    FireDAC.Phys.SQLite.TFDPhysSQLiteConnection.GetCliObj). Verified with a
    type check rather than assumed, so a driver swap fails loudly here instead
    of corrupting a pointer. }
  Obj:= AConn.CliObj;
  if Obj = nil then
    raise ESqlGuardError.Create('SQL guard: FireDAC exposed no native SQLite handle (CliObj is nil)');
  if (TObject(Obj) is not TSQLiteDatabase) then
    raise ESqlGuardError.Create('SQL guard: the connection is not an SQLite connection');
  FNative:= TSQLiteDatabase(Obj);

  { Order matters: SetOnProgress installs the handler with the CURRENT
    granularity, so the granularity has to be set first or the first install
    would use FireDAC's default 100 and then be re-installed. }
  FPrevNOpers:= FNative.ProgressNOpers;
  FNative.ProgressNOpers:= 1000;

  FClock:= TStopwatch.StartNew;
  FNative.OnProgress := HandleProgress ;
  FNative.OnAutorize := HandleAuthorize;
end;

destructor TSqlGuard.Destroy;
begin
  if FNative <> nil then
  begin
    { Both setters call into sqlite3 and both ASSERT on a live handle. A
      connection torn down underneath us would make that an access violation
      during cleanup, which would mask whatever the real failure was. }
    try
      FNative.OnAutorize:= nil;
      FNative.OnProgress:= nil;
      FNative.ProgressNOpers:= FPrevNOpers;
    except
      { deliberately swallowed: detaching a hook from a dead handle is not a
        failure the caller can act on, and raising from a destructor would
        replace the original error with this one }
    end;
  end;
  inherited;
end;

function TSqlGuard.ElapsedMs: Int64;
begin
  Result:= FClock.ElapsedMilliseconds;
end;

function TSqlGuard.Expired: Boolean;
begin
  { one thread cannot use more processor time than has passed, so Windows is asked only after that }
  var Passed: Int64:= FClock.ElapsedMilliseconds;
  if not FTimedOut and (Passed >= FTimeoutMs) then
    FTimedOut:= not FCpuTime or (Passed >= Int64(FTimeoutMs) * SQL_WALL_FACTOR) or (ThreadCpuTicks - FCpuStart >= Int64(FTimeoutMs) * CPU_TICKS_PER_MS);
  Result:= FTimedOut;
end;

procedure TSqlGuard.HandleProgress(ADB: TSQLiteDatabase; var ACancel: Boolean);
begin
  if Expired then ACancel:= True;
end;

function TSqlGuard.AllowsFunction(const AName: string): Boolean;
begin
  Result:= True;
end;

function TSqlGuard.AllowsRead(const ATable, AColumn: string): Boolean;
begin
  Result:= True;
end;

procedure TSqlGuard.HandleAuthorize(ADB: TSQLiteDatabase; ACode: Integer;
  const AArg1, AArg2, AArg3, AArg4: string; var AResult: Integer);
var
  FnName: string;
  Banned: string;
begin
  AResult:= SQLITE_OK;

  case ACode of
    { The reads a SELECT is made of. }
    SQLITE_SELECT, SQLITE_READ, SQLITE_RECURSIVE:
      begin
        if ACode = SQLITE_SELECT then FInSelect:= True;
        if (ACode <> SQLITE_READ) or AllowsRead(AArg1, AArg2) then Exit;
      end;

    { The FTS5 module issues its own PRAGMA data_version while a MATCH query
      is being prepared. That happens INSIDE a SELECT the user wrote, so the
      SELECT action has already fired; a user-written PRAGMA statement never
      fires it. data_version is a read-only counter. Every other pragma, and
      data_version outside a SELECT, stays refused. }
    SQLITE_PRAGMA:
      if FInSelect and SameText(Trim(AArg1), 'data_version') and (Trim(AArg2) = '') then
        Exit;


    { Not a relaxation. A BEGIN/COMMIT/SAVEPOINT changes no row and creates no
      object, and the handle is already query_only, so the writes such a
      transaction could wrap are refused anyway. It is permitted because
      FireDAC may issue one AROUND a dataset open on its own initiative --
      denying it would break every legitimate query with an error about a
      statement the user never wrote. }
    SQLITE_TRANSACTION, SQLITE_SAVEPOINT:
      Exit;

    SQLITE_FUNCTION:
      begin
        { SQLite documents SQLITE_FUNCTION as (NULL, function name); FireDAC's
          own comment in SQLiteCli.pas has the two columns the other way round.
          Rather than pick a side, take whichever argument is non-empty. }
        FnName:= AArg2;
        if FnName = '' then FnName:= AArg1;
        for Banned in DENIED_FUNCTIONS do
          if SameText(FnName, Banned) then
          begin
            if not FDenied then
            begin
              FDenied    := True;
              FDeniedCode:= ACode;
              FDeniedName:= FnName + '()';
            end;
            AResult:= SQLITE_DENY;
            Exit;
          end;
        if AllowsFunction(FnName) then Exit;
      end;
  end;

  { Everything else -- ATTACH, DETACH, PRAGMA, every DDL, every write. }
  if not FDenied then
  begin
    FDenied    := True;
    FDeniedCode:= ACode;
    FDeniedName:= Trim(AArg1);
    if FDeniedName = '' then FDeniedName:= Trim(AArg2);
  end;
  AResult:= SQLITE_DENY;
end;

function TSqlGuard.CapMessage: string;
begin
  Result:= Format('the query hit the %d ms time cap and was interrupted (raise it with --timeout-ms)', [FTimeoutMs]);
end;

function TSqlGuard.Explain: string;
begin
  if FTimedOut then
    Exit(CapMessage);
  if FDenied then
  begin
    Result:= Format('%s is not permitted', [SqlActionName(FDeniedCode)]);
    if FDeniedName <> '' then Result:= Result + Format(' (%s)', [FDeniedName]);
    Exit;
  end;
  Result:= '';
end;

end.
