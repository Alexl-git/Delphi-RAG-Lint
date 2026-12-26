unit DLT.Ps2511c.MultiProjectRename;

/// <summary>Twin of run_multi_project_rename.ps1: a naming fix (`lint --fix`, const-casing) on a unit compiled by SEVERAL project DBs renames it in EVERY owning project, or refuses (spec docs\superpowers\specs\2026-10-13-multi-project-rename.md, engine PlanMultiProjectRename). Fixture: shared\uShared.pas (`My_Const = 1;`), projects A and B listing it, C reaching it through DCC_UnitSearchPath (the transitive owner), D with its own twin\uShared.pas (never an owner). Cases: preview, apply-all, cand-split, batch-drop, stale-owner, wrongdb, member-missing, transitive-missing (re-index + dcc64 proof), unindexed, corrupt-db, library-owner, manifest that did not fully load, no usable owner store, default-ON, single-project; Z1 the engine copy never loaded the machine manifest; Z2 the watched real-DB stand-ins were not touched.</summary>
/// <remarks>Check for check with the runner: 93 labels in its order. The engine is a COPY (exe, DLLs, rules, casts.castlib) in the run's work folder with the fixture's own drag-lint.json beside it, run with the work folder as cwd, so no real manifest or DB is read. DRAGLINT_RENAME_TEST_UNGATED=1 as in the runner. Z2: the runner stamps the real Micronite DBs; this twin NEVER reads a real DB: it stamps the files named in DLTESTER_PS2511C_REALDBS (';'-separated; a lane points it at its own read copies), else two sentinel files it plants in its scratch root. TM7 (dcc64) holds a TT4eDcc slot; without RAD Studio it fails, as the runner's does. Category ps2511c.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_multi_project_rename.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2511c')]
  TDLPs2511cMultiProjectRenameTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1Ps2511cMprCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4e.Dcc,
  DLT.WorkDir,
  DLT.T4fs12.H2Common;

const
  UngatedVar = 'DRAGLINT_RENAME_TEST_UNGATED';
  RealDbsEnv = 'DLTESTER_PS2511C_REALDBS';
  MachineManifest = 'C:\Projects\.drag-lint.json';  // dl:ok hardcoded-absolute-path@6d26 -- REVIEWED 2026-12-23 PS25-11C: Z1 asserts the engine output never NAMES this file; it is never opened
  CorruptByte = $5A;
  CorruptSize = 4096;
  OwnersLine = '(?m)^rename-owners: 3 of 4 indexes\r?$';
  /// <summary>Line of the My_Const declaration in shared\uShared.pas (the runners' fixed --fix-line 6).</summary>
  DeclLine = 6;
  /// <summary>Line of Local_Const in A\uA.pas (the runners' --fix-line 9).</summary>
  LocalLine = 9;
  /// <summary>Owning projects of uShared: A, B and C.</summary>
  Owners = 3;
  HalfBits = 32;
  TargetLine = '(?m)^rename-target: L6 My_Const -> MyConst apply A=1 B=1 C=1\r?$';

  F1 = 'F1 fixture indexes (A, B, C via .dproj, D)';
  F2 = 'F2 C (transitive, via DCC_UnitSearchPath) holds uShared -- else the FIXTURE is wrong';
  F3 = 'F3 premise: My_Const is a const-casing finding on line 6';
  P1 = 'P1 preview: rename-owners: 3 of 4 indexes (8e)';
  P2 = 'P2 preview: rename-project lines for A, B and C, preferred A first (criterion 2, 14)';
  P3 = 'P3 preview: no rename-project line for D (twin, same unit name, other path: 8a)';
  P4 = 'P4 preview: the plan names the new name and per-project refs (criterion 11, 14)';
  P5 = 'P5 preview writes nothing';
  P6 = 'P6 --json: the finding carries projects[] with name/index/refs (criterion 14)';
  A1 = 'A1 apply: MyConst declared once in uShared, on the declaration line';
  A2 = 'A2 apply: uA, uB and uMid all read MyConst';
  A3 = 'A3 apply: no My_Const left in shared, A, B or C';
  A4 = 'A4 apply: twin\uShared.pas and uD byte-identical (Review Focus 2)';
  A5 = 'A5 apply: rename-target counts match the real references (1 per project)';
  S0 = 'S0 reset: uB declares a global MyConst';
  S1 = 'S1 the next candidate MY_CONST is chosen for ALL projects (Review Focus 1)';
  S2 = 'S2 ... and written in shared, uA, uB and uMid; uB''s own MyConst kept';
  S3 = 'S3 reset: uB declares MyConst AND MY_CONST';
  S4 = 'S4 single fix with every candidate taken in B writes nothing (criterion 9)';
  S5 = 'S5 ... the LAST autofix line is the refusal and names project B';
  D0 = 'D0 reset: two consts; OtherConst taken in B; const_case PascalCase only';
  D1 = 'D1 batch: the free rename is applied in A, B and C';
  D2 = 'D2 batch: the taken one is left untouched everywhere';
  D3 = 'D3 batch: the drop is reported with the project (criterion 10)';
  R0 = 'R0 reset';
  RP1 = 'RP1 preview: a stale owner is reported index=stale with its changed-file count (Ruling 12)';
  RP2 = 'RP2 ... the preview did not write B.sqlite (size+mtime, -wal/-shm)';
  RP3 = 'RP3 ... does not block: the target is still planned apply';
  RP4 = 'RP4 ... and writes no source file';
  R1 = 'R1 a stale owner is reindexed (rename-project: B index=reindexed)';
  R2 = 'R2 ... and the apply is correct in uB at its NEW position';
  WD0 = 'WD0 reset, then C.sqlite indexed from project A';
  WD1 = 'WD1 preview: C is unverified, the reason names the tag and the rebuild';
  WD2 = 'WD2 ... and the target is dropped for project C: unverified';
  WD3 = 'WD3 --apply writes nothing';
  WD4 = 'WD4 ... the last autofix line is the refusal naming project C';
  WD5 = 'WD5 ... and C.sqlite was not reindexed (size+mtime, -wal/-shm)';
  MM0 = 'MM0 reset';
  MM1 = 'MM1 preview: C is stale and names the member the index lacks (Ruling 12)';
  MM2 = 'MM2 ... does not block: the target is still planned apply';
  MM3 = 'MM3 ... and writes nothing: no source, not C.sqlite';
  MM4 = 'MM4 apply: C is reindexed';
  MM5 = 'MM5 ... uLate is rewritten';
  MM6 = 'MM6 ... and C counts both of its references';
  TM0 = 'TM0 reset with uMid using uShared AND uExtra (absent at index time)';
  TM1 = 'TM1 preview: C is stale and names the transitive unit the index lacks (Ruling 12)';
  TM2 = 'TM2 ... and writes nothing: no source, not C.sqlite';
  TM3 = 'TM3 apply: C is reindexed';
  TM4 = 'TM4 ... uExtra is rewritten; no My_Const left in uMid or uExtra';
  TM5 = 'TM5 ... and C counts both of its references';
  TM6 = 'TM6 ... re-indexed C holds no My_Const symbol or reference';
  TM7 = 'TM7 ... and project C COMPILES after the apply (dcc64, C.exe produced)';
  W0 = 'W0 reset with a section E whose DB was never built';
  W1 = 'W1 a single-project unit still fixes (no refusal)';
  W2 = 'W2 ... and names the project with no index: rename-unindexed: E (<db>)';
  W3 = 'W3 ... and is not rename-unknown';
  W4 = 'W4 a shared unit: the rename still applies in A, B and C';
  W5 = 'W5 ... rename-owners counts only real indexes (3 of 4)';
  W6 = 'W6 ... and the missing DB was not created';
  X0 = 'X0 reset';
  X1 = 'X1 an unreadable DB: nothing written (Review Focus 3)';
  X2 = 'X2 ... rename-unknown names B.sqlite';
  X3 = 'X3 ... and the refusal is the last autofix line';
  L0 = 'L0 reset with a library section over shared\';
  L1 = 'L1 a library owner refuses the rename, nothing written (8d)';
  L2 = 'L2 ... and the reason names the library';
  M0 = 'M0 reset';
  M1 = 'M1 a manifest that did not fully load: single fix writes nothing (8b, 9)';
  M2 = 'M2 ... and the refusal names the manifest problem';
  V0 = 'V0 reset';
  V1 = 'V1 two owners, both unverified: single fix writes nothing (criterion 9)';
  V2 = 'V2 ... the target is reported dropped, not silently gone';
  V3 = 'V3 ... and the last autofix line is the refusal';
  V4 = 'V4 batch: the same target is listed dropped (criterion 10), nothing written';
  K0 = 'K0 reset';
  K1 = 'K1 0 owners + an unreadable DB: single fix writes nothing (8c, 9)';
  K2 = 'K2 ... rename-unknown names BAD.sqlite and the refusal says ownership unknown';
  N0 = 'N0 reset: default config (no brake)';
  N1 = 'N1 batch preview with NO flag prints the plan for A, B and C';
  N2 = 'N2 ... no opt-out note, the preview writes nothing, and it says what it will rename';
  N3 = 'N3 --fix-naming is a no-op: the same plan';
  N4 = 'N4 reset (autofix_off lists const-casing)';
  N4b = 'N4b the brake: the note names autofix_off, no rename plan, nothing renamed';
  N4c = 'N4c reset (default)';
  N5 = 'N5 batch --fix --apply (no flag) renames in shared, uA, uB and uMid';
  N6 = 'N6 reset (default)';
  N7 = 'N7 single-project batch with --fix-naming: rename-local: 1 (the IDE''s single-project confirm count)';
  N8 = 'N8 ... and no rename-local line without --fix-naming (criterion 15)';
  U0 = 'U0 reset';
  U1 = 'U1 single-project unit: NO rename- lines (criterion 15)';
  U2 = 'U2 ... and today''s autofix line shape';
  Z1 = 'Z1 the engine copy never loaded C:\Projects\.drag-lint.json';
  Z2 = 'Z2 the real Micronite2027.sqlite and DMTEST.sqlite were not touched (size+mtime)';

