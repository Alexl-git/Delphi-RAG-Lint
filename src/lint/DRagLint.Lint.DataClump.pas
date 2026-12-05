unit DRagLint.Lint.DataClump;

{ drag-lint 1.62 -- rule `data-clump` (G-58, promoted from the metrics section of DRagLint.Query.Metrics): the same group of
  parameters travels together through several routines.
  Owned by lane Q2RULES (contract docs\superpowers\specs\2026-12-01-contracts-162.md section 10.4). OFF by default.

  The rule is the `metrics` section "repeated parameter groups" as a lint rule: it asks LoadMetrics for the groups, so
  the two can never disagree (same threshold: PARAM_GROUP_MIN_PARAMS parameters, PARAM_GROUP_MIN_ROUTINES differently
  named routines; overloads, overrides and a declaration with its implementation count once). One finding per group,
  anchored at the first routine of the group (sorted by qualified name); the message names the other routines.
  A dl:ok on that routine's line reviews the whole group.

  FP-F2 (1.67): a parameter list a contract fixes is not the routine's to regroup, so such routines are not
  carriers -- an event-handler signature (a `Sender` parameter: the event type mandates the list), an
  interface method and a class method implementing a method of a project interface the class lists, and an
  override. A group keeps its finding only while PARAM_GROUP_MIN_ROUTINES differently named carriers remain. }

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
/// the cost is one metrics pass; hence OFF by default. An index LoadMetrics cannot read yields no findings. Routines whose
/// parameter list a contract mandates (event handler with Sender, interface method or its implementation, override) are
/// dropped from a group first; the metrics section still lists the whole group. Not thread-safe.</remarks>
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
  { FP-F2: the conventional first parameter of every VCL / FMX / DevExpress event type, 'name: type' lower case }
  SENDER_PARAM = 'sender:';
  OVERRIDE_DIRECTIVE = 'override';

{ True when a project interface named in AHeritage declares a member named AName. }
function InterfaceDeclares(const AStore: ISymbolStore; const AHeritage, AName: string): Boolean;
begin
  Result:= False;
  for var Entry in AHeritage.Split([',']) do
  begin
    var Leaf: string:= Entry.Trim;
    var Lt: Integer:= Leaf.IndexOf('<');
    if Lt > 0 then Leaf:= Leaf.Substring(0, Lt);
    if Leaf.LastDelimiter('.') >= 0 then Leaf:= Leaf.Substring(Leaf.LastDelimiter('.') + 1);
    if Leaf = '' then Continue;
    for var Intf in AStore.FindSymbolsByExactName(Leaf) do
      if (Intf.Kind = skInterface) and (AStore.FindChildSymbolByName(Intf.Id, AName).Id > 0) then Exit(True);
  end;
end;

{ True when the routine at ASite has a parameter list a contract fixes: an override, an interface method, or a
  method of a class that implements a project interface declaring the same name. Unknown sites answer False. }
function ContractMandated(const AStore: ISymbolStore; const ASite: TMetricSite): Boolean;
begin
  Result:= False;
  for var Sym in AStore.FindSymbolsByQualifiedName(ASite.Name) do
  begin
    if not (Sym.Kind in [skMethod, skFunction, skProcedure]) then Continue;
    if Sym.Directives.Contains(OVERRIDE_DIRECTIVE) then Exit(True);
    if Sym.ParentId <= 0 then Continue;
    var Owner: TSymbol:= AStore.GetSymbolById(Sym.ParentId);
    if Owner.Kind = skInterface then Exit(True);
    if (Owner.Kind = skClass) and InterfaceDeclares(AStore, Owner.Heritage, Sym.Name) then Exit(True);
  end;
end;

{ Group.Routines without the contract-mandated ones; nil when the event-handler signature is the group, or when fewer
  than PARAM_GROUP_MIN_ROUTINES differently named routines remain. }
function FreeCarriers(const AStore: ISymbolStore; const AGroup: TParamGroup): TArray<TMetricSite>;
begin
  Result:= nil;
  for var P in AGroup.Params do
    if P.StartsWith(SENDER_PARAM) then Exit;
  var Names: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var Site in AGroup.Routines do
      if not ContractMandated(AStore, Site) then
      begin
        Result:= Result + [Site];
        Names.AddOrSetValue(LowerCase(Site.Name.Substring(Site.Name.LastDelimiter('.') + 1)), True);
      end;
    if Names.Count < PARAM_GROUP_MIN_ROUTINES then Result:= nil;
  finally
    Names.Free;
  end;
end;

function CollectDataClump(const AStore: ISymbolStore): TArray<TLintFinding>;
var
  Report: TMetricsReport;
  Findings: TList<TLintFinding>;
  Names: TArray<string>;
  Fd: TLintFinding;
  Sites: TArray<TMetricSite>;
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
      Sites:= FreeCarriers(AStore, Group);
      if Length(Sites) = 0 then Continue;
      SetLength(Names, 0);
      for var I:= 0 to Length(Sites) - 1 do
        if I < NAMED_ROUTINES then Names:= Names + [Sites[I].Name];
      Fd:= Default(TLintFinding);
      Fd.RuleId   := DATA_CLUMP_RULE;
      Fd.FilePath := Sites[0].FilePath;
      Fd.FileId   := AStore.FindFileIdByPath(Fd.FilePath);
      Fd.StartLine:= Sites[0].Line;
      Fd.EndLine  := Fd.StartLine;
      Fd.StartCol := 1;
      Fd.EndCol   := 1 + Length(Sites[0].Name);
      Fd.Severity := SEVERITY_HINT;
      Fd.SymbolName:= Sites[0].Name;
      Fd.Message  := Format('Data clump: parameters (%s) travel together through %d routines (%s%s) -- ' +
        'group them in a record or class.',
        [string.Join(', ', Group.Params), Length(Sites), string.Join(', ', Names),
         if Length(Sites) > NAMED_ROUTINES then Format(', +%d more', [Length(Sites) - NAMED_ROUTINES]) else '']);
      Findings.Add(Fd);
    end;
    TLintFinding.SortByLocation(Findings);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end;

end.
