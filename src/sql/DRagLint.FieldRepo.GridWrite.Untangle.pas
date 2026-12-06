unit DRagLint.FieldRepo.GridWrite.Untangle;

// Created by `drag-lint cycles --plan`: declarations moved here from DRagLint.FieldRepo.GridWrite
// to break a circular unit dependency. This unit may use only units OUTSIDE
// that cycle -- never DRagLint.FieldRepo.GridWrite, DRagLint.FieldRepo.GridWriteProps.

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.ChangeSet;

type
  /// <summary>1.62 GRIDPROP: one property of a selected existing column whose DFM value differs from the repository.
  /// Mirrored in TGridWritePlan.Changes (same Id, Checked = False).</summary>
  /// <remarks>
  /// A value type. Made by PlanGridWrite.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.PropRowOf (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.TGridWritePlanner.AddPropRow (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanColumnProps (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanEditorRows (DRagLint.FieldRepo.GridWrite.pas) ? (+12 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.GridWrite, DRagLint.FieldRepo.GridWriteProps</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGridWritePropRow = record
    /// <summary>Change id; property rows follow the inserts.</summary>
    Id: Integer;
    /// <summary>The column: component name (cxGrid) or `Columns[i]` (TDBGrid), and its field.</summary>
    Column: string;
    Field: string;
    /// <summary>The DFM property: Caption / Title.Caption, Width, PropertiesClassName, Properties.X, Position.X.</summary>
    PropertyName: string;
    /// <summary>update (both state it), insert (only the repository), delete (only the DFM).</summary>
    Op: TFrChangeOp;
    /// <summary>The decoded DFM value ('' = not stated) and the decoded repository value.</summary>
    Current: string;
    Repository: string;
    /// <summary>The one TABLE.COLUMN the repository value comes from.</summary>
    Source: string;
    /// <summary>`editor:COLUMN` for an editor row (all ticked rows of one column's editor are one SetEditor); ''.</summary>
    Group: string;
    /// <summary>Ids that must be chosen with this one.</summary>
    Requires: TArray<Integer>;
    /// <summary>Why it can never be applied; '' = it can.</summary>
    Blocked: string;
    /// <summary>What the user should know; ''.</summary>
    Note: string;
    /// <summary>Apply data: the DFM object the edit is made in (the column, or the TDBGrid) and, for a TDBGrid, the
    /// index of the Columns item (-1 for a cxGrid column).</summary>
    ObjectName: string;
    ItemIndex: Integer;
    /// <summary>Apply data: the value as SetProp takes it (a non-editor update / insert), or the whole
    /// `Properties.X = ...` entry text (an editor line insert / update); '' otherwise.</summary>
    Literal: string;
  end;

  /// <summary>1.62 GRIDPROP: one hunk of a DFM object's text: lines From..LineTo (0-based, inclusive) of Before are
  /// replaced by Lines; LineTo = From - 1 inserts before line From.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.DfmTextJson (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.TGridWritePlanner.AddInsertTexts (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.CheckPropRows (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWriteProps.DiffHunk (DRagLint.FieldRepo.GridWriteProps.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.GridWrite, DRagLint.FieldRepo.GridWriteProps</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGridWriteHunk = record
    /// <summary>The change id whose tick applies the hunk.</summary>
    Id: Integer;
    From: Integer;
    LineTo: Integer;
    Lines: TArray<string>;
  end;

implementation

end.
