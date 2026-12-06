unit DLT.T3s1.FpWith2;

/// <summary>Twin of run_v162_fp_with2.ps1: with-hides-outer-symbol names EVERY hidden name of a with block in its ONE finding ("(+2 more: B, C)"), and adds no suffix when only one name is hidden.</summary>
/// <remarks>Same five checks as the runner (m1, m1b, m2, m2b, m3 -> 5 tests). The unit is the runner's here-string, kept verbatim as tests\dltester\areas\t3s1\fixtures\fpwith2_1.txt. The engine is SPAWNED (index, then lint-all --json, stdout only as the runner's 2&gt;$null). Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v162_fp_with2.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1FpWith2Test = class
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
    procedure T1FpWith2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common;

procedure TDLT3s1FpWith2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s1fpwith2');
  try
    var Text: string:= TT3.Fix('fpwith2_1.txt');
    Fx.Put('src\uFpWith2.pas', Text);
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var All: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Fx.Db]);
    var W: TArray<TTwinFind>:= nil;
    for var F: TTwinFind in All do
      if (F.Rule = 'with-hides-outer-symbol') and SameText(F.FileName, 'uFpWith2.pas') then
        W:= W + [F];
    var TLine: Integer:= TT3.LineOfText(Text, 'var A, B, C');
    var OLine: Integer:= TT3.LineOfText(Text, 'var A: Integer');
    var WLine: Integer:= TT3.LineOfText(Text, 'var A, B: Integer');
    var FT: TArray<TTwinFind>:= nil;
    var FO: TArray<TTwinFind>:= nil;
    var FW: TArray<TTwinFind>:= nil;
    for var F: TTwinFind in W do
      if (F.Line > TLine) and (F.Line < OLine) then
        FT:= FT + [F]
      else if (F.Line > OLine) and (F.Line < WLine) then
        FO:= FO + [F]
      else if F.Line > WLine then
        FW:= FW + [F];
    FRec.Add('m1 three hidden names: ONE finding', Length(FT) = 1, 'got ' + IntToStr(Length(FT)));
    FRec.Add('m1b message names the other two', (Length(FT) = 1) and FT[0].Msg.Contains('(+2 more: B, C)'), (if Length(FT) > 0 then FT[0].Msg else 'no finding'));
    FRec.Add('m2 control: one name used twice: ONE finding', Length(FO) = 1, 'got ' + IntToStr(Length(FO)));
    FRec.Add('m2b control: ... and no suffix', (Length(FO) = 1) and not FO[0].Msg.Contains('(+'), (if Length(FO) > 0 then FO[0].Msg else 'no finding'));
    FRec.Add('m3 control: two hidden names: (+1 more: B)', (Length(FW) = 1) and FW[0].Msg.Contains('(+1 more: B)'), (if Length(FW) > 0 then FW[0].Msg else 'no finding'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s1FpWith2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1FpWith2Test.T1FpWith2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FpWith2Check', ['m1 three hidden names: ONE finding', 'm1b message names the other two', 'm2 control: one name used twice: ONE finding',
    'm2b control: ... and no suffix', 'm3 control: two hidden names: (+1 more: B)']);
  TDUnitX.RegisterTestFixture(TDLT3s1FpWith2Test);

end.
