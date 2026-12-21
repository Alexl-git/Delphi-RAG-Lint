unit DRagLint.FieldRepo.LookupLayer;

{ drag-lint 1.62 -- lookup fallback tier 3: the lookup layer interface unit DLLookupLayerIntf.pas (spec
  docs\superpowers\specs\2026-12-01-fieldrepo-lookup-source-design.md section 5.3, byte-exact), the form wire / call
  regions, the ORM3 wire constants (5.4) and `PlanLookupLayer` (contract 2026-12-01-contracts-162.md section 2.5).
  Owned by lane LOOKUP-LAYER; lane LOOKUP-SPEC wrote this scaffold (commit 1). }

interface

uses
  System.Classes,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.OrmGen,
  DRagLint.FieldRepo.OrmUses,
  DRagLint.FieldRepo.LookupTier,
  DRagLint.FieldRepo.LookupSource;

const
  /// <summary>Name of the generated interface unit, file DLLookupLayerIntf.pas (a unit named DLLookupLayer would
  /// clash with its own function DLLookupLayer: dcc E2004).</summary>
  DL_LOOKUP_LAYER_UNIT = 'DLLookupLayerIntf';
  /// <summary>GUID of IDLLookupLayer (spec 5.3, fixed in revision 3).</summary>
  DL_LOOKUP_LAYER_GUID = '{DF4E1767-DB78-4B7F-9FAD-4BEC612DCCD7}';  // dl:ok unused-global@8626 -- REVIEWED 2026-12-01 INT 3b: spec 5.4 ORM3 wire / region vocabulary named for the contract; the generators emit these strings inside generated unit text, so no Pascal reference exists
  /// <summary>The form region that wires lookup fields in code.</summary>
  DL_LOOKUP_WIRE_REGION = 'DL-LOOKUP-WIRE';
  /// <summary>The form region that calls the wire method.</summary>
  DL_LOOKUP_CALL_REGION = 'DL-LOOKUP-CALL';  // dl:ok unused-global@5e1b -- REVIEWED 2026-12-01 INT 3b: spec 5.4 ORM3 wire / region vocabulary named for the contract; the generators emit these strings inside generated unit text, so no Pascal reference exists
  /// <summary>The generated wire method of a form.</summary>
  DL_LOOKUP_WIRE_METHOD = 'DLWireLookups';
  /// <summary>ORM3 wire (spec 5.4): the command that carries a lookup load; 'cmdLookupLoad' if S.0's T0 says unknown
  /// payload keys are rejected.</summary>
  DL_LOOKUP_WIRE_COMMAND = 'cmdTableLoad';  // dl:ok unused-global@d565 -- REVIEWED 2026-12-01 INT 3b: spec 5.4 ORM3 wire / region vocabulary named for the contract; the generators emit these strings inside generated unit text, so no Pascal reference exists
  /// <summary>ORM3 wire: the payload key that marks a lookup load (before WHERE=).</summary>
  DL_LOOKUP_WIRE_SRC = 'SRC=LOOKUP';  // dl:ok unused-global@d876 -- REVIEWED 2026-12-01 INT 3b: spec 5.4 ORM3 wire / region vocabulary named for the contract; the generators emit these strings inside generated unit text, so no Pascal reference exists
  /// <summary>ORM3 wire: the payload key of the client's table version.</summary>
  DL_LOOKUP_WIRE_VER = 'VER=';  // dl:ok unused-global@eee0 -- REVIEWED 2026-12-01 INT 3b: spec 5.4 ORM3 wire / region vocabulary named for the contract; the generators emit these strings inside generated unit text, so no Pascal reference exists
  /// <summary>ORM3 wire: the payload key of the reload-all request (E3).</summary>
  DL_LOOKUP_WIRE_RELOAD = 'RELOAD=ALL';  // dl:ok unused-global@61dd -- REVIEWED 2026-12-01 INT 3b: spec 5.4 ORM3 wire / region vocabulary named for the contract; the generators emit these strings inside generated unit text, so no Pascal reference exists
  /// <summary>ORM3 wire: the TABLE= value of the reload-all request (the table-load command refuses an empty
  /// table).</summary>
  DL_LOOKUP_WIRE_ALL_TABLE = '*';  // dl:ok unused-global@37cc -- REVIEWED 2026-12-01 INT 3b: spec 5.4 ORM3 wire / region vocabulary named for the contract; the generators emit these strings inside generated unit text, so no Pascal reference exists
  /// <summary>ORM3 wire: the answer key of the reload-all request, followed by the table count (E3).</summary>
  DL_LOOKUP_WIRE_RELOADED = 'RELOADED=';  // dl:ok unused-global@656e -- REVIEWED 2026-12-01 INT 3b: spec 5.4 ORM3 wire / region vocabulary named for the contract; the generators emit these strings inside generated unit text, so no Pascal reference exists
  /// <summary>--impl orm3 refuses a client / server dir that contains this folder (E7).</summary>
  DL_LOOKUP_ORM3_FORBIDDEN_DIR = '\COMMON\OBJECTS';

