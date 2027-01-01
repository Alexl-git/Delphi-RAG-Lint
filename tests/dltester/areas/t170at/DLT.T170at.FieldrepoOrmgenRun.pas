unit DLT.T170at.FieldrepoOrmgenRun;

/// <summary>Twin of run_fieldrepo_ormgen_run.ps1 : COMPILES AND RUNS code the ORM generator writes (OrmGenTests.exe --emit-fixture)
/// against the stub units of tests\fieldrepo\ormgen, then lints it; 47 checks of the runner + 2 gate checks -> 49 tests.</summary>
/// <remarks>Port of run_fieldrepo_ormgen_run.ps1 (v170b TESTCONVAT). Every compile goes through the dcc gate (DLT.T4e.Dcc); the engine is
/// SPAWNED (TDLPaths.EngineExe) with explicit --db / --library-db on scratch files; the library DB is only read. Each check of the
/// runner is one test (id = the runner's check name), a later check after a failed fatal one is red with "not reached". The two
/// leading tests are gates the runner makes inline (the OrmGenTests build, a stable library DB). The runner's open-slice list is
/// empty, so the "every rule = 0" check has no exception list. All scratch files live in one temp folder that is deleted at the end.
/// Category t170at.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_ormgen_run.ps1 twin.</summary>
  [TestFixture]
  [Category('t170at')]
  TDLT170atFieldrepoOrmgenRunTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T170atFieldrepoOrmgenRunCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e2.Common;

type
  /// <summary>One lint finding.</summary>
  TOrmFinding = record
    FilePath: string;
    Rule: string;
    Severity: string;
    Message: string;
    Line: string;
  end;

  /// <summary>The result of index + lint-all over one folder.</summary>
  TOrmLint = record
    Total: Integer;
    Gen: TArray<TOrmFinding>;
    Error: string;
  end;

  /// <summary>The whole runner: state shared by its steps.</summary>
  TOrmGenRun = class  // dl:ok high-response@da66 -- REVIEWED 2026-12-18 TESTCONVAT: test twin: one class per ported runner; its response set is the runner's own steps and RTL calls
  strict private
    FSeq: TT4e2Seq;
    FWork: string;
    FStubs: string;
    FFx: string;
    FLib: string;
    FIdx: TArray<string>;
    FEmitLog: string;
    function Lint(const pDir: string): TOrmLint;
    function LibraryDb: string;
    function Upgrades: Boolean;
    procedure FormStep(const pForm: string);
    procedure PackageStep(const pSrc: string);
    procedure LintSection;
    procedure UpgradeOrder(const pLi: string);
    procedure UsesAndUpdate;
    procedure Controls(const pLd: string);
  public
    /// <summary>Starts a run.</summary>
    /// <param name="pSeq">Recorder of the checks (not owned).</param>
    /// <param name="pWork">Scratch folder.</param>
    constructor Create(pSeq: TT4e2Seq; const pWork: string);
    /// <summary>Runs every step in the runner's order.</summary>
    procedure Execute;
  end;

