unit DLT.V240ormgen24.Templates;

/// <summary>2.4 lane ORMGEN24: the generated ORM units are lint-clean with every rule on, whatever path made them --
/// `repo gen-orm` (a new unit), or `repo upgrade-orm-headers` + `repo update-orm` with or without --db (a TableTools
/// unit brought to the current form).</summary>
/// <remarks>
/// <para>Fixture (areas\v240ormgen24\fixture): a TableTools-form pair uORMGEN24 / iORMGEN24 (Assign / AssignTo inside
/// `with Source as T do`, the TableTools uses list, a column EXTRA, a hand region DB-RAD 99) and two DDL scripts: one
/// without EXTRA (update-orm refuses regions 1 .. 11 of the u unit: hand code, so the header upgrade alone decides what
/// Assign / AssignTo do) and one with it (every region regenerated). uORMGEN24.upgraded-2.3.txt is the u unit as the
/// 2.3 header upgrader left it: new header, unqualified region 4 / 6 (a self-assignment: Self.fAREA := Self.AREA).</para>
/// <para>Classes: self-assignment after the header upgrade (white box on DRagLint.FieldRepo.OrmHeaders and through the
/// engine), the units a regenerated region needs (uMicStreamFields) without --db, the TableTools units --db still
/// leaves (Spring.Container, Spring.Collections), the generator's own review markers (dated), rtti-unavailable,
/// the design-time package and a TAB in the generated text. doc-placeholder and param-name-prefix were cured in 2.3
/// (UPDATEORM / ORMN15): pinned here, GREEN on the base.</para>
/// <para>Every lint run is `lint-all` with every OFF-by-default rule of `rules --json` enabled, on a scratch index of
/// the scratch folder. Each scratch folder is a TC4Fx deleted in TearDownFixture. Category v240ormgen24.</para>
/// </remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework, DLT.T2c4.Common, DLT.TwinKit;

