unit DRagLint.FieldRepo.DataServiceGen;

{ drag-lint 1.52 -- lane TTGEN: DataService unit generation from a field repository.

  Port of TableTools FieldsInfo.Model.pas GenerateDataServiceUnits,
  GenerateDIServerObjectStart and GenerateDIClientObjectStart: per table a new
  u<T>_SERVER.PAS (server folder) and u<T>_CLIENT.PAS (client folder), plus the two
  dependency-injection units uDIContainerConfig.PAS / uDIContainerConfig_Client.PAS that
  list every generated table. The texts are carried over line for line. The project-file
  edits TableTools made (AddToProject) are not done here: the verb prints the units. }

interface

uses
  System.Classes,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.OrmUses,
  DRagLint.FieldRepo.OrmHeaders,
  DRagLint.FieldRepo.DomainBind,
  DRagLint.FieldRepo.OrmStreamForm,
  DRagLint.FieldRepo.FieldEvents,
  DRagLint.FieldRepo.OrmGen;  // dl:unit DRagLint.FieldRepo.OrmGen accepted -- the data-service generator emits files named by the ORM generator's ORM_FILE_EXT / ORM_PAS_PREFIX; the two generators travel together

/// <summary>Plans repo gen-dataservice: u&lt;T&gt;_SERVER.PAS in pServerDir and
/// u&lt;T&gt;_CLIENT.PAS in pClientDir per table, then uDIContainerConfig.PAS (server) and
/// uDIContainerConfig_Client.PAS (client) naming every table of the run.</summary>
/// <param name="pRepo">Open repository.</param>
/// <param name="pServerDir">Folder of the server units.</param>
/// <param name="pClientDir">Folder of the client units; '' (2.14) = no client unit, no client registration and no client base unit.</param>
/// <param name="pTables">Tables to generate; empty = every repository table.</param>
/// <param name="pSaveForm">Region 9 parameter binding form of the _SERVER units (TOrmSaveForm).</param>
/// <param name="pResolver">The drag-lint index the uses clauses are computed from; nil = the generator's table.</param>
/// <param name="pSearchDirs">More folders a base unit may already live in (ORM3 COMMON; the verb passes --code-dir).</param>
/// <param name="pTimeStampBind">TOrmGenerator.TimeStampBind of the _SERVER units (2.5, --timestamp-bind); '' = the pSaveForm line.</param>
/// <param name="pSkipped">Receives one '&lt;unit&gt;.PAS: base unit already present (&lt;where&gt;), not planned' line per base unit
/// left out; nil = not reported.</param>
/// <param name="pDomainBinds">2.6 ORMBIND26: domain bindings of this run; each replaces the saved one of its domain; nil = the saved ones.</param>
/// <param name="pForm">Switches for the form of the generated code (TOrmFormOptions); [] = the form used before the switches.</param>
/// <returns>Two entries per table (server, client) in table order, then the two DI units, then the base
/// units uMicServerDataService (server folder) and uMicClientDataService (client folder) (v159 ORMGEN2 S4) -- each
/// only when it is absent from its target folder, from every pSearchDirs folder and from the index (pResolver does
/// not place TMicServerDataService / TMicClientDataService in a unit) (v160 ORMGEN3, owner Q160-8 A): a customised
/// copy is never overwritten and no second unit of that name lands on the search path.</returns>
/// <exception cref="EOrmGenError">A named table is not in the repository.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DataServiceGen.PlanVerb (DRagLint.FieldRepo.DataServiceGen.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Encoding.ReadSourceFileText, DRagLint.FieldRepo.DataServiceGen.AddServerRegistration, DRagLint.FieldRepo.DataServiceGen.BaseUnitWhere, DRagLint.FieldRepo.DataServiceGen.FinishClientDI, DRagLint.FieldRepo.DataServiceGen.FinishServerDI, DRagLint.FieldRepo.DataServiceGen.GenerateDIClientObjectStart, DRagLint.FieldRepo.DataServiceGen.GenerateDIServerObjectStart, DRagLint.FieldRepo.DataServiceGen.MarkDIUnit, DRagLint.FieldRepo.DomainBind.LoadDomainBinds (+35 more)</para>
/// <para>Returns: L.ToArray</para>
/// <para>Complexity: 27 (cyclomatic, outer body), 128 lines (full implementation)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.Encoding.ReadSourceFileText"/>
/// <seealso cref="DRagLint.FieldRepo.DataServiceGen.AddServerRegistration"/>
/// <seealso cref="DRagLint.FieldRepo.DataServiceGen.BaseUnitWhere"/>
/// <seealso cref="DRagLint.FieldRepo.DataServiceGen.FinishClientDI"/>
/// <seealso cref="DRagLint.FieldRepo.DataServiceGen.FinishServerDI"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanGenDataService(pRepo: TFDConnection; const pServerDir, pClientDir: string;
  const pTables: TArray<string>; pSaveForm: TOrmSaveForm = osfLegacy; const pResolver: TOrmUnitResolver = nil;
  const pSearchDirs: TArray<string> = nil; pSkipped: TStrings = nil; const pTimeStampBind: string = '';  // dl:ok default-parameter@4487 -- REVIEWED 2026-12-24 SELFLZ26: trailing defaults keep the callers written before the option unchanged, as on the parameters beside it
  const pDomainBinds: TArray<TOrmDomainBind> = nil; pForm: TOrmFormOptions = []): TArray<TOrmFileChange>;  // dl:ok default-parameter@1434 -- REVIEWED 2026-12-23 v250 ORMBINDTS25: trailing defaults keep every existing caller (tests, the schema hook) unchanged; '' = the output before the option

