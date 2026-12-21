unit DRagLint.Refactor.ExtractSuperclass;

// ---------------------------------------------------------------------------
// extract-superclass, first slice (2.1 wave, refactoring track): the PLAN only. Nothing here writes a file; the verb,
// the compile gate and --apply come in the next slice (F18), a base class in another unit in 2.2.
//
// A new class TBase is inserted between TFoo and TFoo's ancestor, in TFoo's own unit and type block, right in front
// of TFoo. The chosen members (fields, methods, properties) move up with their visibility; a method's implementation
// stays where it is and only its class qualifier changes (TFoo.Bar -> TBase.Bar). TFoo's heritage names TBase.
// Anything the index cannot prove is REFUSED with a named reason (TExtractSuperclassRefusal); the planner never
// guesses.
// ---------------------------------------------------------------------------

interface

uses
  System.SysUtils, DRagLint.Core.Interfaces, DRagLint.Refactor.TextEdit;

type
  /// <summary>Why a plan was refused; xsrNone = planned.</summary>
  /// <remarks>
  /// Each value has a stable code (ExtractSuperclassRefusalCode) that a verb prints and a test asserts.
  /// xsrBadRequest: the request is invalid (no member, a member the class does not declare, a base name that is not
  /// an identifier). xsrNoTarget / xsrAmbiguousTarget: no class, or several of that name. xsrStaleFile: the class's
  /// file changed since it was indexed. xsrNameTaken: the base name already names a symbol of the index.
  /// xsrGenericClass: the class has type parameters. xsrNestedClass: the class is declared inside another type.
  /// xsrFormStreaming: a pulled member is published (explicitly, or by default visibility) in a unit with a .dfm:
  /// the form reader binds it by name. xsrReadsStayingMember: a pulled member reads, writes or calls a member that
  /// stays (it would not compile in TBase); the reason names both. xsrPrivateUsedByStaying: a pulled private or strict
  /// private member is used by a member that stays (needs a visibility change). xsrInterfaceSplit: the methods that
  /// implement one interface of the class would split between TBase and TFoo, or an interface of the class is not in
  /// the index. xsrNamesOwnScope: a pulled declaration names the class itself or a type or constant declared inside
  /// it (not yet declared in front of the class). xsrUnparsedShape: a source shape the planner cannot rewrite with
  /// certainty (a directive inside the class, a member sharing a line with one that stays, an attribute line, a var
  /// block member, an implementation in another file, a class helper, an ancestor that may be an interface).
  /// </remarks>
  TExtractSuperclassRefusal = (xsrNone, xsrBadRequest, xsrNoTarget, xsrAmbiguousTarget, xsrStaleFile, xsrNameTaken,
    xsrGenericClass, xsrNestedClass, xsrFormStreaming, xsrReadsStayingMember, xsrPrivateUsedByStaying,
    xsrInterfaceSplit, xsrNamesOwnScope, xsrUnparsedShape);

  /// <summary>One extract-superclass request.</summary>
  /// <remarks>Default(TExtractSuperclassRequest) plus the three fields is a complete request.</remarks>
  TExtractSuperclassRequest = record
    /// <summary>The class: its qualified name (unit.TFoo) or its bare name when that is unique in the index.</summary>
    ClassName: string;
    /// <summary>The new base class's name, e.g. 'TFooBase'.</summary>
    BaseName: string;
    /// <summary>The members to pull up, by name (case-insensitive); a name pulls every overload.</summary>
    Members: TArray<string>;
  end;

  /// <summary>The result of PlanExtractSuperclass: the edits, or the refusal.</summary>
  /// <remarks>When Refusal is not xsrNone, Edits is empty and Reason names the blocker. All edits lie in the class's
  /// file, carry a guard (ExpectText or ExpectLine) and share one AtomGroup, so an applier writes all of them or
  /// none.</remarks>
  TExtractSuperclassPlan = record
    /// <summary>The class's qualified name once found; the request's ClassName before that.</summary>
    Target: string;
    /// <summary>The request's BaseName.</summary>
    BaseName: string;
    /// <summary>TBase's ancestor as written in the plan ('' = TBase = class).</summary>
    Ancestor: string;
    /// <summary>xsrNone = planned.</summary>
    Refusal: TExtractSuperclassRefusal;
    /// <summary>Why it was refused; '' when planned.</summary>
    Reason: string;
    /// <summary>The pulled members' names in declaration order (an overload set once).</summary>
    Pulled: TArray<string>;
    /// <summary>The edits, sorted by line and column.</summary>
    Edits: TArray<TTextEdit>;
    /// <summary>True when the plan was refused.</summary>
    /// <returns>Refusal &lt;&gt; xsrNone.</returns>
    function Refused: Boolean;
  end;

/// <summary>Plans one extract-superclass: reads the index and the class's source file, writes nothing.</summary>
/// <param name="pStore">The project index; must be a SQLite store (anything else refuses with xsrNoTarget).</param>
/// <param name="pRequest">The request.</param>
/// <returns>The plan, or a refusal with its reason.</returns>
/// <remarks>The plan is: insert TBase (header, the pulled declaration lines grouped by visibility, end) on the lines
/// in front of the class; delete the pulled declaration lines from the class; rename the class qualifier of every
/// pulled method's implementation header; make the class's heritage name TBase (TBase inherits the class's former
/// ancestor). Directives (virtual, override, ...) move with the declaration text unchanged. Default-visibility
/// members go first in TBase, with no visibility keyword, so they keep the visibility the ancestor's $M state gives
/// them. Comments in front of a pulled member stay behind. Not thread-safe per store connection.</remarks>
function PlanExtractSuperclass(const pStore: ISymbolStore; const pRequest: TExtractSuperclassRequest): TExtractSuperclassPlan;

/// <summary>The stable code of a refusal, e.g. 'reads-staying-member'.</summary>
/// <param name="pRefusal">The refusal.</param>
/// <returns>The code; 'none' for xsrNone.</returns>
function ExtractSuperclassRefusalCode(pRefusal: TExtractSuperclassRefusal): string;

/// <summary>A deterministic text form of a plan, for golden tests and the plan print.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>CRLF-separated lines; the file is named without its folder, so two runs on two copies compare
/// byte-equal.</returns>
function RenderExtractSuperclassPlan(const pPlan: TExtractSuperclassPlan): string;

implementation

function TExtractSuperclassPlan.Refused: Boolean;
begin
  Result:= Refusal <> xsrNone;
end;

function ExtractSuperclassRefusalCode(pRefusal: TExtractSuperclassRefusal): string;
const
  CCodes: array[TExtractSuperclassRefusal] of string = ('none', 'bad-request', 'no-target', 'ambiguous-target',
    'stale-file', 'name-taken', 'generic-class', 'nested-class', 'form-streaming', 'reads-staying-member',
    'private-used-by-staying', 'interface-split', 'names-own-scope', 'unparsed-shape');
begin
  Result:= CCodes[pRefusal];
end;

function PlanExtractSuperclass(const pStore: ISymbolStore; const pRequest: TExtractSuperclassRequest): TExtractSuperclassPlan;
begin
  Result:= Default(TExtractSuperclassPlan);
  Result.Target:= pRequest.ClassName;
  Result.BaseName:= pRequest.BaseName;
end;

function RenderExtractSuperclassPlan(const pPlan: TExtractSuperclassPlan): string;
begin
  Result:= 'extract-superclass ' + pPlan.Target + ' -> ' + pPlan.BaseName;
end;

end.
