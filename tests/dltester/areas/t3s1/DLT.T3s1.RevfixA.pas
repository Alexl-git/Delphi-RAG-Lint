unit DLT.T3s1.RevfixA;

/// <summary>Twin of run_v162_revfix_a.ps1 (REVFIX-162A S5): method-pascalcase over N units scales linearly (the DFM-handler lookup runs once per unit, not once per unit per indexed file), and the lookup still finds the sibling .dfm (bound handler exempt, unbound one reported).</summary>
/// <remarks>Same five checks as the runner (s5a x3, s5b x2 -> 5 tests). 100 and 400 generated units, ratio limit 5 (the runner's defaults); the timed call is the SPAWNED lint-all (process wall time, as the runner's stopwatch). Fixture of the DFM part: the runner's here-string kept verbatim as tests\dltester\areas\t3s1\fixtures\revfixa_1.txt. Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v162_revfix_a.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1RevfixATest = class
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
    procedure T1RevfixACheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  SmallUnits = 100;
  LargeUnits = 400;
  MaxRatio = 5.0;

/// <summary>Indexes N generated units (one lowercase public method each) and times lint-all of method-pascalcase.</summary>
procedure Measure(pFx: TC4Fx; pN: Integer; out pMs: Int64; out pCount: Integer);
begin
  var D: string:= 'n' + IntToStr(pN);
  for var I: Integer:= 0 to pN - 1 do
    pFx.Put(D + '\u' + IntToStr(I) + '.pas', 'unit u' + IntToStr(I) + ';'#10'interface'#10'type'#10'  TC' + IntToStr(I) + ' = class'#10'  public'#10'    procedure doIt' + IntToStr(I) + ';'#10'  end;'#10 +
      'implementation'#10'procedure TC' + IntToStr(I) + '.doIt' + IntToStr(I) + ';'#10'begin'#10'end;'#10'end.'#10);
  var Db: string:= pFx.P(D + '.sqlite');
  TT3.Go(pFx, ['index', pFx.P(D), '--db', Db, '--library-db', 'none']);
  var R: TDLProcResult:= TT3.Go(pFx, ['lint-all', '--db', Db, '--rule', 'method-pascalcase', '--json']);
  pMs:= Max(1, R.ElapsedMs);
  pCount:= Length(TT3.LinesOf(TTwinKit.FindsOf(R.StdOut), 'method-pascalcase'));
end;

procedure TDLT3s1RevfixATest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s1revfixa');
  try
    var MsA, MsB: Int64;
    var CntA, CntB: Integer;
    Measure(Fx, SmallUnits, MsA, CntA);
    Measure(Fx, LargeUnits, MsB, CntB);
    var Ratio: Double:= MsB / MsA;
    FRec.Add('s5a sanity: every lowercase method reported (small)', CntA = SmallUnits, 'count=' + IntToStr(CntA));
    FRec.Add('s5a sanity: every lowercase method reported (large)', CntB = LargeUnits, 'count=' + IntToStr(CntB));
    FRec.Add('s5a 4x units cost < 5x time', Ratio < MaxRatio, Format('small=%dms large=%dms ratio=%s', [MsA, MsB, FloatToStrF(Ratio, ffFixed, 8, 1, TFormatSettings.Invariant)]));  // dl:ok magic-literal@0420 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check

    Fx.Put('dfm\aaFirst.pas', 'unit aaFirst;'#10'interface'#10'implementation'#10'end.'#10);
    TT3.PutFix(Fx, 'revfixa_1.txt', 'dfm\zzForm.pas');
    Fx.Put('dfm\zzForm.dfm', 'object FrmZ: TFrmZ'#10'  Left = 0'#10'  OnClick = handleClick'#10'end'#10);
    var Db: string:= Fx.P('dfm.sqlite');
    TT3.Go(Fx, ['index', Fx.P('dfm'), '--db', Db, '--library-db', 'none']);
    var Rows: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--rule', 'method-pascalcase']);
    var Lines: TArray<Integer>:= nil;
    for var F: TTwinFind in Rows do
      if (F.Rule = 'method-pascalcase') and SameText(F.FileName, 'zzForm.pas') then
        Lines:= Lines + [F.Line];
    FRec.Add('s5b DFM-bound handleClick exempt', not TT3.Has(Lines, 6), 'lines=' + TT3.Show(Lines));  // dl:ok magic-literal@292e -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('s5b CONTROL: unbound notBound reported', TT3.Has(Lines, 7), 'lines=' + TT3.Show(Lines));  // dl:ok magic-literal@f856 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s1RevfixATest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1RevfixATest.T1RevfixACheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RevfixACheck', ['s5a sanity: every lowercase method reported (small)', 's5a sanity: every lowercase method reported (large)', 's5a 4x units cost < 5x time',
    's5b DFM-bound handleClick exempt', 's5b CONTROL: unbound notBound reported']);
  TDUnitX.RegisterTestFixture(TDLT3s1RevfixATest);

end.