type
  /// <summary>Options of the generator verbs (repo gen-orm / update-orm / gen-dataservice /
  /// upgrade-orm-headers).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DataServiceGen.pas) ?, DRagLint.CLI.Repo.LoadAssignICallerSites (DRagLint.CLI.Repo.pas) ?, DRagLint.CLI.Repo.RepoOrmVerb (DRagLint.CLI.Repo.pas), DRagLint.FieldRepo.DataServiceGen.PlanVerb (DRagLint.FieldRepo.DataServiceGen.pas) ?, DRagLint.FieldRepo.SchemaHookMicronite.MicroniteOrmFollowUp (DRagLint.FieldRepo.SchemaHookMicronite.pas) (+13 more)</para>
  /// <para>Used in units: DRagLint.CLI.Repo, DRagLint.FieldRepo.DataServiceGen, DRagLint.FieldRepo.SchemaHookMicronite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmVerbOptions = record
    /// <summary>Sub-verb: 'gen-orm', 'update-orm', 'gen-dataservice', 'upgrade-orm-headers', 'adopt-regions' (1.65) or
    /// 'gen-orm-tests' (1.66).</summary>
    Sub: string;
    /// <summary>Repository file (opened read-only).</summary>
    RepoPath: string;
    /// <summary>Folder of the i/u units (--code-dir); gen-orm, update-orm and upgrade-orm-headers.</summary>
    CodeDir: string;
    /// <summary>Folder of the _SERVER units (--server-dir); update-orm (optional) and gen-dataservice.</summary>
    ServerDir: string;
    /// <summary>Folder of the _CLIENT units (--client-dir); update-orm and gen-dataservice, optional in both (2.14).</summary>
    ClientDir: string;
    /// <summary>Comma-separated table names (--table); '' = every repository table.</summary>
    Tables: string;
    /// <summary>True writes the files (--apply); False (the default) prints the dry-run diff.</summary>
    Apply: Boolean;
    /// <summary>True copies an existing file to &lt;file&gt;.BCK&lt;n&gt; before it is written.</summary>
    Backup: Boolean;
    /// <summary>Region 9 parameter binding form (--save-form legacy|current); update-orm and
    /// gen-dataservice. Default osfLegacy.</summary>
    SaveForm: TOrmSaveForm;
    /// <summary>2.11: whether the command line named SaveForm. False: with the public base units the form is osfCurrent.</summary>
    SaveFormNamed: Boolean;
    /// <summary>2.5: the region 9 timestamp binding routine, '&lt;Unit&gt;.&lt;Routine&gt;' or '&lt;Routine&gt;' (--timestamp-bind;
    /// TOrmGenerator.TimeStampBind); update-orm and gen-dataservice. '' (the default) = the repository setting
    /// timestamp_bind when one is stored (2.5 ORMBINDSETTING25), else the SaveForm line; ORM_TS_BIND_NONE = the SaveForm
    /// line for this run whatever the setting says.</summary>
    TimeStampBind: string;
    /// <summary>2.5 ORMBINDSETTING25: True (--save) stores TimeStampBind as the repository setting timestamp_bind
    /// (ORM_TS_BIND_NONE clears it); only together with Apply, for update-orm and gen-dataservice.</summary>
    SaveSetting: Boolean;
    /// <summary>2.6 ORMBIND26: the --domain-bind values, '&lt;DOMAIN&gt;:&lt;key&gt;=&lt;Unit&gt;.&lt;Name&gt;;...' or
    /// '&lt;DOMAIN&gt;:none' (ParseDomainBinds); gen-orm, update-orm, gen-dataservice and gen-orm-tests. nil = the saved
    /// bindings. SaveSetting saves them (gen-orm, update-orm, gen-dataservice).</summary>
    DomainBinds: TArray<string>;
    /// <summary>2.7 ORMBIN27: the stream form of the generated units (--stream-form both|services|binary); gen-orm, update-orm,
    /// gen-dataservice and gen-orm-tests. '' = the repository setting stream_form; without one a new unit gets the binary form
    /// and update-orm leaves each existing unit in the form it has (2.10; both before). SaveSetting saves it.</summary>
    StreamForm: string;
    /// <summary>2.7 ORMBIN27: on writes the public base units that are absent (--base-units on|off); the same verbs. '' = the
    /// repository setting base_units, else off. SaveSetting saves it.</summary>
    BaseUnits: string;
    /// <summary>2.11: on puts one statement behind then, else and do between begin and end (--begin-end on|off); the same verbs.
    /// '' = the repository setting begin_end, else off. SaveSetting saves it.</summary>
    BeginEnd: string;
    /// <summary>2.16: on writes the labels of the repository as attributes of the row class (--field-labels on|off); gen-orm, update-orm. '' = the
    /// repository setting field_labels, else each unit keeps what it has. SaveSetting saves it.</summary>
    FieldLabels: string;
    /// <summary>2.12: True (--new-key-reply; update-orm, gen-dataservice): Save of the _CLIENT units takes the key 0 of a new row and gets the
    /// key from the reply. Not a setting: an updated unit keeps the form by itself.</summary>
    NewKeyReply: Boolean;
    /// <summary>2.14: True (--list-delete; gen-dataservice): the _SERVER units get List and Delete. Not a setting: a unit that has them keeps them.</summary>
    ListDelete: Boolean;
    /// <summary>2.17: True (--row-lock; gen-dataservice): the _SERVER units get the lock on one record, List and Delete with it. Not a setting: a unit that
    /// has it keeps it. A table without a key gets List and Delete only and is named in the output.</summary>
    RowLock: Boolean;
    /// <summary>2.9: stored field events in the generated units (--field-events on|off); gen-orm, update-orm, gen-dataservice.
    /// feLeave = not given: no event code is added, and what a unit has stays.</summary>
    FieldEvents: TFieldEventMode;
    /// <summary>2.9: the project index for variables of units that stored event code uses; nil = no index.</summary>
    Globals: TFevGlobalFinder;
    /// <summary>2.7 ORMBIN27: the two values above with the settings applied; set by RunOrmGenVerb.</summary>
    Form: TOrmFormOptions;
    /// <summary>update-orm: comma-separated ids of hand-edited regions to overwrite (--overwrite-edited), ALL = every
    /// one; '' = keep them all (1.55 UPDORM Q2).</summary>
    OverwriteEdited: string;
    /// <summary>update-orm: asked per hand-edited region not in OverwriteEdited; nil = non-interactive, keep it.</summary>
    Ask: TOrmAskOverwrite;
    /// <summary>The drag-lint index the generated uses clauses are computed from (--db / --library-db; v159 ORMGEN2 S6);
    /// nil = the generator's own table, and update-orm then leaves existing uses clauses alone.</summary>
    Resolver: TOrmUnitResolver;
    /// <summary>1.65 ORMT-B (T7): True prints one JSON plan document (OrmPlanJson) instead of the text lines and diffs.</summary>
    Json: Boolean;
    /// <summary>1.65 ORMT-B: adopt-regions --include-edited (PlanAdoptRegions pIncludeEdited).</summary>
    IncludeEdited: Boolean;
    /// <summary>1.66 ORMT2-B (T10): folder an --apply run is recorded in (ApplyOrmChangesRun: manifest + before-bytes,
    /// undone by repo restore --run); '' = record nothing (--no-manifest, or a dry run).</summary>
    RunDir: string;
    /// <summary>1.66 ORMT2-D (T5): upgrade-orm-headers --fix-callers -- the resolved call sites of AssignI the --db index holds
    /// (find-callers --receiver-type); nil = no call is edited.</summary>
    CallerSites: TArray<TOrmCallerSite>;
    /// <summary>1.66 ORMT2-D: --fix-callers -- the calls of AssignI in the index whose receiver type it does not know (left alone).</summary>
    CallersUntyped: Integer;
    /// <summary>1.66 ORMT2-C: folder of the DUnitX round-trip test units (--tests-dir); gen-orm-tests.</summary>
    TestsDir: string;
    /// <summary>2.6 ORMWHOLE26: update-orm --legacy-exit-codes: an --apply run that kept a region or left a unit unchanged ends with 1, as
    /// it did before 2.6, in place of EXIT_ORM_REGIONS_KEPT / EXIT_ORM_SET_NOT_WRITTEN.</summary>
    LegacyExitCodes: Boolean;
  end;

const
  /// <summary>update-orm --apply: done, but at least one hand-edited region was kept as it is.</summary>
  EXIT_ORM_REGIONS_KEPT = 4;
  /// <summary>update-orm --apply: at least one unit, or the whole unit set of a table, was not written; the rest is done.</summary>
  EXIT_ORM_SET_NOT_WRITTEN = 5;

/// <summary>Runs one generator verb: plans, then prints the dry-run diff (default) or writes
/// the files (Apply). Output lines: one 'new|changed|unchanged &lt;file&gt;' per planned file (update-orm dry run:
/// followed by '  region &lt;id&gt;: &lt;n&gt; line(s) of the body differ' per region whose body it would replace),
/// 'skipped &lt;reason&gt;' per skipped file or table, the diffs (dry run), then a summary
/// 'repo &lt;sub&gt;: &lt;n&gt; new, &lt;c&gt; changed, &lt;u&gt; unchanged, &lt;s&gt; skipped; dry run'
/// or '...; &lt;w&gt; written'. gen-orm and gen-dataservice also print the units a project must
/// list ('add to project: &lt;file&gt;') for every new file.</summary>
/// <param name="pOptions">The verb and its folders.</param>
/// <param name="pOut">Receives the output lines; not cleared.</param>
/// <returns>0 done; 1 bad arguments (a folder the verb needs is missing), unknown sub-verb,
/// unknown table or a repository / generator error (the message is in pOut), or (Apply only) a unit or a region
/// update-orm REFUSED, or a table gen-orm REFUSED because an existing unit declares a type the generated code names
/// outside the DB-RAD regions (its 'skipped &lt;file&gt;: REFUSED ...' line is in pOut; the other units are still
/// written). A dry run lists the same REFUSED lines and returns 0. update-orm (2.6) tells the two cases apart unless
/// pOptions.LegacyExitCodes: EXIT_ORM_SET_NOT_WRITTEN when a unit or a unit set was left unchanged, else EXIT_ORM_REGIONS_KEPT when a
/// region was kept; its 'hand code &lt;file&gt;(&lt;line&gt;): ...' lines are no refusal and change no code. adopt-regions (1.65 ORMT-B) plans with
/// PlanAdoptRegions and reports with ReportAdoptPlan; it needs at least one of --code-dir / --server-dir / --client-dir.
/// With pOptions.Json the plan is one JSON document (OrmPlanJson) in place of the text lines and diffs.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RepoOrmVerb (DRagLint.CLI.Repo.pas), DRagLint.FieldRepo.SchemaHookMicronite.MicroniteOrmFollowUp (DRagLint.FieldRepo.SchemaHookMicronite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.DataServiceGen.ActiveTimeStampBind, DRagLint.FieldRepo.DataServiceGen.ApplyFormSettings, DRagLint.FieldRepo.DataServiceGen.ExitCodeOf, DRagLint.FieldRepo.DataServiceGen.NameOlderForm, DRagLint.FieldRepo.DataServiceGen.PlanEvents, DRagLint.FieldRepo.DataServiceGen.PlanVerb, DRagLint.FieldRepo.DataServiceGen.ReportPlan, DRagLint.FieldRepo.DataServiceGen.RequireDir, DRagLint.FieldRepo.DataServiceGen.SaveSettings, DRagLint.FieldRepo.DataServiceGen.WarnOfLegacySave (+14 more)</para>
/// <para>Returns: 1; ExitCodeOf(pOptions, Skipped)</para>
/// <para>Complexity: 19 (cyclomatic, outer body), 78 lines (full implementation)</para>
/// <para>Catches: EOrmGenError (swallowed); ERepoError (swallowed)</para>
/// <seealso cref="DRagLint.FieldRepo.DataServiceGen.ActiveTimeStampBind"/>
/// <seealso cref="DRagLint.FieldRepo.DataServiceGen.ApplyFormSettings"/>
/// <seealso cref="DRagLint.FieldRepo.DataServiceGen.ExitCodeOf"/>
/// <seealso cref="DRagLint.FieldRepo.DataServiceGen.NameOlderForm"/>
/// <seealso cref="DRagLint.FieldRepo.DataServiceGen.PlanEvents"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunOrmGenVerb(const pOptions: TOrmVerbOptions; pOut: TStrings): Integer;
implementation

