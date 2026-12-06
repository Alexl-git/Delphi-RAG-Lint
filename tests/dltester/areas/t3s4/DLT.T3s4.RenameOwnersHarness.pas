unit DLT.T3s4.RenameOwnersHarness;

/// <summary>Twin of run_rename_owners_harness.ps1 (81 of its 82 checks). Pins tri-state DB membership and rename-owner discovery by FULL PATH (spec 2026-10-13-multi-project-rename, criteria 8a-8d): DbMembership answers member / notmember / unknown (an unopenable DB is unknown, never "not an owner"), FindRenameOwners probes every manifest DB for the platform, RefreshOwner (fresh / reindexed / unverified / stale, the project tag, the project members and the CLOSURE), ChangedFilePaths, FindStaleEdit, MergeEdits / Apply for one file in two spellings, GuardPlansAtWrite and ProjectOwnedMembers.</summary>
/// <remarks>The runner compiles RenameOwnersHarness.dpr with dcc64 (about 10 minutes) and asserts its key=value lines; this twin IS the harness: the DLTester links the same engine units, so the harness body runs in-process (a dictionary instead of Writeln) and every runner Check is one test. The runner's B1 ("RenameOwnersHarness.dpr builds") has no twin: the DLTester build compiles the same units. The fixture DBs are indexed by a SPAWNED hermetic engine (the callback double's real reindex spawns it too: `index --project` incremental). Z1 stats the ORM3 Micronite2027 DB before and after like the runner (read-only; absent on a box without it). Category t3s4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_owners_harness.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s4')]
  TDLT3s4RenameOwnersHarnessTest = class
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
    procedure T1RenameOwnersHarnessCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.StrUtils,
  System.Generics.Collections,
  DRagLint.Core.Interfaces,
  DRagLint.Storage.SQLite,
  DRagLint.Index.Freshness,  // dl:ok used-unit-not-resolvable@ed97 -- REVIEWED 2026-12-05 DTEST3: engine unit found through DLTester1 search path (src), not a .dpr member; the tester builds and links it
  DRagLint.Storage.FileMembership,  // dl:ok used-unit-not-resolvable@b5dc -- REVIEWED 2026-12-05 DTEST3: engine unit found through DLTester1 search path (src), not a .dpr member; the tester builds and links it
  DRagLint.Index.Manifest,  // dl:ok used-unit-not-resolvable@1a28 -- REVIEWED 2026-12-05 DTEST3: engine unit found through DLTester1 search path (src), not a .dpr member; the tester builds and links it
  DRagLint.Project.Coherence,  // dl:ok used-unit-not-resolvable@dc5a -- REVIEWED 2026-12-05 DTEST3: engine unit found through DLTester1 search path (src), not a .dpr member; the tester builds and links it
  DRagLint.Refactor.MultiProjectRename,  // dl:ok used-unit-not-resolvable@09eb -- REVIEWED 2026-12-05 DTEST3: engine unit found through DLTester1 search path (src), not a .dpr member; the tester builds and links it
  DRagLint.Refactor.TextEdit,  // dl:ok used-unit-not-resolvable@4f10 -- REVIEWED 2026-12-05 DTEST3: engine unit found through DLTester1 search path (src), not a .dpr member; the tester builds and links it
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s4.Common;

const
  KIND_TEXT: array[TOwnerKind] of string = ('project', 'library');
  MEMBERSHIP_TEXT: array[TDbMembership] of string = ('member', 'notmember', 'unknown');
  FRESHNESS_TEXT: array[TOwnerFreshness] of string = ('fresh', 'reindexed', 'unverified', 'stale');
  REINDEX_TIMEOUT_MS = 120000;
  WG_DECL_LINE = 3;
  WG_DECL_COL = 3;
  WG_USE_LINE = 2;
  WG_USE_COL = 7;
  TOUCH_AHEAD_SEC = 10;
  REAL_DB = 'C:\Projects\DB\ORM3\CLIENT\_D-RAG\Micronite2027.sqlite';  // dl-hyg:ok read-only stat of a real project DB for the runner's Z1 check; never opened  // dl:ok hardcoded-absolute-path@8ed2 -- REVIEWED 2026-12-05 DTEST3: fixture manifest JSON text naming the scratch lab folder; inert text the engine reads back, no machine path is probed

type
  /// <summary>The harness state: the work folder (with a trailing backslash), the engine, the key=value answers.</summary>
  TH = class  // dl:ok high-response@c96f -- REVIEWED 2026-12-05 DTEST3: the runner harness body (RenameOwnersHarness.dpr) ported as ONE class; its key=value state is shared by every probe, splitting it would only scatter that state
  strict private
    FW: string;
    FShared: string;
    FFx: TC4Fx;
    FKv: TDictionary<string, string>;
    FReindexCalls: Integer;
    FReindexArgs: string;
    procedure Put(const pKey, pValue: string);
    function RunQuiet(const pArgs: array of string): Boolean;
    function ShellReindex: TFunc<string, string, Boolean>;
    function FakeReindex(pAnswer: Boolean): TFunc<string, string, Boolean>;
    procedure Probe(const pKey, pDb, pFile: string);
    procedure Discover(const pPrefix, pManifestFile, pPreferredDb: string);
    function OwnerNames(const pManifestFile, pPreferredDb: string): string;
    function Changed(const pDb: string): TArray<string>;
    procedure Touch(const pPath: string);
    procedure Refresh(const pKey, pDb, pProj: string; const pReindex: TFunc<string, string, Boolean>);
    function FileStamp(const pPath: string): string;
    procedure RefreshChecks;
    procedure WriteGuardChecks;
    procedure CaseChecks;
    procedure AtWriteChecks;
    procedure LibraryMemberChecks;
    procedure RebuildChecks;
  public
    /// <summary>Creates the state for a work folder.</summary>
    /// <param name="pFx">The scratch fixture (its Work is the work folder).</param>
    constructor Create(pFx: TC4Fx);
    /// <summary>Frees the answers.</summary>
    destructor Destroy; override;
    /// <summary>Runs the whole harness body into the dictionary.</summary>
    procedure Run;
    /// <summary>One answer of the harness.</summary>
    /// <param name="pKey">The key.</param>
    /// <returns>The value, empty when the key was not written.</returns>
    function K(const pKey: string): string;
  end;

/// <summary>The runner harness' Writeln of a Boolean: TRUE or FALSE.</summary>
function Tf(pValue: Boolean): string;
begin
  Result:= (if pValue then 'TRUE' else 'FALSE');
end;

constructor TH.Create(pFx: TC4Fx);
begin
  inherited Create;
  FFx:= pFx;
  FW:= IncludeTrailingPathDelimiter(pFx.Work);
  FShared:= FW + 'shared\uShared.pas';
  FKv:= TDictionary<string, string>.Create;
end;

destructor TH.Destroy;
begin
  FKv.Free;
  inherited Destroy;
end;

function TH.K(const pKey: string): string;
begin
  if not FKv.TryGetValue(pKey, Result) then
    Result:= '';
end;

procedure TH.Put(const pKey, pValue: string);
begin
  FKv.AddOrSetValue(pKey, pValue);
end;

