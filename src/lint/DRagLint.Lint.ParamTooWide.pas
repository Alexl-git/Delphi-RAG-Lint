unit DRagLint.Lint.ParamTooWide;

{ The `parameter-type-too-wide` project rule (1.46 lane t4, E-PARAM-TOO-WIDE). ON since 1.52 (lane PTW, ruling B7), a warning; the autofix is DRagLint.Fix.V152.PTW.

  A class-typed parameter whose routine only ever uses members that an ancestor of the declared
  type already declares could take that ancestor: the signature promises more than the body needs
  and callers are tied to the wider type. The proof is the one `narrow-param --all --plan` already
  makes (DRagLint.Refactor.NarrowParam.PlanNarrowParams): every use is `p.m` read or called or a
  nil test, each m has a first declaring class in the chain, the routine is not virtual,
  overloaded, published, an interface's method or taken as a value, and so on. This rule reports
  exactly the plan's FIXES, one finding per parameter, anchored at the routine's declaration; the
  refusals are not findings. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>The rule id, as `rules --json`, `--rule` and dl:ok markers spell it.</summary>
  PARAM_TOO_WIDE_RULE = 'parameter-type-too-wide';

/// <summary>Runs the rule over a project index.</summary>
/// <param name="AStore">The project index (a SQLite store); nil yields no findings.</param>
/// <param name="ALibraryStore">The platform library index, or nil. Without it an ancestor or
/// member the project does not declare is unproved, so the rule stays silent there.</param>
/// <param name="AOnlyFileId">0 (lint-all): every routine of the index. &gt; 0 (lint &lt;file&gt;): only the routines
/// declared in that file -- the only findings that verb keeps; each routine is decided on its own, so the
/// file's findings are the same either way (PERF3.1: 30-44 s -> the file's own share on ORM3).</param>
/// <returns>One 'parameter-type-too-wide' warning per parameter `narrow-param` can prove narrowable,
/// anchored at the routine's declaration line; the message names the parameter, its type and the
/// narrower type (and the unit that would join the uses clause).</returns>
/// <remarks>
/// Not thread-safe. Reads the source files of the routines it examines (the planner masks
/// comments and strings); writes nothing. Cost is the planner's: a full routine scan plus one
/// file read per examined routine, so it is OptedIn-gated (lint-all / lint-project opt it in by default since 1.52; `lint <file>` only with --rule).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas)</para>
/// <para>Calls: Default, DRagLint.Refactor.NarrowParam.PlanNarrowParams, System.SysUtils.Format/2, System.SysUtils.GetEnvironmentVariable, Writeln</para>
/// <seealso cref="DRagLint.Refactor.NarrowParam.PlanNarrowParams"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollectParamTooWide(const AStore, ALibraryStore: ISymbolStore; AOnlyFileId: Int64 = 0): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , DRagLint.Refactor.NarrowParam
  ;

function CollectParamTooWide(const AStore, ALibraryStore: ISymbolStore; AOnlyFileId: Int64): TArray<TLintFinding>;
begin
  Result:= nil;
  if AStore = nil then Exit;
  var Opts:= Default(TNarrowParamOptions);
  Opts.All:= True;
  Opts.FixesOnly:= True;
  Opts.OnlyFileId:= AOnlyFileId;
  var Libs: TArray<ISymbolStore>:= nil;
  if ALibraryStore <> nil then Libs:= [ALibraryStore];
  var Plan:= PlanNarrowParams(AStore, Libs, Opts);
  if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then
    Writeln(ErrOutput, Format('    %s: %d routine(s) planned', [PARAM_TOO_WIDE_RULE, Plan.Routines]));
  SetLength(Result, Length(Plan.Fixes));
  for var I:= 0 to High(Plan.Fixes) do
  begin
    var S:= Plan.Fixes[I];
    var F:= Default(TLintFinding);
    F.RuleId   := PARAM_TOO_WIDE_RULE;
    F.Severity := 'warning';
    F.FilePath := S.FilePath;
    F.StartLine:= S.Line;
    F.EndLine  := S.Line;
    F.StartCol := 1;
    F.EndCol   := 1;
    F.Message  := Format('Parameter %s of %s is declared %s but only members of %s are used -- '
      + 'declare it %s%s so callers are not tied to the wider type.',
      [S.Param, S.Routine, S.FromType, S.ToType, S.ToType,
       (if S.AddUses <> '' then ' (add ' + S.AddUses + ' to uses)' else '')]);
    Result[I]:= F;
  end;
end;

end.