type
  /// <summary>Options of one `repo gen-lookup-layer` run.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.LookupLayer.pas) ?, DRagLint.CLI.RepoLookupLayer.ReadOptions (DRagLint.CLI.RepoLookupLayer.pas), DRagLint.CLI.RepoLookupLayer.RunRepoLookupLayerVerb (DRagLint.CLI.RepoLookupLayer.pas) ?, DRagLint.FieldRepo.LookupLayer.CheckOptions (DRagLint.FieldRepo.LookupLayer.pas) ?, DRagLint.FieldRepo.LookupLayer.PlanLookupLayer (DRagLint.FieldRepo.LookupLayer.pas) ? (+6 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoLookupLayer, DRagLint.FieldRepo.LookupLayer, DRagLint.FieldRepo.LookupLayerOrm3Client, DRagLint.FieldRepo.LookupLayerOrm3Server</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupLayerOptions = record
    /// <summary>Folder of the client units.</summary>
    ClientDir: string;
    /// <summary>Folder of the server units.</summary>
    ServerDir: string;
    /// <summary>'none' | 'orm' ('orm3' is the old spelling and still accepted).</summary>
    Impl: string;
    /// <summary>The preload tables; empty = LookupTables (contract 2.6).</summary>
    Tables: TArray<string>;
    /// <summary>The project's lookup settings.</summary>
    Settings: TLookupSettings;
    /// <summary>Resolves uses clauses, as gen-dataservice.</summary>
    Resolver: TOrmUnitResolver;
  end;

/// <summary>The text of DLLookupLayerIntf.pas (spec 5.3, byte-exact, CRLF).</summary>
/// <returns>The unit text, byte-equal to ORM3 CLIENT DLLookupLayerIntf.pas (hg 72cf2930cb82).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.LookupLayer.LookupLayerPlan (DRagLint.FieldRepo.LookupLayer.pas), DRagLint.FieldRepo.LookupLayer.PlanLookupLayer (DRagLint.FieldRepo.LookupLayer.pas)</para>
/// <para>Returns: string.Join(EOL, LAYER_UNIT_LINES) + EOL</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LookupLayerInterfaceUnit: string;  // dl:ok unused-public-symbol@8be9 -- REVIEWED 2026-12-01 INT 3b: public API pinned by its DUnit test project under tests\fieldrepo (outside the cli closure) and by contracts-162

/// <summary>One line of the DL-LOOKUP-WIRE region.</summary>
/// <param name="pDataset">The dataset that owns the lookup field.</param>
/// <param name="pField">The lookup field.</param>
/// <param name="pTable">The lookup table.</param>
/// <returns>The line, without indent: '&lt;pDataset&gt;&lt;pField&gt;.LookupDataSet := DLLookupLayer.LookupTable(''&lt;pTable&gt;'');'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.LookupLayer.LookupLayerPlan (DRagLint.FieldRepo.LookupLayer.pas)</para>
/// <para>Calls: System.SysUtils.QuotedStr</para>
/// <para>Returns: pDataset + pField + '.LookupDataSet := DLLookupLayer.LookupTable(' + QuotedStr(pTable) + ');'</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.SysUtils.QuotedStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LookupWireLine(const pDataset, pField, pTable: string): string;  // dl:ok unused-public-symbol@f515 -- REVIEWED 2026-12-01 INT 3b: public API pinned by its DUnit test project under tests\fieldrepo (outside the cli closure) and by contracts-162

/// <summary>The DL-LOOKUP-WIRE region of a form.</summary>
/// <param name="pFormClass">The form class.</param>
/// <param name="pLines">The wire lines.</param>
/// <returns>The DLFR region (marker lines with their hash, CRLF) holding the method DLWireLookups of pFormClass; '' when
/// pLines is empty.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: DRagLint.FieldRepo.HandlersRegions.RenderDlfrRegion</para>
/// <para>Returns: ''; RenderDlfrRegion(DL_LOOKUP_WIRE_REGION, Body, '', EOL)</para>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.RenderDlfrRegion"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LookupWireRegion(const pFormClass: string; const pLines: TArray<string>): string;  // dl:ok unused-public-symbol@ea97 -- REVIEWED 2026-12-01 INT 3b: public API pinned by its DUnit test project under tests\fieldrepo (outside the cli closure) and by contracts-162

