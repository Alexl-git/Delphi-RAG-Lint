unit DLT.T4e10.Gate;

/// <summary>DTEST4E slice t4e10: the helpers the compile-gate runners share (run_v166_GATE_A_proof, run_v167_RCF1, run_v167_RCF3): a scratch copy of a fixture project, `index --project`, `lint --json` finding counts, `lint --fix --apply` through the compile gate (one TT4eDcc.Slot held for the engine call, which spawns msbuild), SHA1 of a file and the "no dlgp proof line left" scan.</summary>
/// <remarks>Engine calls take the PROCESS route (TDLPaths.EngineExe) with a scratch working folder outside C:\Projects. The scratch folder is a TT4e10Fx; free the TGate to drop it. Not thread-safe.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.T4e10.Common;

type
  /// <summary>One scratch copy of a fixture project (unit under test, project, DB).</summary>
  TGateCase = record
    /// <summary>Scratch folder of the copy.</summary>
    Dir: string;
    /// <summary>The .dproj copy.</summary>
    Proj: string;
    /// <summary>The unit the fix is applied to.</summary>
    UnitPath: string;
    /// <summary>Index DB of the copy.</summary>
    Db: string;
  end;

  /// <summary>Exit code and merged output of an engine call.</summary>
  TGateRes = record
    /// <summary>Process exit code.</summary>
    Code: Integer;
    /// <summary>Stdout + stderr.</summary>
    Out: string;
  end;

  /// <summary>Scratch folder plus the engine helpers of the gate twins.</summary>
  TGate = class
  strict private
    FFx: TT4e10Fx;
    FSeq: Integer;
    FJson: TJSONValue;
  public
    /// <summary>Creates the scratch folder.</summary>
    /// <param name="pTag">Folder tag.</param>
    constructor Create(const pTag: string);
    /// <summary>Frees the scratch folder and the parsed catalog.</summary>
    destructor Destroy; override;
    /// <summary>The scratch folder.</summary>
    /// <returns>Absolute path.</returns>
    function Work: string;
    /// <summary>A new numbered scratch copy: pFiles (repo-relative) are copied into it, pUnitSrc becomes pUnitName, then it is indexed.</summary>
    /// <param name="pFiles">Repo-relative files copied by name (the demo .dpr/.dproj, support units).</param>
    /// <param name="pUnitSrc">Repo-relative source of the unit under test.</param>
    /// <param name="pUnitName">File name of the unit in the copy.</param>
    /// <param name="pProjName">File name of the .dproj in the copy.</param>
    /// <returns>The case.</returns>
    /// <exception cref="ET4e10">The index call failed (the runner throws the same).</exception>
    function NewCopy(const pFiles: array of string; const pUnitSrc, pUnitName, pProjName: string): TGateCase;
    /// <summary>New-Copy of GATE-A: a numbered scratch copy of a whole fixture folder, then indexed.</summary>
    /// <param name="pSrcRel">Repo-relative fixture folder.</param>
    /// <param name="pUnitName">Unit under test (file name).</param>
    /// <param name="pProjName">The .dproj file name.</param>
    /// <returns>The case.</returns>
    function NewCopyDir(const pSrcRel, pUnitName, pProjName: string): TGateCase;
    /// <summary>Index-Copy of the runners: `index --project P --db D --library-db none`.</summary>
    /// <param name="pC">The case.</param>
    /// <exception cref="ET4e10">Exit code not 0.</exception>
    procedure IndexCopy(const pC: TGateCase);
    /// <summary>Found() of the runners: the number of `"rule": "id"` hits of `lint --in unit --json` (stdout only).</summary>
    /// <param name="pC">The case; an empty Db lints the unit without an index (no --db).</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pEnable">True: --enable and --rule; False: neither (the OFF control).</param>
    /// <returns>The hit count.</returns>
    function Found(const pC: TGateCase; const pRule: string; pEnable: Boolean): Integer;
    /// <summary>Fix() of the runners: `lint --in unit --enable R --fix [--fix-rule R] --apply --no-backup --rsvars .. --project P` plus extras, inside one gate slot.</summary>
    /// <param name="pC">The case.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pProj">Project the gate builds (the case's own, or a sibling's).</param>
    /// <param name="pExtra">Extra arguments.</param>
    /// <param name="pNamed">False: no --fix-rule (batch fix).</param>
    /// <param name="pLine">GATE-A only: --enable/--fix-rule/--fix-line form (pLine &gt; 0 adds --fix-line N).</param>
    /// <returns>Exit code and merged output.</returns>
    function Fix(const pC: TGateCase; const pRule, pProj: string; const pExtra: array of string; pNamed: Boolean;
      pLine: Integer = 0): TGateRes;  // dl:ok default-parameter@a5cf -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the default is the runner common case
    /// <summary>The parsed `rules --json` catalog (owned here).</summary>
    /// <returns>The root object or nil.</returns>
    function Catalog: TJSONObject;
    /// <summary>The catalog row of a rule id.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pCount">Out: rows with that id.</param>
    /// <returns>The first row or nil.</returns>
    function RuleRow(const pRule: string; out pCount: Integer): TJSONObject;
  end;

