unit DLT.T4as3.ReviewMarkerTwoComments;

/// <summary>Twin of run_review_marker_two_comments.ps1: two `// dl:ok` comments on one line each suppress their own rule (the second comment is honoured and checked for staleness), one comment naming both rules suppresses both, and a `dl:ok` without its own `//` stays prose.</summary>
/// <remarks>Same 6 checks as the runner; the engine is SPAWNED (`index`, then `lint &lt;file&gt; --enable magic-literal --json`). Category t4as3.</remarks>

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
      '  if A > 500 then Exit;  // dl:ok magic-literal -- one  // dl:ok large-magic-number -- two', '  if A > 600 then Exit;  // dl:ok magic-literal, large-magic-number -- both',
      '  if A > 700 then Exit;', '  if A > 800 then Exit;  // dl:ok magic-literal -- the dl:ok large-magic-number note', 'end;', '', 'initialization', '  Lim(1);', 'end.']));
    var Db: string:= Fx.P('fx.sqlite');
    TT4.Go(Fx, ['index', Fx.Work, '--db', Db]);
    var All: TArray<TTwinFind>:= TT4.Finds(Fx, ['lint', Fx.P('uTwo.pas'), '--db', Db, '--enable', 'magic-literal']);
    FRec.Add('P1 POSITIVE CONTROL unmarked line 12 reports both rules', (CountAt(All, 'magic-literal', 12) = 1) and (CountAt(All, 'large-magic-number', 12) = 1),
      'the fixture no longer trips both rules -- T1 would prove nothing');
    FRec.Add('P2 POSITIVE CONTROL one comment naming both rules suppresses both (line 11)', (CountAt(All, 'magic-literal', 11) = 0) and (CountAt(All, 'large-magic-number', 11) = 0));
    FRec.Add('T1 first comment suppresses magic-literal on line 10', CountAt(All, 'magic-literal', 10) = 0);
    FRec.Add('T2 SECOND // dl:ok comment suppresses large-magic-number on line 10', CountAt(All, 'large-magic-number', 10) = 0);
    var N: Integer:= 0;
    for var F: TTwinFind in All do
      if (F.Rule = 'review-marker-stale') and (F.Line = 10) and TT43.Rx(F.Msg, '"large-magic-number"') then  // dl:ok magic-literal@0a77 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
        Inc(N);
    FRec.Add('T3 the second marker is checked too (hashless -> review-marker-stale for large-magic-number)', N = 1, 'got ' + IntToStr(N));
    FRec.Add('N1 NEGATIVE CONTROL a dl:ok without its own // stays prose (line 13 still reports large-magic-number)', CountAt(All, 'large-magic-number', 13) = 1);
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
    'T1 first comment suppresses magic-literal on line 10', 'T2 SECOND // dl:ok comment suppresses large-magic-number on line 10',
    'T3 the second marker is checked too (hashless -> review-marker-stale for large-magic-number)',
    'N1 NEGATIVE CONTROL a dl:ok without its own // stays prose (line 13 still reports large-magic-number)']);
  TDUnitX.RegisterTestFixture(TDLT4as3ReviewMarkerTwoCommentsTest);

end.
