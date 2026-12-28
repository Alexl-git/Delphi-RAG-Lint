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
  override; nor is a thin wrapper (THIN_WRAPPER_MAX_LINES) that forwards to another routine of the group. A group keeps its finding only while PARAM_GROUP_MIN_ROUTINES differently named carriers remain. }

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
/// <returns>One 'hint' finding per anchor routine: the largest parameter group that recurs across routines (a routine
/// in several overlapping groups, e.g. overloads sharing 4+ parameters, is reported once), anchored at the first routine of the
/// group; the message lists the parameters and up to five of the routines.</returns>
/// <remarks>
/// Project-wide (lint-all and lint --project). Reads the index file again through LoadMetrics (read-only), so
/// the cost is one metrics pass; hence OFF by default. An index LoadMetrics cannot read yields no findings. Routines whose
/// parameter list a contract mandates (event handler with Sender, interface method or its implementation, override) are
/// dropped from a group first; the metrics section still lists the whole group. Not thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.DbPath, DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.Model.TLintFinding.SortByLocation, DRagLint.Lint.DataClump.FreeCarriers, DRagLint.Query.Metrics.DefaultMetricsOptions, DRagLint.Query.Metrics.LoadMetrics, System.Generics.Collections.THashSet.Add, System.Generics.Collections.THashSet.Create/0, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.Format/2, System.SysUtils.LowerCase/1, System.SysUtils.TStringHelper.Join/2</para>
/// <para>Returns: nil; Findings.ToArray</para>
/// <para>Catches: EMetricsError (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.DbPath"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
/// <seealso cref="DRagLint.Core.Model.TLintFinding.SortByLocation"/>
/// <seealso cref="DRagLint.Lint.DataClump.FreeCarriers"/>
/// <seealso cref="DRagLint.Query.Metrics.DefaultMetricsOptions"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollectDataClump(const AStore: ISymbolStore): TArray<TLintFinding>;

implementation

uses
  DRagLint.Lint.InReach,
  System.SysUtils
  , System.IOUtils
  , System.Generics.Collections
  , System.StrUtils
  , DRagLint.Query.Metrics { LoadMetrics -- the G-58 section this rule promotes }
  ;

const
  { how many routines the message names before "+N more" }
  NAMED_ROUTINES = 5;
  SEVERITY_HINT = 'hint';
  { FP-F2: the conventional first parameter of every VCL / FMX / DevExpress event type, 'name: type' lower case }
  SENDER_PARAM = 'sender:';
  SENDER_NAME = 'Sender';
  OVERRIDE_DIRECTIVE = 'override';
  { FP-F2: a routine body of at most this many lines (header to end) that calls another routine of its group is a
    forwarding layer, not a carrier -- a one-statement wrapper is 4 lines, a guard plus the forward 6 }
  THIN_WRAPPER_MAX_LINES = 6;
  { FPFIX25-10: the numeric scalar types: a group of exactly PARAM_GROUP_MIN_PARAMS parameters all of ONE of these is a
    coincidence of shape (x, y, z / lsl, usl, sigma), not a missing record }
  NUMERIC_TYPES: array[0..15] of string = ('integer', 'int64', 'cardinal', 'byte', 'word', 'smallint', 'shortint',
    'longint', 'longword', 'uint64', 'nativeint', 'nativeuint', 'double', 'single', 'extended', 'real');
  { FPFIX25-10: a tree-sitter node handle; every helper takes it beside the source text it indexes }
  NODE_TYPES: array[0..1] of string = ('ttsnode', 'tsnode');
  STRING_TYPE = 'string';

{ The lower-case type of a 'name: type' group entry; '' when it has no colon. }
function ParamType(const AParam: string): string;
begin
  var Colon: Integer:= AParam.IndexOf(':');
  Result:= if Colon < 0 then '' else AParam.Substring(Colon + 1).Trim;
end;

{ FPFIX25-10: True when the group is a shape no record would fix: exactly three parameters of one numeric type, or a
  tree-sitter node handle travelling with the source text it indexes. }
function ScalarOrNodeShape(const AGroup: TParamGroup): Boolean;
begin
  var HasNode: Boolean:= False;
  var HasText: Boolean:= False;
  var SameNumeric: Boolean:= Length(AGroup.Params) = PARAM_GROUP_MIN_PARAMS;
  var First: string:= ParamType(AGroup.Params[0]);
  for var P in AGroup.Params do
  begin
    var T: string:= ParamType(P);
    if MatchText(T, NODE_TYPES) then HasNode:= True;
    if T = STRING_TYPE then HasText:= True;
    if (T <> First) or not MatchText(T, NUMERIC_TYPES) then SameNumeric:= False;
  end;
  Result:= SameNumeric or (HasNode and HasText);
end;

{ True when a project interface named in the heritage of AOwner declares a member named AName. }
function InterfaceDeclares(const AStore: ISymbolStore; const AOwner: TSymbol; const AName: string): Boolean;
begin
  Result:= False;
  for var Entry in AOwner.Heritage.Split([',']) do
  begin
    var Leaf: string:= Entry.Trim;
    var Lt: Integer:= Leaf.IndexOf('<');
    if Lt > 0 then Leaf:= Leaf.Substring(0, Lt);
    if Leaf.LastDelimiter('.') >= 0 then Leaf:= Leaf.Substring(Leaf.LastDelimiter('.') + 1);
    if Leaf = '' then Continue;
    for var Intf in NamedInReach(AStore, AOwner.FileId, Leaf) do
      if (Intf.Kind = skInterface) and (AStore.FindChildSymbolByName(Intf.Id, AName).Id > 0) then Exit(True);
  end;
end;

