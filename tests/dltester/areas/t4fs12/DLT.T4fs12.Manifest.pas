unit DLT.T4fs12.Manifest;

/// <summary>Twin of run_manifest.ps1 (DTEST4F slice 12, 1.68/1.69, under the parity gate): the manifest / ignore-files / closure smoke test of the indexer. The manifest dry-run plan and the selftests (manifest-merge, section-db, glob, ignore), the 30 s ignore-walk stress guard, the Proj / SQL folder-tree indexes with ignore files and excludes, the project closure, the manifest build `index --all --only` (serial and `--jobs 3`), the DB selection and the 32-bit size guard, `resolve-dbs`, the `--max-file-kb` guard, and (1.20.4 T4) a MALFORMED manifest naming the bad key: via --config, as a malformed LOCAL .drag-lint.json in an isolated engine copy (readers warn, writers refuse), the defaults keys, and `register-project` against a manifest with a wrong-typed leaf.</summary>
/// <remarks>Twin of run_manifest.ps1, check for check (101 labels, loop-free). The runner's fixture folders tests\fixtures\manifest and tests\fixtures\ignore-stress are copied into the test's scratch folder (the runner writes OUT\ beside the fixture; the twin beside the copy), so the manifest's relative paths and outDir resolve there. The isolated engine copies (exe, every dll beside it, rules\) live in the scratch folder with their own drag-lint.json, exactly as the runner's %TEMP% copies; the private engine under test has no manifest of its own. Stdout-only checks use StdOut, 2>&1 checks use stdout + stderr, the Invoke-Split checks use stderr alone. The ignore-stress run has the runner's 30 s hard cap. No real DB is read or written. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_manifest.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12ManifestTest = class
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
    procedure T1ManifestCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common;

