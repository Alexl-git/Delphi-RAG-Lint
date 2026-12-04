unit DLT.T2f1.IndexContentHashSkip;

/// <summary>An incremental index skips a file whose sha256 matches the stored one even when its mtime changed, refreshes the stored
/// mtime so the next run takes the cheap path, and still re-parses a real content change (positive control).</summary>
/// <remarks>Twin of tests\autotest\run_index_content_hash_skip.ps1 (4 checks -> 4 tests, same expectations). The runs happen once,
/// in the fixture set-up; category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_content_hash_skip.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexContentHashSkipTest = class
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
    procedure F1ContentHashCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2f1.Common;

const
  HOURS_BACK_ONE = 5;
  HOURS_BACK_TWO = 6;
  HOURS_PER_DAY = 24;

procedure TDLT2f1IndexContentHashSkipTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1hashskip');
  try
    Fx.Put('src\uOne.pas', TT2f.TinyUnit('uOne'));
    Fx.Put('src\uTwo.pas', TT2f.TinyUnit('uTwo'));
    var R1: string:= Fx.Index(Fx.P('src'), Fx.P('h.sqlite')).Out;
    FRec.Add('C1', TT2f.Attempted(R1) = 2, R1);
    TFile.SetLastWriteTime(Fx.P('src\uOne.pas'), Now - HOURS_BACK_ONE / HOURS_PER_DAY);
    TFile.SetLastWriteTime(Fx.P('src\uTwo.pas'), Now - HOURS_BACK_TWO / HOURS_PER_DAY);
    var R2: string:= Fx.Index(Fx.P('src'), Fx.P('h.sqlite')).Out;
    FRec.Add('C2', (TT2f.Attempted(R2) = 0) and (TT2f.UpToDate(R2) = 2), R2);
    var R3: string:= Fx.Index(Fx.P('src'), Fx.P('h.sqlite')).Out;
    FRec.Add('C3', (TT2f.Attempted(R3) = 0) and (TT2f.UpToDate(R3) = 2), R3);
    Fx.Put('src\uOne.pas', 'unit uOne;'#10#10'interface'#10#10'procedure DouOne;'#10'procedure Extra;'#10#10'implementation'#10#10 +
      'procedure DouOne;'#10'begin'#10'end;'#10#10'procedure Extra;'#10'begin'#10'end;'#10#10'end.'#10);
    var R4: string:= Fx.Index(Fx.P('src'), Fx.P('h.sqlite')).Out;
    FRec.Add('C4', TT2f.Attempted(R4) = 1, R4);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexContentHashSkipTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexContentHashSkipTest.F1ContentHashCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1ContentHashCheck', ['C1', 'C2', 'C3', 'C4']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexContentHashSkipTest);

end.
