unit DLT.T4ds7.Read168Proj2Package;

/// <summary>Twin of run_v168_READ168_proj2_package.ps1: unit-used-by-no-unit treats a .dpk contains listing (unit_uses rows of section package) like the .dpr listing: a LISTING, not a use, so a unit listed by P.dpr and Pk.dpk and named by nobody is reported, a unit the program body calls is not.</summary>
/// <remarks>All 4 checks (1:1). Fixture tests\fixtures\v168\gh28dpk indexed into a scratch DB; lint-all findings read from stdout. Spawned engine. Category t4ds7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v168_READ168_proj2_package.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds7')]
  TDLT4ds7Read168Proj2PackageTest = class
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
    procedure T1Read168Proj2PackageCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.TwinKit,
  DLT.T3s1.Common,
  System.RegularExpressions;

procedure TDLT4ds7Read168Proj2PackageTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds7proj2pk');
  try
    Fx.CopyFixture('tests\fixtures\v168\gh28dpk', 'fx');
    var Db: string:= Fx.P('fx.sqlite');
    var Ix: string:= TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]).Both;
    FRec.Add('index built', TFile.Exists(Db), Ix);
    var Pk: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT COUNT(*) AS n FROM unit_uses WHERE section = ''package''');
    FRec.Add('P2 the index holds the .dpk contains rows (section package)', StrToIntDef(Pk.Cell(0, 'n'), -1) = 2, 'rows=' + Pk.Cell(0, 'n'));
    var Msgs: string:= '';
    var NB, NA: Integer;
    NB:= 0;
    NA:= 0;
    for var F: TTwinFind in TT3.Finds(Fx, ['lint-all', '--db', Db]) do
      if F.Rule = 'unit-used-by-no-unit' then
      begin
        Msgs:= Msgs + (if Msgs = '' then '' else ' | ') + F.Msg;
        if TRegEx.IsMatch(F.Msg, 'Unit "B" is listed only by P\.dpr') then
          Inc(NB);
        if F.Msg.Contains('"A"') then
          Inc(NA);
      end;
    FRec.Add('X1 B (listed by P.dpr and Pk.dpk, named by nobody) is reported "listed only by P.dpr"', NB = 1, Msgs);
    FRec.Add('P1 A (called by the program body) is not reported', NA = 0, Msgs);
  finally
    Fx.Free;
  end;
end;


procedure TDLT4ds7Read168Proj2PackageTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds7Read168Proj2PackageTest.T1Read168Proj2PackageCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Read168Proj2PackageCheck', [
    'index built',
    'P2 the index holds the .dpk contains rows (section package)',
    'X1 B (listed by P.dpr and Pk.dpk, named by nobody) is reported "listed only by P.dpr"',
    'P1 A (called by the program body) is not reported']);
  TDUnitX.RegisterTestFixture(TDLT4ds7Read168Proj2PackageTest);

end.