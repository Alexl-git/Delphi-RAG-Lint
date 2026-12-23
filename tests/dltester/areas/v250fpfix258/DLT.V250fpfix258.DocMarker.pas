unit DLT.V250fpfix258.DocMarker;

/// <summary>Lane FPFIX25-8 (2.5 FP floor), rows missing-doc and review-marker-reason-unreviewed.
/// missing-doc skips a DUnitX fixture method ([Test] / [TestCase] / [Setup] / [TearDown]) and still reports an
/// undocumented public helper of the fixture and a public method of a non-fixture class.
/// The REVIEWED stamp may carry ONE lane tag between the word and the date (`REVIEWED SLZ-S11 2026-11-22`);
/// a tag with no date after it is still malformed, a stamp with no tag is unchanged.</summary>
/// <remarks>missing-doc: fixtures copied to a scratch folder, indexed into a scratch DB, `lint-all --db --config`
/// (spawned engine). Markers: spawned text-mode `lint` on a scratch unit with dates computed from today (-10, -400
/// days), plus white-box calls of TReviewMarkers.ReviewStamp / WithoutReviewStamp. Category v250fpfix258.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>missing-doc fixture-method exemption; REVIEWED stamp with a lane tag.</summary>
  [TestFixture]
  [Category('v250fpfix258')]
  TDLTV250Fpfix258DocMarkerTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes / lints the fixtures once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250Fpfix258Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4as1.Common,
  DLT.T4as3.Common,
  DLT.T4ds6.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DRagLint.Lint.ReviewMarker;

const
  CFixture = 'fp8_fixture.pas';
  CMarker = 'Fp8Marker.pas';
  CNoDpr = 'Fp8NoDpr.pas';
  RULE_UNUSED = 'review-marker-unused';
  RULE_DOC = 'missing-doc';
  RULE_RU = 'review-marker-reason-unreviewed';
  RECENT_DAYS = 10;   { inside the 180-day limit }
  OLD_DAYS = 400;     { past it }

/// <summary>Whether a finding list holds one rule at one line of one file.</summary>
/// <param name="pAll">The findings.</param>
/// <param name="pRule">Rule id.</param>
/// <param name="pFile">File name (no folder).</param>
/// <param name="pLine">1-based line.</param>
/// <returns>True when present.</returns>
function HasAt(const pAll: TArray<TTwinFind>; const pRule, pFile: string; pLine: Integer): Boolean;
begin
  Result:= False;
  for var F: TTwinFind in pAll do
    if SameStr(F.Rule, pRule) and SameText(F.FileName, pFile) and (F.Line = pLine) then
      Exit(True);
end;

