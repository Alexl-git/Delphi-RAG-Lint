unit DLT.T4bs4.ClismallPartial;

/// <summary>Twin of run_v152_BK-CLISMALL.ps1: PARTIAL (8 of 11 checks): B29 query --text --substring with a Pascal-quoted two-char needle and B30 binary DFM lint saying "Binary DFM". NOT twinned: B50 lint-all --no-stand-down (3 checks, timed async lint-all plus the shut-down dry-run listing).</summary>
/// <remarks>Same 8 checks as the runner (one test per Check line). Binary DFM headers are written as bytes in the scratch folder. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-CLISMALL.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4ClismallPartialTest = class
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
    procedure T1ClismallPartialCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;


procedure TDLT4bs4ClismallPartialTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4cli');
  try
    Fx.Put('fx\U.pas', 'unit U;'#10'interface'#10'function F: string;'#10'implementation'#10'function F: string;'#10'begin'#10'  Result := ''ok'';'#10'end;'#10'end.'#10);
    TFile.WriteAllBytes(Fx.P('fx\Bin.dfm'), [$54, $50, $46, $30, $05, $54, $46, $6F, $72, $6D, $00, $00]);  // dl:ok magic-literal@bc10 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    TFile.WriteAllBytes(Fx.P('fx\Res.dfm'), [$FF, $0A, $00, $0A, $54, $46, $4F, $52, $4D, $00, $00]);  // dl:ok magic-literal@a430 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    var Db: string:= Fx.P('fx\fx.sqlite');
    TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]);
    var Lits: TFunc<string, Integer>:=
      function(pNeedle: string): Integer
      begin
        Result:= 0;
        for var L: string in TT3.Go(Fx, ['query', '--text', pNeedle, '--substring', '--db', Db, '--source', 'pas']).StdOut.Split([#10]) do
          if L.Contains('[pas/literal]') then
            Inc(Result);
      end;
    FRec.Add('--substring ''ok'' finds the literal', Lits('''ok''') = 1);
    FRec.Add('--substring ok (unquoted) finds it too', Lits('ok') = 1);
    FRec.Add('positive control: an absent 3-char quoted needle finds nothing', Lits('''zzq''') = 0);
    for var N: string in ['Bin.dfm', 'Res.dfm'] do
    begin
      var O: string:= TT3.Go(Fx, ['lint', Fx.P('fx\' + N), '--db', Db]).Both;
      FRec.Add(N + ' says Binary DFM', TT4s.Rx(O, 'Binary DFM'), O);
      FRec.Add(N + ' has no ''parser failed to recognize''', not TT4s.Rx(O, 'failed to recognize'), O);
    end;
    Fx.Put('fx\Bad.dfm', 'object Form1: TForm'#10'  Caption = '#10'end');
    var Bad: string:= TT3.Go(Fx, ['lint', Fx.P('fx\Bad.dfm'), '--db', Db]).Both;
    FRec.Add('positive control: a malformed TEXT dfm still reports parser-error', TT4s.Rx(Bad, 'parser-error'), Bad);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4ClismallPartialTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4ClismallPartialTest.T1ClismallPartialCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ClismallPartialCheck', ['--substring ''ok'' finds the literal',
    '--substring ok (unquoted) finds it too',
    'positive control: an absent 3-char quoted needle finds nothing',
    'Bin.dfm says Binary DFM',
    'Bin.dfm has no ''parser failed to recognize''',
    'Res.dfm says Binary DFM',
    'Res.dfm has no ''parser failed to recognize''',
    'positive control: a malformed TEXT dfm still reports parser-error']);
  TDUnitX.RegisterTestFixture(TDLT4bs4ClismallPartialTest);

end.