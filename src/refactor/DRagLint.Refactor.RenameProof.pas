unit DRagLint.Refactor.RenameProof; // dl:ok unit-too-large@ed8a -- one proof, in one place; 1 in 3 lines is the public refusal catalogue and its comments

// ---------------------------------------------------------------------------
// The proof behind `rename --apply` (lane 144 item 3, docs\wiki\Rename-Symbol.md).
//
// dcc cannot catch a rename that compiles and binds differently, so the compile gate is the backstop and this unit
// is the proof, occurrence by occurrence. It walks every identifier token of the old name in the project's sources,
// not only the refs the index holds: a token the parse never saw (an inactive {$IFDEF} branch, an `F().Name` chain)
// is exactly the occurrence nothing else would mention. Each token ends as an edit, as another symbol's, or as a
// named refusal. Then it walks every token of the NEW name, because a rename can also capture what is already
// there: a bare `Helper` that bound to a global binds to the renamed member afterwards, and compiles.
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.Core.Interfaces,
  DRagLint.Refactor.Rename,
  DRagLint.Refactor.CompileGate; // dl:ok uses-global-census@4ebc -- GBuildTimeoutMs and GScratchCited are how the gate is configured; its request record has no field for them

const
  /// <summary>The index holds no ref_receivers table: re-resolve it.</summary>
  CRefuseNoFacts = 'no-facts';
  /// <summary>An unbound ref whose receiver the index cannot type.</summary>
  CRefuseReceiverUntyped = 'receiver-untyped';
  /// <summary>An unbound ref with no receiver.</summary>
  CRefuseBareUnbound = 'bare-unbound';
  /// <summary>The receiver's chain has an ancestor neither index knows.</summary>
  CRefuseUnresolvedAncestor = 'unresolved-ancestor';
  /// <summary>A helper of a type in the chain declares the name.</summary>
  CRefuseHelperMember = 'helper-member';
  /// <summary>The name is declared `overload` with other declarers in the chain: the arguments decide.</summary>
  CRefuseOverloadSet = 'overload-set';
  /// <summary>The first declarer is not visible from the occurrence's unit, so the compiler looks further up.</summary>
  CRefuseInvisibleMember = 'invisible-member';
  /// <summary>A type name that means more than one type.</summary>
  CRefuseAmbiguousType = 'ambiguous-type';
  /// <summary>The resolver's binding is not `certain`.</summary>
  CRefuseLowConfidence = 'low-confidence';
  /// <summary>Two refs on one token bind to the target and to another symbol.</summary>
  CRefuseConflictingBinding = 'conflicting-binding';
  /// <summary>A token no ref and no declaration accounts for: an inactive {$IFDEF} branch, a chain the parse dropped.</summary>
  CRefuseNoRefOccurrence = 'no-ref-occurrence';
  /// <summary>refs.receiver_text of `inherited X` (the parser's RECEIVER_INHERITED).</summary>
  CReceiverInherited = 'inherited';
  /// <summary>An override or implementer in the method's group has another name.</summary>
  CRefuseGroupNameDiffers = 'group-name-differs';
  /// <summary>A dispatch edge of the method's group is not `certain`.</summary>
  CRefuseGroupUncertain = 'group-uncertain';
  /// <summary>The method overrides a base the index does not hold: the group cannot be renamed whole.</summary>
  CRefuseOverrideOfLibrary = 'override-of-library';
  /// <summary>The method implements an interface the index does not hold.</summary>
  CRefuseImplementsUnindexed = 'implements-unindexed';
  /// <summary>A descendant republishes the property (`property Name;`).</summary>
  CRefuseRedeclaredProperty = 'redeclared-property';
  CRefuseLinkedObject = 'linked-object';
  /// <summary>A binary or unindexed form file may bind the name; a form that no longer loads is no compile error.</summary>
  CRefuseDfmNotRewritten = 'dfm-not-rewritten';
  /// <summary>A text form file names a published property, or a component where nothing can tell which one is meant.</summary>
  CRefuseDfmNameUnbound = 'dfm-name-unbound';
  /// <summary>A string literal in the code is the component's name (`FindComponent('Name')`, `'Form.Name'`): the
  /// streaming and the RTTI find a component by that text at run time, and a string is no compile error.</summary>
  CRefuseNameInString = 'name-in-string';
  /// <summary>1.61 EXT item 11: a `for X in L do` binds to the target implicitly (GetEnumerator / MoveNext /
  /// Current): the compiler looks the member up by that name, no source text names it, so the loop stops compiling.</summary>
  CRefuseForInSite = 'for-in-site';
  /// <summary>The new name is already a member in the class family, or a unit-level symbol.</summary>
  CRefuseNewNameCollides = 'new-name-collides';
  /// <summary>The new name is declared in the library the renamed symbol would hide or meet.</summary>
  CRefuseNewNameInLibrary = 'new-name-in-library';
  /// <summary>The proof needs the platform library and none is open.</summary>
  CRefuseNoLibrary = 'no-library';
  /// <summary>A bare occurrence of the new name would bind to the renamed symbol.</summary>
  CRefuseCaptureBare = 'capture-bare';
  /// <summary>A qualified occurrence of the new name nothing has typed.</summary>
  CRefuseCaptureUnbound = 'capture-unbound';
  /// <summary>An occurrence of the new name no ref and no declaration accounts for.</summary>
  CRefuseCaptureNoRef = 'capture-no-ref';
  /// <summary>A bare occurrence of the new name inside a `with`.</summary>
  CRefuseCaptureInWith = 'capture-in-with';
  /// <summary>A local, a parameter or a member nearer than the target would answer to the new name at this site.</summary>
  CRefuseShadowedAtSite = 'shadowed-at-site';
  /// <summary>A renamed bare site inside a `with` whose target may declare the new name.</summary>
  CRefuseShadowedInWith = 'shadowed-in-with';
  /// <summary>A local's occurrence inside a `with` the resolver did not bind.</summary>
  CRefuseWithUndecided = 'with-undecided';
  /// <summary>A local has occurrences inside a `with` and no index was given to decide them.</summary>
  CRefuseWithNeedsIndex = 'with-needs-index';
  /// <summary>The routine already uses the local's new name.</summary>
  CRefuseCaptureLocal = 'capture-local';
  /// <summary>An include file read inside the routine names the local or the new name, or is not found; its text is not rewritten.</summary>
  CRefuseLocalInclude = 'local-include';
  /// <summary>A local rename's --col names one local as a UTF-8 byte column and another as a character column.</summary>
  CRefuseColumnAmbiguous = 'column-ambiguous';
  /// <summary>--apply without --project: nothing could gate the write.</summary>
  CRefuseNoProject = 'no-project';
  /// <summary>--apply with --no-compile: the gate is not optional.</summary>
  CRefuseNoCompile = 'no-compile';
  /// <summary>A registry library's index holds an edited file: a library unit is not project code.</summary>
  CRefuseOwnerLibrary = 'owner-library';
  /// <summary>An index that may own an edited file could not be asked, so some project may be missed.</summary>
  CRefuseOwnerUnknown = 'owner-unknown';
  /// <summary>A project that owns an edited file has an index nothing can trust, or does not hold the target.</summary>
  CRefuseOwnerUnverified = 'owner-unverified';
  /// <summary>Two indexed files declare the qualified name: two units of one name, not one symbol.</summary>
  CRefuseAmbiguousTarget = 'ambiguous-target';

type
  /// <summary>One occurrence, or one fact about the target, that stops the rewrite.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Refactor.RenameProof.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoRename (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.RenameAcrossOwners (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.RenameAcrossOwners.Refuse (DRagLint.Refactor.MultiProjectRename.pas), [drag-lint]DRagLint.Refactor.RenameProof.ProofOf (DRagLint.Refactor.RenameProof.pas) ?, [drag-lint]DRagLint.Refactor.RenameProof.ProveLocalRename (DRagLint.Refactor.RenameProof.pas) ?, [drag-lint]DRagLint.Refactor.RenameProof.ProveRename (DRagLint.Refactor.RenameProof.pas) ?, [drag-lint]DRagLint.Refactor.RenameProof.RefusalLine (DRagLint.Refactor.RenameProof.pas) ?, [drag-lint]DRagLint.Refactor.RenameProof.TProver.Create (DRagLint.Refactor.RenameProof.pas) ?, [drag-lint]DRagLint.Refactor.RenameProof.TProver.Refuse (DRagLint.Refactor.RenameProof.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.OtherVerbs, DRagLint.Refactor.MultiProjectRename, DRagLint.Refactor.RenameProof</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRenameRefusal = record
    /// <summary>One of the CRefuse* kinds.</summary>
    Kind: string;
    /// <summary>The file; '' when the refusal is about no one place.</summary>
    FilePath: string;
    /// <summary>1-based line; 0 when there is no place.</summary>
    Line: Integer;
    /// <summary>1-based character column; 0 when there is no place.</summary>
    Col: Integer;
    /// <summary>The reason, in words.</summary>
    Why: string;
  end;

  /// <summary>What the proof decided about every occurrence.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]declaration (DRagLint.Refactor.RenameProof.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoRename (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.FinishRename (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.RenameReach (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.Fix.V151.Legacy.FixLocalShadowsField (DRagLint.Fix.V151.Legacy.pas) ?, [drag-lint]DRagLint.LSP.Feature.Rename.HandleRename (DRagLint.LSP.Feature.Rename.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.RenameAcrossOwners (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]DRagLint.Refactor.NamingFix.BuildTargetEdits (DRagLint.Refactor.NamingFix.pas) ?, [drag-lint]DRagLint.Refactor.RenameProof.ProofOf (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.RenameProof.ProveLocalRename (DRagLint.Refactor.RenameProof.pas),
  /// [drag-lint]DRagLint.Refactor.RenameProof.ProveRename (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.RenameProof.RenamePlanJson (DRagLint.Refactor.RenameProof.pas) ?, [drag-lint]DRagLint.Refactor.RenameProof.RenderRenamePlan (DRagLint.Refactor.RenameProof.pas) ?, [drag-lint]DRagLint.Refactor.RenameProof.TProver.Run (DRagLint.Refactor.RenameProof.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Fix.V151.Legacy, [drag-lint]DRagLint.LSP.Feature.Rename, [drag-lint]DRagLint.Refactor.MultiProjectRename, [drag-lint]DRagLint.Refactor.NamingFix, [drag-lint]DRagLint.Refactor.RenameProof</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRenameProof = record
    /// <summary>The proved edits, character columns, sorted back to front per file.</summary>
    Edits: TArray<TRenameEdit>;
    /// <summary>What stops --apply; empty = every occurrence is decided.</summary>
    Refusals: TArray<TRenameRefusal>;
    /// <summary>Edits the resolver's binding decided.</summary>
    Bound: Integer;
    /// <summary>Unbound refs the receiver's static type decided (either way).</summary>
    Typed: Integer;
    /// <summary>Occurrences decided to be another symbol's, left alone.</summary>
    Other: Integer;
    /// <summary>The qualified names renamed together (overloads, overrides, implementers).</summary>
    Group: TArray<string>;
    /// <summary>False when the target is not in the index.</summary>
    Found: Boolean;
  end;

  /// <summary>How `rename --apply` builds.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Refactor.RenameProof.pas) ?, DRagLint.CLI.OtherVerbs.FinishRename (DRagLint.CLI.OtherVerbs.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), DRagLint.Refactor.RenameProof.ApplyRenameGated (DRagLint.Refactor.RenameProof.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.OtherVerbs, DRagLint.MCP.Server, DRagLint.Refactor.RenameProof</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRenameGateOptions = record
    /// <summary>The .dproj; required.</summary>
    Project: string;
    /// <summary>win32 / win64; '' = Win64.</summary>
    Platform: string;
    /// <summary>--rsvars; '' = the Studio the registry names.</summary>
    RsVars: string;
    /// <summary>--build-timeout in seconds; 0 = none.</summary>
    BuildTimeoutSecs: Integer;
    /// <summary>--no-backup.</summary>
    NoBackup: Boolean;
    /// <summary>The other projects that compile the edited units: built before and after, as Project is.</summary>
    AlsoProjects: TArray<string>;
  end;

/// <summary>Proves a store-backed rename: every token of the old name becomes an edit, another symbol's, or a refusal;
/// every token of the new name is checked for capture.</summary>
/// <param name="pStore">The project's index, read-only use. A store that is not SQLite refuses.</param>
/// <param name="pLibraries">The platform libraries, read-only use; empty = none open.</param>
/// <param name="pQName">The target's qualified name. Its overloads, overrides and implementers rename with it.</param>
/// <param name="pNewName">The new name.</param>
/// <returns>The proof; Found = False when the target is not in the index.</returns>
/// <remarks>
/// Reads every source file the index lists that holds either name. Writes nothing. Identity needs a
/// `type_symbol_id`: a NULL, a missing row or an unresolved ancestor is a refusal, never a guess. A chain that reaches a
/// library type ends there: a library class cannot descend from a project class (refused when the target's qualified
/// name is in the library too). A symbol declared inside a routine (a local, a parameter, a local constant or type, a
/// nested routine) is scoped: only the owning routine's own lines are read, no other unit can name it or capture the new
/// name, and any bare occurrence of the new name in those lines refuses as CRefuseCaptureLocal. No library is needed.
/// A published field of a form class is a component: its name in the owning form's and descendants' text .dfm
/// (`object Name: TType`, `inherited Name: TType`, `Prop = Name`, `Prop = Owner.Name`) is an edit. Another form's
/// own component of that name is another symbol's. An item of a `Prop = ( ... )` list is a value like `Prop = Name`
/// (1.52). What cannot be told apart (under an `inline`, an `Owner.Name` list item, a form whose root class is not
/// indexed, an enum value of the same name) refuses as CRefuseDfmNameUnbound. A string literal
/// in any indexed source file that is the component's name, or ends in `.Name`, refuses as CRefuseNameInString
/// (`FindComponent('Name')` compiles either way and finds nothing after the rename); a comment never refuses.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.OtherVerbs.DoRename (DRagLint.CLI.OtherVerbs.pas), DRagLint.LSP.Feature.Rename.HandleRename (DRagLint.LSP.Feature.Rename.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), DRagLint.Refactor.MultiProjectRename.RenameAcrossOwners.TakeOwner (DRagLint.Refactor.MultiProjectRename.pas), DRagLint.Refactor.NamingFix.BuildTargetEdits (DRagLint.Refactor.NamingFix.pas)</para>
/// <para>Calls: Default, DRagLint.Refactor.RenameProof.TProver.Create, DRagLint.Refactor.RenameProof.TProver.Run</para>
/// <para>Returns: Default(TRenameProof); Prover.Run</para>
/// <seealso cref="DRagLint.Refactor.RenameProof.TProver.Create"/>
/// <seealso cref="DRagLint.Refactor.RenameProof.TProver.Run"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ProveRename(const pStore: ISymbolStore; const pLibraries: TArray<ISymbolStore>;
  const pQName, pNewName: string): TRenameProof;

/// <summary>Proves a routine-local rename: BuildLocal's occurrences, plus the ones under a `with`, each decided by the
/// ref the resolver bound on that token, and a check that the routine does not already use the new name.</summary>
/// <param name="pStore">The index, or nil: without one an occurrence under a `with` refuses.</param>
/// <param name="pFile">The source file.</param>
/// <param name="pLine">1-based line of the declaration identifier.</param>
/// <param name="pCol">1-based column of the declaration identifier.</param>
/// <param name="pNewName">The new name.</param>
/// <param name="pColumn">How pCol is counted.</param>
/// <param name="pLibraries">Platform libraries: they tell whether the target of a with could have a member named pNewName. Without one
/// a use under a with refuses with CRefuseNoLibrary.</param>
/// <returns>The proof; Found = False when no local is declared there. With rcEither, when pCol read as bytes and read as characters
/// names two different locals, Found = True, no edit and one CRefuseColumnAmbiguous refusal.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.OtherVerbs.DoRename (DRagLint.CLI.OtherVerbs.pas), DRagLint.Fix.V151.Legacy.FixLocalShadowsField (DRagLint.Fix.V151.Legacy.pas), DRagLint.Refactor.NamingFix.BuildTargetEdits (DRagLint.Refactor.NamingFix.pas)</para>
/// <para>Calls: AddRefusal, Default, DRagLint.Refactor.CompileGate.IsUnderTemp, DRagLint.Refactor.Rename.TRenameRefactoring.BuildLocalScan, DRagLint.Refactor.RenameProof.HasMember, DRagLint.Refactor.RenameProof.ProofOf, DRagLint.Refactor.RenameProof.WithTargetsAreRecords, DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection, System.Classes.TStrings.SetTextStr, System.Generics.Collections.TArray.Contains/2 (+8 more)</para>
/// <para>Returns: Default(TRenameProof); ProofOf(Edits, Refusals)</para>
/// <para>Complexity: 27 (cyclomatic, outer body), 148 lines (full implementation)</para>
/// <para>SQL: reads FILES, REFS, SYMBOLS</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Refactor.CompileGate.IsUnderTemp"/>
/// <seealso cref="DRagLint.Refactor.Rename.TRenameRefactoring.BuildLocalScan"/>
/// <seealso cref="DRagLint.Refactor.RenameProof.HasMember"/>
/// <seealso cref="DRagLint.Refactor.RenameProof.ProofOf"/>
/// <seealso cref="DRagLint.Refactor.RenameProof.WithTargetsAreRecords"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ProveLocalRename(const pStore: ISymbolStore; const pFile: string; pLine, pCol: Integer;
  const pNewName: string; pColumn: TRenameColumn; const pLibraries: TArray<ISymbolStore> = nil): TRenameProof;

/// <summary>One refusal as a line: `file:line:col: refused [kind]: why`.</summary>
/// <param name="pRefusal">The refusal.</param>
/// <returns>The line; the place is left out when there is none.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.OtherVerbs.FinishRename (DRagLint.CLI.OtherVerbs.pas), DRagLint.LSP.Feature.Rename.HandleRename (DRagLint.LSP.Feature.Rename.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), DRagLint.Refactor.NamingFix.BuildTargetEdits (DRagLint.Refactor.NamingFix.pas), DRagLint.Refactor.RenameProof.RenderRenamePlan (DRagLint.Refactor.RenameProof.pas)</para>
/// <para>Calls: System.SysUtils.Format/2</para>
/// <para>Returns: Format('%srefused [%s]: %s', [Place, pRefusal.Kind, pRefusal.Why])</para>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RefusalLine(const pRefusal: TRenameRefusal): string;

/// <summary>The proof as text: the decided counts, then every refusal.</summary>
/// <param name="pProof">The proof.</param>
/// <param name="pQName">The target.</param>
/// <param name="pNewName">The new name.</param>
/// <returns>The plan, several lines.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.OtherVerbs.FinishRename (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: DRagLint.Refactor.RenameProof.RefusalLine, System.SysUtils.Format/2, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.AppendLine/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0, System.SysUtils.TStringHelper.Join/2</para>
/// <para>Returns: SB.ToString</para>
/// <seealso cref="DRagLint.Refactor.RenameProof.RefusalLine"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.AppendLine"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenderRenamePlan(const pProof: TRenameProof; const pQName, pNewName: string): string;

/// <summary>The proof as a JSON object: target, to, edits, bound, typed, other, group, refusals.</summary>
/// <param name="pProof">The proof.</param>
/// <param name="pQName">The target.</param>
/// <param name="pNewName">The new name.</param>
/// <returns>The document.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.OtherVerbs.FinishRename (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: System.JSON.TJSONAncestor.ToJSON/0, System.JSON.TJSONArray.Add/1, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
/// <para>Returns: O.ToJSON</para>
/// <seealso cref="System.JSON.TJSONAncestor.ToJSON"/>
/// <seealso cref="System.JSON.TJSONArray.Add"/>
/// <seealso cref="System.JSON.TJSONArray.AddElement"/>
/// <seealso cref="System.JSON.TJSONArray.Create"/>
/// <seealso cref="System.JSON.TJSONNumber.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenamePlanJson(const pProof: TRenameProof; const pQName, pNewName: string): string;

