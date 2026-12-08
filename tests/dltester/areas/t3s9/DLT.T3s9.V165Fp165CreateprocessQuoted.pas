unit DLT.T3s9.V165Fp165CreateprocessQuoted;

/// <summary>Twin of run_v165_fp165_createprocess_quoted.ps1 (1.65 FP165): unsafe-shellexecute on CreateProcess with a nil lpApplicationName whose command line PINS the program in quotes ('"' + AExe + '" ' + AArgs): Windows takes the quoted first token verbatim as the program, so the arguments cannot choose it. A fixture line ending in // TP must carry the finding, every other line must not; controls: an unquoted program, an unclosed quote, a quoted interpreter, and a line assigned twice.</summary>
/// <remarks>1 runner check -> 1 test ("unsafe-shellexecute fires exactly on the TP lines (a quoted program token is pinned)").  The fixture text is kept beside the twin (areas\t3s9\fixtures\fp165_createprocess_quoted.txt, the runner's here-string, byte for byte), written as uRunQ.pas into a scratch folder under the run root, and linted by a SPAWNED engine (DLT.T3s1.Common TT3.Finds) with the repo's rules folder (--rules-dir, as the runner's -Rules default). Category t3s9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_fp165_createprocess_quoted.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s9')]
  TDLT3s9V165Fp165CreateprocessQuotedTest = class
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
    procedure T1CreateprocessQuotedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s9.Common;

const
  RULE_ID = 'unsafe-shellexecute';
  FIXTURE_NAME = 'fp165_createprocess_quoted.txt';
  FILE_NAME = 'uRunQ.pas';
  ID_CHECK = 'unsafe-shellexecute fires exactly on the TP lines (a quoted program token is pinned)';

procedure TDLT3s9V165Fp165CreateprocessQuotedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s9fpcpq');
  try
    var Got, Want: string;
    TT9.TpLines(Fx, FILE_NAME, TT9.Fix(FIXTURE_NAME), RULE_ID, Got, Want);
    FRec.Add(ID_CHECK, Got = Want, 'want [' + Want + '] got [' + Got + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s9V165Fp165CreateprocessQuotedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s9V165Fp165CreateprocessQuotedTest.T1CreateprocessQuotedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CreateprocessQuotedCheck', [ID_CHECK]);
  TDUnitX.RegisterTestFixture(TDLT3s9V165Fp165CreateprocessQuotedTest);

end.