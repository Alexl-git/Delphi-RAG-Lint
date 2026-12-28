unit DRagLint.V200.SqlRules;

{ 2.0 lane RULESQL -- four rules on SQL text, wherever it stands: Pascal string literals, form properties and .sql files.
    sql-null-comparison         -- X = NULL / X <> NULL, and NULL in a NOT IN list
    sql-insert-without-columns  -- INSERT INTO T VALUES (..) / INSERT INTO T SELECT ..
    sql-joined-without-space    -- 'FROM T' + 'WHERE ..'
    sql-like-leading-wildcard   -- LIKE '%x' (OFF)
  DRagLint.V200.SqlSource finds the texts, DRagLint.V200.SqlShape judges them. No index is needed.
  Called by DRagLint.V151.Dispatch and, for `lint <file.sql>`, by DRagLint.CLI.DoLint. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  RULE_SQL_NULL = 'sql-null-comparison';
  RULE_SQL_INSERT = 'sql-insert-without-columns';
  RULE_SQL_JOINED = 'sql-joined-without-space';
  RULE_SQL_LIKE = 'sql-like-leading-wildcard';

type
  /// <summary>The SQL text rules of version 2.0.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas), DRagLint.V200.SqlRules.TV200SqlRules.SqlFilesOf (DRagLint.V200.SqlRules.pas), DRagLint.V210.SchemaRules.TV210SchemaRules.CheckProject (DRagLint.V210.SchemaRules.pas), DRagLint.V210.SchemaRules.TV210SchemaRules.CheckSqlFile (DRagLint.V210.SchemaRules.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun, DRagLint.V151.Dispatch, DRagLint.V210.SchemaRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV200SqlRules = class
  public
    /// <summary>Declares the four rules.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks the string literals of one .pas file.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Findings; nil when none.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Checks the string properties of the unit's form file.</summary>
    /// <param name="ACtx">The file being linted; ACtx.DfmPath is not empty.</param>
    /// <returns>Findings in the .dfm; nil when none.</returns>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Checks the .sql files of the project: the indexed ones and those beside its sources.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Findings; nil when none.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
    /// <summary>Checks one .sql file with all four rules.</summary>
    /// <param name="AFile">The file.</param>
    /// <returns>Findings, the rules that are OFF included: the caller's config filter decides.</returns>
    /// <remarks>
    /// INSERT without a column list is reported once per table, at its first line: a data script repeats it.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.V200.SqlRules.TV200SqlRules.CheckProject (DRagLint.V200.SqlRules.pas)</para>
    /// <para>Calls: DRagLint.V200.SqlRules.CheckTexts, DRagLint.V200.SqlSource.ReadSqlFileText</para>
    /// <para>Returns: CheckTexts(AFile, [ReadSqlFileText(AFile)], True)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V200.SqlRules.CheckTexts"/>
    /// <seealso cref="DRagLint.V200.SqlSource.ReadSqlFileText"/>
    /// <seealso cref="DRagLint.V200.SqlRules.TV200SqlRules.Catalog"/>
    /// <seealso cref="DRagLint.V200.SqlRules.TV200SqlRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V200.SqlRules.TV200SqlRules.CheckFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckSqlFile(const AFile: string): TArray<TLintFinding>; static;
    /// <summary>True when `lint` gives the file to CheckSqlFile instead of the Pascal parser.</summary>
    /// <param name="APath">The file.</param>
    /// <returns>True for the .sql extension.</returns>
    class function IsSqlFile(const APath: string): Boolean; static;
    /// <summary>The .sql files among the project's files and beside its sources.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Full paths, sorted; nil when none.</returns>
    class function SqlFilesOf(const ACtx: TV151ProjectCtx): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils
  , System.IOUtils
  , System.Generics.Defaults
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Core.Encoding
  , DRagLint.V200.SqlShape  // dl:ok uses-global-census@337c -- RULESQL: the units of the SQL text rules travel together; the constant is their shared mark
  , DRagLint.V200.SqlSource
  ;

const
  CATEGORY = 'bug-patterns';
  SEV_WARNING = 'warning';
  SEV_HINT = 'hint';
  MSG_COMPARE = 'NULL compared with %s: the result is always unknown, so the condition is never true -- write %s.';
  MSG_NOT_IN = 'NULL in a NOT IN list: the condition is never true -- take NULL out of the list and test it with IS NOT NULL.';
  MSG_INSERT = 'INSERT INTO %s names no columns: the values go in by column order and break when the table changes -- list the columns.';
  MSG_JOINED = 'These two strings join to "%s": there is no blank between "%s" and "%s".';
  MSG_LIKE = 'LIKE %s begins with a wildcard: no index can be used and every row is read.';

  RULE_OF: array[TSqlIssueKind] of string = (RULE_SQL_NULL, RULE_SQL_NULL, RULE_SQL_INSERT, RULE_SQL_JOINED, RULE_SQL_LIKE);
  SEVERITY_OF: array[TSqlIssueKind] of string = (SEV_WARNING, SEV_WARNING, SEV_HINT, SEV_WARNING, SEV_HINT);

function MessageOf(const AIssue: TSqlIssue): string;
begin
  Result:= '';
  case AIssue.Kind of
    sikNullCompare: Result:= Format(MSG_COMPARE, [AIssue.Detail, if AIssue.Detail = '=' then 'IS NULL' else 'IS NOT NULL']);
    sikNullNotIn: Result:= MSG_NOT_IN;
    sikInsertNoColumns: Result:= Format(MSG_INSERT, [AIssue.Detail]);
    sikJoinedWords:
    begin
      var Halves: TArray<string>:= AIssue.Detail.Split([HALVES_MARK]);
      Result:= Format(MSG_JOINED, [Halves[0] + Halves[1], Halves[0], Halves[1]]);
    end;
    sikLeadingWildcard: Result:= Format(MSG_LIKE, [AIssue.Detail]);
  end;
end;

type
  { The findings of one file; a constant used in two texts is reported once. }
  TFindingList = class
  strict private
    FFile  : string;
    FSource: string;
    FSeen  : TDictionary<string, Boolean>;
    FFound : TList<TLintFinding>;
    function MakesTable(const ATable: string): Boolean;
    procedure Add(const AText: TSqlSourceText; const AIssue: TSqlIssue; AOncePerTable: Boolean);
  public
    constructor Create(const AFile, ASource: string);
    destructor Destroy; override;
    procedure Check(const AText: TSqlSourceText; AOncePerTable: Boolean);
    function ToArray: TArray<TLintFinding>;
  end;

constructor TFindingList.Create(const AFile, ASource: string);
begin
  inherited Create;
  FFile  := AFile;
  FSource:= ASource;
  FSeen  := TDictionary<string, Boolean>.Create;
  FFound := TList<TLintFinding>.Create;
end;

destructor TFindingList.Destroy;
begin
  FFound.Free;
  FSeen.Free;
  inherited;
end;

{ The same file creates the table, so its column order stands beside the INSERT. }
function TFindingList.MakesTable(const ATable: string): Boolean;
begin
  Result:= TRegEx.IsMatch(FSource, '\bTABLE\s+(IF\s+NOT\s+EXISTS\s+)?("?\w+"?\.)?"?' + TRegEx.Escape(ATable) + '\b', [roIgnoreCase]);
end;

procedure TFindingList.Add(const AText: TSqlSourceText; const AIssue: TSqlIssue; AOncePerTable: Boolean);
begin
  var F: TLintFinding:= Default(TLintFinding);
  AText.Locate(AIssue.Pos, F.StartLine, F.StartCol);
  if F.StartLine = 0 then Exit;
  F.RuleId:= RULE_OF[AIssue.Kind];
  var IsInsert: Boolean:= AIssue.Kind = sikInsertNoColumns;
  var Key: string:= if IsInsert and AOncePerTable then F.RuleId + ':' + LowerCase(AIssue.Detail)
    else Format('%s:%d:%d', [F.RuleId, F.StartLine, F.StartCol]);
  if (not FSeen.TryAdd(Key, True)) or (IsInsert and MakesTable(AIssue.Detail)) then Exit;
  F.FilePath:= FFile;
  F.EndLine := F.StartLine;
  F.EndCol  := F.StartCol + AIssue.Len;
  F.Severity:= SEVERITY_OF[AIssue.Kind];
  F.Message := MessageOf(AIssue);
  FFound.Add(F);
end;

procedure TFindingList.Check(const AText: TSqlSourceText; AOncePerTable: Boolean);
begin
  for var Issue: TSqlIssue in FindSqlIssues(AText.Sql) + FindJoinedWords(AText.Sql, AText.Seams) do Add(AText, Issue, AOncePerTable);
end;

function TFindingList.ToArray: TArray<TLintFinding>;
begin
  Result:= FFound.ToArray;
end;

function CheckTexts(const AFile: string; const ATexts: TArray<TSqlSourceText>; AOncePerTable: Boolean): TArray<TLintFinding>;
begin
  if Length(ATexts) = 0 then Exit(nil);
  var List: TFindingList:= TFindingList.Create(AFile, ReadSourceFileText(AFile));
  try
    for var Text: TSqlSourceText in ATexts do List.Check(Text, AOncePerTable);
    Result:= List.ToArray;
  finally
    List.Free;
  end;
end;

{ Only the rules this run asks for. }
function Wanted(const AFindings: TArray<TLintFinding>; const AWants: TPredicate<string>): TArray<TLintFinding>;
begin
  Result:= nil;
  for var F: TLintFinding in AFindings do
    if AWants(F.RuleId) then Result:= Result + [F];
end;

function WantsAny(const AWants: TPredicate<string>): Boolean;
begin
  Result:= AWants(RULE_SQL_NULL) or AWants(RULE_SQL_INSERT) or AWants(RULE_SQL_JOINED) or AWants(RULE_SQL_LIKE);
end;

{ ---- TV200SqlRules ---- }

class procedure TV200SqlRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_SQL_NULL, CATEGORY, SEV_WARNING, 'SQL text compares with NULL by = or <>, or has NULL in a NOT IN list: never true'));
  ADecls.Add(V151Rule(RULE_SQL_INSERT, CATEGORY, SEV_HINT, 'SQL INSERT without a column list depends on the column order of the table'));
  ADecls.Add(V151Rule(RULE_SQL_JOINED, CATEGORY, SEV_WARNING, 'Two joined SQL strings have no blank between the words'));
  ADecls.Add(V151Rule(RULE_SQL_LIKE, CATEGORY, SEV_HINT, 'SQL LIKE pattern that begins with a wildcard cannot use an index', False));