function TH.RunQuiet(const pArgs: array of string): Boolean;
begin
  var R: TDLProcResult:= TDLProcess.Run(TT3.HermeticExe, pArgs, ExcludeTrailingPathDelimiter(FW), REINDEX_TIMEOUT_MS);
  Result:= R.ExitCode = 0;
end;

function TH.ShellReindex: TFunc<string, string, Boolean>;
begin
  Result:= function(pProj, pDb: string): Boolean
    begin
      Inc(FReindexCalls);
      FReindexArgs:= pProj + '|' + pDb;
      Result:= RunQuiet(['index', '--project', pProj, '--db', pDb]);
    end;
end;

function TH.FakeReindex(pAnswer: Boolean): TFunc<string, string, Boolean>;
begin
  Result:= function(pProj, pDb: string): Boolean
    begin
      Inc(FReindexCalls);
      FReindexArgs:= pProj + '|' + pDb;
      Result:= pAnswer;
    end;
end;

procedure TH.Probe(const pKey, pDb, pFile: string);
begin
  var Reason: string;
  var M: TDbMembership:= DbMembership(pDb, pFile, Reason);
  Put(pKey, MEMBERSHIP_TEXT[M]);
  Put(pKey + '.reason', Reason);
end;

procedure TH.Discover(const pPrefix, pManifestFile, pPreferredDb: string);
begin
  var Man: TIndexManifest:= TManifestIO.ParseText(TFile.ReadAllText(FW + pManifestFile), FW);
  var D: TOwnerDiscovery:= FindRenameOwners(Man, 'Win64', FShared, pPreferredDb);
  var Names: string:= '';
  var Kinds: string:= '';
  for var I: Integer:= 0 to High(D.Owners) do
  begin
    Names:= Names + (if I > 0 then ',' else '') + D.Owners[I].SectionName;
    Kinds:= Kinds + (if I > 0 then ',' else '') + KIND_TEXT[D.Owners[I].Kind];
    Put(pPrefix + 'owner_projfile.' + IntToStr(I), D.Owners[I].ProjectFile);
  end;
  Put(pPrefix + 'probed', IntToStr(D.Probed));
  Put(pPrefix + 'owners', Names);
  Put(pPrefix + 'owner_kinds', Kinds);
  Put(pPrefix + 'unknown_count', IntToStr(Length(D.Unknown)));
  for var I: Integer:= 0 to High(D.Unknown) do
    Put(pPrefix + 'unknown.' + IntToStr(I), D.Unknown[I]);
  Put(pPrefix + 'unindexed_count', IntToStr(Length(D.Unindexed)));
  for var I: Integer:= 0 to High(D.Unindexed) do
    Put(pPrefix + 'unindexed.' + IntToStr(I), D.Unindexed[I]);
end;

function TH.OwnerNames(const pManifestFile, pPreferredDb: string): string;
begin
  var D: TOwnerDiscovery:= FindRenameOwners(TManifestIO.ParseText(TFile.ReadAllText(FW + pManifestFile), FW), 'Win64', FShared, pPreferredDb);
  Result:= '';
  for var I: Integer:= 0 to High(D.Owners) do
    Result:= Result + (if I > 0 then ',' else '') + D.Owners[I].SectionName;
end;

function TH.Changed(const pDb: string): TArray<string>;
begin
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(pDb, True);
  Result:= ChangedFilePaths(Store);
end;

procedure TH.Touch(const pPath: string);
begin
  TFile.AppendAllText(pPath, '{ edited }'#13#10, TEncoding.ASCII);
  TFile.SetLastWriteTime(pPath, IncSecond(Now, TOUCH_AHEAD_SEC));
end;

procedure TH.Refresh(const pKey, pDb, pProj: string; const pReindex: TFunc<string, string, Boolean>);
begin
  var O: TRenameOwner:= Default(TRenameOwner);
  O.DbPath:= pDb;
  O.SectionName:= pKey;
  O.ProjectFile:= pProj;
  var Before: Integer:= FReindexCalls;
  var Reason: string;
  var F: TOwnerFreshness:= RefreshOwner(O, pReindex, Reason);
  Put(pKey, FRESHNESS_TEXT[F]);
  Put(pKey + '.reason', Reason);
  Put(pKey + '.reindex_calls', IntToStr(FReindexCalls - Before));
end;

function TH.FileStamp(const pPath: string): string;
begin
  Result:= IntToStr(TFile.GetSize(pPath)) + '|' + FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTimeUtc(pPath));
end;

procedure TH.RefreshChecks;
begin
  Put('r.changed_fresh', IntToStr(Length(Changed(FW + 'A.sqlite'))));
  Refresh('r.fresh', FW + 'A.sqlite', FW + 'A\A.dpr', ShellReindex());
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(FW + 'A_nostamp.sqlite');
  Store.SetMetaValue(INDEXED_AT_KEY, '');
  Store:= nil;
  Refresh('r.nostamp', FW + 'A_nostamp.sqlite', FW + 'A\A.dpr', FakeReindex(True));
  Refresh('r.wrongtag', FW + 'A_tag.sqlite', FW + 'T\T.dpr', FakeReindex(True));
  Store:= TSQLiteSymbolStore.Create(FW + 'T_notag.sqlite');
  Store.SetMetaValue(PROJECT_TAG_KEY, '');
  Store:= nil;
  Refresh('r.notag', FW + 'T_notag.sqlite', FW + 'T\T.dpr', FakeReindex(True));
  var Stamp: string:= FileStamp(FW + 'M_preview.sqlite');
  Refresh('r.member', FW + 'M_preview.sqlite', FW + 'M\M.dproj', nil);
  Put('r.member.db_unchanged', Tf(FileStamp(FW + 'M_preview.sqlite') = Stamp));
  Refresh('r.memberapply', FW + 'M_apply.sqlite', FW + 'M\M.dproj', ShellReindex());
  Refresh('r.membernoop', FW + 'M_noop.sqlite', FW + 'M\M.dproj', FakeReindex(True));
  Stamp:= FileStamp(FW + 'N_preview.sqlite');
  Refresh('r.trans', FW + 'N_preview.sqlite', FW + 'N\N.dpr', nil);
  Put('r.trans.db_unchanged', Tf(FileStamp(FW + 'N_preview.sqlite') = Stamp));
  Refresh('r.transapply', FW + 'N_apply.sqlite', FW + 'N\N.dpr', ShellReindex());
  Refresh('r.transnoop', FW + 'N_noop.sqlite', FW + 'N\N.dpr', FakeReindex(True));
  Touch(FShared);
  var C: TArray<string>:= Changed(FW + 'A.sqlite');
  Put('r.changed_before', IntToStr(Length(C)));
  if Length(C) > 0 then
    Put('r.changed_before.0', C[0]);
  for var F: string in TDirectory.GetFiles(FW + 'many', '*.pas') do
    Touch(F);
  Put('m.changed', IntToStr(Length(Changed(FW + 'many.sqlite'))));
  Store:= TSQLiteSymbolStore.Create(FW + 'many.sqlite', True);
  var Rep: TFreshnessReport:= ProbeIndexFreshness(Store);
  Store:= nil;
  Put('m.probe_changed', IntToStr(Rep.Changed));
  Put('m.probe_examples', IntToStr(Length(Rep.Examples)));
  Stamp:= FileStamp(FW + 'A_preview.sqlite');
  Refresh('r.preview', FW + 'A_preview.sqlite', FW + 'A\A.dpr', nil);
  Put('r.preview.db_unchanged', Tf(FileStamp(FW + 'A_preview.sqlite') = Stamp));
  Refresh('r.previewfolder', FW + 'LIB.sqlite', '', nil);
  Refresh('r.stale', FW + 'A.sqlite', FW + 'A\A.dpr', ShellReindex());
  Put('r.stale.args', FReindexArgs);
  Put('r.changed_after', IntToStr(Length(Changed(FW + 'A.sqlite'))));
  Refresh('r.fail', FW + 'A_fail.sqlite', FW + 'A\A.dpr', FakeReindex(False));
  Refresh('r.noop', FW + 'A_noop.sqlite', FW + 'A\A.dpr', FakeReindex(True));
  Refresh('r.bad', FW + 'bad.sqlite', FW + 'A\A.dpr', ShellReindex());
  Refresh('r.missing', FW + 'missing.sqlite', FW + 'A\A.dpr', ShellReindex());
  Refresh('r.folder', FW + 'LIB.sqlite', '', ShellReindex());
