unit DLT.T4gs3.DocsSyncGuard;

/// <summary>Twin of run_docs_sync_guard.ps1: the documented CLI surface (--help, README.md, docs\AI-USAGE.md, INSTALL,
/// docs\wiki, the schema docs) against the real one (the CLI dispatch chain and ParseArgs, the verbs' own flag tables,
/// the rule catalog, the IDE plugin's menu captions, the repo verbs' CommandLineValue flags), checks 1 to 11.</summary>
/// <remarks>Same 133 checks as the runner (one test per Check line). Check names that embed a live count in the
/// runner ('F5 README.md names EVERY flag in --help (374 flag(s))') drop the count from the test id; the count is in
/// the detail. Built on the Delphi ports of lib\DocsSurfaceHarvest.ps1 (DLT.T4gs3.DocsHarvest) and
/// lib\CliFlagVerbMap.ps1 (DLT.T4gs3.FlagVerbMap). The engine is SPAWNED (DLTESTER_ENGINE_EXE) for --help,
/// `rules --json`, the verb probes and each self-parsing verb's own --help; the probes run in a TDLTemp test dir.
/// Read-only on the tree: no doc is written. Category t4gs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_docs_sync_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4gs3')]
  TDLT4gs3DocsSyncGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1DocsSyncGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.Generics.Defaults,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
  DLT.T4gs3.FlagVerbMap,
  DLT.T4gs3.DocsHarvest;

const
  CRLF = #13#10;
  LF = #10;
  FLAG_RX = '--[A-Za-z][A-Za-z0-9-]*';
  PROSE_RX = '--[A-Za-z](?:[A-Za-z0-9-]*[A-Za-z0-9])?(?![A-Za-z0-9-])';
  ID_F3_BATTERY = 'CONTROL F3s the flags of tests\battery.bat are exempt, a flag behind its span or comment mark is not';
  BATTERY_SPAN_RX = 'tests\\battery\.bat[^`#\r\n]*';
  SWITCH_LINE_RX = '(?m)^(?:\|\s*)?`drag-lint-switch[^`\r\n]*`';
  SWITCH_EXE_FLAG_RX = '--(?:vscode|status|on|off|template)(?![A-Za-z0-9-])';
  SWITCH_START_RX = '(?m)^(?:\|\s*)?`drag-lint-switch[^`\r\n]*`[^\r\n]*';
  PROBE_TIMEOUT_MS = 60000;
  MIN_VERBS = 20;
  MIN_FLAGS = 100;
  MIN_PROSE_FLAGS = 50;
  MIN_VERB_LINES = 50;
  MIN_CAPTIONS = 40;
  MIN_QUESTIONS = 10;
  MIN_DOCS = 3;
  MIN_HARVEST = 5;
  MIN_SUBS = 20;
  MIN_PROMOTED = 20;
  MAX_PROMOTED = 100; { 2.4 INT24: the real surface reached 81 promoted flags; the bound catches a broken harvest, not growth }
  PROMOTE_AT = 5;
  DUP_JACCARD = 0.85;
  WRONG_VERSION = '999';
  REPO_EXEMPT_VERBS = 6;
  GUID_TOKEN_LEN = 8;
  LF_BYTE = 10;
  MAX_ASCII = 127;
  MIN_REPO_VERBS = 4;
  PLANTED_ORM_VERBS = 6;
  NEVER_PROBE: TArray<string> = ['index', 'serve', 'lsp'];
  LIVE_IN_SHARED_FOLDER: TArray<string> = ['library-Win32', 'library-Win64', 'library-Win32-D13', 'library-Win64-D13'];
  ABSENCE_CLAIMS: TArray<string> = ['not\s+listed\s+in\b[^.]{0,40}--help', '\bis\s+not\s+in\s+`?--help',
    'no\s+CLI\s+equivalent', 'not\s+a\s+documented\s+CLI\s+entry\s+point', '\bundocumented\s+(?:verb|flag|command|switch)\b'];
  // $FlagUndocumentedOnPurpose of the runner.

type
  TSelfParsing = record
    Verb: string;
    Rel: string;
    ConstName: string;
    TypeName: string;
    MinCount: Integer;
  end;

const
  SELF_PARSING: array[0..36] of TSelfParsing = (
    (Verb: 'run-order'; Rel: 'src\cli\DRagLint.CLI.RunOrder.pas'; ConstName: 'RUN_ORDER_FLAG_NAMES'; TypeName: 'TRunOrderFlag'; MinCount: 8),
    (Verb: 'routine-history'; Rel: 'src\cli\DRagLint.CLI.RoutineHistory.pas'; ConstName: 'ROUTINE_HISTORY_FLAG_NAMES'; TypeName: 'TRoutineHistoryFlag'; MinCount: 7),
    (Verb: 'ask'; Rel: 'src\charts\DRagLint.Charts.AskVerb.pas'; ConstName: 'FLAG_NAMES'; TypeName: 'TAskFlag'; MinCount: 20),
    (Verb: 'protocol'; Rel: 'src\core\DRagLint.Core.ProtocolReg.pas'; ConstName: 'PROTOCOL_FLAG_NAMES'; TypeName: 'TProtocolFlag'; MinCount: 4),
    (Verb: 'mcp-config'; Rel: 'src\mcp\DRagLint.MCP.ClientConfig.pas'; ConstName: 'MCP_CONFIG_FLAG_NAMES'; TypeName: 'TMcpConfigFlag'; MinCount: 12),
    (Verb: 'syntax-count'; Rel: 'src\query\DRagLint.Query.SyntaxCountVerb.pas'; ConstName: 'SYNTAX_COUNT_FLAG_NAMES'; TypeName: 'TSyntaxCountFlag'; MinCount: 6),
    (Verb: 'uses-recover'; Rel: 'src\cli\DRagLint.CLI.UsesRecover.pas'; ConstName: 'USES_RECOVER_FLAG_NAMES'; TypeName: 'TUsesRecoverFlag'; MinCount: 6),
    (Verb: 'metrics'; Rel: 'src\cli\DRagLint.CLI.Metrics.pas'; ConstName: 'METRICS_FLAG_NAMES'; TypeName: 'TMetricsFlag'; MinCount: 6),
    (Verb: 'sbom'; Rel: 'src\cli\DRagLint.CLI.Sbom.pas'; ConstName: 'SBOM_FLAG_NAMES'; TypeName: 'TSbomFlag'; MinCount: 6),
    (Verb: 'map-report'; Rel: 'src\cli\DRagLint.CLI.MapReport.pas'; ConstName: 'MAP_REPORT_FLAG_NAMES'; TypeName: 'TMapReportFlag'; MinCount: 4),
    (Verb: 'component-report'; Rel: 'src\cli\DRagLint.CLI.ComponentReport.pas'; ConstName: 'COMPONENT_REPORT_FLAG_NAMES'; TypeName: 'TComponentReportFlag'; MinCount: 12),
    (Verb: 'font-report'; Rel: 'src\cli\DRagLint.CLI.FontReport.pas'; ConstName: 'FONT_REPORT_FLAG_NAMES'; TypeName: 'TFontReportFlag'; MinCount: 6),
    (Verb: 'export-texts'; Rel: 'src\cli\DRagLint.CLI.ExportTexts.pas'; ConstName: 'EXPORT_TEXTS_FLAG_NAMES'; TypeName: 'TExportTextsFlag'; MinCount: 6),
    (Verb: 'import-texts'; Rel: 'src\cli\DRagLint.CLI.ImportTexts.pas'; ConstName: 'IMPORT_TEXTS_FLAG_NAMES'; TypeName: 'TImportTextsFlag'; MinCount: 9),
    (Verb: 'check-texts'; Rel: 'src\cli\DRagLint.CLI.ImportTexts.pas'; ConstName: 'CHECK_TEXTS_FLAG_NAMES'; TypeName: 'TCheckTextsFlag'; MinCount: 3),
    (Verb: 'codemap'; Rel: 'src\cli\DRagLint.CLI.CodeMap.pas'; ConstName: 'CODE_MAP_FLAG_NAMES'; TypeName: 'TCodeMapFlag'; MinCount: 10),
    (Verb: 'form-check'; Rel: 'src\cli\DRagLint.CLI.FormCheck.pas'; ConstName: 'FORM_CHECK_FLAG_NAMES'; TypeName: 'TFormCheckFlag'; MinCount: 6),
    (Verb: 'format-method'; Rel: 'src\cli\DRagLint.CLI.FormatMethod.pas'; ConstName: 'FORMAT_METHOD_FLAG_NAMES'; TypeName: 'TFormatMethodFlag'; MinCount: 12),
    (Verb: 'undo-change'; Rel: 'src\cli\DRagLint.CLI.UndoChange.pas'; ConstName: 'UNDO_CHANGE_FLAG_NAMES'; TypeName: 'TUndoChangeFlag'; MinCount: 4),
    (Verb: 'form-colours'; Rel: 'src\cli\DRagLint.CLI.FormColours.pas'; ConstName: 'FORM_COLOURS_FLAG_NAMES'; TypeName: 'TFormColoursFlag'; MinCount: 11),
    (Verb: 'form-realign'; Rel: 'src\cli\DRagLint.CLI.FormRealign.pas'; ConstName: 'FORM_REALIGN_FLAG_NAMES'; TypeName: 'TFormRealignFlag'; MinCount: 11),
    (Verb: 'form-remove-container'; Rel: 'src\cli\DRagLint.CLI.FormRemoveContainer.pas'; ConstName: 'FORM_REMOVE_CONTAINER_FLAG_NAMES'; TypeName: 'TFormRemoveContainerFlag'; MinCount: 11),
    (Verb: 'font-replace'; Rel: 'src\cli\DRagLint.CLI.FontReplace.pas'; ConstName: 'FONT_REPLACE_FLAG_NAMES'; TypeName: 'TFontReplaceFlag'; MinCount: 12),
    (Verb: 'happens-before'; Rel: 'src\cli\DRagLint.CLI.HappensBefore.pas'; ConstName: 'HAPPENS_BEFORE_FLAG_NAMES'; TypeName: 'THappensBeforeFlag'; MinCount: 6),
    (Verb: 'site'; Rel: 'src\cli\DRagLint.CLI.Site.pas'; ConstName: 'SITE_FLAG_NAMES'; TypeName: 'TSiteFlag'; MinCount: 5),
    (Verb: 'explorer'; Rel: 'src\cli\DRagLint.CLI.Explorer.pas'; ConstName: 'EXPLORER_FLAG_NAMES'; TypeName: 'TExplorerFlag'; MinCount: 5),
    (Verb: 'team-site'; Rel: 'src\cli\DRagLint.CLI.TeamSite.pas'; ConstName: 'TEAM_SITE_FLAG_NAMES'; TypeName: 'TTeamSiteFlag'; MinCount: 4),
    (Verb: 'data'; Rel: 'src\cli\DRagLint.CLI.Data.pas'; ConstName: 'DATA_FLAG_NAMES'; TypeName: 'TPmDataFlag'; MinCount: 10),
    // v210 INT21g: the four 2.1 self-parsing verbs the PS guard already reads (communities G01, import-tests / tests N20, coverage N24).
    // TypeName is a regex fragment: the tests tables are indexed 0..N, and TESTS_FLAG_NAMES must not match inside IMPORT_TESTS_FLAG_NAMES.
    (Verb: 'communities'; Rel: 'src\cli\DRagLint.CLI.Communities.pas'; ConstName: 'COMMUNITY_FLAG_NAMES'; TypeName: 'TCommunityFlag'; MinCount: 5),
    (Verb: 'import-tests'; Rel: 'src\cli\DRagLint.CLI.Tests.pas'; ConstName: 'IMPORT_TESTS_FLAG_NAMES'; TypeName: '[^\]]*'; MinCount: 4),
    (Verb: 'tests'; Rel: 'src\cli\DRagLint.CLI.Tests.pas'; ConstName: '(?<![A-Z_])TESTS_FLAG_NAMES'; TypeName: '[^\]]*'; MinCount: 6),
    (Verb: 'coverage'; Rel: 'src\cli\DRagLint.CLI.CoverageVerb.pas'; ConstName: 'VERB_FLAG_NAMES'; TypeName: 'TCoverageVerbFlag'; MinCount: 5),
    (Verb: 'doc-coverage'; Rel: 'src\cli\DRagLint.CLI.DocCoverage.pas'; ConstName: 'DOC_COVERAGE_FLAG_NAMES'; TypeName: 'TDocCoverageFlag'; MinCount: 10),
    (Verb: 'code-list'; Rel: 'src\cli\DRagLint.CLI.CodeList.pas'; ConstName: 'CODE_LIST_FLAG_NAMES'; TypeName: 'TCodeListFlag'; MinCount: 7),
    (Verb: 'describe'; Rel: 'src\ai\DRagLint.Ai.Verbs.pas'; ConstName: 'DESCRIBE_FLAG_NAMES'; TypeName: '[^\]]*'; MinCount: 3),
    (Verb: 'ai-credential'; Rel: 'src\ai\DRagLint.Ai.Verbs.pas'; ConstName: 'AI_CREDENTIAL_FLAG_NAMES'; TypeName: '[^\]]*'; MinCount: 2),
    (Verb: 'datamodule'; Rel: 'src\cli\DRagLint.CLI.DataModule.pas'; ConstName: 'DM_FLAG_NAMES'; TypeName: 'TDmFlag'; MinCount: 8));