uses
  System.SysUtils,
  DRagLint.Core.Encoding,
  DRagLint.Lint.RuleCatalog, // dl:unit DRagLint.Lint.RuleCatalog accepted -- the default limit of method-too-long has one source
  DRagLint.Lint.MarkerHash,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  System.JSON,
  DRagLint.FieldRepo.OrmBase, // dl:unit DRagLint.FieldRepo.OrmBase accepted -- the generated base-unit names (ORM_SERVER/CLIENT_BASE_UNIT) are one source the ORM generator and this unit share
  DRagLint.FieldRepo.OrmFieldLabels,
  DRagLint.FieldRepo.OrmNames,
  DRagLint.FieldRepo.OrmNewKey,
  DRagLint.FieldRepo.OrmPublicBase,
  DRagLint.FieldRepo.OrmListService,
  DRagLint.FieldRepo.OrmLockService,
  DRagLint.FieldRepo.OrmSensitive,
  DRagLint.FieldRepo.OrmStorage,
  DRagLint.FieldRepo.OrmAdopt,
  DRagLint.FieldRepo.OrmPlanJson,
  DRagLint.FieldRepo.OrmRun,
  DRagLint.FieldRepo.OrmTestGen,
  DRagLint.FieldRepo.OrmUnitSet,
  DRagLint.FieldRepo.Schema;

const
  { TableTools C_DIContainerName / C_DIContainerName_Client: the unit names inside the DI units }
  DI_UNIT_SERVER = 'DIContainerConfig';
  DI_UNIT_CLIENT = 'DIContainerConfig_Client';
  { positions in the sub-verb list of PlanVerb }
  SUB_GEN_ORM = 0;
  SUB_UPDATE_ORM = 1;
  SUB_GEN_DATASERVICE = 2;
  SUB_UPGRADE_HEADERS = 3;
  SUB_GEN_ORM_TESTS = 4;
  { 1.65 ORMT-B: the sub-verb RunOrmGenVerb sends to DRagLint.FieldRepo.OrmAdopt }
  SUB_ADOPT_NAME = 'adopt-regions';

{ 1.67 ORM167 (ORMGEN7): the dl:ok marker the server DI unit carries for the finding that is right to stay --
  RegisterDependenciesServer holds two registrations per table, so a large repository passes method-too-long
  (body = header line to its end; line). 2.11: the client unit has the name of its file and needs none (a unit
  DIContainerConfig_Client in uDIContainerConfig_Client.PAS does not compile, E1038) }
procedure MarkDIUnit(pServer: TStringList);
const
  REVIEWED = 'REVIEWED 2026-12-27 by the drag-lint ORM generator (gen-dataservice, 1.67 ORM167): ';
var
  I, Header: Integer;
begin
  Header:= -1;
  for I:= 0 to pServer.Count - 1 do
    if pServer[I].Trim = 'procedure RegisterDependenciesServer;' then
      Header:= I;
  if Header < 0 then
    Exit;
  I:= Header;
  while (I < pServer.Count) and not pServer[I].StartsWith('end;') do
    Inc(I);
  { method-too-long is a whole-routine metric rule: the hash binds the measured body length (header to end;) }
  if I - Header > DEFAULT_METHOD_TOO_LONG then
    pServer[Header]:= pServer[Header].TrimRight + Format('  // dl:ok method-too-long@%s -- %stwo registrations per table of ' +
      'the repository, one line each; splitting the list would only hide which tables are registered',
      [ExpectedHash(pServer.ToStringArray, 'method-too-long', Header + 1, I - Header), REVIEWED]);
end;

