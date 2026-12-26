unit DRagLint.V290.NewbRules;

{ Provider of three rules of 2.9 that combine facts of the index: locks and calls, events and calls, comments and declarations. All of
  them start OFF. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless; class methods only.</remarks>
  TV290NewbRules = class
  public
    /// <summary>Declares the rule ids.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>comment-names-missing-member of one .pas.</summary>
    /// <param name="ACtx">The file being linted; the stores may be nil.</param>
    /// <returns>Findings when the rule is enabled; nil when none.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>The two rules that follow calls, once after the files.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    /// <returns>Findings of the wanted rules; nil when none.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , DRagLint.Storage.SQLite
  , DRagLint.Query.Flow.Scope
  , DRagLint.V270.CallPaths
  , DRagLint.V270.LockPlaces
  , DRagLint.V290.NewbComment  // dl:unit DRagLint.V290.NewbComment accepted -- registers that unit's rule by its id
  , DRagLint.V290.NewbIo
  , DRagLint.V290.NewbLockIo  // dl:unit DRagLint.V290.NewbLockIo accepted -- registers that unit's rule by its id
  , DRagLint.V290.NewbUiIo  // dl:unit DRagLint.V290.NewbUiIo accepted -- registers that unit's rule by its id
  ;

const
  CATEGORY_BUGS = 'bug-patterns';
  CATEGORY_DOCS = 'documentation';

class procedure TV290NewbRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_LOCK_IO, CATEGORY_BUGS, 'warning', 'A file, a database or the network is used while a lock is held that another routine takes for work in memory: ' +
    'that routine waits for it; lint-all only', False));
  ADecls.Add(V151Rule(RULE_UI_IO, CATEGORY_BUGS, 'warning', 'A paint, typing, timer or row event of a form reaches a file, the database or the network: the window stands still each time; ' +
    'lint-all only', False));
  ADecls.Add(V151Rule(RULE_COMMENT_MEMBER, CATEGORY_DOCS, 'hint', 'A comment names Class.Member and the class has no such member (renamed, moved or removed)', False));
end;

class function TV290NewbRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if (SameText(ACtx.NarrowRule, RULE_COMMENT_MEMBER) or ACtx.Cfg.IsEnabled(RULE_COMMENT_MEMBER)) and ACtx.Wants(RULE_COMMENT_MEMBER) then
    Result:= CheckCommentMembers(ACtx);
end;

class function TV290NewbRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var LLockIo: Boolean:= ACtx.Wants(RULE_LOCK_IO);
  var LUiIo: Boolean:= ACtx.Wants(RULE_UI_IO);
  if not (LLockIo or LUiIo) or (ACtx.Store = nil) or (ACtx.Store is not TSQLiteSymbolStore) then Exit;
  var LPaths: TCallPaths:= TCallPaths.Create(ACtx);
  var LScope: TFlowScope:= TFlowScope.Create(LPaths);
  var LIo: TIoReader:= TIoReader.Create(LScope);
  var LLocks: TLockPlaces:= TLockPlaces.Create(LScope);
  try
    if LLockIo then Result:= IoUnderLock(LIo, LLocks);
    if LUiIo then Result:= Result + IoInFrequentEvents(LIo, LScope);
  finally
    LLocks.Free;
    LIo.Free;
    LScope.Free;
    LPaths.Free;
  end;
end;

end.
