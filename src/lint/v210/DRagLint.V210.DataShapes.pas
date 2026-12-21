unit DRagLint.V210.DataShapes;

{ Provider of the 2.1 data-shape rules: the catalog rows and the one per-file entry point. The checks live in one unit per
  topic; TBugShapeUnit and TTypeFactReader are shared by all of them. No extraction change. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Provider entry points of the data-shape rules; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV210DataShapeRules = class
  public
    /// <summary>Declares the rule ids.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas.</summary>
    /// <param name="ACtx">The file being linted; the stores may be nil.</param>
    /// <returns>Findings of the enabled rules; nil when none or when the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; there is none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V210.BugShape.Support // dl:unit DRagLint.V210.BugShape.Support accepted -- the shared category / severity consts of this rule family are declared once there
  , DRagLint.V210.RecordFacts
  , DRagLint.V210.BooleanEval // dl:unit DRagLint.V210.BooleanEval accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.ExceptionFlow // dl:unit DRagLint.V210.ExceptionFlow accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.KeyRules // dl:unit DRagLint.V210.KeyRules accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.RecordBytes // dl:unit DRagLint.V210.RecordBytes accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.OwningCopy // dl:unit DRagLint.V210.OwningCopy accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.HidesRtl // dl:unit DRagLint.V210.HidesRtl accepted -- rule ids are declared beside their checks; this unit registers those rules
  ;

type
  TDataCheck = function(AUnit: TBugShapeUnit; ATypes: TTypeFactReader): TArray<TLintFinding>;

  TDataRule = record
    Id     : string;
    Check  : TDataCheck;
    Title  : string;
    Enabled: Boolean;
  end;

var
  GRules: TArray<TDataRule>;

procedure Add(const AId: string; const ACheck: TDataCheck; const ATitle: string; AEnabled: Boolean = True);
var
  LRule: TDataRule;
begin
  LRule.Id:= AId;
  LRule.Check:= ACheck;
  LRule.Title:= ATitle;
  LRule.Enabled:= AEnabled;
  GRules:= GRules + [LRule];
end;

procedure BuildRules;
begin
  Add(RULE_FULL_EVAL_GUARD, CheckBooleanEval, 'Under $B+ the right side of and / or runs even when the left side was meant to protect it', False);
  Add(RULE_EXCEPTION_LOOP, CheckExceptionFlow, 'Inside a loop an exception is raised and caught again only to skip a value');
  Add(RULE_RECORD_KEY, CheckRecordKey, 'Dictionary with a record key and no comparer: strings and alignment holes are compared as bytes');
  Add(RULE_MUTABLE_KEY, CheckMutableKey, 'Dictionary key whose GetHashCode reads a field that can change after the key was added', False);
  Add(RULE_RAW_RECORD_WRITE, CheckRawRecordWrite, 'Record with alignment holes or pointers written to a file, stream or pipe as raw bytes');
  Add(RULE_OWNING_COPY, CheckOwningCopy, 'Record that frees a resource is copied with := -- both copies free the same resource', False);
  Add(RULE_HIDES_RTL, CheckHidesRtl, 'Declaration named like a routine, type or constant of the System unit hides it', False);
end;

class procedure TV210DataShapeRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  if GRules = nil then BuildRules;
  for var LRule: TDataRule in GRules do
    ADecls.Add(V151Rule(LRule.Id, BUG_SHAPE_CATEGORY, BUG_SHAPE_SEVERITY, LRule.Title, LRule.Enabled));
end;

class function TV210DataShapeRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LUnit: TBugShapeUnit:= nil;
  var LTypes: TTypeFactReader:= nil;
  try
    for var LRule: TDataRule in GRules do
    begin
      if not ((SameText(ACtx.NarrowRule, LRule.Id) or ACtx.Cfg.IsEnabled(LRule.Id)) and ACtx.Wants(LRule.Id)) then Continue;
      if LUnit = nil then
      begin
        LUnit:= TBugShapeUnit.Create(ACtx, LParsed.Src, LParsed.Tree.RootNode);
        LTypes:= TTypeFactReader.Create(LUnit, LParsed.Tree.RootNode);
      end;
      Result:= Result + LRule.Check(LUnit, LTypes);
    end;
  finally
    LTypes.Free;
    LUnit.Free;
  end;
end;

class function TV210DataShapeRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@2042 -- REVIEWED 2026-12-20 v210 RULEDATA: fixed TV151 frame hook signature; no project-wide check here
begin
  Result:= nil;
end;

end.