/// <summary>The file changes of `repo gen-lookup-layer`.</summary>
/// <param name="pRepo">The open repository; read only.</param>
/// <param name="pOptions">Dirs, impl, tables.</param>
/// <param name="pOwnerSteps">Receives the printed ORM3 edits and owner steps; not owned.</param>
/// <returns>The changes: the interface unit in ClientDir, then the ORM units for Impl = 'orm'.</returns>
/// <exception cref="EOrmGenError">Impl = 'orm' and a dir contains \COMMON\OBJECTS (E7), or Impl is not none / orm, or
/// ClientDir is empty.</exception>
/// <remarks>
/// Calls the ORM3 generators only for Impl = 'orm' and skips an empty text.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoLookupLayer.RunRepoLookupLayerVerb (DRagLint.CLI.RepoLookupLayer.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.LookupLayer.CheckOptions, DRagLint.FieldRepo.LookupLayer.LookupLayerInterfaceUnit, DRagLint.FieldRepo.LookupLayer.PlanFile, DRagLint.FieldRepo.LookupLayerOrm3Client.Orm3LookupClientUnit, DRagLint.FieldRepo.LookupLayerOrm3Server.Orm3LookupOwnerSteps, DRagLint.FieldRepo.LookupLayerOrm3Server.Orm3LookupServerUnit, System.Classes.TStrings.Add, System.SysUtils.SameText/2</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.LookupLayer.CheckOptions"/>
/// <seealso cref="DRagLint.FieldRepo.LookupLayer.LookupLayerInterfaceUnit"/>
/// <seealso cref="DRagLint.FieldRepo.LookupLayer.PlanFile"/>
/// <seealso cref="DRagLint.FieldRepo.LookupLayerOrm3Client.Orm3LookupClientUnit"/>
/// <seealso cref="DRagLint.FieldRepo.LookupLayerOrm3Server.Orm3LookupOwnerSteps"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanLookupLayer(pRepo: TFDConnection; const pOptions: TLookupLayerOptions;
  pOwnerSteps: TStrings): TArray<TOrmFileChange>;

/// <summary>The tier 3 probe.</summary>
/// <param name="pSettings">The project's lookup settings.</param>
/// <returns>The probe: Kind 'layer'; Available when the tier is 3 (the interface unit is always generatable).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: Default</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LookupLayerProbe(const pSettings: TLookupSettings): TLookupFallbackProbe;  // dl:ok unused-public-symbol@6005 -- REVIEWED 2026-12-01 INT 3b: public API pinned by its DUnit test project under tests\fieldrepo (outside the cli closure) and by contracts-162

/// <summary>The tier 3 plan: the interface unit and the form's wire region.</summary>
/// <param name="pSettings">The project's lookup settings.</param>
/// <param name="pClientDir">Folder of the client units.</param>
/// <returns>The plan callback: the interface unit (nil when pClientDir is '' or the tier is not 3) and pWireLine =
/// LookupWireLine.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: DRagLint.FieldRepo.LookupLayer.LookupLayerInterfaceUnit, DRagLint.FieldRepo.LookupLayer.LookupWireLine, DRagLint.FieldRepo.LookupLayer.PlanFile</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.LookupLayer.LookupLayerInterfaceUnit"/>
/// <seealso cref="DRagLint.FieldRepo.LookupLayer.LookupWireLine"/>
/// <seealso cref="DRagLint.FieldRepo.LookupLayer.PlanFile"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LookupLayerPlan(const pSettings: TLookupSettings; const pClientDir: string): TLookupFallbackPlan;  // dl:ok unused-public-symbol@e715 -- REVIEWED 2026-12-01 INT 3b: public API pinned by its DUnit test project under tests\fieldrepo (outside the cli closure) and by contracts-162

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Core.Encoding,
  DRagLint.FieldRepo.HandlersRegions,
  DRagLint.FieldRepo.LookupLayerOrm3Client,  // dl:ok circular-uses@6268 -- REVIEWED 2026-12-01 INT 3b:
  DRagLint.FieldRepo.LookupLayerOrm3Server;

