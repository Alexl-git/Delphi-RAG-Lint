unit DLT.T4cs3.MarkerMalformedAdvisesEveryForm;

/// <summary>Twin of run_marker_malformed_advises_every_form.ps1: the review-marker-malformed message must enumerate EVERY dl:ok form the parser accepts (bare, `-- reason`, `: reason`, `@hash`) and each advertised form must actually work: the fixture has one marker per form plus a bogus one and an unmarked statement; the bare / dash / colon forms are suppressed, the @hash form (harvested from the hash-less marker stale hint) is suppressed and verified, the bogus marker suppresses nothing and is reported malformed on its own line only, exactly two concat-in-loop findings survive, and the advertised set equals the exercised set.</summary>
/// <remarks>16 runner checks -> 16 tests, 1:1 (ids = the runner Check names, line numbers dropped from the names). Fixture fixtures\marker_forms.txt (verbatim from the runner here-string); spawned hermetic index + lint-all (--output into the scratch folder), stdout+stderr lines parsed as the runner does. Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_marker_malformed_advises_every_form.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3MarkerMalformedAdvisesEveryFormTest = class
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
    procedure T1MarkerMalformedAdvisesEveryFormCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.T4cs3.Common;

const
  ID_LOCATED = 'all five fixture lines located';
  ID_INDEXED = 'fixture indexed';
  ID_UNMARKED = 'unmarked statement STILL fires';
  ID_BOGUS_FIRES = 'the malformed marker suppresses NOTHING (the bogus line still fires)';
  ID_TWO = 'exactly two findings survive';
  ID_MAL_LINE = 'review-marker-malformed fired on the bogus line';
  ID_MAL_ONLY = 'review-marker-malformed fired on that line ONLY';
  ID_BARE = 'the bare form is suppressed';
  ID_DASH = 'the -- reason form is suppressed';
  ID_COLON = 'the COLON reason form is suppressed';
  ID_WANT = 'a hash-less marker reports the hash to re-mark with';
  ID_HASH = 'the @hash form is suppressed';
  ID_VERIFIED = 'and is VERIFIED -- no review-marker-stale on the bare line';
  ID_STILL = 'the two controls still fire after the re-mark';
  ID_ADVERTISED = 'every accepted form is advertised';
  ID_EXERCISED = 'every advertised form is proved here';
  BARE_MARK = 'S := S + IntToStr(I); // dl:ok concat-in-loop';
  EXERCISED: array[0..3] of string = ('dl:ok <rule-id>', 'dl:ok <rule-id> -- <reason>', 'dl:ok <rule-id>: <reason>', 'dl:ok <rule-id>@<hash>');

type
  /// <summary>One lint-all pass over the fixture: surviving concat-in-loop lines, stale and malformed finding text by line.</summary>
  TPass = record
    Concat: TArray<Integer>;
    Stale: TStringList;
    Malformed: TStringList;
  end;

/// <summary>Line (1-based) of the first line whose trimmed text equals the needle; -1 when absent.</summary>
function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Trim = pNeedle then
      Exit(I + 1);
end;