const
  CHECKS: array[0..48] of string = (
    'OrmGenTests builds (gated dcc)', 'a Win64 library DB is given and is not being re-parsed',
    'fixture emitted',
    'upgrade: legacy units + upgrade-orm-headers equal named\ (generated, pre-v2 names) byte for byte',
    'upgrade: update-orm and upgrade-orm-headers over the legacy units skipped nothing',
    'new: no with statement in the full unit', 'new: generated units compile', 'new: no compiler hint or warning in a generated unit',
    'new: the program passes',
    'new: the u unit declares no Register and calls no RegisterComponents',
    'new: the design-time package dclMicOrm.dpk compiles',
    'new: the package imports no RTL / VCL / FireDAC unit implicitly (its requires cover them)',
    'old: the with headers are there', 'old: generated units compile', 'old: the program passes',
    'legacy: AssignI, the old with headers and the regenerated regions are there', 'legacy: generated units compile',
    'legacy: the program passes',
    'lint ran on the generated units', 'lint new: every rule = 0 outside the open slices',
    'lint new: uORMFIX carries no rtti-unavailable marker (v240) and no palette marker, uMicOrmRegister the one component-palette-icon marker',
    'S6: repo gen-orm / gen-dataservice with --db / --library-db write the units',
    'Q160-8: gen-dataservice does not re-plan base units the index already holds',
    'S6: the index-computed units lint clean too',
    'upgrade-order: the fixture units were turned into the old format (regions 16 - 19 removed)',
    'upgrade-order: update-orm gave the old unit its regions 17 / 19 again',
    'upgrade-order: the upgraded old units lint method-order = 0',
    'S6: the uses clauses computed with the index equal the ones without (no stray unit)',
    'S6: update-orm with the index removes the unused TableTools units and keeps a hand-written one',
    'S6: update-orm without an index leaves the uses clauses alone (control)',
    'lint control: with-hides-outer-symbol fires on LintBad.pas', 'lint control: with-statement fires on LintBad.pas',
    'lint control: unused-unit-in-uses fires on LintBad.pas', 'lint control: doc-placeholder fires on LintBad.pas',
    'lint control: is-not-operator fires on LintBad.pas', 'lint control: unused-local fires on LintBad.pas',
    'lint control: property-accessor-name fires on LintBad.pas', 'lint control: raise-bare-exception fires on LintBad.pas',
    'lint control: param-name-prefix fires on LintBad.pas', 'lint control: field-name-prefix fires on LintBad.pas',
    'lint control: review-marker-unused fires on LintBad.pas', 'lint control: ifthen-to-if-expression fires on LintBad.pas',
    'lint control: too-many-exit-points fires on LintBad.pas', 'lint control: dataset-open-without-close fires on LintBad.pas',
    'lint control: locale-sensitive-conversion fires on LintBad.pas', 'lint control: magic-literal fires on LintBad.pas',
    'lint control: duplicate-interface-guid fires on LintBad.pas', 'lint control: unit-used-by-no-unit fires on LintBad.pas',
    'lint control: markers stripped, uMicOrmRegister fires component-palette-icon (one finding for the 3 classes), ' +
      'uORMFIX no rtti-unavailable (v240: DefineProperties streams it) and no palette finding');
  CONTROL_RULES: array[0..17] of string = (
    'with-hides-outer-symbol', 'with-statement', 'unused-unit-in-uses', 'doc-placeholder', 'is-not-operator', 'unused-local',
    'property-accessor-name', 'raise-bare-exception', 'param-name-prefix', 'field-name-prefix', 'review-marker-unused',
    'ifthen-to-if-expression', 'too-many-exit-points', 'dataset-open-without-close', 'locale-sensitive-conversion', 'magic-literal',
    'duplicate-interface-guid', 'unit-used-by-no-unit');
  ENABLE_RULES = 'magic-literal,multiple-statements-per-line,commented-out-code,with-hides-outer-symbol,with-statement,' +
    'unused-unit-in-uses,doc-placeholder,is-not-operator,unused-local,property-accessor-name,raise-bare-exception,' +
    'review-marker-stale,review-marker-unused';
  GEN_FILE_RX = '\\([iu](ORMFIX|PLAINFIX|EMPTYFIX)(_SERVER|_CLIENT)?|uMic(Server|Client)DataService|uMicOrmRegister|LintBad)\.pas$';
  LINTBAD_RX = '\\LintBad\.pas$';  // dl:ok hardcoded-absolute-path@d086 -- REVIEWED 2026-12-18 TESTCONVAT: a regular expression over lint file_path values, not a filesystem path
  HINT_RX = '[iu](ORMFIX|PLAINFIX|EMPTYFIX)(_SERVER|_CLIENT)?\.pas\(\d+\).*(Hint|Warning)';
  MARKER_RX = '// dl:ok (component-palette-icon|rtti-unavailable)@';
  PALETTE_MARKER_RX = '// dl:ok component-palette-icon@';
  MARKER_STRIP_RX = '[ \t]*// dl:ok (component-palette-icon|rtti-unavailable)@[^\r\n]*';
  UORMFIX_RX = '[\\/]uORMFIX\.pas$';
  UREGISTER_RX = '[\\/]uMicOrmRegister\.pas$';
  UNIT_ORMFIX = 'uORMFIX.PAS';
  UNIT_REGISTER = 'uMicOrmRegister.PAS';
  REGISTER_RX = '(?im)^\s*procedure\s+Register\s*;|RegisterComponents\(';
  IMPLICIT_RX = 'W1033 Unit ''([^'']+)''';
  OWN_UNIT_RX = '^(uMic\w+|MSCTYPES|IuMicObject|MStreams)$';
  DCC_NAMESPACES = ' -NSSystem;Winapi;System.Win;Data;Vcl';
  PALETTE_CLASSES = '3';  // the classes uMicOrmRegister registers, all in one call
  LIBRARY_FALLBACK = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@9f43 -- REVIEWED 2026-12-18 TESTCONVAT: the platform library DB lives at this fixed machine path (resolve-dbs names the same file); read only
  MS_PER_MIN = 60000;
  LINT_TIMEOUT_MS = 10 * MS_PER_MIN;
  TAIL_LEN = 600;
  PASS_NEW_OLD = 'pass=68 fail=0$';
  PASS_LEGACY = 'pass=3 fail=0$';
  OLD_FORMAT_RX = '(?s)[ \t]*\{\$REGION ''(DB-RAD|DLFR) (16|17|18|19)(?: [^'']*)?''\}.*?\{\$ENDREGION ''\1 \2''\}[ \t]*\r?\n';
  USES_LINE_RX = '^\s+[\w.]+[,;]\s*$';
  FORMS: array[0..2] of string = ('new', 'old', 'legacy');
  UNIT_NAMES: array[0..2] of string = ('uORMFIX.PAS', 'uPLAINFIX.PAS', 'uEMPTYFIX.PAS');
  WITH_HEADER_RX = '(?m)^\s*with (Source|Dest) as TmcORMFIX do';

