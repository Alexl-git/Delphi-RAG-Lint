unit DRagLint.FieldRepo.SchemaHook;

{ drag-lint 1.54 -- lane TT-ALTER: the replaceable hook around a per-table ALTER (owner answer FU-2: Firebird- and
  Micronite-specific actions live in a hook others can replace). A hook vetoes tables, blocks changes, adds notes and
  adds statements; everything it adds is in the plan before anything runs, so a dry run shows it. The default hook
  does nothing; the Micronite hook is DRagLint.FieldRepo.SchemaHookMicronite. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.Alter,  // dl:ok uses-global-census@bc9e -- REVIEWED 2026-11-24 INT-W2: BLOCK_HOOK is the block code the planner knows
  DRagLint.FieldRepo.DbProvider;

const
  /// <summary>Name of the hook that does nothing.</summary>
  HOOK_GENERIC = 'generic';

type
  /// <summary>Raised when a table is vetoed or a hook is not registered.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.SchemaHook.ApplySchemaHook (DRagLint.FieldRepo.SchemaHook.pas), DRagLint.FieldRepo.SchemaHook.SchemaHook (DRagLint.FieldRepo.SchemaHook.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.SchemaHook</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EFrSchemaHookError = class(Exception);

  /// <summary>Site-specific rules of a per-table ALTER.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.SchemaHook.pas), DRagLint.CLI.RepoAlter.AlterTable (DRagLint.CLI.RepoAlter.pas), DRagLint.FieldRepo.SchemaHook.ApplySchemaHook (DRagLint.FieldRepo.SchemaHook.pas), DRagLint.FieldRepo.SchemaHook.RegisterSchemaHook (DRagLint.FieldRepo.SchemaHook.pas), DRagLint.FieldRepo.SchemaHook.SchemaHook (DRagLint.FieldRepo.SchemaHook.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoAlter, DRagLint.FieldRepo.SchemaHook</para>
  /// <para>Implemented by: TFrSchemaHook, TFrSchemaHookMicronite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IFrSchemaHook = interface
    ['{5F9B6E6C-3B8E-45B0-9C0A-6C2D1A1B5E03}']
    /// <summary>The hook's name.</summary>
    /// <returns>What --hook takes.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoAlter.AlterTable (DRagLint.CLI.RepoAlter.pas), DRagLint.FieldRepo.SchemaHook.ApplySchemaHook (DRagLint.FieldRepo.SchemaHook.pas), DRagLint.FieldRepo.SchemaHook.RegisterSchemaHook (DRagLint.FieldRepo.SchemaHook.pas), DRagLint.FieldRepo.SchemaHook.SchemaHook (DRagLint.FieldRepo.SchemaHook.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.AfterStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.BeforeStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.BlockReason"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Notes"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.TableVeto"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Name: string;
    /// <summary>Refuses a whole table.</summary>
    /// <param name="pTable">Table name.</param>
    /// <returns>The reason; '' = allowed.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.SchemaHook.ApplySchemaHook (DRagLint.FieldRepo.SchemaHook.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.AfterStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.BeforeStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.BlockReason"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Name"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Notes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TableVeto(const pTable: string): string;
    /// <summary>Refuses one change.</summary>
    /// <param name="pChange">The planned change.</param>
    /// <returns>The reason; '' = allowed.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.SchemaHook.ApplySchemaHook (DRagLint.FieldRepo.SchemaHook.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.AfterStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.BeforeStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Name"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Notes"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.TableVeto"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BlockReason(const pChange: TFrAlterChange): string;
    /// <summary>Remarks for the person who applies the plan.</summary>
    /// <param name="pPlan">The plan.</param>
    /// <returns>One line each.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.SchemaHook.ApplySchemaHook (DRagLint.FieldRepo.SchemaHook.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.AfterStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.BeforeStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.BlockReason"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Name"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.TableVeto"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Notes(const pPlan: TFrAlterPlan): TArray<string>;
    /// <summary>Statements run, in their own transaction, before the first group.</summary>
    /// <param name="pPlan">The plan.</param>
    /// <param name="pDialect">SQL text generator.</param>
    /// <returns>The statements.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.SchemaHook.ApplySchemaHook (DRagLint.FieldRepo.SchemaHook.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.AfterStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.BlockReason"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Name"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Notes"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.TableVeto"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BeforeStatements(const pPlan: TFrAlterPlan; const pDialect: IFrDbDialect): TArray<string>;
    /// <summary>Statements run, in their own transaction, after the last group.</summary>
    /// <param name="pPlan">The plan.</param>
    /// <param name="pDialect">SQL text generator.</param>
    /// <returns>The statements.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.SchemaHook.ApplySchemaHook (DRagLint.FieldRepo.SchemaHook.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.BeforeStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.BlockReason"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Name"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Notes"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.TableVeto"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AfterStatements(const pPlan: TFrAlterPlan; const pDialect: IFrDbDialect): TArray<string>;
  end;

  /// <summary>The do-nothing hook; a site hook overrides what it needs.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.SchemaHookMicronite.pas) ?, DRagLint.FieldRepo.SchemaHook.initialization (DRagLint.FieldRepo.SchemaHook.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.SchemaHook, DRagLint.FieldRepo.SchemaHookMicronite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrSchemaHook = class(TInterfacedObject, IFrSchemaHook)
  public
    /// <summary>See IFrSchemaHook.</summary>
    /// <returns>HOOK_GENERIC.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Returns: HOOK_GENERIC</para>
    /// <para>Overridden by: DRagLint.FieldRepo.SchemaHookMicronite.TFrSchemaHookMicronite.Name</para>
    /// <para>Implements: DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Name</para>
    /// <para>virtual</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: virtual</para>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.AfterStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.BeforeStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.BlockReason"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.Notes"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.TableVeto"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Name: string; virtual;
    /// <summary>See IFrSchemaHook.</summary>
    /// <param name="pTable">Table name.</param>
    /// <returns>'' (allowed).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Returns: ''</para>
    /// <para>Overridden by: DRagLint.FieldRepo.SchemaHookMicronite.TFrSchemaHookMicronite.TableVeto</para>
    /// <para>Implements: DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.TableVeto</para>
    /// <para>virtual</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: virtual</para>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.AfterStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.BeforeStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.BlockReason"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.Name"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.Notes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TableVeto(const pTable: string): string; virtual;
    /// <summary>See IFrSchemaHook.</summary>
    /// <param name="pChange">The planned change.</param>
    /// <returns>'' (allowed).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Returns: ''</para>
    /// <para>Implements: DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.BlockReason</para>
    /// <para>virtual</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: virtual</para>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.AfterStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.BeforeStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.Name"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.Notes"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.TableVeto"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BlockReason(const pChange: TFrAlterChange): string; virtual;
    /// <summary>See IFrSchemaHook.</summary>
    /// <param name="pPlan">The plan.</param>
    /// <returns>Nothing.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Returns: nil</para>
    /// <para>Overridden by: DRagLint.FieldRepo.SchemaHookMicronite.TFrSchemaHookMicronite.Notes</para>
    /// <para>Implements: DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Notes</para>
    /// <para>virtual</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: virtual</para>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.AfterStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.BeforeStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.BlockReason"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.Name"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.TableVeto"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Notes(const pPlan: TFrAlterPlan): TArray<string>; virtual;
    /// <summary>See IFrSchemaHook.</summary>
    /// <param name="pPlan">The plan.</param>
    /// <param name="pDialect">SQL text generator.</param>
    /// <returns>Nothing.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Returns: nil</para>
    /// <para>Implements: DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.BeforeStatements</para>
    /// <para>virtual</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: virtual</para>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.AfterStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.BlockReason"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.Name"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.Notes"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.TableVeto"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BeforeStatements(const pPlan: TFrAlterPlan; const pDialect: IFrDbDialect): TArray<string>; virtual;
    /// <summary>See IFrSchemaHook.</summary>
    /// <param name="pPlan">The plan.</param>
    /// <param name="pDialect">SQL text generator.</param>
    /// <returns>Nothing.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Returns: nil</para>
    /// <para>Implements: DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.AfterStatements</para>
    /// <para>virtual</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: virtual</para>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.BeforeStatements"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.BlockReason"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.Name"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.Notes"/>
    /// <seealso cref="DRagLint.FieldRepo.SchemaHook.TFrSchemaHook.TableVeto"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AfterStatements(const pPlan: TFrAlterPlan; const pDialect: IFrDbDialect): TArray<string>; virtual;
  end;

/// <summary>Registers (or replaces) a hook.</summary>
/// <param name="pHook">The hook; stateless, shared.</param>
/// <remarks>
/// Not thread-safe: call from unit initialization.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.SchemaHook.initialization (DRagLint.FieldRepo.SchemaHook.pas), DRagLint.FieldRepo.SchemaHookMicronite.initialization (DRagLint.FieldRepo.SchemaHookMicronite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Name, System.SysUtils.SameText/2</para>
/// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Name"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RegisterSchemaHook(const pHook: IFrSchemaHook);

/// <summary>Finds a hook by name (case-insensitive).</summary>
/// <param name="pName">The name; '' = HOOK_GENERIC.</param>
/// <returns>The hook.</returns>
/// <exception cref="EFrSchemaHookError">No such hook; the message lists the registered names.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoAlter.AlterTable (DRagLint.CLI.RepoAlter.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Name, System.SysUtils.Exception.CreateFmt, System.SysUtils.SameText/2</para>
/// <para>Returns: VHook</para>
/// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Name"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SchemaHook(const pName: string): IFrSchemaHook;

/// <summary>Lets a hook look at a plan: blocks changes, adds notes and statements.</summary>
/// <param name="pHook">The hook.</param>
/// <param name="pDialect">SQL text generator.</param>
/// <param name="pPlan">The plan, changed in place.</param>
/// <exception cref="EFrSchemaHookError">The hook vetoes the table.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoAlter.AlterTable (DRagLint.CLI.RepoAlter.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.AfterStatements, DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.BeforeStatements, DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.BlockReason, DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Name, DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Notes, DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.TableVeto, System.SysUtils.Exception.CreateFmt</para>
/// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.AfterStatements"/>
/// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.BeforeStatements"/>
/// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.BlockReason"/>
/// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Name"/>
/// <seealso cref="DRagLint.FieldRepo.SchemaHook.IFrSchemaHook.Notes"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ApplySchemaHook(const pHook: IFrSchemaHook; const pDialect: IFrDbDialect; var pPlan: TFrAlterPlan);

implementation

var
  GHooks: TArray<IFrSchemaHook>;

function TFrSchemaHook.Name: string;
begin
  Result := HOOK_GENERIC;
end;

function TFrSchemaHook.TableVeto(const pTable: string): string;
begin
  Result := '';
end;

function TFrSchemaHook.BlockReason(const pChange: TFrAlterChange): string;
begin
  Result := '';
end;

function TFrSchemaHook.Notes(const pPlan: TFrAlterPlan): TArray<string>;
begin
  Result := nil;
end;

function TFrSchemaHook.BeforeStatements(const pPlan: TFrAlterPlan; const pDialect: IFrDbDialect): TArray<string>;
begin
  Result := nil;
end;

function TFrSchemaHook.AfterStatements(const pPlan: TFrAlterPlan; const pDialect: IFrDbDialect): TArray<string>;
begin
  Result := nil;
end;

procedure RegisterSchemaHook(const pHook: IFrSchemaHook);
var
  i: Integer;
begin
  for i := 0 to High(GHooks) do
    if SameText(GHooks[i].Name, pHook.Name) then
    begin
      GHooks[i] := pHook;
      Exit;
    end;
  GHooks := GHooks + [pHook];
end;

function SchemaHook(const pName: string): IFrSchemaHook;
var
  VHook: IFrSchemaHook;
  VNames, VWanted: string;
begin
  VWanted := if pName = '' then HOOK_GENERIC else pName;
  VNames := '';
  for VHook in GHooks do
  begin
    if SameText(VHook.Name, VWanted) then
      Exit(VHook);
    VNames := VNames + (if VNames = '' then '' else ', ') + VHook.Name;
  end;
  raise EFrSchemaHookError.CreateFmt('unknown hook "%s"; use one of: %s', [pName, VNames]);
end;

procedure ApplySchemaHook(const pHook: IFrSchemaHook; const pDialect: IFrDbDialect; var pPlan: TFrAlterPlan);
var
  VReason: string;
  i: Integer;
begin
  VReason := pHook.TableVeto(pPlan.TableName);
  if VReason <> '' then
    raise EFrSchemaHookError.CreateFmt('hook %s refuses table %s: %s', [pHook.Name, pPlan.TableName, VReason]);
  for i := 0 to High(pPlan.Changes) do
  begin
    VReason := pHook.BlockReason(pPlan.Changes[i]);
    if VReason = '' then
      Continue;
    VReason := (if pPlan.Changes[i].Change.Blocked = '' then '' else pPlan.Changes[i].Change.Blocked + '; ') + BLOCK_HOOK + ': ' + VReason;
    pPlan.Changes[i].Change.Blocked := VReason;
    pPlan.Changes[i].Change.Checked := False;
  end;
  pPlan.HookBefore := pHook.BeforeStatements(pPlan, pDialect);
  pPlan.HookAfter := pHook.AfterStatements(pPlan, pDialect);
  pPlan.Notes := pPlan.Notes + pHook.Notes(pPlan);
end;

initialization
  RegisterSchemaHook(TFrSchemaHook.Create);

end.
