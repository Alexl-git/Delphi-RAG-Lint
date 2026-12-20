unit DLT.T4ds6.V152Docpol;

/// <summary>Twin of run_v152_DOCPOL.ps1: missing-doc documents ALL real code (a DFM-bound handler WITH code was a finding until 1.69; the owner ruling of 2026-12-14 exempts every published event handler, so m1 now asserts silence; an empty bound handler is not a finding), doc-placeholder fires on a "Summary here" summary, doc-malformed-summary is OFF by default and fires on a declaration-shaped summary once enabled.</summary>
/// <remarks>All 8 checks (1:1). Fixtures tests\lint\missing-doc-bound-handler.pas/.dfm and tests\lint\doc-placeholder.pas copied to a scratch folder, indexed into a scratch DB; `lint-all --db --json` with and without an enabling config, stdout only. Spawned engine. Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_DOCPOL.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6V152DocpolTest = class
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
    procedure T1V152DocpolCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds6.Common;

/// <summary>Whether a finding list holds one rule at one line of one file.</summary>
function HasAt(const pAll: TArray<TTwinFind>; const pRule, pFile: string; pLine: Integer): Boolean;
begin
  Result:= False;
  for var F: TTwinFind in pAll do
    if (F.Rule = pRule) and SameText(F.FileName, pFile) and (F.Line = pLine) then
      Exit(True);
end;

procedure TDLT4ds6V152DocpolTest.SetupFixture;
const
  CHandler = 'missing-doc-bound-handler.pas';
  CPlace = 'doc-placeholder.pas';
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6docpol');
  try
    for var N: string in ['missing-doc-bound-handler.pas', 'missing-doc-bound-handler.dfm', 'doc-placeholder.pas'] do
      TFile.Copy(TDLPaths.Repo('tests\lint\' + N), Fx.P(N), True);
    var Cfg: string:= Fx.P('on.json');
    Fx.Put('on.json', '{ "enabled": ["missing-doc", "doc-malformed-summary"] }');
    TT46.IxMust(Fx, Fx.Work, Fx.P('docpol.sqlite'));
    var On: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Fx.P('docpol.sqlite'), '--config', Cfg]);
    var Off: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Fx.P('docpol.sqlite')]);
    var Hnd: string:= Fx.Text(CHandler);
    var Plc: string:= Fx.Text(CPlace);
    var B1: Integer:= TT3.LineOfText(Hnd, 'procedure Button1Click');
    var B2: Integer:= TT3.LineOfText(Hnd, 'procedure Button2Click');
    var Pl: Integer:= TT3.LineOfText(Hnd, 'procedure Plain;');
    FRec.Add('m1 bound handler with code in a published section: silent (1.69 FPORM-B owner ruling)', not HasAt(On, 'missing-doc', CHandler, B1), 'fired');
    FRec.Add('m2 empty bound handler: silent', not HasAt(On, 'missing-doc', CHandler, B2), 'fired');
    FRec.Add('m3 control: unbound undocumented method fires', HasAt(On, 'missing-doc', CHandler, Pl), 'silent');
    var Ph: Integer:= TT3.LineOfText(Plc, 'procedure Placeholder;');
    var Rl: Integer:= TT3.LineOfText(Plc, 'procedure Real;');
    var Mf: Integer:= TT3.LineOfText(Plc, 'procedure Malformed;');
    FRec.Add('p1 doc-placeholder fires on "Summary here ..."', HasAt(Off, 'doc-placeholder', CPlace, Ph), 'silent');
    FRec.Add('p2 real summary silent for both rules', not HasAt(On, 'doc-placeholder', CPlace, Rl) and not HasAt(On, 'doc-malformed-summary', CPlace, Rl), 'fired');
    FRec.Add('p3 doc-malformed-summary OFF by default', Length(TT3.LinesOf(Off, 'doc-malformed-summary')) = 0, 'fired by default');
    FRec.Add('p4 doc-malformed-summary fires once enabled', HasAt(On, 'doc-malformed-summary', CPlace, Mf), 'silent');
    FRec.Add('p5 placeholder is not reported as malformed', not HasAt(On, 'doc-malformed-summary', CPlace, Ph), 'reported');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds6V152DocpolTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6V152DocpolTest.T1V152DocpolCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: doc-placeholder
// positive-control: doc-malformed-summary

initialization
  TC4Registry.Add('T1V152DocpolCheck', ['m1 bound handler with code in a published section: silent (1.69 FPORM-B owner ruling)',
    'm2 empty bound handler: silent',
    'm3 control: unbound undocumented method fires',
    'p1 doc-placeholder fires on "Summary here ..."',
    'p2 real summary silent for both rules',
    'p3 doc-malformed-summary OFF by default',
    'p4 doc-malformed-summary fires once enabled',
    'p5 placeholder is not reported as malformed']);
  TDUnitX.RegisterTestFixture(TDLT4ds6V152DocpolTest);

end.
