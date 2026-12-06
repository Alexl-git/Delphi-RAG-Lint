unit DLT.T4ds2.LintDeadIfdef;

/// <summary>Twin of run_lint_dead_ifdef.ps1: the lint walk must not report findings inside a branch the preprocessor blanks (docs/INBOX-lint-reports-in-dead-ifdef-branches.md), and must not silently skip the TAKEN {$ELSE} half (the tree-sitter grammar keeps the first branch unconditionally). Every assertion is LINE-ANCHORED (the three findings are the same rule): a never-taken {$IFDEF} and the not-taken half of an {$IFDEF}/{$ELSE} are NOT reported, the taken {$ELSE} IS, the same shape in live code fires (control); --no-preprocess brings the dead-branch finding back and keeps the live one; a directive-free file lints identically with and without it and does produce a finding (positive control).</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1 (ids = the runner's Check names). The two fixture units are in tests\dltester\areas\t4ds2\fixtures (deadifdef_*.txt); markers MARK_LIVE / MARK_DEAD / MARK_NOTTAKEN / MARK_ELSE are resolved to line numbers at run time. Every engine call is a SPAWNED engine (`lint &lt;file&gt; --quiet`, stdout and stderr merged as the runner's 2&gt;&amp;1). Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_dead_ifdef.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2LintDeadIfdefTest = class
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
    procedure T1DeadIfdefCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  DLT.T4ds2.Common;

const
  ID_DEAD = 'HAZARD: a finding inside a never-taken {$IFDEF} is NOT reported';
  ID_NOTTAKEN = 'HAZARD: nor is one inside the not-taken half of an {$IFDEF}/{$ELSE}';
  ID_ELSE = 'HAZARD: the TAKEN {$ELSE} branch IS linted';
  ID_LIVE = 'CONTROL: the same shape in ordinary LIVE code fires';
  ID_RAW_DEAD = '--no-preprocess brings the dead-branch finding BACK';
  ID_RAW_LIVE = 'and still reports the live one';
  ID_PLAIN_SAME = 'a directive-free file lints identically with and without --no-preprocess';
  ID_PLAIN_FINDS = 'POSITIVE CONTROL: that file did produce a finding';

/// <summary>The runner's FiredAt: a with-multiple-items finding of uDeadIfdef.pas at that line.</summary>
function FiredAt(const pText: string; pLine: Integer): Boolean;
begin
  Result:= False;
  var Needle: string:= 'uDeadIfdef.pas:' + IntToStr(pLine) + ':';
  for var L: string in pText.Split([#10]) do
    if L.ToLower.Contains(Needle.ToLower) and L.ToLower.Contains('with-multiple-items') then
      Exit(True);
end;

/// <summary>The runner's LineOf: 1-based line holding a marker.</summary>
function LineOf(const pLines: TArray<string>; const pMarker: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pMarker) then
      Exit(I + 1);
end;

procedure TDLT4ds2LintDeadIfdefTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds2deadifdef');
  try
    TT4s2.PutFix(Fx, 'deadifdef_uDeadIfdef.pas.txt', 'uDeadIfdef.pas');
    TT4s2.PutFix(Fx, 'deadifdef_uPlainSibling.pas.txt', 'uPlainSibling.pas');
    var Lines: TArray<string>:= Fx.Text('uDeadIfdef.pas').Split([#10]);
    var LLive: Integer:= LineOf(Lines, 'MARK_LIVE');
    var LDead: Integer:= LineOf(Lines, 'MARK_DEAD');
    var LNotTaken: Integer:= LineOf(Lines, 'MARK_NOTTAKEN');
    var LElse: Integer:= LineOf(Lines, 'MARK_ELSE');
    var Main: string:= Fx.P('uDeadIfdef.pas');
    var Plain: string:= Fx.P('uPlainSibling.pas');
    var Out1: string:= TT3.Go(Fx, ['lint', Main, '--quiet']).Both;
    var OutRaw: string:= TT3.Go(Fx, ['lint', Main, '--no-preprocess', '--quiet']).Both;
    var PlainA: string:= TT3.Go(Fx, ['lint', Plain, '--quiet']).Both;
    var PlainB: string:= TT3.Go(Fx, ['lint', Plain, '--no-preprocess', '--quiet']).Both;
    FRec.Add(ID_DEAD, not FiredAt(Out1, LDead), 'line ' + IntToStr(LDead));
    FRec.Add(ID_NOTTAKEN, not FiredAt(Out1, LNotTaken), 'line ' + IntToStr(LNotTaken));
    FRec.Add(ID_ELSE, FiredAt(Out1, LElse), 'line ' + IntToStr(LElse) + ' -- red before the fix: the grammar kept the IFDEF half and dropped this one');
    FRec.Add(ID_LIVE, FiredAt(Out1, LLive), 'line ' + IntToStr(LLive));
    FRec.Add(ID_RAW_DEAD, FiredAt(OutRaw, LDead), 'line ' + IntToStr(LDead));
    FRec.Add(ID_RAW_LIVE, FiredAt(OutRaw, LLive), 'line ' + IntToStr(LLive));
    FRec.Add(ID_PLAIN_SAME, PlainA = PlainB, 'any difference means the transform is doing something to files it should not touch');
    FRec.Add(ID_PLAIN_FINDS, PlainA.ToLower.Contains('with-multiple-items'), 'two empty outputs would satisfy the equality for the wrong reason');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds2LintDeadIfdefTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2LintDeadIfdefTest.T1DeadIfdefCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DeadIfdefCheck', [ID_DEAD, ID_NOTTAKEN, ID_ELSE, ID_LIVE, ID_RAW_DEAD, ID_RAW_LIVE, ID_PLAIN_SAME, ID_PLAIN_FINDS]);
  TDUnitX.RegisterTestFixture(TDLT4ds2LintDeadIfdefTest);

end.
