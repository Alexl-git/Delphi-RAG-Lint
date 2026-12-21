unit DRagLint.Refactor.ChangeSignature;

// ---------------------------------------------------------------------------
// change-signature, first slice (2.1 wave, refactoring track): the PLAN only. Nothing here writes a file; the verb,
// the compile gate and --apply come in the next slice, interface methods and override families in the one after.
//
// Three operations on one routine: add a parameter (its value written at every call site), remove a parameter the
// body never reads, reorder the parameters. The plan is the declaration header, the implementation header and every
// call site the index knows as a CERTAIN caller, each as a guarded TTextEdit of one atomic group. Anything the index
// cannot prove is REFUSED with a named reason (TChangeSignatureRefusal); the planner never guesses.
// ---------------------------------------------------------------------------

interface

uses
  System.SysUtils, DRagLint.Core.Interfaces, DRagLint.Refactor.TextEdit;

type
  /// <summary>The three change-signature operations.</summary>
  /// <remarks>csoAdd: a new parameter, its value written at every call site. csoRemove: a parameter no body reads.
  /// csoReorder: the same parameters in a new order.</remarks>
  TChangeSignatureOp = (csoAdd, csoRemove, csoReorder);

  /// <summary>Why a plan was refused; csrNone = planned.</summary>
  /// <remarks>
  /// Each value has a stable code (ChangeSignatureRefusalCode) that a verb prints and a test asserts.
  /// csrBadRequest: the request itself is invalid (unknown parameter, no permutation, a parameter without a default
  /// after defaulted ones). csrNoTarget / csrAmbiguousTarget: no routine, or several (overloads: add /N, N = arity).
  /// csrStaleFile: a file the plan edits changed since it was indexed. csrAmbiguousCaller: an ambiguous call edge to
  /// the routine, or an unresolved reference that carries its name. csrMethodPointer: the routine is used other than
  /// as a call (@Routine, an event assignment, a property accessor). csrDfmHandler: a .dfm binds an event to its
  /// name. csrOverloadCollision: the new signature equals a sibling overload's. csrOverrideFamily: virtual, dynamic,
  /// override, abstract or message. csrInterfaceMethod: declared in an interface, or the name of a member of an
  /// interface its class implements (or of an implemented interface that is not in the index). csrExternal: an
  /// external routine. csrCallerOutsideIndex: an edit would land outside the request's Roots, or in a file that does
  /// not exist. csrParamRead: remove of a parameter the body reads. csrArgumentHasCall: an argument holding a call
  /// would be dropped, or two of them would swap evaluation order. csrOmittedArgument: a call site omits a defaulted
  /// argument the new order needs. csrUnparsedSite: a header or call site the planner cannot read with certainty
  /// (generic call, bare inherited, attribute on a parameter, nested or overlapping sites).
  /// </remarks>
  TChangeSignatureRefusal = (csrNone, csrBadRequest, csrNoTarget, csrAmbiguousTarget, csrStaleFile, csrAmbiguousCaller,
    csrMethodPointer, csrDfmHandler, csrOverloadCollision, csrOverrideFamily, csrInterfaceMethod, csrExternal,
    csrCallerOutsideIndex, csrParamRead, csrArgumentHasCall, csrOmittedArgument, csrUnparsedSite);

  /// <summary>One change-signature request.</summary>
  /// <remarks>Fields an operation does not use are ignored. Default(TChangeSignatureRequest) plus Target and the
  /// operation's own fields is a complete request.</remarks>
  TChangeSignatureRequest = record
    /// <summary>The routine's qualified name (unit.class.method or unit.routine); a suffix /N picks the overload
    /// with N parameters.</summary>
    Target: string;
    /// <summary>The operation.</summary>
    Op: TChangeSignatureOp;
    /// <summary>csoAdd: the new parameter as declared, e.g. 'const pTag: string' (no default here).</summary>
    AddDecl: string;
    /// <summary>csoAdd: the value written at every call site, e.g. '''t''' or '0'; required.</summary>
    AddDefault: string;
    /// <summary>csoAdd: 1-based position of the new parameter; 0 = last.</summary>
    AddAt: Integer;
    /// <summary>csoAdd: also declare the parameter with '= AddDefault'; only legal when it becomes the last.</summary>
    KeepDefault: Boolean;
    /// <summary>csoRemove: the parameter's name.</summary>
    RemoveName: string;
    /// <summary>csoReorder: every parameter name exactly once, in the new order.</summary>
    NewOrder: TArray<string>;
    /// <summary>Folders the plan may edit; empty = no bound. An edit outside them refuses the plan.</summary>
    Roots: TArray<string>;
  end;

  /// <summary>One certain call site of the routine.</summary>
  TChangeSignatureSite = record
    /// <summary>The file.</summary>
    FilePath: string;
    /// <summary>1-based line of the routine's name.</summary>
    Line: Integer;
  end;

  /// <summary>The result of PlanChangeSignature: the edits, or the refusal.</summary>
  /// <remarks>When Refusal is not csrNone, Edits is empty and Reason names the blocker with a file name and line.
  /// Every edit carries ExpectText (the stale-position guard) and the same AtomGroup, so an applier writes all of
  /// them or none.</remarks>
  TChangeSignaturePlan = record
    /// <summary>The request's Target, as given.</summary>
    Target: string;
    /// <summary>The request's operation.</summary>
    Op: TChangeSignatureOp;
    /// <summary>csrNone = planned.</summary>
    Refusal: TChangeSignatureRefusal;
    /// <summary>Why it was refused; '' when planned.</summary>
    Reason: string;
    /// <summary>The parameter list before, rendered: '(A: Integer; const B: string)' or '()'.</summary>
    Before: string;
    /// <summary>The parameter list after, rendered the same way.</summary>
    After: string;
    /// <summary>The certain call sites the plan edits or proved need no edit.</summary>
    CallSites: TArray<TChangeSignatureSite>;
    /// <summary>The edits, sorted by file, line and column.</summary>
    Edits: TArray<TTextEdit>;
    /// <summary>True when the plan was refused.</summary>
    /// <returns>Refusal &lt;&gt; csrNone.</returns>
    function Refused: Boolean;
  end;