const
  M01 = 'dry-run exits 0';
  M02 = 'plan is json';
  M03 = 'section Proj';
  M04 = 'section SQL';
  M05 = 'settings parsed';
  M06 = 'manifest-merge keeps global currentProjectsIndexing';
  M07 = 'section-db selftest (derived _D-RAG path)';
  M08 = 'glob selftest';
  M09 = 'ignore-files selftest';
  M10 = 'ignore-stress completes (no hang/segfault)';
  M11 = 'ignore-stress indexed deep ios/sub file';
  M12 = 'ignore-stress dropped "* - Copy*" file';
  M13 = 'ignore-stress kept hg-regexp-line file';
  M14 = 'proj keep.pas indexed';
  M15 = 'proj drop.log NOT indexed';
  M16 = 'proj build/ pruned';
  M17 = 'proj sub/a.tmp ignored';
  M18 = 'proj sub/keep.tmp kept';
  M19 = 'proj Unit_OLD excluded';
  M20 = 'proj sub/b.pas indexed';
  M21 = 'sql keeps MS*.SQL';
  M22 = 'sql drops .pas';
  M23 = 'sql drops non-MS .SQL';
  M24 = 'closure has uAlpha';
  M25 = 'closure has uBeta';
  M26 = 'closure has uGamma (transitive)';
  M27 = 'closure has inc';
  M28 = 'closure has uStale (referenced)';
  M29 = 'orphan excluded';
  M30 = 'stale match warned';
  M31 = 'plan lib expands Win32';
  M32 = 'plan lib expands Win64';
  M33 = 'plan Proj mode folderTree';
  M34 = 'plan All dedups proj root';
  M35 = 'index --only exits 0';
  M36 = 'manifest built Proj.sqlite';
  M37 = 'manifest built SQL.sqlite';
  M38 = 'manifest built All.sqlite';
  M39 = 'manifest Proj keep.pas';
  M40 = 'manifest SQL MS only';
  M41 = 'index --only Proj exits 0';
  M42 = 'parallel build exits 0';
  M43 = 'parallel built Proj';
  M44 = 'parallel built SQL';
  M45 = 'parallel built All';
  M46 = 'parallel Proj has keep.pas';
  M47 = 'dbselect includes Proj';
  M48 = 'dbselect includes library-Win64';
  M49 = 'dbselect excludes library-Win32';
  M50 = 'size guard warns';
  M51 = 'resolve-dbs lists Proj';
  M52 = 'resolve-dbs --json is array';
  M53 = 'size-guard index exits 0';
  M54 = 'size-guard prints SKIP for Huge.inc';
  M55 = 'size-guard: Huge.inc NOT in index';
  M56 = 'bad indexes: exit non-zero';
  M57 = 'bad indexes: stderr names the key and types';
  M58 = 'bad indexes: no class-typecast text';
  M59 = 'bad bool: exit non-zero';
  M60 = 'bad bool: stderr names the key PATH';
  M61 = 'bad syntax: exit non-zero';
  M62 = 'bad syntax: stderr says it is not valid JSON';
  M63 = 'setup: index --project builds the owner DB';
  M64 = 'setup: index --project --db builds DB y';
  M65 = 'isolation: resolve-dbs names only the scratch section';
  M66 = 'read verb (resolve-dbs) still runs: exit 0';
  M67 = 'read verb warns, naming the key';
  M68 = 'local bad: index --all REFUSES (exit 2)';
  M69 = 'local bad: index --all names the key';
  M70 = 'local bad: the GLOBAL plan did not run';
  M71 = 'local bad: index <folder> (no --db) REFUSES';
  M72 = 'local bad: index <folder> names the key';
  M73 = 'local bad: index <folder> wrote no DB';
  M74 = 'local bad: index <folder> warns ONCE';
  M75 = 'local bad: index --project (no --db) REFUSES';
  M76 = 'local bad: index --project names the key';
  M77 = 'local bad: index --project wrote no DB';
  M78 = 'local bad: index --project warns ONCE';
  M79 = 'local bad: index --project --db REFUSES too';
  M80 = 'local bad: index --project --db wrote no DB';
  M81 = 'local bad: refresh-findings --db PROCEEDS';
  M82 = 'local bad: refresh-findings (no --db) REFUSES';
  M83 = 'local bad: refresh-findings names the key';
  M84 = 'local bad: compile-check says it will not cache';
  M85 = 'local bad: compile-check left the owner DB untouched';
  M86 = 'local bad: compile-check prints no generic --db advice';
  M87 = 'defaults bad bool: a reader still runs (exit 0)';
  M88 = 'defaults bad bool: the warning names the key';
  M89 = 'defaults bad bool: a writer REFUSES (exit 2)';
  M90 = 'defaults bad bool: the refusal names the key';
  M91 = 'defaults bad bool: compile-check says it will not cache';
  M92 = 'defaults bad bool: compile-check gives no --db advice';
  M93 = 'defaults bad bool: compile-check left the DB untouched';
  M94 = 'defaults bad number: a reader still runs (exit 0)';
  M95 = 'defaults bad number: the warning names the key';
  M96 = 'control: good local -> index --all --dry-run exit 0';
  M97 = 'control: good local -> the plan names IsoSrc';
  M98 = 'control: good local -> no WARNING';
  M99 = 'register-project --apply REFUSES (exit 2)';
  M100 = 'register-project names the key path';
  M101 = 'register-project left the manifest byte-identical';

  AllIds: array[0..100] of string = (M01, M02, M03, M04, M05, M06, M07, M08, M09, M10, M11, M12, M13, M14, M15, M16, M17, M18, M19, M20,
    M21, M22, M23, M24, M25, M26, M27, M28, M29, M30, M31, M32, M33, M34, M35, M36, M37, M38, M39, M40, M41, M42, M43, M44, M45, M46, M47, M48, M49, M50,
    M51, M52, M53, M54, M55, M56, M57, M58, M59, M60, M61, M62, M63, M64, M65, M66, M67, M68, M69, M70, M71, M72, M73, M74, M75, M76, M77, M78, M79, M80,
    M81, M82, M83, M84, M85, M86, M87, M88, M89, M90, M91, M92, M93, M94, M95, M96, M97, M98, M99, M100, M101);

  BadIndexes = 'indexes: expected object, got array';
  WarnParse = 'WARNING: could not parse config at';

type
  /// <summary>The script state: the scratch folder, the fixture copies and the engine in use.</summary>
  TManifestScript = class  // dl:ok high-response@c5e2 -- REVIEWED 2026-12-09 DTEST4F: one script class transcribing the sections of the runner; each part is a small method
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FExe: string;
    function Fxd(const pName: string): string;
    function Go(const pArgs: array of string; const pCwd: string = ''): TDLProcResult;
    function CopyEngine(const pDir: string; pWithRules: Boolean): string;
    function Stamp(const pPath: string): string;
    procedure SetManifest(const pPath, pJson: string);
    procedure RunPlan;
    procedure RunSelftests;
    procedure RunIgnoreStress;
    procedure RunFolderIndexes;
    procedure RunClosureAndPlan;
    procedure RunManifestBuild;
    procedure RunDbSelect;
    procedure RunSizeGuard;
    procedure RunMalformed;
    procedure RunLocalBad;
    procedure RunRegisterProject;
  public
    /// <summary>Creates the script over a recorder and a scratch folder.</summary>
    /// <param name="pRec">The recorder (not owned).</param>
    /// <param name="pFx">The scratch folder (not owned).</param>
    constructor Create(pRec: TC4Rec; pFx: TC4Fx);
    /// <summary>Runs every section of the runner in its order.</summary>
    procedure Run;
  end;

