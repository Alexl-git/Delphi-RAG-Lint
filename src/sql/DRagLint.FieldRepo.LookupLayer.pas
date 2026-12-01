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
  DL_LOOKUP_LAYER_GUID = '{DF4E1767-DB78-4B7F-9FAD-4BEC612DCCD7}';
  /// <summary>The form region that wires lookup fields in code.</summary>
  DL_LOOKUP_WIRE_REGION = 'DL-LOOKUP-WIRE';
  /// <summary>The form region that calls the wire method.</summary>
  DL_LOOKUP_CALL_REGION = 'DL-LOOKUP-CALL';
  /// <summary>The generated wire method of a form.</summary>
  DL_LOOKUP_WIRE_METHOD = 'DLWireLookups';
  /// <summary>ORM3 wire (spec 5.4): the command that carries a lookup load; 'cmdLookupLoad' if S.0's T0 says unknown
  /// payload keys are rejected.</summary>
  DL_LOOKUP_WIRE_COMMAND = 'cmdTableLoad';
  /// <summary>ORM3 wire: the payload key that marks a lookup load (before WHERE=).</summary>
  DL_LOOKUP_WIRE_SRC = 'SRC=LOOKUP';
  /// <summary>ORM3 wire: the payload key of the client's table version.</summary>
  DL_LOOKUP_WIRE_VER = 'VER=';
  /// <summary>ORM3 wire: the payload key of the reload-all request (E3).</summary>
  DL_LOOKUP_WIRE_RELOAD = 'RELOAD=ALL';
  /// <summary>ORM3 wire: the TABLE= value of the reload-all request (the table-load command refuses an empty
  /// table).</summary>
  DL_LOOKUP_WIRE_ALL_TABLE = '*';
  /// <summary>ORM3 wire: the answer key of the reload-all request, followed by the table count (E3).</summary>
  DL_LOOKUP_WIRE_RELOADED = 'RELOADED=';
  /// <summary>--impl orm3 refuses a client / server dir that contains this folder (E7).</summary>
  DL_LOOKUP_ORM3_FORBIDDEN_DIR = '\COMMON\OBJECTS';

type
  /// <summary>Options of one `repo gen-lookup-layer` run.</summary>
  TLookupLayerOptions = record
    /// <summary>Folder of the client units.</summary>
    ClientDir: string;
    /// <summary>Folder of the server units.</summary>
    ServerDir: string;
    /// <summary>'none' | 'orm3'.</summary>
    Impl: string;
    /// <summary>The preload tables; empty = LookupTables (contract 2.6).</summary>
    Tables: TArray<string>;
    /// <summary>The project's lookup settings.</summary>
    Settings: TLookupSettings;
    /// <summary>Resolves uses clauses, as gen-dataservice.</summary>
    Resolver: TOrmUnitResolver;
  end;

/// <summary>The text of DLLookupLayerIntf.pas (spec 5.3, byte-exact, CRLF).</summary>
/// <returns>The unit text. Scaffold: ''.</returns>
function LookupLayerInterfaceUnit: string;

/// <summary>One line of the DL-LOOKUP-WIRE region.</summary>
/// <param name="pDataset">The dataset that owns the lookup field.</param>
/// <param name="pField">The lookup field.</param>
/// <param name="pTable">The lookup table.</param>
/// <returns>The line. Scaffold: ''.</returns>
function LookupWireLine(const pDataset, pField, pTable: string): string;

/// <summary>The DL-LOOKUP-WIRE region of a form.</summary>
/// <param name="pFormClass">The form class.</param>
/// <param name="pLines">The wire lines.</param>
/// <returns>The region text. Scaffold: ''.</returns>
function LookupWireRegion(const pFormClass: string; const pLines: TArray<string>): string;

/// <summary>The file changes of `repo gen-lookup-layer`.</summary>
/// <param name="pRepo">The open repository; read only.</param>
/// <param name="pOptions">Dirs, impl, tables.</param>
/// <param name="pOwnerSteps">Receives the printed ORM3 edits and owner steps; not owned.</param>
/// <returns>The changes. Scaffold: nil.</returns>
/// <remarks>Calls the ORM3 generators only for Impl = 'orm3' and skips an empty text.</remarks>
function PlanLookupLayer(pRepo: TFDConnection; const pOptions: TLookupLayerOptions;
  pOwnerSteps: TStrings): TArray<TOrmFileChange>;

/// <summary>The tier 3 probe.</summary>
/// <param name="pSettings">The project's lookup settings.</param>
/// <returns>The probe. Scaffold: answers Available = False, Reason 'not built yet'.</returns>
function LookupLayerProbe(const pSettings: TLookupSettings): TLookupFallbackProbe;

/// <summary>The tier 3 plan: the interface unit and the form's wire region.</summary>
/// <param name="pSettings">The project's lookup settings.</param>
/// <param name="pClientDir">Folder of the client units.</param>
/// <returns>The plan callback. Scaffold: returns nil changes and pWireLine ''.</returns>
function LookupLayerPlan(const pSettings: TLookupSettings; const pClientDir: string): TLookupFallbackPlan;

implementation

const
  NOT_BUILT = 'not built yet';
  TIER_LAYER = 3;

function LookupLayerInterfaceUnit: string;
begin
  Result:= '';
end;

function LookupWireLine(const pDataset, pField, pTable: string): string;  // dl:ok unused-parameter@f515 -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Result:= '';
end;

function LookupWireRegion(const pFormClass: string; const pLines: TArray<string>): string;  // dl:ok unused-parameter@ea97 -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Result:= '';
end;

function PlanLookupLayer(pRepo: TFDConnection; const pOptions: TLookupLayerOptions;  // dl:ok unused-parameter@d39c -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
  pOwnerSteps: TStrings): TArray<TOrmFileChange>;  // dl:ok unused-parameter@8f7d -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Result:= nil;
end;

function LookupLayerProbe(const pSettings: TLookupSettings): TLookupFallbackProbe;  // dl:ok unused-parameter@6005 -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Result:=
    function(const pRequest: TLookupRequest): TLookupFallback
    begin
      Result:= Default(TLookupFallback);
      Result.Tier:= TIER_LAYER;
      Result.Kind:= 'layer';
      Result.Available:= False;
      Result.Reason:= NOT_BUILT;
    end;
end;

function LookupLayerPlan(const pSettings: TLookupSettings; const pClientDir: string): TLookupFallbackPlan;  // dl:ok unused-parameter@e715 -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Result:=
    function(const pRequest: TLookupRequest; const pFallback: TLookupFallback; out pWireLine: string):
      TArray<TOrmFileChange>
    begin
      pWireLine:= '';
      Result:= nil;
    end;
end;

end.
