unit DRagLint.Refactor.MoveMember;

// ---------------------------------------------------------------------------
// move-member, slice 1 (2.1 wave, refactoring track): the PLAN only. Nothing here writes a file; the verb, the
// compile gate and --apply come in the next slice (F21), class members in slice 2 (F23).
//
// One unit-level routine, const or type moves from its unit to another unit of the same project. Its declaration goes
// to the target's interface, a routine body to the end of the target's implementation; every unit that names it gains
// the target in its uses (interface or implementation section, as its references need), and the target gains the units
// the moved text needs. No uses entry is removed. Anything the index cannot prove is REFUSED with a named reason
// (TMoveMemberRefusal); the planner never guesses.
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.Core.Interfaces, DRagLint.Refactor.TextEdit;

type
  /// <summary>Why a move was refused; mmrNone = planned.</summary>
  /// <remarks>
  /// Each value has a stable code (MoveMemberRefusalCode) that a verb prints and a test asserts.
  /// mmrBadRequest: no symbol or no target unit given, or the target is the source unit. mmrNoTarget /
  /// mmrAmbiguousTarget: no unit-level symbol of that name, or several (overloads). mmrNoTargetUnit: the target unit
  /// is not a unit of the index. mmrNotUnitLevel: a class member, parameter, field or local (slice 2 moves class
  /// members). mmrImplementationOnly: declared in the implementation section only (declare it in the interface first).
  /// mmrTypeWithMethods: a type whose methods have bodies. mmrNameClash: the target unit already declares a unit-level
  /// symbol of that name. mmrNotVisible: the moved text names a symbol private to an implementation section, which
  /// the target cannot see. mmrUsesCycle: a uses entry the plan adds closes a cycle of interface uses (E2047).
  /// mmrDfmReference: a .dfm names the symbol. mmrAmbiguousReference: an unresolved reference carries its name.
  /// mmrCallerOutsideIndex: an edit would land outside the request's Roots or in a file not on disk.
  /// mmrStaleFile: a file the plan edits changed since it was indexed. mmrUnparsedSite: a unit whose layout the
  /// planner cannot read with certainty (no implementation line, no final end., a uses entry in the wrong section,
  /// uses in an include).
  /// </remarks>
  TMoveMemberRefusal = (mmrNone, mmrBadRequest, mmrNoTarget, mmrAmbiguousTarget, mmrNoTargetUnit, mmrNotUnitLevel,
    mmrImplementationOnly, mmrTypeWithMethods, mmrNameClash, mmrNotVisible, mmrUsesCycle, mmrDfmReference,
    mmrAmbiguousReference, mmrCallerOutsideIndex, mmrStaleFile, mmrUnparsedSite);

  /// <summary>One move-member request.</summary>
  /// <remarks>Default(TMoveMemberRequest) plus Symbol and TargetUnit is a complete request.</remarks>
  TMoveMemberRequest = record
    /// <summary>The symbol's qualified name: unit.Name (a unit-level routine, const or type).</summary>
    Symbol: string;
    /// <summary>The unit it moves to, by name (no path, no extension); must be a unit of the same index.</summary>
    TargetUnit: string;
    /// <summary>Folders the plan may edit; empty = no bound. An edit outside them refuses the plan.</summary>
    Roots: TArray<string>;
  end;

  /// <summary>One uses entry the plan adds.</summary>
  TMoveMemberUsesAdd = record
    /// <summary>The unit file that gains the entry.</summary>
    FilePath: string;
    /// <summary>'interface', 'implementation' or 'program'.</summary>
    Section: string;
    /// <summary>The unit name added.</summary>
    UnitName: string;
  end;

  /// <summary>The result of PlanMoveMember: the edits, or the refusal.</summary>
  /// <remarks>When Refusal is not mmrNone, Edits and UsesAdded are empty and Reason names the blocker. Every edit
  /// carries the same AtomGroup ('move-member:' + Symbol), so an applier writes all of them or none; every delete and
  /// line insert is anchored (ExpectLine / ExpectText).</remarks>
  TMoveMemberPlan = record
    /// <summary>The request's Symbol, as given.</summary>
    Symbol: string;
    /// <summary>The request's TargetUnit, as given.</summary>
    TargetUnit: string;
    /// <summary>The symbol's kind as indexed ('function', 'const', 'enum', ...); '' when refused early.</summary>
    Kind: string;
    /// <summary>mmrNone = planned.</summary>
    Refusal: TMoveMemberRefusal;
    /// <summary>Why it was refused; '' when planned.</summary>
    Reason: string;
    /// <summary>The uses entries the plan adds, sorted by file.</summary>
    UsesAdded: TArray<TMoveMemberUsesAdd>;
    /// <summary>The edits, sorted by file and line.</summary>
    Edits: TArray<TTextEdit>;
    /// <summary>True when the plan was refused.</summary>
    /// <returns>Refusal &lt;&gt; mmrNone.</returns>
    function Refused: Boolean;
  end;

/// <summary>Plans one move of a unit-level routine, const or type to another unit: reads the index and the source
/// files, writes nothing.</summary>
/// <param name="pStore">The project index; must be a SQLite store (anything else refuses with mmrNoTarget).</param>
/// <param name="pRequest">The request.</param>
/// <returns>The plan, or a refusal with its reason.</returns>
/// <remarks>The moved text is copied verbatim with the `///` lines directly above it. A type or const that was the
/// only declaration of its section takes the section keyword with it. The source unit gains the target when it still
/// names the symbol. No uses entry is removed, even one that becomes unused. Not thread-safe per store connection.
/// </remarks>
function PlanMoveMember(const pStore: ISymbolStore; const pRequest: TMoveMemberRequest): TMoveMemberPlan;

/// <summary>The stable code of a refusal, e.g. 'uses-cycle'.</summary>
/// <param name="pRefusal">The refusal.</param>
/// <returns>The code; 'none' for mmrNone.</returns>
function MoveMemberRefusalCode(pRefusal: TMoveMemberRefusal): string;

/// <summary>A deterministic text form of a plan, for golden tests and the plan print.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>CRLF-separated lines; files are named without their folder, so two runs on two copies compare
/// byte-equal.</returns>
function RenderMoveMemberPlan(const pPlan: TMoveMemberPlan): string;

implementation

function TMoveMemberPlan.Refused: Boolean;
begin
  Result:= Refusal <> mmrNone;
end;

function MoveMemberRefusalCode(pRefusal: TMoveMemberRefusal): string;
begin
  Result:= 'none';
end;

function PlanMoveMember(const pStore: ISymbolStore; const pRequest: TMoveMemberRequest): TMoveMemberPlan;
begin
  Result:= Default(TMoveMemberPlan);
  Result.Refusal:= mmrBadRequest;
  Result.Reason:= 'not implemented';
end;

function RenderMoveMemberPlan(const pPlan: TMoveMemberPlan): string;
begin
  Result:= '';
end;

end.