{ ---- helpers that need no run state ---- }

procedure CopyAll(const pFrom, pMask, pTo, pSkip: string);
begin
  for var F: string in TDirectory.GetFiles(pFrom, pMask) do
    if not SameText(TPath.GetFileName(F), pSkip) then
      TFile.Copy(F, TPath.Combine(pTo, TPath.GetFileName(F)), True);
end;

function OfRule(const pRows: TArray<TOrmFinding>; const pRule, pFileRx: string): TArray<TOrmFinding>;
begin
  Result:= nil;
  for var R: TOrmFinding in pRows do
    if (R.Rule = pRule) and TT4e2.Rx(R.FilePath, pFileRx) then
      Result:= Result + [R];
end;

function Describe(const pRows: TArray<TOrmFinding>): string;
begin
  Result:= '';
  for var R: TOrmFinding in pRows do
    Result:= Result + TPath.GetFileName(R.FilePath) + ':' + R.Line + ' ' + R.Rule + ' | ';
end;

function UsesLines(const pFile: string): string;
begin
  Result:= '<missing>';
  if not TFile.Exists(pFile) then
    Exit;
  Result:= '';
  for var L: string in TFile.ReadAllLines(pFile) do
    if TRegEx.IsMatch(L, USES_LINE_RX) then
      Result:= Result + L + ' ';
end;

{ the three argument parts of one engine call as one array }
function Cat(const pHead: array of string; const pMid: TArray<string>; const pTail: array of string): TArray<string>;
begin
  Result:= nil;
  for var S: string in pHead do
    Result:= Result + [S];
  Result:= Result + pMid;
  for var S: string in pTail do
    Result:= Result + [S];
end;

procedure WriteAscii(const pFile, pText: string);
begin
  TFile.WriteAllText(pFile, pText, TEncoding.ASCII);
end;

{ ---- TOrmGenRun ---- }

constructor TOrmGenRun.Create(pSeq: TT4e2Seq; const pWork: string);
begin
  inherited Create;
  FSeq:= pSeq;
  FWork:= pWork;
  FStubs:= TDLPaths.Repo('tests\fieldrepo\ormgen');
  FFx:= TPath.Combine(pWork, 'fx');