type
  TClaim = record
    N: string;
    Rx: string;
  end;

  TDupRow = record
    Key: string;
    Flags: TArray<string>;
  end;

  TRepoExempt = record
    Verb: string;
    Flags: TArray<string>;
  end;

function Claim(const pN, pRx: string): TClaim;
begin
  Result.N:= pN;
  Result.Rx:= pRx;
end;

function RepoVerbFlagExempt: TArray<TRepoExempt>;
begin
  SetLength(Result, REPO_EXEMPT_VERBS);
  Result[0].Verb:= 'gen-orm';
  Result[0].Flags:= ['--clean-uses', '--new-key-reply', '--list-delete', '--legacy-exit-codes', '--client-dir', '--fix-callers', '--include-edited', '--overwrite-edited', '--save-form', '--server-dir', '--tests-dir', '--timestamp-bind'];
  Result[1].Verb:= 'gen-dataservice';
  Result[1].Flags:= ['--clean-uses', '--legacy-exit-codes', '--fix-callers', '--include-edited', '--overwrite-edited', '--tests-dir'];
  Result[2].Verb:= 'update-orm';
  Result[2].Flags:= ['--fix-callers', '--include-edited', '--tests-dir'];
  Result[3].Verb:= 'upgrade-orm-headers';
  Result[3].Flags:= ['--clean-uses', '--new-key-reply', '--list-delete', '--legacy-exit-codes', '--client-dir', '--include-edited', '--library-db', '--overwrite-edited', '--save', '--save-form', '--server-dir', '--tests-dir', '--timestamp-bind'];
  Result[4].Verb:= 'adopt-regions';
  Result[4].Flags:= ['--clean-uses', '--new-key-reply', '--list-delete', '--legacy-exit-codes', '--db', '--fix-callers', '--library-db', '--overwrite-edited', '--save', '--save-form', '--tests-dir', '--timestamp-bind'];
  Result[5].Verb:= 'gen-orm-tests';
  Result[5].Flags:= ['--clean-uses', '--new-key-reply', '--list-delete', '--legacy-exit-codes', '--client-dir', '--code-dir', '--db', '--fix-callers', '--include-edited', '--library-db', '--no-manifest',
    '--overwrite-edited', '--run-dir', '--save', '--save-form', '--server-dir', '--timestamp-bind'];
end;

{ helpers that mirror PowerShell semantics }

var
  // DOCSYNCNAT24: $UndocumentedOnPurpose / $FlagUndocumentedOnPurpose of the runner. DATA, not constants: both sides read
  // tests\dltester\parity\docs-sync-exemptions.tsv (kind<TAB>key<TAB>reason), so the data has ONE source (the PS runner is retired).
  UNDOCUMENTED_ON_PURPOSE: TArray<string>;
  FLAG_UNDOCUMENTED_ON_PURPOSE: TArray<string>;

const
  CROSS_CUTTING_FLAGS: TArray<string> = ['--help', '--output-encoding'];

