unit DLT.T220psfhelp.ExeStartHintGuard;

/// <summary>Twin of run_exe_start_hint_guard.ps1: pins the no-DLL start hint of the PowerShell guard helpers (tests\autotest\exe-hint.ps1 via g8-common.ps1).</summary>
/// <remarks>Runner checks -> tests, 1:1: one per listed guard, each retired with frozen parity labels
/// (tests\dltester\parity\labels\autotest__GUARD.labels), plus the negative control of the helper (owner ruling 2026-12-21,
/// PWSH-SPAWN-ALLOWED.txt: the helper stays PowerShell while a script loads it). The last guard that still ran, run_busy_beat_guard, was
/// retired in 2.6 (PS26-04B), so the two checks that needed a live runner (an engine copy with no DLL beside it is named by its loader
/// status; at least one listed guard still runs) are the Delphi counterpart now: DLT.Hyg.Shards ChildThatNeverStartedSaysWhy
/// proves it for every twin at once (PARITY.tsv). Category t220psfhelp.</remarks>
interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_exe_start_hint_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t220psfhelp')]
  TDLT220psfhelpExeStartHintGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole guard once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure ExeStartHintCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T220psfhelp.Common;

const
  GUARDS: array[0..51] of string = ('run_find_callers_callback_reach', 'run_generate_test_stub_guard', 'run_hover_bundle_guard',
    'run_lint_project_scope_active_config_guard', 'run_query_callers_shared_guard', 'run_text_query_adhoc_db',
    'run_resolution_kind', 'run_lsp_full_rules_guard', 'run_schema', 'run_lsp_remove_unused_imports_code_action_guard',
    'run_lintall_json_stdout_clean', 'run_json_stdout_parses_on_stale_index', 'run_lsp_missing_uses_code_action_guard',
    'run_busy_beat_guard', 'run_config_defaults_source_named', 'run_config_rule_key_scope',
    'run_context_type_surface', 'run_convert_apply_backup_set', 'run_dpr_uses_ignores_comments',
    'run_enum_bare_read_scoped', 'run_enum_read_inside_with', 'run_enum_scoped_decline',
    'run_exception_class_naming', 'run_exception_unit_writer', 'run_implicit_self_inherited_cross_unit',
    'run_index_halfread_guard', 'run_lint_duplicate_global_decl', 'run_lint_global_only_uses_edge',
    'run_lint_rule_narrows_checkers', 'run_lint_uses_global_census', 'run_lint_walk_scope_guard',
    'run_lintall_infers_project_for_unit_not_in_dpr', 'run_lintall_rule_enables', 'run_lsp_c15_server_fixes_guard',
    'run_lsp_c9_preprocess_guard', 'run_lsp_loose_open_scaling_guard', 'run_lsp_semantic_tokens_guard',
    'run_lsp_semantic_tokens_lone_cr_guard', 'run_menu_drift_app', 'run_menu_tree_dxbar',
    'run_menu_tree_guard', 'run_menu_tree_tests', 'run_ownroots_default_note',
    'run_repo_ownroots_tracked', 'run_serve_multidb_warning_guard', 'run_unit_missing_from_uses',
    'run_unit_usage_degrades', 'run_unused_unit_enum_values', 'run_unused_unit_helpers',
    'run_usages_field_access', 'run_wiki_blocks', 'run_with_hiding_rule');
  SUFFIX_RETIRED = ' is retired with frozen labels, not lost';
  ID_NEG = 'helper: ordinary exit code gives no hint (negative control)';

function CheckId(const pGuard: string): string;
begin
  Result:= pGuard + SUFFIX_RETIRED;
end;

function CheckIds: TArray<string>;
begin
  Result:= nil;
  for var G: string in GUARDS do
    Result:= Result + [CheckId(G)];
  Result:= Result + [ID_NEG];
end;

procedure TDLT220psfhelpExeStartHintGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  for var G: string in GUARDS do
    FRec.Add(CheckId(G), not TFile.Exists(TDLPaths.Repo('tests\autotest\' + G + '.ps1')) and TFile.Exists(TDLPaths.Repo('tests\dltester\parity\labels\autotest__' + G + '.labels')),
      'the runner is back, or it has no parity labels');
  var N: TDLProcResult:= PsfRunCommand('. ' + PsfQ(TDLPaths.Repo('tests\autotest\g8-common.ps1')) + '; "HINT=[$(Get-ExeStartFailureHint 1)]"');
  FRec.Add(ID_NEG, N.Both.Contains('HINT=[]'), N.Both);
end;

procedure TDLT220psfhelpExeStartHintGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psfhelpExeStartHintGuardTest.ExeStartHintCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('ExeStartHintCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT220psfhelpExeStartHintGuardTest);

end.