type
  /// <summary>Raised by the fixture setup when an engine step fails.</summary>
  EOrmGen24Setup = class(Exception);

  /// <summary>Lint-clean generated ORM units (lane ORMGEN24).</summary>
  [TestFixture]
  [Category('v240ormgen24')]
  TDLV240Ormgen24Templates = class
  strict private
    FSetupError: string;
    FPart: TC4Fx;
    FFull: TC4Fx;
    FDb: TC4Fx;
    FGen: TC4Fx;
    FPartUnit: string;
    FFullUnit: string;
    FFullLog: string;
    FPartLog: string;
    FDbLog: string;
    FGenUnit: string;
    FGenDpk: string;
    FDbBefore: TArray<TTwinFind>;
    FDbAfter: TArray<TTwinFind>;
    FGenFinds: TArray<TTwinFind>;
    FHand: TC4Fx;
    FHandFinds: TArray<TTwinFind>;
    procedure RunScenarios;
    { compiles RoundTrip24 over pGenDir with dcc64 and runs it: the program's output, '' + pError when it did not run }
    function RoundTrip(const pGenDir, pTag: string; out pError: string): string;
  public
    /// <summary>Runs the four engine scenarios once (partial repository without --db, full repository without --db,
    /// full repository with --db, gen-orm of a new unit); an error is kept in FSetupError and each test asserts it
    /// is empty first.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;

    { white box: the header upgrader }
    /// <summary>Removing the `with Source as T do` header qualifies region 4: `var LSource: T:= T(Source);` and
    /// `Self.f&lt;C&gt; := LSource.&lt;C&gt;;`, no `f&lt;C&gt; := &lt;C&gt;;` is left.</summary>
    [Test] procedure HeadersQualifyAssignRegion;
    /// <summary>Removing the `with Dest as T do` header qualifies region 6: `var LDest: T:= T(Dest);` and
    /// `LDest.&lt;C&gt; := Self.f&lt;C&gt;;`, no `&lt;C&gt; := f&lt;C&gt;;` is left.</summary>
    [Test] procedure HeadersQualifyAssignToRegion;
    /// <summary>A unit the 2.3 upgrader left with the new header and an unqualified region 4 / 6 is repaired on the
    /// next run (same qualified form).</summary>
    [Test] procedure HeadersRepairTheTwoThreeUpgrade;
    /// <summary>A region 4 line that is not `&lt;ident&gt; := &lt;ident&gt;;` (here `fNAME.Assign(NAME);`) keeps the
    /// with header of that method and is named in the notes; nothing of the method changes.</summary>
    [Test] procedure HeadersKeepWithWhenARegionLineIsNotPlain;
    /// <summary>Control: a u unit gen-orm wrote (current header, qualified regions) is not changed by the upgrader.</summary>
    [Test] procedure ControlGeneratedUnitIsUnchangedByHeaders;

    { through the engine }
    /// <summary>headers + update-orm without --db, update-orm refusing regions 4 / 6 (column EXTRA is not in the
    /// repository): no self-assignment in Assign / AssignTo.</summary>
    [Test] procedure NoSelfAssignAfterTheSequenceWithoutDb;
    /// <summary>Control: the hand region DB-RAD 99 is byte-identical after the sequence.</summary>
    [Test] procedure ControlHandRegionIsPreserved;
    /// <summary>Without --db, regions 10 / 11 that call StreamIn / StreamOut bring uMicStreamFields: the u unit's
    /// uses clause names it, the file is written and the run prints `add to project:` for it.</summary>
    [Test] procedure NoDbRunAddsTheUnitItsRegionsNeed;
    /// <summary>Without --db the run says, once, that uses clauses were not cleaned (no index) and how to do it.</summary>
    [Test] procedure NoDbRunSaysUsesWereNotCleaned;
    /// <summary>With --db (and the platform library), every unit nothing needs is removed (owner Q3: not only the
    /// TableTools ones): no unused-unit-in-uses in the pair (2.3: Spring.Container and Spring.Collections stay).</summary>
    [Test] procedure DbRunLeavesNoUnusedUnit;
    /// <summary>Positive control for DbRunLeavesNoUnusedUnit: the TableTools pair before the sequence has
    /// unused-unit-in-uses findings in the same kind of run.</summary>
    [Test] procedure ControlTableToolsPairHasUnusedUnits;

    { gen-orm }
    /// <summary>Pin (cured in 2.3): a new unit has no doc-placeholder, unused-unit-in-uses or param-name-prefix
    /// finding with every rule on.</summary>
    [Test] procedure GeneratedUnitHasNoTwoThreeClasses;
    /// <summary>Every dl:ok the generator writes carries `REVIEWED yyyy-mm-dd`: no review-marker-reason-unreviewed,
    /// no review-marker-stale, no review-marker-unused on a new unit.</summary>
    [Test] procedure GeneratorMarkersAreDated;
    /// <summary>D4 (owner Q1, 2026-12-22): the TSQLTimeStamp and TBcd columns of a new unit stay PUBLISHED, regions 16 / 17
    /// stream them in DefineProperties, and rtti-unavailable is silent on them WITHOUT a marker (no dl:ok
    /// rtti-unavailable in the unit, no review-marker-unused).</summary>
    [Test] procedure GeneratedUnitHasNoRttiFinding;
    /// <summary>Control for GeneratedUnitHasNoRttiFinding: a hand-written TPersistent with a published TSQLTimeStamp
    /// property and no DefineProperties still gets the rtti-unavailable warning.</summary>
    [Test] procedure ControlRttiFiresWithoutDefineProperties;
    /// <summary>Owner Q1: the record columns (CTIME TSQLTimeStamp, AMOUNT TBcd) of a new unit survive BOTH streamings --
    /// the binary pipe stream (Writer / Reader, regions 10 / 11: StreamOut / StreamIn of uMicStreamFields) and the
    /// TComponent stream (WriteComponent / ReadComponent through DefineProperties, regions 16 / 17). A dcc64 proof: the
    /// generated pair and a round-trip program are compiled against the ORM base units (ORM_BASE_DIR) and run.</summary>
    [Test] procedure RecordColumnsRoundTripBothStreamings;
    /// <summary>Positive control for RecordColumnsRoundTripBothStreamings: with the CTIME line of DefineProperties
    /// removed, the TComponent round trip loses CTIME and the program reports it.</summary>
    [Test] procedure ControlRoundTripFailsWithoutDefineProperties;
    /// <summary>The design-time package gen-orm writes contains uMicStreamFields (no implicit-package-import, W1033).</summary>
    [Test] procedure PackageContainsTheStreamUnit;
    /// <summary>The generated u unit has no TAB character.</summary>
    [Test] procedure GeneratedUnitHasNoTab;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.RegularExpressions,
  System.Win.Registry,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.WorkDir,
  DRagLint.FieldRepo.OrmHeaders;

const
  IDENT = 'ORMGEN24';
  FIXTURE = 'tests\dltester\areas\v240ormgen24\fixture';
  U_FILE = 'uORMGEN24.PAS';
  I_FILE = 'iORMGEN24.PAS';
  UPGRADED_23 = 'uORMGEN24.upgraded-2.3.txt';
  DDL_PART = 'ormgen24.sql';
  DDL_FULL = 'ormgen24-full.sql';
  GEN_DDL = 'CREATE TABLE ORMGENX (' + #13#10 + '  ID INTEGER NOT NULL,' + #13#10 + '  NAME VARCHAR(40),' + #13#10 +
    '  CTIME TIMESTAMP,' + #13#10 + '  AMOUNT NUMERIC(15,2),' + #13#10 + '  NOTES BLOB SUB_TYPE 1,' + #13#10 +
    '  CONSTRAINT PK_ORMGENX PRIMARY KEY (ID)' + #13#10 + ');' + #13#10;
  GEN_UNIT = 'uORMGENX.PAS';
  GEN_DPK = 'dclMicOrm.dpk';
  REPO = 'r.dlrepo';
  ORM_DIR = 'orm';
  MSG_LEN = 600;
  { a self-assignment the header upgrade can leave: region 4 `fX := X;`, region 6 `X := fX;` }
  PAT_SELF_4 = '(?m)^\s*f(\w+)\s*:=\s*\1\s*;';
  PAT_SELF_6 = '(?m)^\s*(\w+)\s*:=\s*f\1\s*;';
  PAT_QUAL_4 = 'Self\.fAREA\s*:=\s*LSource\.AREA\s*;';
  PAT_QUAL_6 = 'LDest\.AREA\s*:=\s*Self\.fAREA\s*;';
  PAT_WITH_SOURCE = 'with\s+Source\s+as\s+TmcORMGEN24\s+do';
  REGION_RX = '\{\$REGION ''DB-RAD %s(?: hash=[0-9a-f]{16})?''\}(.*?)\{\$ENDREGION ''DB-RAD %s''\}';
  HAND_RX = '\{\$REGION ''DB-RAD 99''\}.*?\{\$ENDREGION ''DB-RAD 99''\}';
  { the line the design gives the no --db run (DESIGN.md D2) }
  PAT_NO_DB_NOTE = '(?m)^uses clauses not cleaned: no index \(--db\)';
  RULE_UNUSED_UNIT = 'unused-unit-in-uses';
  RULE_RTTI = 'rtti-unavailable';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win32-D13.sqlite';  // dl:ok hardcoded-absolute-path@3270 -- REVIEWED 2026-12-22 v240 ORMGEN24: the platform library (read only); LIBRARY_ENV overrides it
  LIBRARY_ENV = 'V240ORMGEN24_LIBRARY_DB';
  { the round-trip proof (owner Q1): the installed compiler, the ORM base units the generated pair needs (uMicObjectBase,
    MStreams, uMicBinaryStream, IuMicObject) and the IDE library path for their third-party units }
  DCC = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\dcc64.exe';  // dl:ok hardcoded-absolute-path@203b -- REVIEWED 2026-12-22 v240 ORMGEN24: the installed Delphi compiler, as in DLT.CR.BindNearestDcc; the test fails naming it when absent
  BDS_DIR = 'C:\Program Files (x86)\Embarcadero\Studio\37.0';  // dl:ok hardcoded-absolute-path@d71b -- REVIEWED 2026-12-22 v240 ORMGEN24: expands $(BDS) of the IDE library path
  ORM_BASE_DIR = 'C:\Projects\DB\ORM3\COMMON';  // dl:ok hardcoded-absolute-path@cdd4 -- REVIEWED 2026-12-22 v240 ORMGEN24: the ORM base units, READ only (dcu output goes to a work folder); the test fails naming it when absent
  LIB_KEY = 'Software\Embarcadero\BDS\37.0\Library\Win64';
  ROUND_TRIP_DPR = 'RoundTrip24.dpr.txt';
  DCC_TIMEOUT_MS = 600000;
  RUN_TIMEOUT_MS = 60000;
  PAT_CTIME_DEFINE = '(?m)^[ \t]*pFiler\.DefineBinaryProperty\(''CTIMEData''[^\r\n]*\r?\n';
  { a hand class: published record property, no DefineProperties (the rule must still warn) }
  HAND_UNIT = 'uHandRtti24.pas';
  HAND_TEXT = 'unit uHandRtti24;' + #13#10 + #13#10 + 'interface' + #13#10 + #13#10 + 'uses' + #13#10 +
    '  System.Classes, Data.SqlTimSt;' + #13#10 + #13#10 + 'type' + #13#10 + '  THandRtti24 = class(TPersistent)' + #13#10 +
    '  private' + #13#10 + '    FStamp: TSQLTimeStamp;' + #13#10 + '  published' + #13#10 +
    '    property Stamp: TSQLTimeStamp read FStamp write FStamp;' + #13#10 + '  end;' + #13#10 + #13#10 +
    'implementation' + #13#10 + #13#10 + 'end.' + #13#10;

function RegionBody(const pText, pId: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, Format(REGION_RX, [pId, pId]), [roSingleLine]);
  Result:= if M.Success then M.Groups[1].Value else '';
end;

function HeaderText(const pText: string; pNotes: TStrings = nil): string;
var
  Notes: TStringList;
begin
  Notes:= TStringList.Create;
  try
    Result:= UpgradeOrmHeaderText(pText, IDENT, Notes);
    if Assigned(pNotes) then
    begin
      pNotes.AddStrings(Notes);
    end;
  finally
    Notes.Free;
  end;
end;

function CountRule(const pFinds: TArray<TTwinFind>; const pRule, pFileName: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pFinds do
  begin
    if SameText(F.Rule, pRule) and (pFileName.IsEmpty or SameText(F.FileName, pFileName)) then
    begin
      Inc(Result);
    end;
  end;
end;

function RulesOf(const pFinds: TArray<TTwinFind>): string;
var
  Keys: TStringList;
begin
  Keys:= TStringList.Create;
  try
    for var F: TTwinFind in pFinds do
    begin
      Keys.Add(F.Key);
    end;
    Keys.Delimiter:= ';';
    Keys.StrictDelimiter:= True;
    Result:= Copy(Keys.DelimitedText, 1, MSG_LEN);
  finally
    Keys.Free;
  end;
end;

procedure Check(const pR: TDLProcResult; const pWhat: string; pAllowed: Integer = 0);
begin
  if (pR.ExitCode <> 0) and (Integer(pR.ExitCode) <> pAllowed) then
  begin
    raise EOrmGen24Setup.Create(pWhat + ' exit ' + IntToStr(pR.ExitCode) + ': ' + Copy(pR.Both, 1, MSG_LEN));
  end;
end;

{ the comma list of every rule `rules --json` reports as off by default: "all rules on" }
function OffRules(pFx: TC4Fx): string;
var
  Ids: TStringList;
begin
  var R: TDLProcResult:= TT3.Go(pFx, ['rules', '--json']);
  Check(R, 'rules --json');
  Ids:= TStringList.Create;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    // rules --json is an object whose "rules" member is the array
    for var Item: TJSONValue in (V as TJSONObject).GetValue<TJSONArray>('rules') do
    begin
      if not (Item as TJSONObject).GetValue<Boolean>('default_enabled') then
      begin
        Ids.Add((Item as TJSONObject).GetValue<string>('id'));
      end;
    end;
    if Ids.Count = 0 then
    begin
      raise EOrmGen24Setup.Create('rules --json lists no OFF rule: "all rules on" would be the default set');
    end;
    Ids.Delimiter:= ',';
    Ids.StrictDelimiter:= True;
    Result:= Ids.DelimitedText;
  finally
    V.Free;
    Ids.Free;
  end;
end;

{ a scratch folder with the fixture pair in orm\ and a repository seeded from one DDL script }
function NewFx(const pTag, pDdl: string): TC4Fx;
begin
  Result:= TC4Fx.Create(pTag);
  Result.CopyFixture(FIXTURE);
  TDirectory.CreateDirectory(Result.P(ORM_DIR));
  TFile.Copy(Result.P(U_FILE), TPath.Combine(Result.P(ORM_DIR), U_FILE));
  TFile.Copy(Result.P(I_FILE), TPath.Combine(Result.P(ORM_DIR), I_FILE));
  Check(TT3.Go(Result, ['repo', 'init', '--repo', Result.P(REPO)]), 'repo init');
  Check(TT3.Go(Result, ['repo', 'seed-fb', '--ddl', Result.P(pDdl), '--repo', Result.P(REPO), '--apply']), 'repo seed-fb');
end;

procedure Headers(pFx: TC4Fx);
begin
  Check(TT3.Go(pFx, ['repo', 'upgrade-orm-headers', '--repo', pFx.P(REPO), '--code-dir', pFx.P(ORM_DIR), '--apply',
    '--no-backup', '--no-manifest']), 'upgrade-orm-headers');
end;

{ the platform library (System.*, Spring.*, FireDAC.*): unused-unit-in-uses and update-orm's uses removal decide only
  the units it answers }
function LibraryDb: string;
begin
  Result:= GetEnvironmentVariable(LIBRARY_ENV);
  if Result.IsEmpty then
  begin
    Result:= LIBRARY_DB;
  end;
  if not TFile.Exists(Result) then
  begin
    raise EOrmGen24Setup.Create('no platform library DB at ' + Result + ' (set ' + LIBRARY_ENV + ')');
  end;
end;

{ update-orm over orm\ (no --db unless pDb is given, then with the platform library too); pLog = stdout + stderr }
procedure UpdateOrm(pFx: TC4Fx; const pWhat, pDb: string; pAllowed: Integer; out pLog: string);
begin
  var Args: TArray<string>:= ['repo', 'update-orm', '--repo', pFx.P(REPO), '--code-dir', pFx.P(ORM_DIR), '--apply', '--no-backup',
    '--no-manifest'];
  if not pDb.IsEmpty then
  begin
    Args:= Args + ['--db', pFx.P(pDb), '--library-db', LibraryDb];
  end;
  var R: TDLProcResult:= TT3.Go(pFx, Args);
  Check(R, pWhat, pAllowed);
  pLog:= R.Both;
end;

{ lint-all, every rule on, over a fresh scratch index of orm\ }
function LintAll(pFx: TC4Fx; const pOff, pDb: string): TArray<TTwinFind>;
begin
  Check(TT3.Go(pFx, ['index', pFx.P(ORM_DIR), '--db', pFx.P(pDb)]), 'index ' + pDb);
  Result:= TT3.Finds(pFx, ['lint-all', '--db', pFx.P(pDb), '--library-db', LibraryDb, '--enable', pOff]);
end;

procedure TDLV240Ormgen24Templates.RunScenarios;
begin
  { P: column EXTRA unknown -> update-orm keeps the u unit's regions (exit 4); the header upgrade alone shapes Assign }
  FPart:= NewFx('v240ormgen24p', DDL_PART);
  Headers(FPart);
  UpdateOrm(FPart, 'update-orm (partial)', '', {pAllowed: hand regions kept, 2.6=}4, FPartLog);
  FPartUnit:= FPart.Text(TPath.Combine(ORM_DIR, U_FILE));

  { F: every column known, no --db }
  FFull:= NewFx('v240ormgen24f', DDL_FULL);
  Headers(FFull);
  UpdateOrm(FFull, 'update-orm (full, no --db)', '', 0, FFullLog);
  FFullUnit:= FFull.Text(TPath.Combine(ORM_DIR, U_FILE));

  { D: every column known, --db = an index built before the sequence (as the owner's project DB is) }
  FDb:= NewFx('v240ormgen24d', DDL_FULL);
  var Off: string:= OffRules(FDb);
  FDbBefore:= LintAll(FDb, Off, 'before.sqlite');
  Headers(FDb);
  UpdateOrm(FDb, 'update-orm (--db)', 'before.sqlite', 0, FDbLog);
  FDbAfter:= LintAll(FDb, Off, 'after.sqlite');

  { G: gen-orm of a new unit with record-typed columns }
  FGen:= TC4Fx.Create('v240ormgen24g');
  FGen.CopyFixture(FIXTURE);
  FGen.Put('gen.sql', GEN_DDL);
  TDirectory.CreateDirectory(FGen.P(ORM_DIR));
  Check(TT3.Go(FGen, ['repo', 'init', '--repo', FGen.P(REPO)]), 'repo init (gen)');
  Check(TT3.Go(FGen, ['repo', 'seed-fb', '--ddl', FGen.P('gen.sql'), '--repo', FGen.P(REPO), '--apply']), 'repo seed-fb (gen)');
  Check(TT3.Go(FGen, ['repo', 'gen-orm', '--stream-form', 'both', '--repo', FGen.P(REPO), '--code-dir', FGen.P(ORM_DIR), '--apply', '--no-backup',
    '--no-manifest']), 'gen-orm');
  FGenUnit:= FGen.Text(TPath.Combine(ORM_DIR, GEN_UNIT));
  FGenDpk:= FGen.Text(TPath.Combine(ORM_DIR, GEN_DPK));
  FGenFinds:= LintAll(FGen, Off, 'gen.sqlite');

  { H: a hand class with a published record property and no DefineProperties (control of the rtti-unavailable change) }
  FHand:= TC4Fx.Create('v240ormgen24h');
  TDirectory.CreateDirectory(FHand.P(ORM_DIR));
  FHand.Put(TPath.Combine(ORM_DIR, HAND_UNIT), HAND_TEXT);
  FHandFinds:= LintAll(FHand, Off, 'hand.sqlite');
end;

function LibraryPath: string;
var
  Reg: TRegistry;
begin
  Result:= '';
  Reg:= TRegistry.Create(KEY_READ);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly(LIB_KEY) then
    begin
      Result:= Reg.ReadString('Search Path');
    end;
  finally
    Reg.Free;
  end;
  Result:= Result.Replace('$(BDSLIB)', BDS_DIR + '\lib').Replace('$(BDS)', BDS_DIR).Replace('$(Platform)', 'Win64');
end;

function TDLV240Ormgen24Templates.RoundTrip(const pGenDir, pTag: string; out pError: string): string;
begin
  Result:= '';
  pError:= '';
  if not TFile.Exists(DCC) then
  begin
    pError:= 'no compiler at ' + DCC;
  end
  else if not TFile.Exists(TPath.Combine(ORM_BASE_DIR, 'uMicObjectBase.pas')) then
  begin
    pError:= 'environment: no ORM base units in ' + ORM_BASE_DIR;
  end;
  if not pError.IsEmpty then
  begin
    Exit;
  end;
  var Work: string:= TDLWorkDir.New('ormgen24rt' + pTag);
  try
    var Dpr: string:= TPath.Combine(Work, 'RoundTrip24.dpr');
    TFile.Copy(FGen.P(ROUND_TRIP_DPR), Dpr);
    var Search: string:= pGenDir + ';' + ORM_BASE_DIR + ';' + LibraryPath + ';' + BDS_DIR + '\lib\Win64\release';
    var R: TDLProcResult:= TDLProcess.Run(DCC, ['-Q', '-CC', '-E' + Work, '-NU' + Work,
      '-NSSystem;System.Win;Winapi;Vcl;Data;FireDAC;Xml', '-U' + Search, '-I' + Search, '-R' + BDS_DIR + '\lib\Win64\release',
      Dpr], Work, DCC_TIMEOUT_MS);
    if (R.ExitCode <> 0) or R.TimedOut then
    begin
      pError:= 'dcc64 exit ' + IntToStr(R.ExitCode) + ': ' + Copy(R.Both, Max(1, Length(R.Both) - MSG_LEN), MaxInt);
      Exit;
    end;
    R:= TDLProcess.Run(TPath.Combine(Work, 'RoundTrip24.exe'), [], Work, RUN_TIMEOUT_MS);
    Result:= R.StdOut;
    if R.TimedOut then
    begin
      pError:= 'RoundTrip24 timed out';
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLV240Ormgen24Templates.SetupFixture;
begin
  try
    RunScenarios;
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-22 v240 ORMGEN24: not swallowed: the message is kept in FSetupError and every engine test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV240Ormgen24Templates.TearDownFixture;
begin
  FreeAndNil(FPart);
  FreeAndNil(FFull);
  FreeAndNil(FDb);
  FreeAndNil(FGen);
  FreeAndNil(FHand);
end;

procedure TDLV240Ormgen24Templates.HeadersQualifyAssignRegion;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Body: string:= RegionBody(HeaderText(FPart.Text(U_FILE)), '4');
  Assert.IsFalse(TRegEx.IsMatch(Body, PAT_SELF_4), 'self-assignment left in region 4: ' + Body);
  Assert.IsTrue(TRegEx.IsMatch(Body, 'var\s+LSource: TmcORMGEN24:=\s*TmcORMGEN24\(Source\)\s*;'), 'no LSource: ' + Body);
  Assert.IsTrue(TRegEx.IsMatch(Body, PAT_QUAL_4), 'region 4: ' + Body);
end;

procedure TDLV240Ormgen24Templates.HeadersQualifyAssignToRegion;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Body: string:= RegionBody(HeaderText(FPart.Text(U_FILE)), '6');
  Assert.IsFalse(TRegEx.IsMatch(Body, PAT_SELF_6), 'self-assignment left in region 6: ' + Body);
  Assert.IsTrue(TRegEx.IsMatch(Body, 'var\s+LDest: TmcORMGEN24:=\s*TmcORMGEN24\(Dest\)\s*;'), 'no LDest: ' + Body);
  Assert.IsTrue(TRegEx.IsMatch(Body, PAT_QUAL_6), 'region 6: ' + Body);
end;

procedure TDLV240Ormgen24Templates.HeadersRepairTheTwoThreeUpgrade;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Up: string:= HeaderText(FPart.Text(UPGRADED_23));
  Assert.IsFalse(TRegEx.IsMatch(RegionBody(Up, '4'), PAT_SELF_4), 'region 4 not repaired: ' + RegionBody(Up, '4'));
  Assert.IsFalse(TRegEx.IsMatch(RegionBody(Up, '6'), PAT_SELF_6), 'region 6 not repaired: ' + RegionBody(Up, '6'));
  Assert.IsTrue(TRegEx.IsMatch(RegionBody(Up, '4'), PAT_QUAL_4), 'region 4: ' + RegionBody(Up, '4'));
  Assert.AreEqual(Up, HeaderText(Up), 'a second run changes nothing');
end;

procedure TDLV240Ormgen24Templates.HeadersKeepWithWhenARegionLineIsNotPlain;
var
  Notes: TStringList;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Legacy: string:= FPart.Text(U_FILE);
  var NotPlain: string:= TRegEx.Replace(Legacy, '(\{\$REGION ''DB-RAD 4''\}\r\n)', '$1      fNAME.Assign(NAME);' + #13#10);
  Assert.AreNotEqual(Legacy, NotPlain, 'fixture: the line was not inserted');
  Notes:= TStringList.Create;
  try
    var Up: string:= HeaderText(NotPlain, Notes);
    Assert.IsTrue(TRegEx.IsMatch(Up, PAT_WITH_SOURCE), 'the with header of Assign was removed: ' + Copy(Up, 1, MSG_LEN));
    Assert.AreEqual(RegionBody(NotPlain, '4'), RegionBody(Up, '4'), 'region 4 changed');
    Assert.IsTrue(Notes.Text.Contains('region 4'), 'no note names region 4: ' + Notes.Text);
  finally
    Notes.Free;
  end;
end;

procedure TDLV240Ormgen24Templates.ControlGeneratedUnitIsUnchangedByHeaders;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(FFullUnit, HeaderText(FFullUnit), 'the upgrader changed a current-form unit');
end;

procedure TDLV240Ormgen24Templates.NoSelfAssignAfterTheSequenceWithoutDb;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(FPartLog, 'REFUSED region 4\b'), 'fixture: update-orm did not refuse region 4: ' + Copy(FPartLog, 1, MSG_LEN));
  Assert.IsFalse(TRegEx.IsMatch(RegionBody(FPartUnit, '4'), PAT_SELF_4), 'region 4: ' + RegionBody(FPartUnit, '4'));
  Assert.IsFalse(TRegEx.IsMatch(RegionBody(FPartUnit, '6'), PAT_SELF_6), 'region 6: ' + RegionBody(FPartUnit, '6'));
  Assert.IsTrue(TRegEx.IsMatch(RegionBody(FPartUnit, '4'), PAT_QUAL_4), 'region 4 not qualified: ' + RegionBody(FPartUnit, '4'));
end;

procedure TDLV240Ormgen24Templates.ControlHandRegionIsPreserved;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Before: TMatch:= TRegEx.Match(FPart.Text(U_FILE), HAND_RX, [roSingleLine]);
  Assert.IsTrue(Before.Success, 'fixture: no DB-RAD 99 region');
  Assert.IsTrue(FPartUnit.Contains(Before.Value), 'hand region changed or lost (partial)');
  Assert.IsTrue(FFullUnit.Contains(Before.Value), 'hand region changed or lost (full)');
end;

procedure TDLV240Ormgen24Templates.NoDbRunAddsTheUnitItsRegionsNeed;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(FFullUnit.Contains('StreamIn('), 'fixture: region 11 does not call StreamIn: ' + RegionBody(FFullUnit, '11'));
  Assert.IsTrue(TRegEx.IsMatch(FFullUnit, '(?s)\buses\b[^;]*\buMicStreamFields\b'), 'uMicStreamFields is in no uses clause');
  Assert.IsTrue(TFile.Exists(FFull.P(TPath.Combine(ORM_DIR, 'uMicStreamFields.PAS'))), 'uMicStreamFields.PAS not written');
  Assert.IsTrue(TRegEx.IsMatch(FFullLog, '(?m)^add to project: .*uMicStreamFields\.PAS'), Copy(FFullLog, 1, MSG_LEN));
end;

procedure TDLV240Ormgen24Templates.NoDbRunSaysUsesWereNotCleaned;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(1, TRegEx.Matches(FFullLog, PAT_NO_DB_NOTE).Count, Copy(FFullLog, 1, MSG_LEN));
end;

procedure TDLV240Ormgen24Templates.DbRunLeavesNoUnusedUnit;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(0, CountRule(FDbAfter, RULE_UNUSED_UNIT, U_FILE) + CountRule(FDbAfter, RULE_UNUSED_UNIT, I_FILE),
    RulesOf(FDbAfter) + ' / run: ' + Copy(FDbLog, 1, MSG_LEN));
end;

procedure TDLV240Ormgen24Templates.ControlTableToolsPairHasUnusedUnits;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(CountRule(FDbBefore, RULE_UNUSED_UNIT, U_FILE) > 0, 'the rule did not fire on the TableTools pair: ' +
    RulesOf(FDbBefore));
end;

procedure TDLV240Ormgen24Templates.GeneratedUnitHasNoTwoThreeClasses;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  for var Rule: string in ['doc-placeholder', RULE_UNUSED_UNIT, 'param-name-prefix'] do
  begin
    Assert.AreEqual(0, CountRule(FGenFinds, Rule, ''), Rule + ': ' + RulesOf(FGenFinds));
  end;
  Assert.IsFalse(TRegEx.IsMatch(FGenUnit, PAT_SELF_4), 'self-assignment in a new unit');
end;

procedure TDLV240Ormgen24Templates.GeneratorMarkersAreDated;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  for var Rule: string in ['review-marker-reason-unreviewed', 'review-marker-stale', 'review-marker-unused'] do
  begin
    Assert.AreEqual(0, CountRule(FGenFinds, Rule, ''), Rule + ': ' + RulesOf(FGenFinds));
  end;
  var Dated: TRegEx:= TRegEx.Create('\bREVIEWED\s+\d{4}-\d{2}-\d{2}\b');
  for var M: TMatch in TRegEx.Matches(FGenUnit, '//\s*dl:ok\s[^\r\n]*') do
  begin
    Assert.IsTrue(Dated.IsMatch(M.Value), 'undated generator marker: ' + M.Value);
  end;
end;

procedure TDLV240Ormgen24Templates.GeneratedUnitHasNoRttiFinding;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(FGenUnit.Contains('TSQLTimeStamp') and FGenUnit.Contains('TBCD'), 'fixture: no record-typed column');
  Assert.IsTrue(TRegEx.IsMatch(FGenUnit, '(?s)\bpublished\b.*\bproperty\s+CTIME\s*:\s*TSQLTimeStamp\b'),
    'CTIME is no longer a published TSQLTimeStamp property');
  Assert.IsTrue(FGenUnit.Contains('DefineBinaryProperty(''CTIMEData'''), 'regions 16 / 17 do not stream CTIME');
  Assert.IsFalse(FGenUnit.Contains('dl:ok ' + RULE_RTTI), 'the generator still hides rtti-unavailable with a marker');
  Assert.AreEqual(0, CountRule(FGenFinds, RULE_RTTI, ''), RulesOf(FGenFinds));
  Assert.AreEqual(0, CountRule(FGenFinds, 'review-marker-unused', ''), RulesOf(FGenFinds));
end;

procedure TDLV240Ormgen24Templates.ControlRttiFiresWithoutDefineProperties;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(1, CountRule(FHandFinds, RULE_RTTI, HAND_UNIT), RulesOf(FHandFinds));
end;

procedure TDLV240Ormgen24Templates.RecordColumnsRoundTripBothStreamings;
var
  Error: string;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Output: string:= RoundTrip(FGen.P(ORM_DIR), 'ok', Error);
  Assert.AreEqual('', Error, 'round trip did not run');
  for var What: string in ['binary Writer', 'binary Reader', 'binary CTIME', 'binary AMOUNT', 'component CTIME',
    'component AMOUNT', 'component NAME'] do
  begin
    Assert.IsTrue(Output.Contains('RT24 OK ' + What), What + ': ' + Output);
  end;
  Assert.IsFalse(Output.Contains('RT24 FAIL'), Output);
end;

procedure TDLV240Ormgen24Templates.ControlRoundTripFailsWithoutDefineProperties;
var
  Error: string;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Folder: string:= TDLWorkDir.New('ormgen24nodef');
  try
    for var F: string in TDirectory.GetFiles(FGen.P(ORM_DIR), '*.PAS') do
    begin
      TFile.Copy(F, TPath.Combine(Folder, ExtractFileName(F)));
    end;
    var U: string:= TPath.Combine(Folder, GEN_UNIT);
    var Text: string:= TFile.ReadAllText(U);
    var Cut: string:= TRegEx.Replace(Text, PAT_CTIME_DEFINE, '');
    Assert.AreNotEqual(Text, Cut, 'fixture: no DefineBinaryProperty line for CTIME');
    TFile.WriteAllText(U, Cut, TEncoding.ASCII);
    var Output: string:= RoundTrip(Folder, 'nodef', Error);
    Assert.AreEqual('', Error, 'round trip did not run');
    Assert.IsTrue(Output.Contains('RT24 FAIL component CTIME'), 'the TComponent round trip kept CTIME without ' +
      'DefineProperties: the test cannot fail: ' + Output);
    Assert.IsTrue(Output.Contains('RT24 OK binary CTIME'), Output);
  finally
    TDLWorkDir.Drop(Folder);
  end;
end;

procedure TDLV240Ormgen24Templates.PackageContainsTheStreamUnit;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(FGenDpk, '(?s)\bcontains\b.*\buMicStreamFields\b'), 'dclMicOrm.dpk: ' + Copy(FGenDpk, 1, MSG_LEN));
  Assert.AreEqual(0, CountRule(FGenFinds, 'implicit-package-import', ''), RulesOf(FGenFinds));
end;

procedure TDLV240Ormgen24Templates.GeneratedUnitHasNoTab;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(0, Pos(#9, FGenUnit), 'TAB in ' + GEN_UNIT);
  Assert.AreEqual(0, CountRule(FGenFinds, 'tab-character', ''), RulesOf(FGenFinds));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240Ormgen24Templates);

end.