const
  TIER_LAYER = 3;
  EOL = #13#10;
  IMPL_NONE = 'none';
  IMPL_ORM = 'orm';
  IMPL_ORM3 = 'orm3'; { the old spelling of IMPL_ORM, still accepted }
  ORM3_CLIENT_FILE = 'uDLLookupLayer_ORM3_CLIENT.PAS';
  ORM3_SERVER_FILE = 'uDLLookupCache_SERVER.PAS';
  OWNER_STEP_REGISTER = 'register an IDLLookupLayer implementation: SetDLLookupLayer(...)';
  { spec 5.3, byte for byte: ORM3 CLIENT hg 72cf2930cb82 DLLookupLayerIntf.pas }
  LAYER_UNIT_LINES: array [0..60] of string = (
    'unit DLLookupLayerIntf;',
    '',
    '{ Generated by drag-lint (repo gen-lookup-layer). The lookup layer interface: a client gets the dataset that holds',
    '  every row of a lookup table from here, whatever protocol the implementation speaks. The project owns this unit',
    '  after generation; drag-lint rewrites it only when asked to. }',
    '',
    'interface',
    '',
    'uses',
    '  System.SysUtils,',
    '  Data.DB;',
    '',
    'type',
    '  /// <summary>Raised by DLLookupLayer when no implementation was registered.</summary>',
    '  EDLLookupLayer = class(Exception);',
    '',
    '  /// <summary>Supplies the client-side dataset that holds every row of a lookup table.</summary>',
    '  /// <remarks>The implementation decides the protocol; this interface knows no project type. Main thread only.</remarks>',
    '  IDLLookupLayer = interface',
    '    [''{DF4E1767-DB78-4B7F-9FAD-4BEC612DCCD7}'']',
    '    /// <summary>The dataset of one lookup table.</summary>',
    '    /// <param name="pTable">Table name as the repository''s DESTTABLE spells it.</param>',
    '    /// <returns>An OPEN dataset with every row of pTable; the layer owns it and returns the same instance per table.</returns>',
    '    function LookupTable(const pTable: string): TDataSet;',
    '    /// <summary>Reloads one table, or every table loaded so far, from the server.</summary>',
    '    /// <param name="pTable">Table name; '''' = every loaded table.</param>',
    '    procedure Refresh(const pTable: string = '''');',
    '  end;',
    '',
    '/// <summary>The lookup layer of this application.</summary>',
    '/// <returns>The registered implementation.</returns>',
    '/// <exception cref="EDLLookupLayer">Raised when SetDLLookupLayer was not called.</exception>',
    'function DLLookupLayer: IDLLookupLayer;',
    '',
    '/// <summary>Registers the implementation; call once at start-up, before the first form with lookups is created.</summary>',
    '/// <param name="pLayer">The implementation; nil unregisters it.</param>',
    'procedure SetDLLookupLayer(const pLayer: IDLLookupLayer);',
    '',
    'implementation',
    '',
    'var',
    '  GLayer: IDLLookupLayer;',
    '',
    'function DLLookupLayer: IDLLookupLayer;',
    'begin',
    '  if GLayer = nil then',
    '    raise EDLLookupLayer.Create(''DLLookupLayer: no lookup layer registered; call SetDLLookupLayer at start-up'');',
    '  Result:= GLayer;',
    'end;',
    '',
    'procedure SetDLLookupLayer(const pLayer: IDLLookupLayer);',
    'begin',
    '  GLayer:= pLayer;',
    'end;',
    '',
    'initialization',
    '',
    'finalization',
    '  GLayer:= nil;',
    '',
    'end.'
  );

function LookupLayerInterfaceUnit: string;
begin
  Result:= string.Join(EOL, LAYER_UNIT_LINES) + EOL;
end;

function LookupWireLine(const pDataset, pField, pTable: string): string;
begin
  Result:= pDataset + pField + '.LookupDataSet := DLLookupLayer.LookupTable(' + QuotedStr(pTable) + ');';
end;

function LookupWireRegion(const pFormClass: string; const pLines: TArray<string>): string;
var
  Body: string;
  L: string;
begin
  Result:= '';
  if Length(pLines) = 0 then
    Exit;
  Body:= 'procedure ' + pFormClass + '.' + DL_LOOKUP_WIRE_METHOD + ';' + EOL + 'begin' + EOL;
  for L in pLines do
    Body:= Body + '  ' + L + EOL;
  Body:= Body + 'end;' + EOL;
  Result:= RenderDlfrRegion(DL_LOOKUP_WIRE_REGION, Body, '', EOL);
end;

{ One planned file: compares with what is on disk; a unit the project already owns that differs is a changed
  entry, written only by --apply. }
function PlanFile(const pFileName, pText: string): TOrmFileChange;
var
  Exists: Boolean;