/// <summary>Keys of one kind (verb or flag) in the shared exemptions data file.</summary>
/// <param name="pFile">Path of docs-sync-exemptions.tsv.</param>
/// <param name="pKind">Row kind column: 'verb' or 'flag'.</param>
/// <returns>The key column of every row of that kind, in file order; empty when the file is missing.</returns>
function ExemptKeys(const pFile, pKind: string): TArray<string>;
begin
  var Keys: TList<string>:= TList<string>.Create;
  try
    if TFile.Exists(pFile) then
      for var Line: string in TFile.ReadAllLines(pFile) do
      begin
        if Line.StartsWith('#') then Continue;
        var Cols: TArray<string>:= Line.Split([#9], 3);
        if (Length(Cols) = 3) and (Cols[0] = pKind) then Keys.Add(Cols[1]);
      end;
    Result:= Keys.ToArray;
  finally
    Keys.Free;
  end;
end;

/// <summary>Loads both exemption tables; env DLT_DOCSSYNC_EXEMPT_FILE overrides the file (mutant controls).</summary>
procedure LoadExemptions(const pRepo: string);
begin
  var F: string:= GetEnvironmentVariable('DLT_DOCSSYNC_EXEMPT_FILE');
  if F = '' then F:= TPath.Combine(pRepo, 'tests\dltester\parity\docs-sync-exemptions.tsv');
  UNDOCUMENTED_ON_PURPOSE:= ExemptKeys(F, 'verb');
  FLAG_UNDOCUMENTED_ON_PURPOSE:= ExemptKeys(F, 'flag');
end;
function HasCI(const pList: array of string; const pItem: string): Boolean;
begin
  Result:= TT4gFlagVerbMap.HasCI(pList, pItem);
end;

/// Get-Content -Raw: UTF-8 unless a BOM says otherwise, BOM dropped.
function ReadDoc(const pPath: string): string;
begin
  var Bytes: TBytes:= TFile.ReadAllBytes(pPath);
  var Enc: TEncoding:= nil;
  var Pre: Integer:= TEncoding.GetBufferEncoding(Bytes, Enc, TEncoding.UTF8);
  Result:= Enc.GetString(Bytes, Pre, Length(Bytes) - Pre);
end;

/// Get-Content (lines): split on CRLF, LF or CR; no trailing empty element for a final newline.
function DocLines(const pText: string): TArray<string>;
begin
  var T: string:= StringReplace(StringReplace(pText, CRLF, LF, [rfReplaceAll]), #13, LF, [rfReplaceAll]);
  Result:= T.Split([LF]);
  if (Length(Result) > 0) and (Result[High(Result)] = '') and T.EndsWith(LF) then SetLength(Result, Length(Result) - 1);
end;

function FlagSet(const pText, pRx: string): TT4gStrSet;
begin
  Result:= TT4gStrSet.Create;
  for var M: TMatch in TRegEx.Matches(pText, pRx) do Result.Add(M.Value);
end;

function SetHasCI(pSet: TT4gStrSet; const pItem: string): Boolean;
begin
  Result:= HasCI(pSet.Sorted, pItem);
end;

function Joined(const pList: TList<string>): string;
begin
  Result:= string.Join(' ', pList.ToArray);
end;

function Guid8: string;
begin
  var G: TGUID;
  CreateGUID(G);
  Result:= GUIDToString(G).Replace('{', '').Replace('-', '').Substring(0, GUID_TOKEN_LEN).ToLowerInvariant;
end;

function MdFiles(const pDir: string): TArray<string>;
begin
  Result:= nil;
  if TDirectory.Exists(pDir) then Result:= TDirectory.GetFiles(pDir, '*.md');
end;

/// Doc-Names-Token of the runner.
function DocNamesToken(const pHay, pToken: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pHay, '(^|[^a-z-])' + TRegEx.Escape(pToken) + '([^a-z-]|$)', [roIgnoreCase]);
end;

/// Normalize-Q of the runner.
function NormalizeQ(const pS: string): string;
begin
  Result:= TRegEx.Replace(TRegEx.Replace(pS, '[`*]', '', [roIgnoreCase]), '[^A-Za-z0-9]+', ' ', [roIgnoreCase]).Trim.ToLowerInvariant;
end;

/// Get-DuplicateHelpLines of the runner.
function DuplicateHelpLines(const pHelp: string): TArray<string>;
begin
  var Rows: TList<TDupRow>:= TList<TDupRow>.Create;
  var Out: TList<string>:= TList<string>.Create;
  try
    var LineRx: TRegEx:= TRegEx.Create('^\s{2}drag-lint\s+([a-z][a-z0-9-]*)\s+(\S+)', [roIgnoreCase]);
    for var L: string in TT4gFlagVerbMap.SplitLines(pHelp) do
    begin
      var M: TMatch:= LineRx.Match(L);
      if not M.Success then Continue;
      var R: TDupRow;
      R.Key:= M.Groups[1].Value + ' ' + M.Groups[2].Value;
      var Fl: TList<string>:= TList<string>.Create;
      try
        for var FM: TMatch in TRegEx.Matches(L, '--[a-z][a-z0-9-]*') do Fl.Add(FM.Value);
        R.Flags:= TT4gFlagVerbMap.SortUniqueCI(Fl.ToArray);
      finally
        Fl.Free;
      end;
      Rows.Add(R);
    end;
    // Group-Object Key (case-insensitive, first-appearance order)
    var Done: TT4gStrSet:= TT4gStrSet.Create(True);
    try
      for var I0: Integer:= 0 to Rows.Count - 1 do
      begin
        if not Done.Add(Rows[I0].Key) then Continue;
        var G: TList<TDupRow>:= TList<TDupRow>.Create;
        try
          for var R: TDupRow in Rows do
            if SameText(R.Key, Rows[I0].Key) then G.Add(R);
          if G.Count < 2 then Continue;
          for var I: Integer:= 0 to G.Count - 1 do
            for var J: Integer:= I + 1 to G.Count - 1 do
            begin
              var Common: Integer:= 0;
              for var F: string in G[I].Flags do
                if HasCI(G[J].Flags, F) then Inc(Common);
              var Union: Integer:= Length(TT4gFlagVerbMap.SortUniqueCI(G[I].Flags + G[J].Flags));
              if (Union > 0) and ((Common / Union) >= DUP_JACCARD) then
              begin
                Out.Add(Rows[I0].Key);
                Break;
              end;
            end;
        finally
          G.Free;
        end;
      end;
    finally
      Done.Free;
    end;
    Result:= Out.ToArray;
  finally
    Out.Free;
    Rows.Free;
  end;
end;

/// Get-ProseFlagSet of the runner (the spans of drag-lint-switch and of tests\battery.bat dropped: both have flags of their own).
function ProseFlagSet(const pText: string): TT4gStrSet;
begin
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    var Last: Integer:= 1;
    for var M: TMatch in TRegEx.Matches(pText, SWITCH_START_RX) do
    begin
      SB.Append(Copy(pText, Last, M.Index - Last));
      SB.Append(TRegEx.Replace(M.Value, SWITCH_EXE_FLAG_RX, ''));
      Last:= M.Index + M.Length;
    end;
    SB.Append(Copy(pText, Last, MaxInt));
    Result:= FlagSet(TRegEx.Replace(TRegEx.Replace(SB.ToString, SWITCH_LINE_RX, ''), BATTERY_SPAN_RX, ''), PROSE_RX);
  finally
    SB.Free;
  end;
end;

/// Get-NonAsciiLines of the runner.
function NonAsciiLines(const pBytes: TBytes): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    var Line: Integer:= 1;
    var Hits: Integer:= 0;
    for var B: Byte in pBytes do
      if B = LF_BYTE then
      begin
        if Hits > 0 then L.Add(Format('line %d: %d byte(s)', [Line, Hits]));
        Inc(Line);
        Hits:= 0;
      end
      else if B > MAX_ASCII then Inc(Hits);
    if Hits > 0 then L.Add(Format('line %d: %d byte(s)', [Line, Hits]));
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function AliasNames(const pRepo: string): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    var P: string:= TPath.Combine(pRepo, 'features\flag-aliases.json');
    if TFile.Exists(P) then
    begin
      var Js: TJSONValue:= TJSONObject.ParseJSONValue(ReadDoc(P));
      try
        for var Row: TJSONValue in Js.GetValue<TJSONArray>('aliases') do
          for var A: TJSONValue in Row.GetValue<TJSONArray>('aliases') do L.Add(A.Value);
      finally
        Js.Free;
      end;
    end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function RunText(const pExe: string; const pArgs: array of string; const pDir: string = ''): string;
begin
  var R: TDLProcResult:= TDLProcess.Run(pExe, pArgs, pDir, PROBE_TIMEOUT_MS);
  Result:= R.StdOut + R.StdErr;
end;

procedure TDLT4gs3DocsSyncGuardTest.SetupFixture;  // dl:ok method-too-long@4381, cyclomatic-complexity@e903, cognitive-complexity@2163 -- REVIEWED 2026-12-23 LINTSWEEP24: DTEST4G: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the run state
begin
  FRec:= TC4Rec.Create;
  var Repo: string:= TDLPaths.RepoRoot;
  LoadExemptions(Repo);
  var Exe: string:= TDLPaths.EngineExe;
  var ExeOk: Boolean:= (Exe <> '') and TFile.Exists(Exe);
  FRec.Add('engine exe present', ExeOk, Exe);
  if not ExeOk then Exit;
  var ExeDir: string:= ExtractFileDir(Exe);
  var CompOk: Boolean:= (Length(TDirectory.GetFiles(ExeDir, 'tree-sitter*.dll')) > 0) and TFile.Exists(TPath.Combine(ExeDir, 'sqlite3.dll'));
  FRec.Add('engine companion DLLs beside -Exe', CompOk, ExeDir);
  if not CompOk then Exit;

  // ---------------- CHECK 1 -- every accepted verb is in --help
  var HelpText: string:= RunText(Exe, ['--help']);
  var HelpVerbs: TArray<string>:= TT4gDocsHarvest.HelpVerbList(HelpText);
  FRec.Add('--help verb list parsed', Length(HelpVerbs) > MIN_VERBS, Format('(%d verb(s))', [Length(HelpVerbs)]));
  var CliPas: string:= TPath.Combine(Repo, 'src\cli\DRagLint.CLI.pas');
  FRec.Add('CLI dispatch source present', TFile.Exists(CliPas), 'src\cli\DRagLint.CLI.pas');
  var CliSrc: string:= '';
  if TFile.Exists(CliPas) then CliSrc:= ReadDoc(CliPas);
  var DispL: TList<string>:= TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(CliSrc, 'Args\.Command\s*=\s*''([a-z][a-z0-9-]*)''') do DispL.Add(M.Groups[1].Value);
    var Dispatch: TArray<string>:= TT4gFlagVerbMap.SortUniqueCI(DispL.ToArray);
    FRec.Add('CLI dispatch table parsed', Length(Dispatch) > MIN_VERBS, Format('(%d verb(s) accepted)', [Length(Dispatch)]));
    var Missing: TList<string>:= TList<string>.Create;
    var Phantom: TList<string>:= TList<string>.Create;
    var StaleEx: TList<string>:= TList<string>.Create;
    var NowDoc: TList<string>:= TList<string>.Create;
    try
      for var V: string in Dispatch do
        if not HasCI(HelpVerbs, V) and not HasCI(UNDOCUMENTED_ON_PURPOSE, V) then Missing.Add(V);
      FRec.Add('every verb the CLI accepts is listed in --help', Missing.Count = 0, 'undocumented: ' + Joined(Missing));
      for var V: string in HelpVerbs do
        if not HasCI(Dispatch, V) then Phantom.Add(V);
      FRec.Add('every verb --help advertises is still dispatched', Phantom.Count = 0, 'phantom: ' + Joined(Phantom));
      for var V: string in UNDOCUMENTED_ON_PURPOSE do
      begin
        if not HasCI(Dispatch, V) then StaleEx.Add(V);
        if HasCI(HelpVerbs, V) then NowDoc.Add(V);
      end;
      FRec.Add('every $UndocumentedOnPurpose entry is still an accepted verb', StaleEx.Count = 0, 'stale: ' + Joined(StaleEx));
      FRec.Add('no $UndocumentedOnPurpose entry has since been documented', NowDoc.Count = 0, 'now in --help, drop the entry: ' + Joined(NowDoc));
    finally
      NowDoc.Free;
      StaleEx.Free;
      Phantom.Free;
      Missing.Free;
    end;

    // --- 1c2: no verb is described twice
    var CtlDup: TArray<string>:= DuplicateHelpLines(
      '  drag-lint cycles --db <f> [--edges] [--causes] [--hub] [--plan] [--apply] [--fix] [--format]' + LF +
      '  drag-lint cycles --db <f> [--edges] [--causes] [--hub] [--plan] [--apply] [--fix] [--format] [--ctor-wide]' + LF +
      '  drag-lint index --all [--only <s>]' + LF + '  drag-lint index --all [--rebuild] [--force]');
    FRec.Add('CONTROL D1 a planted near-duplicate verb line is flagged (and only it)',
      (Length(CtlDup) = 1) and SameText(CtlDup[0], 'cycles --db'), '(' + string.Join('; ', CtlDup) + ')');
    var DupLines: TArray<string>:= TT4gFlagVerbMap.SortUniqueCI(DuplicateHelpLines(HelpText));
    FRec.Add('no verb has two near-identical --help lines', Length(DupLines) = 0, 'duplicated: ' + string.Join(' | ', DupLines));
    // $DuplicateHelpOnPurpose is empty in the runner: no entry can be stale.
    FRec.Add('every $DuplicateHelpOnPurpose entry still duplicates', True);

    // --- 1d: the live probe
    var ProbeDir: string:= TDLTemp.NewTestDir('T4gs3DocsSync', 'probe');
    var IsRealVerb: TFunc<string, Boolean>:=
      function(pVerb: string): Boolean
      begin
        Result:= not TRegEx.IsMatch(RunText(Exe, [pVerb], ProbeDir), 'unknown command', [roIgnoreCase]);
      end;
    var CtlReal: Boolean:= IsRealVerb('usages');
    var CtlFake: Boolean:= IsRealVerb('zz-not-a-verb-' + Guid8);
    FRec.Add('probe control: a known verb classifies as REAL', CtlReal, 'usages');
    FRec.Add('probe control: a synthetic token classifies as NOT-A-VERB', not CtlFake);
    var HarvL: TList<string>:= TList<string>.Create;
    var Probed: TList<string>:= TList<string>.Create;
    var ProbedReal: TList<string>:= TList<string>.Create;
    try
      var PluginDir: string:= TPath.Combine(Repo, 'src\delphi-plugin');
      if TDirectory.Exists(PluginDir) then
        for var F: string in TDirectory.GetFiles(PluginDir, '*.pas') do
          for var M: TMatch in TRegEx.Matches(ReadDoc(F), '(?:"%s"|\.exe")\s+([a-z][a-z0-9-]*)') do HarvL.Add(M.Groups[1].Value);
      var Harvest: TArray<string>:= TT4gFlagVerbMap.SortUniqueCI(HarvL.ToArray);
      FRec.Add('IDE plugin command strings harvested', Length(Harvest) > MIN_HARVEST, Format('(%d candidate token(s))', [Length(Harvest)]));
      for var T: string in Harvest do
        if not HasCI(HelpVerbs, T) and not HasCI(Dispatch, T) and not HasCI(NEVER_PROBE, T) then Probed.Add(T);
      if CtlReal and not CtlFake then
        for var T: string in Probed do
          if IsRealVerb(T) then ProbedReal.Add(T);
      FRec.Add('no plugin-issued token is an accepted verb the source scan missed', ProbedReal.Count = 0,
        Format('(%d probed; REAL: %s)', [Probed.Count, Joined(ProbedReal)]));
    finally
      ProbedReal.Free;
      Probed.Free;
      HarvL.Free;
    end;

    // ---------------- CHECK 2 -- rule counts vs the live catalog
    var Total, Fixable, DefaultOn, CatCount, Builtin, External, Queries: Integer;
    Total:= 0;
    Fixable:= 0;
    DefaultOn:= 0;
    CatCount:= 0;
    Builtin:= 0;
    External:= 0;
    Queries:= 0;
    var RulesRun: TDLProcResult:= TDLProcess.Run(Exe, ['rules', '--json'], '', PROBE_TIMEOUT_MS);
    var Cat: TJSONValue:= TJSONObject.ParseJSONValue(RulesRun.StdOut);
    try
      if Cat <> nil then
      begin
        Total:= Cat.GetValue<Integer>('summary.total', 0);
        var Cats: TT4gStrSet:= TT4gStrSet.Create(True);
        try
          for var R: TJSONValue in Cat.GetValue<TJSONArray>('rules') do
          begin
            if R.GetValue<Boolean>('fixable', False) then Inc(Fixable);
            if R.GetValue<Boolean>('default_enabled', False) then Inc(DefaultOn);
            Cats.Add(R.GetValue<string>('category', ''));
            var Src: string:= R.GetValue<string>('source', '');
            if SameText(Src, 'builtin') then Inc(Builtin);
            if SameText(Src, 'scm') then Inc(External);
            if SameText(Src, 'index-query') then Inc(Queries); { 2.9: the sample rules on the index }
          end;
          CatCount:= Cats.Count;
        finally
          Cats.Free;
        end;
      end;
    finally
      Cat.Free;
    end;
    FRec.Add('live rule catalog read', (Total > 0) and (Fixable > 0) and (DefaultOn > 0) and (CatCount > 0) and (Builtin > 0) and (External > 0),  // dl:ok boolean-expression-complexity@1e2c -- REVIEWED 2026-12-06 DTEST4G: the runner check condition, transcribed as one expression so the test reads like the Check line
      Format('total=%d fixable=%d defaultOn=%d categories=%d builtin=%d external=%d', [Total, Fixable, DefaultOn, CatCount, Builtin, External]));
    FRec.Add('builtin + external accounts for every rule', (Builtin + External + Queries) = Total, Format('%d + %d, and %d queries on the index, vs total %d', [Builtin, External, Queries, Total]));
    var CountDocs: TList<string>:= TList<string>.Create;
    var BadCount: TList<string>:= TList<string>.Create;
    try
      for var Rel: string in ['README.md', 'INSTALL.md', 'docs\INSTALL.md'] do
        if TFile.Exists(TPath.Combine(Repo, Rel)) then CountDocs.Add(TPath.Combine(Repo, Rel));
      CountDocs.AddRange(MdFiles(TPath.Combine(Repo, 'docs\wiki')));
      var Claims: TArray<TClaim>:= [Claim('N rules', '\b(\d{2,4})\s+rules\b'),
        Claim('N fixable', '\b(\d{1,4})\s+(?:with an auto-fix|with auto-fix|autofixable|fixable)\b'),
        Claim('N enabled by default', '\b(\d{1,4})\s+(?:are\s+)?(?:enabled|on)\s+by\s+default\b'),  { 2.11: 'N on by default' was read by nobody }
        Claim('N categories', '\b(\d{1,3})\s+categor(?:y|ies)\b'),
        Claim('N built-in', '\b(\d{1,4})\s+(?:are\s+)?built-in\b'),
        Claim('N external', '\b(\d{1,4})\s+(?:are\s+)?external\b')];
      var Wants: TArray<Integer>:= [Total, Fixable, DefaultOn, CatCount, Builtin, External];
      var Hits: TArray<Integer>;
      SetLength(Hits, Length(Claims));
      var SeenCount: Integer:= 0;
      var PlusRx: TRegEx:= TRegEx.Create('\b(\d{2,4})\+\s+rules\b');
      for var D: string in CountDocs do
      begin
        var Raw: string:= ReadDoc(D);
        if Raw = '' then Continue;
        var Flat: string:= TRegEx.Replace(Raw, '[\r\n]', ' ');
        for var C: Integer:= 0 to High(Claims) do
          for var M: TMatch in TRegEx.Matches(Flat, Claims[C].Rx) do
          begin
            Inc(Hits[C]);
            Inc(SeenCount);
            var N: Integer:= StrToInt(M.Groups[1].Value);
            var Want: Integer:= Wants[C];
            if N <> Want then BadCount.Add(Format('%s: %s says %d, live %d', [ExtractFileName(D), Claims[C].N, N, Want]));
          end;
        for var M: TMatch in PlusRx.Matches(Flat) do
        begin
          Inc(SeenCount);
          if StrToInt(M.Groups[1].Value) > Total then BadCount.Add(Format('%s: says %s+ rules, live %d', [ExtractFileName(D), M.Groups[1].Value, Total]));
        end;
      end;
      for var C: Integer:= 0 to High(Claims) do
        FRec.Add('claim pattern is live: ' + Claims[C].N, Hits[C] > 0, Format('%d match(es) across %d doc(s)', [Hits[C], CountDocs.Count]));
      FRec.Add('rule-count claims located', SeenCount > 0, Format('(%d claim(s))', [SeenCount]));
      FRec.Add('every stated rule count matches the live catalog', BadCount.Count = 0, Format('(%d mismatch(es)) %s', [BadCount.Count, string.Join('; ', BadCount.ToArray)]));
    finally
      BadCount.Free;
      CountDocs.Free;
    end;

    // ---------------- CHECK 3 -- no doc names a database path that cannot exist
    var PathDocs: TList<string>:= TList<string>.Create;
    var DeadPaths: TList<string>:= TList<string>.Create;
    try
      for var Rel: string in ['README.md', 'INSTALL.md', 'docs\INSTALL.md'] do
        if TFile.Exists(TPath.Combine(Repo, Rel)) then PathDocs.Add(TPath.Combine(Repo, Rel));
      if TDirectory.Exists(TPath.Combine(Repo, 'docs')) then
        PathDocs.AddRange(TDirectory.GetFiles(TPath.Combine(Repo, 'docs'), 'AI-*.md'));
      FRec.Add('docs to scan for DB paths located', PathDocs.Count >= MIN_DOCS, Format('(%d file(s))', [PathDocs.Count]));
      var SeenPaths: Integer:= 0;
      var DbRx: TRegEx:= TRegEx.Create('(?i)\.drag-lint[\\/]+([A-Za-z0-9._-]+)\.sqlite');
      for var D: string in PathDocs do
      begin
        var N: Integer:= 0;
        for var Line: string in DocLines(ReadDoc(D)) do
        begin
          Inc(N);
          for var M: TMatch in DbRx.Matches(Line) do
          begin
            Inc(SeenPaths);
            if not HasCI(LIVE_IN_SHARED_FOLDER, M.Groups[1].Value) then
              DeadPaths.Add(Format('%s:%d: %s.sqlite', [ExtractFileName(D), N, M.Groups[1].Value]));
          end;
        end;
      end;
      FRec.Add('shared-folder .sqlite references located', SeenPaths > 0, Format('(%d reference(s))', [SeenPaths]));  // dl:ok duplicate-code@b62b -- REVIEWED 2026-12-06 DTEST4G: parallel per-doc blocks transcribed from the runner
      FRec.Add('no doc names a database in the dead shared-project layout', DeadPaths.Count = 0, Format('(%d offender(s)) %s', [DeadPaths.Count, string.Join('; ', DeadPaths.ToArray)]));
    finally
      DeadPaths.Free;
      PathDocs.Free;
    end;

    // ---------------- CHECK 4 -- no doc claims something is undocumented when --help documents it
    var HFl: TList<string>:= TList<string>.Create;
    var ClaimDocs: TList<string>:= TList<string>.Create;
    var StaleClaims: TList<string>:= TList<string>.Create;
    var SeenKey: TT4gStrSet:= TT4gStrSet.Create;
    try
      for var M: TMatch in TRegEx.Matches(HelpText, '--[a-z][a-z0-9-]+') do
        if not SameText(M.Value, '--help') then HFl.Add(M.Value);
      var HelpFlags: TArray<string>:= TT4gFlagVerbMap.SortUniqueCI(HFl.ToArray);
      FRec.Add('--help flag list parsed', Length(HelpFlags) > MIN_VERBS, Format('(%d flag(s))', [Length(HelpFlags)]));
      ClaimDocs.AddRange(MdFiles(TPath.Combine(Repo, 'docs\wiki')));
      for var Rel: string in ['README.md', 'INSTALL.md', 'docs\INSTALL.md'] do
        if TFile.Exists(TPath.Combine(Repo, Rel)) then ClaimDocs.Add(TPath.Combine(Repo, Rel));
      FRec.Add('docs to scan for stale claims located', ClaimDocs.Count >= MIN_DOCS, Format('(%d file(s))', [ClaimDocs.Count]));
      var ClaimRxs: TArray<TRegEx>;
      SetLength(ClaimRxs, Length(ABSENCE_CLAIMS));
      for var I: Integer:= 0 to High(ABSENCE_CLAIMS) do ClaimRxs[I]:= TRegEx.Create(ABSENCE_CLAIMS[I], [roIgnoreCase]);
      var TickFlag: TRegEx:= TRegEx.Create('`(--[a-z][a-z0-9-]*)`');
      var TickWord: TRegEx:= TRegEx.Create('`([a-z][a-z0-9-]*)`');
      var ClaimsSeen: Integer:= 0;
      for var D: string in ClaimDocs do
      begin
        var RelD: string:= D.Substring(Length(Repo) + 1);
        var Stem: string:= TPath.GetFileNameWithoutExtension(D);
        var Lines: TArray<string>:= DocLines(ReadDoc(D));
        for var I: Integer:= 0 to High(Lines) do
        begin
          var Next: string:= '';
          if I + 1 <= High(Lines) then Next:= Lines[I + 1];
          var Sentence: string:= Lines[I] + ' ' + Next;
          var IsClaim: Boolean:= False;
          for var CR: TRegEx in ClaimRxs do
          begin
            var M: TMatch:= CR.Match(Sentence);
            if M.Success and (M.Index - 1 < Length(Lines[I])) then
            begin
              IsClaim:= True;
              Break;
            end;
          end;
          if not IsClaim then Continue;
          Inc(ClaimsSeen);
          var Prev: string:= '';
          if I > 0 then Prev:= Lines[I - 1];
          var Window: string:= Prev + ' ' + Sentence;
          var Tok: TList<string>:= TList<string>.Create;
          try
            for var M: TMatch in TickFlag.Matches(Window) do
              if not SameText(M.Groups[1].Value, '--help') then Tok.Add(M.Groups[1].Value);
            for var M: TMatch in TickWord.Matches(Window) do
              if HasCI(HelpVerbs, M.Groups[1].Value) then Tok.Add(M.Groups[1].Value);
            if HasCI(HelpVerbs, Stem) then Tok.Add(Stem);
            for var T: string in TT4gFlagVerbMap.SortUniqueCI(Tok.ToArray) do
            begin
              var Documented: Boolean:= if T.StartsWith('--') then HasCI(HelpFlags, T) else HasCI(HelpVerbs, T);
              if not Documented then Continue;
              if not SeenKey.Add(RelD + '|' + T) then Continue;
              StaleClaims.Add(Format('%s:%d: claims ''%s'' is undocumented', [RelD, I + 1, T]));
            end;
          finally
            Tok.Free;
          end;
        end;
      end;
      FRec.Add('absence-of-surface claims located', ClaimsSeen > 0, Format('(%d claim(s))', [ClaimsSeen]));
      FRec.Add('no doc calls a documented verb or flag undocumented', StaleClaims.Count = 0,
        Format('(%d stale claim(s)) %s', [StaleClaims.Count, string.Join('; ', StaleClaims.ToArray)]));
      // $NegativeClaimExemptions is empty in the runner: no entry can be stale.
      FRec.Add('every $NegativeClaimExemptions entry is still needed', True, '(0 exemption(s))');
    finally
      SeenKey.Free;
      StaleClaims.Free;
      ClaimDocs.Free;
      HFl.Free;
    end;

    // ---------------- CHECK 5 -- documented menu paths vs the registration
    FRec.Add('plugin menu sources located', TT4gDocsHarvest.MenuSourceText(Repo) <> '', 'DragLint.Plugin.Editor.pas + DragLint.Plugin.AboutForm.pas');
    var Live: TT4gStrSet:= TT4gDocsHarvest.LiveMenuCaptions(Repo);
    var MenuDocs: TList<string>:= TList<string>.Create;
    var BadPaths: TList<string>:= TList<string>.Create;
    var LiveKeys: TList<string>:= TList<string>.Create;
    try
      FRec.Add('live menu captions harvested', Live.Count >= MIN_CAPTIONS, Format('%d caption(s)', [Live.Count]));
      MenuDocs.AddRange(MdFiles(TPath.Combine(Repo, 'docs\wiki')));
      MenuDocs.AddRange(MdFiles(TPath.Combine(Repo, 'docs')));
      FRec.Add('docs to scan for menu paths located', MenuDocs.Count > 0, Format('%d file(s)', [MenuDocs.Count]));
      for var C: string in Live.Sorted do
      begin
        var K: string:= TT4gDocsHarvest.CaptionKey(C);
        if K <> '' then LiveKeys.Add(K);
      end;
      var LK: TArray<string>:= LiveKeys.ToArray;
      var PathRx: TRegEx:= TRegEx.Create('drag-lint\s+>\s+([^|*`\r\n]+)');
      var SegRx: TRegEx:= TRegEx.Create('\s+>\s+', [roIgnoreCase]);
      var LeafRx: TRegEx:= TRegEx.Create('(?:,|;|:|"|\.\s|\s--\s|\bthen\b|\band\b)', [roIgnoreCase]);
      var PathCount: Integer:= 0;
      for var F: string in MenuDocs do
      begin
        if TRegEx.IsMatch(ExtractFileName(F), '^(PLAN|INBOX|RESUME)-', [roIgnoreCase]) then Continue;
        var LineNo: Integer:= 0;
        for var Line: string in DocLines(ReadDoc(F)) do
        begin
          Inc(LineNo);
          for var M: TMatch in PathRx.Matches(Line) do
          begin
            var Segs: TList<string>:= TList<string>.Create;
            try
              for var S: string in SegRx.Split(M.Groups[1].Value) do
                if S.Trim <> '' then Segs.Add(S.Trim);
              if Segs.Count = 0 then Continue;
              var Leaf: string:= LeafRx.Split(Segs.Last)[0];
              var Key: string:= TT4gDocsHarvest.CaptionKey(Leaf);
              if Key = '' then Continue;
              Inc(PathCount);
              if not TT4gDocsHarvest.CaptionKeyMatch(Key, LK) then
                BadPaths.Add(Format('%s:%d: ''%s''', [ExtractFileName(F), LineNo, Leaf.Trim]));
            finally
              Segs.Free;
            end;
          end;
        end;
      end;
      FRec.Add('menu paths located in docs', PathCount > 0, Format('%d reference(s)', [PathCount]));
      FRec.Add('every documented menu path names a caption that exists', BadPaths.Count = 0,
        Format('%d dead path(s) %s', [BadPaths.Count, string.Join('; ', BadPaths.ToArray)]));
      FRec.Add('positive control: a real caption is recognised', Live.Contains('About'), '''About''');
      FRec.Add('negative control: an invented caption is not', not Live.Contains('Zz Not A Real Menu Item'), '''Zz Not A Real Menu Item''');
    finally
      LiveKeys.Free;
      BadPaths.Free;
      MenuDocs.Free;
      Live.Free;
    end;

    // ---------------- CHECK 6 -- the COMMON QUESTIONS table agrees across all three surfaces
    var HelpBlock: string:= '';
    var BM: TMatch:= TRegEx.Match(HelpText, '(?s)COMMON QUESTIONS(.*?)\r?\nUsage:', [roIgnoreCase]);
    if BM.Success then HelpBlock:= BM.Groups[1].Value;
    FRec.Add('the --help COMMON QUESTIONS block is present', HelpBlock <> '', 'it must lead the banner');
    var HQ: TList<string>:= TList<string>.Create;
    var HV: TList<string>:= TList<string>.Create;
    try
      for var M: TMatch in TRegEx.Matches(HelpBlock, '(?m)^\s{2}(\S[^\r\n]*?)\s{2,}(drag-lint\s+[a-z][a-z0-9-]*)') do
      begin
        HQ.Add(NormalizeQ(M.Groups[1].Value));
        HV.Add(TRegEx.Split(M.Groups[2].Value, '\s+')[1]);
      end;
      FRec.Add('the --help table parsed', HQ.Count >= MIN_QUESTIONS, Format('%d question(s)', [HQ.Count]));
      var HelpQ: TArray<string>:= TT4gFlagVerbMap.SortUniqueCI(HQ.ToArray);
      for var Doc: string in ['README.md', 'docs\AI-USAGE.md'] do
      begin
        var P: string:= TPath.Combine(Repo, Doc);
        if not TFile.Exists(P) then
        begin
          FRec.Add(Doc + ' exists', False, P);
          Continue;
        end;
        var RowsL: TList<string>:= TList<string>.Create;
        var MissHere: TList<string>:= TList<string>.Create;
        var ExtraHere: TList<string>:= TList<string>.Create;
        try
          for var M: TMatch in TRegEx.Matches(ReadDoc(P), '(?m)^\|\s*([^|]+?)\s*\|\s*`(drag-lint[^`]*)`') do RowsL.Add(NormalizeQ(M.Groups[1].Value));
          var Rows: TArray<string>:= TT4gFlagVerbMap.SortUniqueCI(RowsL.ToArray);
          FRec.Add(Doc + ' carries the table', Length(Rows) >= MIN_QUESTIONS, Format('%d row(s)', [Length(Rows)]));
          for var Q: string in HelpQ do
            if not HasCI(Rows, Q) then MissHere.Add(Q);
          for var Q: string in Rows do
            if not HasCI(HelpQ, Q) then ExtraHere.Add(Q);
          FRec.Add(Doc + ' lists every question --help does', MissHere.Count = 0, 'not in ' + Doc + ': ' + string.Join(' | ', MissHere.ToArray));
          FRec.Add(Doc + ' lists no question --help omits', ExtraHere.Count = 0, 'only in ' + Doc + ': ' + string.Join(' | ', ExtraHere.ToArray));
        finally
          ExtraHere.Free;
          MissHere.Free;
          RowsL.Free;
        end;
      end;
      var BadVerbs: TList<string>:= TList<string>.Create;
      try
        for var V: string in TT4gFlagVerbMap.SortUniqueCI(HV.ToArray) do
          if not HasCI(Dispatch, V) then BadVerbs.Add(V);
        FRec.Add('every verb the table recommends is accepted by the CLI', BadVerbs.Count = 0, 'unknown: ' + Joined(BadVerbs));
      finally
        BadVerbs.Free;
      end;
      FRec.Add('negative control: an invented question is not in the set', not HasCI(HelpQ, NormalizeQ('How do I summon a dragon?')));
    finally
      HV.Free;
      HQ.Free;
    end;

    // ---------------- CHECK 7 -- every --help verb is NAMED in README.md and docs\AI-USAGE.md
    FRec.Add('check 7 has a verb list to work with', Length(HelpVerbs) > MIN_VERBS, Format('(%d verb(s))', [Length(HelpVerbs)]));
    for var DocName: string in ['README.md', 'docs\AI-USAGE.md'] do
    begin
      var P: string:= TPath.Combine(Repo, DocName);
      if not TFile.Exists(P) then
      begin
        FRec.Add(DocName + ' exists', False, 'not found at ' + P);
        Continue;
      end;
      var DocText: string:= ReadDoc(P);
      var Absent: TList<string>:= TList<string>.Create;
      try
        for var V: string in HelpVerbs do
          if not DocNamesToken(DocText, V) then Absent.Add(V);
        FRec.Add('every --help verb is named in ' + DocName, Absent.Count = 0, 'missing: ' + Joined(Absent));
      finally
        Absent.Free;
      end;
      var Ghost: string:= 'zz-not-a-verb-' + Guid8;
      FRec.Add('positive control: an invented verb is reported absent from ' + DocName, not DocNamesToken(DocText, Ghost), 'control token: ' + Ghost);
    end;
    // $HelpOnlyOnPurpose is empty in the runner: both directions hold trivially.
    FRec.Add('every $HelpOnlyOnPurpose entry is still a --help verb', True, '(0 exemption(s))');
    FRec.Add('no $HelpOnlyOnPurpose entry is already in both docs', True);

    // ---------------- CHECK 8 -- the index-schema docs state the real SCHEMA_VERSION
    var SchemaSrc: string:= TPath.Combine(Repo, 'src\storage\DRagLint.Storage.Schema.pas');
    FRec.Add('schema source present', TFile.Exists(SchemaSrc), SchemaSrc);
    if TFile.Exists(SchemaSrc) then
    begin
      var MS: TMatch:= TRegEx.Match(ReadDoc(SchemaSrc), 'SCHEMA_VERSION\s*=\s*(\d+)');
      FRec.Add('SCHEMA_VERSION parsed from source', MS.Success, 'the constant moved or was renamed');
      if MS.Success then
      begin
        var LiveSchema: Integer:= StrToInt(MS.Groups[1].Value);
        var IdxDoc: string:= TPath.Combine(Repo, 'docs\INDEX-SCHEMA.md');
        FRec.Add('docs\INDEX-SCHEMA.md present', TFile.Exists(IdxDoc), IdxDoc);
        if TFile.Exists(IdxDoc) then
        begin
          var IdxRaw: string:= ReadDoc(IdxDoc);
          var StatedRx: TRegEx:= TRegEx.Create('(?i)current schema version[^\r\n]*?\*\*(\d+)\*\*');
          var MSt: TMatch:= StatedRx.Match(IdxRaw);
          FRec.Add('INDEX-SCHEMA.md states a schema version', MSt.Success, 'expected a line like "Current schema version at time of writing: **NN**"');
          if MSt.Success then
            FRec.Add('INDEX-SCHEMA.md states the REAL schema version', StrToInt(MSt.Groups[1].Value) = LiveSchema,
              Format('doc says %s, source says %d', [MSt.Groups[1].Value, LiveSchema]));
          var CM: TMatch:= TRegEx.Match(IdxRaw, '(?i)(current schema version[^\r\n]*?\*\*)\d+(\*\*)');
          var CtlRaw: string:= IdxRaw;
          if CM.Success then
            CtlRaw:= Copy(IdxRaw, 1, CM.Index - 1) + CM.Groups[1].Value + WRONG_VERSION + CM.Groups[2].Value + Copy(IdxRaw, CM.Index + CM.Length, MaxInt);
          var MCtl: TMatch:= StatedRx.Match(CtlRaw);
          FRec.Add('POSITIVE CONTROL: a planted wrong version is detected', MCtl.Success and (StrToInt(MCtl.Groups[1].Value) <> LiveSchema),
            'if this passes silently the check above can never fail');
        end;
        var ArchDoc: string:= TPath.Combine(Repo, 'docs\INDEXING-AND-DB-ARCHITECTURE.md');
        if TFile.Exists(ArchDoc) then
        begin
          var MA: TMatch:= TRegEx.Match(ReadDoc(ArchDoc), '(?i)schema_version[^\d\r\n]{0,4}(\d+)');
          FRec.Add('INDEXING-AND-DB-ARCHITECTURE.md banner states a schema version', MA.Success, 'expected "schema_version NN" in the Applies-to banner');
          if MA.Success then
            FRec.Add('INDEXING-AND-DB-ARCHITECTURE.md banner is current', StrToInt(MA.Groups[1].Value) = LiveSchema,
              Format('banner says %s, source says %d', [MA.Groups[1].Value, LiveSchema]));
        end;
      end;
    end;

    // ---------------- CHECK 9 -- every accepted FLAG is in --help, and the prose cannot name a flag that is not
    var PaSpan: TMatch:= TRegEx.Match(CliSrc, '(?s)function ParseArgs\s*:\s*TArgs;.*?\r?\nend; // function');
    FRec.Add('check 9: the ParseArgs span was located', PaSpan.Success, 'the accepted-flag scan has nothing to read');
    var Accepted: TT4gStrSet:= TT4gStrSet.Create;
    var HelpSet: TT4gStrSet:= FlagSet(HelpText, FLAG_RX);
    var Tables: TObjectDictionary<string, TList<string>>:= TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
    var ProseSets: TObjectDictionary<string, TT4gStrSet>:= TObjectDictionary<string, TT4gStrSet>.Create([doOwnsValues]);
    var Promoted: TT4gStrSet:= TT4gStrSet.Create;
    try
      if PaSpan.Success then
      begin
        for var M: TMatch in TRegEx.Matches(PaSpan.Value, '\bA\s*=\s*''(' + FLAG_RX + ')''') do Accepted.Add(M.Groups[1].Value);
        for var M: TMatch in TRegEx.Matches(PaSpan.Value, 'A\.StartsWith\(''(' + FLAG_RX + ')''') do Accepted.Add(M.Groups[1].Value);
      end;
      for var M: TMatch in TRegEx.Matches(CliSrc, 'ParamStr\(1\)\s*=\s*''(' + FLAG_RX + ')''') do Accepted.Add(M.Groups[1].Value);
      Accepted.Add('--help');
      Accepted.Add('--version');
      for var SP: TSelfParsing in SELF_PARSING do
      begin
        var L: TList<string>:= TList<string>.Create;
        Tables.Add(SP.Verb, L);
        var P: string:= TPath.Combine(Repo, SP.Rel);
        if TFile.Exists(P) then
        begin
          var TM: TMatch:= TRegEx.Match(ReadDoc(P), '(?s)' + SP.ConstName + '\s*:\s*array\[' + SP.TypeName + '\]\s*of\s*string\s*=\s*\((.*?)\);');
          if TM.Success then
            for var M: TMatch in TRegEx.Matches(TM.Groups[1].Value, '''(' + FLAG_RX + ')''') do L.Add(M.Groups[1].Value);
        end;
        FRec.Add('check 9: the ' + SP.Verb + ' verb''s own flag table was read', L.Count >= SP.MinCount,
          Format('only %d flag(s) read from %s in %s', [L.Count, SP.ConstName, P]));
        for var F: string in L do Accepted.Add(F);
      end;
      FRec.Add('check 9: accepted-flag set is populated', Accepted.Count > MIN_FLAGS, Format('only %d accepted flag(s) parsed', [Accepted.Count]));
      FRec.Add('check 9: --help flag set is populated', HelpSet.Count > MIN_FLAGS, Format('only %d flag(s) in --help', [HelpSet.Count]));

      // --- check 9b: CommandLineValue / CommandLineFlag flags of the repo verbs
      var Exempt: TT4gSetMap:= TT4gSetMap.Create;
      try
        for var E: TRepoExempt in RepoVerbFlagExempt do
          for var F: string in E.Flags do Exempt.Ensure(E.Verb).Add(F);
        var Names: TArray<string>:= TDirectory.GetFiles(TPath.Combine(Repo, 'src\cli'), 'DRagLint.CLI.Repo*.pas');
        TArray.Sort<string>(Names, TIStringComparer.Ordinal);
        var Srcs: TT4gSources;
        SetLength(Srcs, Length(Names));
        for var I: Integer:= 0 to High(Names) do
          Srcs[I]:= TPair<string, string>.Create(ExtractFileName(Names[I]), ReadDoc(Names[I]));
        var Rvf: TT4gSetMap:= TT4gDocsHarvest.CommandLineFlagVerbs(Srcs);
        try  // dl:ok nested-try-depth@e1bb -- REVIEWED 2026-12-06 DTEST4G: try-finally per owned object, mirroring the runner scopes; splitting would pass half the run state around
          var GenOrm: TT4gStrSet;
          var Derived: Boolean:= Rvf.TryGetValue('gen-orm', GenOrm) and SetHasCI(GenOrm, '--db') and SetHasCI(GenOrm, '--library-db') and (Rvf.Count >= MIN_REPO_VERBS);
          FRec.Add('check 9b: the repo ORM verbs'' CommandLineValue flags were derived', Derived, 'derived verbs: ' + string.Join(', ', Rvf.SortedKeys));
          var RvfMissing: TArray<string>:= TT4gDocsHarvest.UndocumentedRepoVerbFlags(Rvf, HelpText, Exempt);
          FRec.Add('check 9b: every flag a repo verb reads via CommandLineValue is on that verb''s --help block', Length(RvfMissing) = 0,
            'undocumented (verb flag): ' + string.Join('; ', RvfMissing));
          var Stale: TList<string>:= TList<string>.Create;
          try
            for var E: TRepoExempt in RepoVerbFlagExempt do
              for var F: string in E.Flags do
              begin
                var VS: TT4gStrSet;
                var StillRead: Boolean:= Rvf.TryGetValue(E.Verb, VS) and SetHasCI(VS, F);
                var One: TT4gSetMap:= TT4gSetMap.Create;
                try
                  One.Ensure(E.Verb).Add(F);
                  var StillUndoc: Boolean:= Length(TT4gDocsHarvest.UndocumentedRepoVerbFlags(One, HelpText, nil)) = 1;
                  if not (StillRead and StillUndoc) then Stale.Add(E.Verb + ' ' + F);
                finally
                  One.Free;
                end;
              end;
            FRec.Add('check 9b: every exemption is still read and still undocumented', Stale.Count = 0, 'stale exemption(s): ' + string.Join('; ', Stale.ToArray));
          finally
            Stale.Free;
          end;
          var Planted: TT4gSources:= Copy(Srcs);
          for var I: Integer:= 0 to High(Planted) do
            if SameText(Planted[I].Key, 'DRagLint.CLI.Repo.pas') then
              Planted[I].Value:= Planted[I].Value.Replace('Opt.Tables:= CommandLineValue(''--table'', '''');',
                'Opt.Tables:= CommandLineValue(''--table'', ''''); Opt.Zz:= CommandLineValue(''--zz-planted-flag'', '''');');
          var PRvf: TT4gSetMap:= TT4gDocsHarvest.CommandLineFlagVerbs(Planted);
          try
            var PMiss: TArray<string>:= TT4gDocsHarvest.UndocumentedRepoVerbFlags(PRvf, HelpText, Exempt);
            FRec.Add('check 9b CONTROL: a planted CommandLineValue(''--zz-planted-flag'') is reported undocumented for gen-orm',
              HasCI(PMiss, 'gen-orm --zz-planted-flag') and HasCI(PMiss, 'gen-orm-tests --zz-planted-flag') and (Length(PMiss) = Length(RvfMissing) + PLANTED_ORM_VERBS),
              'planted run reported: ' + string.Join('; ', PMiss));
          finally
            PRvf.Free;
          end;
        finally
          Rvf.Free;
        end;
      finally
        Exempt.Free;
      end;

      // --- F0: the exe and the source help agree
      var PhSpan: TMatch:= TRegEx.Match(CliSrc, '(?s)procedure PrintHelp.*?function ParseArgs');
      FRec.Add('check 9: the PrintHelp span was located', PhSpan.Success, 'cannot compare source help against the exe');
      if PhSpan.Success then
      begin
        var HelpUnit: string:= TPath.Combine(Repo, 'src\cli\DRagLint.CLI.HelpText.pas');
        FRec.Add('check 9: the generated help unit is present', TFile.Exists(HelpUnit), 'src\cli\DRagLint.CLI.HelpText.pas -- run featuregen build --all');
        var SrcHelp: string:= PhSpan.Value;
        { VerbOptions and ValueOptions are no help text: they list the options of the hidden verbs too, for the messages on an unknown option and on an empty value }
        if TFile.Exists(HelpUnit) then SrcHelp:= SrcHelp + TRegEx.Replace(ReadDoc(HelpUnit), '(?s)\r?\nfunction (VerbOptions\(|ValueOptions:)[^\r\n]*\r?\nbegin.*?\r?\nend;', '');
        var SrcSet: TT4gStrSet:= FlagSet(SrcHelp, FLAG_RX);
        var F0Src: TList<string>:= TList<string>.Create;
        var F0Exe: TList<string>:= TList<string>.Create;
        try
          for var F: string in SrcSet.Sorted do
            if not HelpSet.Contains(F) then F0Src.Add(F);
          for var F: string in HelpSet.Sorted do
            if not SrcSet.Contains(F) then F0Exe.Add(F);
          FRec.Add('F0 the deployed exe''s --help matches PrintHelp in source', (F0Src.Count = 0) and (F0Exe.Count = 0),
            'REBUILD FIRST -- in source only: ' + Joined(F0Src) + ' | in the exe only: ' + Joined(F0Exe));
        finally
          F0Exe.Free;
          F0Src.Free;
          SrcSet.Free;
        end;
      end;

      // --- F1: accepted => documented
      var F1: TList<string>:= TList<string>.Create;
      try
        for var F: string in Accepted.Sorted do
          if not HelpSet.Contains(F) and not HasCI(FLAG_UNDOCUMENTED_ON_PURPOSE, F) then F1.Add(F);
        FRec.Add('F1 every accepted flag appears in --help (or is exempt)', F1.Count = 0, Format('%d accepted but undiscoverable: %s', [F1.Count, Joined(F1)]));
      finally
        F1.Free;
      end;

      // --- F1v: a verb with its OWN flag table lists those flags on its own help
      var Aliases: TArray<string>:= AliasNames(Repo);
      var F1v: TList<string>:= TList<string>.Create;
      try
        var VerbAnyRx: TRegEx:= TRegEx.Create('^\s+drag-lint\s+(\S+)', [roIgnoreCase]);
        var IndentRx: TRegEx:= TRegEx.Create('^\s', [roIgnoreCase]);
        for var SP: TSelfParsing in SELF_PARSING do
        begin
          var Blk: TStringBuilder:= TStringBuilder.Create;
          try  // dl:ok nested-try-depth@4e64 -- REVIEWED 2026-12-06 DTEST4G: try-finally per owned object, mirroring the runner scopes; splitting would pass half the run state around
            var InBlock: Boolean:= False;
            for var HL: string in TT4gFlagVerbMap.SplitLines(HelpText) do
            begin
              var VM: TMatch:= VerbAnyRx.Match(HL);
              if VM.Success then InBlock:= VM.Groups[1].Value = SP.Verb
              else if not IndentRx.IsMatch(HL) then InBlock:= False;
              if InBlock then Blk.Append(HL).Append(CRLF);
            end;
            var BlockSet: TT4gStrSet:= FlagSet(Blk.ToString, FLAG_RX);
            var OwnSet: TT4gStrSet:= FlagSet(RunText(Exe, [SP.Verb, '--help']), FLAG_RX);
            try
              FRec.Add('F1v the ' + SP.Verb + ' help block and its own --help were read', (BlockSet.Count > 0) and (OwnSet.Count > 0),
                Format('block has %d flag(s), own help %d', [BlockSet.Count, OwnSet.Count]));
              for var Fl: string in Tables[SP.Verb] do
              begin
                if HasCI(CROSS_CUTTING_FLAGS, Fl) or HasCI(Aliases, Fl) then Continue;
                if not BlockSet.Contains(Fl) then F1v.Add(SP.Verb + ' ' + Fl + ' (--help block)');
                if not OwnSet.Contains(Fl) then F1v.Add(SP.Verb + ' ' + Fl + ' (' + SP.Verb + ' --help)');
              end;
            finally
              OwnSet.Free;
              BlockSet.Free;
            end;
          finally
            Blk.Free;
          end;
        end;
        FRec.Add('F1v every flag in a verb''s own table is on that verb''s help', F1v.Count = 0, Format('%d missing: %s', [F1v.Count, string.Join('; ', F1v.ToArray)]));
      finally
        F1v.Free;
      end;
      var CcStale: TList<string>:= TList<string>.Create;
      try
        for var F: string in CROSS_CUTTING_FLAGS do
          if not HelpSet.Contains(F) then CcStale.Add(F);
        FRec.Add('F1v every cross-cutting exemption is still in --help', CcStale.Count = 0, 'not in --help: ' + Joined(CcStale));
      finally
        CcStale.Free;
      end;

      // --- F2 / F1x / F2x
      var F2: TList<string>:= TList<string>.Create;
      var ExStale: TList<string>:= TList<string>.Create;
      var ExNowDoc: TList<string>:= TList<string>.Create;
      var StructGone: TList<string>:= TList<string>.Create;
      var ExAlias: TList<string>:= TList<string>.Create;
      try
        for var F: string in HelpSet.Sorted do
          if not Accepted.Contains(F) then F2.Add(F);
        FRec.Add('F2 every --help flag is actually accepted', F2.Count = 0, Format('%d phantom(s): %s', [F2.Count, Joined(F2)]));
        for var F: string in FLAG_UNDOCUMENTED_ON_PURPOSE do
        begin
          if not Accepted.Contains(F) then ExStale.Add(F);
          if HelpSet.Contains(F) then ExNowDoc.Add(F);
          if HasCI(Aliases, F) then ExAlias.Add(F);
        end;
        FRec.Add('F1x every flag exemption is still accepted by the CLI', ExStale.Count = 0, 'stale entr(ies): ' + Joined(ExStale));
        FRec.Add('F2x no flag exemption is now IN --help', ExNowDoc.Count = 0, 'documented after all: ' + Joined(ExNowDoc));
        if not TRegEx.IsMatch(CliSrc, TRegEx.Escape('IsHelpToken'), [roIgnoreCase]) then StructGone.Add('--help');
        if not TRegEx.IsMatch(CliSrc, TRegEx.Escape('Result.Command = ''--version'''), [roIgnoreCase]) then StructGone.Add('--version');
        FRec.Add('F2x every structural flag''s handler still exists in source', StructGone.Count = 0, 'handler string no longer found for: ' + Joined(StructGone));
        FRec.Add('F1y the alias table is read (else the next check is vacuous)', Length(Aliases) > 0, Format('(%d alias(es))', [Length(Aliases)]));
        FRec.Add('F1y no flag exemption is an alias (aliases are listed in --help "Flag aliases:")', ExAlias.Count = 0, 'exempted alias(es): ' + Joined(ExAlias));
      finally
        ExAlias.Free;
        StructGone.Free;
        ExNowDoc.Free;
        ExStale.Free;
        F2.Free;
      end;

      // --- F3: the prose may not name a flag --help denies
      for var Name: string in ['README.md', 'docs\AI-USAGE.md'] do
      begin
        var P: string:= TPath.Combine(Repo, Name);
        if not TFile.Exists(P) then
        begin
          FRec.Add('check 9: ' + Name + ' exists', False, P);
          Continue;
        end;
        var S: TT4gStrSet:= ProseFlagSet(ReadDoc(P));
        ProseSets.Add(Name, S);
        FRec.Add('check 9: ' + Name + ' flag list parsed', S.Count > MIN_PROSE_FLAGS, Format('(%d flag(s))', [S.Count]));
        var Bad: TList<string>:= TList<string>.Create;
        try
          for var F: string in S.Sorted do
            if not HelpSet.Contains(F) then Bad.Add(F);
          FRec.Add('F3 every flag ' + Name + ' names is in --help', Bad.Count = 0, Format('%d named in prose but not in the banner: %s', [Bad.Count, Joined(Bad)]));
        finally
          Bad.Free;
        end;
      end;

      // --- F4: the promoted set must be in both prose docs
      var HelpLines: TArray<string>:= TT4gFlagVerbMap.SplitLines(HelpText);
      var CQRx: TRegEx:= TRegEx.Create('^\s*COMMON QUESTIONS', [roIgnoreCase]);
      var CIRx: TRegEx:= TRegEx.Create('^\s*Output/CI', [roIgnoreCase]);
      var VerbLineRx: TRegEx:= TRegEx.Create('^\s{2}drag-lint\s+\S', [roIgnoreCase]);
      var SectionRx: TRegEx:= TRegEx.Create('^[A-Z][A-Za-z /]+:\s*$', [roIgnoreCase]);
      var FlagR: TRegEx:= TRegEx.Create(FLAG_RX);
      var InCQ: Boolean:= False;
      var InCI: Boolean:= False;
      var VerbLines: Integer:= 0;
      var Freq: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create(TIStringComparer.Ordinal);
      var FreqKeys: TList<string>:= TList<string>.Create;
      try
        for var L: string in HelpLines do
        begin
          if CQRx.IsMatch(L) then
          begin
            InCQ:= True;
            Continue;
          end;
          if CIRx.IsMatch(L) then
          begin
            InCI:= True;
            Continue;
          end;
          if (InCQ or InCI) and (VerbLineRx.IsMatch(L) or SectionRx.IsMatch(L)) then
          begin
            InCQ:= False;
            InCI:= False;
          end;
          if InCQ or InCI then
            for var M: TMatch in FlagR.Matches(L) do Promoted.Add(M.Value);
        end;
        for var L: string in HelpLines do
        begin
          if not VerbLineRx.IsMatch(L) then Continue;
          Inc(VerbLines);
          var Seen: TT4gStrSet:= FlagSet(L, FLAG_RX);
          try  // dl:ok nested-try-depth@ca0e -- REVIEWED 2026-12-06 DTEST4G: try-finally per owned object, mirroring the runner scopes; splitting would pass half the run state around
            for var X: string in Seen.Sorted do
            begin
              var N: Integer;
              if Freq.TryGetValue(X, N) then Freq[X]:= N + 1
              else
              begin
                Freq.Add(X, 1);
                FreqKeys.Add(X);
              end;
            end;
          finally
            Seen.Free;
          end;
        end;
        FRec.Add('check 9: verb lines parsed for cross-cutting flags', VerbLines > MIN_VERB_LINES, Format('(%d verb line(s))', [VerbLines]));
        for var X: string in FreqKeys do
          if Freq[X] >= PROMOTE_AT then Promoted.Add(X);
        Promoted.Remove('--help');
        FRec.Add('check 9: the promoted set is a sane size', InRange(Promoted.Count, MIN_PROMOTED, MAX_PROMOTED), Format('promoted=%d', [Promoted.Count]));
      finally
        FreqKeys.Free;
        Freq.Free;
      end;
      for var Pair: TPair<string, TT4gStrSet> in ProseSets do
      begin
        var Miss4: TList<string>:= TList<string>.Create;
        var Miss5: TList<string>:= TList<string>.Create;
        try
          for var F: string in Promoted.Sorted do
            if not Pair.Value.Contains(F) then Miss4.Add(F);
          FRec.Add('F4 ' + Pair.Key + ' names every flag --help promotes', Miss4.Count = 0, Format('%d promoted flag(s) missing: %s', [Miss4.Count, Joined(Miss4)]));
          for var F: string in HelpSet.Sorted do
            if not Pair.Value.Contains(F) then Miss5.Add(F);
          FRec.Add('F5 ' + Pair.Key + ' names EVERY flag in --help', Miss5.Count = 0,
            Format('(%d flag(s)) %d flag(s) in the banner that this doc never names: %s', [HelpSet.Count, Miss5.Count, Joined(Miss5)]));
        finally
          Miss5.Free;
          Miss4.Free;
        end;
      end;
      // $FlagHelpOnlyOnPurpose is empty in the runner: no entry can be stale.
      FRec.Add('F4x every $FlagHelpOnlyOnPurpose entry is still promoted', True);

      // --- POSITIVE CONTROLS
      var Tok: string:= '--zz-planted-' + Guid8;
      var CtlAcc: TT4gStrSet:= TT4gStrSet.Create;
      try
        for var M: TMatch in TRegEx.Matches(PaSpan.Value + CRLF + '  else if A = ''' + Tok + ''' then' + CRLF, '\bA\s*=\s*''(' + FLAG_RX + ')''') do
          CtlAcc.Add(M.Groups[1].Value);
        FRec.Add('CONTROL F1 a planted accepted flag is seen as undocumented', CtlAcc.Contains(Tok) and not HelpSet.Contains(Tok),
          'the accepted-flag scan cannot see a new chain entry, so F1 can never fail');
      finally
        CtlAcc.Free;
      end;
      var CtlHelp: TT4gStrSet:= FlagSet(HelpText + ' [' + Tok + ']', FLAG_RX);
      try
        FRec.Add('CONTROL F2 a planted --help flag is seen as a phantom', CtlHelp.Contains(Tok) and not Accepted.Contains(Tok),
          'the --help scan cannot see a new token, so F2 can never fail');
        var Readme: TT4gStrSet;
        if ProseSets.TryGetValue('README.md', Readme) then
        begin
          var F5Miss: TList<string>:= TList<string>.Create;
          try  // dl:ok nested-try-depth@9d6a -- REVIEWED 2026-12-06 DTEST4G: try-finally per owned object, mirroring the runner scopes; splitting would pass half the run state around
            for var F: string in CtlHelp.Sorted do
              if not Readme.Contains(F) then F5Miss.Add(F);
            FRec.Add('CONTROL F5 a planted --help flag is seen as undocumented', HasCI(F5Miss.ToArray, Tok),
              'F5 cannot detect a banner flag absent from the prose, so it can never fail');
          finally
            F5Miss.Free;
          end;
        end;
      finally
        CtlHelp.Free;
      end;
      var CtlSw: TT4gStrSet:= ProseFlagSet(LF + '`drag-lint-switch --zz-sw-planted`  x' + LF + '| `drag-lint-switch --zz-sw-row` | y |' + LF +
        '`drag-lint --zz-real-planted` z');
      try
        FRec.Add('CONTROL F3s a flag inside a drag-lint-switch span is exempt, other lines are not',
          (not CtlSw.Contains('--zz-sw-planted')) and (not CtlSw.Contains('--zz-sw-row')) and CtlSw.Contains('--zz-real-planted') and not HelpSet.Contains('--zz-real-planted'),
          'the switch-span exemption is too wide or too narrow, so F3 is either blind or noisy');
      finally
        CtlSw.Free;
      end;
      var CtlBat: TT4gStrSet:= ProseFlagSet('run `tests\battery.bat run --zz-bat` with --zz-real-bat' + LF + 'tests\battery.bat --zz-bat2  # --zz-real-note');
      try
        FRec.Add(ID_F3_BATTERY, (string.Join(' ', CtlBat.Sorted) = '--zz-real-bat --zz-real-note'), string.Join(' ', CtlBat.Sorted));
      finally
        CtlBat.Free;
      end;
      var CtlTail: TT4gStrSet:= ProseFlagSet(LF + '| `drag-lint-switch --on` | see `drag-lint --zz-real-tail` and --zz-real-tail2 and `--off` |' + LF +
        '`drag-lint-switch --on` then --zz-real-tail3');
      try
        FRec.Add('CONTROL F3s negative: a drag-lint flag after the switch span on the same line is still checked',
          CtlTail.Contains('--zz-real-tail') and CtlTail.Contains('--zz-real-tail2') and CtlTail.Contains('--zz-real-tail3') and  // dl:ok boolean-expression-complexity@1ff1 -- REVIEWED 2026-12-06 DTEST4G: the runner check condition, transcribed as one expression so the test reads like the Check line
          not CtlTail.Contains('--on') and not CtlTail.Contains('--off') and not HelpSet.Contains('--zz-real-tail'),
          'the switch exemption swallows the rest of the line, so a real flag after the span is never checked');
      finally
        CtlTail.Free;
      end;
      if ProseSets.ContainsKey('README.md') then
      begin
        var CtlProse: TT4gStrSet:= FlagSet(ReadDoc(TPath.Combine(Repo, 'README.md')) + ' `' + Tok + '`', PROSE_RX);
        try
          FRec.Add('CONTROL F3 a planted prose flag is seen as not-in---help', CtlProse.Contains(Tok) and not HelpSet.Contains(Tok),
            'the prose scan cannot see a new token, so F3 can never fail');
        finally
          CtlProse.Free;
        end;
      end;
      if ProseSets.ContainsKey('docs\AI-USAGE.md') and Promoted.Contains('--fix') then
      begin
        var CtlAi: TT4gStrSet:= FlagSet(TRegEx.Replace(ReadDoc(TPath.Combine(Repo, 'docs\AI-USAGE.md')), '--fix\b', '', [roIgnoreCase]), PROSE_RX);
        try
          FRec.Add('CONTROL F4 removing a promoted flag from the doc is detected', not CtlAi.Contains('--fix'), 'F4 cannot detect a promoted flag going missing');
        finally
          CtlAi.Free;
        end;
      end
      else
        FRec.Add('CONTROL F4 --fix is in the promoted set', False, '--fix is no longer promoted, so this control proves nothing');
    finally
      Promoted.Free;
      ProseSets.Free;
      Tables.Free;
      HelpSet.Free;
      Accepted.Free;
    end;

    // ---------------- CHECK 10 -- every accepted SUBcommand is in --help
    var SubMap: TT4gVerbSubMap:= TT4gFlagVerbMap.VerbSubcommandMap(CliPas);
    try
      var SubTotal: Integer:= 0;
      for var V: string in SubMap.VerbSubs.SortedKeys do Inc(SubTotal, SubMap.VerbSubs[V].Count);
      FRec.Add('check 10: subcommand map derived', SubTotal > MIN_SUBS, Format('(%d verb(s) take subcommands; %d literal(s))', [SubMap.VerbSubs.Count, SubTotal]));
      FRec.Add('check 10: every subcommand literal bound to a verb', Length(SubMap.Unbound) = 0, 'unbound: ' + string.Join(' ', SubMap.Unbound));
      var SubDocumented: TFunc<string, string, Boolean>:=
        function(pVerb, pSub: string): Boolean
        begin
          Result:= TRegEx.IsMatch(HelpText, '(?m)\bdrag-lint\s+' + TRegEx.Escape(pVerb) + '\s+' + TRegEx.Escape(pSub) + '\b', [roIgnoreCase]);
        end;
      var SubMissing: TList<string>:= TList<string>.Create;
      try
        var SubChecked: Integer:= 0;
        for var V: string in SubMap.VerbSubs.SortedKeys do
        begin
          if HasCI(UNDOCUMENTED_ON_PURPOSE, V) then Continue;
          for var S: string in SubMap.VerbSubs[V].Sorted do
          begin
            Inc(SubChecked);
            if not SubDocumented(V, S) then SubMissing.Add(V + ' ' + S);
          end;
        end;
        FRec.Add('every subcommand the CLI accepts is named in --help', SubMissing.Count = 0,
          Format('(%d checked) undocumented: %s', [SubChecked, string.Join(', ', SubMissing.ToArray)]));
      finally
        SubMissing.Free;
      end;
      FRec.Add('CONTROL S1 a synthetic subcommand is seen as UNDOCUMENTED', not SubDocumented('query', 'zz-planted-' + Guid8),
        'the matcher calls everything documented, so 10a can never fail');
      var CtlBad: TList<string>:= TList<string>.Create;
      try
        for var Pair: string in ['query find-callers', 'export enums', 'workspace status'] do
        begin
          var Parts: TArray<string>:= Pair.Split([' ']);
          if not SubDocumented(Parts[0], Parts[1]) then CtlBad.Add(Pair);
        end;
        FRec.Add('CONTROL S2 a documented subcommand classifies as DOCUMENTED', CtlBad.Count = 0, 'matcher failed on: ' + string.Join(', ', CtlBad.ToArray));
      finally
        CtlBad.Free;
      end;
      var QMiss: TList<string>:= TList<string>.Create;
      try
        var QSet: TT4gStrSet;
        var QArr: TArray<string>:= nil;
        if SubMap.VerbSubs.TryGetValue('query', QSet) then QArr:= QSet.Sorted;
        for var S: string in ['find-callers', 'ancestors', 'typecat'] do
          if not HasCI(QArr, S) then QMiss.Add(S);
        FRec.Add('CONTROL S3 the derivation binds known subcommands to query', QMiss.Count = 0, 'derivation missed: ' + Joined(QMiss));
      finally
        QMiss.Free;
      end;
    finally
      SubMap.Free;
    end;
  finally
    DispL.Free;
  end;

  // ---------------- CHECK 11 -- docs\INSTALL.md is 7-bit ASCII
  var CtlHits: TArray<string>:= NonAsciiLines(TBytes.Create($61, $0D, $0A, $62, $E2, $80, $94, $63));
  FRec.Add('CONTROL A1 a planted em dash is seen, on the right line', (Length(CtlHits) = 1) and (CtlHits[0] = 'line 2: 3 byte(s)'),
    '(' + string.Join('; ', CtlHits) + ')');
  var CtlClean: TArray<string>:= NonAsciiLines(TBytes.Create($61, $0D, $0A, $7E, $7F));  // dl:ok magic-literal@63da -- REVIEWED 2026-12-06 DTEST4G: expected number or byte copied from the runner check
  FRec.Add('CONTROL A2 a pure-ASCII buffer is clean', Length(CtlClean) = 0, '(' + string.Join('; ', CtlClean) + ')');
  var Inst: string:= TPath.Combine(Repo, 'docs\INSTALL.md');
  FRec.Add('docs\INSTALL.md present', TFile.Exists(Inst), Inst);
  if TFile.Exists(Inst) then
  begin
    var Bad: TArray<string>:= NonAsciiLines(TFile.ReadAllBytes(Inst));
    FRec.Add('docs\INSTALL.md is 7-bit ASCII', Length(Bad) = 0, Format('(%d line(s)) %s', [Length(Bad), string.Join('; ', Bad)]));
  end;
end;

procedure TDLT4gs3DocsSyncGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4gs3DocsSyncGuardTest.T1DocsSyncGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DocsSyncGuardCheck', ['engine exe present',
    'engine companion DLLs beside -Exe',
    '--help verb list parsed',
    'CLI dispatch source present',
    'CLI dispatch table parsed',
    'every verb the CLI accepts is listed in --help',
    'every verb --help advertises is still dispatched',
    'every $UndocumentedOnPurpose entry is still an accepted verb',
    'no $UndocumentedOnPurpose entry has since been documented',
    'CONTROL D1 a planted near-duplicate verb line is flagged (and only it)',
    'no verb has two near-identical --help lines',
    'every $DuplicateHelpOnPurpose entry still duplicates',
    'probe control: a known verb classifies as REAL',
    'probe control: a synthetic token classifies as NOT-A-VERB',
    'IDE plugin command strings harvested',
    'no plugin-issued token is an accepted verb the source scan missed',
    'live rule catalog read',
    'builtin + external accounts for every rule',
    'claim pattern is live: N rules',
    'claim pattern is live: N fixable',
    'claim pattern is live: N enabled by default',
    'claim pattern is live: N categories',
    'claim pattern is live: N built-in',
    'claim pattern is live: N external',
    'rule-count claims located',
    'every stated rule count matches the live catalog',
    'docs to scan for DB paths located',
    'shared-folder .sqlite references located',
    'no doc names a database in the dead shared-project layout',
    '--help flag list parsed',
    'docs to scan for stale claims located',
    'absence-of-surface claims located',
    'no doc calls a documented verb or flag undocumented',
    'every $NegativeClaimExemptions entry is still needed',
    'plugin menu sources located',
    'live menu captions harvested',
    'docs to scan for menu paths located',
    'menu paths located in docs',
    'every documented menu path names a caption that exists',
    'positive control: a real caption is recognised',
    'negative control: an invented caption is not',
    'the --help COMMON QUESTIONS block is present',
    'the --help table parsed',
    'README.md carries the table',
    'README.md lists every question --help does',
    'README.md lists no question --help omits',
    'docs\AI-USAGE.md carries the table',
    'docs\AI-USAGE.md lists every question --help does',
    'docs\AI-USAGE.md lists no question --help omits',
    'every verb the table recommends is accepted by the CLI',
    'negative control: an invented question is not in the set',
    'check 7 has a verb list to work with',
    'every --help verb is named in README.md',
    'positive control: an invented verb is reported absent from README.md',
    'every --help verb is named in docs\AI-USAGE.md',
    'positive control: an invented verb is reported absent from docs\AI-USAGE.md',
    'every $HelpOnlyOnPurpose entry is still a --help verb',
    'no $HelpOnlyOnPurpose entry is already in both docs',
    'schema source present',
    'SCHEMA_VERSION parsed from source',
    'docs\INDEX-SCHEMA.md present',
    'INDEX-SCHEMA.md states a schema version',
    'INDEX-SCHEMA.md states the REAL schema version',
    'POSITIVE CONTROL: a planted wrong version is detected',
    'INDEXING-AND-DB-ARCHITECTURE.md banner states a schema version',
    'INDEXING-AND-DB-ARCHITECTURE.md banner is current',
    'check 9: the ParseArgs span was located',
    'check 9: the ask verb''s own flag table was read',
    'check 9: the protocol verb''s own flag table was read',
    'check 9: the mcp-config verb''s own flag table was read',
    'check 9: the syntax-count verb''s own flag table was read',
    'check 9: the uses-recover verb''s own flag table was read',
    'check 9: the metrics verb''s own flag table was read',
    'check 9: the sbom verb''s own flag table was read',
    'check 9: the happens-before verb''s own flag table was read',
    'check 9: the site verb''s own flag table was read',
    'check 9: the data verb''s own flag table was read',
    'check 9: accepted-flag set is populated',
    'check 9: --help flag set is populated',
    'check 9b: the repo ORM verbs'' CommandLineValue flags were derived',
    'check 9b: every flag a repo verb reads via CommandLineValue is on that verb''s --help block',
    'check 9b: every exemption is still read and still undocumented',
    'check 9b CONTROL: a planted CommandLineValue(''--zz-planted-flag'') is reported undocumented for gen-orm',
    'check 9: the PrintHelp span was located',
    'check 9: the generated help unit is present',
    'F0 the deployed exe''s --help matches PrintHelp in source',
    'F1 every accepted flag appears in --help (or is exempt)',
    'F1v the ask help block and its own --help were read',
    'F1v the protocol help block and its own --help were read',
    'F1v the mcp-config help block and its own --help were read',
    'F1v the syntax-count help block and its own --help were read',
    'F1v the uses-recover help block and its own --help were read',
    'F1v the metrics help block and its own --help were read',
    'F1v the sbom help block and its own --help were read',
    'F1v the happens-before help block and its own --help were read',
    'F1v the site help block and its own --help were read',
    'F1v the data help block and its own --help were read',
    'F1v every flag in a verb''s own table is on that verb''s help',
    'F1v every cross-cutting exemption is still in --help',
    'F2 every --help flag is actually accepted',
    'F1x every flag exemption is still accepted by the CLI',
    'F2x no flag exemption is now IN --help',
    'F2x every structural flag''s handler still exists in source',
    'F1y the alias table is read (else the next check is vacuous)',
    'F1y no flag exemption is an alias (aliases are listed in --help "Flag aliases:")',
    'check 9: README.md flag list parsed',
    'F3 every flag README.md names is in --help',
    'check 9: docs\AI-USAGE.md flag list parsed',
    'F3 every flag docs\AI-USAGE.md names is in --help',
    'check 9: verb lines parsed for cross-cutting flags',
    'check 9: the promoted set is a sane size',
    'F4 docs\AI-USAGE.md names every flag --help promotes',
    'F4 README.md names every flag --help promotes',
    'F4x every $FlagHelpOnlyOnPurpose entry is still promoted',
    'F5 docs\AI-USAGE.md names EVERY flag in --help',
    'F5 README.md names EVERY flag in --help',
    'CONTROL F1 a planted accepted flag is seen as undocumented',
    'CONTROL F2 a planted --help flag is seen as a phantom',
    'CONTROL F5 a planted --help flag is seen as undocumented',
    'CONTROL F3s a flag inside a drag-lint-switch span is exempt, other lines are not',
    'CONTROL F3s negative: a drag-lint flag after the switch span on the same line is still checked',
    'CONTROL F3 a planted prose flag is seen as not-in---help',
    ID_F3_BATTERY,
    'CONTROL F4 removing a promoted flag from the doc is detected',
    'check 10: subcommand map derived',
    'check 10: every subcommand literal bound to a verb',
    'every subcommand the CLI accepts is named in --help',
    'CONTROL S1 a synthetic subcommand is seen as UNDOCUMENTED',
    'CONTROL S2 a documented subcommand classifies as DOCUMENTED',
    'CONTROL S3 the derivation binds known subcommands to query',
    'CONTROL A1 a planted em dash is seen, on the right line',
    'CONTROL A2 a pure-ASCII buffer is clean',
    'docs\INSTALL.md present',
    'docs\INSTALL.md is 7-bit ASCII']);
  TDUnitX.RegisterTestFixture(TDLT4gs3DocsSyncGuardTest);

end.
