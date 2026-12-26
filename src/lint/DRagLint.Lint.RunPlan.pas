unit DRagLint.Lint.RunPlan;

/// <summary>2.9: what a narrowed lint-all (--rule a,b) has to compute. The run's filter decides which rules are reported;
/// this unit turns it into the answer the checkers ask, so that a checker leaves out every pass no listed rule reads.</summary>

interface

uses
  System.SysUtils;

const
  /// <summary>Number of per-file checks lint-all times.</summary>
  SCAN_CHECKS = 38;
  /// <summary>The per-file checks as --timings names them, in the order they run.</summary>
  SCAN_LABELS: array[0..SCAN_CHECKS - 1] of string = (
    'query rules', 'unused locals', 'syntax errors', 'unbalanced begin/end',
    'raise in finally', 'code after exit', 'control flow in finally', 'missing inherited',
    'routine size', 'type checks', 'FireDAC SQL call', 'unprotected free',
    'use after free', 'user interface in a thread', 'global form variables', 'mutable global variables',
    'query and modifier', 'ShellExecute', 'path traversal', 'hardcoded path', 'loop runs at most once',
    'Format calls', 'swallowed exceptions', 'open data sets', 'critical sections',
    'exit points', 'cyclomatic complexity', 'cognitive complexity',
    'virtual call in constructor', 'flow checks',
    'names hidden by with', 'scoped enum values',
    'missing units in uses', 'enum ordinal casts', 'naming',
    'dead code',
    'control flow, expressions and others', 'rule groups');

/// <summary>The keep answer of a narrowed run: a rule must be listed and survive the run's filter.</summary>
/// <param name="ARules">The --rule of the run: one id or a comma list without blanks; '' leaves AKept as it is.</param>
/// <param name="AKept">The run's filter: configuration, defaults, markers.</param>
/// <returns>The combined answer. Each rule is asked once and then answered from memory.</returns>
/// <remarks>Thread-safe as far as AKept is. A run notice (IsNoticeRule) counts as listed: it reports on the run, not on a rule.
/// A list that names one leaves AKept as it is: only rules that run can go over their budget.
/// AKept must give the same answer for the whole run.</remarks>
function NarrowedKeep(const ARules: string; const AKept: TFunc<string, Boolean>): TFunc<string, Boolean>;

/// <summary>Does the --rule of the run name a run notice, such as rule-skipped-budget?</summary>
/// <param name="ARules">A comma list of rule ids, one id, or ''.</param>
/// <returns>True when one of them is a notice (IsNoticeRule). Such a run is not narrowed: only rules that run can go over
/// their time budget.</returns>
function NamesNotice(const ARules: string): Boolean;

/// <summary>Are all rules of a list kept by the filter?</summary>
/// <param name="ARules">A comma list of rule ids, or one id.</param>
/// <param name="AKept">The filter.</param>
/// <returns>False for '' or when one of them is dropped.</returns>
/// <remarks>Used to leave out the search for review markers: a marker can only keep a rule that the filter drops.</remarks>
function AllKept(const ARules: string; const AKept: TFunc<string, Boolean>): Boolean;

implementation

uses
  System.Generics.Collections,
  System.SyncObjs,
  DRagLint.Core.Notices;

type
  { The answers so far; freed with the last reference to the predicate. }
  IKeepMemo = interface
    ['{7B0B8B0B-6F0E-4B55-9C41-0C6B2B1F9E29}']
    function Answer(const ARuleId: string; const AAsk: TFunc<string, Boolean>): Boolean;
  end;

  TKeepMemo = class(TInterfacedObject, IKeepMemo)
  strict private
    FLock : TCriticalSection;
    FKnown: TDictionary<string, Boolean>;
  public
    constructor Create;
    destructor Destroy; override;
    function Answer(const ARuleId: string; const AAsk: TFunc<string, Boolean>): Boolean;
  end;

constructor TKeepMemo.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FKnown:= TDictionary<string, Boolean>.Create;
end;

destructor TKeepMemo.Destroy;
begin
  FKnown.Free;
  FLock.Free;
  inherited;
end;

function TKeepMemo.Answer(const ARuleId: string; const AAsk: TFunc<string, Boolean>): Boolean;
begin
  FLock.Enter;
  try
    if FKnown.TryGetValue(ARuleId, Result) then Exit;
    Result:= AAsk(ARuleId);
    FKnown.Add(ARuleId, Result);
  finally
    FLock.Leave;
  end;
end;

{ Is ARuleId one of ARules (case-insensitive, whole ids only)? '' lists every rule. }
function RuleListed(const ARules, ARuleId: string): Boolean;
begin
  if ARules = '' then Exit(True);
  if not ARules.Contains(',') then Exit(SameText(ARules, ARuleId));
  Result:= (',' + LowerCase(ARules) + ',').Contains(',' + LowerCase(ARuleId) + ',');
end;

function NamesNotice(const ARules: string): Boolean;
begin
  for var Id: string in ARules.Split([',']) do
    if IsNoticeRule(Id) then Exit(True);
  Result:= False;
end;

function NarrowedKeep(const ARules: string; const AKept: TFunc<string, Boolean>): TFunc<string, Boolean>;
begin
  Result:= AKept;
  if NamesNotice(ARules) then Exit;
  var Rules: string:= ARules;
  var Kept : TFunc<string, Boolean>:= AKept;
  var Memo : IKeepMemo:= TKeepMemo.Create;
  var Ask  : TFunc<string, Boolean>:=
    function(AId: string): Boolean
    begin
      Result:= (RuleListed(Rules, AId) or IsNoticeRule(AId)) and Kept(AId);
    end;
  Result:=
    function(AId: string): Boolean
    begin
      Result:= Memo.Answer(AId, Ask);
    end;
end;

function AllKept(const ARules: string; const AKept: TFunc<string, Boolean>): Boolean;
begin
  if ARules = '' then Exit(False);
  for var Id: string in ARules.Split([',']) do
    if not AKept(Id) then Exit(False);
  Result:= True;
end;

end.