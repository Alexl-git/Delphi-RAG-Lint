unit DRagLint.V314.RepoQueryRules;

{ drag-lint 2.14, how a program fits its database, with the field repository: joins and searches against the keys and indexes, event
  handlers against the stored code, generated units against the columns. Catalog and run.
  Each check stands in a unit of its own. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless; class methods only. Without a field repository every method returns nil.</remarks>
  TV314RepoQueryRules = class
  public
    /// <summary>Declares the rule ids.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>The SQL texts in the code of one unit.</summary>
    /// <param name="ACtx">The file being linted; the stores may be nil.</param>
    /// <returns>Findings of the enabled rules; nil when none.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>The SQL texts in the unit's form.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Findings in the .dfm; nil when none.</returns>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , DRagLint.FieldRepo.SchemaFactsEx
  , DRagLint.V154.SCHEMA.Support
  , DRagLint.V200.SqlShape
  , DRagLint.V200.SqlSource
  , DRagLint.V210.SqlScript
  , DRagLint.V314.SqlSearch
  , DRagLint.V314.KeyJoins  // dl:unit DRagLint.V314.KeyJoins accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V314.HandlerDrift  // dl:unit DRagLint.V314.HandlerDrift accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V314.OrmDrift  // dl:unit DRagLint.V314.OrmDrift accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V314.UnindexedSearch  // dl:unit DRagLint.V314.UnindexedSearch accepted -- rule ids are declared beside their checks; this unit registers those rules
  ;

const
  CATEGORY = 'field-repo';

class procedure TV314RepoQueryRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_JOIN_KEY, CATEGORY, 'warning', 'SQL joins two tables on other columns than their foreign key, or on a part of it (field ' +
    'repository)', False));
  ADecls.Add(V151Rule(RULE_NO_INDEX, CATEGORY, 'hint', 'SQL searches a table by a column that no index of it starts with (field repository)', False));
  ADecls.Add(V151Rule(RULE_HANDLER_DRIFT, CATEGORY, 'warning', 'The handler of a field event in a form is not the code the field repository stores for ' +
    'it', False));
  ADecls.Add(V151Rule(RULE_ORM_DRIFT, CATEGORY, 'warning', 'A generated ORM unit does not have the properties the field repository generates today',
    False));
end;

{ The hits of one text as findings, each place once. }
procedure Convert(const AText: TSqlSourceText; const APath: string; const AHits: TArray<TSqlHit>; const ASeen: TDictionary<string, Boolean>;
  const AOut: TList<TLintFinding>);
begin
  for var LHit: TSqlHit in AHits do
  begin
    var LLine: Integer;
    var LCol: Integer;
    AText.Locate(LHit.Pos, LLine, LCol);
    if (LLine = 0) or not ASeen.TryAdd(Format('%s|%d|%d', [LHit.RuleId, LLine, LCol]), True) then Continue;
    var LFinding: TLintFinding:= FindingAt(LHit.RuleId, LHit.Message, APath, LLine, LCol, LCol + LHit.Len);
    if LHit.RuleId = RULE_NO_INDEX then LFinding.Severity:= 'hint';
    AOut.Add(LFinding);
  end;
end;

{ A DL_EXCEPTIONS row for the rule and the table takes its queries out. }
function IsAccepted(const AFacts: ISchemaFacts; const ARule: string; const AQuery: TSqlQuery): Boolean;
begin
  for var LTable: TSqlQueryTable in AQuery.Tables do
  begin
    if LTable.Known and Excepted(AFacts, ARule, '', LTable.Name, '') then Exit(True);
  end;
  Result:= False;
end;

function HitsOf(const ACtx: TV151FileCtx; const AFacts: ISchemaFacts; const AQuery: TSqlQuery): TArray<TSqlHit>;
begin
  Result:= nil;
  if ACtx.Wants(RULE_JOIN_KEY) and not IsAccepted(AFacts, RULE_JOIN_KEY, AQuery) then Result:= FindJoinsOffKey(AQuery, AFacts.Keys);
  if ACtx.Wants(RULE_NO_INDEX) and not IsAccepted(AFacts, RULE_NO_INDEX, AQuery) then Result:= Result + FindUnindexedSearches(AQuery, AFacts);
end;

function CheckTexts(const ACtx: TV151FileCtx; const APath: string; const AFacts: ISchemaFacts; const ATexts: TArray<TSqlSourceText>): TArray<TLintFinding>;
begin
  Result:= nil;
  if Length(ATexts) = 0 then Exit;
  var LFacts: ISchemaFacts:= AFacts;
  var LHas: TSqlHasColumn:=
    function(const ATable, AColumn: string): Boolean
    begin
      var LFact: TSchemaColumn;
      Result:= LFacts.FindColumn(ATable, AColumn, LFact) and not LFact.Calculated;
    end;
  var LKnows: TFunc<string, Boolean>:=
    function(ATable: string): Boolean
    begin
      Result:= LFacts.KnowsTable(ATable);
    end;
  var LFound: TList<TLintFinding>:= TList<TLintFinding>.Create;
  try
    var LSeen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      for var LText: TSqlSourceText in ATexts do
      begin
        for var LSql: TSqlTokens in SplitSqlStatements(TokeniseSql(LText.Sql)) do
        begin
          for var LQuery: TSqlQuery in SqlQueriesOf(LSql, LHas, LKnows) do
            Convert(LText, APath, HitsOf(ACtx, LFacts, LQuery), LSeen, LFound);
        end;
      end;
    finally
      LSeen.Free;
    end;
    Result:= LFound.ToArray;
  finally
    LFound.Free;
  end;
end;

function WantsAny(const ACtx: TV151FileCtx): Boolean;
begin
  Result:= ACtx.Wants(RULE_JOIN_KEY) or ACtx.Wants(RULE_NO_INDEX);
end;

{ The SQL texts in the code of a unit. }
function CheckQueries(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var LFacts: ISchemaFacts:= FactsOf(ACtx);
  if LFacts = nil then Exit;
  var LTexts: TPasSqlTexts:= TPasSqlTexts.Create(ACtx.Path);
  try
    Result:= CheckTexts(ACtx, ACtx.Path, LFacts, LTexts.Read);
  finally
    LTexts.Free;
  end;
end;

class function TV314RepoQueryRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if ACtx.Wants(RULE_HANDLER_DRIFT) then Result:= CheckHandlerDrift(ACtx);
  if ACtx.Wants(RULE_ORM_DRIFT) then Result:= Result + CheckOrmUnit(ACtx);
  if WantsAny(ACtx) then Result:= Result + CheckQueries(ACtx);
end;

class function TV314RepoQueryRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if (ACtx.DfmPath = '') or not WantsAny(ACtx) then Exit;
  var LFacts: ISchemaFacts:= FactsOf(ACtx);
  if LFacts <> nil then Result:= CheckTexts(ACtx, ACtx.DfmPath, LFacts, ReadDfmSqlTexts(ACtx.DfmPath));
end;

end.