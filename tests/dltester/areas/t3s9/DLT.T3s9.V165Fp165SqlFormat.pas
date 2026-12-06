unit DLT.T3s9.V165Fp165SqlFormat;

/// <summary>Twin of run_v165_fp165_sql_format.ps1 (1.65 FP165): sql-injection-concat on a digits-only local (F:= IntToStr(Id)) that the same routine ALSO hands to Format(.., [.., F]): Format takes an array of const, a value and never a var / out binding, so the local stays digits-only. A fixture line ending in // TP must carry the finding, every other line must not; controls: F passed BARE to a var-parameter routine still fires, a parameter splice still fires.</summary>
/// <remarks>1 runner check -> 1 test ("sql-injection-concat fires exactly on the TP lines (Format array arg binds nothing)").  The fixture text is kept beside the twin (areas\t3s9\fixtures\fp165_sql_format.txt, the runner's here-string, byte for byte), written as uSqlFmt.pas into a scratch folder under the run root, and linted by a SPAWNED engine (DLT.T3s1.Common TT3.Finds) with the repo's rules folder (--rules-dir, as the runner's -Rules default). Category t3s9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_fp165_sql_format.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s9')]
  TDLT3s9V165Fp165SqlFormatTest = class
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
    procedure T1SqlFormatCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s9.Common;

const
  RULE_ID = 'sql-injection-concat';
  FIXTURE_NAME = 'fp165_sql_format.txt';
  FILE_NAME = 'uSqlFmt.pas';
  ID_CHECK = 'sql-injection-concat fires exactly on the TP lines (Format array arg binds nothing)';

procedure TDLT3s9V165Fp165SqlFormatTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s9fpsqlfmt');
  try
    var Got, Want: string;
    TT9.TpLines(Fx, FILE_NAME, TT9.Fix(FIXTURE_NAME), RULE_ID, Got, Want);
    FRec.Add(ID_CHECK, Got = Want, 'want [' + Want + '] got [' + Got + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s9V165Fp165SqlFormatTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s9V165Fp165SqlFormatTest.T1SqlFormatCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SqlFormatCheck', [ID_CHECK]);
  TDUnitX.RegisterTestFixture(TDLT3s9V165Fp165SqlFormatTest);

end.