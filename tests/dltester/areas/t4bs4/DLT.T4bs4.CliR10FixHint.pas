unit DLT.T4bs4.CliR10FixHint;

/// <summary>Twin of run_v1511_CLI_r10_fix_hint.ps1: lint <file> --fix prints one stderr note naming lint-all --fix, review-marker-unused and duplicate-code; the run without --fix prints none; --json stdout stays parseable.</summary>
/// <remarks>Same 5 checks as the runner (one test per Check line). One trivial unit written in the scratch folder. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_CLI_r10_fix_hint.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4CliR10FixHintTest = class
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
    procedure T1CliR10FixHintCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;


procedure TDLT4bs4CliR10FixHintTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4r10');
  try
    Fx.Put('uFixHint.pas', 'unit uFixHint;'#10#10'interface'#10#10'procedure P;'#10#10'implementation'#10#10'procedure P;'#10'begin'#10'end;'#10#10'end.'#10);
    var U: string:= Fx.P('uFixHint.pas');
    var E: string:= TT3.Go(Fx, ['lint', U, '--fix']).StdErr;
    FRec.Add('lint --fix: stderr names lint-all --fix', TT4s.Rx(E, 'lint-all --fix'), E);
    FRec.Add('lint --fix: stderr names review-marker-unused', TT4s.Rx(E, 'review-marker-unused'), E);
    FRec.Add('lint --fix: stderr names a lint-all-only rule ', TT4s.Rx(E, 'only lint-all judges \(such as [a-z-]+, [a-z-]+'), E);
    var ENo: string:= TT3.Go(Fx, ['lint', U]).StdErr;
    FRec.Add('control: lint without --fix has no lint-all --fix note', not TT4s.Rx(ENo, 'lint-all --fix'), ENo);
    var Js: string:= TT3.Go(Fx, ['lint', U, '--fix', '--json']).StdOut;
    var J: TJSONValue:= TJSONObject.ParseJSONValue(Js.Trim);
    try
      FRec.Add('lint --fix --json: stdout is still JSON', J <> nil, Js);
    finally
      J.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4CliR10FixHintTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4CliR10FixHintTest.T1CliR10FixHintCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CliR10FixHintCheck', ['lint --fix: stderr names lint-all --fix',
    'lint --fix: stderr names review-marker-unused',
    'lint --fix: stderr names a lint-all-only rule ',
    'control: lint without --fix has no lint-all --fix note',
    'lint --fix --json: stdout is still JSON']);
  TDUnitX.RegisterTestFixture(TDLT4bs4CliR10FixHintTest);

end.