constructor TManifestScript.Create(pRec: TC4Rec; pFx: TC4Fx);
begin
  inherited Create;
  FRec:= pRec;
  FFx:= pFx;
  FExe:= TDLPaths.EngineExe;
end;

function TManifestScript.Fxd(const pName: string): string;
begin
  Result:= FFx.P('fx\' + pName);
end;

function TManifestScript.Go(const pArgs: array of string; const pCwd: string): TDLProcResult;
begin
  Result:= TDLProcess.Run(FExe, pArgs, pCwd);
end;

/// <summary>Copies the engine (exe, every dll beside it, rules\ when asked and present) into pDir; the runners' isolated engine copy.</summary>
function TManifestScript.CopyEngine(const pDir: string; pWithRules: Boolean): string;  // dl:ok boolean-flag-parameter@8e08, method-could-be-static@8e08 -- REVIEWED 2026-12-09 DTEST4F: a two-way switch of one private helper transcribed from the runner (rules copy / drop of the runner); two routines would duplicate the copy; REVIEWED 2026-12-09 DTEST4F: a private step of the script class kept beside its callers like the runner helper function it transcribes; the steps share script state by design
begin
  TDirectory.CreateDirectory(pDir);
  Result:= TPath.Combine(pDir, 'drag-lint.exe');
  var Src: string:= TPath.GetDirectoryName(TDLPaths.EngineExe);
  TFile.Copy(TDLPaths.EngineExe, Result, True);
  for var D: string in TDirectory.GetFiles(Src, '*.dll') do
    TFile.Copy(D, TPath.Combine(pDir, TPath.GetFileName(D)), True);
  if pWithRules and TDirectory.Exists(TPath.Combine(Src, 'rules')) then
    TDirectory.Copy(TPath.Combine(Src, 'rules'), TPath.Combine(pDir, 'rules'));
end;

/// <summary>The runners' Get-FileStamp: length, last-write ticks and SHA256 of a file, or 'absent'.</summary>
function TManifestScript.Stamp(const pPath: string): string;  // dl:ok method-could-be-static@91d6 -- REVIEWED 2026-12-09 DTEST4F: a private step of the script class kept beside its callers like the runner helper function it transcribes; the steps share script state by design
begin
  if not TFile.Exists(pPath) then
    Exit('absent');
  var Bytes: TBytes:= TFile.ReadAllBytes(pPath);
  var H: THashSHA2:= THashSHA2.Create(SHA256);
  H.Update(Bytes);
  Result:= IntToStr(Length(Bytes)) + '|' + FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTimeUtc(pPath), TFormatSettings.Invariant) + '|' + H.HashAsString;
end;

procedure TManifestScript.SetManifest(const pPath, pJson: string);  // dl:ok method-could-be-static@7743 -- REVIEWED 2026-12-09 DTEST4F: a private step of the script class kept beside its callers like the runner helper function it transcribes; the steps share script state by design
begin
  TFile.WriteAllText(pPath, pJson.Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.ASCII);
end;

procedure TManifestScript.RunPlan;
begin
  // STDOUT ONLY for every JSON-SHAPE assertion (the ones that look at the first character).
  var Dry: TDLProcResult:= Go(['index', '--all', '--dry-run', '--json', '--config', Fxd('global.drag-lint.json')]);
  var Plan: string:= Dry.StdOut;
  FRec.Add(M01, Dry.ExitCode = 0, 'exit=' + IntToStr(Dry.ExitCode));
  FRec.Add(M02, Plan.TrimLeft.StartsWith('{') or Plan.TrimLeft.StartsWith('['), Plan);
  FRec.Add(M03, C4Rx(Plan, '"name"\s*:\s*"Proj"'), Plan);
  FRec.Add(M04, C4Rx(Plan, '"name"\s*:\s*"SQL"'), Plan);
  FRec.Add(M05, C4Rx(Plan, '"currentProjectsIndexing"\s*:\s*"perProject"'), Plan);
end;