/// <summary>Hash() of the runners: SHA1 of a file as hex.</summary>
/// <param name="pPath">File.</param>
/// <returns>The hash.</returns>
function GateHash(const pPath: string): string;

/// <summary>NoMarker() of the runners: no .pas/.dpr/.inc below the folder holds a dlgp- proof line.</summary>
/// <param name="pDir">Folder.</param>
/// <returns>True when none does.</returns>
function GateNoMarker(const pDir: string): Boolean;

/// <summary>A JSON boolean member (PowerShell [bool] cast of the member).</summary>
/// <param name="pRow">Row.</param>
/// <param name="pKey">Member.</param>
/// <returns>True when present and true.</returns>
function GateBool(pRow: TJSONObject; const pKey: string): Boolean;

/// <summary>The proof line every gated fix must print.</summary>
const
  GATE_PROOF_RX = 'compile gate: proof: build 2 compiled every rewritten source file \(1\)';

implementation

uses
  System.IOUtils,
  System.Hash,
  System.Classes,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T2c4.Common;

const
  RSVARS_SWITCH = '--rsvars';

function GateHash(const pPath: string): string;
begin
  var H: THashSHA1:= THashSHA1.Create;
  H.Update(TFile.ReadAllBytes(pPath));
  Result:= H.HashAsString;
end;

function GateNoMarker(const pDir: string): Boolean;
begin
  Result:= True;
  for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
    if MatchText(TPath.GetExtension(F), ['.pas', '.dpr', '.inc']) and (TFile.ReadAllText(F).Contains('dlgp-')) then
      Exit(False);
end;

function GateBool(pRow: TJSONObject; const pKey: string): Boolean;
begin
  Result:= (pRow <> nil) and (pRow.GetValue(pKey) is TJSONTrue);
end;

constructor TGate.Create(const pTag: string);
begin
  inherited Create;
  FFx:= TT4e10Fx.Create(pTag);
end;

destructor TGate.Destroy;
begin
  FJson.Free;
  FFx.Free;
  inherited Destroy;
end;

function TGate.Work: string;
begin
  Result:= FFx.Work;
end;

function TGate.NewCopy(const pFiles: array of string; const pUnitSrc, pUnitName, pProjName: string): TGateCase;
begin
  Inc(FSeq);
  Result.Dir:= FFx.P('c' + FSeq.ToString);
  TDirectory.CreateDirectory(Result.Dir);
  for var F: string in pFiles do
    TFile.Copy(TDLPaths.Repo(F), TPath.Combine(Result.Dir, TPath.GetFileName(F)), True);
  Result.UnitPath:= TPath.Combine(Result.Dir, pUnitName);
  TFile.Copy(TDLPaths.Repo(pUnitSrc), Result.UnitPath, True);
  Result.Proj:= TPath.Combine(Result.Dir, pProjName);
  Result.Db:= TPath.Combine(Result.Dir, 'p.sqlite');
  IndexCopy(Result);