type
  /// <summary>The runner's Reset parameters.</summary>
  TResetOpts = record
    SharedConsts: TArray<string>;
    Expr: string;
    BExtra: TArray<string>;
    ConstCase: TArray<string>;
    MidUses: TArray<string>;
    Library_: Boolean;
    NoOptIn: Boolean;
    Unindexed: Boolean;
    /// <summary>The runner's defaults.</summary>
    class function Default_: TResetOpts; static;
  end;

  /// <summary>One run of the script: the work folder, the engine copy and everything the engine printed (Z1).</summary>
  TMpr = class
  strict private
    FWork: string;
    FEng: string;
    FExe: string;
    FAllOut: TStringBuilder;
  public
    /// <summary>Makes the engine copy under pWork\eng.</summary>
    constructor Create(const pWork: string);
    destructor Destroy; override;
    /// <summary>The runners' Run: stdout + stderr, cwd = the work folder, appended to the Z1 text.</summary>
    function Run(const pArgs: array of string): string;
    /// <summary>The runners' RunStdout: stdout only.</summary>
    function RunStdout(const pArgs: array of string): string;
    /// <summary>A path under the work folder.</summary>
    function W(const pRel: string): string;
    /// <summary>The runners' Reset: rebuilds the fixture and indexes every project.</summary>
    function Reset(const pOpts: TResetOpts): Boolean;
    /// <summary>Writes the engine copy's drag-lint.json.</summary>
    procedure Manifest(const pLines: array of string);
    /// <summary>The runners' FixShared.</summary>
    function FixShared(pLine: Integer; pApply: Boolean): string;
    /// <summary>The runners' Hashes over the tracked files.</summary>
    function Hashes: string;
    /// <summary>The runners' Txt.</summary>
    function Txt(const pRel: string): string;
    /// <summary>A path under the work folder with every backslash doubled (JSON text).</summary>
    function JP(const pRel: string): string;
    /// <summary>Everything the engine printed so far.</summary>
    function AllOut: string;
    property Work: string read FWork;
  end;

const
  Tracked: array[0..5] of string = ('shared\uShared.pas', 'twin\uShared.pas', 'A\uA.pas', 'B\uB.pas', 'C\uMid.pas', 'D\uD.pas');

class function TResetOpts.Default_: TResetOpts;
begin
  Result.SharedConsts:= ['  My_Const = 1;'];
  Result.Expr:= 'My_Const';
  Result.BExtra:= [];
  Result.ConstCase:= [];
  Result.MidUses:= ['uShared'];
  Result.Library_:= False;
  Result.NoOptIn:= False;
  Result.Unindexed:= False;
end;

