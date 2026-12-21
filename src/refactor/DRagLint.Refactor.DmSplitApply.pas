unit DRagLint.Refactor.DmSplitApply;

{ drag-lint 2.2 -- lane D08 (data modules track B): the APPLY engine of `datamodule split`, slice 1 = ONE part of the
  plan per run (PLAN-220-DATAMODULES section 2 "Apply", A2 / A6, owner defaults Q4-Q6).

  DmSplitApplyEdits re-makes the D04 plan from the index (DmSplitInputOf + DmSplitPlan), re-checks it against the
  files on disk and turns part N into one edit set; it writes nothing. The edit set is
    created  <NewUnit>.pas + <NewUnit>.dfm beside the module's unit: the part's components (D06 ExtractObject /
             InsertObjectText, every byte of the blocks kept), its field and method declarations (verbatim lines, the
             original visibility sections) and the bodies of its handlers and routines (the class name in the header
             changed; a name of a component or routine that stays becomes <Orig>.<name>);
    changed  the module's unit (declarations and bodies removed) and .dfm (the blocks taken out); every other unit
             and .dfm of the project that names a moved member through the module (`Orig.qryX` -> `New.qryX`, the
             new unit added to that uses clause; a binary .dfm is edited as text and written back binary); the .dpr
             (a uses entry with the IDE's form comment New: TDataModule, and `Application.CreateForm(TNew, New)` right after the original's,
             Q4) and the .dproj (DCCReference with Form / FormType / DesignClass).
  Moved datasets keep pointing at the original module's connection (`Connection = Orig.conMain`, Q6), so the
  original must be created first -- the .dpr line order guarantees it.

  DmSplitApplyPreview renders the edit set as refactor-preview/1 (created files `created: true`, a binary .dfm
  `binary-dfm`); DmSplitApplyGated hands the same bytes to Refactor.CompileGate.ApplyGated (baseline build, all or
  nothing, after-build, byte- and mtime-exact rollback that deletes the created files). Preview = apply, byte for
  byte: both read the one edit set.

  Refusals (TDmSplitRefusal: code, subject, line, detail); any refusal = no edit set, nothing written:
    module-not-found, no-such-part, name-taken, project-file, not-auto-created (the module is not in the .dpr's
    auto-create list, so nothing would create the new one), the D04 plan's own refusals (not-a-datamodule,
    inherited-module, single-part, shared-handler, cross-part-code) re-made at apply time, stale-plan (a file the
    edits read differs from the index -- reindex -- or the caller's plan hash is not the plan of this index),
    dynamic-reference (a `with` naming the module, a cast to its class, FindComponent('<moved>'), a moved member
    reached through a variable of the module's class, a `with` or a second class-name use in moved code -- the plan
    cannot see what they reach), cross-part-code (code that stays names a moved member, or moved code calls a
    routine that stays and is not public), grouped-declaration (a moved declaration shares its line with another
    one), nested-component (a moved component's block sits in a block that stays), core-links-part (a component
    that stays names a moved one in the .dfm), local-shadow (moved code declares a local named like a component
    that stays), unit-private-reference (moved code names an implementation-section declaration of the module's
    unit), and the D06 writer's own codes (inherited-object, binary-roundtrip, name-taken, ...).

  Limits of slice 1: conditional compilation is read as written (both branches); FindComponent with a computed
  name is not seen; a consumer keeps the original unit in its uses clause even when nothing of it is left. }

interface

uses
  System.SysUtils, DRagLint.Refactor.DmSplit, DRagLint.Refactor.CompileGate, DRagLint.Refactor.Preview;

const
  /// <summary>Refusal: the index knows no data module of that name.</summary>
  DMSPLIT_REFUSE_NOT_FOUND = 'module-not-found';
  /// <summary>Refusal: the plan has no part with that number.</summary>
  DMSPLIT_REFUSE_NO_SUCH_PART = 'no-such-part';
  /// <summary>Refusal: a file the edits read is not what the index read, or the caller's plan hash is not this plan.</summary>
  DMSPLIT_REFUSE_STALE_PLAN = 'stale-plan';
  /// <summary>Refusal: code reaches the module in a way the plan cannot follow (with, cast, FindComponent, variable).</summary>
  DMSPLIT_REFUSE_DYNAMIC_REFERENCE = 'dynamic-reference';
  /// <summary>Refusal: the new module, class or unit name exists already (a symbol or a file).</summary>
  DMSPLIT_REFUSE_NAME_TAKEN = 'name-taken';
  /// <summary>Refusal: the .dpr / .dproj is missing or has no place for the new unit.</summary>
  DMSPLIT_REFUSE_PROJECT_FILE = 'project-file';
  /// <summary>Refusal: the module is not auto-created in the .dpr, so nothing would create the new module.</summary>
  DMSPLIT_REFUSE_NOT_AUTO_CREATED = 'not-auto-created';
  /// <summary>Refusal: a moved declaration shares its line with a declaration that stays.</summary>
  DMSPLIT_REFUSE_GROUPED_DECL = 'grouped-declaration';
  /// <summary>Refusal: a moved component's .dfm block sits inside a block that stays.</summary>
  DMSPLIT_REFUSE_NESTED_COMPONENT = 'nested-component';
  /// <summary>Refusal: a component that stays names a moved component in the module's .dfm.</summary>
  DMSPLIT_REFUSE_CORE_LINKS_PART = 'core-links-part';
  /// <summary>Refusal: moved code declares a local or parameter named like a component or routine that stays.</summary>
  DMSPLIT_REFUSE_LOCAL_SHADOW = 'local-shadow';
  /// <summary>Refusal: moved code names a declaration of the module unit's implementation section.</summary>
  DMSPLIT_REFUSE_UNIT_PRIVATE = 'unit-private-reference';