/// <summary>Writes proved edits through the compile gate: baseline build, all-or-nothing write, after build, rollback.</summary>
/// <param name="pEdits">The proved edits.</param>
/// <param name="pOpts">The project and how to build it.</param>
/// <returns>The gate's outcome; Applied, or a CGate* refusal with its detail. Never raises.</returns>
/// <exception cref="EInOutError"><!-- drag-lint:auto exc -->via DRagLint.Refactor.CompileGate.ApplyGated: nothing staged for %s</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.OtherVerbs.FinishRename (DRagLint.CLI.OtherVerbs.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
/// <para>Calls: Cardinal, Default, DRagLint.Refactor.CompileGate.ApplyGated, DRagLint.Refactor.CompileGate.FreshScratchName, DRagLint.Refactor.RenameProof.RenameGateFiles, System.SysUtils.ExpandFileName, System.SysUtils.Format/2, System.SysUtils.FormatDateTime/2, System.SysUtils.Now, Writeln</para>
/// <para>Returns: Default(TGateOutcome); ApplyGated(Req)</para>
/// <para>Catches: EInOutError (swallowed); Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Refactor.CompileGate.ApplyGated"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.FreshScratchName"/>
/// <seealso cref="DRagLint.Refactor.RenameProof.RenameGateFiles"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ApplyRenameGated(const pEdits: TArray<TRenameEdit>; const pOpts: TRenameGateOptions): TGateOutcome;

/// <summary>The whole new bytes of every file the edits touch, each file read and re-encoded in its own format (ANSI, or
/// UTF-8 with or without a BOM): the TGateFile list ApplyGated and ProveInScratch take.</summary>
/// <param name="pEdits">The proved edits; each must still find its OldName at its column.</param>
/// <returns>One TGateFile per distinct file, path expanded; nil for no edits.</returns>
/// <exception cref="Exception">Raised when a file cannot be read or an edit no longer matches its text
/// (TTextEditApplier.ApplyToText).</exception>
/// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// Reads files only; writes nothing. Shared by ApplyRenameGated and the LSP rename's compile gate (GATE-B, 1.66).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.OtherVerbs.FinishRename (DRagLint.CLI.OtherVerbs.pas), DRagLint.LSP.Feature.Rename.CompileGateReason (DRagLint.LSP.Feature.Rename.pas), DRagLint.Refactor.RenameProof.ApplyRenameGated (DRagLint.Refactor.RenameProof.pas)</para>
/// <para>Calls: Default, DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyToText, DRagLint.Refactor.TextEdit.TTextFileFormat.Encode, DRagLint.Refactor.TextEdit.TTextFileFormat.ReadFile, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.GetEnumerator, System.Generics.Collections.TDictionary.TPairEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TPairEnumerator.MoveNext, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.Generics.Collections.TObjectDictionary.Create/2, System.SysUtils.ExpandFileName</para>
/// <seealso cref="DRagLint.Refactor.TextEdit.TTextEditApplier.ApplyToText"/>
/// <seealso cref="DRagLint.Refactor.TextEdit.TTextFileFormat.Encode"/>
/// <seealso cref="DRagLint.Refactor.TextEdit.TTextFileFormat.ReadFile"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
/// <seealso cref="System.Generics.Collections.TDictionary.GetEnumerator"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenameGateFiles(const pEdits: TArray<TRenameEdit>): TArray<TGateFile>;
/// <summary>The test seam of the rename guards older than the gate, whose fixtures do not compile:
/// DRAGLINT_RENAME_TEST_UNGATED=1 with every edit under %TEMP% / C:\TEMP.</summary>
/// <param name="pEdits">The edits about to be written.</param>
/// <returns>True when the caller may write without the gate.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.OtherVerbs.FinishRename (DRagLint.CLI.OtherVerbs.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
/// <para>Calls: DRagLint.Refactor.CompileGate.IsUnderTemp, System.SysUtils.GetEnvironmentVariable</para>
/// <para>Returns: GetEnvironmentVariable(CSeamVar) = '1'</para>
/// <seealso cref="DRagLint.Refactor.CompileGate.IsUnderTemp"/>
/// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenameUngatedSeam(const pEdits: TArray<TRenameEdit>): Boolean;

implementation

uses
  DRagLint.FieldRepo.DfmWrite { TDfmwOutput },
  DRagLint.Refactor.LastChange { undo-change },
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.Math,
  System.JSON,
  System.RegularExpressions, DRagLint.Core.DelphiName, DRagLint.Refactor.UnitDirectives,
  System.Generics.Collections,
  DRagLint.Core.Model, // dl:unit DRagLint.Core.Model accepted -- the one spelling of a ref kind the parser writes
  System.Generics.Defaults,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Param,
  TreeSitter,
  DRagLint.Core.Encoding, // 1.52 EXTGAPS2: Utf8ByteColToCharCol
  DRagLint.Refactor.ChangeSignature.Family, // 2.13: LeftOutIncludes
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Refactor.TextEdit,
  DRagLint.Refactor.TypeNames,
  DRagLint.Storage.SQLite;

const
  CSeamVar        = 'DRAGLINT_RENAME_TEST_UNGATED';
  CCertain        = 'certain';
  CMaxChainDepth  = 64;
  CMsPerSec       = 1000;
  CKindEventBind  = 'event-binding';
  CKindParam      = 'param';
  CKindLocal      = 'local_var';
  CKindProperty   = 'property';
  CKindField      = 'field';
  CKindMethod     = 'method';
  CKindUnit       = 'unit';
  CKindClass      = 'class';
  CKindForm       = 'form';
  CKindInterface  = 'interface';
  CKindAlias      = 'type';
  CDirOverride    = 'override';
  CDirOverload    = 'overload';
  CRootClass      = 'TObject';
  CLocalOwners    = '''method'', ''procedure'', ''function'', ''constructor'', ''destructor'', ''operator''';
  CNotLocal       = '''' + CKindParam + ''', ''' + CKindLocal + '''';
  CTypeKinds      = '''class'', ''form'', ''interface'', ''record'', ''type'', ''object''';
  CRoutineKinds: array[0..4] of string = (CKindMethod, 'procedure', 'function', 'constructor', 'destructor');
  CBinaryDfmNote  = 'binary .dfm';
  CIncludeExt     = '.inc';