{ True when the routine at ASite has a parameter list a contract fixes: an override, an event handler (a Sender
  parameter), an interface method, or a
  method of a class that implements a project interface declaring the same name. Unknown sites answer False. }
function ContractMandated(const AStore: ISymbolStore; const ASite: TMetricSite): Boolean;
begin
  Result:= False;
  for var Sym in AStore.FindSymbolsByQualifiedName(ASite.Name) do
  begin
    if Sym.Kind not in [skMethod, skFunction, skProcedure] then Continue;
    if Sym.Directives.Contains(OVERRIDE_DIRECTIVE) then Exit(True);
    { an event handler: the event type mandates the list even where handlers' Sender types differ, so the group's
      shared parameters need not include Sender }
    if AStore.FindChildSymbolByName(Sym.Id, SENDER_NAME).Kind = skParam then Exit(True);
    if Sym.ParentId <= 0 then Continue;
    var Owner: TSymbol:= AStore.GetSymbolById(Sym.ParentId);
    if Owner.Kind = skInterface then Exit(True);
    if (Owner.Kind = skClass) and InterfaceDeclares(AStore, Owner, Sym.Name) then Exit(True);
  end;
end;

{ The routine symbol a metrics site names; Id 0 when the index has none. }
function SiteSymbol(const AStore: ISymbolStore; const ASite: TMetricSite): TSymbol;
begin
  Result:= Default(TSymbol);
  for var Sym in AStore.FindSymbolsByQualifiedName(ASite.Name) do
    if Sym.Kind in [skMethod, skFunction, skProcedure, skConstructor] then Exit(Sym);
end;

{ True when ASym is a thin wrapper of the group: a body of at most THIN_WRAPPER_MAX_LINES lines with a resolved call
  to another routine of the group (AGroupIds) -- `BenchTransfer -> BenchTransferEx -> BenchTransferFlat` forward the
  same parameters layer by layer; the clump is one routine's signature, not data travelling through three. }
function ThinForwarder(const AStore: ISymbolStore; const ASym: TSymbol; AGroupIds: TDictionary<Int64, Boolean>): Boolean;
begin
  Result:= False;
  if ASym.Id <= 0 then Exit;
  var Lines: Integer:= if ASym.ImplStartLine > 0 then ASym.ImplEndLine - ASym.ImplStartLine + 1
                       else ASym.EndLine - ASym.StartLine + 1;
  if (Lines <= 0) or (Lines > THIN_WRAPPER_MAX_LINES) then Exit;
  for var Edge in AStore.GetCallEdgesFromSymbol(ASym.Id) do
    if (Edge.TargetSymbolId <> ASym.Id) and AGroupIds.ContainsKey(Edge.TargetSymbolId) then Exit(True);
end;

{ Group.Routines without the contract-mandated ones and without the thin forwarders; nil when the event-handler
  signature is the group, or when fewer than PARAM_GROUP_MIN_ROUTINES differently named routines remain. }
function FreeCarriers(const AStore: ISymbolStore; const AGroup: TParamGroup): TArray<TMetricSite>;
begin
  Result:= nil;
  if (Length(AGroup.Params) > 0) and ScalarOrNodeShape(AGroup) then Exit;
  for var P in AGroup.Params do
    if P.StartsWith(SENDER_PARAM) then Exit;
  var Syms: TArray<TSymbol>:= nil;
  var Ids: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  var Names: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var Site in AGroup.Routines do
    begin
      var Sym: TSymbol:= SiteSymbol(AStore, Site);
      Syms:= Syms + [Sym];
      if Sym.Id > 0 then Ids.AddOrSetValue(Sym.Id, True);
    end;
    for var I: Integer:= 0 to Length(AGroup.Routines) - 1 do
    begin
      var Site: TMetricSite:= AGroup.Routines[I];
      if ContractMandated(AStore, Site) or ThinForwarder(AStore, Syms[I], Ids) then Continue;
      Result:= Result + [Site];
      Names.AddOrSetValue(LowerCase(Site.Name.Substring(Site.Name.LastDelimiter('.') + 1)), True);
    end;
    if Names.Count < PARAM_GROUP_MIN_ROUTINES then Result:= nil;
  finally
    Names.Free;
    Ids.Free;
  end;
end;

function CollectDataClump(const AStore: ISymbolStore): TArray<TLintFinding>;
var
  Report: TMetricsReport;
  Findings: TList<TLintFinding>;
  Names: TArray<string>;
  Fd: TLintFinding;
  Sites: TArray<TMetricSite>;
  Anchors: THashSet<string>;
begin
  Result:= nil;
  if (AStore = nil) or (AStore.DbPath = '') or not TFile.Exists(AStore.DbPath) then Exit;
  try
    Report:= LoadMetrics(AStore.DbPath, DefaultMetricsOptions);
  except  // dl:ok try-except-swallowed@0ba3 -- REVIEWED 2026-12-01 Q2RULES: an index the metrics reader cannot open (old schema) must give no findings, not abort the lint run
    on EMetricsError do Exit;
  end;
  Findings:= TList<TLintFinding>.Create;
  Anchors:= THashSet<string>.Create;
  try
    for var Group in Report.ParamGroups do
    begin
      Sites:= FreeCarriers(AStore, Group);
      if Length(Sites) = 0 then Continue;
      { one finding per anchor routine NAME: groups arrive most-routines-first; overloads of one routine, and a routine with
        4+ shared parameters (several 3-parameter groups), would each anchor a finding of their own }
      if not Anchors.Add(LowerCase(Sites[0].FilePath + ':' + Sites[0].Name)) then Continue;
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
    Anchors.Free;
    Findings.Free;
  end;
end;

end.
