unit DRagLint.PipeMod.Registry;

(* drag-lint 1.67 lane PIPEMOD-HOST (SPEC-PIPEMOD section 5.6, 3.3 version rule): where the data modules are and
  whether each one can be used.

  Discovery order (the installed-layout rule: explicit manifest > exe dir):
    1. "data": {"modules": {"<kind>": "<absolute exe path>"}} in the manifest the engine resolved (the flat key
       "data.modules.<kind>" is read too);
    2. <exe dir>\modules\dl-data-<kind>.exe;
    3. <exe dir>\modules\x86\dl-data-<kind>.exe.
  Never PATH, never the current directory, never a bare name (the stale-Win32-engine lesson). The FIRST candidate of a
  kind in that order is THE module of the kind -- an unusable one is refused by name, never skipped for the next (an
  explicit choice that silently fell through would run something else than was asked for).
  A probe starts the module, exchanges hello and closes it. module_version different from DRAGLINT_VERSION: a warning
  for a module named by the manifest, a refusal for one in the installed modules folder (they ship together). *)

interface

uses
  System.JSON,
  DRagLint.PipeMod.Client;

const
  /// <summary>Discovery rule 1: named by the manifest.</summary>
  PM_RULE_MANIFEST = 'manifest';
  /// <summary>Discovery rule 2: the installed modules folder.</summary>
  PM_RULE_MODULES = 'modules';
  /// <summary>Discovery rule 3: the 32-bit modules folder.</summary>
  PM_RULE_MODULES_X86 = 'modules\x86';
  /// <summary>File name prefix of every module exe.</summary>
  PM_MODULE_PREFIX = 'dl-data-';
  /// <summary>Refusal: no module of the kind, or its exe is missing.</summary>
  E_MODULE_MISSING = 'E_MODULE_MISSING';
  /// <summary>Refusal: an installed module of another version than the engine.</summary>
  E_MODULE_VERSION = 'E_MODULE_VERSION';

type
  /// <summary>One module candidate and, after a probe, what its hello said.</summary>
  TPmModuleInfo = record
    /// <summary>The kind (from the file name or the manifest key).</summary>
    Kind: string;
    /// <summary>Absolute exe path.</summary>
    Path: string;
    /// <summary>PM_RULE_... that found it.</summary>
    Rule: string;
    /// <summary>True after PmProbeModule.</summary>
    Probed: Boolean;
    /// <summary>True when the probe passed and the version rule allows it.</summary>
    Usable: Boolean;
    /// <summary>The refusal code when it cannot be used ('' when usable).</summary>
    Code: string;
    /// <summary>Why it cannot be used ('' when usable).</summary>
    Reason: string;
    /// <summary>A warning that does not stop it (version differs for a manifest module).</summary>
    Warning: string;
    /// <summary>module_version of hello.</summary>
    Version: string;
    /// <summary>Highest protocol major.</summary>
    Protocol: Integer;
    /// <summary>Lowest protocol major.</summary>
    ProtocolMin: Integer;
    /// <summary>protocol_rev of hello (the minor revision within the major; 1 when the module states none).</summary>
    ProtocolRev: Integer;
    /// <summary>32 or 64.</summary>
    Bitness: Integer;
    /// <summary>Capabilities.</summary>
    Caps: TArray<string>;
    /// <summary>driver.name.</summary>
    DriverName: string;
    /// <summary>driver.version.</summary>
    DriverVersion: string;
    /// <summary>dialect ('' without expr-sql).</summary>
    Dialect: string;
  end;

/// <summary>The manifest file the engine resolved (explicit, APPDATA or exe dir).</summary>
/// <param name="pExeDir">The engine exe folder.</param>
/// <returns>Its path, '' when it does not exist.</returns>
function PmEngineManifestPath(const pExeDir: string): string;

/// <summary>Every candidate module, in rule order, not probed.</summary>
/// <param name="pExeDir">The engine exe folder.</param>
/// <param name="pManifestPath">The manifest ('' = none).</param>
/// <returns>Manifest entries first (in file order), then modules\, then modules\x86\ (by file name).</returns>
function PmDiscoverModules(const pExeDir, pManifestPath: string): TArray<TPmModuleInfo>;