end;

class function TV200SqlRules.IsSqlFile(const APath: string): Boolean;
begin
  Result:= SameText(ExtractFileExt(APath), '.sql');
end;

class function TV200SqlRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var Ctx: TV151FileCtx:= ACtx;
  var Wants: TPredicate<string>:= function(AId: string): Boolean begin Result:= Ctx.Wants(AId); end;
  if not WantsAny(Wants) then Exit;
  var Texts: TPasSqlTexts:= TPasSqlTexts.Create(ACtx.Path);
  try
    Result:= Wanted(CheckTexts(ACtx.Path, Texts.Read, False), Wants);
  finally
    Texts.Free;
  end;
end;

class function TV200SqlRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var Ctx: TV151FileCtx:= ACtx;
  var Wants: TPredicate<string>:= function(AId: string): Boolean begin Result:= Ctx.Wants(AId); end;
  if WantsAny(Wants) then Result:= Wanted(CheckTexts(ACtx.DfmPath, ReadDfmSqlTexts(ACtx.DfmPath), False), Wants);
end;

class function TV200SqlRules.CheckSqlFile(const AFile: string): TArray<TLintFinding>;
begin
  Result:= CheckTexts(AFile, [ReadSqlFileText(AFile)], True);
end;

{ The .sql files among the project's files and beside its sources, sorted. }
class function TV200SqlRules.SqlFilesOf(const ACtx: TV151ProjectCtx): TArray<string>;
begin
  var Dirs : TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  var Files: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  try
    for var Path: string in ACtx.FilePaths + [ACtx.ProjectPath] do
      if Path <> '' then
      begin
        var Full: string:= TPath.GetFullPath(Path);
        if TV200SqlRules.IsSqlFile(Full) and TFile.Exists(Full) then Files.AddOrSetValue(Full, True);
        Dirs.AddOrSetValue(ExtractFileDir(Full), True);
      end;
    for var Dir: string in Dirs.Keys do
      if TDirectory.Exists(Dir) then
        for var Name: string in TDirectory.GetFiles(Dir, '*.sql') do
          if TV200SqlRules.IsSqlFile(Name) then Files.AddOrSetValue(Name, True);
    Result:= Files.Keys.ToArray;
    TArray.Sort<string>(Result, TIStringComparer.Ordinal);
  finally
    Files.Free;
    Dirs.Free;
  end;
end;

class function TV200SqlRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var Ctx: TV151ProjectCtx:= ACtx;
  var Wants: TPredicate<string>:= function(AId: string): Boolean begin Result:= Ctx.Wants(AId); end;
  if not WantsAny(Wants) then Exit;
  for var Name: string in SqlFilesOf(ACtx) do Result:= Result + Wanted(CheckSqlFile(Name), Wants);
end;

end.
