unit DRagLint.V314.GapRules;

{ drag-lint 2.14, faults that no rule found before: catalog and run. Each check stands in a unit of its own. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless; class methods only.</remarks>
  TV314GapRules = class
  public
    /// <summary>Declares the rule ids.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas.</summary>
    /// <param name="ACtx">The file being linted; the stores may be nil.</param>
    /// <returns>Findings of the enabled rules; nil when none or when the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V314.CharBuffers  // dl:unit DRagLint.V314.CharBuffers accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V314.EmptyText  // dl:unit DRagLint.V314.EmptyText accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V314.IndexChecks  // dl:unit DRagLint.V314.IndexChecks accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V314.ShiftMove  // dl:unit DRagLint.V314.ShiftMove accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V314.UnsignedLoop  // dl:unit DRagLint.V314.UnsignedLoop accepted -- rule ids are declared beside their checks; this unit registers those rules
  ;

class procedure TV314GapRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_INDEX_CHECK, V210_BUG, V210_WARNING, 'An index check that lets the count itself through (`if I > L.Count then Exit`) before ' +
    'L[I]: the last index is Count - 1'));
  ADecls.Add(V151Rule(RULE_BUFFER_BYTES, V210_BUG, V210_WARNING, 'SizeOf of an array of Char given to a routine that counts characters ' +
    '(GetModuleFileName, StrPLCopy): the buffer is only half as long as the routine believes'));
  ADecls.Add(V151Rule(RULE_SHIFT_MOVE, V210_BUG, V210_WARNING, 'Move closes the gap of a deleted entry with Count - I instead of Count - I - 1 entries: ' +
    'the last one is read from beyond the end'));
  ADecls.Add(V151Rule(RULE_EMPTY_TEXT, V210_BUG, V210_WARNING, 'S[1] or S[Length(S)] of a text that the routine never tested for being empty: an access ' +
    'violation for an empty string', False));
  ADecls.Add(V151Rule(RULE_UNSIGNED_LOOP, V210_BUG, V210_WARNING, 'A for loop with an unsigned counter that ends at X - 1: for X = 0 it runs through the ' +
    'whole range of the type', False));
end;

class function TV314GapRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= V210Run(ACtx, RULE_INDEX_CHECK, ['count', 'length'], ScanIndexChecks) +
    V210Run(ACtx, RULE_BUFFER_BYTES, ['sizeof'], ScanBufferLengths) +
    V210Run(ACtx, RULE_SHIFT_MOVE, ['move'], ScanShiftMoves) +
    V210Run(ACtx, RULE_EMPTY_TEXT, ['[1]', 'length'], ScanEmptyText) +
    V210Run(ACtx, RULE_UNSIGNED_LOOP, ['cardinal', 'longword', 'dword', 'uint', 'nativeuint'], ScanUnsignedLoops);
end;

end.