procedure GenerateDIServerObjectStart(DIText: TStringList);  // dl:ok param-name-prefix@eade -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
begin
  { 1.67 ORM167 (ORMGEN7): the unit name is the file name, as ORM3's SERVER unit spells it (unit-name-matches-file) }
  DIText.Add('unit ' + ORM_PAS_PREFIX + DI_UNIT_SERVER + ';');
  DIText.Add('                      '               );
  DIText.Add('interface             '               );
  DIText.Add('                      '               );
  DIText.Add('/// <summary>Registers every data service, every data class and what they need in GlobalContainer, then builds it.</summary>');
  DIText.Add('procedure RegisterDependenciesServer;');
  DIText.Add('                      '               );
  DIText.Add('implementation        '               );
  DIText.Add('                      '               );
  DIText.Add('uses                  '               );
  DIText.Add('  System.Rtti,        '               );
  DIText.Add('  Spring,             '               );
  DIText.Add('  Spring.Container,   '               );
  DIText.Add('  iLoggingServiceP,   '               );
  DIText.Add('  uLoggingServiceP,   '               );
  DIText.Add('  iSetupDefaults,     '               );
  DIText.Add('  uSetupDefaults,     '               );
  DIText.Add('  IuMicObject,        '               );
end;

procedure GenerateDIClientObjectStart(DIText: TStringList);  // dl:ok param-name-prefix@5f3a -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
begin
  DIText.Add('unit ' + ORM_PAS_PREFIX + DI_UNIT_CLIENT + ';');
  DIText.Add('                      '               );
  DIText.Add('interface             '               );
  DIText.Add('                      '               );
  DIText.Add('/// <summary>The place to register the client data services; each needs the pipe connection of its owner.</summary>');
  DIText.Add('procedure RegisterDependenciesClient;');
  DIText.Add('                      '               );
  DIText.Add('implementation        '               );
  { v169 ORM-TAIL (ORM3S-6 ruling 4): no uses clause -- the body references no unit (every CLIENT registration is a
    comment), so each listed unit was unused-unit-in-uses }
end;

procedure AddServerRegistration(DIText, DIText2: TStringList; const TblName: string);  // dl:ok param-name-prefix@1687 -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
begin
  DIText.Add(Format('  i%s,       ', [TblName]));
  DIText.Add(Format('  u%s,       ', [TblName]));
  DIText.Add(Format('  u%s_SERVER,', [TblName]));
  { v169 ORM-TAIL (owner 2026-12-15): one flat GENERIC registration per service, which the DI lint rules read
    (v166 ORMGEN6's RegisterOnce(PTypeInfo) helper hid them; before it, SafeRegister swallowed every error) }
  DIText2.Add(Format('  GlobalContainer.RegisterType<TDataService_%s_SERVER>.Implements<IDataService<Imc%s>>.AsSingletonPerThread;',
    [TblName, TblName]));
  DIText2.Add(Format('  GlobalContainer.RegisterType<Tmc%s>.Implements<Imc%s>;', [TblName, TblName]));
end;

procedure FinishServerDI(DIText, DIText2: TStringList);  // dl:ok param-name-prefix@6ab5 -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
begin
  DIText.Add       ('  uThreadStorageServer                                                                               ');
  DIText.Add       ('                                                                                                     ');
  DIText.Add       ('  ;                                                                                                  ');
  DIText.Add       ('                                                                                                     ');
  DIText.Add       ('// One generic registration per service; a registration error raises at start-up. Spring4D passes nil');
  DIText.Add       ('// for AOwner when it creates a TComponent descendant (the Tmc<T> data classes).');
  DIText.Add       ('procedure RegisterDependenciesServer;                                                                ');
  DIText.Add       ('begin                                                                                                ');
  DIText.Add       ('  GlobalContainer.RegisterType<TABZLoggingSys>.Implements<IABZLoggingSys>.AsSingleton;              ' );
  DIText.Add       ('  GlobalContainer.RegisterType<TGlobalSetupDefaults>.Implements<IGlobalSetupDefaults>.AsSingleton;   ');
  DIText.Add       ('  GlobalContainer.RegisterType<TThreadStorageServer>.Implements<IThreadStorage>.AsSingletonPerThread;');
  DIText.AddStrings(DIText2                                                                                                );
  DIText.Add       ('                        '                                                                             );
  DIText.Add       ('  GlobalContainer.Build;'                                                                             );
  DIText.Add       ('end;                    '                                                                             );
  DIText.Add       ('                        '                                                                             );
  DIText.Add       ('end.                    '                                                                             );
end;

procedure FinishClientDI(DITextClient, DIText2Client: TStringList);  // dl:ok param-name-prefix@42fa -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
begin
  DITextClient.Add       ('                                              '                                  );
  DITextClient.Add       ('procedure RegisterDependenciesClient;         '                                  );
  DITextClient.Add       ('// CLIENT data services require TPipeClientConnection injected by the ViewModel.');
  DITextClient.Add       ('// Instantiate manually: TDataService_<TABLE>_CLIENT.Create(APipe, ALogger)'     );
  DITextClient.Add       ('{'                                                                               );
  DITextClient.AddStrings(DIText2Client                                                                     );
  DITextClient.Add       ('}'                                                                               );
  DITextClient.Add       ('begin'                                                                           );
  DITextClient.Add       ('  // Wire up services in the owning ViewModel or Factory.'                       );
  DITextClient.Add       ('end;'                                                                            );
  DITextClient.Add       (''                                                                                );
  DITextClient.Add       ('end.'                                                                            );
end;

{ v160 ORMGEN3 item 7: where a base unit already is -- the first folder holding <unit>.PAS, else its file when the resolver places
  its class in a unit ('the index' when it does not know the file); '' = absent (plan it) }
function BaseUnitWhere(const pUnit, pClass: string; const pDirs: TArray<string>; const pResolver: TOrmUnitResolver): string;
begin
  for var D: string in pDirs do
    if (D <> '') and TFile.Exists(TPath.Combine(D, pUnit + ORM_FILE_EXT)) then
      Exit(TPath.Combine(D, pUnit + ORM_FILE_EXT));
  if not Assigned(pResolver) or (pResolver(pClass) = '') then
    Exit('');
  Result:= pResolver(ORM_UNIT_FILE_QUERY + pUnit);
  if Result = '' then
    Result:= 'the index';
end;

{ which class the service of a table derives from. A unit with List and Delete (2.14) or with the lock (2.17) keeps it without the option }
procedure ChooseService(pGen: TOrmGenerator; const pTable, pServerFile: string; pForm: TOrmFormOptions; pSkipped: TStrings);
begin
  var Before: string:= if TFile.Exists(pServerFile) then ReadSourceFileText(pServerFile) else '';
  pGen.ListService:= (pForm * [ofoListDelete, ofoRowLock] <> []) or OrmHasListService(Before);
  pGen.LockService:= (ofoRowLock in pForm) or OrmHasLockService(Before);
  if not pGen.LockService or pGen.TableHasKey(pTable) then
    Exit;
  pGen.LockService:= False;
  if pSkipped <> nil then
    pSkipped.Add(OrmIdentifier(pTable) + ': no lock, the table has no key; its service has List and Delete only');
end;

{ 2.17: the class with the lock, and the script of its table; what exists is kept }
procedure PlanLockFiles(pGen: TOrmGenerator; const pServerDir: string; const pSearchDirs: TArray<string>; const pResolver: TOrmUnitResolver;
  pPlan: TList<TOrmFileChange>);
var
  Lines: TStringList;
begin
  Lines:= TStringList.Create;
  try
    if BaseUnitWhere(ORM_LOCK_UNIT, ORM_LOCK_CLASS, [pServerDir] + pSearchDirs, pResolver) = '' then
    begin
      pGen.GenerateLockUnit(Lines);
      pPlan.Add(OrmPlanFile(TPath.Combine(pServerDir, ORM_LOCK_UNIT + ORM_FILE_EXT), Lines));
    end;
    var Script: string:= TPath.Combine(pServerDir, ORM_LOCK_SQL_FILE);
    if TFile.Exists(Script) then
      Exit;
    Lines.Clear;
    GenerateLockTableSql(Lines);
    pPlan.Add(OrmPlanFile(Script, Lines));
  finally
    Lines.Free;
  end;
end;

function PlanGenDataService(pRepo: TFDConnection; const pServerDir, pClientDir: string;  // dl:ok too-many-parameters@5ded, data-clump@0574 -- REVIEWED 2026-12-26 SELFLZ29: grown to too-many-parameters 11, the reason stands; REVIEWED 2026-12-23 v250 ORMBINDTS25 (+ pTimeStampBind; 2.6 + pDomainBinds, 10 now; was v160 ORMGEN3): trailing defaults (save form, index, search dirs, skipped) keep every 1.59 caller unchanged; the verb passes TOrmVerbOptions fields one by one; REVIEWED 2026-12-24 SELFLZ26: the entry points of the generator verbs share the trailing optional arguments of the command line
  const pTables: TArray<string>; pSaveForm: TOrmSaveForm; const pResolver: TOrmUnitResolver;
  const pSearchDirs: TArray<string>; pSkipped: TStrings; const pTimeStampBind: string;
  const pDomainBinds: TArray<TOrmDomainBind>; pForm: TOrmFormOptions): TArray<TOrmFileChange>;
var
  Gen: TOrmGenerator;
  L: TList<TOrmFileChange>;
  PasText, DIText, DIText2, DITextClient, DIText2Client: TStringList;
  Tables: TArray<string>;
  T, TblName: string;
begin
  L:= TList<TOrmFileChange>.Create;
  Gen:= TOrmGenerator.Create(pRepo);
  Gen.SaveForm:= pSaveForm;
  Gen.TimeStampBind:= if SameText(pTimeStampBind, ORM_TS_BIND_NONE) then '' else pTimeStampBind;
  Gen.UnitResolver:= pResolver;
  { 2.5 ORMENUMTYPED25: region 8 checks the byte of an explicit-ordinal enumeration (MSCTYPES.PAS beside / above the code folder) }
  Gen.EnumSource:= OrmEnumSourceFile(pSearchDirs + [pServerDir]);
  Gen.Form:= pForm;
  var KeyBase: TOrmNewKeyBase:= Default(TOrmNewKeyBase);
  if ofoNewKey in pForm then
    KeyBase:= OrmNewKeyBase(ORM_CLIENT_BASE_UNIT, [pClientDir] + pSearchDirs, pResolver);
  Gen.NewKeyRefusal:= KeyBase.Problem;
  { 2.7 ORMBIN27: the public base has no pipe client and no Spring4D registration }
  var PublicBase: Boolean:= ofoPublicBase in pForm;
  var Clients: Boolean:= not PublicBase and (pClientDir <> '');
  PasText:= TStringList.Create;
  DIText:= TStringList.Create;
  DIText2:= TStringList.Create;
  DITextClient:= TStringList.Create;
  DIText2Client:= TStringList.Create;
  try
    CheckOrmFormBase(pSearchDirs + [pServerDir, pClientDir], pForm, pResolver);
    Gen.DomainBinds:= MergeDomainBinds(LoadDomainBinds(pRepo), pDomainBinds);
    Gen.StorageUnit:= OrmStorageUnit([pServerDir] + pSearchDirs, pResolver, PublicBase);
    var StorageProblem: string:= OrmOldStorageProblem([pServerDir] + pSearchDirs, Gen.StorageUnit);
    if (StorageProblem <> '') and (pSkipped <> nil) then
      pSkipped.Add(StorageProblem);
    var ListNeeded: Boolean:= False;
    var LockNeeded: Boolean:= False;
    Tables:= if Length(pTables) = 0 then Gen.TableNames else pTables;
    GenerateDIServerObjectStart(DIText);
    GenerateDIClientObjectStart(DITextClient);
    for T in Tables do
    begin
      TblName:= OrmIdentifier(T);
      { v162 ORMGEN5.2 D1: an untyped column refuses the table; it stays out of both DI lists }
      if RefuseTable(pRepo, T, ORM_PAS_PREFIX + TblName + '_SERVER' + ORM_FILE_EXT, pSkipped) then
        Continue;
      PasText.Clear;
      var ServerFile: string:= TPath.Combine(pServerDir, ORM_PAS_PREFIX + TblName + '_SERVER' + ORM_FILE_EXT);
      ChooseService(Gen, T, ServerFile, pForm, pSkipped);
      ListNeeded:= ListNeeded or Gen.ListService;
      LockNeeded:= LockNeeded or Gen.LockService;
      Gen.GenerateNewServerObject(T, PasText);
      L.Add(OrmPlanFile(ServerFile, PasText));
      AddServerRegistration(DIText, DIText2, TblName);
      if not Clients then
        Continue;
      PasText.Clear;
      Gen.GenerateNewClientObject(T, PasText);
      if ofoNewKey in pForm then
      begin
        var Count: Integer;
        PasText.Text:= Gen.UpdateRegions(PasText.Text, T, {pIsInterface=}False, Count);
        if pSkipped <> nil then
          for var Note: string in Gen.StreamNotes do
            pSkipped.Add(TblName + ': ' + Note);
      end;
      L.Add(OrmPlanFile(TPath.Combine(pClientDir, ORM_PAS_PREFIX + TblName + '_CLIENT' + ORM_FILE_EXT), PasText));
      DIText2Client.Add(Format('  // %s: TDataService_%s_CLIENT.Create(APipe, ALogger)', [TblName, TblName]));
    end;
    if PublicBase then
    begin
      PlanPublicUnits(ORM_PUBLIC_SERVICE_UNITS, [pServerDir] + pSearchDirs, pResolver, L, pSkipped, Gen.StorageUnit);
      { those of the row classes: gen-orm has written them as a rule }
      PlanPublicUnits(ORM_PUBLIC_OBJECT_UNITS, [pServerDir] + pSearchDirs, pResolver, L, nil, Gen.StorageUnit);
    end
    else
    begin
      FinishServerDI(DIText, DIText2);
      FinishClientDI(DITextClient, DIText2Client);
      MarkDIUnit(DIText);
      L.Add(OrmPlanFile(TPath.Combine(pServerDir, ORM_PAS_PREFIX + DI_UNIT_SERVER + ORM_FILE_EXT), DIText));
      if Clients then
        L.Add(OrmPlanFile(TPath.Combine(pClientDir, ORM_PAS_PREFIX + DI_UNIT_CLIENT + ORM_FILE_EXT), DITextClient));
    end;
    { v159 ORMGEN2 S4: the base classes the thin services derive from (ORM3 keeps them in COMMON); v160 ORMGEN3
      item 7 (Q160-8 A): only when absent from the target folder and from the search path }
    for var Server: Boolean in [True, False] do
    begin
      if not Clients and not Server then
        Continue;
      var BaseUnit: string:= if Server then ORM_SERVER_BASE_UNIT else ORM_CLIENT_BASE_UNIT;
      var Target: string:= if Server then pServerDir else pClientDir;
      var Where: string:= BaseUnitWhere(BaseUnit, if Server then ORM_SERVER_BASE_CLASS else ORM_CLIENT_BASE_CLASS,
        [Target] + pSearchDirs, pResolver);
      if Where <> '' then
      begin
        if not Server and (KeyBase.NewText <> '') then
        begin
          PasText.Text:= KeyBase.NewText;
          L.Add(OrmPlanFile(KeyBase.FileName, PasText));
          Continue;
        end;
        if pSkipped <> nil then
          pSkipped.Add(Format('%s: base unit already present (%s), not planned', [BaseUnit + ORM_FILE_EXT, Where]));
        { 2.10: the new row classes have no Writer / Reader; a base that calls them fails when the first object is sent }
        if (pSkipped <> nil) and (ofoBinaryObjects in pForm) and not Server and TFile.Exists(Where) and
          OrmHoldsOldForm(ReadSourceFileText(Where)) then
          pSkipped.Add(Where + ': WARNING, it sends objects with Writer / Reader (MStreams), which a class in the binary form does not ' +
            'have: run repo update-orm --client-dir <folder> --stream-form services, or generate with --stream-form both');
        Continue;
      end;
      PasText.Clear;
      Gen.GenerateBaseUnit(Server, PasText);
      if (ofoNewKey in pForm) and not Server then
      begin
        var BaseText: string;
        var Problem: string:= OrmAddNewKeyBase(PasText.Text, BaseText);
        if Problem <> '' then
          raise EOrmGenError.CreateFmt('%s: %s', [ORM_CLIENT_BASE_UNIT, Problem]);
        PasText.Text:= BaseText;
      end;
      L.Add(OrmPlanFile(TPath.Combine(Target, BaseUnit + ORM_FILE_EXT), PasText));
    end;
    if ListNeeded and (BaseUnitWhere(ORM_LIST_UNIT, ORM_LIST_CLASS, [pServerDir] + pSearchDirs, pResolver) = '') then
    begin
      PasText.Clear;
      Gen.GenerateListUnit(PasText);
      L.Add(OrmPlanFile(TPath.Combine(pServerDir, ORM_LIST_UNIT + ORM_FILE_EXT), PasText));
    end;
    if LockNeeded then
      PlanLockFiles(Gen, pServerDir, pSearchDirs, pResolver, L);
    if ofoBinaryServices in pForm then
      PlanFieldHelperUnit([pServerDir] + pSearchDirs, pResolver, L);
    PlanColumnValuesUnit([pServerDir] + pSearchDirs, pResolver, L);
    PlanNextNumberUnit([pServerDir] + pSearchDirs, pResolver, L, Gen.StorageUnit);
    Result:= L.ToArray;
  finally
    DIText2Client.Free;
    DITextClient.Free;
    DIText2.Free;
    DIText.Free;
    PasText.Free;
    Gen.Free;
    L.Free;
  end;
end;

function RequireDir(const pDir, pFlag, pSub: string; pOut: TStrings): Boolean;
begin
  Result:= (pDir <> '') and TDirectory.Exists(pDir);
  if not Result then
    pOut.Add(Format('repo %s: give %s <existing folder>', [pSub, pFlag]));
end;

function PlanVerb(pConn: TFDConnection; const pOptions: TOrmVerbOptions; const pTables: TArray<string>; const pBinds: TArray<TOrmDomainBind>;  // dl:ok too-many-exit-points@8549 -- 2026-12-31 INT37: read again, one Exit per sub-verb and per refusal
  pSkipped: TStrings; out pPlan: TArray<TOrmFileChange>; pOut: TStrings): Boolean;
begin
  Result:= False;
  pPlan:= nil;
  case IndexText(pOptions.Sub, ['gen-orm', 'update-orm', 'gen-dataservice', 'upgrade-orm-headers', 'gen-orm-tests']) of
    SUB_GEN_ORM:
      begin
        if not RequireDir(pOptions.CodeDir, '--code-dir', pOptions.Sub, pOut) then
          Exit;
        pPlan:= PlanGenOrm(pConn, pOptions.CodeDir, pTables, nil, pOptions.Resolver, pSkipped, pBinds, pOptions.Form);
      end;
    SUB_UPDATE_ORM:
      begin
        if not RequireDir(pOptions.CodeDir, '--code-dir', pOptions.Sub, pOut) then
          Exit;
        { 2.15: the units that get List and Delete are the server units }
        if pOptions.ListDelete and not RequireDir(pOptions.ServerDir, '--server-dir', pOptions.Sub, pOut) then
          Exit;
        pPlan:= PlanUpdateOrm(pConn, pOptions.CodeDir, pOptions.ServerDir, pOptions.ClientDir, pTables, pSkipped, pOptions.SaveForm,
          pOptions.OverwriteEdited.ToUpper.Replace(' ', '').Split([','], TStringSplitOptions.ExcludeEmpty), pOptions.Ask,
          pOptions.Resolver, pOptions.TimeStampBind, pBinds, pOptions.Form);
        { v240 ORMGEN24: without an index the run only adds the units its regions call; say once that nothing was removed }
        if not Assigned(pOptions.Resolver) and not pOptions.Json then
        begin
          pOut.Add('uses clauses not cleaned: no index (--db): a unit nothing needs stays listed -- run again with ' +
            '--clean-uses --project <project file>, or with --db <project index>, to remove it');
        end;
      end;
    SUB_GEN_DATASERVICE:
      begin
        if not RequireDir(pOptions.ServerDir, '--server-dir', pOptions.Sub, pOut) then
          Exit;
        var PublicBase: Boolean:= ofoPublicBase in pOptions.Form;
        { 2.14: the server units alone; a folder that is named must exist, and the key of the reply is read by a client }
        if not PublicBase and ((pOptions.ClientDir <> '') or (ofoNewKey in pOptions.Form)) and
          not RequireDir(pOptions.ClientDir, '--client-dir', pOptions.Sub, pOut) then
          Exit;
        pPlan:= PlanGenDataService(pConn, pOptions.ServerDir, pOptions.ClientDir, pTables, pOptions.SaveForm, pOptions.Resolver,
          [pOptions.CodeDir], pSkipped, pOptions.TimeStampBind, pBinds, pOptions.Form);
        if not PublicBase and (pOptions.ClientDir = '') and not pOptions.Json then
          pOut.Add('no --client-dir: only the server units are written');
        if PublicBase and not pOptions.Json then
          pOut.Add('--base-units on: no _CLIENT unit and no Spring4D registration unit are written; the public base units hold no pipe client');
      end;
    SUB_UPGRADE_HEADERS:
      begin
        if not RequireDir(pOptions.CodeDir, '--code-dir', pOptions.Sub, pOut) then
          Exit;
        pPlan:= PlanUpgradeOrmHeaders(pConn, pOptions.CodeDir, pTables, pSkipped, pOptions.CallerSites);
        if pOptions.CallersUntyped > 0 then
          pSkipped.Add(Format('--fix-callers: %d call(s) of AssignI whose receiver type the index does not know left unchanged ' +
            '(drag-lint query find-callers --name AssignI lists them)', [pOptions.CallersUntyped]));
      end;
    SUB_GEN_ORM_TESTS:
      begin
        { 1.66 ORMT2-C (ORM redo T11): one DUnitX round-trip test unit per table }
        if not RequireDir(pOptions.TestsDir, '--tests-dir', pOptions.Sub, pOut) then
          Exit;
        pPlan:= PlanGenOrmTests(pConn, pOptions.TestsDir, pTables, pSkipped, pBinds, pOptions.Form);
      end;
  else
    pOut.Add(Format('repo %s: unknown generator sub-verb', [pOptions.Sub]));
    Exit;
  end;
  Result:= True;
end;

{ '' or the line about base units the run could not check; update-orm that keeps the form of each unit needs nothing of them }
function UncheckedBase(const pOptions: TOrmVerbOptions): string;
begin
  Result:= '';
  if MatchText(pOptions.Sub, ['gen-orm', 'gen-dataservice']) or (SameText(pOptions.Sub, 'update-orm') and (ofoKeepOld not in pOptions.Form)) then
    Result:= OrmFormBaseUnchecked([pOptions.CodeDir, pOptions.ServerDir, pOptions.ClientDir], pOptions.Form, pOptions.Resolver);
end;

{ 2.18: one line about the uses lists of all units; none when no list changes and none is kept for a reason }
procedure AddUsesSummary(const pPlan: TArray<TOrmFileChange>; pOut: TStrings);
begin
  var Removed: Integer:= 0;
  var Added: Integer:= 0;
  var Kept: Integer:= 0;
  for var C: TOrmFileChange in pPlan do
    for var S: string in C.UsesChanges do
    begin
      Inc(Removed, Ord(S.StartsWith('uses -')));
      Inc(Added, Ord(S.StartsWith('uses +')));
      Inc(Kept, Ord(S.StartsWith('uses ?-')));
    end;
  if Removed + Added + Kept > 0 then
    pOut.Add(Format('uses clauses: %d unit(s) taken out, %d added, %d kept with a reason', [Removed, Added, Kept]));
end;

procedure ReportPlan(const pOptions: TOrmVerbOptions; const pPlan: TArray<TOrmFileChange>;
  pSkipped, pOut: TStrings);
const
  KIND_WORD: array [TOrmChangeKind] of string = ('new', 'changed', 'unchanged');
var
  C: TOrmFileChange;
  Counts: array [TOrmChangeKind] of Integer;
  S, Tail, WarnTail: string;
  Warned   : Integer;
  HandLines: Integer;
  ToCheck  : Integer;
  Columns  : Integer;
  Changed  : Integer;
  Run: TOrmRunInfo;
begin
  var Unchecked: string:= UncheckedBase(pOptions);
  if pOptions.Json then
  begin
    Run:= Default(TOrmRunInfo);
    var Written: Integer:= if pOptions.Apply then ApplyOrmChangesRun(pPlan, pOptions.Backup, pOptions.RunDir, pOptions.Sub, Run) else 0;
    var Root: TJSONObject:= OrmPlanJson(pOptions.Sub, pOptions.Apply, pPlan, pSkipped, Written);
    try
      AddOrmRunJson(Root, Run);
      if Unchecked <> '' then
        Root.AddPair('unchecked_base_units', Unchecked);
      pOut.Add(Root.ToJSON);
    finally
      Root.Free;
    end;
    Exit;
  end;
  if Unchecked <> '' then
    pOut.Add(Unchecked);
  FillChar(Counts, SizeOf(Counts), 0);
  for C in pPlan do
  begin
    Inc(Counts[C.Kind]);
    pOut.Add(KIND_WORD[C.Kind] + ' ' + C.FileName);
    if not pOptions.Apply then
      begin
        for S in C.Regions do
          pOut.Add('  region ' + S + ' line(s) of the body differ');
        for S in C.LabelChanges do
          pOut.Add('  ' + S);
        for S in C.FormChanges do
          pOut.Add('  stream form: ' + S);
        if C.FormKept then
          pOut.Add('  stream form: the older one (MStreams) is kept');
        for S in C.NumberFixes do
          pOut.Add('  NextID, ' + S);
        for S in C.UsesChanges do
          pOut.Add('  ' + S);
        for S in C.CallerFixes do
          pOut.Add('  caller ' + S);
      end;
  end;
  AddUsesSummary(pPlan, pOut);
  Warned:= 0;
  HandLines:= 0;
  ToCheck:= 0;
  Columns:= 0;
  Changed:= 0;
  for S in pSkipped do
  begin
    { v169 ORM168: a WARNING line (gen-orm, hand-written type outside the regions) is not a skipped unit }
    if S.Contains(': WARNING, ') then
    begin
      Inc(Warned);
      pOut.Add('warning ' + S);
    end
    else if S.StartsWith(ORM_COLUMN_PREFIX) then
    begin
      Inc(Columns);
      Inc(Changed, Ord(not S.EndsWith(ORM_COLUMN_NOT_WRITTEN)));
      pOut.Add(S);
    end
    else if S.StartsWith(ORM_HAND_CODE_PREFIX) then
    begin
      if S.EndsWith(ORM_HAND_CODE_CHECK) then
        Inc(ToCheck)
      else
        Inc(HandLines);
      pOut.Add(S);
    end
    else
      pOut.Add('skipped ' + S);
  end;
  if not pOptions.Apply then
    for C in pPlan do
      if C.Kind <> ockUnchanged then
        for S in OrmSplitLines(OrmChangeDiff(C)) do
          pOut.Add(S);
  if MatchText(pOptions.Sub, ['gen-orm', 'update-orm', 'gen-dataservice', 'gen-orm-tests']) then
    for C in pPlan do
      if C.Kind = ockNew then
        pOut.Add((if SameText(ExtractFileExt(C.FileName), '.sql') then 'run once in your database: ' else 'add to project: ') + C.FileName);
  Run:= Default(TOrmRunInfo);
  Tail:= if pOptions.Apply then Format('%d written', [ApplyOrmChangesRun(pPlan, pOptions.Backup, pOptions.RunDir, pOptions.Sub, Run)]) else 'dry run';
  WarnTail:= if Warned > 0 then Format(', %d warned', [Warned]) else '';
  if HandLines > 0 then
    WarnTail:= WarnTail + Format(', %d line(s) of hand code to change', [HandLines]);
  if ToCheck > 0 then
    WarnTail:= WarnTail + Format(', %d line(s) of hand code to check', [ToCheck]);
  if Changed > 0 then
    pOut.Add(Format('%d column(s) are new, gone or of another type: the client and the server must be built from the same units, a row the ' +
      'other version sends is read wrong', [Changed]));
  pOut.Add(Format('repo %s: %d new, %d changed, %d unchanged, %d skipped%s; %s',
    [pOptions.Sub, Counts[ockNew], Counts[ockChanged], Counts[ockUnchanged], pSkipped.Count - Warned - HandLines - ToCheck - Columns, WarnTail, Tail]));
  AddOrmRunLine(Run, pOut);
end;

{ True when a skipped line is a unit or a region PlanUpdateOrm refused ('<file>: REFUSED, ...' / '<file>: REFUSED region ...'). }
function AnyRefused(pSkipped: TStrings): Boolean;
var
  S: string;
begin
  Result:= False;
  for S in pSkipped do
    if IsRefusedLine(S) then
      Exit(True);
end;

{ the exit code of a run that got as far as its report. 1.55 UPDORM Q9 (owner 2026-11-26): a refused unit or region fails an --apply
  run; the other units are written. A dry run lists the REFUSED lines and exits 0, so a dry-run-then-apply caller (the IDE menu command)
  can still offer to write the units that are not refused. 2.6 ORMWHOLE26: update-orm says which of the two it was. }
function ExitCodeOf(const pOptions: TOrmVerbOptions; pSkipped: TStrings): Integer;
begin
  if not (pOptions.Apply and AnyRefused(pSkipped)) then
    Exit(0);
  if pOptions.LegacyExitCodes or not SameText(pOptions.Sub, 'update-orm') then
    Exit(1);
  Result:= EXIT_ORM_REGIONS_KEPT;
  for var S: string in pSkipped do
    if IsOrmUnitRefusal(S) then
      Exit(EXIT_ORM_SET_NOT_WRITTEN);
end;

{ 2.5 ORMBINDSETTING25: --save writes the option as DL_META timestamp_bind; ORM_TS_BIND_NONE clears it }
procedure SaveTimeStampSetting(pRw: TFDConnection; const pOptions: TOrmVerbOptions; pOut: TStrings);
var
  Value: string;
begin
  Value:= if SameText(pOptions.TimeStampBind, ORM_TS_BIND_NONE) then '' else pOptions.TimeStampBind;
  SetRepoMeta(pRw, ORM_TS_BIND_META_KEY, Value);
  if not pOptions.Json then
    pOut.Add(if Value = '' then 'repository setting timestamp_bind cleared' else 'repository setting timestamp_bind = ' + Value);
end;

{ 2.6 ORMBIND26: the timestamp routine a domain save routine would clash with: the one of this run, else the setting (gen-orm
  and gen-orm-tests do not take the option); '' = none active }
function ActiveTimeStampBind(pConn: TFDConnection; const pOptions: TOrmVerbOptions): string;
begin
  Result:= if MatchText(pOptions.Sub, ['update-orm', 'gen-dataservice']) then pOptions.TimeStampBind
    else GetRepoMeta(pConn, ORM_TS_BIND_META_KEY);
  if SameText(Result, ORM_TS_BIND_NONE) then
    Result:= '';
end;

{ 2.7 ORMBIN27: the options of the run: what the command line leaves out comes from the repository settings. An explicit form other
  than binary turns the stored base units off for this run }
procedure ApplyFormSettings(pConn: TFDConnection; var pOptions: TOrmVerbOptions);
var
  Named: Boolean;
begin
  Named:= (pOptions.StreamForm <> '') and not SameText(pOptions.StreamForm, ORM_STREAM_FORM_BINARY);
  if (pOptions.BaseUnits = '') and not Named then
    pOptions.BaseUnits:= GetRepoMeta(pConn, ORM_BASE_UNITS_META_KEY);
  if pOptions.StreamForm = '' then
    pOptions.StreamForm:= GetRepoMeta(pConn, ORM_STREAM_FORM_META_KEY);
  pOptions.Form:= OrmFormOptions(pOptions.StreamForm, pOptions.BaseUnits);
  if pOptions.BeginEnd = '' then
    pOptions.BeginEnd:= GetRepoMeta(pConn, ORM_BEGIN_END_META_KEY);
  if (pOptions.BeginEnd <> '') and not MatchText(pOptions.BeginEnd, [ORM_BASE_UNITS_ON, ORM_BASE_UNITS_OFF]) then
    raise EOrmFormError.CreateFmt('--begin-end takes %s or %s, not %s', [ORM_BASE_UNITS_ON, ORM_BASE_UNITS_OFF, pOptions.BeginEnd]);
  if SameText(pOptions.BeginEnd, ORM_BASE_UNITS_ON) then
    Include(pOptions.Form, ofoBeginEnd);
  if pOptions.FieldLabels = '' then
    pOptions.FieldLabels:= GetRepoMeta(pConn, ORM_FIELD_LABELS_META_KEY);
  if pOptions.FieldLabels <> '' then
    Include(pOptions.Form, if SameText(pOptions.FieldLabels, ORM_BASE_UNITS_ON) then ofoFieldLabels else ofoNoFieldLabels);
  if pOptions.NewKeyReply then
    Include(pOptions.Form, ofoNewKey);
  if pOptions.ListDelete then
    Include(pOptions.Form, ofoListDelete);
  if pOptions.RowLock then
    Include(pOptions.Form, ofoRowLock);
  { the units of a new project: there is no older form of region 9 to keep, and the current one stores a time stamp without a value
    as NULL, where the legacy one ends in an error. 2.11: a form the command line names stays (WarnOfLegacySave) }
  if (ofoPublicBase in pOptions.Form) and not pOptions.SaveFormNamed then
    pOptions.SaveForm:= osfCurrent;
end;

procedure WarnOfLegacySave(const pOptions: TOrmVerbOptions; pSkipped: TStrings);
begin
  if (ofoPublicBase in pOptions.Form) and (pOptions.SaveForm = osfLegacy) and MatchText(pOptions.Sub, ['update-orm', 'gen-dataservice']) and
    ((pOptions.TimeStampBind = '') or SameText(pOptions.TimeStampBind, ORM_TS_BIND_NONE)) then
    pSkipped.Add('--save-form legacy with --base-units on: WARNING, Save raises an error for a time stamp without a value; ' +
      '--save-form current stores NULL, or name your own routine with --timestamp-bind');
end;

{ 2.7 ORMBIN27: --save writes the two options the run was given; base units off clears its setting. Base units on keep the binary
  form with them, so that turning them off later does not bring Writer / Reader back. 2.10: both is stored too, no setting means
  another thing now }
procedure SaveFormSettings(pRw: TFDConnection; const pOptions: TOrmVerbOptions; pOut: TStrings);

  procedure Store(const pKey, pValue, pDefault: string);
  begin
    if pValue = '' then
      Exit;
    var Cleared: Boolean:= SameText(pValue, pDefault);
    SetRepoMeta(pRw, pKey, if Cleared then '' else pValue.ToLower);
    if not pOptions.Json then
      pOut.Add(if Cleared then Format('repository setting %s cleared', [pKey]) else Format('repository setting %s = %s', [pKey, pValue.ToLower]));
  end;

begin
  var StreamForm: string:= pOptions.StreamForm;
  if (StreamForm = '') and SameText(pOptions.BaseUnits, ORM_BASE_UNITS_ON) then
    StreamForm:= ORM_STREAM_FORM_BINARY;
  Store(ORM_STREAM_FORM_META_KEY, StreamForm, '');
  Store(ORM_BASE_UNITS_META_KEY, pOptions.BaseUnits, ORM_BASE_UNITS_OFF);
  Store(ORM_BEGIN_END_META_KEY, pOptions.BeginEnd, ORM_BASE_UNITS_OFF);
  Store(ORM_FIELD_LABELS_META_KEY, pOptions.FieldLabels, ORM_BASE_UNITS_OFF);
end;

{ 2.6 ORMBIND26: --save stores what the run was given -- the timestamp routine (update-orm, gen-dataservice) and the domain
  bindings -- through its own read-write connection (the run's connection is read-only) }
procedure SaveSettings(const pOptions: TOrmVerbOptions; const pBinds: TArray<TOrmDomainBind>; pOut: TStrings);
var
  Rw: TFDConnection;
begin
  Rw:= OpenRepository(pOptions.RepoPath, False);
  try
    if (pOptions.TimeStampBind <> '') and MatchText(pOptions.Sub, ['update-orm', 'gen-dataservice']) then
      SaveTimeStampSetting(Rw, pOptions, pOut);
    SaveDomainBinds(Rw, pBinds);
    SaveFormSettings(Rw, pOptions, pOut);
  finally
    Rw.Free;
  end;
  if not pOptions.Json then
    for var Bind: TOrmDomainBind in pBinds do
      pOut.Add(Format('domain binding %s = %s', [Bind.Domain, Bind.Text]));
end;

{ 2.9 FEV29-B: --field-events }
procedure PlanEvents(pConn: TFDConnection; const pOptions: TOrmVerbOptions; const pBinds: TArray<TOrmDomainBind>; var pPlan: TArray<TOrmFileChange>;
  pSkipped: TStrings);
var
  Events: TFieldEventOptions;
begin
  if not MatchText(pOptions.Sub, ['gen-orm', 'update-orm', 'gen-dataservice']) then
    Exit;
  Events:= Default(TFieldEventOptions);
  Events.Mode:= pOptions.FieldEvents;
  Events.WholeUnits:= not SameText(pOptions.Sub, 'update-orm');
  Events.CodeDir:= pOptions.CodeDir;
  Events.ServerDir:= pOptions.ServerDir;
  Events.Overwrite:= pOptions.OverwriteEdited.ToUpper.Replace(' ', '').Split([','], TStringSplitOptions.ExcludeEmpty);
  Events.Ask:= pOptions.Ask;
  Events.Resolver:= pOptions.Resolver;
  Events.Globals:= pOptions.Globals;
  Events.Binds:= pBinds;
  Events.Form:= pOptions.Form;
  PlanFieldEvents(pConn, Events, pPlan, pSkipped);
end;

{ 2.10: nothing names a stream form: says what that means for the units that hold the older one. update-orm keeps them; a unit that
  is generated anew is binary only, also when the file on disk had both forms. pOptions with the settings applied }
procedure NameOlderForm(const pOptions: TOrmVerbOptions; const pPlan: TArray<TOrmFileChange>; pOut: TStrings);
const
  WAYS = 'since 2.10 only new units are binary by default; --stream-form binary changes these units too (--save keeps the choice)';
var
  Kept, Replaced: Integer;
  Planned: TArray<string>;
begin
  if (ofoKeepOld not in pOptions.Form) or pOptions.Json then
    Exit;
  Kept:= 0;
  Replaced:= 0;
  Planned:= nil;
  for var Change: TOrmFileChange in pPlan do
  begin
    Planned:= Planned + [Change.FileName];
    if Change.FormKept then
      Inc(Kept)
    else if OrmHoldsOldForm(Change.OldText) and not OrmHoldsOldForm(Change.NewText) then
      Inc(Replaced);
  end;
  if Kept > 0 then
    pOut.Add(Format('stream form: %d unit(s) hold the older form (MStreams, Writer / Reader) and keep it; %s', [Kept, WAYS]));
  if SameText(pOptions.Sub, 'update-orm') then
    Exit;
  if Replaced > 0 then
    pOut.Add(Format('stream form: %d existing unit(s) hold the older form (MStreams, Writer / Reader); the new ones have the binary form ' +
      'only -- use --stream-form both to write both forms', [Replaced]));
  Kept:= Length(OrmOldFormUnits(pOptions.CodeDir, Planned));
  if Kept > 0 then
    pOut.Add(Format('stream form: %d other unit(s) in %s hold the older form (MStreams, Writer / Reader); the units of this run have the ' +
      'binary form only, code that calls their Writer / Reader does not compile -- use --stream-form both until all units change', [Kept,
      pOptions.CodeDir]));
end;

function RunOrmGenVerb(const pOptions: TOrmVerbOptions; pOut: TStrings): Integer;
var
  Opts: TOrmVerbOptions;
  Binds: TArray<TOrmDomainBind>;
  SaveAfter: Boolean;
  Conn: TFDConnection;
  Plan: TArray<TOrmFileChange>;
  Skipped: TStringList;
  Tables: TArray<string>;
begin
  Result:= 1;
  Opts:= pOptions;
  SaveAfter:= False;
  Tables:= pOptions.Tables.Split([','], TStringSplitOptions.ExcludeEmpty);
  Skipped:= TStringList.Create;
  try
    try
      Conn:= OpenRepository(pOptions.RepoPath, True);
      try
        if SameText(pOptions.Sub, SUB_ADOPT_NAME) then
        begin
          { 1.65 ORMT-B (T4): adopt-regions -- each folder it is given must exist, at least one is needed }
          if (pOptions.CodeDir = '') and (pOptions.ServerDir = '') and (pOptions.ClientDir = '') then
          begin
            pOut.Add('repo adopt-regions: give --code-dir, --server-dir and / or --client-dir <existing folder>');
            Exit;
          end;
          var DirsOk: Boolean:= (pOptions.CodeDir = '') or RequireDir(pOptions.CodeDir, '--code-dir', pOptions.Sub, pOut);
          DirsOk:= DirsOk and ((pOptions.ServerDir = '') or RequireDir(pOptions.ServerDir, '--server-dir', pOptions.Sub, pOut));
          DirsOk:= DirsOk and ((pOptions.ClientDir = '') or RequireDir(pOptions.ClientDir, '--client-dir', pOptions.Sub, pOut));
          if not DirsOk then
            Exit;
          ReportAdoptPlan(PlanAdoptRegions(Conn, pOptions.CodeDir, pOptions.ServerDir, pOptions.ClientDir, Tables, Skipped,
            pOptions.IncludeEdited),
            pOptions.Apply, pOptions.Backup, pOptions.Json, Skipped, pOut, pOptions.RunDir);
        end
        else
        begin
          { 2.5 ORMBINDSETTING25: no --timestamp-bind = the stored repository setting (when there is one) }
          if MatchText(Opts.Sub, ['update-orm', 'gen-dataservice']) and (Opts.TimeStampBind = '') then
            Opts.TimeStampBind:= GetRepoMeta(Conn, ORM_TS_BIND_META_KEY);
          { 2.6 ORMBIND26: the domain bindings of the run on top of the saved ones, checked before anything is planned }
          if MatchText(Opts.Sub, ['gen-orm', 'update-orm', 'gen-dataservice', 'gen-orm-tests']) then
          begin
            ApplyFormSettings(Conn, Opts);
            Binds:= ParseDomainBinds(Opts.DomainBinds);
            var InForce: TArray<TOrmDomainBind>:= CheckDomainBinds(Conn, Binds, ActiveTimeStampBind(Conn, Opts));
            if not Opts.Json then
              for var Note: string in DomainBindNotes(Conn, InForce) do
                pOut.Add(Note);
          end;
          if not PlanVerb(Conn, Opts, Tables, Binds, Skipped, Plan, pOut) then
            Exit;
          WarnOfLegacySave(Opts, Skipped);
          PlanEvents(Conn, Opts, Binds, Plan, Skipped);
          if ofoBeginEnd in Opts.Form then
            Plan:= OrmBeginEndPlan(Plan, SameText(Opts.Sub, 'update-orm'));
          SaveAfter:= pOptions.SaveSetting and pOptions.Apply;
          WarnOfSensitiveFields(Conn, Plan, Skipped);
          NameOlderForm(Opts, Plan, pOut);
          ReportPlan(Opts, Plan, Skipped, pOut);
        end;
        Result:= ExitCodeOf(pOptions, Skipped);

      finally
        Conn.Free;
      end;
      { the setting is written once the read-only connection is closed (SQLite refuses a second writer while it is open) }
      if SaveAfter then
        SaveSettings(pOptions, Binds, pOut);
    except
      on E: ERepoError do
        pOut.Add(Format('repo %s: %s', [pOptions.Sub, E.Message]));
      on E: EOrmGenError do
        pOut.Add(Format('repo %s: %s', [pOptions.Sub, E.Message]));
    end;
  finally
    Skipped.Free;
  end;
end;
end.