procedure TManifestScript.RunSelftests;
begin
  FRec.Add(M06, C4Rx(Go(['selftest', 'manifest-merge']).Both, 'MERGE-OK'));
  FRec.Add(M07, C4Rx(Go(['selftest', 'section-db']).Both, 'SECTIONDB-OK'));
  FRec.Add(M08, C4Rx(Go(['selftest', 'glob']).Both, 'GLOB-OK'));
  FRec.Add(M09, C4Rx(Go(['selftest', 'ignore', '--dir', Fxd('proj')]).Both, 'IGNORE-OK'));
end;

/// <summary>Regression (v0.46): the ignore-walk must COMPLETE quickly on real-world ignore content; a hard 30 s wall-clock cap fails the check instead of hanging.</summary>
procedure TManifestScript.RunIgnoreStress;
begin
  var Sdb: string:= TT4fDb.Guard(FFx.P('draglint_ignore_stress.sqlite'));
  var R: TDLProcResult:= TDLProcess.Run(FExe, ['index', FFx.P('ignore-stress'), '--db', Sdb, '--use-ignore'], '', 30000);  // dl:ok large-magic-number@12d0 -- REVIEWED 2026-12-09 DTEST4F: the runner own line number of its check, transcribed 1:1 for parity
  if R.TimedOut then
  begin
    FRec.Add(M10, False, 'TIMED OUT (>30s)');
    Exit;
  end;
  FRec.Add(M10, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
  var Sf3: string:= Go(['selftest', 'files', '--db', Sdb]).Both;
  FRec.Add(M11, C4Rx(Sf3, 'uDeep\.pas'), Sf3);
  FRec.Add(M12, not C4Rx(Sf3, 'Foo - Copy'), Sf3);
  FRec.Add(M13, C4Rx(Sf3, 'uMSCLIST_OLD'), Sf3);
end;

procedure TManifestScript.RunFolderIndexes;
begin
  var Proj: string:= Fxd('proj');
  var OutDir: string:= Fxd('OUT');
  if TDirectory.Exists(OutDir) then
    TDirectory.Delete(OutDir, True);
  TDirectory.CreateDirectory(OutDir);
  Go(['index', Proj, '--db', TT4fDb.Guard(OutDir + '\Proj.sqlite'), '--use-ignore', '--exclude', '*_OLD*.pas']);
  var Pf: string:= Go(['selftest', 'files', '--db', OutDir + '\Proj.sqlite']).Both;
  FRec.Add(M14, C4Rx(Pf, 'keep\.pas'), Pf);
  FRec.Add(M15, not C4Rx(Pf, 'drop\.log'), Pf);
  FRec.Add(M16, not C4Rx(Pf, '[\\/]build[\\/]'), Pf);
  FRec.Add(M17, not C4Rx(Pf, 'a\.tmp'), Pf);
  FRec.Add(M18, C4Rx(Pf, 'keep\.tmp'), Pf);
  FRec.Add(M19, not C4Rx(Pf, '_OLD'), Pf);
  FRec.Add(M20, C4Rx(Pf, 'b\.pas'), Pf);
  Go(['index', Fxd('sql'), '--db', TT4fDb.Guard(OutDir + '\SQL.sqlite'), '--include-only', 'MS*.SQL']);
  var Sf: string:= Go(['selftest', 'files', '--db', OutDir + '\SQL.sqlite']).Both;
  FRec.Add(M21, C4Rx(Sf, 'MSData\.SQL'), Sf);
  FRec.Add(M22, not C4Rx(Sf, 'scratch\.pas'), Sf);
  FRec.Add(M23, not C4Rx(Sf, 'notes\.SQL'), Sf);
end;

procedure TManifestScript.RunClosureAndPlan;
begin
  var Cl: string:= Go(['selftest', 'closure', '--project', Fxd('app\App.dpr'), '--exclude', 'uStale*.pas']).Both;
  FRec.Add(M24, C4Rx(Cl, 'uAlpha\.pas'), Cl);
  FRec.Add(M25, C4Rx(Cl, 'uBeta\.pas'), Cl);
  FRec.Add(M26, C4Rx(Cl, 'uGamma\.pas'), Cl);
  FRec.Add(M27, C4Rx(Cl, 'uAlpha\.inc'), Cl);
  FRec.Add(M28, C4Rx(Cl, 'uStale\.pas'), Cl);
  FRec.Add(M29, not C4Rx(Cl, 'uOrphan\.pas'), Cl);
  FRec.Add(M30, C4Rx(Cl, 'WARN.*uStale\.pas'), Cl);
  var Plan2: string:= Go(['index', '--all', '--dry-run', '--json', '--config', Fxd('global.drag-lint.json')]).StdOut;
  FRec.Add(M31, C4Rx(Plan2, 'library-Win32\.sqlite'), Plan2);
  FRec.Add(M32, C4Rx(Plan2, 'library-Win64\.sqlite'), Plan2);
  FRec.Add(M33, C4Rx(Plan2, '"name"\s*:\s*"Proj"[\s\S]*?"mode"\s*:\s*"folderTree"'), Plan2);
  FRec.Add(M34, C4Rx(Plan2, '"name"\s*:\s*"All"[\s\S]*?"dedupExcludeRoots"[\s\S]*?proj'), Plan2);
end;

/// <summary>Task 7 and Task 8: the manifest build (folder-tree + dedup, never the Library section), the single-section filter and the parallel --jobs build.</summary>
procedure TManifestScript.RunManifestBuild;
begin
  var Cfg: string:= Fxd('global.drag-lint.json');
  var R: TDLProcResult:= Go(['index', '--all', '--only', 'Proj,SQL,All', '--config', Cfg]);
  FRec.Add(M35, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
  FRec.Add(M36, TFile.Exists(Fxd('OUT\Proj.sqlite')));
  FRec.Add(M37, TFile.Exists(Fxd('OUT\SQL.sqlite')));
  FRec.Add(M38, TFile.Exists(Fxd('OUT\All.sqlite')));
  var Pf2: string:= Go(['selftest', 'files', '--db', Fxd('OUT\Proj.sqlite')]).Both;
  FRec.Add(M39, C4Rx(Pf2, 'keep\.pas'), Pf2);
  var Sf2: string:= Go(['selftest', 'files', '--db', Fxd('OUT\SQL.sqlite')]).Both;
  FRec.Add(M40, C4Rx(Sf2, 'MSData\.SQL'), Sf2);
  R:= Go(['index', '--all', '--only', 'Proj', '--config', Cfg]);
  FRec.Add(M41, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
  for var F: string in TDirectory.GetFiles(Fxd('OUT'), '*.sqlite') do
    TFile.Delete(F);
  R:= Go(['index', '--all', '--jobs', '3', '--only', 'Proj,SQL,All', '--config', Cfg]);
  FRec.Add(M42, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
  FRec.Add(M43, TFile.Exists(Fxd('OUT\Proj.sqlite')));
  FRec.Add(M44, TFile.Exists(Fxd('OUT\SQL.sqlite')));
  FRec.Add(M45, TFile.Exists(Fxd('OUT\All.sqlite')));
  var Ppf: string:= Go(['selftest', 'files', '--db', Fxd('OUT\Proj.sqlite')]).Both;
  FRec.Add(M46, C4Rx(Ppf, 'keep\.pas'), Ppf);
end;

/// <summary>Task 9 and Task 10: manifest-driven DB selection, the 32-bit size guard and the resolve-dbs command.</summary>
procedure TManifestScript.RunDbSelect;
begin
  var Cfg: string:= Fxd('global.drag-lint.json');
  var Sel: string:= Go(['selftest', 'dbselect', '--platform', 'Win64', '--config', Cfg]).Both;
  FRec.Add(M47, C4Rx(Sel, 'Proj\.sqlite'), Sel);
  FRec.Add(M48, C4Rx(Sel, 'library-Win64\.sqlite'), Sel);
  FRec.Add(M49, not C4Rx(Sel, 'library-Win32\.sqlite'), Sel);
  // size guard: force the 32-bit branch + threshold 0 against a DB built earlier in this run (Proj.sqlite).
  var G: string:= Go(['query', '--name', 'X', '--db', Fxd('OUT\Proj.sqlite'), '--force32', '--size-guard-mb', '0']).Both;
  FRec.Add(M50, C4Rx(G, 'WARNING.*Win64|size guard|may run out of memory'), G);
  var Rd: string:= Go(['resolve-dbs', '--platform', 'Win64', '--config', Cfg]).Both;
  FRec.Add(M51, C4Rx(Rd, 'Proj\.sqlite'), Rd);
  var Rdj: string:= Go(['resolve-dbs', '--platform', 'Win64', '--config', Cfg, '--json']).StdOut;
  FRec.Add(M52, Rdj.TrimLeft.StartsWith('['), Rdj);
end;

/// <summary>v0.46: file-size guard (--max-file-kb 1 skips Huge.inc).</summary>
procedure TManifestScript.RunSizeGuard;
begin
  var BigDb: string:= TT4fDb.Guard(FFx.P('draglint_sizetest.sqlite'));
  var BigOut: TDLProcResult:= Go(['index', Fxd('big'), '--db', BigDb, '--max-file-kb', '1']);
  FRec.Add(M53, BigOut.ExitCode = 0, 'exit=' + IntToStr(BigOut.ExitCode));
  FRec.Add(M54, C4Rx(BigOut.Both, 'SKIP.*Huge\.inc'), BigOut.Both);
  var Bgf: string:= Go(['selftest', 'files', '--db', BigDb]).Both;
  FRec.Add(M55, not C4Rx(Bgf, 'Huge\.inc'), Bgf);
end;

/// <summary>1.20.4 T4: a malformed manifest via --config names the bad key and the write verb refuses it.</summary>
procedure TManifestScript.RunMalformed;
begin
  var R: TDLProcResult:= Go(['index', '--all', '--dry-run', '--config', Fxd('bad-indexes-array.json')]);
  FRec.Add(M56, R.ExitCode <> 0, 'exit=' + IntToStr(R.ExitCode));
  FRec.Add(M57, C4Rx(R.StdErr, BadIndexes), R.StdErr);
  FRec.Add(M58, not C4Rx(R.StdErr, 'Invalid class typecast'), R.StdErr);
  R:= Go(['index', '--all', '--dry-run', '--config', Fxd('bad-bool-type.json')]);
  FRec.Add(M59, R.ExitCode <> 0, 'exit=' + IntToStr(R.ExitCode));
  FRec.Add(M60, C4Rx(R.StdErr, 'indexes\.sections\[1\]\.sqlOnlyMS: expected boolean, got string'), R.StdErr);
  R:= Go(['index', '--all', '--dry-run', '--config', Fxd('bad-syntax.json')]);
  FRec.Add(M61, R.ExitCode <> 0, 'exit=' + IntToStr(R.ExitCode));
  FRec.Add(M62, C4Rx(R.StdErr, 'not valid JSON'), R.StdErr);
end;

/// <summary>The LOCAL-override cases: an ENGINE COPY with its OWN drag-lint.json run from a scratch CWD, so the shared engine manifest is never consulted.</summary>
procedure TManifestScript.RunLocalBad;
var
  Iso, IsoSrc, IsoCwd, IsoOut, OwnerDb, OwnerBefore: string;
  R: TDLProcResult;
  Warns: Integer;
begin
  Iso:= FFx.P('iso');
  IsoSrc:= Iso + '\src';
  IsoCwd:= Iso + '\work';
  IsoOut:= Iso + '\out';
  OwnerDb:= TT4fDb.Guard(Iso + '\owner\IsoOwner.sqlite');
  TDirectory.CreateDirectory(IsoSrc);
  TDirectory.CreateDirectory(IsoCwd);
  TDirectory.CreateDirectory(IsoOut);
  var SavedExe: string:= FExe;
  FExe:= CopyEngine(Iso + '\eng', True);
  try
    SetManifest(Iso + '\eng\drag-lint.json', '{"settings":{"defaultPlatform":"Win64","maxJobs":1},"indexes":{"outDir":"' + IsoOut.Replace('\', '\\') +
      '","sections":[{"name":"IsoSrc","include":["' + IsoSrc.Replace('\', '\\') + '"]},{"name":"IsoOwner","include":["' + (IsoSrc + '\Iso.dpr').Replace('\', '\\') +
      '"],"db":"' + OwnerDb.Replace('\', '\\') + '"}]}}');
    FFx.Put('iso\src\UIso.pas', 'unit UIso;'#10'interface'#10'procedure IsoProc;'#10'implementation'#10'procedure IsoProc;'#10'begin'#10'end;'#10'end.');
    FFx.Put('iso\src\Iso.dpr', 'program Iso;'#10'uses UIso in ''UIso.pas'';'#10'begin'#10'end.');
    // SETUP, while NO local file exists yet: the owner's DB (through the manifest) and a second DB for the explicit --db cases.
    R:= Go(['index', '--project', IsoSrc + '\Iso.dpr'], IsoCwd);
    FRec.Add(M63, (R.ExitCode = 0) and TFile.Exists(OwnerDb), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
    R:= Go(['index', '--project', IsoSrc + '\Iso.dpr', '--db', TT4fDb.Guard(Iso + '\y\Iso.sqlite')], IsoCwd);
    FRec.Add(M64, (R.ExitCode = 0) and TFile.Exists(Iso + '\y\Iso.sqlite'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
    // The bad local file sits ABOVE both the CWD and the index target, so both manifest walks find it.
    TFile.Copy(Fxd('bad-indexes-array.json'), Iso + '\.drag-lint.json', True);
    R:= Go(['resolve-dbs', '--platform', 'Win64'], IsoCwd);
    FRec.Add(M65, C4Rx(R.StdOut, 'IsoSrc') and not C4Rx(R.StdOut, 'Micronite|ORM3'), R.StdOut);
    FRec.Add(M66, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add(M67, C4Rx(R.StdErr, 'WARNING: could not parse config at .*\.drag-lint\.json: indexes: expected object, got array'), R.StdErr);
    R:= Go(['index', '--all', '--dry-run'], IsoCwd);
    FRec.Add(M68, R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add(M69, C4Rx(R.StdErr, BadIndexes), R.StdErr);
    FRec.Add(M70, not C4Rx(R.StdOut, 'IsoSrc'), R.StdOut);
    R:= Go(['index', IsoSrc], IsoCwd);
    FRec.Add(M71, R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add(M72, C4Rx(R.StdErr, BadIndexes), R.StdErr);
    FRec.Add(M73, not TFile.Exists(IsoOut + '\IsoSrc.sqlite') and not TDirectory.Exists(IsoSrc + '\_D-RAG'));
    Warns:= TRegEx.Matches(R.StdErr, WarnParse, [roIgnoreCase]).Count;
    FRec.Add(M74, Warns = 1, 'warnings=' + IntToStr(Warns));
    OwnerBefore:= Stamp(OwnerDb);
    R:= Go(['index', '--project', IsoSrc + '\Iso.dpr'], IsoCwd);
    FRec.Add(M75, R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add(M76, C4Rx(R.StdErr, BadIndexes), R.StdErr);
    FRec.Add(M77, not TDirectory.Exists(IsoSrc + '\_D-RAG') and (Stamp(OwnerDb) = OwnerBefore));
    Warns:= TRegEx.Matches(R.StdErr, WarnParse, [roIgnoreCase]).Count;
    FRec.Add(M78, Warns = 1, 'warnings=' + IntToStr(Warns));
    // BOTH SIDES OF THE EXPLICIT --db RULE: index still reads the manifest (the size guard), so it refuses even with --db;
    // refresh-findings with --db never consults the manifest for its DB, so it goes ahead.
    R:= Go(['index', '--project', IsoSrc + '\Iso.dpr', '--db', TT4fDb.Guard(Iso + '\explicit\Iso.sqlite')], IsoCwd);
    FRec.Add(M79, R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add(M80, not TFile.Exists(Iso + '\explicit\Iso.sqlite'));
    R:= Go(['refresh-findings', '--project', IsoSrc + '\Iso.dpr', '--db', TT4fDb.Guard(Iso + '\y\Iso.sqlite')], IsoCwd);
    FRec.Add(M81, not C4Rx(R.StdErr, 'refusing to write') and (R.ExitCode <> 2), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
    R:= Go(['refresh-findings', '--project', IsoSrc + '\Iso.dpr'], IsoCwd);
    FRec.Add(M82, R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add(M83, C4Rx(R.StdErr, BadIndexes), R.StdErr);
    // compile-check COMPUTES but does not CACHE: the half-parsed manifest names IsoOwner as the unique owner, exactly the write the refusal stops.
    OwnerBefore:= Stamp(OwnerDb);
    R:= Go(['compile-check', IsoSrc + '\Iso.dpr'], IsoCwd);
    FRec.Add(M84, C4Rx(R.StdErr, 'manifest could not be parsed .*indexes: expected object, got array.*will not be cached'), R.StdErr);
    FRec.Add(M85, Stamp(OwnerDb) = OwnerBefore);
    FRec.Add(M86, not C4Rx(R.StdErr, 'Pass --db to cache'), R.StdErr);
    // THE .drag-lint.json DEFAULTS KEYS (LoadConfigDefaults reads the same file).
    SetManifest(Iso + '\.drag-lint.json', '{ "docs": { "captureLooseComments": "yes" } }');
    R:= Go(['resolve-dbs', '--platform', 'Win64'], IsoCwd);
    FRec.Add(M87, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
    FRec.Add(M88, C4Rx(R.StdErr, 'WARNING: could not parse config at .*\.drag-lint\.json: docs\.captureLooseComments: expected boolean, got string'), R.StdErr);
    R:= Go(['index', '--all', '--dry-run'], IsoCwd);
    FRec.Add(M89, R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add(M90, C4Rx(R.StdErr, 'refusing to write -- the manifest could not be parsed: .*docs\.captureLooseComments: expected boolean, got string'), R.StdErr);
    OwnerBefore:= Stamp(OwnerDb);
    R:= Go(['compile-check', IsoSrc + '\Iso.dpr', '--db', OwnerDb], IsoCwd);
    FRec.Add(M91, C4Rx(R.StdErr, 'defaults could not be parsed .*docs\.captureLooseComments: expected boolean, got string.*will not be cached'), R.StdErr);
    FRec.Add(M92, not C4Rx(R.StdErr, 'Pass --db to cache'), R.StdErr);
    FRec.Add(M93, Stamp(OwnerDb) = OwnerBefore);
    SetManifest(Iso + '\.drag-lint.json', '{ "watch": { "interval": "fast" } }');
    R:= Go(['resolve-dbs', '--platform', 'Win64'], IsoCwd);
    FRec.Add(M94, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
    FRec.Add(M95, C4Rx(R.StdErr, 'watch\.interval: expected number, got string'), R.StdErr);
    // POSITIVE CONTROL: the same runs with a well-formed local file go ahead, so the refusals above are about the malformed file and nothing else.
    SetManifest(Iso + '\.drag-lint.json', '{ "settings": { "defaultPlatform": "Win64" } }');
    R:= Go(['index', '--all', '--dry-run'], IsoCwd);
    FRec.Add(M96, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
    FRec.Add(M97, C4Rx(R.StdOut, 'IsoSrc'), R.StdOut);
    FRec.Add(M98, not C4Rx(R.StdErr, 'could not parse config'), R.StdErr);
  finally
    FExe:= SavedExe;
  end;
end;

/// <summary>register-project WRITES the manifest; asked of a manifest Load had to SKIP it must refuse and leave the manifest byte-identical.</summary>
procedure TManifestScript.RunRegisterProject;
begin
  var Reg: string:= FFx.P('reg');
  TDirectory.CreateDirectory(Reg + '\src');
  TDirectory.CreateDirectory(Reg + '\work');
  var SavedExe: string:= FExe;
  FExe:= CopyEngine(Reg + '\eng', False);
  try
    FFx.Put('reg\src\UIso.pas', 'unit UIso;'#10'interface'#10'implementation'#10'end.');
    FFx.Put('reg\src\Iso.dpr', 'program Iso;'#10'uses UIso in ''UIso.pas'';'#10'begin'#10'end.');
    SetManifest(Reg + '\eng\drag-lint.json', '{"settings":{"defaultPlatform":"Win64"},"indexes":{"sections":[{"name":"IsoOwner","include":["' +
      (Reg + '\src\Iso.dpr').Replace('\', '\\') + '"]},{"name":"Other","include":["' + (Reg + '\src').Replace('\', '\\') + '"],"sqlOnlyMS":"yes"}]}}');
    var ManBefore: string:= Stamp(Reg + '\eng\drag-lint.json');
    var R: TDLProcResult:= Go(['register-project', Reg + '\src\Iso.dpr', '--apply'], Reg + '\work');
    FRec.Add(M99, R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdOut);
    FRec.Add(M100, C4Rx(R.StdErr, 'indexes\.sections\[1\]\.sqlOnlyMS: expected boolean, got string'), R.StdErr);
    FRec.Add(M101, Stamp(Reg + '\eng\drag-lint.json') = ManBefore);
  finally
    FExe:= SavedExe;
  end;
end;

procedure TManifestScript.Run;
begin
  FFx.CopyFixture('tests\fixtures\manifest', 'fx');
  FFx.CopyFixture('tests\fixtures\ignore-stress', 'ignore-stress');
  RunPlan;
  RunSelftests;
  RunIgnoreStress;
  RunFolderIndexes;
  RunClosureAndPlan;
  RunManifestBuild;
  RunDbSelect;
  RunSizeGuard;
  RunMalformed;
  RunLocalBad;
  RunRegisterProject;
end;

procedure TDLT4fs12ManifestTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs12-manifest');
  try
    var Script: TManifestScript:= TManifestScript.Create(FRec, Fx);
    try
      Script.Run;
    finally
      Script.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs12ManifestTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12ManifestTest.T1ManifestCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ManifestCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs12ManifestTest);

end.
