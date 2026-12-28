unit DLT.T4fs14.InitDependencyFacts;

/// <summary>Twin of run_init_dependency_facts.ps1 (1.52.1 INITDEP): the calls pass writes init_deps rows (registrant unit to the unit its initialization reaches, through same-file routines, '?' for an unbound ref) and stamps schema_meta init_deps_format = 1; unused-unit-in-uses uses those facts (A4-A7), with positive controls for a fact-driven WARNING, the allow-list override and the unstamped fallback.</summary>
/// <remarks>Twin of run_init_dependency_facts.ps1. 11 checks, label for label. The runner's DlSqlite DELETE on a copy of the library DB is TT4.Exec (the engine's own sqlite3.dll) on a scratch copy. Case-insensitive matching as PowerShell -match. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_init_dependency_facts.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14InitDependencyFactsTest = class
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
    procedure T1InitDependencyFactsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4ds1.Common,
  DLT.T4fs14.Common;


{ One library unit as Lib-Unit of the runner. }
procedure LibUnit(pFx: TC4Fx; const pName, pUses, pImpl, pInit: string);
begin
  var U: string:= (if pUses <> '' then 'uses'#10'  ' + pUses + ';'#10 else '');
  var I: string:= (if pInit <> '' then 'initialization'#10'  ' + pInit + #10 else '');
  pFx.Put('lib\' + pName + '.pas', 'unit ' + pName + ';'#10#10'interface'#10#10 + U + #10'procedure ' + pName + 'Export;'#10#10'implementation'#10#10 +
    'procedure ' + pName + 'Export;'#10'begin'#10'end;'#10#10 + pImpl + #10 + I + #10'end.'#10);
end;

{ The unused-unit-in-uses lines of a lint-all report (Run-Lint). }
function RunLint(pFx: TC4Fx; const pLibDb, pPrjDb, pTag: string): TArray<string>;
begin
  var Rep: string:= pFx.P('rep-' + pTag + '.txt');
  TT3.Go(pFx, ['lint-all', '--db', pPrjDb, '--db', pLibDb, '--output', Rep]);
  var O: string:= (if TFile.Exists(Rep) then TFile.ReadAllText(Rep) else '');
  Result:= nil;
  for var L: string in O.Split([#10]) do
    if TT14.Rx(L, 'unused-unit-in-uses') then Result:= Result + [L];
end;

{ The lines naming one unit, joined with LF (Line of the runner). }
function LineOf(const pLines: TArray<string>; const pUnit: string): string;
begin
  Result:= '';
  for var L: string in pLines do
    if TT14.Rx(L, '''' + pUnit + '''') then Result:= (if Result = '' then L else Result + #10 + L);
end;

procedure TDLT4fs14InitDependencyFactsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-initdep');
  try
    LibUnit(Fx, 'uRegistry', '', '', '');
    LibUnit(Fx, 'uLonely', '', '', '');
    LibUnit(Fx, 'uLonely2', '', '', '');
    LibUnit(Fx, 'uLonely3', '', '', '');
    LibUnit(Fx, 'uReg', 'uRegistry', 'procedure RegisterAll;'#10'begin'#10'  uRegistryExport;'#10'end;'#10, 'RegisterAll;');
    LibUnit(Fx, 'uOrphanReg', 'uLonely', '', 'uLonelyExport;');
    LibUnit(Fx, 'dxSkinFakeReg', 'uLonely2', '', 'uLonely2Export;');
    LibUnit(Fx, 'uIncomplete', 'uLonely3', '', 'uLonely3Export;'#10'  SomethingNobodyDeclares;');
    Fx.Put('prj\uConsumer.pas', 'unit uConsumer;'#10#10'interface'#10#10'uses'#10'  uRegistry;'#10#10'procedure Go;'#10#10'implementation'#10#10'procedure Go;'#10'begin'#10'  uRegistryExport;'#10'end;'#10#10'end.'#10);
    Fx.Put('prj\uHost.pas', 'unit uHost;'#10#10'interface'#10#10'uses'#10'  uReg, uOrphanReg, dxSkinFakeReg, uIncomplete;'#10#10'var'#10'  Started: Boolean;'#10#10'procedure Start;'#10#10'implementation'#10#10'procedure Start;'#10'begin'#10'  Started:= True;'#10'end;'#10#10'end.'#10);
    var Lib: string:= Fx.P('lib');
    var Prj: string:= Fx.P('prj');
    var LibDb: string:= Fx.P('lib.sqlite');
    var PrjDb: string:= Fx.P('prj.sqlite');
    TT14.Idx(Fx, Lib, LibDb, []);
    TT14.Idx(Fx, Prj, PrjDb, []);

    var Stamp: string:= TT14.Sql(Fx, LibDb, 'SELECT value FROM schema_meta WHERE key = ''init_deps_format''');
    FRec.Add('A1 stamp init_deps_format = 1', TT14.Rx(Stamp, '"1"'), Stamp.Replace(#13#10, ' ').Replace(#10, ' '));
    var Rows: string:= TT14.Sql(Fx, LibDb, 'SELECT u.name || ''>'' || d.target_unit FROM init_deps d JOIN symbols u ON u.id = d.unit_symbol_id ORDER BY 1');
    FRec.Add('A1 uOrphanReg > uLonely', TT14.Rx(Rows, 'uOrphanReg>uLonely'), Rows.Replace(#10, ' '));
    FRec.Add('A2 uReg > uRegistry (through RegisterAll)', TT14.Rx(Rows, 'uReg>uRegistry'));
    FRec.Add('A3 uIncomplete carries the ? row', TT14.Rx(Rows, 'uIncomplete>\?'));
    FRec.Add('A3 control: uReg has no ? row (own routine is followed, not unknown)', not TT14.Rx(Rows, 'uReg>\?'));

    var New_: TArray<string>:= RunLint(Fx, LibDb, PrjDb, 'new');
    var Reg: string:= LineOf(New_, 'uReg');
    var Orph: string:= LineOf(New_, 'uOrphanReg');
    var Skin: string:= LineOf(New_, 'dxSkinFakeReg');
    var Inc: string:= LineOf(New_, 'uIncomplete');
    { 2.4 UNUSEDUNIT24 (O-FP4): ids A4 / A6 / A7 kept for PARITY. A live registration no longer hides the finding: uReg is
      linked only through this entry, so it is a POSSIBLE warning naming the registration; the old INFO is a possible warning. }
    FRec.Add('A4 uReg: registry reached by uConsumer -> no finding', TT14.Rx(Reg, 'POSSIBLE dead import \(registration: RegisterAll'), Reg);
    FRec.Add('A5 POSITIVE CONTROL uOrphanReg -> WARNING naming uLonely',
      TT14.Rx(Orph, 'warning') and TT14.Rx(Orph, 'uLonely') and TT14.Rx(Orph, 'init-dependency facts'), Orph);
    FRec.Add('A5 POSITIVE CONTROL facts win over the allow-list: dxSkinFakeReg -> WARNING',
      TT14.Rx(Skin, 'warning') and TT14.Rx(Skin, 'uLonely2'), Skin);
    FRec.Add('A6 uIncomplete: incomplete facts -> fallback (old INFO, not the facts message)',
      TT14.Rx(Inc, 'POSSIBLE dead import') and not TT14.Rx(Inc, 'init-dependency facts'), Inc);

    // A7: a library DB without the stamp behaves exactly as before
    var OldLib: string:= Fx.P('oldlib.sqlite');
    TFile.Copy(LibDb, OldLib);
    TT4.Exec(OldLib, 'DELETE FROM schema_meta WHERE key = ''init_deps_format''');
    var Old: TArray<string>:= RunLint(Fx, OldLib, PrjDb, 'old');
    var OReg: string:= LineOf(Old, 'uReg');
    var OSkin: string:= LineOf(Old, 'dxSkinFakeReg');
    FRec.Add('A7 POSITIVE CONTROL unstamped: uReg back to the old INFO finding',
      TT14.Rx(OReg, 'POSSIBLE dead import') and not TT14.Rx(OReg, 'init-dependency facts'), OReg);
    FRec.Add('A7 unstamped: dxSkinFakeReg skipped by the allow-list again', OSkin = '', OSkin);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs14InitDependencyFactsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14InitDependencyFactsTest.T1InitDependencyFactsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1InitDependencyFactsCheck', ['A1 stamp init_deps_format = 1', 'A1 uOrphanReg > uLonely', 'A2 uReg > uRegistry (through RegisterAll)',
    'A3 uIncomplete carries the ? row', 'A3 control: uReg has no ? row (own routine is followed, not unknown)', 'A4 uReg: registry reached by uConsumer -> no finding',
    'A5 POSITIVE CONTROL uOrphanReg -> WARNING naming uLonely', 'A5 POSITIVE CONTROL facts win over the allow-list: dxSkinFakeReg -> WARNING',
    'A6 uIncomplete: incomplete facts -> fallback (old INFO, not the facts message)', 'A7 POSITIVE CONTROL unstamped: uReg back to the old INFO finding',
    'A7 unstamped: dxSkinFakeReg skipped by the allow-list again']);
  TDUnitX.RegisterTestFixture(TDLT4fs14InitDependencyFactsTest);

end.
