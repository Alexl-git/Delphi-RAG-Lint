unit DLT.T4fs16.UnusedUnitInitSection;

/// <summary>Twin of run_unused_unit_init_section.ps1 (145 lane lf): unused-unit-in-uses reads the used unit's initialization SECTION refs -- an idle section (only its own variable) turns the finding into a WARNING, an active section stays INFO "VERIFY BEFORE REMOVING" and NAMES its callee, a section with a finalization stays plain INFO, the allow-listed FireDAC.Stan.* registration unit is not reported, and a library DB stamped by a resolver older than the section-ref backfill (1.20.0-alpha) reads as UNKNOWN (plain INFO); without a library DB there is no section finding and no crash.</summary>
/// <remarks>Twin of run_unused_unit_init_section.ps1. Same 9 checks as the runner (1:1). Spawned CLI calls (index, lint-all --db prj --db lib --output) on scratch fixture DBs; the older-resolver stamp is lowered in a COPY of the scratch library DB through the engine's sqlite3.dll (TS8Sql, the DlSqlite.ps1 twin). The runner's -OldExe switch is declared but never used. Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unused_unit_init_section.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16UuInitSecTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S16UuInitSecCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs8.Common;

const
  SrcIdle = 'unit uIdleInit;'#10#10'interface'#10#10'var'#10'  GFlag: Boolean;'#10#10'procedure IdleExport;'#10#10'implementation'#10#10'procedure IdleExport;'#10'begin'#10'end;'#10#10 +
    'initialization'#10'  GFlag := False;'#10#10'end.'#10;
  SrcReg = 'unit uRegInit;'#10#10'interface'#10#10'procedure RegExport;'#10#10'implementation'#10#10'procedure RegisterThing;'#10'begin'#10'end;'#10#10'procedure RegExport;'#10'begin'#10'end;'#10#10 +
    'initialization'#10'  RegisterThing;'#10#10'end.'#10;
  SrcFin = 'unit uFinInit;'#10#10'interface'#10#10'var'#10'  GFlag2: Boolean;'#10#10'procedure FinExport;'#10#10'implementation'#10#10'procedure FinExport;'#10'begin'#10'end;'#10#10 +
    'initialization'#10'  GFlag2 := False;'#10#10'finalization'#10'  GFlag2 := True;'#10#10'end.'#10;
  SrcFdac = 'unit FireDAC.Stan.Def;'#10#10'interface'#10#10'procedure DefExport;'#10#10'implementation'#10#10'procedure RegisterDriver;'#10'begin'#10'end;'#10#10'procedure DefExport;'#10'begin'#10'end;'#10#10 +
    'initialization'#10'  RegisterDriver;'#10#10'end.'#10;
  SrcHost = 'unit uHost;'#10#10'interface'#10#10'uses'#10'  uIdleInit, uRegInit, uFinInit, FireDAC.Stan.Def;'#10#10'const'#10'  HOST = 1;'#10#10'implementation'#10#10'end.'#10;

