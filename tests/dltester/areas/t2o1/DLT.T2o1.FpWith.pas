unit DLT.T2o1.FpWith;

/// <summary>Twin of run_v161_fp_with.ps1: noise cuts on two generated-code rules. with-hides-outer-symbol reports ONE finding per with block (on the first hiding line); doc-placeholder reports ONE finding with the count for a generated (DB-RAD region) unit and keeps both findings of a hand-written one.</summary>
/// <remarks>Same checks and expectations as the runner (w1-w4, d1, d1b, d2, d3). The three units are the runner's here-strings, kept verbatim as tests\dltester\areas\t2o1\fixtures\fpwith_*.txt. The engine runs in-process (TDLEngine), stdout only. Category t2o1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v161_fp_with.ps1 twin.</summary>
  [TestFixture]
  [Category('t2o1')]
  TDLT2o1FpWithTest = class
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
    procedure O1FpWithCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  DLT.Paths,
  DLT.TwinKit;

/// <summary>The findings of one rule in one file.</summary>
function For2(const pAll: TArray<TTwinFind>; const pRule, pFile: string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if (F.Rule = pRule) and SameText(F.FileName, pFile) then
      Result:= Result + [F];
end;

/// <summary>How many of the findings sit on a line.</summary>
function OnLine(const pFinds: TArray<TTwinFind>; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pFinds do
    if F.Line = pLine then
      Inc(Result);
end;

/// <summary>1-based line of the first line of a file holding the needle; 0 when absent.</summary>
function LineOfNeedle(pFx: TC4Fx; const pName, pNeedle: string): Integer;
begin
  Result:= 0;
  var Ls: TArray<string>:= TFile.ReadAllLines(pFx.P(pName), TEncoding.ASCII);
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].Contains(pNeedle) then
      Exit(I + 1);
end;

procedure TDLT2o1FpWithTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2ofpwith');
  try
    var Names: TArray<string>:= ['uFpWith.pas', 'iFpGen.pas', 'uFpHand.pas'];
    for var I: Integer:= 0 to High(Names) do
      Fx.Put('src\' + Names[I], TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t2o1\fixtures\fpwith_' + IntToStr(I + 1) + '.txt'), TEncoding.ASCII));
    Fx.Index(Fx.P('src'));
    { without self-assignment: since 2.18 it speaks alone on a copy to itself inside a with (area v318ormfp) }
    var All: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--disable', 'self-assignment']);

    var W: TArray<TTwinFind>:= For2(All, 'with-hides-outer-symbol', 'uFpWith.pas');
    var ALine: Integer:= LineOfNeedle(Fx, 'src\uFpWith.pas', 'fID:= ID;');
    var OtherLine: Integer:= LineOfNeedle(Fx, 'src\uFpWith.pas', 'with Dest as') + 1;
    var NestLine: Integer:= LineOfNeedle(Fx, 'src\uFpWith.pas', 'fID:= 1;');
    var InAssign: TArray<TTwinFind>:= nil;
    for var F: TTwinFind in W do
      if InRange(F.Line, ALine - 2, ALine + 2) then
        InAssign:= InAssign + [F];
    FRec.Add('w1 Assign with block: ONE finding (fID, ID, fName, Name all hide)', Length(InAssign) = 1, 'got ' + IntToStr(Length(InAssign)) + ' of ' + IntToStr(Length(W)) + ' total');
    FRec.Add('w2 the one finding is on the first hiding line', (Length(InAssign) = 1) and (InAssign[0].Line = ALine), 'line ' + IntToStr(ALine));
    FRec.Add('w3 control: a real hide in another routine fires once', OnLine(W, OtherLine) = 1, 'line ' + IntToStr(OtherLine) + ' of ' + IntToStr(Length(W)));
    FRec.Add('w4 control: the nested with is its own finding', OnLine(W, NestLine) >= 1, 'line ' + IntToStr(NestLine));

    var G: TArray<TTwinFind>:= For2(All, 'doc-placeholder', 'iFpGen.pas');
    FRec.Add('d1 generated unit: ONE doc-placeholder finding', Length(G) = 1, 'got ' + IntToStr(Length(G)));
    FRec.Add('d1b and it carries the count', (Length(G) = 1) and C4Rx(G[0].Msg, '\b3\b'), '');
    var H: TArray<TTwinFind>:= For2(All, 'doc-placeholder', 'uFpHand.pas');
    FRec.Add('d2 control: hand-written unit keeps both placeholder findings', Length(H) = 2, 'got ' + IntToStr(Length(H)));
    var RealLine: Integer:= LineOfNeedle(Fx, 'src\iFpGen.pas', 'procedure Real;');
    FRec.Add('d3 control: the real summary is silent', OnLine(G, RealLine) = 0, 'line ' + IntToStr(RealLine));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2o1FpWithTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2o1FpWithTest.O1FpWithCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('O1FpWithCheck', ['w1 Assign with block: ONE finding (fID, ID, fName, Name all hide)', 'w2 the one finding is on the first hiding line',
    'w3 control: a real hide in another routine fires once', 'w4 control: the nested with is its own finding', 'd1 generated unit: ONE doc-placeholder finding',
    'd1b and it carries the count', 'd2 control: hand-written unit keeps both placeholder findings', 'd3 control: the real summary is silent']);
  TDUnitX.RegisterTestFixture(TDLT2o1FpWithTest);

end.