type
  /// <summary>What to split: one part of the plan of one module of one project index.</summary>
  TDmSplitApplyRequest = record
    /// <summary>The project's index (read-only).</summary>
    Db: string;
    /// <summary>The project's .dproj; its .dpr is the file of the same name beside it.</summary>
    Project: string;
    /// <summary>The module's root name (DmFat), as `datamodule split --plan` names it.</summary>
    Module: string;
    /// <summary>The part to move, 1-based, as the plan numbers it.</summary>
    Part: Integer;
    /// <summary>The plan's Jaccard threshold (DMSPLIT_DEFAULT_THRESHOLD).</summary>
    Threshold: Double;
    /// <summary>The new module's name; '' = the plan's &lt;Module&gt;Part&lt;N&gt; (Q5). Its class is T + the name.</summary>
    NewName: string;
    /// <summary>The hash DmSplitPlanHash gave for the plan the user reviewed; '' = not checked.</summary>
    PlanHash: string;
  end;

  /// <summary>The edits of one part: files changed, files created, or the refusals.</summary>
  /// <remarks>A value record made by DmSplitApplyEdits; Files and NewFiles are the exact bytes the preview shows and
  /// the gate writes. Empty Files / NewFiles when Refusals is not empty.</remarks>
  TDmSplitEditSet = record
    /// <summary>The plan re-made at apply time.</summary>
    Plan: TDmSplitPlan;
    /// <summary>The part moved (Index 0 when the request names none).</summary>
    Part: TDmSplitPart;
    /// <summary>The new module's root name, class and unit.</summary>
    NewModule: string;
    NewClass: string;
    NewUnit: string;
    /// <summary>Files the split changes (absolute paths, full new bytes).</summary>
    Files: TArray<TGateFile>;
    /// <summary>Files the split creates: the new .pas and .dfm.</summary>
    NewFiles: TArray<TGateFile>;
    /// <summary>Why nothing can be written; empty = the edit set may be applied.</summary>
    Refusals: TArray<TDmSplitRefusal>;
    /// <summary>True when there is no refusal.</summary>
    /// <returns>Length(Refusals) = 0.</returns>
    function Ok: Boolean;
    /// <summary>The refusals, one per line: `code: subject (line n) -- detail`.</summary>
    /// <returns>'' when Ok.</returns>
    function RefusalText: string;
  end;

/// <summary>A short, stable hash of a plan (its ToText): the caller shows it with the plan and passes it back with the
/// apply, so a plan that changed since it was reviewed refuses stale-plan.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>16 lower-case hex digits of the SHA-256 of the plan's text.</returns>
function DmSplitPlanHash(const pPlan: TDmSplitPlan): string;

/// <summary>The edit set of one part of a module's split plan (reads the index and the files, writes nothing).</summary>
/// <param name="pRequest">Module, part, index, project; see TDmSplitApplyRequest.</param>
/// <returns>The edit set, or its refusals (see the unit header for every code).</returns>
/// <exception cref="Exception">What TChartsIndex raises when the index cannot be opened or queried.</exception>
/// <remarks>Deterministic for the same index and files. Text files keep their bytes outside the edits (one character
/// per byte); a binary .dfm goes through the RTL text form and back (D06 CreateAny / FileBytes).</remarks>
function DmSplitApplyEdits(const pRequest: TDmSplitApplyRequest): TDmSplitEditSet;

/// <summary>The edit set as a refactor-preview/1 document (writes nothing).</summary>
/// <param name="pEdits">From DmSplitApplyEdits.</param>
/// <param name="pApplyCmd">The command line that applies it (PreviewApplyCmd); shown to the user.</param>
/// <returns>The preview: created files first, then the changed ones; refused (files [], exit 2) when pEdits is not Ok.</returns>
function DmSplitApplyPreview(const pEdits: TDmSplitEditSet; const pApplyCmd: string): TRefactorPreview;

/// <summary>Writes the edit set through the compile gate.</summary>
/// <param name="pEdits">From DmSplitApplyEdits.</param>
/// <param name="pGate">Project, platform, log folder, AlsoProjects, backups of the run; Files / NewFiles are replaced
/// by the edit set's, an empty Verb / Header gets the split's.</param>
/// <returns>ApplyGated's outcome; when pEdits is not Ok: not applied, Refusal = the first refusal's code, Detail =
/// RefusalText, nothing built or written.</returns>
/// <remarks>All or nothing: a build that fails after the write rolls every changed file back byte- and mtime-exact
/// and deletes the created files.</remarks>
function DmSplitApplyGated(const pEdits: TDmSplitEditSet; const pGate: TGateRequest): TGateOutcome;

implementation

{ CONTRACT STUB (RED run only) }

function TDmSplitEditSet.Ok: Boolean;
begin
  Result:= Length(Refusals) = 0;
end;

function TDmSplitEditSet.RefusalText: string;
begin
  Result:= '';
end;

function DmSplitPlanHash(const pPlan: TDmSplitPlan): string;
begin
  Result:= '';
end;

function DmSplitApplyEdits(const pRequest: TDmSplitApplyRequest): TDmSplitEditSet;
begin
  Result:= Default(TDmSplitEditSet);
end;

function DmSplitApplyPreview(const pEdits: TDmSplitEditSet; const pApplyCmd: string): TRefactorPreview;
begin
  Result:= TRefactorPreview.Make('datamodule split', '', pApplyCmd);
end;

function DmSplitApplyGated(const pEdits: TDmSplitEditSet; const pGate: TGateRequest): TGateOutcome;
begin
  Result:= Default(TGateOutcome);
end;

end.
