unit DRagLint.V314.RepoValueRules;

{ drag-lint 2.14, values that the database refuses, found with the field repository: catalog and run. Each check stands in a
  unit of its own. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless; class methods only. Without a field repository every method returns nil.</remarks>
  TV314RepoValueRules = class
  public
    /// <summary>Declares the rule ids.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>What the code of one unit stores.</summary>
    /// <param name="ACtx">The file being linted; the stores may be nil.</param>
    /// <returns>Findings of the enabled rules; nil when none.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>What the statements in the unit's form store.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Findings in the .dfm; nil when none.</returns>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>The items of the combo boxes of all forms.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Findings in the .dfm files; nil when none.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.FieldRepo.SchemaFactsEx
  , DRagLint.V154.SqlText
  , DRagLint.V154.SCHEMA.Support
  , DRagLint.V314.AllowedValues  // dl:unit DRagLint.V314.AllowedValues accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V314.ColumnWrites
  , DRagLint.V314.ComputedColumns  // dl:unit DRagLint.V314.ComputedColumns accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V314.RequiredNull  // dl:unit DRagLint.V314.RequiredNull accepted -- rule ids are declared beside their checks; this unit registers those rules
  ;

const
  CATEGORY = 'field-repo';
  SEVERITY = 'warning';

class procedure TV314RepoValueRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_NOT_IN_CHECK, CATEGORY, SEVERITY, 'A literal or a combo box item that the CHECK or the value list of its column does not ' +
    'allow (field repository)', False));
  ADecls.Add(V151Rule(RULE_COMPUTED, CATEGORY, SEVERITY, 'An INSERT, an UPDATE or a field assignment that sets a COMPUTED BY column (field ' +
    'repository)', False));
  ADecls.Add(V151Rule(RULE_REQUIRED_NULL, CATEGORY, SEVERITY, 'Clear, Null or a NULL in SQL that reaches a NOT NULL column which the database does ' +
    'not fill (field repository)', False));
end;

function WantsAny(const ACtx: TV151FileCtx): Boolean;
begin
  Result:= ACtx.Wants(RULE_NOT_IN_CHECK) or ACtx.Wants(RULE_COMPUTED) or ACtx.Wants(RULE_REQUIRED_NULL);
end;

{ The checks that code and form have in common. }
procedure CheckWrites(const ACtx: TV151FileCtx; const AFacts: ISchemaFacts; const AWrites: TArray<TColumnWrite>; const AOut: TList<TLintFinding>);
begin
  if ACtx.Wants(RULE_NOT_IN_CHECK) then CheckStoredValues(AFacts, AWrites, AOut);
  if ACtx.Wants(RULE_COMPUTED) then CheckComputedColumns(ACtx, AFacts, AWrites, AOut);
  if ACtx.Wants(RULE_REQUIRED_NULL) then CheckRequiredNulls(ACtx, AFacts, AWrites, AOut);
end;

class function TV314RepoValueRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not (WantsAny(ACtx) and MayStoreValues(ACtx.Path)) then Exit;
  var LFacts: ISchemaFacts:= FactsOf(ACtx);
  if LFacts = nil then Exit;
  var LFound: TList<TLintFinding>:= TList<TLintFinding>.Create;
  try
    var LScan: TSqlTextScan:= TSqlTextScan.Create(ACtx.Path, ACtx.Store, ACtx.FileId);
    try
      CheckWrites(ACtx, LFacts, ColumnWritesOf(ACtx, LScan, LFacts), LFound);
    finally
      LScan.Free;
    end;
    Result:= LFound.ToArray;
  finally
    LFound.Free;
  end;
end;

class function TV314RepoValueRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if (ACtx.DfmPath = '') or not WantsAny(ACtx) then Exit;
  var LFacts: ISchemaFacts:= FactsOf(ACtx);
  if LFacts = nil then Exit;
  var LFound: TList<TLintFinding>:= TList<TLintFinding>.Create;
  try
    CheckWrites(ACtx, LFacts, FormColumnWritesOf(ACtx, LFacts), LFound);
    Result:= LFound.ToArray;
  finally
    LFound.Free;
  end;
end;

class function TV314RepoValueRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not ACtx.Wants(RULE_NOT_IN_CHECK) then Exit;
  var LFile: TV151FileCtx:= Default(TV151FileCtx);
  LFile.Store:= ACtx.Store;
  var LFacts: ISchemaFacts:= FactsOf(LFile);
  if LFacts = nil then Exit;
  var LFound: TList<TLintFinding>:= TList<TLintFinding>.Create;
  try
    CheckComboItems(ACtx.Store, LFacts, LFound);
    Result:= LFound.ToArray;
  finally
    LFound.Free;
  end;
end;

end.