begin
  Exists:= TFile.Exists(pFileName);
  Result:= Default(TOrmFileChange);
  Result.FileName:= pFileName;
  Result.NewText:= pText;
  if not Exists then
    Result.Kind:= ockNew
  else
  begin
    Result.OldText:= ReadSourceFileText(pFileName);
    Result.Kind:= if Result.OldText = pText then ockUnchanged else ockChanged;
  end;
end;

{ True when pDir is the COMMON\OBJECTS folder or inside it: made absolute, '/' read as '\', compared whole-folder (so
  Common\ObjectsX is not it, and C:/x/Common/Objects and a relative Common\Objects are). }
function InForbiddenDir(const pDir: string): Boolean;
begin
  Result := (pDir <> '') and
    (UpperCase(ExpandFileName(pDir.Replace('/', '\'))).TrimRight(['\']) + '\').Contains(DL_LOOKUP_ORM3_FORBIDDEN_DIR + '\');
end;

{ Impl 'orm', or its old spelling 'orm3'. }
function IsOrmImpl(const pImpl: string): Boolean;
begin
  Result:= SameText(pImpl, IMPL_ORM) or SameText(pImpl, IMPL_ORM3);
end;

procedure CheckOptions(const pOptions: TLookupLayerOptions);
begin
  if pOptions.ClientDir = '' then
    raise EOrmGenError.Create('gen-lookup-layer: give --client-dir <folder>');
  if not (SameText(pOptions.Impl, IMPL_NONE) or IsOrmImpl(pOptions.Impl) or (pOptions.Impl = '')) then
    raise EOrmGenError.Create('gen-lookup-layer: --impl takes none or orm');
  if IsOrmImpl(pOptions.Impl) and (InForbiddenDir(pOptions.ClientDir) or InForbiddenDir(pOptions.ServerDir)) then
    raise EOrmGenError.Create('gen-lookup-layer: --impl orm refuses a folder inside ' + DL_LOOKUP_ORM3_FORBIDDEN_DIR +
      ': generated ORM objects live there; put lookup units beside the server / client sources');
end;

function PlanLookupLayer(pRepo: TFDConnection; const pOptions: TLookupLayerOptions;
  pOwnerSteps: TStrings): TArray<TOrmFileChange>;
var
  Text: string;
begin
  CheckOptions(pOptions);
  Result:= [PlanFile(TPath.Combine(pOptions.ClientDir, DL_LOOKUP_LAYER_UNIT + '.pas'), LookupLayerInterfaceUnit)];
  if not IsOrmImpl(pOptions.Impl) then
  begin
    pOwnerSteps.Add(OWNER_STEP_REGISTER);
    Exit;
  end;
  Text:= Orm3LookupClientUnit(pOptions);
  if Text <> '' then
    Result:= Result + [PlanFile(TPath.Combine(pOptions.ClientDir, ORM3_CLIENT_FILE), Text)];
  if pOptions.ServerDir <> '' then
  begin
    Text:= Orm3LookupServerUnit(pRepo, pOptions);
    if Text <> '' then
      Result:= Result + [PlanFile(TPath.Combine(pOptions.ServerDir, ORM3_SERVER_FILE), Text)];
  end;
  Orm3LookupOwnerSteps(pOptions, pOwnerSteps);
end;

function LookupLayerProbe(const pSettings: TLookupSettings): TLookupFallbackProbe;
begin
  Result:=
    function(const pRequest: TLookupRequest): TLookupFallback
    begin
      Result:= Default(TLookupFallback);
      Result.Tier:= TIER_LAYER;
      Result.Kind:= 'layer';
      Result.Available:= pSettings.Tier = TIER_LAYER;
      if not Result.Available then
        Result.Reason:= 'set fieldrepo.lookup.tier to 3 for the lookup layer';
    end;
end;

function LookupLayerPlan(const pSettings: TLookupSettings; const pClientDir: string): TLookupFallbackPlan;
begin
  Result:=
    function(const pRequest: TLookupRequest; const pFallback: TLookupFallback; out pWireLine: string):
      TArray<TOrmFileChange>
    begin
      pWireLine:= LookupWireLine(pRequest.DatasetName, pRequest.FieldName, pRequest.Table);
      Result:= nil;
      if (pClientDir <> '') and (pSettings.Tier = TIER_LAYER) then
        Result:= [PlanFile(TPath.Combine(pClientDir, DL_LOOKUP_LAYER_UNIT + '.pas'), LookupLayerInterfaceUnit)];
    end;
end;

end.