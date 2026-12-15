unit DRagLint.Lint.SpeculativeGenerality;

{ drag-lint 1.62 -- rule `speculative-generality` (G-59, promoted from the metrics section of DRagLint.Query.Metrics): an
  abstraction that has exactly one user -- an interface with a single implementor, or a class with a single direct
  descendant, counted inside this index.
  Owned by lane Q2RULES (contract docs\superpowers\specs\2026-12-01-contracts-162.md section 10.4). OFF by default.

  The rule is the `metrics` section "single heirs" as a lint rule (it asks LoadMetrics, so the two cannot disagree).
  Only ancestor references the index resolved are counted: a heir in a unit outside the index is not seen, which is why
  the rule is a hint and OFF by default. One finding per base type, anchored at its declaration. A dl:ok on that line
  records "the second implementor / the mock is planned". }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>The rule id, as `rules --json`, `--rule` and dl:ok markers spell it.</summary>
  SPECULATIVE_GENERALITY_RULE = 'speculative-generality';

/// <summary>Runs the rule over a project index.</summary>
/// <param name="AStore">The project index; nil, or a store without an on-disk file, yields no findings.</param>
/// <returns>One 'hint' finding per interface with exactly one implementor and per class with exactly one direct
/// descendant, anchored at the base declaration; the message names the single heir.</returns>
/// <remarks>
/// Project-wide (lint-all and lint --project). Reads the index file again through LoadMetrics (read-only); an
/// index LoadMetrics cannot read yields no findings. Not thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.DbPath, DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.Model.TLintFinding.SortByLocation, DRagLint.Query.Metrics.DefaultMetricsOptions, DRagLint.Query.Metrics.LoadMetrics, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.Format/2, System.SysUtils.SameText/2</para>
/// <para>Returns: nil; Findings.ToArray</para>
/// <para>Catches: EMetricsError (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.DbPath"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
/// <seealso cref="DRagLint.Core.Model.TLintFinding.SortByLocation"/>
/// <seealso cref="DRagLint.Query.Metrics.DefaultMetricsOptions"/>
/// <seealso cref="DRagLint.Query.Metrics.LoadMetrics"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollectSpeculativeGenerality(const AStore: ISymbolStore): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.IOUtils
  , System.Generics.Collections
  , DRagLint.Query.Metrics { LoadMetrics -- the G-59 section this rule promotes }
  ;

const
  SEVERITY_HINT = 'hint';
  KIND_INTERFACE = 'interface';

function CollectSpeculativeGenerality(const AStore: ISymbolStore): TArray<TLintFinding>;
var
  Report: TMetricsReport;
  Findings: TList<TLintFinding>;
  Fd: TLintFinding;
begin
  Result:= nil;
  if (AStore = nil) or (AStore.DbPath = '') or not TFile.Exists(AStore.DbPath) then Exit;
  try
    Report:= LoadMetrics(AStore.DbPath, DefaultMetricsOptions);
  except  // dl:ok try-except-swallowed@0ba3 -- REVIEWED 2026-12-01 Q2RULES: an index the metrics reader cannot open (old schema) must give no findings, not abort the lint run
    on EMetricsError do Exit;
  end;
  Findings:= TList<TLintFinding>.Create;
  try
    for var Item in Report.SingleHeirs do
    begin
      Fd:= Default(TLintFinding);
      Fd.RuleId   := SPECULATIVE_GENERALITY_RULE;
      Fd.FilePath := Item.Base.FilePath;
      Fd.FileId   := AStore.FindFileIdByPath(Fd.FilePath);
      Fd.StartLine:= Item.Base.Line;
      Fd.EndLine  := Fd.StartLine;
      Fd.StartCol := 1;
      Fd.EndCol   := 1 + Length(Item.Base.Name);
      Fd.Severity := SEVERITY_HINT;
      Fd.SymbolName:= Item.Base.Name;
      Fd.Message:= if SameText(Item.Kind, KIND_INTERFACE) then
        Format('Speculative generality: interface %s has exactly one implementor (%s) in this project -- ' +
          'inline it, or review with dl:ok if a second implementor or a test double is planned.', [Item.Base.Name, Item.Heir.Name])
      else
        Format('Speculative generality: class %s has exactly one descendant (%s) in this project -- ' +
          'merge them, or review with dl:ok if a second descendant is planned.', [Item.Base.Name, Item.Heir.Name]);
      Findings.Add(Fd);
    end;
    TLintFinding.SortByLocation(Findings);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end;

end.