end;

function TGate.NewCopyDir(const pSrcRel, pUnitName, pProjName: string): TGateCase;
begin
  Inc(FSeq);
  Result.Dir:= FFx.P('c' + FSeq.ToString);
  TDirectory.Copy(TDLPaths.Repo(pSrcRel), Result.Dir);
  Result.UnitPath:= TPath.Combine(Result.Dir, pUnitName);
  Result.Proj:= TPath.Combine(Result.Dir, pProjName);
  Result.Db:= TPath.Combine(Result.Dir, 'p.sqlite');
  IndexCopy(Result);
end;

procedure TGate.IndexCopy(const pC: TGateCase);
begin
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', pC.Proj, '--db', pC.Db, '--library-db', 'none'], FFx.Work);
  if R.ExitCode <> 0 then
    raise ET4e10.Create('index ' + pC.Dir + ' exit ' + R.ExitCode.ToString);
end;

function TGate.Found(const pC: TGateCase; const pRule: string; pEnable: Boolean): Integer;  // dl:ok boolean-flag-parameter@690d -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
begin
  var A: TArray<string>:= ['lint', '--in', pC.UnitPath, '--json'];
  if pC.Db <> '' then
    A:= A + ['--db', pC.Db];
  if pEnable then
    A:= A + ['--enable', pRule, '--rule', pRule];
  TDLProcess.PlainDefaults:= not pEnable;  { without --enable: what a user gets who switched nothing on }
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, A, FFx.Work);
  TDLProcess.PlainDefaults:= False;
  Result:= C4Cnt(R.StdOut, '"rule"\s*:\s*"' + TRegEx.Escape(pRule) + '"');
end;

function TGate.Fix(const pC: TGateCase; const pRule, pProj: string; const pExtra: array of string; pNamed: Boolean;  // dl:ok boolean-flag-parameter@210a -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
  pLine: Integer): TGateRes;
begin
  var A: TArray<string>:= ['lint', '--in', pC.UnitPath, '--enable', pRule, '--fix'];
  if pC.Db <> '' then
    A:= A + ['--db', pC.Db];
  if pNamed then
    A:= A + ['--fix-rule', pRule];
  if pLine > 0 then
    A:= A + ['--fix-line', pLine.ToString];
  A:= A + ['--apply', '--no-backup', RSVARS_SWITCH, T4E_RSVARS, '--project', pProj];
  for var X: string in pExtra do
    A:= A + [X];
  var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-08 DTEST4E-LINT: the reference IS the held gate slot (the gated fix spawns msbuild); dropping it releases the slot
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, A, FFx.Work, T4E_BUILD_TIMEOUT_MS);
  Held:= nil;
  Result.Code:= R.ExitCode;
  Result.Out:= R.Both;
end;

function TGate.Catalog: TJSONObject;
begin
  if FJson = nil then
    FJson:= TJSONObject.ParseJSONValue(TDLProcess.Run(TDLPaths.EngineExe, ['rules', '--json'], FFx.Work).StdOut);
  Result:= (if FJson is TJSONObject then TJSONObject(FJson) else nil);
end;

function TGate.RuleRow(const pRule: string; out pCount: Integer): TJSONObject;
begin
  Result:= nil;
  pCount:= 0;
  var Cat: TJSONObject:= Catalog;
  if (Cat <> nil) and (Cat.GetValue('rules') is TJSONArray) then
    for var V: TJSONValue in TJSONArray(Cat.GetValue('rules')) do
      if (V is TJSONObject) and (TJSONObject(V).GetValue('id') <> nil) and (TJSONObject(V).GetValue('id').Value = pRule) then
      begin
        if Result = nil then
          Result:= TJSONObject(V);
        Inc(pCount);
      end;
end;

end.