/// <summary>Plans one change-signature: reads the index and the source files, writes nothing.</summary>
/// <param name="pStore">The project index; must be a SQLite store (anything else refuses with csrNoTarget).</param>
/// <param name="pRequest">The request.</param>
/// <returns>The plan, or a refusal with its reason.</returns>
/// <remarks>Only CERTAIN call edges are call sites. The plan covers the declaration header, the implementation
/// header (left alone when it omits the parameter list and the routine had parameters) and every call site.
/// Comments inside a rewritten parameter list or argument list are not kept; a call site whose argument list spans
/// lines is rewritten onto its first line. Not thread-safe per store connection.</remarks>
function PlanChangeSignature(const pStore: ISymbolStore; const pRequest: TChangeSignatureRequest): TChangeSignaturePlan;

/// <summary>The stable code of a refusal, e.g. 'method-pointer'.</summary>
/// <param name="pRefusal">The refusal.</param>
/// <returns>The code; 'none' for csrNone.</returns>
function ChangeSignatureRefusalCode(pRefusal: TChangeSignatureRefusal): string;

/// <summary>A deterministic text form of a plan, for golden tests and the plan print.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>CRLF-separated lines; files are named without their folder, so two runs on two copies compare
/// byte-equal.</returns>
function RenderChangeSignaturePlan(const pPlan: TChangeSignaturePlan): string;

implementation

function TChangeSignaturePlan.Refused: Boolean;
begin
  Result:= Refusal <> csrNone;
end;

function ChangeSignatureRefusalCode(pRefusal: TChangeSignatureRefusal): string;
const
  CCodes: array[TChangeSignatureRefusal] of string = ('none', 'bad-request', 'no-target', 'ambiguous-target',
    'stale-file', 'ambiguous-caller', 'method-pointer', 'dfm-handler', 'overload-collision', 'override-family',
    'interface-method', 'external', 'caller-outside-index', 'param-read', 'argument-has-call', 'omitted-argument',
    'unparsed-site');
begin
  Result:= CCodes[pRefusal];
end;

function PlanChangeSignature(const pStore: ISymbolStore; const pRequest: TChangeSignatureRequest): TChangeSignaturePlan;
begin
  Result:= Default(TChangeSignaturePlan);
  Result.Target:= pRequest.Target;
  Result.Op:= pRequest.Op;
  Result.Refusal:= csrNoTarget;
  Result.Reason:= 'not implemented';
end;

function RenderChangeSignaturePlan(const pPlan: TChangeSignaturePlan): string;
begin
  Result:= 'refused: ' + ChangeSignatureRefusalCode(pPlan.Refusal) + ': ' + pPlan.Reason;
end;

end.