end;

/// <summary>The runner harness' GuardEdit: a replace-in-line edit that expects its old text.</summary>
function GuardEdit(const pFile: string; pLine, pCol: Integer; const pOld, pNew: string): TTextEdit;
begin
  Result:= Default(TTextEdit);
  Result.FilePath:= pFile;
  Result.Kind:= tekReplaceInLine;
  Result.Line:= pLine;
  Result.Col:= pCol;
  Result.EndCol:= pCol + Length(pOld);
  Result.Text:= pNew;
  Result.ExpectText:= pOld;
end;

procedure TH.WriteGuardChecks;
begin
  var F1: string:= FW + 'wg1.pas';
  var F2: string:= FW + 'wg2.pas';
  var Bad: TTextEdit;
  TFile.WriteAllText(F1, 'unit wg1;'#13#10'const'#13#10'  My_Const = 1;'#13#10, TEncoding.ANSI);
  TFile.WriteAllText(F2, 'unit wg2;'#13#10'  X:= My_Const;'#13#10, TEncoding.ANSI);
  var Edits: TArray<TTextEdit>:= [GuardEdit(F1, WG_DECL_LINE, WG_DECL_COL, 'My_Const', 'MyConst'), GuardEdit(F2, WG_USE_LINE, WG_USE_COL, 'my_const', 'MyConst')];
  Put('wg.fresh', if FindStaleEdit(Edits, Bad) then 'stale' else 'ok');
  TFile.WriteAllText(F2, 'unit wg2;'#13#10'  // moved'#13#10'  X:= My_Const;'#13#10, TEncoding.ANSI);
  Put('wg.moved', if FindStaleEdit(Edits, Bad) then 'stale' else 'ok');
  Put('wg.moved.at', ExtractFileName(Bad.FilePath) + ':' + IntToStr(Bad.Line));
  TFile.Delete(F2);
  Put('wg.gone', if FindStaleEdit(Edits, Bad) then 'stale' else 'ok');
end;

procedure TH.CaseChecks;
const
  WC_ORIGINAL = 'unit wc;'#13#10'const'#13#10'  My_Const = 1;'#13#10'  Y = My_Const;'#13#10;
  WC_RENAMED = 'unit wc;'#13#10'const'#13#10'  MyConst = 1;'#13#10'  Y = MyConst;'#13#10;
  WC_USE_LINE = 4;
  WC_USE_COL = 7;
begin
  var F: string:= FW + 'wc.pas';
  var UpPath: string:= UpperCase(F);
  TFile.WriteAllText(F, WC_ORIGINAL, TEncoding.ANSI);
  var Merged: TArray<TTextEdit>;
  var Why: string:= MergeEdits([[GuardEdit(F, WG_DECL_LINE, WG_DECL_COL, 'My_Const', 'MyConst')],
    [GuardEdit(UpPath, WG_DECL_LINE, WG_DECL_COL, 'My_Const', 'MyConst'), GuardEdit(UpPath, WC_USE_LINE, WC_USE_COL, 'My_Const', 'MyConst')]], F, Merged);
  Put('wc.why', '[' + Why + ']');
  Put('wc.merged', IntToStr(Length(Merged)));
  Put('wc.one_spelling', Tf((Length(Merged) = 2) and (Merged[0].FilePath = F) and (Merged[1].FilePath = F)));
  Put('wc.touched', IntToStr(TTextEditApplier.Apply([GuardEdit(F, WG_DECL_LINE, WG_DECL_COL, 'My_Const', 'MyConst'), GuardEdit(UpPath, WC_USE_LINE, WC_USE_COL, 'My_Const', 'MyConst')], True)));
  Put('wc.text_ok', Tf(TFile.ReadAllText(F, TEncoding.ANSI) = WC_RENAMED));
  Put('wc.bak_is_original', Tf(TFile.ReadAllText(F + '.bak', TEncoding.ANSI) = WC_ORIGINAL));
  var D1: TTextEdit:= Default(TTextEdit);
  D1.FilePath:= F;
  D1.Kind:= tekDeleteLines;
  D1.Line:= WG_DECL_LINE - 1;
  D1.EndLine:= WG_DECL_LINE;
  var D2: TTextEdit:= D1;
  D2.FilePath:= UpPath;
  D2.Line:= WG_DECL_LINE;
  D2.EndLine:= WC_USE_LINE;
  Put('wc.overlap_refused', Tf(TTextEditApplier.RefusalOf([D1, D2]) <> ''));
end;

/// <summary>The runner harness' AwPlan: a plan with one stale-checkable edit.</summary>
function AwPlan(const pFile, pOld, pNew: string): TTargetPlan;
begin
  Result:= Default(TTargetPlan);
  Result.Target.OldName:= pOld;
  Result.NewName:= pNew;
  Result.Decision:= rdApply;
  Result.Edits:= [GuardEdit(pFile, WG_DECL_LINE, WG_DECL_COL, pOld, pNew)];
end;

procedure TH.AtWriteChecks;
begin
  var F1: string:= FW + 'aw1.pas';
  var F2: string:= FW + 'aw2.pas';
  TFile.WriteAllText(F1, 'unit aw1;'#13#10'const'#13#10'  My_Const = 1;'#13#10, TEncoding.ANSI);
  TFile.WriteAllText(F2, 'unit aw2;'#13#10'// moved'#13#10'const'#13#10'  Other_Const = 2;'#13#10, TEncoding.ANSI);
  var Plans: TArray<TTargetPlan>:= [AwPlan(F1, 'My_Const', 'MyConst'), AwPlan(F2, 'Other_Const', 'OtherConst')];
  var Edits: TArray<TTextEdit>;
  var Notes: TArray<string>;
  var N: Integer:= GuardPlansAtWrite(Plans, False, Edits, Notes);
  Put('aw.batch', IntToStr(N) + '|' + IntToStr(Length(Edits)) + '|' + IntToStr(Length(Notes)) + '|' + IntToStr(Ord(Plans[0].Decision)) + IntToStr(Ord(Plans[1].Decision)));
  Plans:= [AwPlan(F1, 'My_Const', 'MyConst'), AwPlan(F2, 'Other_Const', 'OtherConst')];
  N:= GuardPlansAtWrite(Plans, True, Edits, Notes);
  Put('aw.single', IntToStr(N) + '|' + IntToStr(Length(Edits)) + '|' + IntToStr(Length(Notes)) + '|' + IntToStr(Ord(Plans[0].Decision)) + IntToStr(Ord(Plans[1].Decision)));
  Put('aw.single.reason0', Plans[0].Reason);
  Put('aw.single.edits0', IntToStr(Length(Plans[0].Edits)));
end;

procedure TH.LibraryMemberChecks;
begin
  var Kept: TArray<string>:= ProjectOwnedMembers(['C:\P\App\Main.pas', 'c:/projects/arrayhelper/ArrayHelper.pas', 'C:\Projects\ArrayHelperX\Y.pas'], ['C:\Projects\ArrayHelper', 'C:\Lib\']);  // dl:ok hardcoded-absolute-path@b4a6 -- REVIEWED 2026-12-05 DTEST3: fixture manifest JSON text naming the scratch lab folder; inert text the engine reads back, no machine path is probed
  Put('lm.count', IntToStr(Length(Kept)));
  Put('lm.kept', string.Join(',', Kept));
  Put('lm.noroots', IntToStr(Length(ProjectOwnedMembers(['C:\P\App\Main.pas', 'C:\Lib\X.pas'], nil))));  // dl:ok hardcoded-absolute-path@c965 -- REVIEWED 2026-12-05 DTEST3: fixture manifest JSON text naming the scratch lab folder; inert text the engine reads back, no machine path is probed
end;

procedure TH.RebuildChecks;
begin
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(FW + 'A_rebuild.sqlite');
  Store.ClearAllFiles;
  Store:= nil;
  Probe('A_rebuilding', FW + 'A_rebuild.sqlite', FShared);
  Put('A_rebuild.reindexed', Tf(RunQuiet(['index', '--project', FW + 'A\A.dpr', '--db', FW + 'A_rebuild.sqlite'])));
  Probe('A_rebuilt', FW + 'A_rebuild.sqlite', FShared);
end;

procedure TH.Run;
begin
  Probe('A', FW + 'A.sqlite', FShared);
  Probe('A_upper', FW + 'A.sqlite', UpperCase(FShared));
  Probe('T', FW + 'T.sqlite', FShared);
  Probe('bad', FW + 'bad.sqlite', FShared);
  Probe('missing', FW + 'missing.sqlite', FShared);
  Discover('', 'owners.json', '');
  Put('owners_pref', OwnerNames('owners.json', FW + 'LIB.sqlite'));
  Discover('u.', 'unknown.json', '');
  RefreshChecks;
  WriteGuardChecks;
  CaseChecks;
  AtWriteChecks;
  LibraryMemberChecks;
  RebuildChecks;
end;

/// <summary>The runner's WriteAscii for a list of lines.</summary>
procedure W(const pPath: string; const pLines: array of string);
begin
  TT3s4.PutAscii(pPath, TT3s4.Lines(pLines));
end;

function Jw(const pPath: string): string;
begin
  Result:= pPath.Replace('\', '\\');
end;

function MDproj(const pRefs: array of string): string;
begin
  var L: TArray<string>:= ['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '<PropertyGroup>', '<MainSource>M.dpr</MainSource>', '</PropertyGroup>', '<ItemGroup>'];
  for var R: string in pRefs do
    L:= L + ['<DCCReference Include="' + R + '"/>'];
  L:= L + ['</ItemGroup>', '</Project>'];
  Result:= TT3s4.Lines(L);
end;

/// <summary>The runner's fixture sources, indexes and copies (everything before the harness build).</summary>
function BuildFixture(pFx: TC4Fx; pRec: TC4Rec): string;
begin
  Result:= pFx.Work;
  var Wd: string:= Result;
  for var D: string in ['shared', 'twin', 'A', 'T', 'many', 'M', 'N'] do
    TDirectory.CreateDirectory(Wd + '\' + D);
  var U: TArray<string>:= ['unit uShared;', '', 'interface', '', 'const', '  My_Const = 1;', '', 'implementation', '', 'end.'];
  W(Wd + '\shared\uShared.pas', U);
  W(Wd + '\twin\uShared.pas', U);
  W(Wd + '\A\A.dpr', ['program A;', '', 'uses', '  uShared in ''..\shared\uShared.pas'';', '', 'begin', 'end.']);
  for var N: Integer:= 1 to 5 do  // dl:ok magic-literal@815f -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    W(Wd + '\many\uMany' + IntToStr(N) + '.pas', ['unit uMany' + IntToStr(N) + ';', '', 'interface', '', 'implementation', '', 'end.']);
  W(Wd + '\T\T.dpr', ['program T;', '', 'uses', '  uShared in ''..\twin\uShared.pas'';', '', 'begin', 'end.']);
  W(Wd + '\M\M.dpr', ['program M;', '', 'uses', '  uM in ''uM.pas'';', '', 'begin', 'end.']);
  W(Wd + '\M\uM.pas', ['unit uM;', '', 'interface', '', 'implementation', '', 'end.']);
  TT3s4.PutAscii(Wd + '\M\M.dproj', MDproj(['uM.pas']));
  W(Wd + '\N\N.dpr', ['program N;', '', 'uses', '  uN in ''uN.pas'';', '', 'begin', 'end.']);
  W(Wd + '\N\uN.pas', ['unit uN;', '', 'interface', '', 'uses', '  uTrans;', '', 'implementation', '', 'end.']);
  var R: TDLProcResult:= TT3s4.EngIn(pFx, Wd, ['index', '--project', Wd + '\A\A.dpr', '--db', Wd + '\A.sqlite']);
  pRec.Add('F1 indexed A.dpr', (R.ExitCode = 0) and TFile.Exists(Wd + '\A.sqlite'), 'exit=' + IntToStr(R.ExitCode));
  R:= TT3s4.EngIn(pFx, Wd, ['index', '--project', Wd + '\T\T.dpr', '--db', Wd + '\T.sqlite']);
  pRec.Add('F2 indexed T.dpr', (R.ExitCode = 0) and TFile.Exists(Wd + '\T.sqlite'), 'exit=' + IntToStr(R.ExitCode));
  R:= TT3s4.EngIn(pFx, Wd, ['index', Wd + '\shared', '--db', Wd + '\LIB.sqlite']);
  pRec.Add('F3 indexed shared\ as a library DB', (R.ExitCode = 0) and TFile.Exists(Wd + '\LIB.sqlite'), 'exit=' + IntToStr(R.ExitCode));
  R:= TT3s4.EngIn(pFx, Wd, ['index', Wd + '\many', '--db', Wd + '\many.sqlite']);
  pRec.Add('F4 indexed many\ (5 units) as a library DB', (R.ExitCode = 0) and TFile.Exists(Wd + '\many.sqlite'), 'exit=' + IntToStr(R.ExitCode));
  R:= TT3s4.EngIn(pFx, Wd, ['index', '--project', Wd + '\M\M.dproj', '--db', Wd + '\M.sqlite']);
  pRec.Add('F5 indexed M.dproj', (R.ExitCode = 0) and TFile.Exists(Wd + '\M.sqlite'), 'exit=' + IntToStr(R.ExitCode));
  R:= TT3s4.EngIn(pFx, Wd, ['index', '--project', Wd + '\N\N.dpr', '--db', Wd + '\N.sqlite']);
  pRec.Add('F6 indexed N.dpr (uTrans absent)', (R.ExitCode = 0) and TFile.Exists(Wd + '\N.sqlite'), 'exit=' + IntToStr(R.ExitCode));
  for var C: string in ['A_nostamp', 'A_fail', 'A_noop', 'A_preview', 'A_tag', 'A_rebuild'] do
    TFile.Copy(Wd + '\A.sqlite', Wd + '\' + C + '.sqlite');
  TFile.Copy(Wd + '\T.sqlite', Wd + '\T_notag.sqlite');
  W(Wd + '\M\uLate.pas', ['unit uLate;', '', 'interface', '', 'implementation', '', 'end.']);
  TT3s4.PutAscii(Wd + '\M\M.dproj', MDproj(['uM.pas', 'uLate.pas']));
  for var C: string in ['M_preview', 'M_apply', 'M_noop'] do
    TFile.Copy(Wd + '\M.sqlite', Wd + '\' + C + '.sqlite');
  W(Wd + '\N\uTrans.pas', ['unit uTrans;', '', 'interface', '', 'implementation', '', 'end.']);
  for var C: string in ['N_preview', 'N_apply', 'N_noop'] do
    TFile.Copy(Wd + '\N.sqlite', Wd + '\' + C + '.sqlite');
  var Junk: TBytes;
  SetLength(Junk, 64);  // dl:ok magic-literal@b5de -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  FillChar(Junk[0], 64, $FF);  // dl:ok magic-literal@e79b -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  TFile.WriteAllBytes(Wd + '\bad.sqlite', Junk);
  var J: string:= Jw(Wd);
  W(Wd + '\owners.json', ['{ "indexes": { "sections": [',
    '  { "name": "A",   "include": ["' + J + '\\A\\A.dpr"], "db": "' + J + '\\A.sqlite" },',  // dl:ok hardcoded-absolute-path@4754 -- REVIEWED 2026-12-05 DTEST3: fixture manifest JSON text naming the scratch lab folder; inert text the engine reads back, no machine path is probed
    '  { "name": "T",   "include": ["' + J + '\\T\\T.dpr"], "db": "' + J + '\\T.sqlite" },',  // dl:ok hardcoded-absolute-path@3796 -- REVIEWED 2026-12-05 DTEST3: fixture manifest JSON text naming the scratch lab folder; inert text the engine reads back, no machine path is probed
    '  { "name": "LIB", "source": "registry-libraries", "platforms": ["Win64"], "db": "' + J + '\\LIB.sqlite" }', ']}}']);
  W(Wd + '\unknown.json', ['{ "indexes": { "sections": [',
    '  { "name": "A",   "include": ["' + J + '\\A\\A.dpr"], "db": "' + J + '\\A.sqlite" },',  // dl:ok hardcoded-absolute-path@4754 -- REVIEWED 2026-12-05 DTEST3: fixture manifest JSON text naming the scratch lab folder; inert text the engine reads back, no machine path is probed
    '  { "name": "A2",  "include": ["' + J + '\\A\\A.dpr"], "db": "' + UpperCase(J) + '\\A.SQLITE" },',  // dl:ok hardcoded-absolute-path@49d0 -- REVIEWED 2026-12-05 DTEST3: fixture manifest JSON text naming the scratch lab folder; inert text the engine reads back, no machine path is probed
    '  { "name": "BAD", "include": ["' + J + '\\T\\T.dpr"], "db": "' + J + '\\bad.sqlite" },',  // dl:ok hardcoded-absolute-path@f589 -- REVIEWED 2026-12-05 DTEST3: fixture manifest JSON text naming the scratch lab folder; inert text the engine reads back, no machine path is probed
    '  { "name": "MISS", "include": ["' + J + '\\T\\T.dpr"], "db": "' + J + '\\never-built.sqlite" }', ']}}']);  // dl:ok hardcoded-absolute-path@d104 -- REVIEWED 2026-12-05 DTEST3: fixture manifest JSON text naming the scratch lab folder; inert text the engine reads back, no machine path is probed
end;

function Eq(const pA, pB: string): Boolean;
begin
  Result:= SameText(pA, pB);
end;

function Stat(const pPath: string): string;
begin
  Result:= (if TFile.Exists(pPath) then IntToStr(TFile.GetSize(pPath)) + '|' + IntToStr(TFile.GetLastWriteTimeUtc(pPath).ToUnix) else 'absent');
end;

/// <summary>The runner's membership (M) and owner-discovery (O) checks.</summary>
procedure AddOwnerChecks(pRec: TC4Rec; H: TH; const pWd: string);
begin
  var ADpr: string:= pWd + '\A\A.dpr';
  pRec.Add('M1 the DB whose closure holds the file is a member', H.K('A') = 'member', H.K('A') + ' ' + H.K('A.reason'));
  pRec.Add('M2 ... also when the caller spells the path in another case', H.K('A_upper') = 'member', H.K('A_upper'));
  pRec.Add('M3 same unit NAME at another path is not a member', H.K('T') = 'notmember', H.K('T'));
  pRec.Add('M4 an unopenable DB is unknown, not notmember', H.K('bad') = 'unknown', H.K('bad'));
  pRec.Add('M5 ... and says why', H.K('bad.reason') <> '', H.K('bad.reason'));
  pRec.Add('M6 a DB file that does not exist is unknown', H.K('missing') = 'unknown', H.K('missing'));
  pRec.Add('M7 ... with reason "db file not found"', H.K('missing.reason') = 'db file not found', H.K('missing.reason'));
  pRec.Add('M8 a definite answer carries no reason', (H.K('A.reason') = '') and (H.K('T.reason') = ''));
  pRec.Add('M9 a DB mid --rebuild (rows cleared, walk not completed) is unknown, not notmember', H.K('A_rebuilding') = 'unknown', H.K('A_rebuilding') + ' ' + H.K('A_rebuilding.reason'));
  pRec.Add('M10 ... and says the rebuild is in progress', C4Rx(H.K('A_rebuilding.reason'), 'rebuild'), H.K('A_rebuilding.reason'));
  pRec.Add('M11 positive control: a completed index run makes it a member again', (H.K('A_rebuild.reindexed') = 'TRUE') and (H.K('A_rebuilt') = 'member'),
    H.K('A_rebuild.reindexed') + ' ' + H.K('A_rebuilt') + ' ' + H.K('A_rebuilt.reason'));
  pRec.Add('O1 every manifest DB for the platform is probed', H.K('probed') = '3', H.K('probed'));
  pRec.Add('O2 owners by full path, plan order (twin T excluded)', H.K('owners') = 'A,LIB', H.K('owners'));
  pRec.Add('O3 a library owner is kept and marked library', H.K('owner_kinds') = 'project,library', H.K('owner_kinds'));
  pRec.Add('O4 the project owner carries its project file', Eq(H.K('owner_projfile.0'), ADpr), H.K('owner_projfile.0'));
  pRec.Add('O5 a library owner has no project file', H.K('owner_projfile.1') = '', H.K('owner_projfile.1'));
  pRec.Add('O6 nothing unknown when every DB opened', H.K('unknown_count') = '0', H.K('unknown_count'));
  pRec.Add('O7 the preferred DB is listed first', H.K('owners_pref') = 'LIB,A', H.K('owners_pref'));
  pRec.Add('O8 the same DB under two spellings is probed once', H.K('u.probed') = '2', H.K('u.probed'));
  pRec.Add('O9 ... and owns once', H.K('u.owners') = 'A', H.K('u.owners'));
  pRec.Add('O10 an unreadable DB is reported unknown, not dropped', H.K('u.unknown_count') = '1', H.K('u.unknown_count'));
  pRec.Add('O11 ... as "dbpath: reason"', StartsText(pWd + '\bad.sqlite: ', H.K('u.unknown.0')) and (H.K('u.unknown.0').Length > (pWd + '\bad.sqlite: ').Length), H.K('u.unknown.0'));
  pRec.Add('O12 a configured DB whose file does not exist is NOT unknown (Ruling 14)', (H.K('u.unknown_count') = '1') and (H.K('u.probed') = '2'),
    H.K('u.unknown_count') + ' ' + H.K('u.probed'));
  pRec.Add('O13 ... it is listed unindexed as "section (dbpath)"', (H.K('u.unindexed_count') = '1') and Eq(H.K('u.unindexed.0'), 'MISS (' + pWd + '\never-built.sqlite)'),
    H.K('u.unindexed_count') + ' ' + H.K('u.unindexed.0'));
  pRec.Add('O14 ... and the probe did not create it', not TFile.Exists(pWd + '\never-built.sqlite'));
  pRec.Add('O15 every DB present -> nothing unindexed', H.K('unindexed_count') = '0', H.K('unindexed_count'));
end;

/// <summary>The runner's ChangedFilePaths (C) and RefreshOwner (R) checks.</summary>
procedure AddRefreshChecks(pRec: TC4Rec; H: TH; const pWd: string);
begin
  var Shared: string:= pWd + '\shared\uShared.pas';
  var ADpr: string:= pWd + '\A\A.dpr';
  pRec.Add('C1 a just-built DB has no changed files', H.K('r.changed_fresh') = '0', H.K('r.changed_fresh'));
  pRec.Add('C2 after an edit, the edited file is listed', H.K('r.changed_before') = '1', H.K('r.changed_before'));
  pRec.Add('C3 ... by its full path', Eq(H.K('r.changed_before.0'), Shared), H.K('r.changed_before.0'));
  pRec.Add('C4 the FULL list: 5 of 5 changed files', H.K('m.changed') = '5', H.K('m.changed'));
  pRec.Add('C5 ... same count as the probe, which keeps only 3 examples', (H.K('m.probe_changed') = '5') and (H.K('m.probe_examples') = '3'), H.K('m.probe_changed') + '/' + H.K('m.probe_examples'));
  pRec.Add('R1 a fresh owner is fresh', H.K('r.fresh') = 'fresh', H.K('r.fresh') + ' ' + H.K('r.fresh.reason'));
  pRec.Add('R2 ... with no reason and no reindex', (H.K('r.fresh.reason') = '') and (H.K('r.fresh.reindex_calls') = '0'), H.K('r.fresh.reason') + ' calls=' + H.K('r.fresh.reindex_calls'));
  pRec.Add('R3 a stale owner is reindexed (fresh_after=reindexed)', H.K('r.stale') = 'reindexed', H.K('r.stale') + ' ' + H.K('r.stale.reason'));
  pRec.Add('R4 ... once, as index --project <projectFile> --db <db>', (H.K('r.stale.reindex_calls') = '1') and Eq(H.K('r.stale.args'), ADpr + '|' + pWd + '\A.sqlite'),
    'calls=' + H.K('r.stale.reindex_calls') + ' args=' + H.K('r.stale.args'));
  pRec.Add('R5 ... and ChangedFilePaths is empty afterwards', H.K('r.changed_after') = '0', H.K('r.changed_after'));
  pRec.Add('R6 an unopenable DB is unverified', H.K('r.bad') = 'unverified', H.K('r.bad'));
  pRec.Add('R7 ... with the error as reason, and is never reindexed', (H.K('r.bad.reason') <> '') and (H.K('r.bad.reindex_calls') = '0'), H.K('r.bad.reason') + ' calls=' + H.K('r.bad.reindex_calls'));
  pRec.Add('R8 a DB file that does not exist is unverified, not created', (H.K('r.missing') = 'unverified') and (H.K('r.missing.reindex_calls') = '0') and not TFile.Exists(pWd + '\missing.sqlite'),
    H.K('r.missing') + ' calls=' + H.K('r.missing.reindex_calls'));
  pRec.Add('R9 a folder DB (no project file) is unverified', H.K('r.folder') = 'unverified', H.K('r.folder'));
  pRec.Add('R10 ... with the exact reason, and is never reindexed', (H.K('r.folder.reason') = 'no project file -- folder DBs are not reindexed by a rename') and (H.K('r.folder.reindex_calls') = '0'),
    H.K('r.folder.reason') + ' calls=' + H.K('r.folder.reindex_calls'));
  pRec.Add('R11 a reindex that reports failure leaves it unverified', (H.K('r.fail') = 'unverified') and Eq(H.K('r.fail.reason'), 'reindex failed: index --project ' + ADpr), H.K('r.fail') + ' ' + H.K('r.fail.reason'));
  pRec.Add('R12 a reindex that changes nothing: still stale, named, with the --rebuild hint (M5)', (H.K('r.noop') = 'unverified') and
    Eq(H.K('r.noop.reason'), 'still stale after reindex: ' + Shared + ' -- if this DB was once widened by a folder index, rebuild it: drag-lint index --project ' + ADpr + ' --db ' + pWd + '\A_noop.sqlite --rebuild'),
    H.K('r.noop') + ' ' + H.K('r.noop.reason'));
  pRec.Add('R13 a DB without its completed-run stamp is stale, not fresh', (H.K('r.nostamp') = 'unverified') and (H.K('r.nostamp.reindex_calls') = '1') and
    Eq(H.K('r.nostamp.reason'), 'still stale after reindex: index carries no indexed_at_unix stamp -- if this DB was once widened by a folder index, rebuild it: drag-lint index --project ' + ADpr + ' --db ' + pWd + '\A_nostamp.sqlite --rebuild'),
    H.K('r.nostamp') + ' calls=' + H.K('r.nostamp.reindex_calls') + ' ' + H.K('r.nostamp.reason'));
  pRec.Add('R14 a PREVIEW (no reindex callback) reports a stale owner stale (Ruling 12)', H.K('r.preview') = 'stale', H.K('r.preview') + ' ' + H.K('r.preview.reason'));
  pRec.Add('R15 ... with its changed-file count, and never reindexes', (H.K('r.preview.reason') = '1 changed file(s)') and (H.K('r.preview.reindex_calls') = '0'),
    H.K('r.preview.reason') + ' calls=' + H.K('r.preview.reindex_calls'));
  pRec.Add('R16 ... and the owner DB size+mtime are unchanged', H.K('r.preview.db_unchanged') = 'TRUE', H.K('r.preview.db_unchanged'));
  pRec.Add('R17 a stale folder DB in a preview is unverified, as on an apply', (H.K('r.previewfolder') = 'unverified') and (H.K('r.previewfolder.reason') = 'no project file -- folder DBs are not reindexed by a rename'),
    H.K('r.previewfolder') + ' ' + H.K('r.previewfolder.reason'));
  var TDpr: string:= pWd + '\T\T.dpr';
  var MDprojF: string:= pWd + '\M\M.dproj';
  var Late: string:= pWd + '\M\uLate.pas';
  pRec.Add('R18 an index stamped with ANOTHER project''s tag is unverified, never reindexed, with the exact reason', (H.K('r.wrongtag') = 'unverified') and (H.K('r.wrongtag.reindex_calls') = '0') and
    Eq(H.K('r.wrongtag.reason'), 'index was built from project A, not T.dpr -- rebuild it: drag-lint index --project ' + TDpr + ' --db ' + pWd + '\A_tag.sqlite --rebuild'),
    H.K('r.wrongtag') + ' calls=' + H.K('r.wrongtag.reindex_calls') + ' ' + H.K('r.wrongtag.reason'));
  pRec.Add('R19 a .dproj member missing from the index: a PREVIEW reports it stale, names it, never reindexes, writes nothing', (H.K('r.member') = 'stale') and (H.K('r.member.reindex_calls') = '0') and
    (H.K('r.member.db_unchanged') = 'TRUE') and Eq(H.K('r.member.reason'), '1 project member(s) not in the index: ' + Late),
    H.K('r.member') + ' calls=' + H.K('r.member.reindex_calls') + ' unchanged=' + H.K('r.member.db_unchanged') + ' ' + H.K('r.member.reason'));
  pRec.Add('R20 ... an APPLY reindexes it once and the owner is reindexed', (H.K('r.memberapply') = 'reindexed') and (H.K('r.memberapply.reindex_calls') = '1'),
    H.K('r.memberapply') + ' calls=' + H.K('r.memberapply.reindex_calls') + ' ' + H.K('r.memberapply.reason'));
  pRec.Add('R21 an EMPTY project_tag (pre-stamp index) is not a mismatch: fresh, no reindex', (H.K('r.notag') = 'fresh') and (H.K('r.notag.reindex_calls') = '0') and (H.K('r.notag.reason') = ''),
    H.K('r.notag') + ' calls=' + H.K('r.notag.reindex_calls') + ' ' + H.K('r.notag.reason'));
  pRec.Add('R22 a reindex that still leaves the member out: unverified, with the rebuild hint', (H.K('r.membernoop') = 'unverified') and (H.K('r.membernoop.reindex_calls') = '1') and
    Eq(H.K('r.membernoop.reason'), 'still missing after reindex: 1 project member(s) not in the index: ' + Late + ' -- rebuild it: drag-lint index --project ' + MDprojF + ' --db ' + pWd + '\M_noop.sqlite --rebuild'),
    H.K('r.membernoop') + ' calls=' + H.K('r.membernoop.reindex_calls') + ' ' + H.K('r.membernoop.reason'));
  var NDpr: string:= pWd + '\N\N.dpr';
  var Trans: string:= pWd + '\N\uTrans.pas';
  pRec.Add('R23 a unit reached only through a member''s uses, missing from the index: a PREVIEW reports it stale, names it, never reindexes, writes nothing', (H.K('r.trans') = 'stale') and
    (H.K('r.trans.reindex_calls') = '0') and (H.K('r.trans.db_unchanged') = 'TRUE') and Eq(H.K('r.trans.reason'), '1 project member(s) not in the index: ' + Trans),
    H.K('r.trans') + ' calls=' + H.K('r.trans.reindex_calls') + ' unchanged=' + H.K('r.trans.db_unchanged') + ' ' + H.K('r.trans.reason'));
  pRec.Add('R24 ... an APPLY reindexes it once and the owner is reindexed', (H.K('r.transapply') = 'reindexed') and (H.K('r.transapply.reindex_calls') = '1'),
    H.K('r.transapply') + ' calls=' + H.K('r.transapply.reindex_calls') + ' ' + H.K('r.transapply.reason'));
  pRec.Add('R25 a reindex that still leaves it out: unverified, with the rebuild hint', (H.K('r.transnoop') = 'unverified') and (H.K('r.transnoop.reindex_calls') = '1') and
    Eq(H.K('r.transnoop.reason'), 'still missing after reindex: 1 project member(s) not in the index: ' + Trans + ' -- rebuild it: drag-lint index --project ' + NDpr + ' --db ' + pWd + '\N_noop.sqlite --rebuild'),
    H.K('r.transnoop') + ' calls=' + H.K('r.transnoop.reindex_calls') + ' ' + H.K('r.transnoop.reason'));
end;

/// <summary>The runner's write-guard (G), one-file-two-spellings (P), at-write (AW) and library-member (LM) checks.</summary>
procedure AddWriteChecks(pRec: TC4Rec; H: TH);
begin
  pRec.Add('G1 every edit still holds its expected text: not stale', H.K('wg.fresh') = 'ok', H.K('wg.fresh'));
  pRec.Add('G2 ONE edit''s line moved on disk: the set is stale', H.K('wg.moved') = 'stale', H.K('wg.moved'));
  pRec.Add('G3 ... and the stale edit is named (file:line)', H.K('wg.moved.at') = 'wg2.pas:2', H.K('wg.moved.at'));
  pRec.Add('G4 a file that no longer exists is stale', H.K('wg.gone') = 'stale', H.K('wg.gone'));
  pRec.Add('P1 MergeEdits: the duplicate folds, the edit only B has survives', (H.K('wc.why') = '[]') and (H.K('wc.merged') = '2'), 'why=' + H.K('wc.why') + ' merged=' + H.K('wc.merged'));
  pRec.Add('P2 ... and every merged edit carries ONE spelling (the --file one)', H.K('wc.one_spelling') = 'TRUE', H.K('wc.one_spelling'));
  pRec.Add('P3 Apply: two spellings are one file group (1 file touched)', H.K('wc.touched') = '1', H.K('wc.touched'));
  pRec.Add('P4 ... both edits written', H.K('wc.text_ok') = 'TRUE', H.K('wc.text_ok'));
  pRec.Add('P5 ... and the .bak is the ORIGINAL bytes, written once', H.K('wc.bak_is_original') = 'TRUE', H.K('wc.bak_is_original'));
  pRec.Add('P6 RefusalOf: overlapping deletes under two spellings are refused', H.K('wc.overlap_refused') = 'TRUE', H.K('wc.overlap_refused'));
  pRec.Add('AW1 batch: only the stale plan is dropped, the other''s edits kept', H.K('aw.batch') = '1|1|1|01', H.K('aw.batch'));
  pRec.Add('AW2 single fix: one stale plan drops EVERY plan of the run, no edit kept', H.K('aw.single') = '2|0|1|11', H.K('aw.single'));
  pRec.Add('AW3 ... the collateral plan says why it was not written', C4Rx(H.K('aw.single.reason0'), 'all-or-nothing'), H.K('aw.single.reason0'));
  pRec.Add('AW4 ... and carries no edits', H.K('aw.single.edits0') = '0', H.K('aw.single.edits0'));
  pRec.Add('LM1 the member under a library root (any case / slash) is dropped, the rest kept', H.K('lm.count') = '2', H.K('lm.count') + ' [' + H.K('lm.kept') + ']');
  pRec.Add('LM2 ... a sibling folder sharing the root''s prefix is NOT library', H.K('lm.kept') = 'C:\P\App\Main.pas,C:\Projects\ArrayHelperX\Y.pas', H.K('lm.kept'));  // dl:ok hardcoded-absolute-path@32ea -- REVIEWED 2026-12-05 DTEST3: fixture manifest JSON text naming the scratch lab folder; inert text the engine reads back, no machine path is probed
  pRec.Add('LM3 no library roots: every member kept (positive control)', H.K('lm.noroots') = '2', H.K('lm.noroots'));
end;
procedure TDLT3s4RenameOwnersHarnessTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s4ownersharness');
  var RealBefore: string:= Stat(REAL_DB);
  var H: TH:= TH.Create(Fx);
  try
    var Wd: string:= BuildFixture(Fx, FRec);
    var Done: Boolean:= False;
    var Ex: string:= '';
    try
      H.Run;
      Done:= True;
    except
      on E: Exception do
        Ex:= E.ClassName + ': ' + E.Message;
    end;
    FRec.Add('H1 harness ran to completion', Done, Ex);
    AddOwnerChecks(FRec, H, Wd);
    AddRefreshChecks(FRec, H, Wd);
    AddWriteChecks(FRec, H);
    var RealAfter: string:= Stat(REAL_DB);
    FRec.Add('Z1 a real project DB was not touched (size+mtime)', RealBefore = RealAfter, RealBefore + ' -> ' + RealAfter);
  finally
    H.Free;
    Fx.Free;
  end;
end;

procedure TDLT3s4RenameOwnersHarnessTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s4RenameOwnersHarnessTest.T1RenameOwnersHarnessCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RenameOwnersHarnessCheck', ['F1 indexed A.dpr', 'F2 indexed T.dpr', 'F3 indexed shared\ as a library DB', 'F4 indexed many\ (5 units) as a library DB',
    'F5 indexed M.dproj', 'F6 indexed N.dpr (uTrans absent)', 'H1 harness ran to completion',
    'M1 the DB whose closure holds the file is a member', 'M2 ... also when the caller spells the path in another case', 'M3 same unit NAME at another path is not a member',
    'M4 an unopenable DB is unknown, not notmember', 'M5 ... and says why', 'M6 a DB file that does not exist is unknown', 'M7 ... with reason "db file not found"',
    'M8 a definite answer carries no reason', 'M9 a DB mid --rebuild (rows cleared, walk not completed) is unknown, not notmember', 'M10 ... and says the rebuild is in progress',
    'M11 positive control: a completed index run makes it a member again',
    'O1 every manifest DB for the platform is probed', 'O2 owners by full path, plan order (twin T excluded)', 'O3 a library owner is kept and marked library',
    'O4 the project owner carries its project file', 'O5 a library owner has no project file', 'O6 nothing unknown when every DB opened', 'O7 the preferred DB is listed first',
    'O8 the same DB under two spellings is probed once', 'O9 ... and owns once', 'O10 an unreadable DB is reported unknown, not dropped', 'O11 ... as "dbpath: reason"',
    'O12 a configured DB whose file does not exist is NOT unknown (Ruling 14)', 'O13 ... it is listed unindexed as "section (dbpath)"', 'O14 ... and the probe did not create it',
    'O15 every DB present -> nothing unindexed',
    'C1 a just-built DB has no changed files', 'C2 after an edit, the edited file is listed', 'C3 ... by its full path', 'C4 the FULL list: 5 of 5 changed files',
    'C5 ... same count as the probe, which keeps only 3 examples',
    'R1 a fresh owner is fresh', 'R2 ... with no reason and no reindex', 'R3 a stale owner is reindexed (fresh_after=reindexed)', 'R4 ... once, as index --project <projectFile> --db <db>',
    'R5 ... and ChangedFilePaths is empty afterwards', 'R6 an unopenable DB is unverified', 'R7 ... with the error as reason, and is never reindexed',
    'R8 a DB file that does not exist is unverified, not created', 'R9 a folder DB (no project file) is unverified', 'R10 ... with the exact reason, and is never reindexed',
    'R11 a reindex that reports failure leaves it unverified', 'R12 a reindex that changes nothing: still stale, named, with the --rebuild hint (M5)',
    'R13 a DB without its completed-run stamp is stale, not fresh', 'R14 a PREVIEW (no reindex callback) reports a stale owner stale (Ruling 12)',
    'R15 ... with its changed-file count, and never reindexes', 'R16 ... and the owner DB size+mtime are unchanged', 'R17 a stale folder DB in a preview is unverified, as on an apply',
    'R18 an index stamped with ANOTHER project''s tag is unverified, never reindexed, with the exact reason',
    'R19 a .dproj member missing from the index: a PREVIEW reports it stale, names it, never reindexes, writes nothing',
    'R20 ... an APPLY reindexes it once and the owner is reindexed', 'R21 an EMPTY project_tag (pre-stamp index) is not a mismatch: fresh, no reindex',
    'R22 a reindex that still leaves the member out: unverified, with the rebuild hint',
    'R23 a unit reached only through a member''s uses, missing from the index: a PREVIEW reports it stale, names it, never reindexes, writes nothing',
    'R24 ... an APPLY reindexes it once and the owner is reindexed', 'R25 a reindex that still leaves it out: unverified, with the rebuild hint',
    'G1 every edit still holds its expected text: not stale', 'G2 ONE edit''s line moved on disk: the set is stale', 'G3 ... and the stale edit is named (file:line)',
    'G4 a file that no longer exists is stale',
    'P1 MergeEdits: the duplicate folds, the edit only B has survives', 'P2 ... and every merged edit carries ONE spelling (the --file one)', 'P3 Apply: two spellings are one file group (1 file touched)',
    'P4 ... both edits written', 'P5 ... and the .bak is the ORIGINAL bytes, written once', 'P6 RefusalOf: overlapping deletes under two spellings are refused',
    'AW1 batch: only the stale plan is dropped, the other''s edits kept', 'AW2 single fix: one stale plan drops EVERY plan of the run, no edit kept',
    'AW3 ... the collateral plan says why it was not written', 'AW4 ... and carries no edits',
    'LM1 the member under a library root (any case / slash) is dropped, the rest kept', 'LM2 ... a sibling folder sharing the root''s prefix is NOT library',
    'LM3 no library roots: every member kept (positive control)', 'Z1 a real project DB was not touched (size+mtime)']);
  TDUnitX.RegisterTestFixture(TDLT3s4RenameOwnersHarnessTest);

end.