/// <summary>Lint-all over the fixture DB, parsed into a pass record (caller frees the lists).</summary>
function RunPass(pFx: TC4Fx; const pDb: string): TPass;
begin
  Result.Stale:= TStringList.Create;
  Result.Malformed:= TStringList.Create;
  Result.Concat:= nil;
  var Txt: string:= TT4cs3.Eng(pFx, ['lint-all', '--output', pFx.P('lintall.txt'), '--db', pDb]).Both;
  for var L: string in Txt.Split([#10]) do
  begin
    var T: string:= L.TrimRight([#13]);
    var M: TMatch:= TRegEx.Match(T, ':(\d+):\d+\s+\[\w+\]\s+(concat-in-loop|review-marker-stale|review-marker-malformed):');
    if not M.Success then
      Continue;
    var Ln: Integer:= StrToInt(M.Groups[1].Value);
    if M.Groups[2].Value = 'concat-in-loop' then
    begin
      if not TT4cs3.Has(Result.Concat, Ln) then
        Result.Concat:= Result.Concat + [Ln];
    end
    else if M.Groups[2].Value = 'review-marker-stale' then
      Result.Stale.Values[IntToStr(Ln)]:= T
    else
      Result.Malformed.Values[IntToStr(Ln)]:= T;
  end;
end;

procedure TDLT4cs3MarkerMalformedAdvisesEveryFormTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3markerforms');
  try
    var Body: string:= TT4cs3.Fixture('marker_forms.txt');
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src);
    var Pas: string:= Src + '\MarkerForms.pas';
    var Db: string:= Fx.P('MarkerForms.sqlite');
    TFile.WriteAllText(Pas, Body, TEncoding.ASCII);
    var Lines: TArray<string>:= TFile.ReadAllLines(Pas);
    var LnBare: Integer:= LineOf(Lines, BARE_MARK);
    var LnDash: Integer:= LineOf(Lines, 'S := S + Trim(S); // dl:ok concat-in-loop -- reviewed, the loop is bounded');
    var LnColon: Integer:= LineOf(Lines, 'S := S + UpperCase(S); // dl:ok concat-in-loop: reviewed, the loop is bounded');
    var LnBogus: Integer:= LineOf(Lines, 'S := S + LowerCase(S); // dl:ok because reasons');
    var LnUnmarked: Integer:= LineOf(Lines, 'S := S + IntToHex(I, 2);');
    FRec.Add(ID_LOCATED, (LnBare > 0) and (LnDash > 0) and (LnColon > 0) and (LnBogus > 0) and (LnUnmarked > 0));
    TT4cs3.Eng(Fx, ['index', Src, '--db', Db]);
    FRec.Add(ID_INDEXED, TFile.Exists(Db));
    var R: TPass:= RunPass(Fx, Db);
    try
      FRec.Add(ID_UNMARKED, TT4cs3.Has(R.Concat, LnUnmarked));
      FRec.Add(ID_BOGUS_FIRES, TT4cs3.Has(R.Concat, LnBogus));
      FRec.Add(ID_TWO, Length(R.Concat) = 2, 'got: ' + TT4cs3.Show(R.Concat));
      FRec.Add(ID_MAL_LINE, R.Malformed.IndexOfName(IntToStr(LnBogus)) >= 0);
      FRec.Add(ID_MAL_ONLY, R.Malformed.Count = 1, 'lines: ' + R.Malformed.Text);
      var Msg: string:= R.Malformed.Values[IntToStr(LnBogus)];
      FRec.Add(ID_BARE, not TT4cs3.Has(R.Concat, LnBare));
      FRec.Add(ID_DASH, not TT4cs3.Has(R.Concat, LnDash));
      FRec.Add(ID_COLON, not TT4cs3.Has(R.Concat, LnColon), 'the form the message used to omit');
      var Want: string:= '';
      var M: TMatch:= TRegEx.Match(R.Stale.Values[IntToStr(LnBare)], 're-mark it as concat-in-loop@([0-9a-f]{4})');
      if M.Success then
        Want:= M.Groups[1].Value;
      FRec.Add(ID_WANT, Want <> '', R.Stale.Values[IntToStr(LnBare)]);
      if Want <> '' then
      begin
        TFile.WriteAllText(Pas, Body.Replace(BARE_MARK, BARE_MARK + '@' + Want), TEncoding.ASCII);
        TT4cs3.Eng(Fx, ['index', Src, '--db', Db]);
        var R2: TPass:= RunPass(Fx, Db);
        try
          FRec.Add(ID_HASH, not TT4cs3.Has(R2.Concat, LnBare));
          FRec.Add(ID_VERIFIED, R2.Stale.IndexOfName(IntToStr(LnBare)) < 0);
          FRec.Add(ID_STILL, TT4cs3.Has(R2.Concat, LnUnmarked) and TT4cs3.Has(R2.Concat, LnBogus), 'got: ' + TT4cs3.Show(R2.Concat));
        finally
          R2.Stale.Free;
          R2.Malformed.Free;
        end;
      end;
      var Adv: TStringList:= TStringList.Create;
      try
        Adv.Sorted:= True;
        Adv.Duplicates:= dupIgnore;
        for var A: TMatch in TRegEx.Matches(Msg, '`(dl:ok[^`]*)`') do
          Adv.Add(TRegEx.Replace(A.Groups[1].Value, '\s+', ' ').Trim);
        var Missing: string:= '';
        for var E: string in EXERCISED do
          if Adv.IndexOf(E) < 0 then
            Missing:= Missing + E + ' | ';
        var Extra: string:= '';
        for var A: string in Adv do
        begin
          var Known: Boolean:= False;
          for var E: string in EXERCISED do
            Known:= Known or SameText(E, A);
          if not Known then
            Extra:= Extra + A + ' | ';
        end;
        FRec.Add(ID_ADVERTISED, Missing = '', 'not advertised: ' + Missing + ' -- add it to the format string in DRagLint.CLI.pas');
        FRec.Add(ID_EXERCISED, Extra = '', 'advertised but not exercised: ' + Extra);
      finally
        Adv.Free;
      end;
    finally
      R.Stale.Free;
      R.Malformed.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3MarkerMalformedAdvisesEveryFormTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3MarkerMalformedAdvisesEveryFormTest.T1MarkerMalformedAdvisesEveryFormCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MarkerMalformedAdvisesEveryFormCheck', [
    ID_LOCATED,
    ID_INDEXED,
    ID_UNMARKED,
    ID_BOGUS_FIRES,
    ID_TWO,
    ID_MAL_LINE,
    ID_MAL_ONLY,
    ID_BARE,
    ID_DASH,
    ID_COLON,
    ID_WANT,
    ID_HASH,
    ID_VERIFIED,
    ID_STILL,
    ID_ADVERTISED,
    ID_EXERCISED]);
  TDUnitX.RegisterTestFixture(TDLT4cs3MarkerMalformedAdvisesEveryFormTest);

end.