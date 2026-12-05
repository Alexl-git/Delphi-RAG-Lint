unit DLT.D2b3.GluedSummaryOwner;

/// <summary>A /// block glued onto the end of the previous declaration's line belongs to the NEXT declaration (run_doc_glued_summary_owner.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_glued_summary_owner.ps1 (7 tests, same expectations). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The ## Doc section of a context bundle for glued doc blocks.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3GluedSummaryOwnerTest = class
  strict private
    FWork: string;
    FIdxOk: Boolean;
    FAlpha: string;
    FBeta: string;
    FGamma: string;
    FKTwo: string;
    function DocOf(const pQName: string): string;
  public
    /// <summary>Stages the fixture and reads each bundle once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure FixtureIndexBuilt;
    /// <summary>T1 Alpha keeps its OWN doc.</summary>
    [Test] procedure AlphaKeepsOwnDoc;
    /// <summary>T2 Beta gets the glued block.</summary>
    [Test] procedure BetaGetsGluedBlock;
    /// <summary>T3 Beta does NOT carry Alpha's summary.</summary>
    [Test] procedure BetaNotAlphaSummary;
    /// <summary>C1 CONTROL Gamma keeps its doc.</summary>
    [Test] procedure GammaKeepsDoc;
    /// <summary>C3 CONTROL a trailing one-line doc column does not shift.</summary>
    [Test] procedure ConstColumnDoesNotShift;
    /// <summary>C2 CONTROL an invented summary is absent.</summary>
    [Test] procedure InventedSummaryAbsent;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Doc1.Util,
  DLT.Engine,
  DLT.WorkDir;

const
  CFixture = '''
unit uGlue;

interface

type
  TStore = class
  public
    /// <summary>AlphaOwnDoc text.</summary>
    procedure Alpha;      /// <summary>BetaOwnDoc text,
    /// continued here.</summary>
    /// <param name="X">The x.</param>
    procedure Beta(X: Integer);
    /// <summary>GammaOwnDoc text.</summary>
    procedure Gamma;
  end;

const
  K_ONE = 1; /// <summary>KOneDoc text.</summary>
  K_TWO = 2; /// <summary>KTwoDoc text.</summary>

implementation

procedure TStore.Alpha;
begin
end;

procedure TStore.Beta(X: Integer);
begin
end;

procedure TStore.Gamma;
begin
end;

end.
''';

function TDLD2b3GluedSummaryOwnerTest.DocOf(const pQName: string): string;
begin
  var Raw: string:= TDLEngine.Run(['context', '--task', 'modify ' + pQName, '--db', FWork + '\fx.sqlite', '--format', 'markdown'], FWork).StdOut;
  Raw:= Raw.Replace(#13, '');
  var M: TMatch:= TRegEx.Match(Raw, '(?s)## Doc\n(.*?)(\n## |\z)');
  Result:= if M.Success then M.Groups[1].Value.Replace(#10, ' / ') else '';
end;

procedure TDLD2b3GluedSummaryOwnerTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD1.NewWork('d2b3glue', Src);
  TD1.Put(Src + '\uGlue.pas', CFixture);
  FIdxOk:= TD1.Idx(Src, FWork + '\fx.sqlite', FWork) = 0;
  FAlpha:= DocOf('uGlue.TStore.Alpha');
  FBeta:= DocOf('uGlue.TStore.Beta');
  FGamma:= DocOf('uGlue.TStore.Gamma');
  FKTwo:= DocOf('uGlue.K_TWO');
end;

procedure TDLD2b3GluedSummaryOwnerTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3GluedSummaryOwnerTest.FixtureIndexBuilt;
begin
  Assert.IsTrue(FIdxOk, 'index failed');
end;

procedure TDLD2b3GluedSummaryOwnerTest.AlphaKeepsOwnDoc;
begin
  Assert.IsTrue(TD1.M(FAlpha, 'AlphaOwnDoc'), FAlpha);
end;

procedure TDLD2b3GluedSummaryOwnerTest.BetaGetsGluedBlock;
begin
  Assert.IsTrue(TD1.M(FBeta, 'BetaOwnDoc'), FBeta);
end;

procedure TDLD2b3GluedSummaryOwnerTest.BetaNotAlphaSummary;
begin
  Assert.IsFalse(TD1.M(FBeta, 'AlphaOwnDoc'), FBeta);
end;

procedure TDLD2b3GluedSummaryOwnerTest.GammaKeepsDoc;
begin
  Assert.IsTrue(TD1.M(FGamma, 'GammaOwnDoc'), FGamma);
end;

procedure TDLD2b3GluedSummaryOwnerTest.ConstColumnDoesNotShift;
begin
  Assert.IsFalse(TD1.M(FKTwo, 'KOneDoc'), FKTwo);
end;

procedure TDLD2b3GluedSummaryOwnerTest.InventedSummaryAbsent;
begin
  Assert.IsFalse(TD1.M(FBeta, 'ZzNotADoc'), FBeta);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3GluedSummaryOwnerTest);

end.
