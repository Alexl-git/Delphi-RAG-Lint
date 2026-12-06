unit DLT.T4ds4.MagicCommentBoundaries;

/// <summary>Twin of run_magic_comment_boundaries.ps1: compiler-magic-comments matches MARKER WORDS, not substrings of ordinary words: work-item marker comments (the three marker words followed by a colon) fire; DEBUG_MODE, BUG_DROPPED_INCLUDE_DIRECTIVE, "built with DEBUG symbols" and a plain comment stay silent (one comment per procedure, so the finding line names the comment).</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1 (ids = the runner Check names with the fixture line numbers 3, 5, 7 firing and 9, 11, 13, 15 silent). The fixture unit is written in Delphi; the lint run is a spawned unfiltered engine (stdout only). Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_magic_comment_boundaries.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4MagicCommentBoundariesTest = class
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
    procedure T1MagicCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4ds4.Common;

const
  IDS: array[0..7] of string = (
    'fixture yields 3 must-fire and 4 must-not-fire comments',
    'line 3 fires -- TODO: a genuine marker',
    'line 5 fires -- FIXME: still broken',
    'line 7 fires -- BUG: this one is a real marker word',
    'line 9 silent -- DEBUG_MODE is a compile-time flag',
    'line 11 silent -- BUG_DROPPED_INCLUDE_DIRECTIVE is a test case name',
    'line 13 silent -- built with DEBUG symbols',
    'line 15 silent -- nothing of interest on this line');
  MUST_COUNT = 3;
  MUSTNOT_COUNT = 4;
  FIRST_FIRE = 1;
  FIRST_SILENT = 4;
  BODY =
    'unit MagicBoundaries;'#10'interface'#10'// MUST FIRE: TODO: a genuine marker'#10'procedure A;'#10'// MUST FIRE: FIXME: still broken'#10'procedure B;'#10 +
    '// MUST FIRE: BUG: this one is a real marker word'#10'procedure C;'#10'// MUST NOT FIRE: DEBUG_MODE is a compile-time flag'#10'procedure D;'#10 +
    '// MUST NOT FIRE: BUG_DROPPED_INCLUDE_DIRECTIVE is a test case name'#10'procedure E;'#10'// MUST NOT FIRE: built with DEBUG symbols'#10'procedure F;'#10 +
    '// MUST NOT FIRE: nothing of interest on this line'#10'procedure G;'#10'implementation'#10'procedure A; begin end;'#10'procedure B; begin end;'#10 +
    'procedure C; begin end;'#10'procedure D; begin end;'#10'procedure E; begin end;'#10'procedure F; begin end;'#10'procedure G; begin end;'#10'end.'#10;

procedure TDLT4ds4MagicCommentBoundariesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4magic');
  try
    var Src: string:= Fx.P('MagicBoundaries.pas');
    TT4s4.Put(Src, BODY);
    var Lines: TArray<string>:= Fx.Text('MagicBoundaries.pas').Split([#13#10]);
    var Must: TArray<Integer>:= nil;
    var MustNot: TArray<Integer>:= nil;
    for var I: Integer:= 0 to High(Lines) do
    begin
      if Lines[I].StartsWith('// MUST FIRE: ') then
        Must:= Must + [I + 1];
      if Lines[I].StartsWith('// MUST NOT FIRE: ') then
        MustNot:= MustNot + [I + 1];
    end;
    FRec.Add(IDS[0], (Length(Must) = MUST_COUNT) and (Length(MustNot) = MUSTNOT_COUNT), IntToStr(Length(Must)) + '/' + IntToStr(Length(MustNot)));
    var Fired: TArray<Integer>:= nil;
    for var M: TMatch in TRegEx.Matches(TT3.Go(Fx, ['lint', Src]).StdOut, ':(\d+):\d+\s+\[\w+\]\s+compiler-magic-comments:', [roIgnoreCase]) do
      Fired:= Fired + [StrToInt(M.Groups[1].Value)];
    var Got: string:= '';
    for var L: Integer in Fired do
      Got:= Got + IntToStr(L) + ' ';
    for var K: Integer:= 0 to MUST_COUNT - 1 do
      FRec.Add(IDS[FIRST_FIRE + K], (Length(Must) = MUST_COUNT) and TT3.Has(Fired, Must[K]), 'fired on ' + Got);
    for var K: Integer:= 0 to MUSTNOT_COUNT - 1 do
      FRec.Add(IDS[FIRST_SILENT + K], (Length(MustNot) = MUSTNOT_COUNT) and not TT3.Has(Fired, MustNot[K]), 'fired on ' + Got);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds4MagicCommentBoundariesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4MagicCommentBoundariesTest.T1MagicCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MagicCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4MagicCommentBoundariesTest);

end.
