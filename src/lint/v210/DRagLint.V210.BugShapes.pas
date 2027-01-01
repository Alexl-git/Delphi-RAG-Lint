unit DRagLint.V210.BugShapes;

{ Provider of the 2.1 bug-shape rules: the catalog rows and the one per-file entry point. The checks live in one unit per
  rule; TBugShapeUnit parses the unit once for all of them. No extraction change: everything is read from the parse tree
  and, for equals-unrelated-types, from the existing type facts. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Provider entry points of the bug-shape rules; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV210BugShapeRules = class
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
  , DRagLint.V210.PCharCompare // dl:unit DRagLint.V210.PCharCompare accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.OperandTwice // dl:unit DRagLint.V210.OperandTwice accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.MinMaxConst // dl:unit DRagLint.V210.MinMaxConst accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.CharRange // dl:unit DRagLint.V210.CharRange accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.EpsilonNoAbs // dl:unit DRagLint.V210.EpsilonNoAbs accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.CursorRestore // dl:unit DRagLint.V210.CursorRestore accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.EqualsRules // dl:unit DRagLint.V210.EqualsRules accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.ReplaceNoEffect // dl:unit DRagLint.V210.ReplaceNoEffect accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.DuplicateKey // dl:unit DRagLint.V210.DuplicateKey accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.EmptyMessage // dl:unit DRagLint.V210.EmptyMessage accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.ArgumentName // dl:unit DRagLint.V210.ArgumentName accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.NilCheckOther // dl:unit DRagLint.V210.NilCheckOther accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.SelfNil // dl:unit DRagLint.V210.SelfNil accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.NestedComment // dl:unit DRagLint.V210.NestedComment accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.DanglingElse // dl:unit DRagLint.V210.DanglingElse accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.ReadOnlyWrite // dl:unit DRagLint.V210.ReadOnlyWrite accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.OnlyReraises // dl:unit DRagLint.V210.OnlyReraises accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.DocDeprecated // dl:unit DRagLint.V210.DocDeprecated accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.RepeatedWord // dl:unit DRagLint.V210.RepeatedWord accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V260.LockOnSelf // dl:unit DRagLint.V260.LockOnSelf accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V260.CreateProcQuote // dl:unit DRagLint.V260.CreateProcQuote accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V230.NilNoLeave // dl:unit DRagLint.V230.NilNoLeave accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V260.BareReraise // dl:unit DRagLint.V260.BareReraise accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V260.EqualsOverload // dl:unit DRagLint.V260.EqualsOverload accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V270.NilUse // dl:unit DRagLint.V270.NilUse accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V270.PropertyFields // dl:unit DRagLint.V270.PropertyFields accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V270.BareFree // dl:unit DRagLint.V270.BareFree accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V270.MemberHides // dl:unit DRagLint.V270.MemberHides accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V280.StartValue // dl:unit DRagLint.V280.StartValue accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V280.DroppedRtl // dl:unit DRagLint.V280.DroppedRtl accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.LoopJumps
  , DRagLint.V318.FormatCut // dl:unit DRagLint.V318.FormatCut accepted -- rule ids are declared beside their checks; this unit registers those rules
  ;

const
  LEVEL_HINT = 'hint';
  LEVEL_ERROR = 'error';

type
  TUnitCheck = function(AUnit: TBugShapeUnit): TArray<TLintFinding>;

  TShapeRule = record
    Id     : string;
    Check  : TUnitCheck;
    Title  : string;
    Enabled: Boolean;
    Level  : string;
  end;

var
  GRules: TArray<TShapeRule>;

procedure Add(const AId: string; const ACheck: TUnitCheck; const ATitle: string; AEnabled: Boolean = True;
  const ALevel: string = BUG_SHAPE_SEVERITY);
var
  LRule: TShapeRule;
begin
  LRule.Id:= AId;
  LRule.Check:= ACheck;
  LRule.Title:= ATitle;
  LRule.Enabled:= AEnabled;
  LRule.Level:= ALevel;
  GRules:= GRules + [LRule];
end;

procedure BuildRules;
begin
  Add(RULE_PCHAR_ADDRESS_COMPARE, CheckPCharCompare, 'PChar(A) = PChar(B) compares addresses, not texts');
  Add(RULE_OPERAND_APPLIED_TWICE, CheckOperandTwice, 'The updated variable is added to itself again: Total:= Total + X + Total');
  Add(RULE_MIN_MAX_CONSTANT, CheckMinMaxConst, 'Nested Min / Max with swapped bounds: the result is always the outer bound');
  Add(RULE_CHAR_RANGE_ALMOST, CheckCharRange, 'Character range misses the last of its class: a..y, A..Y, 0..8');
  Add(RULE_EPSILON_WITHOUT_ABS, CheckEpsilonNoAbs, 'A - B < Eps without Abs is also True when A is far below B', False);
  Add(RULE_SCREEN_CURSOR_NOT_RESTORED, CheckCursorRestore, 'Screen.Cursor set to a busy cursor and not restored in a finally: an exception or Exit leaves the hourglass on', False);
  Add(RULE_EQUALS_CONSTANT, CheckEqualsConstant, 'Equals override always returns the same answer', False);
  Add(RULE_EQUALS_NO_NIL_CHECK, CheckEqualsNoNil, 'Equals override reads its argument without a nil or class test');
  Add(RULE_EQUALS_UNRELATED, CheckEqualsUnrelated, 'Objects of unrelated classes compared (A.Equals(B), A.ClassType = TFoo): never equal');
  Add(RULE_REPLACE_NO_EFFECT, CheckReplaceNoEffect, 'Replacement with an empty pattern, or of a text by itself: the result is the input', False);
  Add(RULE_DUPLICATE_DICT_KEY, CheckDuplicateKey, 'The same constant key is added to a dictionary twice: Add raises, AddOrSetValue loses a value', False);
  Add(RULE_EXCEPTION_EMPTY_MESSAGE, CheckEmptyMessage, 'Exception raised with an empty message');
  Add(RULE_ARGUMENT_UNKNOWN_PARAM, CheckArgumentName, 'Argument exception names a parameter the routine does not have', False);
  Add(RULE_NIL_CHECK_OTHER, CheckNilCheckOther, 'Nil test after a lookup reads another variable than the one that was assigned', False);
  Add(RULE_SELF_NIL_TEST, CheckSelfNil, 'Self tested for nil in a virtual method, where it never is nil');
  Add(RULE_NESTED_COMMENT, CheckNestedComment, 'Block comment was not closed before the next one of its kind: the code between is commented out', False);
  Add(RULE_DANGLING_ELSE, CheckDanglingElse, 'An else indented like an outer if belongs to the inner one');
  Add(RULE_WRITE_TO_READ_ONLY, CheckReadOnlyWrite, 'Write to a file or a registry key that was opened for reading only', False);
  Add(RULE_EXCEPT_ONLY_RERAISES, CheckOnlyReraises, 'try..except whose handlers only raise the exception again has no effect', True, LEVEL_HINT);
  Add(RULE_DOC_DEPRECATED, CheckDocDeprecated, 'Comment calls a routine or a type deprecated, the declaration has no deprecated directive', True, LEVEL_HINT);
  Add(RULE_REPEATED_WORD, CheckRepeatedWord, 'A small word written twice in a row in a comment or a text: the the', True, LEVEL_HINT);
  Add(RULE_LOCK_ON_SHARED_OBJECT, CheckLockOnShared, 'Monitor taken on Self of a class other units can see: any caller holding the instance can take the same lock', False);
  Add(RULE_CREATEPROCESS_UNQUOTED, CheckCreateProcessUnquoted, 'Program path in a CreateProcess / WinExec command line that holds a runtime value or a space and is not wrapped in double quotes (CWE-428)', False);
  Add(RULE_MULTIPLE_LOOP_JUMPS, CheckLoopJumps, 'A loop with more than one Break or Continue (Sonar S135)', False, LEVEL_HINT);
  Add(RULE_NIL_TEST_NO_LEAVE, CheckNilNoLeave, 'Reference tested for nil, the branch does not leave, and it is dereferenced after', False);
  Add(RULE_BARE_RERAISE_OUTSIDE, CheckBareReraise, 'Bare raise outside every except handler: no exception to re-raise, fails at run time', False);
  Add(RULE_EQUALS_OVERLOAD_NOT_OVERRIDE, CheckEqualsOverload, 'Equals(T) declared without an override of Equals(TObject): the RTL never calls it', False);
  Add(RULE_NIL_THEN_USED, CheckNilUse, 'Reference used where it is nil on every path: after X:= nil, in the then branch of X = nil', False);
  Add(RULE_PROPERTY_FIELD_MISMATCH, CheckPropertyFields, 'Property reads one field and writes another one that belongs to a different property', False);
  Add(RULE_BARE_FREE_IN_FINALLY, CheckBareFree, 'Free without a receiver in a finally section frees Self, the local object of the method is left', False);
  Add(RULE_MEMBER_HIDES, CheckMemberHides, 'Field, variable, constant, method or property hides a member of the same name of an ancestor or of the class a helper extends', False);
  Add(RULE_START_VALUE_LOST, CheckStartValue, 'V:= 1; Map.TryGetValue(Key, V); -- a missing key writes Default(T), the start value is lost', False);
  Add(RULE_RTL_RESULT_DISCARDED, CheckDroppedRtl, 'Result of an RTL function, or of a library function proven to do nothing else, is dropped: Trim(S); IncDay(D); S.Replace(..);', False);
  Add(RULE_FORMAT_SPECIFIER_INVALID, CheckFormatCut, 'A % in a Format text that begins no conversion: ''100% of %s'' gives ''100'' without an error, ''%q'' raises EConvertError', False, LEVEL_ERROR);
end;

class procedure TV210BugShapeRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  if GRules = nil then BuildRules;
  for var LRule: TShapeRule in GRules do
    ADecls.Add(V151Rule(LRule.Id, BUG_SHAPE_CATEGORY, LRule.Level, LRule.Title, LRule.Enabled));
end;

class function TV210BugShapeRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LUnit: TBugShapeUnit:= nil;
  try
    for var LRule: TShapeRule in GRules do
    begin
      if not ((SameText(ACtx.NarrowRule, LRule.Id) or ACtx.Cfg.IsEnabled(LRule.Id)) and ACtx.Wants(LRule.Id)) then Continue;
      if LUnit = nil then LUnit:= TBugShapeUnit.Create(ACtx, LParsed.Src, LParsed.Tree.RootNode);
      var LFound: TArray<TLintFinding>:= LRule.Check(LUnit);
      for var I: Integer:= 0 to High(LFound) do LFound[I].Severity:= LRule.Level;
      Result:= Result + LFound;
    end;
  finally
    LUnit.Free;
  end;
end;

class function TV210BugShapeRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@57bf -- REVIEWED 2026-12-20 v210 MEDBUG1: fixed TV151 frame hook signature; no project-wide check here
begin
  Result:= nil;
end;

end.