end;

function RunEng(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, '', LINT_TIMEOUT_MS);
end;

{ the library DB resolve-dbs names for Win64 (read only); a private engine copy lists none: the fixed path }
function TOrmGenRun.LibraryDb: string;
begin
  Result:= '';
  for var Line: string in RunEng(['resolve-dbs', '--platform', 'Win64']).StdOut.Split([#10]) do
    if TT4e2.Rx(Line.Trim, 'library-Win64\.sqlite$') then
      Exit(Line.Trim);
  if TFile.Exists(LIBRARY_FALLBACK) then
    Result:= LIBRARY_FALLBACK;
end;

{ index + lint-all of one folder (the runner's Get-LintFindings); an engine that wrote no db or no JSON array gives Error }
function TOrmGenRun.Lint(const pDir: string): TOrmLint;
begin
  Result:= Default(TOrmLint);
  var Db: string:= TPath.Combine(pDir, 'lint.sqlite');
  RunEng(['index', '--project', TPath.Combine(pDir, 'OrmGenAssignRun.dpr'), '--db', Db, '--library-db', FLib]);
  if not TFile.Exists(Db) then
  begin
    Result.Error:= 'the index made no db';
    Exit;
  end;
  var R: TDLProcResult:= RunEng(['lint-all', '--db', Db, '--library-db', FLib, '--profile', 'style',
    '--enable', ENABLE_RULES, '--json']); { style: the generated code keeps to the ten rules that are off since 2.11, too }
  var Arr: TJSONArray:= TJSONObject.ParseJSONValue(R.StdOut) as TJSONArray;
  if Arr = nil then
  begin
    Result.Error:= 'lint-all --json is not an array: ' + Copy(R.Both, 1, TAIL_LEN);
    Exit;
  end;
  try
    Result.Total:= Arr.Count;
    for var I: Integer:= 0 to Arr.Count - 1 do
    begin
      var O: TJSONObject:= Arr[I] as TJSONObject;
      var F: TOrmFinding;
      F.FilePath:= O.GetValue<string>('file_path');
      F.Rule:= O.GetValue<string>('rule');
      F.Severity:= O.GetValue<string>('severity');
      F.Message:= O.GetValue<string>('message');
      F.Line:= O.GetValue<string>('start_line');
      if TT4e2.Rx(F.FilePath, GEN_FILE_RX) then
        Result.Gen:= Result.Gen + [F];
    end;
  finally
    Arr.Free;
  end;
end;

{ the upgrade checks over the emitted fixture }
function TOrmGenRun.Upgrades: Boolean;
begin
  var Diffs: string:= '';
  for var F: string in TDirectory.GetFiles(TPath.Combine(FFx, 'named'), '*.pas') do
    if TFile.ReadAllText(F) <> TFile.ReadAllText(TPath.Combine(TPath.Combine(FFx, 'upgraded'), TPath.GetFileName(F))) then
      Diffs:= Diffs + TPath.GetFileName(F) + ',';
  FSeq.Add(Diffs = '', Diffs);
  Result:= FSeq.Add(not TT4e2.Rx(FEmitLog, 'UPGRADE SKIPPED'), 'UPGRADE SKIPPED in the emit log');
end;

{ compile one program with the units of one form, run it, count its checks }
procedure TOrmGenRun.FormStep(const pForm: string);
begin
  var Src: string:= TPath.Combine(FFx, pForm);
  var U: string:= TFile.ReadAllText(TPath.Combine(Src, 'uORMFIX.PAS'));
  var Prog: string:= 'OrmGenAssignRun';
  if pForm = 'legacy' then
  begin
    Prog:= 'OrmGenLegacyRun';
    FSeq.Add(TT4e2.Rx(U, '(?m)procedure AssignI\(const Value: ImcORMFIX\)') and (TRegEx.Matches(U, WITH_HEADER_RX).Count = 2) and
      not TT4e2.Rx(U, 'overload'), 'legacy unit shape');
  end
  else if pForm = 'old' then
    FSeq.Add(TRegEx.Matches(U, WITH_HEADER_RX).Count = 2, 'old unit: the with headers')
  else
    FSeq.Add(not TT4e2.Rx(U, '(?mi)^\s*with\s'), 'new unit holds a with statement');
  var Dir: string:= TPath.Combine(FWork, 'bin-' + pForm);
  TDirectory.CreateDirectory(Dir);
  TFile.Copy(TPath.Combine(FStubs, Prog + '.dpr'), TPath.Combine(Dir, Prog + '.dpr'), True);
  var B: TDLProcResult:= TT4eDcc.Dcc64(Dir, Prog + '.dpr', '-U"' + FStubs + ';' + Src + '"' + DCC_NAMESPACES);
  FSeq.Add(TT4e2.Rx(B.Both, 'BUILD_EXITCODE=0'), Copy(B.Both, Length(B.Both) - TAIL_LEN, TAIL_LEN));
  if pForm = 'new' then
  begin
    var Hints: string:= '';
    for var L: string in TT4e2.Lines(B.Both) do
      if TT4e2.Rx(L, HINT_RX) then
        Hints:= Hints + L + ' | ';
    FSeq.Add(Hints = '', Hints);
  end;
  var Exe: string:= TPath.Combine(TPath.Combine(Dir, 'bin'), Prog + '.exe');
  var Sum: string:= 'no exe';
  if TFile.Exists(Exe) then
    Sum:= TT4e2.LastLine(TT4e2.RunExe(Exe, [], FWork).StdOut, '^SUMMARY ').Trim;
  var Want: string:= PASS_NEW_OLD;
  if pForm = 'legacy' then
    Want:= PASS_LEGACY;
  FSeq.Add(TT4e2.Rx(Sum, Want), 'summary: ' + Sum);
  if pForm = 'new' then
    PackageStep(Src);
end;

{ REGSPLIT: the u units register nothing; uMicOrmRegister + the design-only package dclMicOrm.dpk do. The package compiles and
  imports only the static COMMON stubs implicitly: an RTL / VCL / FireDAC unit there would collide in the IDE }
procedure TOrmGenRun.PackageStep(const pSrc: string);
begin
  FSeq.Add(not TT4e2.Rx(TFile.ReadAllText(TPath.Combine(pSrc, UNIT_ORMFIX)), REGISTER_RX), 'uORMFIX still registers');
  var Bin: string:= TPath.Combine(pSrc, 'bin');
  var B: TDLProcResult:= TT4eDcc.Dcc64(pSrc, 'dclMicOrm.dpk', '-LE"' + Bin + '" -LN"' + Bin + '" -U"' + FStubs + '"' + DCC_NAMESPACES);
  var Built: Boolean:= TT4e2.Rx(B.Both, 'BUILD_EXITCODE=0') and TFile.Exists(TPath.Combine(Bin, 'dclMicOrm.bpl'));
  FSeq.Add(Built, Copy(B.Both, Length(B.Both) - TAIL_LEN, TAIL_LEN));
  var Foreign: string:= '';
  for var M: TMatch in TRegEx.Matches(B.Both, IMPLICIT_RX) do
    if not TT4e2.Rx(M.Groups[1].Value, OWN_UNIT_RX) then
      Foreign:= Foreign + M.Groups[1].Value + ',';
  FSeq.Add(Built and (Foreign = ''), Foreign);
end;

{ lint arm: every rule 0 on the generated units, the index-computed units, the upgrade order, the uses clauses, the controls }
procedure TOrmGenRun.LintSection;
begin
  var Ld: string:= TPath.Combine(FWork, 'lint-new');
  TDirectory.CreateDirectory(Ld);
  CopyAll(FStubs, '*.*', Ld, 'LintBad.pas');
  CopyAll(TPath.Combine(FFx, 'new'), '*.pas', Ld, '');
  var R: TOrmLint:= Lint(Ld);
  if not FSeq.Add((R.Error = '') and (R.Total > 0), 'lint did not run: ' + R.Error + ' total=' + IntToStr(R.Total), True) then
    Exit;
  FSeq.Add(Length(R.Gen) = 0, Describe(R.Gen));
  var Markers: TMatchCollection:= TRegEx.Matches(TFile.ReadAllText(TPath.Combine(Ld, UNIT_ORMFIX)), MARKER_RX);
  var PaletteMarkers: Integer:= 0;
  var RttiMarkers: Integer:= 0;
  for var M: TMatch in Markers do
    if M.Groups[1].Value = 'component-palette-icon' then
      Inc(PaletteMarkers)
    else
      Inc(RttiMarkers);
  var RegMarkers: Integer:= TRegEx.Matches(TFile.ReadAllText(TPath.Combine(Ld, UNIT_REGISTER)), PALETTE_MARKER_RX).Count;
  { v240 ORMGEN24 (owner Q1): rtti-unavailable is silent under DefineProperties, the generator writes no marker }
  FSeq.Add((PaletteMarkers = 0) and (RttiMarkers = 0) and (RegMarkers = 1), Format('got %d / %d', [Markers.Count, RegMarkers]));
  var Li: string:= TPath.Combine(FWork, 'lint-index');
  TDirectory.CreateDirectory(Li);
  var Ix: string:= TPath.Combine(FWork, 'dl-index');
  TDirectory.CreateDirectory(Ix);
  FIdx:= ['--db', TPath.Combine(Ld, 'lint.sqlite'), '--library-db', FLib];
  var RepoFile: string:= TPath.Combine(FFx, 'fixture.dlrepo');
  var O1: TDLProcResult:= RunEng(Cat(['repo', 'gen-orm', '--repo', RepoFile, '--code-dir', Ix, '--stream-form', 'both'], FIdx, ['--apply']));  // 2.10: the emitted fixture holds both forms
  var O2: TDLProcResult:= RunEng(Cat(['repo', 'gen-dataservice', '--repo', RepoFile, '--server-dir', Ix, '--client-dir', Ix, '--table',
    'ORMFIX,PLAINFIX', '--stream-form', 'both'], FIdx, ['--apply']));
  FSeq.Add((O1.ExitCode = 0) and (O2.ExitCode = 0) and TFile.Exists(TPath.Combine(Ix, 'uORMFIX_SERVER.PAS')), O1.Both + O2.Both);
  var O2t: string:= O2.Both;
  FSeq.Add(not TFile.Exists(TPath.Combine(Ix, 'uMicServerDataService.PAS')) and not TFile.Exists(TPath.Combine(Ix, 'uMicClientDataService.PAS')) and
    TT4e2.Rx(O2t, '(?i)skipped uMicServerDataService\.PAS: base unit already present \([^)]*\\lint-new\\uMicServerDataService\.pas\)') and  // 2.11: the file the index names
    TT4e2.Rx(O2t, 'skipped uMicClientDataService\.PAS: base unit already present'), O2t);
  CopyAll(FStubs, '*.*', Li, 'LintBad.pas');
  for var F: string in TDirectory.GetFiles(TPath.Combine(FFx, 'new'), 'uMic*.PAS') do
    if TT4e2.Rx(TPath.GetFileName(F), '(?i)^uMic(\w+DataService|StreamFields|ColumnValues|NextNumber)\.PAS$') then
      TFile.Copy(F, TPath.Combine(Li, TPath.GetFileName(F)), True);
  CopyAll(Ix, '*.pas', Li, '');
  var Ri: TOrmLint:= Lint(Li);
  FSeq.Add((Ri.Error = '') and (Ri.Total > 0) and (Length(Ri.Gen) = 0), Ri.Error + Describe(Ri.Gen));
  UpgradeOrder(Li);
  UsesAndUpdate;
  Controls(Ld);
end;

{ an OLD-format unit (no stream regions 16 - 19) that update-orm upgrades gets 17 / 19 again, and method-order stays 0 }
procedure TOrmGenRun.UpgradeOrder(const pLi: string);
begin
  var Up: string:= TPath.Combine(FWork, 'lint-upgrade');
  TDirectory.CreateDirectory(Up);
  CopyAll(pLi, '*.*', Up, '');
  var OldFmt: Integer:= 0;
  for var N: string in UNIT_NAMES do
  begin
    var Path: string:= TPath.Combine(Up, N);
    if not TFile.Exists(Path) then
      Continue;
    var Tx: string:= TFile.ReadAllText(Path);
    var St: string:= TRegEx.Replace(Tx, OLD_FORMAT_RX, '');
    if St <> Tx then
      Inc(OldFmt);
    WriteAscii(Path, St);
  end;
  FSeq.Add(OldFmt > 0, 'no unit had regions 16 - 19');
  var O3: TDLProcResult:= RunEng(Cat(['repo', 'update-orm', '--repo', TPath.Combine(FFx, 'fixture.dlrepo'), '--code-dir', Up], FIdx, ['--apply']));
  var Ut: string:= TFile.ReadAllText(TPath.Combine(Up, 'uORMFIX.PAS'));
  FSeq.Add(TT4e2.Rx(Ut, 'REGION ''(DB-RAD|DLFR) 17''') and TT4e2.Rx(Ut, 'REGION ''(DB-RAD|DLFR) 19'''), Copy(O3.Both, Length(O3.Both) - TAIL_LEN, TAIL_LEN));
  var Ru: TOrmLint:= Lint(Up);
  var MoBad: TArray<TOrmFinding>:= OfRule(Ru.Gen, 'method-order', '.');
  FSeq.Add((Ru.Error = '') and (Length(MoBad) = 0), Ru.Error + Describe(MoBad));
end;

{ the index and the generator's table agree on every unit whose text does not vary per run; update-orm with / without the index }
procedure TOrmGenRun.UsesAndUpdate;
begin
  var Ix: string:= TPath.Combine(FWork, 'dl-index');
  var UDiff: string:= '';
  for var F: string in TDirectory.GetFiles(Ix, '*.PAS') do
    if not TT4e2.Rx(TPath.GetFileName(F), '^i') and
      (UsesLines(F) <> UsesLines(TPath.Combine(TPath.Combine(FFx, 'new'), TPath.GetFileName(F)))) then
      UDiff:= UDiff + TPath.GetFileName(F) + ',';
  FSeq.Add(UDiff = '', UDiff);
  var Up: string:= TPath.Combine(FWork, 'dl-update');
  TDirectory.CreateDirectory(Up);
  var U: string:= TFile.ReadAllText(TPath.Combine(TPath.Combine(FFx, 'new'), 'uPLAINFIX.PAS'));
  U:= TRegEx.Create('(?m)^uses\r\n').Replace(U, 'uses'#13#10'  System.StrUtils,'#13#10'  Data.FmtBcd,'#13#10'  MyHandUnit,'#13#10, 1);
  WriteAscii(TPath.Combine(Up, 'uPLAINFIX.PAS'), U);
  TFile.Copy(TPath.Combine(TPath.Combine(FFx, 'new'), 'iPLAINFIX.PAS'), TPath.Combine(Up, 'iPLAINFIX.PAS'), True);
  var RepoFile: string:= TPath.Combine(FFx, 'fixture.dlrepo');
  var W: string:= RunEng(Cat(['repo', 'update-orm', '--repo', RepoFile, '--code-dir', Up, '--table', 'PLAINFIX'], FIdx, [])).Both;
  FSeq.Add(TT4e2.Rx(W, 'uses -System\.StrUtils') and TT4e2.Rx(W, 'uses -Data\.FmtBcd') and not TT4e2.Rx(W, 'uses -MyHandUnit'), W);
  var W0: string:= RunEng(['repo', 'update-orm', '--repo', RepoFile, '--code-dir', Up, '--table', 'PLAINFIX']).Both;
  { a changed clause is the line "uses -Unit" or "uses +Unit"; since 2.18 the hint says "--clean-uses --project" }
  FSeq.Add(not TT4e2.Rx(W0, 'uses [-+]\w'), W0);
end;

{ positive control: the same run must be able to report every controlled rule on LintBad.pas }
procedure TOrmGenRun.Controls(const pLd: string);
begin
  var Lb: string:= TPath.Combine(FWork, 'lint-bad');
  TDirectory.CreateDirectory(Lb);
  for var F: string in TDirectory.GetFiles(pLd) do
    if TT4e2.Rx(TPath.GetExtension(F), '^\.(pas|dpr)$') then
      TFile.Copy(F, TPath.Combine(Lb, TPath.GetFileName(F)), True);
  TFile.Copy(TPath.Combine(FStubs, 'LintBad.pas'), TPath.Combine(Lb, 'LintBad.pas'), True);
  var Dpr: string:= TPath.Combine(Lb, 'OrmGenAssignRun.dpr');
  WriteAscii(Dpr, TFile.ReadAllText(Dpr).Replace('  uFixtureRegistry,', '  uFixtureRegistry,'#13#10'  LintBad,'));
  for var Marked: string in [UNIT_ORMFIX, UNIT_REGISTER] do
  begin
    var Ufx: string:= TPath.Combine(Lb, Marked);
    WriteAscii(Ufx, TRegEx.Replace(TFile.ReadAllText(Ufx), MARKER_STRIP_RX, ''));
  end;
  var C: TOrmLint:= Lint(Lb);
  for var Rule: string in CONTROL_RULES do
    FSeq.Add((C.Error = '') and (Length(OfRule(C.Gen, Rule, LINTBAD_RX)) > 0), Rule + ' did not fire on LintBad.pas ' + C.Error);
  var Palette: Integer:= Length(OfRule(C.Gen, 'component-palette-icon', UORMFIX_RX));
  var Rtti: Integer:= 0;
  { v240 ORMGEN24: any rtti-unavailable finding on uORMFIX (none expected: DefineProperties streams the record columns) }
  for var R: TOrmFinding in OfRule(C.Gen, 'rtti-unavailable', UORMFIX_RX) do
    Inc(Rtti);
  var Registered: TArray<TOrmFinding>:= OfRule(C.Gen, 'component-palette-icon', UREGISTER_RX);
  var OneForAll: Boolean:= (Length(Registered) = 1) and Registered[0].Message.StartsWith(PALETTE_CLASSES + ' components'); { 2.11: one missing file, one finding }
  FSeq.Add((C.Error = '') and OneForAll and (Palette = 0) and (Rtti = 0), Format('register=%s palette on uORMFIX=%d rtti=%d', [Describe(Registered), Palette, Rtti]));
end;

{ the runner, in its order }
procedure TOrmGenRun.Execute;
begin
  var Exe: string:= TDLPaths.Repo('tests\fieldrepo\OrmGenTests.exe');
  if not TT4e2.Build(FSeq, 'build\_build_fieldrepo_ormgen_tests_local.bat', [], '\[dcc\w*\] Error', Exe) then
    Exit;
  FLib:= LibraryDb;
  if not FSeq.Add((FLib <> '') and TFile.Exists(FLib) and not TFile.Exists(FLib + '.indexing.lock'), 'library DB: [' + FLib + ']', True) then
    Exit;
  var E: TDLProcResult:= TT4e2.RunExe(Exe, ['--emit-fixture', FFx], FWork);
  FEmitLog:= E.StdOut;
  if not FSeq.Add(E.ExitCode = 0, FEmitLog, True) then
    Exit;
  Upgrades;
  for var Form: string in FORMS do
    FormStep(Form);
  LintSection;
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t170atormgenrun');
  var Seq: TT4e2Seq:= TT4e2Seq.Create(pRec, CHECKS);
  var Run: TOrmGenRun:= TOrmGenRun.Create(Seq, Fx.Work);
  try
    Run.Execute;
  finally
    Run.Free;
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT170atFieldrepoOrmgenRunTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT170atFieldrepoOrmgenRunTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170atFieldrepoOrmgenRunTest.T170atFieldrepoOrmgenRunCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T170atFieldrepoOrmgenRunCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT170atFieldrepoOrmgenRunTest);

end.
