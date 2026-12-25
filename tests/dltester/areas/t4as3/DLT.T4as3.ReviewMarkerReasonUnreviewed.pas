unit DLT.T4as3.ReviewMarkerReasonUnreviewed;

/// <summary>Twin of run_review_marker_reason_unreviewed.ps1: review-marker-reason-unreviewed is OFF by default, reports a marker with no REVIEWED stamp, an old stamp (limit 180 days, message quotes age and limit) and a future stamp when opted in, reads its threshold from the config, and a hand-added stamp does not make a hashed marker stale.</summary>
/// <remarks>Same 16 checks as the runner; spawned text-mode `lint` and `allow --apply` on a scratch copy of the fixture. Dates are computed from today exactly as the runner does (-10, -400, +30 days). Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_review_marker_reason_unreviewed.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3ReviewMarkerReasonUnreviewedTest = class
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
    procedure T1ReasonUnreviewedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T4as1.Common,
  DLT.T4as3.Common;

const
  RULE_RU = 'review-marker-reason-unreviewed';
  RULE_STALE = 'review-marker-stale';
  RULE_CONCAT = 'concat-in-loop';

function LineOfPrefix(const pLines: TArray<string>; const pPrefix: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Trim.StartsWith(pPrefix) then
      Exit(I + 1);
end;

procedure TDLT4as3ReviewMarkerReasonUnreviewedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3rmreason');
  try
    var Recent: string:= FormatDateTime('yyyy-mm-dd', Now - 10);  // dl:ok magic-literal@9955 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    var Old: string:= FormatDateTime('yyyy-mm-dd', Now - 400);  // dl:ok large-magic-number@0ec4, magic-literal@0ec4 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    var Future: string:= FormatDateTime('yyyy-mm-dd', Now + 30);  // dl:ok magic-literal@efe4 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    var Src: TArray<string>:= ['unit ReasonUnreviewed;', '', 'interface', '', 'procedure P;', '', 'implementation', '', 'uses', '  System.SysUtils;', '', 'procedure P;', 'var',
      '  I: Integer;', '  S: string;', 'begin', '  S := '''';', '  for I := 0 to 999 do', '  begin', '    S := S + IntToStr(I); // dl:ok concat-in-loop -- bounded, no stamp', '  end;',
      '  for I := 0 to 999 do', '  begin', '    S := S + Trim(S); // dl:ok concat-in-loop -- REVIEWED ' + Recent + ' bounded', '  end;', '  for I := 0 to 999 do', '  begin',
      '    S := S + UpperCase(S); // dl:ok concat-in-loop -- REVIEWED ' + Old + ' bounded', '  end;', '  for I := 0 to 999 do', '  begin',
      '    S := S + LowerCase(S); // dl:ok concat-in-loop -- REVIEWED ' + Future + ' bounded', '  end;', '  for I := 0 to 999 do', '  begin', '    S := S + IntToHex(I, 2);', '  end;',
      '  Writeln(S);', 'end;', '', 'end.'];
    var Pas: string:= Fx.P('ReasonUnreviewed.pas');
    Fx.Put('ReasonUnreviewed.pas', TT4.Ln(Src));
    var LnNone: Integer:= LineOfPrefix(Src, 'S := S + IntToStr(I);');
    var LnRecent: Integer:= LineOfPrefix(Src, 'S := S + Trim(S);');
    var LnOld: Integer:= LineOfPrefix(Src, 'S := S + UpperCase(S);');
    var LnFuture: Integer:= LineOfPrefix(Src, 'S := S + LowerCase(S);');
    var LnHex: Integer:= LineOfPrefix(Src, 'S := S + IntToHex(I, 2);');
    FRec.Add('all fixture lines located', (LnNone > 0) and (LnRecent > 0) and (LnOld > 0) and (LnFuture > 0) and (LnHex > 0));
    var D: string:= TT43.LintText(Fx, [Pas]);
    FRec.Add('no review-marker-reason-unreviewed without opt-in', Length(TT43.LinesOfRule(D, RULE_RU)) = 0, 'got ' + IntToStr(Length(TT43.LinesOfRule(D, RULE_RU))));
    FRec.Add('POSITIVE CONTROL: the unmarked statement fires', TT43.InList(TT43.LinesOfRule(D, RULE_CONCAT), LnHex));
    var E: string:= TT43.LintText(Fx, [Pas, '--enable', RULE_RU]);
    var ER: TArray<Integer>:= TT43.LinesOfRule(E, RULE_RU);
    FRec.Add('no stamp is reported', TT43.InList(ER, LnNone), TT43.Show(ER));
    FRec.Add('recent stamp is silent', not TT43.InList(ER, LnRecent), TT43.FindingLine(E, RULE_RU, LnRecent));
    FRec.Add('stamp 400 days old is reported', TT43.InList(ER, LnOld), TT43.Show(ER));
    var OldLine: string:= TT43.FindingLine(E, RULE_RU, LnOld);
    FRec.Add('  ...and the message quotes the age and the limit', OldLine.Contains('400') and OldLine.Contains('180'), OldLine);
    FRec.Add('future stamp is reported', TT43.InList(ER, LnFuture), TT43.Show(ER));
    Fx.Put('drag-lint-lint.json', '{ "enabled": ["review-marker-reason-unreviewed"], "thresholds": { "review-marker-reason-unreviewed": 500 } }');
    var C: string:= TT43.LintText(Fx, [Pas, '--config', Fx.P('drag-lint-lint.json')]);
    var CR: TArray<Integer>:= TT43.LinesOfRule(C, RULE_RU);
    FRec.Add('limit 500: the 400-day stamp is now silent', not TT43.InList(CR, LnOld), TT43.FindingLine(C, RULE_RU, LnOld));
    FRec.Add('limit 500: the missing stamp is still reported', TT43.InList(CR, LnNone), TT43.Show(CR));
    TT4.Go(Fx, ['allow', Pas, '--fix-line', IntToStr(LnHex), '--fix-rule', RULE_CONCAT, '--apply']);
    var Lines: TArray<string>:= TFile.ReadAllLines(Pas, TEncoding.ASCII);
    FRec.Add('`allow` wrote a hashed marker', TT43.Rx(Lines[LnHex - 1], 'dl:ok concat-in-loop@[0-9a-f]{4}'), Lines[LnHex - 1]);
    var A: string:= TT43.LintText(Fx, [Pas]);
    FRec.Add('  ...which suppresses the finding', not TT43.InList(TT43.LinesOfRule(A, RULE_CONCAT), LnHex));
    FRec.Add('  ...with no stale hint', not TT43.InList(TT43.LinesOfRule(A, RULE_STALE), LnHex), TT43.FindingLine(A, RULE_STALE, LnHex));
    Lines[LnHex - 1]:= Lines[LnHex - 1] + ' -- REVIEWED ' + Recent + ' bounded';
    TFile.WriteAllLines(Pas, Lines, TEncoding.ASCII);
    var B: string:= TT43.LintText(Fx, [Pas, '--enable', RULE_RU]);
    FRec.Add('after stamping, the finding is STILL suppressed', not TT43.InList(TT43.LinesOfRule(B, RULE_CONCAT), LnHex));
    FRec.Add('  ...still no stale hint', not TT43.InList(TT43.LinesOfRule(B, RULE_STALE), LnHex), TT43.FindingLine(B, RULE_STALE, LnHex));
    FRec.Add('  ...and the stamped marker is not reported unreviewed', not TT43.InList(TT43.LinesOfRule(B, RULE_RU), LnHex), TT43.FindingLine(B, RULE_RU, LnHex));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3ReviewMarkerReasonUnreviewedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3ReviewMarkerReasonUnreviewedTest.T1ReasonUnreviewedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ReasonUnreviewedCheck', ['all fixture lines located', 'no review-marker-reason-unreviewed without opt-in', 'POSITIVE CONTROL: the unmarked statement fires',
    'no stamp is reported', 'recent stamp is silent', 'stamp 400 days old is reported', '  ...and the message quotes the age and the limit', 'future stamp is reported',
    'limit 500: the 400-day stamp is now silent', 'limit 500: the missing stamp is still reported', '`allow` wrote a hashed marker', '  ...which suppresses the finding',
    '  ...with no stale hint', 'after stamping, the finding is STILL suppressed', '  ...still no stale hint', '  ...and the stamped marker is not reported unreviewed']);
  TDUnitX.RegisterTestFixture(TDLT4as3ReviewMarkerReasonUnreviewedTest);

end.