/// <summary>1-based line of the first source line that starts (trimmed) with a prefix.</summary>
/// <param name="pLines">Source lines.</param>
/// <param name="pPrefix">Prefix.</param>
/// <returns>The line number, or -1.</returns>
function LineOfPrefix(const pLines: TArray<string>; const pPrefix: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Trim.StartsWith(pPrefix) then
      Exit(I + 1);
end;

procedure TDLTV250Fpfix258DocMarkerTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250fpfix258');
  try
    // d: missing-doc on DUnitX fixture methods
    TFile.Copy(TDLPaths.Repo('tests\dltester\areas\v250fpfix258\fixtures\' + CFixture), Fx.P(CFixture), True);
    Fx.Put(CNoDpr, TT4.Ln(['unit Fp8NoDpr;  // dl:ok unit-used-by-no-unit -- area manifest linked by the tester only', '', 'interface', '', 'procedure Q;', '', 'implementation', '', 'procedure Q;', 'begin',
      '  Writeln(''x'');  // dl:ok concat-in-loop -- nothing on this line to suppress', 'end;', '', 'end.']));
    var Cfg: string:= Fx.P('on.json');
    Fx.Put('on.json', '{ "enabled": ["missing-doc", "review-marker-reason-unreviewed"], "thresholds": { "review-marker-reason-unreviewed": 500 } }');
    var Db: string:= Fx.P('fp8.sqlite');
    TT46.IxMust(Fx, Fx.Work, Db);
    var All: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Cfg]);
    var Src: string:= Fx.Text(CFixture);
    var Detail: string:= 'missing-doc lines=' + TT3.Show(TT3.LinesOf(All, RULE_DOC)) + ' n=' + IntToStr(Length(All));
    FRec.Add('d1 [Setup] method: silent', not HasAt(All, RULE_DOC, CFixture, TT3.LineOfText(Src, '[Setup]')), Detail);
    FRec.Add('d2 [TearDown] method: silent', not HasAt(All, RULE_DOC, CFixture, TT3.LineOfText(Src, '[TearDown]')), Detail);
    FRec.Add('d3 [Test] method on its own line: silent', not HasAt(All, RULE_DOC, CFixture, TT3.LineOfText(Src, '[Test]')), Detail);
    FRec.Add('d4 [Test, TestCase(..)] on the method line: silent', not HasAt(All, RULE_DOC, CFixture, TT3.LineOfText(Src, 'procedure CheckOne(')), Detail);
    FRec.Add('d5 positive control: undocumented public helper of the fixture fires', HasAt(All, RULE_DOC, CFixture, TT3.LineOfText(Src, 'procedure FixtureHelper;')), Detail);
    FRec.Add('d6 positive control: public method of a non-fixture class fires', HasAt(All, RULE_DOC, CFixture, TT3.LineOfText(Src, 'procedure RunPlain;')), Detail);

    var NoDpr: string:= Fx.Text(CNoDpr);
    var UnusedD: string:= 'review-marker-unused lines=' + TT3.Show(TT3.LinesOf(All, RULE_UNUSED));
    FRec.Add('r1 folder index with no .dpr: dl:ok unit-used-by-no-unit is not reported unused', not HasAt(All, RULE_UNUSED, CNoDpr, TT3.LineOfText(NoDpr, 'unit Fp8NoDpr;')), UnusedD);
    FRec.Add('r2 positive control: a dl:ok for a rule that runs and does not fire is still reported unused', HasAt(All, RULE_UNUSED, CNoDpr, TT3.LineOfText(NoDpr, 'concat-in-loop')), UnusedD);

    // m: REVIEWED stamp with a lane tag
    var Recent: string:= FormatDateTime('yyyy-mm-dd', Now - RECENT_DAYS);
    var Old: string:= FormatDateTime('yyyy-mm-dd', Now - OLD_DAYS);
    var Lines: TArray<string>:= ['unit Fp8Marker;', '', 'interface', '', 'procedure P;', '', 'implementation', '', 'uses', '  System.SysUtils;', '', 'procedure P;', 'var',
      '  I: Integer;', '  S: string;', 'begin', '  S := '''';',
      '  for I := 0 to 3 do', '  begin', '    S := S + IntToStr(I); // dl:ok concat-in-loop -- REVIEWED SLZ-S11 ' + Recent + ': bounded', '  end;',
      '  for I := 0 to 3 do', '  begin', '    S := S + Trim(S); // dl:ok concat-in-loop -- REVIEWED TAG-1: bounded', '  end;',
      '  for I := 0 to 3 do', '  begin', '    S := S + UpperCase(S); // dl:ok concat-in-loop -- REVIEWED ' + Recent + ' bounded', '  end;',
      '  for I := 0 to 3 do', '  begin', '    S := S + LowerCase(S); // dl:ok concat-in-loop -- bounded', '  end;',
      '  for I := 0 to 3 do', '  begin', '    S := S + IntToHex(I, 2); // dl:ok concat-in-loop -- REVIEWED SLZ-S11 ' + Old + ': bounded', '  end;',
      '  Writeln(S);', 'end;', '', 'end.'];
    Fx.Put(CMarker, TT4.Ln(Lines));
    var LnLane: Integer:= LineOfPrefix(Lines, 'S := S + IntToStr(I);');
    var LnNoDate: Integer:= LineOfPrefix(Lines, 'S := S + Trim(S);');
    var LnPlain: Integer:= LineOfPrefix(Lines, 'S := S + UpperCase(S);');
    var LnNone: Integer:= LineOfPrefix(Lines, 'S := S + LowerCase(S);');
    var LnOldLane: Integer:= LineOfPrefix(Lines, 'S := S + IntToHex(I, 2);');
    var D: string:= TT43.LintText(Fx, [Fx.P(CMarker), '--enable', RULE_RU]);
    var ER: TArray<Integer>:= TT43.LinesOfRule(D, RULE_RU);
    FRec.Add('m1 lane tag then a recent date: silent', not TT43.InList(ER, LnLane), TT43.Show(ER));
    FRec.Add('m2 positive control: lane tag with no date (`REVIEWED TAG-1:`) is reported', TT43.InList(ER, LnNoDate), TT43.Show(ER));
    FRec.Add('m3 control: stamp without a tag, recent: silent', not TT43.InList(ER, LnPlain), TT43.Show(ER));
    FRec.Add('m4 positive control: no stamp at all is reported', TT43.InList(ER, LnNone), TT43.Show(ER));
    FRec.Add('m5 lane tag then a 400-day date: reported as expired (the date is read through the tag)',
      TT43.InList(ER, LnOldLane) and TT43.FindingLine(D, RULE_RU, LnOldLane).Contains('400'), TT43.FindingLine(D, RULE_RU, LnOldLane));
    var Stamp: TDate;
    FRec.Add('m6 ReviewStamp: lane tag + today is current',
      TReviewMarkers.ReviewStamp('REVIEWED SLZ-S11 ' + FormatDateTime('yyyy-mm-dd', Date) + ': why', Date, 180, Stamp) = rssCurrent, '');
    FRec.Add('m7 ReviewStamp: two words before the date stay malformed',
      TReviewMarkers.ReviewStamp('REVIEWED not a tag ' + FormatDateTime('yyyy-mm-dd', Date), Date, 180, Stamp) = rssMalformed, '');
    FRec.Add('m8 WithoutReviewStamp drops a tagged stamp and its separator (re-hash is not a re-review)',
      SameStr(TReviewMarkers.WithoutReviewStamp('REVIEWED SLZ-S11 2026-11-22: why it is bounded'), 'why it is bounded'),
      TReviewMarkers.WithoutReviewStamp('REVIEWED SLZ-S11 2026-11-22: why it is bounded'));
    FRec.Add('m9 control: WithoutReviewStamp leaves `REVIEWED TAG-1: why` (no date) untouched',
      SameStr(TReviewMarkers.WithoutReviewStamp('REVIEWED TAG-1: why'), 'REVIEWED TAG-1: why'), '');
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250Fpfix258DocMarkerTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250Fpfix258DocMarkerTest.V250Fpfix258Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250Fpfix258Check', ['d1 [Setup] method: silent',
    'd2 [TearDown] method: silent',
    'd3 [Test] method on its own line: silent',
    'd4 [Test, TestCase(..)] on the method line: silent',
    'd5 positive control: undocumented public helper of the fixture fires',
    'd6 positive control: public method of a non-fixture class fires',
    'r1 folder index with no .dpr: dl:ok unit-used-by-no-unit is not reported unused',
    'r2 positive control: a dl:ok for a rule that runs and does not fire is still reported unused',
    'm1 lane tag then a recent date: silent',
    'm2 positive control: lane tag with no date (`REVIEWED TAG-1:`) is reported',
    'm3 control: stamp without a tag, recent: silent',
    'm4 positive control: no stamp at all is reported',
    'm5 lane tag then a 400-day date: reported as expired (the date is read through the tag)',
    'm6 ReviewStamp: lane tag + today is current',
    'm7 ReviewStamp: two words before the date stay malformed',
    'm8 WithoutReviewStamp drops a tagged stamp and its separator (re-hash is not a re-review)',
    'm9 control: WithoutReviewStamp leaves `REVIEWED TAG-1: why` (no date) untouched']);
  TDUnitX.RegisterTestFixture(TDLTV250Fpfix258DocMarkerTest);

end.