type
  TSymRow = record
    Id, FileId, ParentId: Int64;
    Kind, Name, QName, Modifiers, Directives: string;
    Line, Col, EndLine, ImplLine, ImplEndLine: Integer;
    VisExplicit: Boolean;
  end;

  TRefRow = record
    Id, FileId, SymbolId, Enclosing, ReceiverType: Int64;
    Kind, ReceiverText, ExternalTarget, Confidence: string;
    Line, Col: Integer;
    HasReceiverRow: Boolean;
    ElementText: string;  { ref_element_types: `A[i]`'s type when the project does not declare it }
    ReceiverTypeText: string;  { ref_types.type_qname of the receiver when it has no project symbol: `Lines: TStringList` }
  end;

  TChainVerdict = (cvTarget, cvOther, cvUndecided);

  TWithSpan = record
    StartLine, StartCol, EndLine, EndCol: Integer;
  end;

  { Lines of one file a routine-local symbol can be named on. }
  TScopeSpan = record
    FileId: Int64;
    First, Last: Integer;
  end;

  { One identifier token of a source file. }
  TTok = record
    Path: string;
    FileId: Int64;
    Line, Col, ByteCol: Integer;
    Qualified: Boolean;
    Text: string;
    Start: Integer;
  end;

  TRefMap = TObjectDictionary<string, TList<TRefRow>>;
  TDeclMap = TDictionary<string, TSymRow>;

  { One proof run. Holds the two names' refs and symbols, the group, the class family and the per-file caches. }
  TProver = class // dl:ok god-class@2b0a -- one proof run: its readers and its caches are private to this unit and live one call // dl:ok high-response@2b0a -- the same: the response set is the SQL it reads
  private
    FStore     : ISymbolStore;
    FConn      : TFDConnection;
    FLibs      : TArray<TFDConnection>;
    FQName     : string;
    FOld       : string;
    FNew       : string;
    FHasFacts  : Boolean;
    FHasElementFacts: Boolean;
    FSeamNoLib : Boolean;
    FGroup     : TDictionary<Int64, TSymRow>;
    FStartCls  : TDictionary<Int64, Boolean>;
    FAncestors : TDictionary<Int64, Boolean>;
    FDescend   : TDictionary<Int64, Boolean>;
    FLibRoots  : TList<string>;
    FIsMember  : Boolean;
    FIsRoutineLocal: Boolean;
    FScoped    : Boolean;
    FScope     : TList<TScopeSpan>;
    FTargetInLib: Boolean;
    FOldSyms   : TArray<TSymRow>;
    FNewSyms   : TArray<TSymRow>;
    FOldRefs   : TRefMap;
    FNewRefs   : TRefMap;
    FSymCache  : TDictionary<Int64, TSymRow>;
    FWithCache : TDictionary<string, TArray<TWithSpan>>;
    FPropCache : TDictionary<Int64, TArray<TSymRow>>;
    FEdits     : TList<TRenameEdit>;
    FRefusals  : TList<TRenameRefusal>;
    FSeenRefuse: TDictionary<string, Boolean>;
    FBound     : Integer;
    FTyped     : Integer;
    FOther     : Integer;
    procedure Refuse(const pKind, pFile: string; pLine, pCol: Integer; const pWhy: string);
    procedure AddEdit(const pFile: string; pLine, pCol: Integer);
    function SymRow(pId: Int64): TSymRow;
    function ReadSyms(const pWhere: string; const pName: string): TArray<TSymRow>;
    function LoadRefs(const pName: string): TRefMap;
    function LibKindOf(const pName: string; out pKind: string): Boolean;
    function LibChainDeclares(const pStart, pName: string): Boolean;
    function LibHasUnitLevel(const pName: string): Boolean;
    function LibHasMember(const pName: string): Boolean;
    function LibHasQName(const pQName: string): Boolean;
    function LibAny(const pSql, pName: string): Boolean;
    function HelperDeclares(pType: Int64; const pName: string): Boolean;
    function Members(pType: Int64; const pName: string): TArray<TSymRow>;
    function FollowAlias(const pAlias: TSymRow; out pNext: Int64; out pKind, pWhy: string): TChainVerdict;
    function NextInChain(const pType: TSymRow; out pNext: Int64; out pKind, pWhy: string): TChainVerdict;
    function DecideChain(pType, pFromFile: Int64; out pKind, pWhy: string): TChainVerdict;
    function EnclosingClass(pSym: Int64): Int64;
    function InWith(const pPath: string; pLine, pByteCol: Integer): Boolean;
    function WithChainLacks(pType: Int64; out pWhy: string): Boolean;
    function BareScopeIsTarget(const pRow: TRefRow; out pWhy: string): Boolean;
    function ScopeNameFree(const pRow: TRefRow; out pWhy: string): Boolean;
    function FileUsesFile(pFile, pTarget: Int64): Boolean;
    function DecideBareInWith(const pTok: TTok; const pRow: TRefRow; out pWhy: string): Boolean;
    function IndexResolvedWithLibrary: Boolean;
    function PropertyOwnerAt(pFileId: Int64; pLine: Integer): Int64;
    class function IsSpecifierToken(const pText: string; pStart: Integer): Boolean; static;
    function DecideInherited(pFileId: Int64; pLine: Integer; out pKind, pWhy: string): TChainVerdict;
    function DecideOutsideElement(const pType: string; out pKind, pWhy: string): TChainVerdict;
    function DecideCast(const pType: string; pFromFile: Int64; out pKind, pWhy: string): TChainVerdict;
    class function IsDeclArgName(const pPath: string; pLine, pByteCol: Integer; out pRoutineLine: Integer): Boolean; static;
    function InScope(pFileId: Int64; pLine: Integer): Boolean;
    function IsTargetsOwnHeader(pRoutineLine: Integer): Boolean;
    procedure BuildScope;
    procedure CheckScopeIncludes(pFileId: Int64; const pPath: string; pLines: TStringList);
    function ChainMemberExists(pClass: Int64; const pName: string): Boolean;
    procedure AddDelegates(const pIface: TSymRow; pWork: TQueue<TSymRow>);
    function SpecifierHeadType(const pTok: TTok; const pRow: TRefRow): Int64;
    function LeavesIntoLibrary(const pRow: TRefRow): Boolean;
    function IsRepublished(const pProp: TSymRow): Boolean;
    procedure AddRepublished(const pProp: TSymRow; pWork: TQueue<TSymRow>);
    procedure CheckLinkedObjects;
    procedure BuildGroup;
    procedure BuildFamily;
    procedure CheckNewNameDeclarations;
    procedure CheckForInSites;
    class procedure AddDeclTokens(const pSyms: TArray<TSymRow>; pFileId: Int64; pLines: TStringList; pMap: TDeclMap); static;
    procedure TakeVerdict(const pTok: TTok; pVerdict: TChainVerdict; const pKind, pWhy: string);
    procedure ClassifyNoRef(const pTok: TTok);
    procedure ClassifyUnbound(const pTok: TTok; const pRow: TRefRow);
    function StandsBeforeDeclaration(const pTok: TTok; pSymbol: Int64): Boolean;
    procedure ClassifyOldToken(const pTok: TTok; pDecls: TDeclMap);
    procedure CheckBareSite(const pTok: TTok; const pRef: TRefRow);
    procedure ClassifyNewToken(const pTok: TTok; pDecls: TDeclMap);
    class function HasRefAt(const pTok: TTok; pMap: TRefMap): Boolean; static;
    procedure RefuseDirective(const pTok: TTok; pIsOld: Boolean);
    procedure RefuseIncluded(const pTok: TTok);
    procedure CheckLeftOutIncludes;
    procedure ScanFile(pFileId: Int64; const pPath: string);
    procedure ProcessDfmRefs;
    procedure ScanDfmNames(const pPath, pText: string);
    procedure ScanDfmComponent(const pPath, pText: string; pInstances: TStringList);
    function OwnerInstances: TStringList;
    procedure RefuseUnbound(const pPath: string; pLine, pAt: Integer; pInInline, pRootKnown: Boolean);
    procedure CheckNameInStrings;
    procedure CheckDfmNames;
  public
    constructor Create(const pStore: ISymbolStore; const pLibraries: TArray<ISymbolStore>; const pQName, pNewName: string);
    destructor Destroy; override;
    function Run: TRenameProof;
  end;

function KeyOf(pFileId: Int64; pLine, pCol: Integer): string;
begin
  Result:= Format('%d:%d:%d', [pFileId, pLine, pCol]);
end;

function IsSourceFile(const pPath: string): Boolean;
begin
  Result:= MatchText(ExtractFileExt(pPath), ['.pas', '.dpr', '.dpk', '.pp', '.lpr']);
end;

function IsClassKind(const pKind: string): Boolean;
begin
  Result:= MatchText(pKind, [CKindClass, CKindForm, CKindInterface, 'record', 'object']);
end;

function HasWord(const pHay, pWord: string): Boolean;
begin
  Result:= ContainsText(' ' + pHay.Replace(',', ' ').Replace(';', ' ') + ' ', ' ' + pWord + ' ');
end;

function ProofOf(pEdits: TList<TRenameEdit>; pRefusals: TList<TRenameRefusal>): TRenameProof;
var
  Comparer: IComparer<TRenameEdit>;
begin
  Result:= Default(TRenameProof);
  Comparer:= TComparer<TRenameEdit>.Construct(
    function(const pA, pB: TRenameEdit): Integer
    begin
      Result:= CompareText(pA.FilePath, pB.FilePath);
      if Result = 0 then Result:= pB.Line - pA.Line;
      if Result = 0 then Result:= pB.Col - pA.Col;
    end);
  pEdits.Sort(Comparer);
  { One position, one edit: two rows on one token would rewrite it twice. }
  for var I:= pEdits.Count - 1 downto 1 do
    if SameText(pEdits[I].FilePath, pEdits[I - 1].FilePath) and (pEdits[I].Line = pEdits[I - 1].Line) and (pEdits[I].Col = pEdits[I - 1].Col) then
      pEdits.Delete(I);
  Result.Edits:= pEdits.ToArray;
  Result.Refusals:= pRefusals.ToArray;
end;

// ---------------------------------------------------------------------------
// TProver: set-up and small readers
// ---------------------------------------------------------------------------

constructor TProver.Create(const pStore: ISymbolStore; const pLibraries: TArray<ISymbolStore>; const pQName, pNewName: string);
begin
  inherited Create;
  FStore:= pStore;
  FQName:= pQName;
  FOld  := pQName.Substring(pQName.LastIndexOf('.') + 1);
  FNew  := pNewName;
  FConn := (pStore as TSQLiteSymbolStore).GetConnection;
  for var Lib in pLibraries do
    if Lib is TSQLiteSymbolStore then FLibs:= FLibs + [(Lib as TSQLiteSymbolStore).GetConnection];
  FGroup     := TDictionary<Int64, TSymRow>.Create;
  FStartCls  := TDictionary<Int64, Boolean>.Create;
  FAncestors := TDictionary<Int64, Boolean>.Create;
  FDescend   := TDictionary<Int64, Boolean>.Create;
  FLibRoots  := TList<string>.Create;
  FSymCache  := TDictionary<Int64, TSymRow>.Create;
  FWithCache := TDictionary<string, TArray<TWithSpan>>.Create;
  FPropCache := TDictionary<Int64, TArray<TSymRow>>.Create;
  FEdits     := TList<TRenameEdit>.Create;
  FRefusals  := TList<TRenameRefusal>.Create;
  FScope     := TList<TScopeSpan>.Create;
  FSeenRefuse:= TDictionary<string, Boolean>.Create;
end;

destructor TProver.Destroy;
begin
  FSeenRefuse.Free;
  FRefusals.Free;
  FScope.Free;
  FEdits.Free;
  FPropCache.Free;
  FWithCache.Free;
  FSymCache.Free;
  FLibRoots.Free;
  FDescend.Free;
  FAncestors.Free;
  FStartCls.Free;
  FGroup.Free;
  FOldRefs.Free;
  FNewRefs.Free;
  inherited Destroy;
end;

procedure TProver.Refuse(const pKind, pFile: string; pLine, pCol: Integer; const pWhy: string);
var
  R: TRenameRefusal;
begin
  var Key:= pKind + '|' + UpperCase(pFile) + '|' + IntToStr(pLine) + '|' + IntToStr(pCol) + '|' + pWhy;
  if FSeenRefuse.ContainsKey(Key) then Exit;
  FSeenRefuse.Add(Key, True);
  R.Kind:= pKind;
  R.FilePath:= pFile;
  R.Line:= pLine;
  R.Col:= pCol;
  R.Why:= pWhy;
  FRefusals.Add(R);
end;

procedure TProver.AddEdit(const pFile: string; pLine, pCol: Integer);
var
  E: TRenameEdit;
begin
  E.FilePath:= pFile;
  E.Line:= pLine;
  E.Col:= pCol;
  E.OldName:= FOld;
  E.NewName:= FNew;
  FEdits.Add(E);
end;

function ReadSymRow(pQ: TFDQuery): TSymRow;
begin
  Result:= Default(TSymRow);
  Result.Id        := pQ.FieldByName('id').AsLargeInt;
  Result.FileId    := pQ.FieldByName('file_id').AsLargeInt;
  Result.ParentId  := pQ.FieldByName('parent_id').AsLargeInt;
  Result.Kind      := pQ.FieldByName('kind').AsString;
  Result.Name      := pQ.FieldByName('name').AsString;
  Result.QName     := pQ.FieldByName('qualified_name').AsString;
  Result.Modifiers := pQ.FieldByName('modifiers').AsString;
  Result.Directives:= pQ.FieldByName('directives').AsString;
  Result.Line      := pQ.FieldByName('start_line').AsInteger;
  Result.Col       := pQ.FieldByName('start_col').AsInteger;
  Result.EndLine   := pQ.FieldByName('end_line').AsInteger;
  Result.ImplLine  := pQ.FieldByName('impl_start_line').AsInteger;
  Result.ImplEndLine:= pQ.FieldByName('impl_end_line').AsInteger;
  Result.VisExplicit:= pQ.FieldByName('vis_explicit').AsInteger <> 0;
end;

const
  CSymCols = 'SELECT id, file_id, parent_id, kind, name, qualified_name, modifiers, directives, start_line, start_col, ' +
             'end_line, impl_start_line, impl_end_line, vis_explicit FROM symbols WHERE ';

function TProver.SymRow(pId: Int64): TSymRow;
begin
  Result:= Default(TSymRow);
  if pId <= 0 then Exit;
  if FSymCache.TryGetValue(pId, Result) then Exit;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= CSymCols + 'id = :i';
    Q.ParamByName('i').AsLargeInt:= pId;
    Q.Open;
    if not Q.Eof then Result:= ReadSymRow(Q);
  finally
    Q.Free;
  end;
  FSymCache.AddOrSetValue(pId, Result);
end;

function TProver.ReadSyms(const pWhere: string; const pName: string): TArray<TSymRow>;
begin
  Result:= nil;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= CSymCols + pWhere;
    Q.ParamByName('n').AsWideString:= pName;
    Q.Open;
    while not Q.Eof do
    begin
      Result:= Result + [ReadSymRow(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TProver.LoadRefs(const pName: string): TRefMap;
begin
  Result:= TRefMap.Create([doOwnsValues]);
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT r.id, r.file_id, r.symbol_id, r.enclosing_symbol_id, r.kind, r.receiver_text, r.external_target, ' +
                 'r.start_line, r.start_col, ce.confidence, ' +
                 (if FHasFacts then 'rr.receiver_ref_id, t.type_symbol_id, t.type_qname AS receiver_type_text, ' else 'NULL AS receiver_ref_id, NULL AS type_symbol_id, NULL AS receiver_type_text, ') +
                 (if FHasElementFacts then 'e.type_symbol_id AS element_type, e.type_qname AS element_text '
                  else 'NULL AS element_type, NULL AS element_text ') +
                 'FROM refs r LEFT JOIN call_edges ce ON ce.ref_id = r.id ' +
                 (if FHasFacts then 'LEFT JOIN ref_receivers rr ON rr.ref_id = r.id LEFT JOIN ref_types t ON t.ref_id = rr.receiver_ref_id ' else '') +
                 (if FHasElementFacts then 'LEFT JOIN ref_element_types e ON e.ref_id = r.id ' else '') +
                 'WHERE r.name_text = :n COLLATE NOCASE';
    Q.ParamByName('n').AsWideString:= pName;
    Q.Open;
    var FId:= Q.FieldByName('id');
    var FFile:= Q.FieldByName('file_id');
    var FSym:= Q.FieldByName('symbol_id');
    var FEncl:= Q.FieldByName('enclosing_symbol_id');
    var FKind:= Q.FieldByName('kind');
    var FRcv:= Q.FieldByName('receiver_text');
    var FExt:= Q.FieldByName('external_target');
    var FConf:= Q.FieldByName('confidence');
    var FLine:= Q.FieldByName('start_line');
    var FCol:= Q.FieldByName('start_col');
    var FRcvRef:= Q.FieldByName('receiver_ref_id');
    var FRcvType:= Q.FieldByName('type_symbol_id');
    var FElemType:= Q.FieldByName('element_type');
    var FElemText:= Q.FieldByName('element_text');
    var FRcvTypeText:= Q.FieldByName('receiver_type_text');
    while not Q.Eof do
    begin
      var Row:= Default(TRefRow);
      Row.Id            := FId.AsLargeInt;
      Row.FileId        := FFile.AsLargeInt;
      Row.SymbolId      := FSym.AsLargeInt;
      Row.Enclosing     := FEncl.AsLargeInt;
      Row.Kind          := FKind.AsString;
      Row.ReceiverText  := FRcv.AsString;
      Row.ExternalTarget:= FExt.AsString;
      Row.Confidence    := FConf.AsString;
      Row.Line          := FLine.AsInteger;
      Row.Col           := FCol.AsInteger;
      Row.HasReceiverRow:= not FRcvRef.IsNull;
      Row.ReceiverType  := if FElemType.IsNull then FRcvType.AsLargeInt else FElemType.AsLargeInt;
      Row.ElementText   := FElemText.AsString;
      Row.ReceiverTypeText:= FRcvTypeText.AsString;
      var Key:= KeyOf(Row.FileId, Row.Line, Row.Col);
      var Rows: TList<TRefRow>;
      if not Result.TryGetValue(Key, Rows) then
      begin
        Rows:= TList<TRefRow>.Create;
        Result.Add(Key, Rows);
      end;
      Rows.Add(Row);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TProver.LibKindOf(const pName: string; out pKind: string): Boolean;
begin
  Result:= False;
  pKind:= '';
  for var Conn in FLibs do
  begin
    var Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= Conn;
      Q.SQL.Text:= 'SELECT kind FROM symbols WHERE name = :n COLLATE NOCASE AND kind IN (' + CTypeKinds + ') LIMIT 1';
      Q.ParamByName('n').AsWideString:= pName;
      Q.Open;
      if not Q.Eof then
      begin
        pKind:= Q.Fields[0].AsString;
        Exit(True);
      end;
    finally
      Q.Free;
    end;
  end;
end;

function TProver.LibChainDeclares(const pStart, pName: string): Boolean;
begin
  Result:= False;
  for var Conn in FLibs do
  begin
    var Seen:= TDictionary<string, Boolean>.Create;
    var Q:= TFDQuery.Create(nil);
    var Work:= TQueue<string>.Create;
    try
      Q.Connection:= Conn;
      Q.SQL.Text:= 'SELECT s.id, (SELECT COUNT(*) FROM symbols m WHERE m.parent_id = s.id AND m.name = :m COLLATE NOCASE) AS hits ' +
                   'FROM symbols s WHERE s.name = :n COLLATE NOCASE AND s.kind IN (' + CTypeKinds + ')';
      var QA:= TFDQuery.Create(nil);
      try
        QA.Connection:= Conn;
        QA.SQL.Text:= 'SELECT ancestor_name FROM type_ancestors WHERE symbol_id = :i';
        Work.Enqueue(pStart);
        while Work.Count > 0 do
        begin
          var Name:= Work.Dequeue;
          if Seen.ContainsKey(LowerCase(Name)) then Continue;
          Seen.Add(LowerCase(Name), True);
          Q.Close;
          Q.ParamByName('n').AsWideString:= Name;
          Q.ParamByName('m').AsWideString:= pName;
          Q.Open;
          while not Q.Eof do
          begin
            if Q.Fields[1].AsInteger > 0 then Exit(True);
            QA.Close;
            QA.ParamByName('i').AsLargeInt:= Q.Fields[0].AsLargeInt;
            QA.Open;
            while not QA.Eof do
            begin
              Work.Enqueue(QA.Fields[0].AsString);
              QA.Next;
            end;
            Q.Next;
          end;
        end;
      finally
        QA.Free;
      end;
    finally
      Work.Free;
      Q.Free;
      Seen.Free;
    end;
  end;
end;

function TProver.LibAny(const pSql, pName: string): Boolean;
begin
  Result:= False;
  for var Conn in FLibs do
  begin
    var Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= Conn;
      Q.SQL.Text:= pSql;
      Q.ParamByName('n').AsWideString:= pName;
      Q.Open;
      if not Q.Eof then Exit(True);
    finally
      Q.Free;
    end;
  end;
end;

function TProver.LibHasUnitLevel(const pName: string): Boolean;
begin
  Result:= LibAny('SELECT 1 FROM symbols s JOIN symbols p ON p.id = s.parent_id WHERE s.name = :n COLLATE NOCASE AND p.kind = ''' + CKindUnit + ''' LIMIT 1', pName);
end;

function TProver.LibHasMember(const pName: string): Boolean;
begin
  Result:= LibAny('SELECT 1 FROM symbols s JOIN symbols p ON p.id = s.parent_id WHERE s.name = :n COLLATE NOCASE AND p.kind IN (' + CTypeKinds + ') LIMIT 1', pName);
end;

function TProver.LibHasQName(const pQName: string): Boolean;
begin
  Result:= LibAny('SELECT 1 FROM symbols WHERE qualified_name = :n COLLATE NOCASE LIMIT 1', pQName);
end;

function TProver.HelperDeclares(pType: Int64; const pName: string): Boolean;
begin
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT 1 FROM type_helpers h JOIN symbols m ON m.parent_id = h.helper_symbol_id ' +
                 'WHERE h.target_symbol_id = :t AND m.name = :n COLLATE NOCASE LIMIT 1';
    Q.ParamByName('t').AsLargeInt:= pType;
    Q.ParamByName('n').AsWideString:= pName;
    Q.Open;
    Result:= not Q.Eof;
  finally
    Q.Free;
  end;
end;

function TProver.Members(pType: Int64; const pName: string): TArray<TSymRow>;
begin
  Result:= ReadSyms(Format('parent_id = %d AND name = :n COLLATE NOCASE AND kind NOT IN (%s)', [pType, CNotLocal]), pName);
end;

// ---------------------------------------------------------------------------
// The chain: which class answers to the old name, from a receiver's static type
// ---------------------------------------------------------------------------

function TProver.FollowAlias(const pAlias: TSymRow; out pNext: Int64; out pKind, pWhy: string): TChainVerdict;
begin
  pNext:= 0;
  pKind:= '';
  pWhy := '';
  var Sig:= '';
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT signature FROM symbols WHERE id = :i';
    Q.ParamByName('i').AsLargeInt:= pAlias.Id;
    Q.Open;
    if not Q.Eof then Sig:= Trim(Q.Fields[0].AsString);
  finally
    Q.Free;
  end;
  if Sig.StartsWith('^') then Sig:= Trim(Sig.Substring(1));
  var Lt:= Pos('<', Sig);
  var Head:= if Lt > 0 then Copy(Sig, 1, Lt - 1) else Sig;
  Head:= Head.Substring(Head.LastIndexOf('.') + 1);
  var Plain:= Head <> '';
  for var C in Head do
    if not IsNameChar(C) then Plain:= False;
  var Followable:= Plain and not SameText(Head, pAlias.Name) and not ContainsText(Sig, ' ');
  if not Followable then
  begin
    pKind:= CRefuseReceiverUntyped;
    pWhy := Format('the receiver''s type %s is an alias of "%s", which no member lookup follows', [pAlias.Name, Sig]);
    Exit(cvUndecided);
  end;
  var Cands:= ReadSyms('name = :n COLLATE NOCASE AND kind IN (' + CTypeKinds + ')', Head);
  var LibKind: string;
  var InLib:= LibKindOf(Head, LibKind);
  if (Length(Cands) > 1) or ((Length(Cands) = 1) and InLib) then
  begin
    pKind:= CRefuseAmbiguousType;
    pWhy := Format('the alias %s names "%s", which means more than one type', [pAlias.Name, Head]);
    Exit(cvUndecided);
  end;
  if Length(Cands) = 1 then
  begin
    pNext:= Cands[0].Id;
    Exit(cvTarget); { cvTarget here: go on with pNext }
  end;
  if InLib then Exit(cvOther);
  pKind:= if Length(FLibs) = 0 then CRefuseNoLibrary else CRefuseUnresolvedAncestor;
  pWhy := Format('the alias %s names "%s", which neither index holds', [pAlias.Name, Head]);
  Result:= cvUndecided;
end;

function TProver.NextInChain(const pType: TSymRow; out pNext: Int64; out pKind, pWhy: string): TChainVerdict;
begin
  pNext:= 0;
  pKind:= '';
  pWhy := '';
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT ancestor_name, ancestor_kind, ancestor_symbol_id FROM type_ancestors WHERE symbol_id = :i ORDER BY ordinal LIMIT 1';
    Q.ParamByName('i').AsLargeInt:= pType.Id;
    Q.Open;
    if Q.Eof then Exit(cvOther); { the root of a project chain: only TObject above it }
    var AncId:= Q.FieldByName('ancestor_symbol_id').AsLargeInt;
    var AncName:= Q.FieldByName('ancestor_name').AsString;
    if AncId > 0 then
    begin
      if SameText(SymRow(AncId).Kind, CKindInterface) and not SameText(pType.Kind, CKindInterface) then Exit(cvOther);
      pNext:= AncId;
      Exit(cvTarget); { cvTarget here: go on with pNext }
    end;
    var LibKind: string;
    if LibKindOf(AncName, LibKind) then Exit(cvOther);
    pKind:= if Length(FLibs) = 0 then CRefuseNoLibrary else CRefuseUnresolvedAncestor;
    pWhy := Format('%s descends from %s, which %s', [pType.Name, AncName,
      if Length(FLibs) = 0 then 'only a library could name, and none is open' else 'neither index holds']);
    Result:= cvUndecided;
  finally
    Q.Free;
  end;
end;

function TProver.DecideChain(pType, pFromFile: Int64; out pKind, pWhy: string): TChainVerdict; // dl:ok too-many-exit-points@25c8 -- a ladder of final verdicts: each Exit is one reason the walk stops
var
  FirstVerdict: TChainVerdict;
begin
  pKind:= '';
  pWhy := '';
  FirstVerdict:= cvOther;
  var Seen:= False;
  var Cur := pType;
  for var Depth:= 1 to CMaxChainDepth do
  begin
    var T:= SymRow(Cur);
    if T.Id = 0 then Break;
    var Next: Int64:= 0;
    var Step: TChainVerdict;
    if SameText(T.Kind, CKindAlias) then
    begin
      Step:= FollowAlias(T, Next, pKind, pWhy);
      if Step = cvUndecided then Exit(cvUndecided);
      if Step = cvOther then
      begin
        if Seen then
        begin
          pKind:= CRefuseOverloadSet;
          pWhy := Format('"%s" is overloaded and the chain goes on into the library', [FOld]);
          Exit(cvUndecided);
        end;
        if FTargetInLib then
        begin
          pKind:= CRefuseAmbiguousType;
          pWhy := Format('%s is in the library too, so a library chain does not rule it out', [FQName]);
          Exit(cvUndecided);
        end;
        Exit(cvOther);
      end;
      Cur:= Next;
      Continue;
    end;
    if HelperDeclares(T.Id, FOld) then
    begin
      pKind:= CRefuseHelperMember;
      pWhy := Format('a helper of %s declares "%s"', [T.Name, FOld]);
      Exit(cvUndecided);
    end;
    var Mems:= Members(T.Id, FOld);
    if Length(Mems) > 0 then
    begin
      if Seen then
      begin
        pKind:= CRefuseOverloadSet;
        pWhy := Format('"%s" is overloaded and declared on more than one level of the chain', [FOld]);
        Exit(cvUndecided);
      end;
      var AnyTarget:= False;
      var AnyOther := False;
      var Overload := False;
      for var M in Mems do
      begin
        if HasWord(M.Modifiers, 'strict') or
           ((HasWord(M.Modifiers, 'private') or HasWord(M.Modifiers, 'protected')) and (M.FileId <> pFromFile)) then
        begin
          pKind:= CRefuseInvisibleMember;
          pWhy := Format('%s is not visible from this unit, so the compiler looks further up the chain', [M.QName]);
          Exit(cvUndecided);
        end;
        if FGroup.ContainsKey(M.Id) then AnyTarget:= True else AnyOther:= True;
        if HasWord(M.Directives, CDirOverload) then Overload:= True;
      end;
      if AnyTarget and AnyOther then
      begin
        pKind:= CRefuseOverloadSet;
        pWhy := Format('%s declares "%s" more than once and only some of them are the target', [T.Name, FOld]);
        Exit(cvUndecided);
      end;
      FirstVerdict:= if AnyTarget then cvTarget else cvOther;
      if not Overload then Exit(FirstVerdict);
      Seen:= True;
    end;
    Step:= NextInChain(T, Next, pKind, pWhy);
    if Step = cvUndecided then
    begin
      if not Seen then Exit(cvUndecided);
      pKind:= CRefuseOverloadSet;
      pWhy := Format('"%s" is overloaded and the chain above %s is not known', [FOld, T.Name]);
      Exit(cvUndecided);
    end;
    if Step = cvOther then
    begin
      if Seen then
        Exit(FirstVerdict);
      if FTargetInLib then
      begin
        pKind:= CRefuseAmbiguousType;
        pWhy := Format('%s is in the library too, so a library chain does not rule it out', [FQName]);
        Exit(cvUndecided);
      end;
      Exit(cvOther);
    end;
    Cur:= Next;
  end;
  pKind:= CRefuseUnresolvedAncestor;
  pWhy := 'the receiver''s chain does not end';
  Result:= cvUndecided;
end;

function TProver.EnclosingClass(pSym: Int64): Int64;
begin
  Result:= 0;
  var Cur:= pSym;
  for var Depth:= 1 to CMaxChainDepth do
  begin
    var S:= SymRow(Cur);
    if S.Id = 0 then Exit;
    if IsClassKind(S.Kind) then Exit(S.Id);
    Cur:= S.ParentId;
  end;
end;

function TProver.InWith(const pPath: string; pLine, pByteCol: Integer): Boolean;
var
  Spans: TArray<TWithSpan>;
  Src: TBytes; { 1.52 EXTGAPS2: spans in CHARACTER columns, the token's index column }

  procedure Collect(const pNode: TTSNode);
  begin
    if pNode.IsNull then Exit;
    if pNode.NodeType = 'with' then
    begin
      var S: TWithSpan;
      S.StartLine:= Integer(pNode.StartPoint.Row) + 1;
      S.StartCol := Utf8ByteColToCharCol(Src, pNode.StartByte, pNode.StartPoint.Column) + 1;
      S.EndLine  := Integer(pNode.EndPoint.Row) + 1;
      S.EndCol   := Utf8ByteColToCharCol(Src, pNode.EndByte, pNode.EndPoint.Column) + 1;
      Spans:= Spans + [S];
    end;
    for var I:= 0 to pNode.NamedChildCount - 1 do Collect(pNode.NamedChild(I));
  end;

begin
  var Key:= UpperCase(pPath);
  if not FWithCache.TryGetValue(Key, Spans) then
  begin
    Spans:= nil;
    var PF:= TAstParseCache.Get(pPath);
    Src:= PF.Src;
    if PF.Tree <> nil then Collect(PF.Tree.RootNode);
    FWithCache.Add(Key, Spans);
  end;
  Result:= False;
  for var S in Spans do
  begin
    var AtOrAfterStart:= (pLine > S.StartLine) or ((pLine = S.StartLine) and (pByteCol >= S.StartCol));
    var BeforeEnd     := (pLine < S.EndLine) or ((pLine = S.EndLine) and (pByteCol < S.EndCol));
    if AtOrAfterStart and BeforeEnd then Exit(True);
  end;
end;

{ 2.3.1 RENAMELIB23: True when no level of pType's chain can supply FOld to a bare name: no project level, no helper
  declares it, and where the chain leaves the project the library proves the rest (TObject / IInterface at a project
  root) does not declare it either. False with pWhy naming the level that might, or the evidence that is missing. }
function TProver.WithChainLacks(pType: Int64; out pWhy: string): Boolean;
begin
  Result:= False;
  pWhy:= '';
  var Cur:= pType;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT ancestor_name, ancestor_symbol_id FROM type_ancestors WHERE symbol_id = :i ORDER BY ordinal LIMIT 1';
    var ParamI:= Q.ParamByName('i');
    for var Depth:= 1 to CMaxChainDepth do
    begin
      var T:= SymRow(Cur);
      if (T.Id = 0) or SameText(T.Kind, CKindAlias) then
      begin
        pWhy:= Format('the type %s is not one project class', [if T.Id = 0 then '?' else T.QName]);
        Exit;
      end;
      if HelperDeclares(T.Id, FOld) or (Length(Members(T.Id, FOld)) > 0) then
      begin
        pWhy:= Format('%s or a helper of it declares "%s"', [T.QName, FOld]);
        Exit;
      end;
      Q.Close;
      ParamI.AsLargeInt:= T.Id;
      Q.Open;
      var AncName:= if Q.Eof then '' else Q.Fields[0].AsString;
      var AncId:= if Q.Eof then 0 else Q.Fields[1].AsLargeInt;
      if (AncId > 0) and not (SameText(SymRow(AncId).Kind, CKindInterface) and not SameText(T.Kind, CKindInterface)) then
      begin
        Cur:= AncId;
        Continue;
      end;
      if (AncName = '') or (AncId > 0) then
        AncName:= if SameText(T.Kind, CKindInterface) then 'IInterface' else 'TObject';
      var LibKind: string;
      if Length(FLibs) = 0 then
        pWhy:= Format('%s descends from %s, which this index does not hold; whether %s declares "%s" needs the platform ' +
          'library: pass --library-db <file>, or index with --library-db', [T.QName, AncName, AncName, FOld])
      else if not LibKindOf(AncName, LibKind) then
        pWhy:= Format('%s descends from %s, which neither index holds', [T.QName, AncName])
      else if LibChainDeclares(AncName, FOld) then
        pWhy:= Format('%s descends from %s, and the library declares "%s" on that chain', [T.QName, AncName, FOld])
      else
        Result:= True;
      Exit;
    end;
    pWhy:= Format('the chain of %s is deeper than %d levels', [SymRow(pType).QName, CMaxChainDepth]);
  finally
    Q.Free;
  end;
end;

{ 2.3.1 RENAMELIB23: with every with target proved silent on FOld, True when the bare name at pRow can only mean the
  target: the target is unit-level and visible from the site's file (its own unit or a used one), no local, parameter
  or nested routine of the enclosing routines and no project symbol outside a type shares the name, Self's chain
  (in a method) cannot supply it, and the library declares no "FOld" outside a type. }
function TProver.BareScopeIsTarget(const pRow: TRefRow; out pWhy: string): Boolean;
begin
  Result:= False;
  pWhy:= '';
  var TargetFile: Int64:= 0;
  for var G in FGroup.Values do
    if SameText(SymRow(G.ParentId).Kind, CKindUnit) then
      TargetFile:= G.FileId
    else
      pWhy:= Format('%s is not unit-level, so only a with target or Self could supply it', [FQName]);
  if (pWhy <> '') or (TargetFile = 0) or not ScopeNameFree(pRow, pWhy) then Exit;
  if Length(FLibs) = 0 then
    pWhy:= Format('whether a library unit declares "%s" needs the platform library: pass --library-db <file>', [FOld])
  else if LibAny('SELECT 1 FROM symbols s LEFT JOIN symbols p ON p.id = s.parent_id WHERE s.name = :n COLLATE NOCASE ' +
            'AND s.kind NOT IN (' + CNotLocal + ') AND (p.id IS NULL OR p.kind NOT IN (' + CTypeKinds + ')) LIMIT 1', FOld) then
    pWhy:= Format('the library declares a "%s" outside any type: a used unit could supply it', [FOld])
  else if (TargetFile <> pRow.FileId) and not FileUsesFile(pRow.FileId, TargetFile) then
    pWhy:= Format('this unit does not use the unit of %s', [FQName])
  else
    Result:= True;
end;

{ 2.3.1 RENAMELIB23: True when no local, parameter or nested routine of the routines enclosing pRow, no project symbol
  outside a type and (in a method) no level of Self's chain shares FOld; False with pWhy naming the one that does. }
function TProver.ScopeNameFree(const pRow: TRefRow; out pWhy: string): Boolean;
begin
  Result:= False;
  pWhy:= '';
  var Chain:= TDictionary<Int64, Boolean>.Create;
  try
    var SelfCls: Int64:= 0;
    var Cur:= pRow.Enclosing;
    for var Depth:= 1 to CMaxChainDepth do
    begin
      var S:= SymRow(Cur);
      if IsClassKind(S.Kind) then SelfCls:= S.Id;
      if (S.Id = 0) or not MatchText(S.Kind, CRoutineKinds) then Break;
      Chain.AddOrSetValue(S.Id, True);
      Cur:= S.ParentId;
    end;
    for var S in ReadSyms('name = :n COLLATE NOCASE', FOld) do
    begin
      if FGroup.ContainsKey(S.Id) then Continue;
      var Elsewhere:= not Chain.ContainsKey(S.ParentId);
      if Elsewhere and (MatchText(S.Kind, [CKindParam, CKindLocal]) or IsClassKind(SymRow(S.ParentId).Kind)) then Continue;
      pWhy:= Format('%s (%s) could answer the bare name here too', [S.QName, S.Kind]);
      Exit;
    end;
    if (SelfCls > 0) and not WithChainLacks(SelfCls, pWhy) then
      pWhy:= 'Self: ' + pWhy
    else
      Result:= True;
  finally
    Chain.Free;
  end;
end;

{ 2.3.1 RENAMELIB23: True when the file pFile names the unit of pTarget in a uses clause. }
function TProver.FileUsesFile(pFile, pTarget: Int64): Boolean;
begin
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT 1 FROM unit_uses WHERE file_id = :f AND target_file_id = :t LIMIT 1';
    Q.ParamByName('f').AsLargeInt:= pFile;
    Q.ParamByName('t').AsLargeInt:= pTarget;
    Q.Open;
    Result:= not Q.Eof;
  finally
    Q.Free;
  end;
end;

{ 2.3.1 RENAMELIB23: a bare unbound name inside the BODY of one or more `with` statements. An index resolved without
  the library leaves it unbound when a with target's chain leaves the project (the resolver may not fall through what
  it cannot see). True when every head of every enclosing with has a project type whose chain is proved silent on
  FOld (WithChainLacks) and the scope beyond proves the target (BareScopeIsTarget). False with pWhy naming the with
  and the missing evidence. }
function TProver.DecideBareInWith(const pTok: TTok; const pRow: TRefRow; out pWhy: string): Boolean;
var
  Src: TBytes;
  Withs: TArray<TTSNode>;

  function CharCol(const pNode: TTSNode; pEnd: Boolean): Integer;
  begin
    Result:= if pEnd then Utf8ByteColToCharCol(Src, pNode.EndByte, pNode.EndPoint.Column) + 1
             else Utf8ByteColToCharCol(Src, pNode.StartByte, pNode.StartPoint.Column) + 1;
  end;

  function Covers(const pNode: TTSNode): Boolean;
  begin
    var SL:= Integer(pNode.StartPoint.Row) + 1;
    var EL:= Integer(pNode.EndPoint.Row) + 1;
    var AtOrAfterStart:= (pTok.Line > SL) or ((pTok.Line = SL) and (pTok.ByteCol >= CharCol(pNode, False)));
    var BeforeEnd:= (pTok.Line < EL) or ((pTok.Line = EL) and (pTok.ByteCol < CharCol(pNode, True)));
    Result:= AtOrAfterStart and BeforeEnd;
  end;

  procedure Collect(const pNode: TTSNode);
  begin
    if pNode.IsNull or not Covers(pNode) then Exit;
    if (pNode.NodeType = 'with') and not pNode.ChildByField('body').IsNull and Covers(pNode.ChildByField('body')) then
      Withs:= Withs + [pNode];
    for var I:= 0 to pNode.NamedChildCount - 1 do Collect(pNode.NamedChild(I));
  end;

  function HeadType(const pHead: TTSNode): Int64;
  begin
    var Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= FConn;
      Q.SQL.Text:= 'SELECT t.type_symbol_id FROM refs r JOIN ref_types t ON t.ref_id = r.id ' +
                   'WHERE r.file_id = :f AND r.end_line = :l AND r.end_col = :c AND t.type_symbol_id > 0';
      Q.ParamByName('f').AsLargeInt:= pTok.FileId;
      Q.ParamByName('l').AsInteger:= Integer(pHead.EndPoint.Row) + 1;
      Q.ParamByName('c').AsInteger:= CharCol(pHead, True);
      Q.Open;
      Result:= if Q.Eof then 0 else Q.Fields[0].AsLargeInt;
      Q.Next;
      if not Q.Eof then Result:= 0; { two typed refs end there: not one head type }
    finally
      Q.Free;
    end;
  end;

begin
  Result:= False;
  pWhy:= '';
  Withs:= nil;
  var PF:= TAstParseCache.Get(pTok.Path);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Collect(PF.Tree.RootNode);
  if Withs = nil then Exit;
  for var W in Withs do
    for var I:= 0 to W.ChildCount - 1 do
    begin
      var C:= W.Child(I);
      if C.NodeType = 'kDo' then Break;
      if (C.NodeType = 'kWith') or (C.NodeType = ',') or (C.NodeType = 'comment') then Continue;
      var HeadText:= Trim(TEncoding.UTF8.GetString(Src, C.StartByte, C.EndByte - C.StartByte));
      var Where:= Format('inside `with %s do` (line %d): ', [HeadText, Integer(W.StartPoint.Row) + 1]);
      var Ty:= HeadType(C);
      if Ty <= 0 then
      begin
        pWhy:= Where + Format('the with target "%s" has no one project type in the index', [HeadText]);
        Exit;
      end;
      if not WithChainLacks(Ty, pWhy) then
      begin
        pWhy:= Where + pWhy;
        Exit;
      end;
    end;
  if not BareScopeIsTarget(pRow, pWhy) then
  begin
    pWhy:= 'every with target is proved not to declare "' + FOld + '", but ' + pWhy;
    Exit;
  end;
  Result:= True;
end;

{ 2.3.1 RENAMELIB23: True when the index's resolve pass read a library (schema_meta external_stores). }
function TProver.IndexResolvedWithLibrary: Boolean;
begin
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT 1 FROM schema_meta WHERE key = ''external_stores'' AND value LIKE ''[{%'' LIMIT 1';
    Q.Open;
    Result:= not Q.Eof;
  finally
    Q.Free;
  end;
end;

function TProver.PropertyOwnerAt(pFileId: Int64; pLine: Integer): Int64;
var
  Props: TArray<TSymRow>;
begin
  Result:= 0;
  if not FPropCache.TryGetValue(pFileId, Props) then
  begin
    Props:= nil;
    var Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= FConn;
      Q.SQL.Text:= 'SELECT parent_id, start_line, end_line FROM symbols WHERE file_id = :f AND kind = ''' + CKindProperty + '''';
      Q.ParamByName('f').AsLargeInt:= pFileId;
      Q.Open;
      while not Q.Eof do
      begin
        var R:= Default(TSymRow);
        R.ParentId:= Q.Fields[0].AsLargeInt;
        R.Line:= Q.Fields[1].AsInteger;
        R.ImplLine:= Q.Fields[2].AsInteger; { the end line, in this cache }
        Props:= Props + [R];
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    FPropCache.Add(pFileId, Props);
  end;
  for var P in Props do
    if InRange(pLine, P.Line, P.ImplLine) then Exit(P.ParentId);
end;

{ True when the word before the token is a property specifier and the token is not behind a dot. }
class function TProver.IsSpecifierToken(const pText: string; pStart: Integer): Boolean;
begin
  var P:= pStart - 1;
  while (P >= 1) and CharInSet(pText[P], [' ', #9, #13, #10]) do Dec(P);
  var E:= P;
  while (P >= 1) and IsNameChar(pText[P]) do Dec(P);
  Result:= MatchText(Copy(pText, P + 1, E - P), ['read', 'write', 'stored']);
end;

{ True when the token names a parameter in a header the index keeps no symbol for (a procedural type, a forward header,
  an implementation header): a declaration binds to nothing. A token in the parameter's TYPE is not one. pRoutineLine:
  the first line of the routine whose implementation header holds the token; 0 for any other header. }
class function TProver.IsDeclArgName(const pPath: string; pLine, pByteCol: Integer; out pRoutineLine: Integer): Boolean;
var
  Found: Boolean;
  FoundLine: Integer;
  Src: TBytes; { 1.52 EXTGAPS2: pByteCol is an index (character) column; node columns are bytes }

  procedure Walk(const pNode, pParent: TTSNode; pHeaderOf: Integer);
  begin
    if Found or pNode.IsNull then Exit;
    var SL:= Integer(pNode.StartPoint.Row) + 1;
    var EL:= Integer(pNode.EndPoint.Row) + 1;
    if (pLine < SL) or (pLine > EL) then Exit;
    if (pNode.NodeType = 'identifier') and (SL = pLine) and (Utf8ByteColToCharCol(Src, pNode.StartByte, pNode.StartPoint.Column) + 1 = pByteCol) then
    begin
      if pParent.IsNull or (pParent.NodeType <> 'declArg') then Exit;
      var TypeNode:= pParent.ChildByField('type');
      Found:= TypeNode.IsNull or (pNode.StartByte < TypeNode.StartByte);
      if Found then FoundLine:= pHeaderOf;
      Exit;
    end;
    var IsProc:= pNode.NodeType = 'defProc';
    var Header:= if IsProc then pNode.ChildByField('header') else Default(TTSNode);
    for var I:= 0 to pNode.NamedChildCount - 1 do
    begin
      var Ch:= pNode.NamedChild(I);
      if not IsProc then Walk(Ch, pNode, pHeaderOf)
      else if Ch = Header then Walk(Ch, pNode, SL)
      else Walk(Ch, pNode, 0);
    end;
  end;

begin
  Found:= False;
  FoundLine:= 0;
  var PF:= TAstParseCache.Get(pPath);
  Src:= PF.Src;
  if PF.Tree <> nil then Walk(PF.Tree.RootNode, Default(TTSNode), 0);
  Result:= Found;
  pRoutineLine:= FoundLine;
end;

function TProver.InScope(pFileId: Int64; pLine: Integer): Boolean;
begin
  Result:= False;
  for var Span in FScope do
    if (Span.FileId = pFileId) and InRange(pLine, Span.First, Span.Last) then Exit(True);
end;

{ True when pRoutineLine starts the implementation of the routine a parameter of the group belongs to. }
function TProver.IsTargetsOwnHeader(pRoutineLine: Integer): Boolean;
begin
  Result:= False;
  if pRoutineLine <= 0 then Exit;
  for var S in FGroup.Values do
    if SameText(S.Kind, CKindParam) and (SymRow(S.ParentId).ImplLine = pRoutineLine) then Exit(True);
end;

{ A symbol declared inside a routine has a scope the index knows: the routine's declaration and implementation lines. }
procedure TProver.BuildScope;

  procedure AddSpan(pFileId: Int64; pFirst, pLast: Integer);
  var
    Span: TScopeSpan;
  begin
    Span.FileId:= pFileId;
    Span.First:= pFirst;
    Span.Last:= Max(pFirst, pLast);
    FScope.Add(Span);
  end;

begin
  FScoped:= FGroup.Count > 0;
  for var S in FGroup.Values do
    if not MatchText(SymRow(S.ParentId).Kind, CRoutineKinds) then FScoped:= False;
  if not FScoped then Exit;
  for var S in FGroup.Values do
  begin
    var P:= SymRow(S.ParentId);
    AddSpan(S.FileId, S.Line, S.EndLine);
    AddSpan(P.FileId, P.Line, P.EndLine);
    if P.ImplLine > 0 then AddSpan(P.FileId, P.ImplLine, P.ImplEndLine);
  end;
end;

{ The index holds no refs inside an include: one inside the routine could use either name. }
procedure TProver.CheckScopeIncludes(pFileId: Int64; const pPath: string; pLines: TStringList);
const
  CIncludeDirective = '(\{|\(\*)\$(I|INCLUDE)\s';
begin
  for var Span in FScope do
    if Span.FileId = pFileId then
      for var L:= Span.First to Min(Span.Last, pLines.Count) do
        if TNameRegEx.IsMatch(pLines[L - 1], CIncludeDirective, [roIgnoreCase]) then
          Refuse(CRefuseNoRefOccurrence, pPath, L, 0, 'an {$I} inside the routine: included text holds no refs, so an occurrence there cannot be decided');
end;

{ `inherited Name` holds no ref: it names what the enclosing method's class's PARENT answers to. }
function TProver.DecideInherited(pFileId: Int64; pLine: Integer; out pKind, pWhy: string): TChainVerdict;
begin
  pKind:= CRefuseNoRefOccurrence;
  pWhy := 'an `inherited` call outside any method the index holds';
  Result:= cvUndecided;
  var Owner: Int64:= 0;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT parent_id FROM symbols WHERE file_id = :f AND impl_start_line <= :l AND impl_end_line >= :l ' +
                 'AND impl_start_line > 0 AND kind NOT IN (' + CNotLocal + ') ORDER BY impl_start_line DESC LIMIT 1';
    Q.ParamByName('f').AsLargeInt:= pFileId;
    Q.ParamByName('l').AsInteger:= pLine;
    Q.Open;
    if not Q.Eof then Owner:= Q.Fields[0].AsLargeInt;
  finally
    Q.Free;
  end;
  var OwnerRow:= SymRow(Owner);
  if not IsClassKind(OwnerRow.Kind) then Exit;
  var Next: Int64;
  case NextInChain(OwnerRow, Next, pKind, pWhy) of
    cvTarget: Result:= DecideChain(Next, pFileId, pKind, pWhy);
    cvOther: Result:= cvOther;
  end;
end;

function TProver.ChainMemberExists(pClass: Int64; const pName: string): Boolean;
begin
  Result:= False;
  var Cur:= pClass;
  for var Depth:= 1 to CMaxChainDepth do
  begin
    var T:= SymRow(Cur);
    if T.Id = 0 then Exit;
    if Length(Members(T.Id, pName)) > 0 then Exit(True);
    var Next: Int64;
    var K, W: string;
    var Step:= NextInChain(T, Next, K, W);
    if Step <> cvTarget then
    begin
      { above the project: ask the library when one is open }
      var Q:= TFDQuery.Create(nil);
      try
        Q.Connection:= FConn;
        Q.SQL.Text:= 'SELECT ancestor_name FROM type_ancestors WHERE symbol_id = :i ORDER BY ordinal LIMIT 1';
        Q.ParamByName('i').AsLargeInt:= T.Id;
        Q.Open;
        var Root:= if Q.Eof then CRootClass else Q.Fields[0].AsString;
        Exit(LibChainDeclares(Root, pName) or ((Step = cvUndecided) and not FSeamNoLib));
      finally
        Q.Free;
      end;
    end;
    Cur:= Next;
  end;
end;

// ---------------------------------------------------------------------------
// The group and the family
// ---------------------------------------------------------------------------

{ 150 RF: `property P: TImpl read FImpl implements IFoo` -- TImpl need not list IFoo, the compiler answers IFoo's members with
  TImpl's by NAME, so the member of the class chain that the delegate answers with belongs to the group of IFoo's method.
  An interface-typed delegate needs nothing (its implementors carry their own edges); a delegate type that is not one
  project class cannot be renamed whole. }
procedure TProver.AddDelegates(const pIface: TSymRow; pWork: TQueue<TSymRow>);
const
  CMaxChain = 64;
begin
  var Props:= TList<TPair<TSymRow, string>>.Create;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'WITH RECURSIVE sub(id) AS (SELECT :i UNION SELECT a.symbol_id FROM type_ancestors a JOIN sub ON a.ancestor_symbol_id = sub.id) ' +
                 'SELECT e.impl_symbol_id, p.signature FROM dispatch_edges e JOIN symbols p ON p.id = e.impl_symbol_id ' +
                 'WHERE e.kind = ''delegates'' AND e.base_symbol_id IN (SELECT id FROM sub)';
    Q.ParamByName('i').AsLargeInt:= pIface.Id;
    Q.Open;
    while not Q.Eof do
    begin
      Props.Add(TPair<TSymRow, string>.Create(SymRow(Q.Fields[0].AsLargeInt), Trim(Q.Fields[1].AsString)));
      Q.Next;
    end;
    for var P in Props do
    begin
      var Types:= ReadSyms('name = :n COLLATE NOCASE AND kind IN (' + CTypeKinds + ')', P.Value);
      if (Length(Types) = 1) and SameText(Types[0].Kind, CKindInterface) then Continue;
      var Found:= False;
      if (Length(Types) = 1) and MatchText(Types[0].Kind, [CKindClass, CKindForm]) then
      begin
        var Cur:= Types[0].Id;
        for var Step:= 1 to CMaxChain do
        begin
          for var M in Members(Cur, FOld) do
            if SameText(M.Kind, CKindMethod) then
            begin
              Found:= True;
              if not FGroup.ContainsKey(M.Id) then
              begin
                FGroup.Add(M.Id, M);
                pWork.Enqueue(M);
              end;
            end;
          if Found then Break;
          Q.Close;
          Q.SQL.Text:= 'SELECT ancestor_symbol_id FROM type_ancestors WHERE symbol_id = :i ORDER BY ordinal LIMIT 1';
          Q.ParamByName('i').AsLargeInt:= Cur;
          Q.Open;
          Cur:= if Q.Eof then 0 else Q.Fields[0].AsLargeInt;
          if Cur <= 0 then Break;
        end;
      end;
      if not Found then
        Refuse(CRefuseImplementsUnindexed, FStore.GetFilePath(P.Key.FileId), P.Key.Line, 0,
          Format('%s delegates %s to "%s", which is not one project class declaring "%s"', [P.Key.QName, pIface.Name, P.Value, FOld]));
    end;
  finally
    Q.Free;
    Props.Free;
  end;
end;
{ `property X;` without a type: it raises the visibility of the property X of an ancestor, or adds specifiers to it; no property of its own. }
function TProver.IsRepublished(const pProp: TSymRow): Boolean;
begin
  if not SameText(pProp.Kind, CKindProperty) then Exit(False);
  var Text: TArray<string>:= ReadSourceFileLines(FStore.GetFilePath(pProp.FileId));
  var Decl: string:= string.Join(' ', Copy(Text, pProp.Line - 1, Max(pProp.EndLine - pProp.Line, 0) + 1));
  Result:= TNameRegEx.IsMatch(Decl, '\bproperty\s+&?' + TNameRegEx.Escape(FOld) + '\b(?!\s*[:\[])', [roIgnoreCase]);
end;

{ 2.11 REFACT311: a property and every `property X;` that republishes it have one name. The one it republishes is looked for above it,
  the republishing ones below it; both join the group. }
procedure TProver.AddRepublished(const pProp: TSymRow; pWork: TQueue<TSymRow>);

  procedure Join(pId: Int64);
  begin
    if FGroup.ContainsKey(pId) then Exit;
    var Row: TSymRow:= SymRow(pId);
    FGroup.Add(pId, Row);
    pWork.Enqueue(Row);
  end;

const
  CBelow = 'WITH RECURSIVE kin(id) AS (SELECT :i UNION SELECT a.symbol_id FROM type_ancestors a JOIN kin ON a.ancestor_symbol_id = kin.id) ' +
    'SELECT s.id FROM symbols s JOIN kin ON kin.id = s.parent_id WHERE s.kind = ''property'' AND s.name = :n COLLATE NOCASE';
  CAbove = 'WITH RECURSIVE kin(id, up) AS (SELECT :i, 0 UNION SELECT a.ancestor_symbol_id, kin.up + 1 FROM type_ancestors a JOIN kin ON a.symbol_id = kin.id ' +
    'WHERE a.ancestor_symbol_id > 0 AND kin.up < 64) SELECT s.id FROM symbols s JOIN kin ON kin.id = s.parent_id ' +
    'WHERE kin.up > 0 AND s.kind = ''property'' AND s.name = :n COLLATE NOCASE ORDER BY kin.up LIMIT 1';
begin
  var Q: TFDQuery:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    if IsRepublished(pProp) then
    begin
      Q.SQL.Text:= CAbove;
      Q.ParamByName('i').AsLargeInt:= pProp.ParentId;
      Q.ParamByName('n').AsWideString:= FOld;
      Q.Open;
      if Q.Eof then
        Refuse(CRefuseRedeclaredProperty, FStore.GetFilePath(pProp.FileId), pProp.Line, 0,
          Format('%s republishes a property of a class that this index does not hold; that name cannot be changed here', [pProp.QName]))
      else Join(Q.Fields[0].AsLargeInt);
    end;
    Q.Close;
    Q.SQL.Text:= CBelow;
    Q.ParamByName('i').AsLargeInt:= pProp.ParentId;
    Q.ParamByName('n').AsWideString:= FOld;
    Q.Open;
    while not Q.Eof do
    begin
      if not FGroup.ContainsKey(Q.Fields[0].AsLargeInt) and IsRepublished(SymRow(Q.Fields[0].AsLargeInt)) then Join(Q.Fields[0].AsLargeInt);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TProver.BuildGroup;
begin
  var Work:= TQueue<TSymRow>.Create;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT base_symbol_id, impl_symbol_id, confidence FROM dispatch_edges WHERE base_symbol_id = :i OR impl_symbol_id = :i';
    var FirstFile: Int64:= 0;
    for var S in ReadSyms('qualified_name = :n COLLATE NOCASE', FQName) do
    begin
      { 2.9 WRITEPATH29: overloads share a file; another file is a namesake of the unit, whose symbol nobody named }
      if FirstFile = 0 then FirstFile:= S.FileId;
      if S.FileId <> FirstFile then
        Refuse(CRefuseAmbiguousTarget, FStore.GetFilePath(S.FileId), S.Line, 0,
          Format('%s is declared in %s too; use the index of the project that holds only the one you mean', [FQName, FStore.GetFilePath(FirstFile)]));
      FGroup.AddOrSetValue(S.Id, S);
      Work.Enqueue(S);
    end;
    while Work.Count > 0 do
    begin
      var S:= Work.Dequeue;
      var HasBase:= False;
      Q.Close;
      Q.ParamByName('i').AsLargeInt:= S.Id;
      Q.Open;
      while not Q.Eof do
      begin
        var Base:= Q.Fields[0].AsLargeInt;
        var Impl:= Q.Fields[1].AsLargeInt;
        if Impl = S.Id then HasBase:= True;
        var Peer:= SymRow(if Impl = S.Id then Base else Impl);
        if not SameText(Q.Fields[2].AsString, CCertain) then
          Refuse(CRefuseGroupUncertain, FStore.GetFilePath(Peer.FileId), Peer.Line, 0,
            Format('the dispatch edge between %s and %s is %s', [S.QName, Peer.QName, Q.Fields[2].AsString]));
        if not SameText(Peer.Name, FOld) then
          Refuse(CRefuseGroupNameDiffers, FStore.GetFilePath(Peer.FileId), Peer.Line, 0,
            Format('%s dispatches to %s, which has another name', [S.QName, Peer.QName]))
        else if not FGroup.ContainsKey(Peer.Id) then
        begin
          FGroup.Add(Peer.Id, Peer);
          Work.Enqueue(Peer);
        end;
        Q.Next;
      end;
      if SameText(SymRow(S.ParentId).Kind, CKindInterface) then AddDelegates(SymRow(S.ParentId), Work);
      if SameText(S.Kind, CKindProperty) then AddRepublished(S, Work);
      if HasWord(S.Directives, CDirOverride) and not HasBase then
        Refuse(CRefuseOverrideOfLibrary, FStore.GetFilePath(S.FileId), S.Line, 0,
          Format('%s overrides a method the index does not hold; its base cannot be renamed', [S.QName]));
    end;
  finally
    Q.Free;
    Work.Free;
  end;
end;

{ `procedure memset; cdecl; external ..` in the implementation of a unit that links x.obj: the object file is its caller. }
procedure TProver.CheckLinkedObjects;
begin
  for var S: TSymRow in FGroup.Values do
  begin
    if not MatchText(S.Kind, ['procedure', 'function']) or IsClassKind(SymRow(S.ParentId).Kind) then Continue;
    var Path: string:= FStore.GetFilePath(S.FileId);
    var Text: TArray<string>:= ReadSourceFileLines(Path);
    if not LinksObjectFile(string.Join(#10, Text)) then Continue;
    var Impl: Integer:= 0;
    while (Impl < Length(Text)) and not SameText(Text[Impl].Trim, 'implementation') do Inc(Impl);
    if (S.Line > Impl) and IsLinkedDeclaration(string.Join(' ', Copy(Text, S.Line - 1, Max(S.EndLine - S.Line, 0) + 1))) then
      Refuse(CRefuseLinkedObject, Path, S.Line, 0,
        Format('the unit links object files with {$L ..}, and they reach %s by this name', [S.QName]));
  end;
end;

procedure TProver.BuildFamily;
begin
  var Up  := TQueue<Int64>.Create;
  var Down:= TQueue<Int64>.Create;
  var QUp := TFDQuery.Create(nil);
  var QDn := TFDQuery.Create(nil);
  try
    QUp.Connection:= FConn;
    QUp.SQL.Text:= 'SELECT ancestor_symbol_id, ancestor_name, ordinal FROM type_ancestors WHERE symbol_id = :i';
    QDn.Connection:= FConn;
    QDn.SQL.Text:= 'SELECT symbol_id FROM type_ancestors WHERE ancestor_symbol_id = :i';
    FIsRoutineLocal:= True;
    for var S in FGroup.Values do
    begin
      var Parent:= SymRow(S.ParentId);
      if IsClassKind(Parent.Kind) or SameText(Parent.Kind, CKindUnit) or (Parent.Id = 0) then FIsRoutineLocal:= False;
      if not IsClassKind(Parent.Kind) then Continue;
      FIsMember:= True;
      if not FStartCls.ContainsKey(Parent.Id) then
      begin
        FStartCls.Add(Parent.Id, True);
        Up.Enqueue(Parent.Id);
        Down.Enqueue(Parent.Id);
      end;
    end;
    while Up.Count > 0 do
    begin
      var Id:= Up.Dequeue;
      var Row:= SymRow(Id);
      if MatchText(Row.Kind, [CKindClass, CKindForm]) and not FLibRoots.Contains(CRootClass) then FLibRoots.Add(CRootClass);
      QUp.Close;
      QUp.ParamByName('i').AsLargeInt:= Id;
      QUp.Open;
      while not QUp.Eof do
      begin
        var Anc:= QUp.Fields[0].AsLargeInt;
        if Anc > 0 then
        begin
          if not FAncestors.ContainsKey(Anc) then
          begin
            FAncestors.Add(Anc, True);
            Up.Enqueue(Anc);
          end;
        end
        else if not FLibRoots.Contains(QUp.Fields[1].AsString) then
          FLibRoots.Add(QUp.Fields[1].AsString);
        QUp.Next;
      end;
    end;
    while Down.Count > 0 do
    begin
      var Id:= Down.Dequeue;
      QDn.Close;
      QDn.ParamByName('i').AsLargeInt:= Id;
      QDn.Open;
      while not QDn.Eof do
      begin
        var Kid:= QDn.Fields[0].AsLargeInt;
        if not FDescend.ContainsKey(Kid) then
        begin
          FDescend.Add(Kid, True);
          Down.Enqueue(Kid);
        end;
        QDn.Next;
      end;
    end;
  finally
    QDn.Free;
    QUp.Free;
    Down.Free;
    Up.Free;
  end;
end;

{ 1.61 EXT item 11: every ref of the old name bound to the group whose span holds a for-in
  iterable, not the name (IsForInImplicitSite), is a refusal -- no token there to rewrite. }
procedure TProver.CheckForInSites;
begin
  var Files:= TObjectDictionary<Int64, TStringList>.Create([doOwnsValues]);
  try
    for var Rows in FOldRefs.Values do
      for var Row in Rows do
      begin
        if (Row.SymbolId = 0) or not FGroup.ContainsKey(Row.SymbolId) then Continue;
        var Lines: TStringList;
        if not Files.TryGetValue(Row.FileId, Lines) then
        begin
          Lines:= TStringList.Create;
          Files.Add(Row.FileId, Lines);
          var Path:= FStore.GetFilePath(Row.FileId);
          if TFile.Exists(Path) then
          begin
            var Text: string;
            TTextFileFormat.ReadFile(Path, Text);
            Lines.Text:= Text;
          end;
        end;
        if (Row.Line < 1) or (Row.Line > Lines.Count) then Continue;
        if IsForInImplicitSite(FOld, Row.ReceiverText, Lines[Row.Line - 1], Row.Col) then
          Refuse(CRefuseForInSite, FStore.GetFilePath(Row.FileId), Row.Line, Row.Col,
            Format('a for-in loop calls %s here implicitly: the compiler looks it up by that name, so the loop would stop compiling', [FOld]));
      end;
  finally
    Files.Free;
  end;
end;

procedure TProver.CheckNewNameDeclarations;
begin
  { A local hides what the new name means elsewhere; only its own routine can tell, and ClassifyNewToken asks that. }
  if FScoped then Exit;
  var Path0:= '';
  for var S in FGroup.Values do
  begin
    Path0:= FStore.GetFilePath(S.FileId);
    Break;
  end;
  { The index holds no refs inside an include, so an occurrence of the new name there cannot be decided. }
  var IncReason:= TRenameRefactoring.IncludeUseReason(FStore, FNew);
  if IncReason <> '' then Refuse(CRefuseCaptureNoRef, Path0, 0, 0, 'the new name: ' + IncReason);
  for var S in FNewSyms do
  begin
    if MatchText(S.Kind, [CKindParam, CKindLocal]) then Continue;
    { a case-only rename: the NOCASE lookup returns the renamed symbol itself, which is not a collision }
    if FGroup.ContainsKey(S.Id) then Continue;
    var P:= SymRow(S.ParentId);
    if FIsMember then
    begin
      if FStartCls.ContainsKey(P.Id) or FAncestors.ContainsKey(P.Id) or FDescend.ContainsKey(P.Id) then
        Refuse(CRefuseNewNameCollides, FStore.GetFilePath(S.FileId), S.Line, 0,
          Format('%s is in the renamed member''s class family: one would hide the other', [S.QName]));
    end
    else if SameText(P.Kind, CKindUnit) then
      Refuse(CRefuseNewNameCollides, FStore.GetFilePath(S.FileId), S.Line, 0,
        Format('%s is unit-level too: which one a bare name means depends on the uses order', [S.QName]));
  end;
  if (Length(FLibs) = 0) and not FSeamNoLib then
  begin
    Refuse(CRefuseNoLibrary, Path0, 0, 0, 'the proof that the new name meets nothing in the library needs the platform library: pass --library-db');
    Exit;
  end;
  if FIsMember then
  begin
    for var Root in FLibRoots do
      if LibChainDeclares(Root, FNew) then
        Refuse(CRefuseNewNameInLibrary, Path0, 0, 0, Format('the library class %s or an ancestor declares "%s"', [Root, FNew]));
  end
  else if LibHasUnitLevel(FNew) then
    Refuse(CRefuseNewNameInLibrary, Path0, 0, 0, Format('a library unit declares "%s" at unit level', [FNew]));
  { The members of each class's own implemented interfaces. }
  for var S in FGroup.Values do
    if SameText(S.Kind, CKindMethod) then
    begin
      var Q:= TFDQuery.Create(nil);
      try
        Q.Connection:= FConn;
        Q.SQL.Text:= 'SELECT ancestor_name FROM type_ancestors WHERE symbol_id = :i AND ancestor_symbol_id IS NULL AND ordinal > 0';
        Q.ParamByName('i').AsLargeInt:= S.ParentId;
        Q.Open;
        while not Q.Eof do
        begin
          if (Length(FLibs) = 0) and not FSeamNoLib then
            Refuse(CRefuseImplementsUnindexed, FStore.GetFilePath(S.FileId), S.Line, 0,
              Format('%s implements %s, which no index holds', [SymRow(S.ParentId).Name, Q.Fields[0].AsString]))
          else if LibChainDeclares(Q.Fields[0].AsString, FOld) then
            Refuse(CRefuseImplementsUnindexed, FStore.GetFilePath(S.FileId), S.Line, 0,
              Format('%s implements %s, a library interface that declares "%s"', [SymRow(S.ParentId).Name, Q.Fields[0].AsString, FOld]));
          Q.Next;
        end;
      finally
        Q.Free;
      end;
    end;
end;

// ---------------------------------------------------------------------------
// The tokens
// ---------------------------------------------------------------------------

{ The token each symbol's declaration and implementation header sits on, per file: key 'line:charcol'. }
class procedure TProver.AddDeclTokens(const pSyms: TArray<TSymRow>; pFileId: Int64; pLines: TStringList; pMap: TDeclMap);
begin
  { 1.52 EXTGAPS2 / BK-COLS2: every index column (.pas and .dfm) is a CHARACTER column. }
  for var S in pSyms do
  begin
    if S.FileId <> pFileId then Continue;
    if InRange(S.Line, 1, pLines.Count) then
    begin
      var Line: Integer:= S.Line;
      var C: Integer:= S.Col;
      if PlaceOnDeclName(pLines, S.Name, Line, C) then pMap.AddOrSetValue(Format('%d:%d', [Line, C]), S);
    end;
    if (S.ImplLine > 0) and (S.ImplLine <> S.Line) and (S.ImplLine <= pLines.Count) then
    begin
      var L:= pLines[S.ImplLine - 1];
      var Hit:= 0;
      var At:= 1;
      while At <= Length(L) - Length(S.Name) + 1 do
      begin
        if IsIdentAt(L, S.Name, At) then
        begin
          if Hit = 0 then Hit:= At;
          if (At >= 2) and (L[At - 1] = '.') then
          begin
            Hit:= At;
            Break;
          end;
        end;
        Inc(At);
      end;
      if Hit > 0 then pMap.AddOrSetValue(Format('%d:%d', [S.ImplLine, Hit]), S);
    end;
  end;
end;

procedure TProver.CheckBareSite(const pTok: TTok; const pRef: TRefRow);
begin
  { A local or parameter of the enclosing routine, or of a routine around it, answers first. }
  var Cur:= pRef.Enclosing;
  for var Depth:= 1 to CMaxChainDepth do
  begin
    var Sc:= SymRow(Cur);
    if Sc.Id = 0 then Break;
    for var S in FNewSyms do
      if (S.ParentId = Sc.Id) and MatchText(S.Kind, [CKindParam, CKindLocal]) then
      begin
        Refuse(CRefuseShadowedAtSite, pTok.Path, pTok.Line, pTok.Col,
          Format('%s is in scope here: the renamed reference would bind to it, and that can compile', [S.QName]));
        Exit;
      end;
    Cur:= Sc.ParentId;
  end;
  { A unit-level target is met by a member of the enclosing class first. A routine's own local is met first itself. }
  if not FIsMember and not FScoped then
  begin
    var Cls:= EnclosingClass(pRef.Enclosing);
    if (Cls > 0) and ChainMemberExists(Cls, FNew) then
    begin
      Refuse(CRefuseShadowedAtSite, pTok.Path, pTok.Line, pTok.Col,
        Format('%s or an ancestor declares "%s": the renamed reference would bind to that member', [SymRow(Cls).QName, FNew]));
      Exit;
    end;
  end;
  if InWith(pTok.Path, pTok.Line, pTok.ByteCol) and
     ((Length(ReadSyms('name = :n COLLATE NOCASE AND kind NOT IN (' + CNotLocal + ')', FNew)) > 0) or LibHasMember(FNew)) then
    Refuse(CRefuseShadowedInWith, pTok.Path, pTok.Line, pTok.Col,
      Format('this site is inside a `with`, and a member named "%s" exists: its target may answer first', [FNew]));
end;

procedure TProver.TakeVerdict(const pTok: TTok; pVerdict: TChainVerdict; const pKind, pWhy: string);
begin
  case pVerdict of
    cvTarget:
    begin
      AddEdit(pTok.Path, pTok.Line, pTok.Col);
      Inc(FBound);
    end;
    cvOther: Inc(FOther);
    else Refuse(pKind, pTok.Path, pTok.Line, pTok.Col, pWhy);
  end;
end;

{ A token no ref sits on: a property's specifier, an `inherited` call and a parameter's declaration can still be decided. }
procedure TProver.ClassifyNoRef(const pTok: TTok);
const
  CInherited = 'inherited';
var
  Kind, Why: string;
begin
  var Owner:= PropertyOwnerAt(pTok.FileId, pTok.Line);
  if (Owner > 0) and not pTok.Qualified and IsSpecifierToken(pTok.Text, pTok.Start) then
  begin
    var V:= DecideChain(Owner, pTok.FileId, Kind, Why);
    TakeVerdict(pTok, V, Kind, 'a property specifier names "' + FOld + '": ' + Why);
    Exit;
  end;
  var Before:= pTok.Start - 1;
  while (Before >= 1) and CharInSet(pTok.Text[Before], [' ', #9, #13, #10]) do Dec(Before);
  if (Before >= Length(CInherited)) and SameText(Copy(pTok.Text, Before - Length(CInherited) + 1, Length(CInherited)), CInherited) then
  begin
    var V:= DecideInherited(pTok.FileId, pTok.Line, Kind, Why);
    TakeVerdict(pTok, V, Kind, '`inherited ' + FOld + '`: ' + Why);
    Exit;
  end;
  var RoutineLine: Integer;
  if IsDeclArgName(pTok.Path, pTok.Line, pTok.ByteCol, RoutineLine) then
  begin
    { The parameter's own implementation header carries no symbol: it renames with the declaration, or dcc says E2037. }
    if FScoped and IsTargetsOwnHeader(RoutineLine) then AddEdit(pTok.Path, pTok.Line, pTok.Col)
    else Inc(FOther);
    Exit;
  end;
  { RN 149: a routine-local's scope is its routine, so an unqualified token inside it (an inactive branch holds no ref) is the same symbol. }
  if FScoped and not pTok.Qualified then
  begin
    AddEdit(pTok.Path, pTok.Line, pTok.Col);
    Exit;
  end;
  Refuse(CRefuseNoRefOccurrence, pTok.Path, pTok.Line, pTok.Col,
    Format('"%s" sits here and the index holds no ref for it: an inactive {$IFDEF} branch, or a chain the parse dropped', [FOld]));
end;

{ E-RENAME-ELEMENT-TYPE: `A[i].X` whose element type the project does not declare (a built-in or library type);
  E-RENAME-RESIDUE: also `B.X` whose receiver B has such a static type (ref_types.type_qname, no symbol). A
  project member can answer only through a helper; the target's own type cannot be it, or the row would hold a symbol. }
function TProver.DecideOutsideElement(const pType: string; out pKind, pWhy: string): TChainVerdict;
const
  CBuiltinTypes: array[0..16] of string = ('string', 'AnsiString', 'WideString', 'UnicodeString', 'Char', 'Boolean',
    'Byte', 'Word', 'Cardinal', 'Integer', 'Int64', 'UInt64', 'NativeInt', 'NativeUInt', 'Single', 'Double', 'Extended');
begin
  pKind:= '';
  pWhy := '';
  Result:= cvUndecided;
  var LibKind: string;
  if FTargetInLib then
  begin
    pKind:= CRefuseAmbiguousType;
    pWhy := Format('%s is in the library too, so a library element type does not rule it out', [FQName]);
  end
  else if Length(ReadSyms('name = :n COLLATE NOCASE AND kind IN (' + CTypeKinds + ')', pType)) > 0 then
  begin
    pKind:= CRefuseAmbiguousType;
    pWhy := Format('the type "%s" is also a project type the index did not pick', [pType]);
  end
  else if not (MatchText(pType, CBuiltinTypes) or LibKindOf(pType, LibKind)) then
  begin
    pKind:= if Length(FLibs) = 0 then CRefuseNoLibrary else CRefuseUnresolvedAncestor;
    pWhy := Format('the type "%s" is in neither index', [pType]);
  end
  else
  begin
    var Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= FConn;
      Q.SQL.Text:= 'SELECT 1 FROM type_helpers h JOIN symbols m ON m.parent_id = h.helper_symbol_id ' +
                   'WHERE h.target_name = :t COLLATE NOCASE AND m.name = :n COLLATE NOCASE LIMIT 1';
      Q.ParamByName('t').AsWideString:= pType;
      Q.ParamByName('n').AsWideString:= FOld;
      Q.Open;
      if Q.Eof then Exit(cvOther);
    finally
      Q.Free;
    end;
    pKind:= CRefuseHelperMember;
    pWhy := Format('a helper of %s declares "%s"', [pType, FOld]);
  end;
end;

{ E-RENAME-RESIDUE: a bare type identifier -- no unit qualifier, generic, pointer, array or blank -- the only
  receiver type text DecideOutsideElement can look up by name in both indexes. }
function IsPlainTypeName(const pText: string): Boolean;
begin
  Result:= IsDelphiName(pText);
end;

{ B01 (1.51.1): the head of a hard cast `TEdit(FControls[i])` -- a bare identifier whose parenthesis closes at the very
  end of the receiver text. '' for anything else (`A.B(x)`, `F(x).G(y)`, `T(x)[i]`). A routine call has the same
  shape: DecideCast tells the two apart. Quoted text is skipped, so `T(Find(')'))` closes where it should. }
function HardCastHead(const pText: string): string;
begin
  Result:= '';
  var Open:= Pos('(', pText);
  if (Open < 2) or not pText.EndsWith(')') then Exit;
  var Head:= Copy(pText, 1, Open - 1);
  if not IsPlainTypeName(Head) then Exit;
  var Depth:= 0;
  var InQuote:= False;
  for var I:= Open to Length(pText) do
  begin
    var C:= pText[I];
    if C = '''' then InQuote:= not InQuote
    else if not InQuote and (C = '(') then Inc(Depth)
    else if not InQuote and (C = ')') then
    begin
      Dec(Depth);
      if Depth = 0 then Exit(if I = Length(pText) then Head else '');
    end;
  end;
end;

{ B01 (1.51.1): a receiver `T(x)` whose head T is a TYPE gives the member its static type: a project type walks its
  chain, a library or built-in type is decided as an outside element type. A head that names a routine anywhere (the
  project or a library) is a call whose result type the index does not hold: undecided, as before. }
function TProver.DecideCast(const pType: string; pFromFile: Int64; out pKind, pWhy: string): TChainVerdict;
const
  CRoutineKinds = '''function'', ''procedure'', ''method'', ''constructor'', ''destructor''';
begin
  pKind:= '';
  pWhy := '';
  if (Length(ReadSyms('name = :n COLLATE NOCASE AND kind IN (' + CRoutineKinds + ')', pType)) > 0)
    or LibAny('SELECT 1 FROM symbols WHERE name = :n COLLATE NOCASE AND kind IN (' + CRoutineKinds + ') LIMIT 1', pType) then
  begin
    pKind:= CRefuseReceiverUntyped;
    pWhy := Format('the receiver "%s(...)" may call a routine named %s, whose result type the index does not hold', [pType, pType]);
    Exit(cvUndecided);
  end;
  var Types:= ReadSyms('name = :n COLLATE NOCASE AND kind IN (' + CTypeKinds + ')', pType);
  if Length(Types) = 1 then Exit(DecideChain(Types[0].Id, pFromFile, pKind, pWhy));
  if Length(Types) > 1 then
  begin
    pKind:= CRefuseAmbiguousType;
    pWhy := Format('the cast type "%s" means more than one project type', [pType]);
    Exit(cvUndecided);
  end;
  Result:= DecideOutsideElement(pType, pKind, pWhy);
end;

{ 150 RF (146 b1): `property P: Integer read FRec.Count write FRec.Count` -- the head FRec of a DOTTED specifier sits in no routine, so the
  resolver typed nothing. The proof types it itself: FRec is a field of the property's class (or of a project ancestor)
  and its declared type is one project type. Returns that type's id, 0 when anything is not exactly that. }
function TProver.SpecifierHeadType(const pTok: TTok; const pRow: TRefRow): Int64;
const
  CMaxChain = 64;
begin
  Result:= 0;
  if (pRow.ReceiverType > 0) or (pRow.ElementText <> '') or not IsPlainTypeName(pRow.ReceiverText) then Exit;
  var Cur:= PropertyOwnerAt(pTok.FileId, pTok.Line);
  if Cur <= 0 then Exit;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    for var Step:= 1 to CMaxChain do
    begin
      for var M in Members(Cur, pRow.ReceiverText) do
        if SameText(M.Kind, CKindField) then
        begin
          Q.Close;
          Q.SQL.Text:= 'SELECT signature FROM symbols WHERE id = :i';
          Q.ParamByName('i').AsLargeInt:= M.Id;
          Q.Open;
          var TypeName:= if Q.Eof then '' else Trim(Q.Fields[0].AsString);
          if not IsPlainTypeName(TypeName) then Exit;
          var Types:= ReadSyms('name = :n COLLATE NOCASE AND kind IN (' + CTypeKinds + ')', TypeName);
          Exit(if Length(Types) = 1 then Types[0].Id else 0);
        end;
      Q.Close;
      Q.SQL.Text:= 'SELECT ancestor_symbol_id FROM type_ancestors WHERE symbol_id = :i ORDER BY ordinal LIMIT 1';
      Q.ParamByName('i').AsLargeInt:= Cur;
      Q.Open;
      Cur:= if Q.Eof then 0 else Q.Fields[0].AsLargeInt;
      if Cur <= 0 then Exit;
    end;
  finally
    Q.Free;
  end;
end;
{ 150 RF (146 b1): a record constant's field path `TWrap.Sh.Pts[].X` that walks off the project into a library record and then through an
  array level: the resolver stops at the array level, so the leaf refs stay unbound with no type text. The field ref
  one step up the SAME path (`Pts`) is bound to a library field (external_target): a library record's field is no project symbol,
  so the leaf cannot be the target -- unless the target's name is a library member too (FTargetInLib). }
function TProver.LeavesIntoLibrary(const pRow: TRefRow): Boolean;
begin
  Result:= False;
  if not SameText(pRow.Kind, REF_KIND_REC_FIELD) or not pRow.ReceiverText.Contains('.') then Exit;
  var Segs:= pRow.ReceiverText.Split(['.']);
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT 1 FROM refs WHERE file_id = :f AND kind = :k AND external_target IS NOT NULL AND external_target <> '''' ' +
                 'AND receiver_text = :r AND name_text = :n LIMIT 1';
    var Owner:= '';
    for var I:= 0 to High(Segs) do
    begin
      var Name:= Segs[I];
      while Name.EndsWith('[]') do Name:= Copy(Name, 1, Length(Name) - 2);
      if I > 0 then
      begin
        Q.Close;
        Q.ParamByName('f').AsLargeInt:= pRow.FileId;
        Q.ParamByName('k').AsWideString:= REF_KIND_REC_FIELD;
        Q.ParamByName('r').AsWideString:= Owner;
        Q.ParamByName('n').AsWideString:= Name;
        Q.Open;
        if not Q.Eof then Exit(True);
      end;
      Owner:= if I = 0 then Segs[0] else Owner + '.' + Segs[I];
    end;
  finally
    Q.Free;
  end;
end;
{ Only unbound rows on the token: the receiver's static type decides, or nothing does. }
procedure TProver.ClassifyUnbound(const pTok: TTok; const pRow: TRefRow);
var
  Kind, Why: string;
  SpecType: Int64;
begin
  { Nothing qualified can name a routine's local. }
  if FIsRoutineLocal and pTok.Qualified then
  begin
    Inc(FOther);
    Exit;
  end;
  var Prefix:= 'unresolved reference to "' + FOld + '" not renamed -- ';
  SpecType:= SpecifierHeadType(pTok, pRow);
  if not FHasFacts then
    Refuse(CRefuseNoFacts, pTok.Path, pTok.Line, pTok.Col, Prefix + 'the index predates ref_receivers: run index --resolve-only')
  else if pRow.ReceiverText = '' then
  begin
    { 2.3.1 RENAMELIB23: inside a with, decide from the with targets' chains and the scope beyond, or say which
      evidence is missing. }
    if InWith(pTok.Path, pTok.Line, pTok.ByteCol) then
    begin
      if DecideBareInWith(pTok, pRow, Why) then
      begin
        AddEdit(pTok.Path, pTok.Line, pTok.Col);
        Inc(FTyped);
      end
      else
        Refuse(CRefuseBareUnbound, pTok.Path, pTok.Line, pTok.Col, Prefix + 'no receiver, and the resolver bound it to nothing' +
          (if Why <> '' then '; ' + Why else ''));
    end
    else
      Refuse(CRefuseBareUnbound, pTok.Path, pTok.Line, pTok.Col, Prefix + 'no receiver, and the resolver bound it to nothing' +
        (if IndexResolvedWithLibrary then '' else ' (this index was resolved without a library: index --library-db <file> may bind it)'));
  end
  else if (pRow.ReceiverType <= 0) and (SpecType <= 0) and (pRow.ElementText = '') and not IsPlainTypeName(pRow.ReceiverTypeText) and LeavesIntoLibrary(pRow) then
  begin
    Inc(FTyped);
    if FTargetInLib then Refuse(CRefuseAmbiguousType, pTok.Path, pTok.Line, pTok.Col, Prefix + Format('%s is in the library too, so a library record field does not rule it out', [FQName]))
    else Inc(FOther);
  end
  else if (pRow.ReceiverType <= 0) and (SpecType <= 0) and (pRow.ElementText = '') and not IsPlainTypeName(pRow.ReceiverTypeText)
    and (HardCastHead(pRow.ReceiverText) = '') then
    Refuse(CRefuseReceiverUntyped, pTok.Path, pTok.Line, pTok.Col,
      Prefix + Format('the receiver "%s" has no static type in the index', [pRow.ReceiverText]))
  else
  begin
    { E-RENAME-RESIDUE: a receiver typed by a type the project does not declare (`Lines: TStringList`) is decided
      like a library element type. }
    var Verdict:= if pRow.ReceiverType > 0 then DecideChain(pRow.ReceiverType, pTok.FileId, Kind, Why)
                  else if SpecType > 0 then DecideChain(SpecType, pTok.FileId, Kind, Why)
                  else if (pRow.ElementText = '') and not IsPlainTypeName(pRow.ReceiverTypeText)
                    then DecideCast(HardCastHead(pRow.ReceiverText), pTok.FileId, Kind, Why)
                  else DecideOutsideElement(if pRow.ElementText <> '' then pRow.ElementText else pRow.ReceiverTypeText, Kind, Why);
    case Verdict of
      cvTarget:
      begin
        AddEdit(pTok.Path, pTok.Line, pTok.Col);
        Inc(FTyped);
      end;
      cvOther:
      begin
        Inc(FTyped);
        Inc(FOther);
      end;
      else Refuse(Kind, pTok.Path, pTok.Line, pTok.Col, Prefix + Why);
    end;
  end;
end;

{ 2.11 REFACT311: a name has to be declared before its use, so a bare token above the declaration of a routine, constant or variable of
  the unit is another symbol (`Delete` of System above a `Delete` of the unit) although the index binds the two. }
function TProver.StandsBeforeDeclaration(const pTok: TTok; pSymbol: Int64): Boolean;
begin
  var Decl: TSymRow:= SymRow(pSymbol);
  Result:= not pTok.Qualified and (Decl.FileId = pTok.FileId) and (Decl.Line > pTok.Line) and
    MatchText(Decl.Kind, ['procedure', 'function', 'const', 'var']) and not IsClassKind(SymRow(Decl.ParentId).Kind);
end;

procedure TProver.ClassifyOldToken(const pTok: TTok; pDecls: TDeclMap);
var
  Rows: TList<TRefRow>;
  Decl: TSymRow;
begin
  { A declaration or an implementation header: the symbol's own token. }
  if pDecls.TryGetValue(Format('%d:%d', [pTok.Line, pTok.Col]), Decl) then
  begin
    if FGroup.ContainsKey(Decl.Id) then AddEdit(pTok.Path, pTok.Line, pTok.Col)
    else
    begin
      Inc(FOther);
      if SameText(Decl.Kind, CKindProperty) and FDescend.ContainsKey(Decl.ParentId) then
        Refuse(CRefuseRedeclaredProperty, pTok.Path, pTok.Line, pTok.Col, Format('%s republishes the property of the same name', [Decl.QName]));
    end;
    Exit;
  end;
  if not FOldRefs.TryGetValue(KeyOf(pTok.FileId, pTok.Line, pTok.ByteCol), Rows) then
  begin
    ClassifyNoRef(pTok);
    Exit;
  end;
  var ToTarget:= False;
  var ToOther := False;
  var LowConf := False;
  var UnboundRow: TRefRow:= Default(TRefRow);
  var BoundRow  : TRefRow:= Default(TRefRow);
  { 1.61 EXT-PIN: an iterable literally named like a for-in member (`for X in Current do`) carries
    the implied member's row on this same token; that row is no use of the token's symbol
    (CheckForInSites refuses it when it binds the target), so it takes no part in the vote. }
  var ForInLine: string:= '';
  if SameText(FOld, FORIN_GET_ENUMERATOR) or SameText(FOld, FORIN_MOVE_NEXT) or SameText(FOld, FORIN_CURRENT) then
  begin
    var LineEnd: Integer:= pTok.Start;
    while (LineEnd <= Length(pTok.Text)) and not CharInSet(pTok.Text[LineEnd], [#13, #10]) do Inc(LineEnd);
    ForInLine:= Copy(pTok.Text, pTok.Start - pTok.Col + 1, LineEnd - (pTok.Start - pTok.Col + 1));
  end;
  for var R in Rows do
    if (ForInLine <> '') and IsForInImplicitSite(FOld, R.ReceiverText, ForInLine, pTok.Col) then Continue
    else if R.SymbolId > 0 then
    begin
      if (R.Confidence <> '') and not SameText(R.Confidence, CCertain) then LowConf:= True;
      if FGroup.ContainsKey(R.SymbolId) and not StandsBeforeDeclaration(pTok, R.SymbolId) then
      begin
        ToTarget:= True;
        BoundRow:= R;
      end
      else ToOther:= True;
    end
    else if R.ExternalTarget <> '' then ToOther:= True
    else UnboundRow:= R;
  if ToTarget and ToOther then
    Refuse(CRefuseConflictingBinding, pTok.Path, pTok.Line, pTok.Col, 'two refs on this token bind to the target and to another symbol')
  else if (ToTarget or ToOther) and LowConf then
    Refuse(CRefuseLowConfidence, pTok.Path, pTok.Line, pTok.Col, 'the resolver''s binding of this token is not certain')
  else if ToTarget then
  begin
    AddEdit(pTok.Path, pTok.Line, pTok.Col);
    Inc(FBound);
    if not pTok.Qualified and (BoundRow.ReceiverText = '') then CheckBareSite(pTok, BoundRow); { a receiver of any spelling is no bare site }
  end
  else if ToOther then Inc(FOther)
  { `inherited X` over a parent this index does not hold, a specifier naming an ancestor's: the
    text decides these as it did when they had no ref, and bare-unbound would refuse them. }
  else if SameText(UnboundRow.ReceiverText, CReceiverInherited) or SameText(UnboundRow.Kind, REF_KIND_PROP_SPEC) then ClassifyNoRef(pTok)
  else ClassifyUnbound(pTok, UnboundRow);
end;

procedure TProver.ClassifyNewToken(const pTok: TTok; pDecls: TDeclMap);  // dl:ok too-many-exit-points@ccf5 -- measured 6 Exits (max 5); guard clauses, each refusal exits with its own result -- SLZ-S10 2026-11-22
var
  Rows: TList<TRefRow>;
begin
  { Inside the routine every bare use of the new name, a declaration included, would meet the renamed symbol. }
  if FScoped then
  begin
    if not pTok.Qualified then
      Refuse(CRefuseCaptureLocal, pTok.Path, pTok.Line, pTok.Col, Format('the routine already uses "%s" here; it would bind to the renamed local, and that can compile', [FNew]));
    Exit;
  end;
  if pDecls.ContainsKey(Format('%d:%d', [pTok.Line, pTok.Col])) then Exit;
  if not FNewRefs.TryGetValue(KeyOf(pTok.FileId, pTok.Line, pTok.ByteCol), Rows) then
  begin
    var RoutineLine: Integer;
    var Explained:= ((PropertyOwnerAt(pTok.FileId, pTok.Line) > 0) and IsSpecifierToken(pTok.Text, pTok.Start))
      or IsDeclArgName(pTok.Path, pTok.Line, pTok.ByteCol, RoutineLine);
    if not Explained then
      Refuse(CRefuseCaptureNoRef, pTok.Path, pTok.Line, pTok.Col, Format('the new name "%s" sits here and the index holds no ref for it', [FNew]));
    Exit;
  end;
  var HasReceiver:= pTok.Qualified;
  for var R in Rows do
    if R.ReceiverText <> '' then HasReceiver:= True;
  if HasReceiver then
  begin
    for var R in Rows do
      if (R.SymbolId > 0) or (R.ExternalTarget <> '') then Exit;
    Refuse(CRefuseCaptureUnbound, pTok.Path, pTok.Line, pTok.Col,
      Format('"%s" here has a receiver nothing typed: it could become the renamed member', [FNew]));
    Exit;
  end;
  if InWith(pTok.Path, pTok.Line, pTok.ByteCol) then
  begin
    Refuse(CRefuseCaptureInWith, pTok.Path, pTok.Line, pTok.Col, Format('a bare "%s" inside a `with`: its target could answer after the rename', [FNew]));
    Exit;
  end;
  for var R in Rows do
  begin
    var S:= SymRow(R.SymbolId);
    if MatchText(S.Kind, [CKindParam, CKindLocal]) then Continue; { a nearer scope stays nearer }
    var BindsTo:= if S.Id > 0 then S.QName else 'something outside the index';
    if FIsMember then
    begin
      var Cls:= EnclosingClass(R.Enclosing);
      if FStartCls.ContainsKey(Cls) or FDescend.ContainsKey(Cls) then
        Refuse(CRefuseCaptureBare, pTok.Path, pTok.Line, pTok.Col,
          Format('this bare "%s" binds to %s; inside %s it would bind to the renamed member, and that can compile', [FNew, BindsTo, SymRow(Cls).QName]));
    end
    else if (S.Id = 0) or not IsClassKind(SymRow(S.ParentId).Kind) then
      Refuse(CRefuseCaptureBare, pTok.Path, pTok.Line, pTok.Col,
        Format('this bare "%s" binds to %s; a second unit-level "%s" makes the uses order decide', [FNew, BindsTo, FNew]));
  end;
end;

{ Refuses one undecided dfm-name-unbound occurrence, with the message that says WHY it is undecided (frame, unindexed root, other). }
procedure TProver.RefuseUnbound(const pPath: string; pLine, pAt: Integer; pInInline, pRootKnown: Boolean);
begin
  if pInInline then
    Refuse(CRefuseDfmNameUnbound, pPath, pLine, pAt,
      Format('this form names "%s" inside an embedded frame (`inline`): a host form''s override of a frame''s ' +
        'component is not proved; rename it by hand in the frame and in every host form', [FOld]))
  else if not pRootKnown then
    Refuse(CRefuseDfmNameUnbound, pPath, pLine, pAt,
      Format('this form names "%s" and its root class is not in the index, so nothing tells whose component it ' +
        'is: index the form''s unit, or fix it by hand', [FOld]))
  else
    Refuse(CRefuseDfmNameUnbound, pPath, pLine, pAt,
      Format('this form names "%s" where nothing tells which component it means: fix it by hand', [FOld]));
end;
{ 2.13: the length of the opening of an IF / ELSEIF directive at pAt in pText, up to its expression; 0 = none stands there. }
function IfDirectiveHead(const pText: string; pAt: Integer): Integer;
const
  CHeadMax = 16;   { more than the longest opening }
begin
  var Hit: TMatch:= TNameRegEx.Match(Copy(pText, pAt, CHeadMax), '^(\{|\(\*)\$(IF|ELSEIF)\b', [roIgnoreCase]);
  Result:= if Hit.Success then Hit.Length else 0;
end;

{ 2.13: Defined(X) asks for a define: X is no symbol there. }
function IsDefineArgument(const pText: string; pStart: Integer): Boolean;
const
  CDefined = 'defined';
begin
  var P: Integer:= pStart - 1;
  while (P >= 1) and CharInSet(pText[P], [' ', #9, #13, #10]) do Dec(P);
  if (P < 1) or (pText[P] <> '(') then Exit(False);
  Dec(P);
  while (P >= 1) and CharInSet(pText[P], [' ', #9, #13, #10]) do Dec(P);
  Result:= (P > Length(CDefined)) and SameText(Copy(pText, P - Length(CDefined) + 1, Length(CDefined)), CDefined)
    and not IsNameChar(pText[P - Length(CDefined)]);
end;

class function TProver.HasRefAt(const pTok: TTok; pMap: TRefMap): Boolean;
begin
  Result:= pMap.ContainsKey(KeyOf(pTok.FileId, pTok.Line, pTok.ByteCol));
end;

{ 2.13: a name in an IF directive that the index does not answer: the directive stands in a branch this build leaves out, or its
  include was read without its host. The compiler of this build does not tell either, so all places or none. }
procedure TProver.RefuseDirective(const pTok: TTok; pIsOld: Boolean);
begin
  if pIsOld then
    Refuse(CRefuseNoRefOccurrence, pTok.Path, pTok.Line, pTok.Col,
      Format('an {$IF} directive names "%s" here and the index does not say which declaration it means (a branch this build leaves out?)', [FOld]))
  else
    Refuse(CRefuseCaptureNoRef, pTok.Path, pTok.Line, pTok.Col,
      Format('an {$IF} directive asks for the new name "%s" here: the rename could change its answer', [FNew]));
end;

{ 2.13: code in an include file is not rewritten: its text is part of each unit that takes it in, and most of it has no rows. A
  place that the index binds to another symbol does not matter. }
procedure TProver.RefuseIncluded(const pTok: TTok);
begin
  var Rows: TList<TRefRow>;
  if FOldRefs.TryGetValue(KeyOf(pTok.FileId, pTok.Line, pTok.ByteCol), Rows) then
  begin
    var Others: Boolean:= True;
    for var R in Rows do Others:= Others and (R.SymbolId > 0) and not FGroup.ContainsKey(R.SymbolId);
    if Others then Exit;
  end;
  Refuse(CRefuseNoRefOccurrence, pTok.Path, pTok.Line, pTok.Col,
    Format('the include file uses "%s" here; code in an include file is not renamed', [FOld]));
end;

{ 2.13: the include files that only left-out branches take in are in no row of the index. }
procedure TProver.CheckLeftOutIncludes;
begin
  if FScoped then Exit; { CheckScopeIncludes }
  var Word: TNameRegEx:= TNameRegEx.Create('(?<!\w)' + TNameRegEx.Escape(FOld) + '(?!\w)', [roIgnoreCase]);
  for var Taken: TCsPlace in LeftOutIncludes(FConn) do
  begin
    var Lines: TArray<string>:= BlankedCode(ReadSourceFileText(Taken.Path).Replace(#13#10, #10)).Split([#10]);
    for var L: Integer:= 0 to High(Lines) do
    begin
      var Hit: TMatch:= Word.Match(Lines[L]);
      if Hit.Success then
        Refuse(CRefuseNoRefOccurrence, Taken.Path, L + 1, Hit.Index,
          Format('an include file that only a branch left out of this build takes in uses "%s" here', [FOld]));
    end;
  end;
end;

procedure TProver.ScanFile(pFileId: Int64; const pPath: string);  // dl:ok cyclomatic-complexity@2a54 -- REVIEWED 2026-12-29 INDEX313: measured 42 (max 30); one dispatch routine over node kinds, a split is a refactor outside the mechanical SLZ batch -- SLZ-S10 2026-11-22
var
  Text: string;
begin
  if FScoped then
  begin
    var Mine:= False;
    for var Span in FScope do Mine:= Mine or (Span.FileId = pFileId);
    if not Mine then Exit;
  end;
  if not TFile.Exists(pPath) then Exit;
  TTextFileFormat.ReadFile(pPath, Text);
  var HasOld:= ContainsText(Text, FOld);
  var HasNew:= ContainsText(Text, FNew);
  if not HasOld and not HasNew then Exit;
  var Lines:= TStringList.Create;
  var OldDecls:= TDeclMap.Create;
  var NewDecls:= TDeclMap.Create;
  try
    Lines.Text:= Text;
    if FScoped then CheckScopeIncludes(pFileId, pPath, Lines);
    AddDeclTokens(FOldSyms, pFileId, Lines, OldDecls);
    AddDeclTokens(FNewSyms, pFileId, Lines, NewDecls);
    var Len:= Length(Text);
    var I:= 1;
    var Line:= 1;
    var LineStart:= 1;
    var DirectiveEnd: Integer:= 0;   { just past the last IF directive met }
    { In an include file only an IF directive is rewritten, code is refused. }
    var OnlyDirectives: Boolean:= not IsSourceFile(pPath);

    { Moves the line count over [I, pTo). }
    var Advance:= procedure(pFrom, pTo: Integer)
      begin
        var K:= pFrom;
        while K < pTo do
        begin
          { CRLF counts once, whichever call sees which half: the LF of a CRLF only moves the line start. }
          if (Text[K] = #13) or ((Text[K] = #10) and ((K = 1) or (Text[K - 1] <> #13))) then Inc(Line);
          if (Text[K] = #13) or (Text[K] = #10) then LineStart:= K + 1;
          Inc(K);
        end;
      end;

    while I <= Len do
    begin
      var Next:= SkipNonIdent(Text, I);
      if Next > I then
      begin
        { 2.13: the names in the expression of an IF directive are read like code. }
        var Head: Integer:= IfDirectiveHead(Text, I);
        if Head > 0 then
        begin
          DirectiveEnd:= Next;
          Next:= I + Head;
        end;
        Advance(I, Next);
        I:= Next;
      end
      else if IsNameStart(Text[I]) then
      begin
        var Start:= I;
        while (I <= Len) and IsNameChar(Text[I]) do Inc(I);
        var IsOld:= (I - Start = Length(FOld)) and IsSameName(Copy(Text, Start, I - Start), FOld);
        var IsNew:= (I - Start = Length(FNew)) and IsSameName(Copy(Text, Start, I - Start), FNew);
        if (IsOld or IsNew) and (not FScoped or InScope(pFileId, Line)) then
        begin
          var Tok: TTok;
          Tok.Path   := pPath;
          Tok.FileId := pFileId;
          Tok.Line   := Line;
          Tok.Col    := Start - LineStart + 1;
          { the INDEX column: characters for .pas (1.52 EXTGAPS2), UTF-8 bytes for the DFM parser }
          Tok.ByteCol:= if SameText(ExtractFileExt(pPath), '.dfm') then TEncoding.UTF8.GetByteCount(Copy(Text, LineStart, Tok.Col - 1)) + 1 else Tok.Col;
          Tok.Text   := Text;
          Tok.Start  := Start;
          var P:= Start - 1;
          while (P >= 1) and CharInSet(Text[P], [' ', #9, #13, #10]) do Dec(P);
          Tok.Qualified:= (P >= 1) and (Text[P] = '.') and not ((P >= 2) and (Text[P - 1] = '.'));
          var InDirective: Boolean:= Start < DirectiveEnd;
          if OnlyDirectives and not InDirective then
          begin
            if IsOld then RefuseIncluded(Tok);
            Continue;
          end;
          if InDirective and IsDefineArgument(Text, Start) then Continue;
          if InDirective and not HasRefAt(Tok, if IsOld then FOldRefs else FNewRefs) then RefuseDirective(Tok, IsOld)
          else if IsOld then ClassifyOldToken(Tok, OldDecls)
          else ClassifyNewToken(Tok, NewDecls);
        end;
      end
      else
      begin
        Advance(I, I + 1);
        Inc(I);
      end;
    end;
  finally
    NewDecls.Free;
    OldDecls.Free;
    Lines.Free;
  end;
end;

{ Event bindings live in .dfm files: DfmBindingBelongsTo decides each, as Build does. }
procedure TProver.ProcessDfmRefs;
begin
  for var Rows in FOldRefs.Values do
    for var R in Rows do
    begin
      if not SameText(R.Kind, CKindEventBind) then Continue;
      if (R.SymbolId > 0) and not FGroup.ContainsKey(R.SymbolId) then
      begin
        Inc(FOther);
        Continue;
      end;
      var Path:= FStore.GetFilePath(R.FileId);
      var Mine:= False;
      for var S in FGroup.Values do
        if DfmBindingBelongsTo(FStore, Path, FStore.GetSymbolById(S.ParentId), FOld) then Mine:= True;
      if not Mine then
      begin
        Inc(FOther);
        Continue;
      end;
      var Text: string;
      TTextFileFormat.ReadFile(Path, Text);
      var Lines:= TStringList.Create;
      try
        Lines.Text:= Text;
        if (R.Line < 1) or (R.Line > Lines.Count) then Continue;
        AddEdit(Path, R.Line, R.Col); { 1.52 BK-COLS2: .dfm ref columns are characters }
        Inc(FBound);
      finally
        Lines.Free;
      end;
    end;
end;

procedure TProver.ScanDfmNames(const pPath, pText: string);
begin
  var Lines:= TStringList.Create;
  try
    Lines.Text:= pText;
    for var L:= 0 to Lines.Count - 1 do
    begin
      var S:= Lines[L];
      var At:= 1;
      var InStr:= False;
      while At <= Length(S) do
      begin
        if S[At] = '''' then InStr:= not InStr
        else if not InStr and IsIdentAt(S, FOld, At) then
        begin
          Refuse(CRefuseDfmNameUnbound, pPath, L + 1, At,
            Format('this form names "%s" (a component or a property value); nothing rewrites a form''s names', [FOld]));
          Break;
        end;
        Inc(At);
      end;
    end;
  finally
    Lines.Free;
  end;
end;

{ The name each owner's form file gives its root object: `Prop = DM1.Name` in another form means the owner's component. }
function TProver.OwnerInstances: TStringList;
begin
  Result:= TStringList.Create;
  Result.CaseSensitive:= False;
  for var S in FGroup.Values do
  begin
    var Dfm:= ChangeFileExt(FStore.GetFilePath(S.FileId), '.dfm');
    if not TFile.Exists(Dfm) then Continue;
    var Text: string;
    TTextFileFormat.ReadFile(Dfm, Text);
    var M:= TRegEx.Match(Text, NamePattern('^\s*(?:object|inherited|inline)\s+(\w+)\s*:'), [roIgnoreCase, roMultiLine]);
    if M.Success then Result.Add(M.Groups[1].Value);
  end;
end;

{ A component's name in a text form, line by line. Who owns the form decides a bare name; only what the line's shape can
  tell apart is decided at all: the rest refuses, because a form that no longer loads is no compile error. }
procedure TProver.ScanDfmComponent(const pPath, pText: string; pInstances: TStringList);
const
  CValueSep = ' = ';
var
  S, Value: string;
  Colon, Eq, ListFrom: Integer;
  IsHeader, InInline, RootKnown, Mine, IsEnum, InList, ListLine: Boolean;

  { One token of the old name at pAt of line pLine. }
  procedure Decide(pLine, pAt: Integer);
  begin
    var Undecided:= True;
    var IsEdit:= False;
    if IsHeader then
    begin
      Undecided:= (pAt < Colon) and (InInline or not RootKnown);
      IsEdit:= (pAt < Colon) and Mine and not Undecided;
    end
    else if ListLine and (pAt >= ListFrom) then
    begin
      { an item of a `( ... )` list names a component of the form, as `Prop = Name` does; `Owner.Name` stays undecided }
      if not ((pAt >= 2) and (S[pAt - 1] = '.')) then
      begin
        Undecided:= InInline or not RootKnown or (Mine and IsEnum);
        IsEdit:= Mine and not Undecided;
      end;
    end
    else if (Eq > 0) and (pAt < Eq) then Undecided:= False { a property's own name }
    else if (Eq > 0) and (SameText(Value, FOld) or StartsText(FOld + '.', Value)) then
    begin
      Undecided:= InInline or not RootKnown or (Mine and IsEnum);
      IsEdit:= Mine and not Undecided;
    end
    else if (Eq > 0) and (pAt >= 2) and (S[pAt - 1] = '.') and EndsText('.' + FOld, Value) then
    begin
      Undecided:= pInstances.IndexOf(Copy(Value, 1, Length(Value) - Length(FOld) - 1)) < 0;
      IsEdit:= not Undecided;
    end;
    if Undecided then RefuseUnbound(pPath, pLine, pAt, InInline, RootKnown)
    else if IsEdit then
    begin
      AddEdit(pPath, pLine, pAt);
      Inc(FBound);
    end
    else Inc(FOther);
  end;

begin
  RootKnown:= DfmRootSymbol(FStore, pPath).Id <> 0;
  Mine:= False;
  for var G in FGroup.Values do
    if DfmBindingBelongsTo(FStore, pPath, FStore.GetSymbolById(G.ParentId), FOld) then Mine:= True;
  IsEnum:= (Length(ReadSyms('name = :n COLLATE NOCASE AND kind = ''enum_value''', FOld)) > 0)
    or LibAny('SELECT 1 FROM symbols WHERE name = :n COLLATE NOCASE AND kind = ''enum_value'' LIMIT 1', FOld);
  var Lines:= TStringList.Create;
  try
    Lines.Text:= pText;
    var Depth:= 0;
    var InlineAt:= 0;
    var InBlob:= False;
    InList:= False;
    for var L:= 0 to Lines.Count - 1 do
    begin
      S:= Lines[L];
      if InBlob then
      begin
        InBlob:= not S.Contains('}');
        Continue;
      end;
      var T:= Trim(S);
      if SameText(T, 'end') or SameText(T, 'end>') then
      begin
        if Depth = InlineAt then InlineAt:= 0;
        Dec(Depth);
        Continue;
      end;
      if SameText(T, 'item') then
      begin
        Inc(Depth);
        Continue;
      end;
      var FirstWord:= Copy(T, 1, Pos(' ', T + ' ') - 1);
      Colon:= Pos(':', S);
      IsHeader:= MatchText(FirstWord, ['object', 'inherited', 'inline']) and (Colon > 0);
      InInline:= InlineAt > 0;
      Eq:= if IsHeader then 0 else Pos(CValueSep, S);
      Value:= if Eq > 0 then Trim(Copy(S, Eq + Length(CValueSep), MaxInt)) else '';
      { `Prop = (` opens a list (a one-line `Prop = (A B)` closes it at once); its items run to the line ending in `)` }
      ListLine:= InList;
      ListFrom:= 1;
      if InList then InList:= not EndsStr(')', T)
      else if not IsHeader and (Eq > 0) and StartsStr('(', Value) then
      begin
        ListLine:= True;
        ListFrom:= Eq + Length(CValueSep);
        InList:= not EndsStr(')', Value);
      end;
      var At:= 1;
      var InStr:= False;
      while At <= Length(S) do
      begin
        if S[At] = '''' then InStr:= not InStr
        else if not InStr and (S[At] = '{') then
        begin
          InBlob:= Pos('}', S, At) = 0;
          Break;
        end
        else if not InStr and IsIdentAt(S, FOld, At) then
        begin
          Decide(L + 1, At);
          Inc(At, Length(FOld) - 1);
        end;
        Inc(At);
      end;
      if IsHeader then
      begin
        Inc(Depth);
        if SameText(FirstWord, 'inline') and (Depth > 1) and (InlineAt = 0) then InlineAt:= Depth;
      end;
    end;
  finally
    Lines.Free;
  end;
end;

{ A component is also found by its name as text: FindComponent('Name'), FieldAddress('Name'), a 'Form.Name' path. A string
  is no compile error, so a literal that is the old name, or ends in '.' + the old name, refuses (P16). Comments are
  skipped; a literal that only contains the name inside other text ('BtnGo stays') is a caption, not a lookup. }
procedure TProver.CheckNameInStrings;
begin
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT path FROM files';
    Q.Open;
    while not Q.Eof do
    begin
      var Path:= Q.Fields[0].AsString;
      Q.Next;
      if not IsSourceFile(Path) or not TFile.Exists(Path) then Continue;
      var Text: string;
      TTextFileFormat.ReadFile(Path, Text);
      if not ContainsText(Text, FOld) then Continue;
      var I:= 1;
      var Line:= 1;
      var LineStart:= 1;
      while I <= Length(Text) do
      begin
        var Next:= SkipNonIdent(Text, I);
        if Next <= I then Next:= I + 1;
        if Text[I] = '''' then
        begin
          var Lit:= Copy(Text, I + 1, Next - I - 2);
          if SameText(Lit, FOld) or EndsText('.' + FOld, Lit) then
            Refuse(CRefuseNameInString, Path, Line, I - LineStart + 1,
              Format('the string ''%s'' names the component "%s"; a lookup by name (FindComponent, FieldAddress) ' +
                'still compiles after the rename and finds nothing: change or remove it by hand first', [Lit, FOld]));
        end;
        for var K:= I to Next - 1 do
          if (K <= Length(Text)) and (Text[K] = #10) then
          begin
            Inc(Line);
            LineStart:= K + 1;
          end;
        I:= Next;
      end;
    end;
  finally
    Q.Free;
  end;
end;

{ A published field or property named in a text form. A field is a component and its form is rewritten; a property's name
  in a form is not, and a form that no longer loads is no compile error. Binary and unindexed forms: SkippedDfmNotes. }
procedure TProver.CheckDfmNames;
begin
  var Streamed:= False;
  var Component:= True;
  for var S in FGroup.Values do
  begin
    if not SameText(S.Kind, CKindField) then Component:= False;
    if MatchText(S.Kind, [CKindField, CKindProperty]) and MatchText(SymRow(S.ParentId).Kind, [CKindClass, CKindForm])
       and (HasWord(S.Modifiers, 'published') or not S.VisExplicit) then Streamed:= True;
  end;
  Component:= Component and Streamed;
  for var S in FGroup.Values do
    for var Note in TRenameRefactoring.SkippedDfmNotes(FStore, S.QName) do
      { a text form outside the index is read below all the same; only a binary one stays out of reach }
      if not Component or ContainsText(Note, CBinaryDfmNote) then
        Refuse(CRefuseDfmNotRewritten, FStore.GetFilePath(S.FileId), S.Line, 0, Note);
  if not Streamed then Exit;
  if Component then CheckNameInStrings;
  var Instances: TStringList:= nil;
  if Component then Instances:= OwnerInstances;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT path FROM files';
    Q.Open;
    var Dfms:= TDictionary<string, Boolean>.Create;
    try
      while not Q.Eof do
      begin
        var Path:= Q.Fields[0].AsString;
        if SameText(ExtractFileExt(Path), '.dfm') then Dfms.AddOrSetValue(Path, True)
        else if SameText(ExtractFileExt(Path), '.pas') and TFile.Exists(ChangeFileExt(Path, '.dfm')) then
          Dfms.AddOrSetValue(ChangeFileExt(Path, '.dfm'), True);
        Q.Next;
      end;
      for var Path in Dfms.Keys do
      begin
        if not TFile.Exists(Path) then Continue;
        var Text: string;
        TTextFileFormat.ReadFile(Path, Text);
        if not ContainsText(Text, FOld) then Continue;
        if Component then ScanDfmComponent(Path, Text, Instances)
        else ScanDfmNames(Path, Text);
      end;
    finally
      Dfms.Free;
    end;
  finally
    Q.Free;
    Instances.Free;
  end;
end;

function TProver.Run: TRenameProof;
begin
  Result:= Default(TRenameProof);
  BuildGroup;
  if FGroup.Count = 0 then Exit;
  Result.Found:= True;
  for var S in FGroup.Values do
    if GetEnvironmentVariable(CSeamVar) = '1' then
      FSeamNoLib:= IsUnderTemp(FStore.GetFilePath(S.FileId));
  var Probe:= TFDQuery.Create(nil);
  try
    Probe.Connection:= FConn;
    Probe.SQL.Text:= 'SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = ''ref_receivers''';
    Probe.Open;
    FHasFacts:= not Probe.Eof;
    Probe.Close;
    Probe.SQL.Text:= 'SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = ''ref_element_types''';
    Probe.Open;
    FHasElementFacts:= not Probe.Eof;
  finally
    Probe.Free;
  end;
  CheckLinkedObjects;
  BuildFamily;
  BuildScope;
  FTargetInLib:= LibHasQName(FQName);
  FOldSyms:= ReadSyms('name = :n COLLATE NOCASE', FOld);
  FNewSyms:= ReadSyms('name = :n COLLATE NOCASE', FNew);
  FOldRefs:= LoadRefs(FOld);
  FNewRefs:= LoadRefs(FNew);
  CheckNewNameDeclarations;
  CheckForInSites;
  CheckLeftOutIncludes;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT id, path FROM files';
    Q.Open;
    while not Q.Eof do
    begin
      if IsSourceFile(Q.Fields[1].AsString) or SameText(ExtractFileExt(Q.Fields[1].AsString), CIncludeExt) then ScanFile(Q.Fields[0].AsLargeInt, Q.Fields[1].AsString);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  if not FScoped then { no form can name a routine's local }
  begin
    ProcessDfmRefs;
    CheckDfmNames;
  end;
  Result:= ProofOf(FEdits, FRefusals);
  Result.Found:= True;
  Result.Bound:= FBound;
  Result.Typed:= FTyped;
  Result.Other:= FOther;
  for var S in FGroup.Values do Result.Group:= Result.Group + [S.QName];
end;

// ---------------------------------------------------------------------------
// Public
// ---------------------------------------------------------------------------

function ProveRename(const pStore: ISymbolStore; const pLibraries: TArray<ISymbolStore>;
  const pQName, pNewName: string): TRenameProof;
begin
  if pStore is not TSQLiteSymbolStore then
  begin
    Result:= Default(TRenameProof);
    Result.Found:= True;
    var R: TRenameRefusal;
    R.Kind:= CRefuseNoFacts;
    R.FilePath:= '';
    R.Line:= 0;
    R.Col:= 0;
    R.Why:= 'the index is not a SQLite index';
    Result.Refusals:= [R];
    Exit;
  end;
  var Prover:= TProver.Create(pStore, pLibraries, pQName, pNewName);
  try
    Result:= Prover.Run;
  finally
    Prover.Free;
  end;
end;

{ True when every `with` between two lines names variables whose type is a record of the index: all its members are in the index then, and no library is
  asked. A `with` of the lines that is not around the place counts too, so the answer may be False without need. }
function WithTargetsAreRecords(pConn: TFDConnection; pFileId: Int64; const pFile: string; pFrom, pTo: Integer): Boolean;
begin
  var Code: TArray<string>:= BlankedCode(ReadSourceFileText(pFile)).Replace(#13#10, #10).Split([#10]);
  var Part: string:= string.Join(#10, Copy(Code, pFrom - 1, pTo - pFrom + 1));
  var Q: TFDQuery:= TFDQuery.Create(nil);
  try
    Q.Connection:= pConn;
    Q.SQL.Text:= 'SELECT COUNT(*), SUM(t.kind = ''record'' AND COALESCE(t.heritage, '''') = '''') FROM symbols t WHERE t.kind IN (' + CTypeKinds + ') AND t.name IN (' +
      'SELECT v.signature FROM refs r JOIN symbols v ON v.id = r.symbol_id WHERE r.file_id = :f AND r.start_line = :l AND r.name_text = :n COLLATE NOCASE)';
    Q.ParamByName('f').AsLargeInt:= pFileId;
    var AtLine: TFDParam:= Q.ParamByName('l');
    var Named: TFDParam:= Q.ParamByName('n');
    AtLine.DataType:= ftInteger;
    Named.DataType:= ftWideString;
    Result:= False;
    for var Hit: TMatch in TNameRegEx.Matches(Part, '\bwith\b\s*(.*?)\s*\bdo\b', [roIgnoreCase, roSingleLine]) do
    begin
      if Hit.Groups[1].Value.Contains(#10) then Exit(False);
      AtLine.AsInteger:= pFrom + Copy(Part, 1, Hit.Index - 1).CountChar(#10);
      for var Target: string in Hit.Groups[1].Value.Split([',']) do
      begin
        if not IsDelphiName(Trim(Target)) then Exit(False);
        Named.AsWideString:= Trim(Target);
        Q.Open;  // dl:ok query-in-loop@225d -- one row by key for each target of a `with` in one routine
        Result:= (Q.Fields[0].AsInteger = 1) and (Q.Fields[1].AsInteger = 1);
        Q.Close;
        if not Result then Exit;
      end;
    end;
  finally
    Q.Free;
  end;
end;
{ True when a type of that index has a member of that name. }
function HasMember(const pStore: ISymbolStore; const pName: string): Boolean;
begin
  if pStore is not TSQLiteSymbolStore then Exit(True);
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= (pStore as TSQLiteSymbolStore).GetConnection;
    Q.SQL.Text:= 'SELECT 1 FROM symbols s JOIN symbols p ON p.id = s.parent_id WHERE s.name = :n COLLATE NOCASE AND p.kind IN (' + CTypeKinds + ') LIMIT 1';
    Q.ParamByName('n').AsWideString:= pName;
    Q.Open;
    Result:= not Q.Eof;
  finally
    Q.Free;
  end;
end;

function ProveLocalRename(const pStore: ISymbolStore; const pFile: string; pLine, pCol: Integer;
  const pNewName: string; pColumn: TRenameColumn; const pLibraries: TArray<ISymbolStore> = nil): TRenameProof;
var
  WithSites, NewSites: TArray<TRenameEdit>;
  ColumnNote: string;
begin
  Result:= Default(TRenameProof);
  { which heading belongs to an implementation: only the index knows that two types are one }
  var Conns: TArray<TFDConnection>:= nil;
  if pStore is TSQLiteSymbolStore then Conns:= [(pStore as TSQLiteSymbolStore).GetConnection];
  for var Lib: ISymbolStore in pLibraries do
    if Lib is TSQLiteSymbolStore then Conns:= Conns + [(Lib as TSQLiteSymbolStore).GetConnection];
  var Base: TArray<TRenameEdit>;
  var Path: string:= ExpandFileName(pFile);
  var Types: TTypeNames:= TTypeNames.Create(Conns);
  try
    Base:= TRenameRefactoring.BuildLocalScan(pFile, pLine, pCol, pNewName, pColumn,
      function(const pType, pOther: string): Boolean begin Result:= Types.Same(pType, Path, pOther, Path); end, WithSites, NewSites, ColumnNote);
  finally
    Types.Free;
  end;
  if ColumnNote <> '' then
  begin
    { found, and refused: the place is known, which local is meant is not }
    Result.Found:= True;
    var R: TRenameRefusal;
    R.Kind:= CRefuseColumnAmbiguous;
    R.FilePath:= pFile;
    R.Line:= pLine;
    R.Col:= pCol;
    R.Why:= ColumnNote;
    Result.Refusals:= [R];
    Exit;
  end;
  Result.Found:= Length(Base) > 0;
  if not Result.Found then Exit;
  var Edits:= TList<TRenameEdit>.Create;
  var Refusals:= TList<TRenameRefusal>.Create;
  try
    Edits.AddRange(Base);
    Result.Bound:= Length(Base);

    var AddRefusal:= procedure(const pKind: string; const pAt: TRenameEdit; const pWhy: string)
      var
        R: TRenameRefusal;
      begin
        R.Kind:= pKind;
        R.FilePath:= pAt.FilePath;
        R.Line:= pAt.Line;
        R.Col:= pAt.Col;
        R.Why:= pWhy;
        Refusals.Add(R);
      end;

    for var Site in NewSites do
      if SameText(Site.FilePath, Base[0].FilePath) then
        AddRefusal(CRefuseCaptureLocal, Site, Format('the routine already uses "%s" here; it would bind to the renamed local, and that can compile', [pNewName]))
      else if TFile.Exists(Site.FilePath) then
        AddRefusal(CRefuseLocalInclude, Site, Format('the routine includes this file, and it names "%s" or "%s"; its text is not rewritten, and it could compile with another symbol', [Site.OldName, pNewName]))
      else
        AddRefusal(CRefuseLocalInclude, Site, Format('the routine includes this file, and it was not found: it may name "%s"', [Site.OldName]));
    if Length(WithSites) > 0 then
    begin
      if pStore is not TSQLiteSymbolStore then
        for var Site in WithSites do
          AddRefusal(CRefuseWithNeedsIndex, Site, 'an occurrence under a `with`: a target may declare the name; only the index can tell. Pass --db')
      else
      begin
        var Conn:= (pStore as TSQLiteSymbolStore).GetConnection;
        var Fid: Int64:= 0;
        var Targets: TArray<Int64>:= nil;
        var MemberNew: Boolean;
        var Q:= TFDQuery.Create(nil);
        try
          Q.Connection:= Conn;
          Q.SQL.Text:= 'SELECT id FROM files WHERE path = :p COLLATE NOCASE';
          Q.ParamByName('p').AsWideString:= ExpandFileName(pFile);
          Q.Open;
          if not Q.Eof then Fid:= Q.Fields[0].AsLargeInt;
          Q.Close;
          { the local's symbol: the row a declaration identifier sits on; a parameter has one for the heading and one for the implementation }
          Q.SQL.Text:= 'SELECT s.id FROM symbols s LEFT JOIN symbols p ON p.id = s.parent_id WHERE s.file_id = :f AND s.name = :n COLLATE NOCASE AND s.start_line = :l AND ' +
            '(s.kind IN (' + CNotLocal + ') OR s.kind = ''const'' AND p.kind IN (' + CLocalOwners + '))'; { a local constant has the kind of any other }
          Q.ParamByName('f').AsLargeInt:= Fid;
          Q.ParamByName('n').AsWideString:= WithSites[0].OldName;
          var AtLine: TFDParam:= Q.ParamByName('l');
          var LastLine: Integer:= 0;
          for var At: TRenameEdit in Base do
          begin
            if At.Line = LastLine then Continue; { Base is sorted by line }
            LastLine:= At.Line;
            AtLine.AsInteger:= At.Line;
            Q.Open;  // dl:ok query-in-loop@225d -- one row by key for each declaration line of one local, mostly one or two
            var Found: Int64:= 0;
            if not Q.Eof then Found:= Q.Fields[0].AsLargeInt;
            Q.Next;
            if (Found > 0) and Q.Eof then Targets:= Targets + [Found]; { two on the line: no identity }
            Q.Close;
          end;
          Q.SQL.Text:= 'SELECT 1 FROM symbols WHERE name = :n COLLATE NOCASE AND kind NOT IN (' + CNotLocal + ') LIMIT 1';
          Q.ParamByName('n').AsWideString:= pNewName;
          Q.Open;
          MemberNew:= not Q.Eof;
          Q.Close;
          { the target may be of a library class: its members are not in this index }
          var NoLibrary: Boolean:= (pLibraries = nil) and not (IsUnderTemp(pFile) and (GetEnvironmentVariable(CSeamVar) = '1'));
          LastLine:= 0;
          for var Site: TRenameEdit in WithSites do LastLine:= Max(LastLine, Site.Line);
          if NoLibrary then NoLibrary:= not WithTargetsAreRecords(Conn, Fid, pFile, Base[High(Base)].Line, LastLine); { Base is sorted by line, the last one first }
          for var Lib: ISymbolStore in pLibraries do MemberNew:= MemberNew or HasMember(Lib, pNewName);
          Q.SQL.Text:= 'SELECT symbol_id FROM refs WHERE file_id = :f AND start_line = :l AND start_col = :c';
          Q.ParamByName('f').DataType:= ftLargeint;
          Q.ParamByName('l').DataType:= ftInteger;
          Q.ParamByName('c').DataType:= ftInteger;
          for var Site in WithSites do
          begin
            Q.Close;
            Q.ParamByName('f').AsLargeInt:= Fid;
            Q.ParamByName('l').AsInteger:= Site.Line;
            Q.ParamByName('c').AsInteger:= Site.Col; { 1.52 EXTGAPS2: refs.start_col is a CHARACTER column, as Site.Col }
            Q.Open;
            var ToTarget:= False;
            var ToOther := False;
            while not Q.Eof do
            begin
              var Sym:= Q.Fields[0].AsLargeInt;
              if (Sym > 0) and TArray.Contains<Int64>(Targets, Sym) then ToTarget:= True
              else if Sym > 0 then ToOther:= True;
              Q.Next;
            end;
            if ToTarget and not ToOther then
            begin
              if NoLibrary and not MemberNew then
                AddRefusal(CRefuseNoLibrary, Site, Format('this occurrence is inside a `with`; whether a member of its target is named "%s" only a library index can tell, and none is open: pass --library-db', [pNewName]))
              else if MemberNew then
                AddRefusal(CRefuseShadowedInWith, Site, Format('this occurrence is inside a `with`, and a member named "%s" exists: its target may answer first', [pNewName]))
              else
              begin
                Edits.Add(Site);
                Inc(Result.Bound);
              end;
            end
            else if ToOther and not ToTarget then Inc(Result.Other)
            else
              AddRefusal(CRefuseWithUndecided, Site, 'an occurrence under a `with` the resolver did not bind: the target''s surface is not known');
          end;
        finally
          Q.Free;
        end;
      end;
    end;
    var Bound:= Result.Bound;
    var Other:= Result.Other;
    Result:= ProofOf(Edits, Refusals);
    Result.Bound:= Bound;
    Result.Other:= Other;
    Result.Found:= True;
  finally
    Refusals.Free;
    Edits.Free;
  end;
end;

function RefusalLine(const pRefusal: TRenameRefusal): string;
begin
  var Place:= '';
  if pRefusal.FilePath <> '' then
    Place:= if pRefusal.Line > 0 then Format('%s:%d:%d: ', [pRefusal.FilePath, pRefusal.Line, pRefusal.Col])
            else pRefusal.FilePath + ': ';
  Result:= Format('%srefused [%s]: %s', [Place, pRefusal.Kind, pRefusal.Why]);
end;

function RenderRenamePlan(const pProof: TRenameProof; const pQName, pNewName: string): string;
begin
  var SB:= TStringBuilder.Create;
  try
    SB.AppendLine(Format('rename plan: %s -> %s', [pQName, pNewName]));
    if Length(pProof.Group) > 1 then
      SB.AppendLine('  renamed together: ' + string.Join(', ', pProof.Group));
    SB.AppendLine(Format('  decided: %d edit(s), %d by the resolver''s binding; %d unbound ref(s) decided by the receiver''s static type; %d occurrence(s) are another symbol''s',
      [Length(pProof.Edits), pProof.Bound, pProof.Typed, pProof.Other]));
    SB.AppendLine(Format('  undecided: %d', [Length(pProof.Refusals)]));
    for var R in pProof.Refusals do SB.AppendLine('  ' + RefusalLine(R));
    SB.Append(if Length(pProof.Refusals) = 0 then 'proved: --apply --project <X.dproj> writes it through the compile gate'
              else 'not proved: --apply refuses (exit 2)');
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function RenamePlanJson(const pProof: TRenameProof; const pQName, pNewName: string): string;
begin
  var O:= TJSONObject.Create;
  try
    O.AddPair('target', pQName);
    O.AddPair('to', pNewName);
    O.AddPair('bound', TJSONNumber.Create(pProof.Bound));
    O.AddPair('typed', TJSONNumber.Create(pProof.Typed));
    O.AddPair('other', TJSONNumber.Create(pProof.Other));
    var G:= TJSONArray.Create;
    O.AddPair('group', G);
    for var Q in pProof.Group do G.Add(Q);
    var A:= TJSONArray.Create;
    O.AddPair('edits', A);
    for var E in pProof.Edits do
    begin
      var X:= TJSONObject.Create;
      X.AddPair('file', E.FilePath);
      X.AddPair('line', TJSONNumber.Create(E.Line));
      X.AddPair('col', TJSONNumber.Create(E.Col));
      A.AddElement(X);
    end;
    var B:= TJSONArray.Create;
    O.AddPair('refusals', B);
    for var R in pProof.Refusals do
    begin
      var X:= TJSONObject.Create;
      X.AddPair('kind', R.Kind);
      X.AddPair('file', R.FilePath);
      X.AddPair('line', TJSONNumber.Create(R.Line));
      X.AddPair('col', TJSONNumber.Create(R.Col));
      X.AddPair('why', R.Why);
      B.AddElement(X);
    end;
    Result:= O.ToJSON;
  finally
    O.Free;
  end;
end;

function RenameGateFiles(const pEdits: TArray<TRenameEdit>): TArray<TGateFile>;
begin
  Result:= nil;
  var ByFile:= TObjectDictionary<string, TList<TTextEdit>>.Create([doOwnsValues]);
  try
    for var E in pEdits do
    begin
      var Rows: TList<TTextEdit>;
      if not ByFile.TryGetValue(E.FilePath, Rows) then
      begin
        Rows:= TList<TTextEdit>.Create;
        ByFile.Add(E.FilePath, Rows);
      end;
      var TE:= Default(TTextEdit);
      TE.FilePath  := E.FilePath;
      TE.Kind      := tekReplaceInLine;
      TE.Line      := E.Line;
      TE.Col       := E.Col;
      TE.EndCol    := E.Col + Length(E.OldName);
      TE.Text      := E.NewName;
      TE.ExpectText:= E.OldName;
      Rows.Add(TE);
    end;
    for var Pair in ByFile do
    begin
      var Text: string;
      var Fmt:= TTextFileFormat.ReadFile(Pair.Key, Text);
      var GF: TGateFile;
      GF.Path := ExpandFileName(Pair.Key);
      GF.Bytes:= Fmt.Encode(TTextEditApplier.ApplyToText(Pair.Key, Text, Pair.Value.ToArray), Pair.Key);
      Result:= Result + [GF];
    end;
  finally
    ByFile.Free;
  end;
end;

function ApplyRenameGated(const pEdits: TArray<TRenameEdit>; const pOpts: TRenameGateOptions): TGateOutcome;
var
  Req: TGateRequest;
begin
  Result:= Default(TGateOutcome);
  Req:= Default(TGateRequest);
  try
    Req.Files:= RenameGateFiles(pEdits);
  except
    on Ex: Exception do
    begin
      Result.Refusal:= CGateWriteFailed;
      Result.Detail := 'the rewrite could not be computed: ' + Ex.Message + '; nothing written';
      Exit;
    end;
  end;
  GBuildTimeoutMs:= if pOpts.BuildTimeoutSecs <= 0 then INFINITE else Cardinal(pOpts.BuildTimeoutSecs) * CMsPerSec;
  Req.Project := ExpandFileName(pOpts.Project);
  Req.Platform:= pOpts.Platform;
  Req.Verb    := 'rename';
  Req.RsVars  := if pOpts.RsVars <> '' then ExpandFileName(pOpts.RsVars) else '';
  Req.NoBackup:= pOpts.NoBackup;
  Req.AlsoProjects:= pOpts.AlsoProjects;
  Req.Header  := Format('[%s] rename --apply: %d edit(s)', [FormatDateTime('yyyy-mm-dd hh:nn:ss', Now), Length(pEdits)]);
  Req.LogDir  := FreshScratchName('_build');
  var Files: TArray<string>:= nil;
  for var F: TGateFile in Req.Files do Files:= Files + [F.Path];
  var Before: TArray<TDfmwOutput>:= FilesBefore(Files);
  Result:= ApplyGated(Req);
  if Result.Applied then KeepForUndo(Before);
  try
    if not GScratchCited and TDirectory.Exists(Req.LogDir) then TDirectory.Delete(Req.LogDir, True);
  except
    on EInOutError do Writeln(ErrOutput, 'drag-lint: note: scratch not deleted: ', Req.LogDir); // best effort: a locked log must not change the result
  end;
end;

function RenameUngatedSeam(const pEdits: TArray<TRenameEdit>): Boolean;
begin
  Result:= GetEnvironmentVariable(CSeamVar) = '1';
  if Result then
    for var E in pEdits do
      if not IsUnderTemp(E.FilePath) then Exit(False);
end;

end.