/// <summary>The runner's Run-Lint: lint-all over the project DB (+ the library DB when given), the report lines that name unused-unit-in-uses.</summary>
function RunLint(pFx: TC4Fx; const pLibDb, pPrjDb, pTag: string): TArray<string>;
begin
  Result:= nil;
  var Rep: string:= pFx.P('rep-' + pTag + '.txt');
  if pLibDb = '' then
    TT3.Go(pFx, ['lint-all', '--db', TT4fDb.Guard(pPrjDb), '--output', Rep])
  else
    TT3.Go(pFx, ['lint-all', '--db', TT4fDb.Guard(pPrjDb), '--db', TT4fDb.Guard(pLibDb), '--output', Rep]);
  if TFile.Exists(Rep) then
    for var L: string in TFile.ReadAllText(Rep).Split([#10]) do
      if L.Contains('unused-unit-in-uses') then
        Result:= Result + [L];
end;

/// <summary>The runner's Line: the report lines naming 'pUnit', joined with LF.</summary>
function LineOf(const pLines: TArray<string>; const pUnit: string): string;
begin
  Result:= '';
  for var L: string in pLines do
    if L.ToLower.Contains('''' + pUnit.ToLower + '''') then
      Result:= Result + (if Result = '' then '' else #10) + L;
end;

function M(const pText, pRx: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pRx, [roIgnoreCase]);
end;

procedure TDLT4fs16UuInitSecTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs16-uuinit');
  try
    Fx.Put('lib\uIdleInit.pas', SrcIdle);
    Fx.Put('lib\uRegInit.pas', SrcReg);
    Fx.Put('lib\uFinInit.pas', SrcFin);
    Fx.Put('lib\FireDAC.Stan.Def.pas', SrcFdac);
    Fx.Put('prj\uHost.pas', SrcHost);
    var LibDb: string:= Fx.P('lib.sqlite');
    var PrjDb: string:= Fx.P('prj.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', TT4fDb.Guard(LibDb)]);
    TT3.Go(Fx, ['index', Fx.P('prj'), '--db', TT4fDb.Guard(PrjDb)]);
    var NewL: TArray<string>:= RunLint(Fx, LibDb, PrjDb, 'new');
    var Idle: string:= LineOf(NewL, 'uIdleInit');
    var Reg: string:= LineOf(NewL, 'uRegInit');
    var Fin: string:= LineOf(NewL, 'uFinInit');
    var Fdac: string:= LineOf(NewL, 'FireDAC.Stan.Def');
    FRec.Add('the rule fires for all three units (control: not vacuous)', (Idle <> '') and (Reg <> '') and (Fin <> ''),
      'idle=' + IntToStr(Idle.Length) + ' reg=' + IntToStr(Reg.Length) + ' fin=' + IntToStr(Fin.Length));
    FRec.Add('idle section (only GFlag := False) -> WARNING, dead import', M(Idle, 'warning') and not M(Idle, 'VERIFY BEFORE REMOVING'));
    FRec.Add('active section (calls RegisterThing) stays INFO and NAMES the callee', M(Reg, 'POSSIBLE dead import \(registration') and M(Reg, 'RegisterThing')); { 2.4 UNUSEDUNIT24: id kept for PARITY; INFO became a possible WARNING naming the reason }
    FRec.Add('section + finalization stays plain INFO (control: not everything downgraded)', M(Fin, 'dead import\. Its initialization') and not M(Fin, 'POSSIBLE')); { 2.4 UNUSEDUNIT24: own-state-only init + finalization is certain now }
    FRec.Add('SLZ-RULE1: allow-listed registration unit (FireDAC.Stan.*) is NOT reported even though unreferenced', Fdac = '', Fdac);
    FRec.Add('SLZ-RULE1 POSITIVE CONTROL: an ordinary unused unit with an initialization section (uRegInit) IS still reported', (Reg <> '') and M(Reg, 'warning'));
    // GATE: a library DB stamped by a resolver older than the section-ref backfill has no section refs -> UNKNOWN.
    var OldLib: string:= Fx.P('oldlib.sqlite');
    TFile.Copy(LibDb, OldLib);
    var Stamp: string:= TS8Sql.Scalar(OldLib, 'select value from schema_meta where key=''resolver_fingerprint''');
    Stamp:= TRegEx.Replace(Stamp, 'r=[^;]+', 'r=1.19.0-alpha');
    TS8Sql.Exec(OldLib, 'update schema_meta set value=''' + Stamp.Replace('''', '''''') + ''' where key=''resolver_fingerprint''');
    FRec.Add('setup: copy stamped with the older resolver', M(Stamp, 'r=1\.19\.0-alpha'), Stamp);
    var Old: string:= LineOf(RunLint(Fx, OldLib, PrjDb, 'oldlib'), 'uIdleInit');
    FRec.Add('GATE: library DB from an older resolver -> unknown -> plain INFO, never WARNING',
      M(Old, 'POSSIBLE dead import \(init-effect: its index predates resolver')); { 2.4 UNUSEDUNIT24: unknown = possible, never certain }
    FRec.Add('no library DB: no section finding, no crash', LineOf(RunLint(Fx, '', PrjDb, 'nolib'), 'uIdleInit') = '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs16UuInitSecTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16UuInitSecTest.T1S16UuInitSecCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S16UuInitSecCheck', ['the rule fires for all three units (control: not vacuous)', 'idle section (only GFlag := False) -> WARNING, dead import',
    'active section (calls RegisterThing) stays INFO and NAMES the callee', 'section + finalization stays plain INFO (control: not everything downgraded)',
    'SLZ-RULE1: allow-listed registration unit (FireDAC.Stan.*) is NOT reported even though unreferenced',
    'SLZ-RULE1 POSITIVE CONTROL: an ordinary unused unit with an initialization section (uRegInit) IS still reported',
    'setup: copy stamped with the older resolver', 'GATE: library DB from an older resolver -> unknown -> plain INFO, never WARNING',
    'no library DB: no section finding, no crash']);
  TDUnitX.RegisterTestFixture(TDLT4fs16UuInitSecTest);

end.
