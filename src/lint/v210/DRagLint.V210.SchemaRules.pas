unit DRagLint.V210.SchemaRules;

{ 2.1 lane RULESCHEMA -- the rules on queries, Firebird procedure code and table definitions, in Pascal strings, form
  properties and .sql files. DRagLint.V200.SqlSource finds the texts; SqlQuery, SqlPsql and SqlDdl judge them.
  Called by DRagLint.V151.Dispatch and, for `lint <file.sql>`, by DRagLint.CLI.DoLint. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>The SQL query, procedure and table rules of version 2.1.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun, DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV210SchemaRules = class
  public
    /// <summary>Declares the rules.</summary>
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
    /// <summary>Checks the .sql files of the project together, with the keys its field repository knows.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Findings; nil when none.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
    /// <summary>Checks one .sql file with all rules; keys are also looked for in the scripts beside it.</summary>
    /// <param name="AFile">The file.</param>
    /// <returns>Findings, the rules that are OFF included: the caller's config filter decides.</returns>
    class function CheckSqlFile(const AFile: string): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , System.IOUtils
  , System.StrUtils
  , FireDAC.Comp.Client
  , DRagLint.Core.Encoding
  , DRagLint.Lint.SchemaRules
  , DRagLint.V200.SqlRules
  , DRagLint.V200.SqlShape
  , DRagLint.V200.SqlSource
  , DRagLint.V210.SqlScript
  , DRagLint.V210.SqlQuery // dl:unit DRagLint.V210.SqlQuery accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.SqlPsql // dl:unit DRagLint.V210.SqlPsql accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.SqlDdl // dl:unit DRagLint.V210.SqlDdl accepted -- rule ids are declared beside their checks; this unit registers those rules
  ;

const
  CATEGORY = 'bug-patterns';
  SEV_WARNING = 'warning';
  SEV_HINT = 'hint';

type
  TRuleRow = record
    Id      : string;
    Severity: string;
    Enabled : Boolean;
    Title   : string;
  end;

const
  RULES: array[0..8] of TRuleRow = (
    (Id: RULE_SQL_RANDOM; Severity: SEV_HINT; Enabled: False; Title: 'SQL ORDER BY of a random value sorts the whole table'),
    (Id: RULE_SQL_JOIN; Severity: SEV_WARNING; Enabled: True; Title: 'SQL FROM lists two tables and no condition joins them'),
    (Id: RULE_SQL_NO_KEY; Severity: SEV_HINT; Enabled: True; Title: 'SQL table is created without a primary key'),
    (Id: RULE_SQL_DATE_KEY; Severity: SEV_HINT; Enabled: False; Title: 'SQL primary key is a date or a time'),
    (Id: RULE_SQL_NO_FK; Severity: SEV_HINT; Enabled: False; Title: 'SQL column is named after the key of another table and has no foreign key'),
    (Id: RULE_SQL_LIST; Severity: SEV_HINT; Enabled: False; Title: 'SQL column holds a list of values in one text'),
    (Id: RULE_SQL_HIDDEN; Severity: SEV_WARNING; Enabled: True; Title: 'Firebird WHEN ANY DO handler that does nothing hides every error'),
    (Id: RULE_SQL_UNUSED; Severity: SEV_HINT; Enabled: True; Title: 'Firebird procedure variable that is never used'),
    (Id: RULE_SQL_CURSOR; Severity: SEV_HINT; Enabled: False; Title: 'Firebird cursor that is opened and never closed'));

type
  { The texts of one file and their statements. }
  TFileTexts = class
  strict private
    FFile    : string;
    FTexts   : TArray<TSqlSourceText>;
    FParts   : TArray<TArray<TSqlTokens>>;
    FComplete: TArray<Boolean>;
    procedure Convert(const AText: TSqlSourceText; const AHits: TArray<TSqlHit>; const AInto: TList<TLintFinding>);
  public
    { AForm: the texts stand in a form, so the program may add to them. }
    constructor Create(const AFile: string; const ATexts: TArray<TSqlSourceText>; AForm: Boolean);
    { Gives the texts to ATables under the numbers from AFirst on; returns the next free number. }
    function Feed(const ATables: TSqlTables; AFirst: Integer): Integer;
    { The findings of every rule; AFirst as given to Feed. }
    function Check(const ATables: TSqlTables; AFirst: Integer): TArray<TLintFinding>;
  end;

constructor TFileTexts.Create(const AFile: string; const ATexts: TArray<TSqlSourceText>; AForm: Boolean);
begin
  inherited Create;
  FFile := AFile;
  FTexts:= ATexts;
  for var Text: TSqlSourceText in ATexts do
  begin
    { a hole at the end: the program may add something there }
    var Tokens: TSqlTokens:= TokeniseSql(Text.Sql);
    var Count : Integer:= Length(Tokens);
    while (Count > 0) and (Tokens[Count - 1].Kind = stkHole) do Dec(Count);
    FComplete:= FComplete + [(not AForm) and (Count = Length(Tokens))];
    SetLength(Tokens, Count);
    FParts:= FParts + [SplitSqlStatements(Tokens)];
  end;
end;

function TFileTexts.Feed(const ATables: TSqlTables; AFirst: Integer): Integer;
begin
  for var I: Integer:= 0 to High(FParts) do ATables.Add(AFirst + I, FParts[I]);
  Result:= AFirst + Length(FParts);
end;

procedure TFileTexts.Convert(const AText: TSqlSourceText; const AHits: TArray<TSqlHit>; const AInto: TList<TLintFinding>);
begin
  for var Hit: TSqlHit in AHits do
  begin
    var F: TLintFinding:= Default(TLintFinding);
    AText.Locate(Hit.Pos, F.StartLine, F.StartCol);
    if F.StartLine = 0 then Continue;
    F.RuleId  := Hit.RuleId;
    F.FilePath:= FFile;
    F.EndLine := F.StartLine;
    F.EndCol  := F.StartCol + Hit.Len;
    F.Message := Hit.Message;
    for var Row: TRuleRow in RULES do
      if Row.Id = Hit.RuleId then F.Severity:= Row.Severity;
    AInto.Add(F);
  end;
end;

function TFileTexts.Check(const ATables: TSqlTables; AFirst: Integer): TArray<TLintFinding>;
begin
  var Found: TList<TLintFinding>:= TList<TLintFinding>.Create;
  try
    for var I: Integer:= 0 to High(FTexts) do  // dl:ok index-possibly-out-of-range@e21d -- RULESCHEMA: the constructor gives FParts and FComplete one entry per text
    begin
      for var Sql: TSqlTokens in FParts[I] do
        Convert(FTexts[I], FindRandomOrder(Sql) + FindUnjoinedTables(Sql, FComplete[I]) + FindListSearches(Sql)
          + FindHiddenExceptions(Sql, FTexts[I].Sql) + FindUnusedVariables(Sql) + FindOpenCursors(Sql), Found);
      Convert(FTexts[I], ATables.Check(AFirst + I), Found);
    end;
    Result:= Found.ToArray;
  finally
    Found.Free;
  end;
end;

{ One file on its own: its tables and keys are the whole schema. }
function CheckTexts(const AFile: string; const ATexts: TArray<TSqlSourceText>; AForm: Boolean): TArray<TLintFinding>;
begin
  if Length(ATexts) = 0 then Exit(nil);
  var Tables: TSqlTables:= TSqlTables.Create;
  try
    var Texts: TFileTexts:= TFileTexts.Create(AFile, ATexts, AForm);
    try
      Texts.Feed(Tables, 0);
      Result:= Texts.Check(Tables, 0);
    finally
      Texts.Free;
    end;
  finally
    Tables.Free;
  end;
end;

{ Scripts together: one creates the tables, another adds the keys. Only AReport is reported, '' = all. A script that cannot be
  read costs only its own findings, and those that a statement in it could answer: a key that is missing in the others. }
function CheckScripts(const AFiles: TArray<string>; const AReport: string; ARepo: TFDConnection): TArray<TLintFinding>;
begin
  Result:= nil;
  var Tables: TSqlTables:= TSqlTables.Create;
  try
    var Files: TObjectList<TFileTexts>:= TObjectList<TFileTexts>.Create(True);
    try
      var Starts: TArray<Integer>:= [0];
      var Names : TArray<string> := nil;
      var AllRead: Boolean:= True;
      for var Name: string in AFiles do
        try
          Files.Add(TFileTexts.Create(Name, [ReadSqlFileText(Name)], False));
          Starts:= Starts + [Files.Last.Feed(Tables, Starts[High(Starts)])];
          Names := Names + [Name];
          AllRead:= AllRead and not TSourceFile.WasUnreadable(Name); { a run over a project gets an empty text for it }
        except
          on ESourceUnreadable do { the shared reader has named the file and set the exit code }
          begin
            if SameText(Name, AReport) then raise;
            AllRead:= False;
          end;
        end;
      if (ARepo <> nil) and Tables.HasTables then Tables.AddRepository(ARepo);
      for var I: Integer:= 0 to High(Names) do
        if (AReport = '') or SameText(Names[I], AReport) then
          for var F: TLintFinding in Files[I].Check(Tables, Starts[I]) do
            if AllRead or not MatchStr(F.RuleId, [RULE_SQL_NO_KEY, RULE_SQL_NO_FK]) then Result:= Result + [F];
    finally
      Files.Free;
    end;
  finally
    Tables.Free;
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
  for var Row: TRuleRow in RULES do
    if AWants(Row.Id) then Exit(True);
  Result:= False;
end;

{ ---- TV210SchemaRules ---- }

class procedure TV210SchemaRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  for var Row: TRuleRow in RULES do ADecls.Add(V151Rule(Row.Id, CATEGORY, Row.Severity, Row.Title, Row.Enabled));
end;

class function TV210SchemaRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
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

class function TV210SchemaRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var Ctx: TV151FileCtx:= ACtx;
  var Wants: TPredicate<string>:= function(AId: string): Boolean begin Result:= Ctx.Wants(AId); end;
  if WantsAny(Wants) then Result:= Wanted(CheckTexts(ACtx.DfmPath, ReadDfmSqlTexts(ACtx.DfmPath), True), Wants);
end;

class function TV210SchemaRules.CheckSqlFile(const AFile: string): TArray<TLintFinding>;
begin
  var Full : string:= TPath.GetFullPath(AFile);
  var Files: TArray<string>:= [Full];
  for var Name: string in TDirectory.GetFiles(ExtractFileDir(Full), '*.sql') do
    if TV200SqlRules.IsSqlFile(Name) and (not SameText(Name, Full)) then Files:= Files + [Name];
  Result:= CheckScripts(Files, Full, nil);
  for var I: Integer:= 0 to High(Result) do Result[I].FilePath:= AFile;
end;

class function TV210SchemaRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
var
  Note: string;
begin
  Result:= nil;
  var Ctx: TV151ProjectCtx:= ACtx;
  var Wants: TPredicate<string>:= function(AId: string): Boolean begin Result:= Ctx.Wants(AId); end;
  if not WantsAny(Wants) then Exit;
  var Files: TArray<string>:= TV200SqlRules.SqlFilesOf(ACtx);
  if Length(Files) = 0 then Exit;
  var Repo: TFDConnection:= OpenSchemaRepository(SchemaRepositoryOf(ACtx.Store), Note);
  try
    Result:= Wanted(CheckScripts(Files, '', Repo), Wants);
  finally
    Repo.Free;
  end;
end;

end.
