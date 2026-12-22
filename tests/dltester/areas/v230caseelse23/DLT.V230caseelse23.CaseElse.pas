unit DLT.V230caseelse23.CaseElse;

/// <summary>CASEELSE23: rule parameter case-else-assumed-exhaustive of used-before-assignment. Default (absent or 0): a case without else leaves a path that assigns nothing, so the read after it is reported. With the parameter 1 in the config thresholds that read is silent, while a read of a never-assigned local (also beside such a case) still fires and a case with else is silent either way.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>CASEELSE23 checks over tests\fixtures\v230\CASEELSE.</summary>
  [TestFixture]
  [Category('v230caseelse23')]
  TDLTV230CaseElseTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V230CaseElseCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit;

const
  CUba = 'used-before-assignment';

procedure TDLTV230CaseElseTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v230caseelse23');
  try
    Fx.CopyFixture('tests\fixtures\v230\CASEELSE', 'src');
    Fx.Put('cfg0.json', '{}');
    Fx.Put('cfg1.json', '{"thresholds":{"case-else-assumed-exhaustive":1}}');
    FRec.Add('index exit 0', TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]).ExitCode = 0, 'the scratch index failed');
    var Lines: TArray<string>:= TFile.ReadAllLines(Fx.P('src\CaseElseFx.pas'));
    var LCase: Integer:= TTwinKit.LineOf(Lines, 'CASEREAD');
    var LElse: Integer:= TTwinKit.LineOf(Lines, 'ELSEREAD');
    var LReal: Integer:= TTwinKit.LineOf(Lines, 'REALREAD');
    var LBeside: Integer:= TTwinKit.LineOf(Lines, 'BESIDEREAD');
    FRec.Add('markers', (LCase > 0) and (LElse > 0) and (LReal > 0) and (LBeside > 0), 'fixture markers missing');
    var Dflt: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--config', Fx.P('cfg0.json'), '--rule', CUba]);
    var Onn: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--config', Fx.P('cfg1.json'), '--rule', CUba]);
    FRec.Add('default: case without else read fires', Length(TTwinKit.At(Dflt, CUba, LCase)) = 1, 'default behaviour changed: ' + TTwinKit.Join(TTwinKit.Keys(Dflt)));
    FRec.Add('default: case with else silent', Length(TTwinKit.At(Dflt, CUba, LElse)) = 0, 'case with else reported');
    FRec.Add('default: real read fires', Length(TTwinKit.At(Dflt, CUba, LReal)) = 1, 'control lost');
    FRec.Add('default: beside-case real read fires', Length(TTwinKit.At(Dflt, CUba, LBeside)) >= 1, 'control lost');
    FRec.Add('param on: case without else silent', Length(TTwinKit.At(Onn, CUba, LCase)) = 0, 'still reported with the parameter on: ' + TTwinKit.Join(TTwinKit.Keys(Onn)));
    FRec.Add('param on: case with else silent', Length(TTwinKit.At(Onn, CUba, LElse)) = 0, 'case with else reported');
    FRec.Add('param on: real read still fires', Length(TTwinKit.At(Onn, CUba, LReal)) = 1, 'positive control: real read-before-assign went silent');
    FRec.Add('param on: beside-case real read still fires', Length(TTwinKit.At(Onn, CUba, LBeside)) >= 1, 'positive control: S never assigned went silent');
  finally
    Fx.Free;
  end;
end;

procedure TDLTV230CaseElseTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV230CaseElseTest.V230CaseElseCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V230CaseElseCheck', ['index exit 0', 'markers', 'default: case without else read fires', 'default: case with else silent', 'default: real read fires', 'default: beside-case real read fires', 'param on: case without else silent', 'param on: case with else silent', 'param on: real read still fires', 'param on: beside-case real read still fires']);
  TDUnitX.RegisterTestFixture(TDLTV230CaseElseTest);

end.