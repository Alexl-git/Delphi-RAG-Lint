unit DRagLint.V311.ScanRules;

{ Provider of five rules and more findings of self-assignment of 2.11 that use what the index has learned in 2.9 and 2.10: accessors of properties with every use of a member, the
  fields of datasets in the form files, and calls whose target is certain. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless; class methods only.</remarks>
  TV311ScanRules = class
  public
    /// <summary>Declares the rule ids.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>All rules, once after the files.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    /// <returns>Findings of the wanted rules; nil when none.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Storage.SQLite
  , DRagLint.Query.Flow.Scope
  , DRagLint.V270.CallPaths
  , DRagLint.V311.AssignGaps  // dl:unit DRagLint.V311.AssignGaps accepted -- the provider lists the rule by the id its unit declares
  , DRagLint.V311.ClassMembers
  , DRagLint.V311.DatasetFields  // dl:unit DRagLint.V311.DatasetFields accepted -- the provider lists the rule by the id its unit declares
  , DRagLint.V311.OwnedProperty  // dl:unit DRagLint.V311.OwnedProperty accepted -- the provider lists the rule by the id its unit declares
  , DRagLint.V311.SelfCopy  // dl:unit DRagLint.V311.SelfCopy accepted -- the provider names the rule by the id its unit declares
  , DRagLint.V311.SilentEvent  // dl:unit DRagLint.V311.SilentEvent accepted -- the provider lists the rule by the id its unit declares
  , DRagLint.V311.SwappedArguments  // dl:unit DRagLint.V311.SwappedArguments accepted -- the provider lists the rule by the id its unit declares
  ;

const
  CATEGORY_BUGS = 'bug-patterns';
  CATEGORY_LIFE = 'resource-lifetime';
  CATEGORY_DATA = 'firedac';
  SEV_WARNING = 'warning';

class procedure TV311ScanRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Host(RULE_SELF_ASSIGNMENT));
  ADecls.Add(V151Rule(RULE_OWNED_PROPERTY, CATEGORY_LIFE, SEV_WARNING, 'A property stores a foreign object in the field where the class keeps an object it created and frees: the first ' +
    'is lost, the second is freed twice; lint-all only', False));
  ADecls.Add(V151Rule(RULE_SILENT_EVENT, CATEGORY_BUGS, SEV_WARNING, 'An event of a class that no code calls: a handler can be assigned and never runs; lint-all only'));
  ADecls.Add(V151Rule(RULE_ASSIGN_GAP, CATEGORY_BUGS, SEV_WARNING, 'Assign, AssignTo, CopyFrom or Clone copies most properties of the class and leaves out one; lint-all only'));
  ADecls.Add(V151Rule(RULE_SWAPPED_ARGUMENTS, CATEGORY_BUGS, SEV_WARNING, 'Two arguments of a call carry the names of each other''s parameters: they stand in the wrong order; lint-all only', False));
  ADecls.Add(V151Rule(RULE_UNKNOWN_FIELD, CATEGORY_DATA, SEV_WARNING, 'FieldByName asks for a field that is not among the fields the form file gives the dataset; lint-all only', False));
end;

class function TV311ScanRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var LOwned: Boolean:= ACtx.Wants(RULE_OWNED_PROPERTY);
  var LEvents: Boolean:= ACtx.Wants(RULE_SILENT_EVENT);
  var LGaps: Boolean:= ACtx.Wants(RULE_ASSIGN_GAP);
  var LSwaps: Boolean:= ACtx.Wants(RULE_SWAPPED_ARGUMENTS);
  var LUnknown: Boolean:= ACtx.Wants(RULE_UNKNOWN_FIELD);
  var LSelf: Boolean:= ACtx.Wants(RULE_SELF_ASSIGNMENT);
  if (ACtx.Store = nil) or (ACtx.Store is not TSQLiteSymbolStore) then Exit;
  if not (LOwned or LEvents or LGaps or LSwaps or LUnknown or LSelf) then Exit;
  var LPaths: TCallPaths:= TCallPaths.Create(ACtx);
  var LScope: TFlowScope:= TFlowScope.Create(LPaths);
  var LMembers: TClassMembers:= nil;
  try
    if LOwned or LEvents or LGaps or LSwaps or LSelf then LMembers:= TClassMembers.Create(LScope);
    { an index without the uses of fields cannot say that nobody uses one }
    if LOwned then Result:= PropertiesThatReplaceOwned(LMembers);
    if LEvents and not LPaths.HasLightFiles then Result:= Result + EventsNeverFired(LMembers);
    if LGaps then Result:= Result + AssignsThatMissProperty(LMembers);
    if LSwaps then Result:= Result + ArgumentsInSwappedOrder(LMembers);
    if LSelf then Result:= Result + CopiesToItself(LMembers);
    if LUnknown then Result:= Result + UnknownFieldFindings(LScope);
  finally
    LMembers.Free;
    LScope.Free;
    LPaths.Free;
  end;
end;

end.