/// <summary>Starts the module, exchanges hello, closes it, and applies the version rule.</summary>
/// <param name="pInfo">The candidate; Probed, Usable, Reason, Warning and the hello fields are set.</param>
/// <param name="pTimeouts">Host timeouts (hello and close are used).</param>
procedure PmProbeModule(var pInfo: TPmModuleInfo; const pTimeouts: TPmTimeouts);

/// <summary>THE module of a kind: the first candidate in rule order, probed.</summary>
/// <param name="pKind">The kind.</param>
/// <param name="pExeDir">The engine exe folder.</param>
/// <param name="pManifestPath">The manifest ('' = none).</param>
/// <param name="pTimeouts">Host timeouts.</param>
/// <param name="pInfo">The module (Reason says why when the result is False).</param>
/// <returns>True when it is usable.</returns>
function PmResolveModule(const pKind, pExeDir, pManifestPath: string; const pTimeouts: TPmTimeouts;
  out pInfo: TPmModuleInfo): Boolean;

/// <summary>The status of a module kind, from a table: every kind that ships is "experimental" in 2.x (the whole data-module
/// feature is opt-in), paradox is "verified on real Paradox tables" (2.2: 69 legacy tables read cleanly), fake is "test-only".</summary>
/// <param name="pKind">The module kind (case-insensitive).</param>
/// <returns>The status text; "experimental" for a kind the table does not name.</returns>
function PmModuleStatus(const pKind: string): string;

/// <summary>The known kinds with their status (data modules --json: known_kinds).</summary>
/// <returns>A new array of {kind, status}; the caller owns it.</returns>
function PmKnownKindsJson: TJSONArray;
/// <summary>The JSON of a module (data modules --json).</summary>
/// <param name="pInfo">The module.</param>
/// <returns>A new object; the caller owns it.</returns>
function PmModuleInfoToJson(const pInfo: TPmModuleInfo): TJSONObject;

implementation

uses
  System.SysUtils,
  DRagLint.Core.Encoding,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.Index.Manifest,
  DRagLint.PipeMod.Protocol;

const
  EXE_EXT = '.exe';
  KEY_DATA = 'data';
  KEY_MODULES = 'modules';
  FLAT_PREFIX = 'data.modules.';
  X86_DIR = 'x86';

function PmEngineManifestPath(const pExeDir: string): string;
var
  VLocation: TManifestLocation;
begin
  VLocation := TInstalledLayout.ManifestLocation(IncludeTrailingPathDelimiter(pExeDir));
  Result := if VLocation.Exists then VLocation.Path else '';
end;

function KindOfFile(const pFile: string): string;
var
  VName: string;
begin
  VName := TPath.GetFileNameWithoutExtension(pFile);
  Result := if StartsText(PM_MODULE_PREFIX, VName) then LowerCase(Copy(VName, Length(PM_MODULE_PREFIX) + 1, MaxInt))
    else '';
end;

function Candidate(const pKind, pPath, pRule: string): TPmModuleInfo;
begin
  Result := Default(TPmModuleInfo);
  Result.Kind := LowerCase(pKind);
  Result.Path := pPath;
  Result.Rule := pRule;
end;

procedure AddManifestEntries(const pManifestPath: string; var pList: TArray<TPmModuleInfo>);
var
  VRoot, VData, VModules: TJSONValue;
  VPath: string;
