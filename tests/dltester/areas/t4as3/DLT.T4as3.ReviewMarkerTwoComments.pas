unit DLT.T4as3.ReviewMarkerTwoComments;

/// <summary>Twin of run_review_marker_two_comments.ps1: two `// dl:ok` comments on one line each suppress their own rule (the second comment is honoured and checked for staleness), one comment naming both rules suppresses both, and a `dl:ok` without its own `//` stays prose.</summary>
/// <remarks>Same 6 checks as the runner; the engine is SPAWNED (`index`, then `lint &lt;file&gt; --enable magic-literal,multiple-statements-per-line --json`). FPFIX24-8: large-magic-number is silent on any line that carries a comment, so the second rule is multiple-statements-per-line (each fixture line holds two statements). Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_review_marker_two_comments.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3ReviewMarkerTwoCommentsTest = class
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
    procedure T1TwoCommentsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T4as1.Common,
  DLT.T4as3.Common;

function CountAt(const pAll: TArray<TTwinFind>; const pRule: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if (F.Rule = pRule) and (F.Line = pLine) then
      Inc(Result);
end;

procedure TDLT4as3ReviewMarkerTwoCommentsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3rmtwo');
  try
    Fx.Put('uTwo.pas', TT4.Ln(['unit uTwo;', '', 'interface', '', 'implementation', '', 'function Lim(A: Integer): Integer;', 'begin', '  Result := 0;',
      '  if A > 500 then Exit; Inc(Result);  // dl:ok magic-literal -- one  // dl:ok multiple-statements-per-line -- two', '  if A > 600 then Exit; Inc(Result);  // dl:ok magic-literal, multiple-statements-per-line -- both',
      '  if A > 700 then Exit; Inc(Result);', '  if A > 800 then Exit; Inc(Result);  // dl:ok magic-literal -- the dl:ok multiple-statements-per-line note', 'end;', '', 'initialization', '  Lim(1);', 'end.']));
    var Db: string:= Fx.P('fx.sqlite');
    TT4.Go(Fx, ['index', Fx.Work, '--db', Db]);
    var All: TArray<TTwinFind>:= TT4.Finds(Fx, ['lint', Fx.P('uTwo.pas'), '--db', Db, '--enable', 'magic-literal,multiple-statements-per-line']);
    FRec.Add('P1 POSITIVE CONTROL unmarked line 12 reports both rules', (CountAt(All, 'magic-literal', 12) = 1) and (CountAt(All, 'multiple-statements-per-line', 12) = 1),
      'the fixture no longer trips both rules -- T1 would prove nothing');
    FRec.Add('P2 POSITIVE CONTROL one comment naming both rules suppresses both (line 11)', (CountAt(All, 'magic-literal', 11) = 0) and (CountAt(All, 'multiple-statements-per-line', 11) = 0));
    FRec.Add('T1 first comment suppresses magic-literal on line 10', CountAt(All, 'magic-literal', 10) = 0);
    FRec.Add('T2 SECOND // dl:ok comment suppresses multiple-statements-per-line on line 10', CountAt(All, 'multiple-statements-per-line', 10) = 0);
    var N: Integer:= 0;
    for var F: TTwinFind in All do
      if (F.Rule = 'review-marker-stale') and (F.Line = 10) and TT43.Rx(F.Msg, '"multiple-statements-per-line"') then  // dl:ok magic-literal@0a77 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
        Inc(N);
    FRec.Add('T3 the second marker is checked too (hashless -> review-marker-stale for multiple-statements-per-line)', N = 1, 'got ' + IntToStr(N));
    FRec.Add('N1 NEGATIVE CONTROL a dl:ok without its own // stays prose (line 13 still reports multiple-statements-per-line)', CountAt(All, 'multiple-statements-per-line', 13) = 1);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3ReviewMarkerTwoCommentsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3ReviewMarkerTwoCommentsTest.T1TwoCommentsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TwoCommentsCheck', ['P1 POSITIVE CONTROL unmarked line 12 reports both rules', 'P2 POSITIVE CONTROL one comment naming both rules suppresses both (line 11)',
    'T1 first comment suppresses magic-literal on line 10', 'T2 SECOND // dl:ok comment suppresses multiple-statements-per-line on line 10',
    'T3 the second marker is checked too (hashless -> review-marker-stale for multiple-statements-per-line)',
    'N1 NEGATIVE CONTROL a dl:ok without its own // stays prose (line 13 still reports multiple-statements-per-line)']);
  TDUnitX.RegisterTestFixture(TDLT4as3ReviewMarkerTwoCommentsTest);

end.
