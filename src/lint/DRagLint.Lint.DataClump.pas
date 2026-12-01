unit DRagLint.Lint.DataClump;

{ drag-lint 1.62 -- rule `data-clump` (G-58, promoted from the metrics section of DRagLint.Query.Metrics): the same group of
  parameters travels together through several routines.
  Owned by lane Q2RULES (contract docs\superpowers\specs\2026-12-01-contracts-162.md section 10.4). OFF by default.

  The rule is the `metrics` section "repeated parameter groups" as a lint rule: it asks LoadMetrics for the groups, so
  the two can never disagree (same threshold: PARAM_GROUP_MIN_PARAMS parameters, PARAM_GROUP_MIN_ROUTINES differently
  named routines; overloads, overrides and a declaration with its implementation count once). One finding per group,
  anchored at the first routine of the group (sorted by qualified name); the message names the other routines.
  A dl:ok on that routine's line reviews the whole group. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>The rule id, as `rules --json`, `--rule` and dl:ok markers spell it.</summary>
  DATA_CLUMP_RULE = 'data-clump';

/// <summary>Runs the rule over a project index.</summary>
/// <param name="AStore">The project index; nil, or a store without an on-disk file, yields no findings.</param>
/// <returns>One 'hint' finding per parameter group that recurs across routines, anchored at the first routine of the
/// group; the message lists the parameters and up to five of the routines.</returns>
/// <remarks>Project-wide (lint-all and lint --project). Reads the index file again through LoadMetrics (read-only), so
/// the cost is one metrics pass; hence OFF by default. An index LoadMetrics cannot read yields no findings. Not thread-safe.</remarks>
function CollectDataClump(const AStore: ISymbolStore): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.IOUtils
  , System.Generics.Collections
  , DRagLint.Query.Metrics { LoadMetrics -- the G-58 section this rule promotes }
  ;

const
  { how many routines the message names before "+N more" }
  NAMED_ROUTINES = 5;
  SEVERITY_HINT = 'hint';

function CollectDataClump(const AStore: ISymbolStore): TArray<TLintFinding>;
var
  Report: TMetricsReport;
  Findings: TList<TLintFinding>;
  Names: TArray<string>;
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
    for var Group in Report.ParamGroups do
    begin
      if Length(Group.Routines) = 0 then Continue;
      SetLength(Names, 0);
      for var I:= 0 to Length(Group.Routines) - 1 do
        if I < NAMED_ROUTINES then Names:= Names + [Group.Routines[I].Name];
      Fd:= Default(TLintFinding);
      Fd.RuleId   := DATA_CLUMP_RULE;
      Fd.FilePath := Group.Routines[0].FilePath;
      Fd.FileId   := AStore.FindFileIdByPath(Fd.FilePath);
      Fd.StartLine:= Group.Routines[0].Line;
      Fd.EndLine  := Fd.StartLine;
      Fd.StartCol := 1;
      Fd.EndCol   := 1 + Length(Group.Routines[0].Name);
      Fd.Severity := SEVERITY_HINT;
      Fd.SymbolName:= Group.Routines[0].Name;
      Fd.Message  := Format('Data clump: parameters (%s) travel together through %d routines (%s%s) -- ' +
        'group them in a record or class.',
        [string.Join(', ', Group.Params), Length(Group.Routines), string.Join(', ', Names),
         if Length(Group.Routines) > NAMED_ROUTINES then Format(', +%d more', [Length(Group.Routines) - NAMED_ROUTINES]) else '']);
      Findings.Add(Fd);
    end;
    TLintFinding.SortByLocation(Findings);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end;

end.