begin
  if (pManifestPath = '') or not TFile.Exists(pManifestPath) then
    Exit;
  try
    VRoot := TJSONObject.ParseJSONValue(TSourceFile.ReadUserText(pManifestPath));
  except
    on E: Exception do
    begin
      pList := pList + [Candidate('?', pManifestPath, PM_RULE_MANIFEST)];
      pList[High(pList)].Probed := True;
      pList[High(pList)].Code := E_MODULE_MISSING;
      pList[High(pList)].Reason := 'the manifest is not readable JSON: ' + PmAscii(E.Message);
      Exit;
    end;
  end;
  try
    if VRoot is not TJSONObject then
      Exit;
    for var VPair in TJSONObject(VRoot) do
      if StartsText(FLAT_PREFIX, VPair.JsonString.Value) and (VPair.JsonValue is TJSONString) then
        pList := pList + [Candidate(Copy(VPair.JsonString.Value, Length(FLAT_PREFIX) + 1, MaxInt),
          VPair.JsonValue.Value, PM_RULE_MANIFEST)];
    VData := TJSONObject(VRoot).GetValue(KEY_DATA);
    if VData is not TJSONObject then
      Exit;
    VModules := TJSONObject(VData).GetValue(KEY_MODULES);
    if VModules is not TJSONObject then
      Exit;
    for var VPair in TJSONObject(VModules) do
    begin
      VPath := if VPair.JsonValue is TJSONString then VPair.JsonValue.Value else '';
      pList := pList + [Candidate(VPair.JsonString.Value, VPath, PM_RULE_MANIFEST)];
    end;
  finally
    VRoot.Free;
  end;
end;

procedure AddFolder(const pDir, pRule: string; var pList: TArray<TPmModuleInfo>);
var
  VFiles: TArray<string>;
  VKind: string;
begin
  if not TDirectory.Exists(pDir) then
    Exit;
  VFiles := TDirectory.GetFiles(pDir, PM_MODULE_PREFIX + '*' + EXE_EXT);
  TArray.Sort<string>(VFiles);
  for var VFile in VFiles do
  begin
    VKind := KindOfFile(VFile);
    if VKind <> '' then
      pList := pList + [Candidate(VKind, VFile, pRule)];
  end;
end;

function PmDiscoverModules(const pExeDir, pManifestPath: string): TArray<TPmModuleInfo>;
var
  VModules: string;
begin
  Result := nil;
  AddManifestEntries(pManifestPath, Result);
  VModules := TPath.Combine(pExeDir, KEY_MODULES);
  AddFolder(VModules, PM_RULE_MODULES, Result);
  AddFolder(TPath.Combine(VModules, X86_DIR), PM_RULE_MODULES_X86, Result);
end;

procedure PmProbeModule(var pInfo: TPmModuleInfo; const pTimeouts: TPmTimeouts);
var
  VClient: TPipeModClient;
begin
  if pInfo.Probed then
    Exit;
  pInfo.Probed := True;
  pInfo.Usable := False;
  if (pInfo.Path = '') or not TPath.IsPathRooted(pInfo.Path) then
  begin
    pInfo.Code := E_MODULE_MISSING;
    pInfo.Reason := Format('the manifest names no absolute exe path for kind %s ("%s")', [pInfo.Kind,
      PmAscii(pInfo.Path)]);
    Exit;
  end;
  if not TFile.Exists(pInfo.Path) then
  begin
    pInfo.Code := E_MODULE_MISSING;
    pInfo.Reason := 'not found: ' + pInfo.Path;
    Exit;
  end;
  VClient := TPipeModClient.Create(pInfo.Path, pInfo.Kind, pTimeouts, nil);
  try
    try
      VClient.Start;
      pInfo.Version := VClient.ModuleVersion;
      pInfo.Protocol := VClient.Protocol;
      pInfo.ProtocolMin := VClient.ProtocolMin;
      pInfo.ProtocolRev := VClient.ProtocolRev;
      pInfo.Bitness := VClient.Bitness;
      pInfo.Caps := VClient.Caps;
      pInfo.DriverName := VClient.DriverName;
      pInfo.DriverVersion := VClient.DriverVersion;
      pInfo.Dialect := VClient.Dialect;
      VClient.Close;
    except
      on E: EPipeModError do
      begin
        pInfo.Code := E.Code;
        pInfo.Reason := E.Message;
        Exit;
      end;
    end;
  finally
    VClient.Free;
  end;
  if pInfo.Version <> DRAGLINT_VERSION then
  begin
    if pInfo.Rule = PM_RULE_MANIFEST then
      pInfo.Warning := Format('module version %s, engine %s', [pInfo.Version, DRAGLINT_VERSION])
    else
    begin
      pInfo.Code := E_MODULE_VERSION;
      pInfo.Reason := Format('module version %s, engine %s: an installed module ships with its engine -- ' +
        'reinstall, or name a module explicitly in the manifest (data.modules.%s)', [pInfo.Version, DRAGLINT_VERSION,
        pInfo.Kind]);
      Exit;
    end;
  end;
  pInfo.Usable := True;