/// <summary>The runners' WriteAscii: lines joined by CRLF plus a final CRLF, 7-bit ASCII.</summary>
procedure WriteAscii(const pPath: string; const pLines: array of string);
begin
  TFile.WriteAllText(pPath, string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
end;

/// <summary>PowerShell -cmatch: a case-sensitive regular-expression search.</summary>
function CMatch(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

/// <summary>The runners' Lines: the output lines matching pPattern joined by ' | '.</summary>
function Lines(const pOut, pPattern: string): string;
begin
  Result:= '';
  for var L: string in TH12.Lines(pOut) do
    if TH12.Match(L, pPattern) then
      Result:= if Result = '' then L else Result + ' | ' + L;
end;

/// <summary>The runners' LastAutofix: the last line starting with autofix:.</summary>
function LastAutofix(const pOut: string): string;
begin
  Result:= '';
  for var L: string in TH12.Lines(pOut) do
    if TH12.Match(L, '^autofix:') then
      Result:= L;
end;

/// <summary>The runners' UnitUser: a unit that uses pUses and returns pExpr.</summary>
function UnitUser(const pName, pExpr: string; const pExtra, pUses: TArray<string>): TArray<string>;
begin
  Result:= ['unit ' + pName + ';', '', 'interface', '', 'uses', '  ' + string.Join(', ', pUses) + ';', ''];
  if Length(pExtra) > 0 then
    Result:= Result + ['const'] + pExtra + [''];
  Result:= Result + ['function Get: Integer;', '', 'implementation', '', 'function Get: Integer;', 'begin', '  Result:= ' + pExpr + ';',
    'end;', '', 'end.'];
end;

/// <summary>Size and last-write ticks of a file, 'absent' when missing (the runners' RealStamp element).</summary>
function Stamp(const pPath: string): string;
begin
  var D: TWin32FileAttributeData;
  if not GetFileAttributesEx(PChar(pPath), GetFileExInfoStandard, @D) then
    Exit('absent');
  Result:= ((Int64(D.nFileSizeHigh) shl HalfBits) or D.nFileSizeLow).ToString + '|' +
    ((Int64(D.ftLastWriteTime.dwHighDateTime) shl HalfBits) or D.ftLastWriteTime.dwLowDateTime).ToString;
end;

/// <summary>The runners' DbStamp: size+mtime of a DB and its -wal / -shm companions ('-' when absent).</summary>
function DbStamp(const pDb: string): string;
begin
  Result:= '';
  for var P: string in [pDb, pDb + '-wal', pDb + '-shm'] do
  begin
    var S: string:= Stamp(P);
    Result:= Result + (if S = 'absent' then '-' else S) + ',';  // dl:ok concat-in-loop@53ff -- REVIEWED 2026-12-23 PS25-11C: a handful of short pieces (at most a few dozen); string.Join would only move the loop
  end;
end;

function FileHash(const pPath: string): string;
begin
  Result:= THashSHA2.GetHashStringFromFile(pPath);
end;

constructor TMpr.Create(const pWork: string);
begin
  inherited Create;
  FAllOut:= TStringBuilder.Create;
  FWork:= pWork;
  FEng:= TPath.Combine(FWork, 'eng');
  // the engine copy: exe + DLLs + rules\ (TH12.NewEngine) + casts.castlib, what the runner copies
  FExe:= TH12.NewEngine(TT3.Exe, FEng, '');
  var Cast: string:= TPath.Combine(ExtractFileDir(TT3.Exe), 'casts.castlib');
  if TFile.Exists(Cast) then
    TFile.Copy(Cast, TPath.Combine(FEng, 'casts.castlib'), True);
end;

destructor TMpr.Destroy;
begin
  FAllOut.Free;
  inherited;
end;

function TMpr.Run(const pArgs: array of string): string;
begin
  Result:= TDLProcess.Run(FExe, pArgs, FWork).Both;
  FAllOut.Append(Result);
end;

function TMpr.RunStdout(const pArgs: array of string): string;
begin
  Result:= TDLProcess.Run(FExe, pArgs, FWork).StdOut;
  FAllOut.Append(Result);
end;

function TMpr.W(const pRel: string): string;
begin
  Result:= TPath.Combine(FWork, pRel);
end;

function TMpr.JP(const pRel: string): string;
begin
  Result:= W(pRel).Replace('\', '\\');
end;

function TMpr.AllOut: string;
begin
  Result:= FAllOut.ToString;
end;

procedure TMpr.Manifest(const pLines: array of string);
begin
  WriteAscii(TPath.Combine(FEng, 'drag-lint.json'), pLines);
end;

function TMpr.Txt(const pRel: string): string;
begin
  Result:= TFile.ReadAllText(W(pRel));
end;

function TMpr.Hashes: string;
begin
  Result:= '';
  for var R: string in Tracked do
    Result:= Result + FileHash(W(R)) + ',';  // dl:ok concat-in-loop@be15 -- REVIEWED 2026-12-23 PS25-11C: a handful of short pieces (at most a few dozen); string.Join would only move the loop
end;

function TMpr.FixShared(pLine: Integer; pApply: Boolean): string;  // dl:ok boolean-flag-parameter@dace -- REVIEWED 2026-12-23 PS25-11C: mirrors the runner's -Apply switch
begin
  var Args: TArray<string>:= ['lint', '--file', W('shared\uShared.pas'), '--db', W('A.sqlite'), '--fix', '--fix-line', pLine.ToString,
    '--fix-rule', 'const-casing'];
  if pApply then
    Args:= Args + ['--apply'];
  Result:= Run(Args);
end;

function TMpr.Reset(const pOpts: TResetOpts): Boolean;
begin
  for var D: string in ['shared', 'twin', 'A', 'B', 'C', 'D'] do
  begin
    if TDirectory.Exists(W(D)) then
      TDirectory.Delete(W(D), True);
    TDirectory.CreateDirectory(W(D));
  end;
  for var F: string in TDirectory.GetFiles(FWork, '*.sqlite*') do
    TFile.Delete(F);
  if not System.SysUtils.DeleteFile(W('.drag-lint.json')) and TFile.Exists(W('.drag-lint.json')) then  // absent = fine; present and not deletable = the runner's error
    RaiseLastOSError;
  var Shared: TArray<string>:= ['unit uShared;', '', 'interface', '', 'const'] + pOpts.SharedConsts + ['', 'implementation', '', 'end.'];
  WriteAscii(W('shared\uShared.pas'), Shared);
  WriteAscii(W('twin\uShared.pas'), Shared);
  WriteAscii(W('A\uA.pas'), UnitUser('uA', pOpts.Expr, ['  Local_Const = 5;'], ['uShared']));
  WriteAscii(W('B\uB.pas'), UnitUser('uB', pOpts.Expr, pOpts.BExtra, ['uShared']));
  WriteAscii(W('C\uMid.pas'), UnitUser('uMid', pOpts.Expr, [], pOpts.MidUses));
  WriteAscii(W('D\uD.pas'), UnitUser('uD', pOpts.Expr, [], ['uShared']));
  WriteAscii(W('A\A.dpr'), ['program A;', '', 'uses', '  uShared in ''..\shared\uShared.pas'',', '  uA in ''uA.pas'';', '', 'begin', 'end.']);
  WriteAscii(W('B\B.dpr'), ['program B;', '', 'uses', '  uShared in ''..\shared\uShared.pas'',', '  uB in ''uB.pas'';', '', 'begin', 'end.']);
  WriteAscii(W('C\C.dpr'), ['program C;', '', 'uses', '  uMid in ''uMid.pas'';', '', 'begin', 'end.']);
  WriteAscii(W('C\C.dproj'), ['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '<PropertyGroup>',
    '<MainSource>C.dpr</MainSource>', '<DCC_UnitSearchPath>..\shared;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>', '</PropertyGroup>',
    '</Project>']);
  WriteAscii(W('D\D.dpr'), ['program D;', '', 'uses', '  uShared in ''..\twin\uShared.pas'',', '  uD in ''uD.pas'';', '', 'begin', 'end.']);
  var Secs: TArray<string>:= [
    '  { "name": "A", "include": ["' + JP('A\A.dpr') + '"],   "db": "' + JP('A.sqlite') + '" }',
    '  { "name": "B", "include": ["' + JP('B\B.dpr') + '"],   "db": "' + JP('B.sqlite') + '" }',
    '  { "name": "C", "include": ["' + JP('C\C.dproj') + '"], "db": "' + JP('C.sqlite') + '" }',
    '  { "name": "D", "include": ["' + JP('D\D.dpr') + '"],   "db": "' + JP('D.sqlite') + '" }'];
  // a configured section whose DB was never built (Ruling 14): no index, not unknown
  if pOpts.Unindexed then
    Secs:= Secs + ['  { "name": "E", "include": ["' + JP('D\D.dpr') + '"], "db": "' + JP('E-never-built.sqlite') + '" }'];
  if pOpts.Library_ then
    Secs:= Secs + ['  { "name": "LIB", "source": "registry-libraries", "platforms": ["Win32", "Win64"], "db": "' + JP('LIB.sqlite') + '" }'];
  Manifest(['{ "indexes": { "sections": [', string.Join(','#13#10, Secs), ']}}']);
  // 1.37.0: default-ON; the legacy key is ignored, kept to prove it
  var Cfg: string:= if pOpts.NoOptIn then '{ "enabled": ["const-casing"], "autofix_off": ["const-casing"]' else '{ "enabled": ["const-casing"], "autofix": ["const-casing"]';
  if Length(pOpts.ConstCase) > 0 then
    Cfg:= Cfg + ', "naming": { "const_case": ["' + string.Join('", "', pOpts.ConstCase) + '"] }';
  WriteAscii(W('drag-lint-lint.json'), [Cfg + ' }']);
  Result:= True;
  for var P: string in ['A|A\A.dpr', 'B|B\B.dpr', 'C|C\C.dproj', 'D|D\D.dpr'] do
  begin
    var Parts: TArray<string>:= P.Split(['|']);
    var R: TDLProcResult:= TDLProcess.Run(FExe, ['index', '--project', W(Parts[1]), '--db', TT4fDb.Guard(W(Parts[0] + '.sqlite'))], FWork);
    FAllOut.Append(R.Both);
    if R.ExitCode <> 0 then
      Result:= False;
  end;
  if pOpts.Library_ then
  begin
    var R: TDLProcResult:= TDLProcess.Run(FExe, ['index', W('shared'), '--db', TT4fDb.Guard(W('LIB.sqlite'))], FWork);
    FAllOut.Append(R.Both);
    if R.ExitCode <> 0 then
      Result:= False;
  end;
end;

/// <summary>A JSON member as text ('' when absent or null).</summary>
function JStr(pJ: TJSONValue; const pKey: string): string;
begin
  var V: TJSONValue:= pJ.FindValue(pKey);
  Result:= if (V = nil) or (V is TJSONNull) then '' else V.Value;
end;

/// <summary>The finding at line 6 of the --json output: its projects[] as 'name=index=refs' joined by ','; '' when absent.</summary>
function JsonProjects(const pJson: string; out pCount: Integer; out pShown: string): string;
begin
  Result:= '';
  pCount:= -1;
  pShown:= pJson;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    if V is not TJSONArray then
      Exit;
    for var E: TJSONValue in V as TJSONArray do
      if JStr(E, 'line') = DeclLine.ToString then
      begin
        pShown:= E.ToJSON;
        var Ps: TJSONValue:= E.FindValue('projects');
        pCount:= 0;
        if Ps is TJSONArray then
          for var P: TJSONValue in TJSONArray(Ps) do
          begin
            Inc(pCount);
            var One: string:= JStr(P, 'name') + '=' + JStr(P, 'index') + '=' + JStr(P, 'refs');
            Result:= if Result = '' then One else Result + ',' + One;
          end;
        Exit;
      end;
  finally
    V.Free;
  end;
end;

procedure CheckPreviewApply(pRec: TC4Rec; pM: TMpr);
begin
  pRec.Add(F1, pM.Reset(TResetOpts.Default_), '');
  var Q: string:= pM.Run(['query', '--name', 'uShared', '--exact', '--db', pM.W('C.sqlite')]);
  pRec.Add(F2, TH12.Match(Q, 'uShared'), Lines(Q, 'uShared|no '));
  var Lf: string:= pM.Run(['lint', pM.W('shared\uShared.pas'), '--db', pM.W('A.sqlite'), '--rule', 'const-casing']);
  pRec.Add(F3, TH12.Match(Lf, 'uShared\.pas[:(]6\b'), Lines(Lf, 'const-casing'));

  var H0: string:= pM.Hashes;
  var O: string:= pM.FixShared(DeclLine, False);
  pRec.Add(P1, TH12.Match(O, OwnersLine), Lines(O, '^rename-'));
  pRec.Add(P2, TH12.Match(O, '(?s)rename-project: A index=fresh.*rename-project: B index=fresh.*rename-project: C index=fresh'), '');
  pRec.Add(P3, not TH12.Match(O, 'rename-project: D'), '');
  pRec.Add(P4, TH12.Match(O, TargetLine), Lines(O, '^rename-target'));
  pRec.Add(P5, pM.Hashes = H0, '');
  var Oj: string:= pM.RunStdout(['lint', '--file', pM.W('shared\uShared.pas'), '--db', pM.W('A.sqlite'), '--fix', '--fix-line', DeclLine.ToString,
    '--fix-rule', 'const-casing', '--json']);
  var Cnt: Integer;
  var Shown: string;
  var Ps: string:= JsonProjects(Oj, Cnt, Shown);
  pRec.Add(P6, (Cnt = Owners) and SameText(Ps, 'A=fresh=1,B=fresh=1,C=fresh=1'), Shown);

  var TwinBefore: string:= FileHash(pM.W('twin\uShared.pas')) + FileHash(pM.W('D\uD.pas'));
  O:= pM.FixShared(DeclLine, True);
  var S: string:= pM.Txt('shared\uShared.pas');
  var SL: TArray<string>:= S.Split([#13#10]);
  pRec.Add(A1, (TRegEx.Matches(S, 'MyConst').Count = 1) and (Length(SL) >= DeclLine) and SameText(SL[DeclLine - 1], '  MyConst = 1;'), Lines(O, '^(rename-|autofix)'));
  pRec.Add(A2, TH12.Match(pM.Txt('A\uA.pas'), 'Result:= MyConst;') and TH12.Match(pM.Txt('B\uB.pas'), 'Result:= MyConst;') and
    TH12.Match(pM.Txt('C\uMid.pas'), 'Result:= MyConst;'), '');
  pRec.Add(A3, not TH12.Match(pM.Txt('shared\uShared.pas') + pM.Txt('A\uA.pas') + pM.Txt('B\uB.pas') + pM.Txt('C\uMid.pas'), 'My_Const'), '');
  pRec.Add(A4, FileHash(pM.W('twin\uShared.pas')) + FileHash(pM.W('D\uD.pas')) = TwinBefore, '');
  pRec.Add(A5, TH12.Match(O, TargetLine), Lines(O, '^rename-target'));
end;

procedure CheckSplitDrop(pRec: TC4Rec; pM: TMpr);
begin
  var Opts: TResetOpts:= TResetOpts.Default_;
  Opts.BExtra:= ['  MyConst = 2;'];
  pRec.Add(S0, pM.Reset(Opts), '');
  var O: string:= pM.FixShared(DeclLine, True);
  pRec.Add(S1, TH12.Match(O, '(?m)^rename-target: L6 My_Const -> MY_CONST apply A=1 B=1 C=1\r?$'), Lines(O, '^(rename-target|autofix)'));
  pRec.Add(S2, CMatch(pM.Txt('shared\uShared.pas'), '  MY_CONST = 1;') and CMatch(pM.Txt('A\uA.pas'), 'Result:= MY_CONST;') and
    CMatch(pM.Txt('B\uB.pas'), 'Result:= MY_CONST;') and CMatch(pM.Txt('C\uMid.pas'), 'Result:= MY_CONST;') and
    CMatch(pM.Txt('B\uB.pas'), '  MyConst = 2;'), '');
  Opts.BExtra:= ['  MyConst = 2;', '  MY_CONST = 3;'];
  pRec.Add(S3, pM.Reset(Opts), '');
  var H0: string:= pM.Hashes;
  O:= pM.FixShared(DeclLine, True);
  pRec.Add(S4, pM.Hashes = H0, Lines(O, '^(rename-|autofix)'));
  pRec.Add(S5, TH12.Match(LastAutofix(O), '^autofix: rename refused -- .*project B'), Lines(O, '^autofix'));

  Opts:= TResetOpts.Default_;
  Opts.SharedConsts:= ['  My_Const = 1;', '  Other_Const = 2;'];
  Opts.Expr:= 'My_Const + Other_Const';
  Opts.BExtra:= ['  OtherConst = 3;'];
  Opts.ConstCase:= ['PascalCase'];
  pRec.Add(D0, pM.Reset(Opts), '');
  O:= pM.Run(['lint', '--file', pM.W('shared\uShared.pas'), '--db', pM.W('A.sqlite'), '--fix', '--apply']);
  pRec.Add(D1, CMatch(pM.Txt('shared\uShared.pas'), '  MyConst = 1;') and CMatch(pM.Txt('A\uA.pas'), 'MyConst \+ Other_Const') and
    CMatch(pM.Txt('B\uB.pas'), 'MyConst \+ Other_Const') and CMatch(pM.Txt('C\uMid.pas'), 'MyConst \+ Other_Const'), Lines(O, '^(rename-|autofix)'));
  pRec.Add(D2, CMatch(pM.Txt('shared\uShared.pas'), '  Other_Const = 2;') and
    not CMatch(pM.Txt('shared\uShared.pas') + pM.Txt('A\uA.pas') + pM.Txt('C\uMid.pas'), 'OtherConst'), '');
  pRec.Add(D3, TH12.Match(O, 'rename-target: L7 Other_Const -> OtherConst dropped project B'), Lines(O, '^rename-target'));
end;

procedure CheckStaleWrongDb(pRec: TC4Rec; pM: TMpr);
begin
  pRec.Add(R0, pM.Reset(TResetOpts.Default_), '');
  var B: string:= TFile.ReadAllText(pM.W('B\uB.pas'));
  TFile.WriteAllText(pM.W('B\uB.pas'), '// an edit after indexing'#13#10 + B, TEncoding.ASCII);
  // Ruling 12: the PREVIEW never reindexes -- it reports the stale owner and plans on the index as it is
  var BStamp: string:= DbStamp(pM.W('B.sqlite'));
  var H0: string:= pM.Hashes;
  var O: string:= pM.FixShared(DeclLine, False);
  pRec.Add(RP1, TH12.Match(O, '(?m)^rename-project: B index=stale \(1 changed file\(s\)\)\r?$'), Lines(O, '^rename-project'));
  pRec.Add(RP2, DbStamp(pM.W('B.sqlite')) = BStamp, BStamp + ' -> ' + DbStamp(pM.W('B.sqlite')));
  pRec.Add(RP3, TH12.Match(O, '(?m)^rename-target: L6 My_Const -> MyConst apply '), Lines(O, '^(rename-target|autofix)'));
  pRec.Add(RP4, pM.Hashes = H0, '');
  O:= pM.FixShared(DeclLine, True);
  pRec.Add(R1, TH12.Match(O, '(?m)^rename-project: B index=reindexed\r?$'), Lines(O, '^rename-project'));
  pRec.Add(R2, CMatch(pM.Txt('B\uB.pas'), 'Result:= MyConst;') and not TH12.Match(pM.Txt('B\uB.pas'), 'My_Const') and
    TH12.Match(pM.Txt('B\uB.pas'), '^// an edit after indexing'), Lines(O, '^(rename-target|autofix)'));

  // wrongdb (T1): C's DB is really project A's closure; the stamped project_tag names A, so C is unverified and the rename is refused.
  pRec.Add(WD0, pM.Reset(TResetOpts.Default_), '');
  pM.Run(['index', '--project', pM.W('A\A.dpr'), '--db', TT4fDb.Guard(pM.W('C.sqlite')), '--rebuild']);
  var CDproj: string:= pM.W('C\C.dproj');
  O:= pM.FixShared(DeclLine, False);
  pRec.Add(WD1, TH12.Match(O, '(?m)^rename-project: C index=unverified \(' + TRegEx.Escape('index was built from project A, not C.dproj -- rebuild it: drag-lint index --project ' +
    CDproj + ' --db ' + pM.W('C.sqlite') + ' --rebuild') + '\)\r?$'), Lines(O, '^rename-project'));
  pRec.Add(WD2, TH12.Match(O, '(?m)^rename-target: L6 My_Const -> \S+ dropped project C: unverified'), Lines(O, '^rename-target'));
  H0:= pM.Hashes;
  var CStamp: string:= DbStamp(pM.W('C.sqlite'));
  O:= pM.FixShared(DeclLine, True);
  pRec.Add(WD3, pM.Hashes = H0, Lines(O, '^(rename-|autofix)'));
  pRec.Add(WD4, TH12.Match(LastAutofix(O), '^autofix: rename refused -- .*project C'), LastAutofix(O));
  pRec.Add(WD5, DbStamp(pM.W('C.sqlite')) = CStamp, CStamp + ' -> ' + DbStamp(pM.W('C.sqlite')));
end;

procedure CheckMembers(pRec: TC4Rec; pM: TMpr);
begin
  // member-missing (T2): a member added to C.dproj (only there) after C was indexed
  pRec.Add(MM0, pM.Reset(TResetOpts.Default_), '');
  var Late: string:= pM.W('C\uLate.pas');
  WriteAscii(Late, UnitUser('uLate', 'My_Const', [], ['uShared']));
  WriteAscii(pM.W('C\C.dproj'), ['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '<PropertyGroup>',
    '<MainSource>C.dpr</MainSource>', '<DCC_UnitSearchPath>..\shared;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>', '</PropertyGroup>',
    '<ItemGroup>', '<DCCReference Include="uLate.pas"/>', '</ItemGroup>', '</Project>']);
  var H0: string:= pM.Hashes + FileHash(Late);
  var CStamp: string:= DbStamp(pM.W('C.sqlite'));
  var O: string:= pM.FixShared(DeclLine, False);
  pRec.Add(MM1, TH12.Match(O, '(?m)^rename-project: C index=stale \(1 project member\(s\) not in the index: ' + TRegEx.Escape(Late) + '\)\r?$'),
    Lines(O, '^rename-project'));
  pRec.Add(MM2, TH12.Match(O, '(?m)^rename-target: L6 My_Const -> MyConst apply '), Lines(O, '^rename-target'));
  pRec.Add(MM3, (pM.Hashes + FileHash(Late) = H0) and (DbStamp(pM.W('C.sqlite')) = CStamp), '');
  O:= pM.FixShared(DeclLine, True);
  pRec.Add(MM4, TH12.Match(O, '(?m)^rename-project: C index=reindexed\r?$'), Lines(O, '^rename-project'));
  pRec.Add(MM5, CMatch(pM.Txt('C\uLate.pas'), 'Result:= MyConst;') and not TH12.Match(pM.Txt('C\uLate.pas'), 'My_Const'), Lines(O, '^(rename-|autofix)'));
  pRec.Add(MM6, TH12.Match(O, '(?m)^rename-target: L6 My_Const -> MyConst apply A=1 B=1 C=2\r?$'), Lines(O, '^rename-target'));

  // transitive-missing (B-03): uMid's uses names uExtra, which no project file lists and which did not exist at index time
  var Opts: TResetOpts:= TResetOpts.Default_;
  Opts.MidUses:= ['uShared', 'uExtra'];
  pRec.Add(TM0, pM.Reset(Opts), '');
  var Extra: string:= pM.W('shared\uExtra.pas');
  WriteAscii(Extra, UnitUser('uExtra', 'My_Const', [], ['uShared']));
  H0:= pM.Hashes + FileHash(Extra);
  CStamp:= DbStamp(pM.W('C.sqlite'));
  O:= pM.FixShared(DeclLine, False);
  pRec.Add(TM1, TH12.Match(O, '(?m)^rename-project: C index=stale \(1 project member\(s\) not in the index: ' + TRegEx.Escape(Extra) + '\)\r?$'),
    Lines(O, '^rename-project'));
  pRec.Add(TM2, (pM.Hashes + FileHash(Extra) = H0) and (DbStamp(pM.W('C.sqlite')) = CStamp), '');
  O:= pM.FixShared(DeclLine, True);
  pRec.Add(TM3, TH12.Match(O, '(?m)^rename-project: C index=reindexed\r?$'), Lines(O, '^rename-project'));
  pRec.Add(TM4, CMatch(pM.Txt('shared\uExtra.pas'), 'Result:= MyConst;') and not TH12.Match(pM.Txt('shared\uExtra.pas') + pM.Txt('C\uMid.pas'), 'My_Const'),
    Lines(O, '^(rename-|autofix)'));
  pRec.Add(TM5, TH12.Match(O, '(?m)^rename-target: L6 My_Const -> MyConst apply A=1 B=1 C=2\r?$'), Lines(O, '^rename-target'));
  // the bytes, not the plan: C's index after a fresh incremental run holds no My_Const, and dcc64 compiles C
  pM.Run(['index', '--project', pM.W('C\C.dproj'), '--db', TT4fDb.Guard(pM.W('C.sqlite'))]);
  var Sq: string:= pM.RunStdout(['sql', '--query', 'select (select count(*) from symbols where name = ''My_Const'') + (select count(*) from refs where name_text = ''My_Const'')',
    '--db', pM.W('C.sqlite'), '--json']);
  var Left: string:= 'unparsed: ' + Sq;
  var V: TJSONValue:= TH12.JsonOf(Sq);
  try
    var Rows: TJSONValue:= if V <> nil then V.FindValue('rows') else nil;
    if (Rows is TJSONArray) and (TJSONArray(Rows).Count > 0) and (TJSONArray(Rows).Items[0] is TJSONArray) then
      Left:= TJSONArray(TJSONArray(Rows).Items[0]).Items[0].Value;
  finally
    V.Free;
  end;
  pRec.Add(TM6, Left = '0', 'got: ' + Left);
  var COut: string:= pM.W('C\out');
  TDirectory.CreateDirectory(COut);
  var Bat: string:= pM.W('C\build_c.bat');
  WriteAscii(Bat, ['@echo off', 'call "' + T4E_RSVARS + '"', 'cd /d "' + pM.W('C') + '"',
    'dcc64 -U"..\shared" -E"' + COut + '" -N0"' + COut + '" C.dpr', 'echo BUILD_EXITCODE=%ERRORLEVEL%']);
  var Build: TDLProcResult:= TT4eDcc.GatedRun('cmd.exe', ['/c', Bat], pM.W('C'));
  pRec.Add(TM7, TH12.Match(Build.StdOut, 'BUILD_EXITCODE=0') and TFile.Exists(TPath.Combine(COut, 'C.exe')), Lines(Build.StdOut, 'Error|Fatal|BUILD_EXITCODE'));
end;

procedure CheckUnindexedCorruptLibrary(pRec: TC4Rec; pM: TMpr);
begin
  // unindexed (Ruling 14): a configured section whose DB FILE does not exist is "no index"
  var Opts: TResetOpts:= TResetOpts.Default_;
  Opts.Unindexed:= True;
  pRec.Add(W0, pM.Reset(Opts), '');
  var EDb: string:= pM.W('E-never-built.sqlite');
  var O: string:= pM.Run(['lint', '--file', pM.W('A\uA.pas'), '--db', pM.W('A.sqlite'), '--fix', '--fix-line', LocalLine.ToString, '--fix-rule', 'const-casing', '--apply']);
  pRec.Add(W1, not TH12.Match(pM.Txt('A\uA.pas'), 'Local_Const') and not TH12.Match(LastAutofix(O), 'refused'), Lines(O, '^(rename-|autofix)'));
  pRec.Add(W2, TH12.Match(O, '(?m)^rename-unindexed: E \(' + TRegEx.Escape(EDb) + '\)\r?$'), Lines(O, '^rename-'));
  pRec.Add(W3, not TH12.Match(O, '(?m)^rename-unknown:'), Lines(O, '^rename-unknown'));
  O:= pM.FixShared(DeclLine, True);
  pRec.Add(W4, TH12.Match(pM.Txt('A\uA.pas'), 'Result:= MyConst;') and TH12.Match(pM.Txt('B\uB.pas'), 'Result:= MyConst;') and
    TH12.Match(pM.Txt('C\uMid.pas'), 'Result:= MyConst;'), Lines(O, '^(rename-|autofix)'));
  pRec.Add(W5, TH12.Match(O, OwnersLine), Lines(O, '^rename-owners'));
  pRec.Add(W6, not TFile.Exists(EDb), '');

  // corrupt-db
  pRec.Add(X0, pM.Reset(TResetOpts.Default_), '');
  TFile.Copy(pM.W('B.sqlite'), pM.W('B.keep'));
  var Junk: TBytes;
  SetLength(Junk, CorruptSize);
  FillChar(Junk[0], CorruptSize, CorruptByte);
  TFile.WriteAllBytes(pM.W('B.sqlite'), Junk);
  var H0: string:= pM.Hashes;
  O:= pM.FixShared(DeclLine, True);
  pRec.Add(X1, pM.Hashes = H0, Lines(O, '^(rename-|autofix)'));
  pRec.Add(X2, TH12.Match(O, '(?m)^rename-unknown: ' + TRegEx.Escape(pM.W('B.sqlite')) + ': '), Lines(O, '^rename-unknown'));
  pRec.Add(X3, TH12.Match(LastAutofix(O), '^autofix: rename refused -- '), Lines(O, '^autofix'));
  TFile.Delete(pM.W('B.sqlite'));
  TFile.Move(pM.W('B.keep'), pM.W('B.sqlite'));

  // library-owner
  Opts:= TResetOpts.Default_;
  Opts.Library_:= True;
  pRec.Add(L0, pM.Reset(Opts), '');
  H0:= pM.Hashes;
  O:= pM.FixShared(DeclLine, True);
  pRec.Add(L1, pM.Hashes = H0, Lines(O, '^(rename-|autofix)'));
  pRec.Add(L2, TH12.Match(LastAutofix(O), '^autofix: rename refused -- .*library LIB'), Lines(O, '^autofix'));
end;

procedure CheckManifestOwners(pRec: TC4Rec; pM: TMpr);
begin
  // fix round 1 (I1): the engine manifest lists only A; a truncated LOCAL manifest would add B and C
  pRec.Add(M0, pM.Reset(TResetOpts.Default_), '');
  pM.Manifest(['{ "indexes": { "sections": [', '  { "name": "A", "include": ["' + pM.JP('A\A.dpr') + '"], "db": "' + pM.JP('A.sqlite') + '" }', ']}}']);
  WriteAscii(pM.W('.drag-lint.json'), ['{ "indexes": { "sections": [', '  { "name": "B", "include": ["' + pM.JP('B\B.dpr') + '"], "db": "' + pM.JP('B.sqlite') + '" },',
    '  { "name": "C", "include": ["' + pM.JP('C') + '']);
  var H0: string:= pM.Hashes;
  var O: string:= pM.FixShared(DeclLine, True);
  pRec.Add(M1, pM.Hashes = H0, Lines(O, '^(rename-|autofix)'));
  pRec.Add(M2, TH12.Match(LastAutofix(O), '^autofix: rename refused -- .*manifest'), LastAutofix(O));
  TFile.Delete(pM.W('.drag-lint.json'));

  // fix round 1 (I2) (i): two owners, BOTH unverified: folder DBs over shared\, made stale
  pRec.Add(V0, pM.Reset(TResetOpts.Default_), '');
  pM.Manifest(['{ "indexes": { "sections": [', '  { "name": "FA", "include": ["' + pM.JP('shared') + '"], "db": "' + pM.JP('FA.sqlite') + '" },',
    '  { "name": "FB", "include": ["' + pM.JP('shared') + '"], "db": "' + pM.JP('FB.sqlite') + '" }', ']}}']);
  pM.Run(['index', pM.W('shared'), '--db', TT4fDb.Guard(pM.W('FA.sqlite'))]);
  pM.Run(['index', pM.W('shared'), '--db', TT4fDb.Guard(pM.W('FB.sqlite'))]);
  TFile.AppendAllText(pM.W('shared\uShared.pas'), '// edited after indexing'#13#10, TEncoding.ASCII);
  H0:= pM.Hashes;
  O:= pM.FixShared(DeclLine, True);
  pRec.Add(V1, pM.Hashes = H0, Lines(O, '^(rename-|autofix)'));
  pRec.Add(V2, TH12.Match(O, '(?m)^rename-target: L6 My_Const -> \S+ dropped .*unverified'), Lines(O, '^rename-target'));
  pRec.Add(V3, TH12.Match(LastAutofix(O), '^autofix: rename refused -- .*unverified'), LastAutofix(O));
  O:= pM.Run(['lint', '--file', pM.W('shared\uShared.pas'), '--db', pM.W('A.sqlite'), '--fix', '--apply']);
  pRec.Add(V4, TH12.Match(O, '(?m)^rename-target: L6 My_Const -> \S+ dropped ') and (pM.Hashes = H0), Lines(O, '^(rename-target|autofix)'));

  // (ii) NO owner at all, one DB that cannot be read
  pRec.Add(K0, pM.Reset(TResetOpts.Default_), '');
  var Junk: TBytes;
  SetLength(Junk, CorruptSize);
  FillChar(Junk[0], CorruptSize, CorruptByte);
  TFile.WriteAllBytes(pM.W('BAD.sqlite'), Junk);
  pM.Manifest(['{ "indexes": { "sections": [', '  { "name": "D", "include": ["' + pM.JP('D\D.dpr') + '"], "db": "' + pM.JP('D.sqlite') + '" },',
    '  { "name": "BAD", "include": ["' + pM.JP('B\B.dpr') + '"], "db": "' + pM.JP('BAD.sqlite') + '" }', ']}}']);
  H0:= pM.Hashes;
  O:= pM.FixShared(DeclLine, True);
  pRec.Add(K1, pM.Hashes = H0, Lines(O, '^(rename-|autofix)'));
  pRec.Add(K2, TH12.Match(O, '(?m)^rename-unknown: ' + TRegEx.Escape(pM.W('BAD.sqlite'))) and
    TH12.Match(LastAutofix(O), '^autofix: rename refused -- ownership unknown'), LastAutofix(O));
end;

procedure CheckDefaultOn(pRec: TC4Rec; pM: TMpr);
begin
  // default-ON (lane A7, 1.37.0): a BATCH run plans the multi-project rename with no config key and no --fix-naming
  pRec.Add(N0, pM.Reset(TResetOpts.Default_), '');
  var H0: string:= pM.Hashes;
  var O: string:= pM.Run(['lint', '--file', pM.W('shared\uShared.pas'), '--db', pM.W('A.sqlite'), '--fix']);
  pRec.Add(N1, TH12.Match(O, OwnersLine) and TH12.Match(O, TargetLine), Lines(O, '^rename-'));
  pRec.Add(N2, not TH12.Match(O, 'NOT opted in') and (pM.Hashes = H0) and TH12.Match(O, '(?m)^rename: 1 symbol\(s\) across 3 project\(s\)\r?$'),
    Lines(O, '^(rename|NOT)'));
  O:= pM.Run(['lint', '--file', pM.W('shared\uShared.pas'), '--db', pM.W('A.sqlite'), '--fix', '--fix-naming']);
  pRec.Add(N3, TH12.Match(O, OwnersLine) and TH12.Match(O, TargetLine), Lines(O, '^rename-'));
  var Opts: TResetOpts:= TResetOpts.Default_;
  Opts.NoOptIn:= True;
  pRec.Add(N4, pM.Reset(Opts), '');
  O:= pM.Run(['lint', '--file', pM.W('shared\uShared.pas'), '--db', pM.W('A.sqlite'), '--fix', '--apply']);
  pRec.Add(N4b, TH12.Match(O, 'autofix_off') and not TH12.Match(O, '(?m)^rename-') and (pM.Hashes = H0), Lines(O, '^(rename|autofix|drag-lint: note)'));
  pRec.Add(N4c, pM.Reset(TResetOpts.Default_), '');
  O:= pM.Run(['lint', '--file', pM.W('shared\uShared.pas'), '--db', pM.W('A.sqlite'), '--fix', '--apply']);
  pRec.Add(N5, CMatch(pM.Txt('shared\uShared.pas'), '  MyConst = 1;') and TH12.Match(pM.Txt('A\uA.pas'), 'Result:= MyConst;') and
    TH12.Match(pM.Txt('B\uB.pas'), 'Result:= MyConst;') and TH12.Match(pM.Txt('C\uMid.pas'), 'Result:= MyConst;'), Lines(O, '^(rename-|autofix)'));
  pRec.Add(N6, pM.Reset(TResetOpts.Default_), '');
  O:= pM.Run(['lint', '--file', pM.W('A\uA.pas'), '--db', pM.W('A.sqlite'), '--fix', '--fix-naming']);
  pRec.Add(N7, TH12.Match(O, '(?m)^rename-local: 1\r?$'), Lines(O, '^(rename-|autofix)'));
  O:= pM.Run(['lint', '--file', pM.W('A\uA.pas'), '--db', pM.W('A.sqlite'), '--fix']);
  pRec.Add(N8, not TH12.Match(O, '(?m)^rename-'), Lines(O, '^rename-'));

  // single-project
  pRec.Add(U0, pM.Reset(TResetOpts.Default_), '');
  O:= pM.Run(['lint', '--file', pM.W('A\uA.pas'), '--db', pM.W('A.sqlite'), '--fix', '--fix-line', LocalLine.ToString, '--fix-rule', 'const-casing']);
  pRec.Add(U1, not TH12.Match(O, '(?m)^rename-'), Lines(O, '^rename-'));
  pRec.Add(U2, TH12.Match(O, '(?m)^autofix: 1 fixable finding\(s\) -- pass --apply to write\r?$'), Lines(O, '^autofix'));
  pRec.Add(Z1, not TH12.Match(pM.AllOut, TRegEx.Escape(MachineManifest)), '');
end;

/// <summary>The Z2 stand-ins: DLTESTER_PS2511C_REALDBS, else two sentinel files planted under pRoot. Never a real DB path.</summary>
/// <exception cref="EArgumentException">A listed path is a real index DB (TT4fDb.Guard).</exception>
function WatchedDbs(const pRoot: string): TArray<string>;
begin
  Result:= [];
  for var P: string in GetEnvironmentVariable(RealDbsEnv).Split([';'], TStringSplitOptions.ExcludeEmpty) do
    Result:= Result + [TT4fDb.Guard(P)];
  if Length(Result) > 0 then
    Exit;
  var Dir: string:= TPath.Combine(pRoot, 'sentinel');
  TDirectory.CreateDirectory(Dir);
  for var N: string in ['Micronite2027.sqlite', 'DMTEST.sqlite'] do
  begin
    TFile.WriteAllText(TPath.Combine(Dir, N), 'sentinel', TEncoding.ASCII);
    Result:= Result + [TPath.Combine(Dir, N)];
  end;
end;

function RealStamp(const pDbs: TArray<string>): string;
begin
  Result:= '';
  for var P: string in pDbs do
    Result:= Result + Stamp(P) + ',';  // dl:ok concat-in-loop@a1c8 -- REVIEWED 2026-12-23 PS25-11C: a handful of short pieces (at most a few dozen); string.Join would only move the loop
end;

/// <summary>Every case of the runner, in its order, on one engine copy under pWork.</summary>
procedure RunScript(pRec: TC4Rec; const pWork: string);
begin
  TDirectory.CreateDirectory(pWork);
  var M: TMpr:= TMpr.Create(pWork);
  try
    TT4eDcc.BeginTwinBudget;
    try
      CheckPreviewApply(pRec, M);
      CheckSplitDrop(pRec, M);
      CheckStaleWrongDb(pRec, M);
      CheckMembers(pRec, M);
      CheckUnindexedCorruptLibrary(pRec, M);
      CheckManifestOwners(pRec, M);
      CheckDefaultOn(pRec, M);
    finally
      TT4eDcc.EndTwinBudget;
    end;
  finally
    M.Free;
  end;
end;

procedure TDLPs2511cMultiProjectRenameTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Root: string:= TDLWorkDir.New('ps2511c-mpr');
  try
    var Watched: TArray<string>:= WatchedDbs(Root);
    var RealBefore: string:= RealStamp(Watched);
    // E-RENAME-OTHER-PATHS: a naming fix now runs the rename proof, and these fixtures have no library: the proof's own test seam.
    SetEnvironmentVariable(UngatedVar, '1');
    try
      RunScript(FRec, TPath.Combine(Root, 'work'));
    finally
      SetEnvironmentVariable(UngatedVar, nil);
    end;
    var RealAfter: string:= RealStamp(Watched);
    FRec.Add(Z2, RealBefore = RealAfter, RealBefore + ' -> ' + RealAfter);
  finally
    TDLWorkDir.Drop(Root);
  end;
end;

procedure TDLPs2511cMultiProjectRenameTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2511cMultiProjectRenameTest.T1Ps2511cMprCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Ps2511cMprCheck', [F1, F2, F3, P1, P2, P3, P4, P5, P6, A1, A2, A3, A4, A5, S0, S1, S2, S3, S4, S5, D0, D1, D2, D3,
    R0, RP1, RP2, RP3, RP4, R1, R2, WD0, WD1, WD2, WD3, WD4, WD5, MM0, MM1, MM2, MM3, MM4, MM5, MM6, TM0, TM1, TM2, TM3, TM4, TM5, TM6,
    TM7, W0, W1, W2, W3, W4, W5, W6, X0, X1, X2, X3, L0, L1, L2, M0, M1, M2, V0, V1, V2, V3, V4, K0, K1, K2, N0, N1, N2, N3, N4, N4b,
    N4c, N5, N6, N7, N8, U0, U1, U2, Z1, Z2]);
  TDUnitX.RegisterTestFixture(TDLPs2511cMultiProjectRenameTest);

end.