end;

function PmResolveModule(const pKind, pExeDir, pManifestPath: string; const pTimeouts: TPmTimeouts;
  out pInfo: TPmModuleInfo): Boolean;
begin
  for var VInfo in PmDiscoverModules(pExeDir, pManifestPath) do
    if SameText(VInfo.Kind, pKind) then
    begin
      pInfo := VInfo;
      PmProbeModule(pInfo, pTimeouts);
      Exit(pInfo.Usable);
    end;
  pInfo := Candidate(pKind, '', '');
  pInfo.Probed := True;
  pInfo.Code := E_MODULE_MISSING;
  pInfo.Reason := Format('no data module of kind %s (looked for data.modules.%s in the manifest, %s and %s)',
    [PmAscii(pKind), PmAscii(pKind), TPath.Combine(TPath.Combine(pExeDir, KEY_MODULES), PM_MODULE_PREFIX + pKind +
    EXE_EXT), TPath.Combine(TPath.Combine(TPath.Combine(pExeDir, KEY_MODULES), X86_DIR), PM_MODULE_PREFIX + pKind +
    EXE_EXT)]);
  Result := False;
end;

const
  KNOWN_KINDS: array[0..4] of record Kind, Status: string end = (
    (Kind: 'csv'; Status: 'experimental'),
    (Kind: 'excel'; Status: 'experimental (read + write-new; .xlsx workbooks)'),
    (Kind: 'firebird'; Status: 'experimental'),
    (Kind: 'paradox'; Status: 'verified on real Paradox tables (2.2; needs an installed BDE)'),
    (Kind: 'fake'; Status: 'test-only'));

function PmModuleStatus(const pKind: string): string;
begin
  Result := 'experimental';
  for var VKnown in KNOWN_KINDS do
    if SameText(VKnown.Kind, pKind) then
      Exit(VKnown.Status);
end;

function PmKnownKindsJson: TJSONArray;
begin
  Result := TJSONArray.Create;
  for var VKnown in KNOWN_KINDS do
  begin
    var VItem := TJSONObject.Create;
    VItem.AddPair('kind', VKnown.Kind);
    VItem.AddPair('status', VKnown.Status);
    Result.AddElement(VItem);
  end;
end;
function PmModuleInfoToJson(const pInfo: TPmModuleInfo): TJSONObject;
var
  VDriver: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', pInfo.Kind);
  Result.AddPair('status', PmModuleStatus(pInfo.Kind));
  Result.AddPair('path', pInfo.Path);
  Result.AddPair('rule', pInfo.Rule);
  Result.AddPair('usable', TJSONBool.Create(pInfo.Usable));
  if pInfo.Reason <> '' then
  begin
    Result.AddPair('code', pInfo.Code);
    Result.AddPair('reason', pInfo.Reason);
  end;
  if pInfo.Warning <> '' then
    Result.AddPair('warning', pInfo.Warning);
  if pInfo.Version <> '' then
  begin
    Result.AddPair('version', pInfo.Version);
    Result.AddPair('protocol', TJSONNumber.Create(pInfo.Protocol));
    Result.AddPair('protocol_min', TJSONNumber.Create(pInfo.ProtocolMin));
    Result.AddPair('rev', TJSONNumber.Create(pInfo.ProtocolRev));
    Result.AddPair('bitness', TJSONNumber.Create(pInfo.Bitness));
    Result.AddPair('caps', PmStrArrayJson(pInfo.Caps));
    VDriver := TJSONObject.Create;
    VDriver.AddPair('name', pInfo.DriverName);
    VDriver.AddPair('version', pInfo.DriverVersion);
    Result.AddPair('driver', VDriver);
    if pInfo.Dialect <> '' then
      Result.AddPair('dialect', pInfo.Dialect);
  end;
end;

end.
