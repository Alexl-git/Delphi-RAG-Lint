unit DLT.T4cs3.MarkerMetricScope;

/// <summary>Twin of run_marker_metric_scope.ps1: a dl:ok on a WHOLE-ROUTINE METRIC rule (too-many-exit-points) is bound to the metric, not to one line: the writer and the checker agree on the new hash input; growing the metric from 6 to 7 exits makes the marker stale (message names the live metric 7 and prints the exact `allow --fix-line` remedy); a body edit that does NOT move the metric stays silent; a line-scope rule (self-assignment) in the same file is untouched; the printed remedy refreshes the marker in place; and `allow` REFUSES (exit 2) a line with no metric finding without writing anything.</summary>
/// <remarks>26 runner checks -> 26 tests, 1:1 (ids = the runner Check names). A probe unit is written into the scratch folder; spawned hermetic `lint <file>` and `allow <file> --fix-line --fix-rule --apply` calls, stdout only (the runner drops stderr records). Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_marker_metric_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3MarkerMetricScopeTest = class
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
    procedure T1MarkerMetricScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4cs3.Common;

const
  ID_FIRES = 'the rule fires on the 6-exit routine';
  ID_ANCHOR = 'and it anchors on the header line';
  ID_QUOTES = 'and the message quotes the metric';
  ID_ALLOW1 = 'allow --apply succeeds';
  ID_ONEMARK = 'exactly one dl:ok marker was written';
  ID_SUPP = 'and the finding is now suppressed';
  ID_AGAIN = 'the finding is reported again';
  ID_STALE = 'AND the marker is reported stale';
  ID_LIVE = 'the stale message names the LIVE metric (7)';
  ID_REMEDY = 'and prints the exact re-record command';
  ID_REALLOW = 'the routine can be allowed again';
  ID_CHURN = 'still suppressed -- a metric-bound hash ignores body churn';
  ID_NOHINT = 'and no stale hint was emitted';
  ID_SELF_FIRES = 'self-assignment fires before its marker';
  ID_SELF_LINE = 'the self-assignment line was located';
  ID_SELF_ALLOW = 'allow works on a line-scope rule';
  ID_SELF_SUPP = 'and it is suppressed, exactly as before this change';
  ID_STALE2 = 'the grown routine is stale again';
  ID_HINT_LINE = 'the hint names a line to re-record on';
  ID_VERBATIM = 'the printed remedy succeeds verbatim';
  ID_REFRESHED = 'the marker was REFRESHED, not duplicated';
  ID_CLEAN = 'and the re-lint is clean';
  ID_BODY_LINE = 'a non-header body line was located';
  ID_REFUSED = 'it exits 2 rather than writing an unverifiable marker';
  ID_WHY = 'and says why';
  ID_NOTHING = 'CONTROL: nothing was written -- still one marker';
  RULE = 'too-many-exit-points';
  HEADER_LINE = 10;
  EXIT_SIX = '  if A = 6 then begin Result:= ''six'';   Exit; end;';
  EXIT_SEVEN = '  if A = 7 then begin Result:= ''seven''; Exit; end;';
  PROBE: array[0..25] of string = ('unit uT3Probe;', '', 'interface', '', 'function Pick(const A: Integer): string;', 'procedure Nudge(var B: Integer);',
    '', 'implementation', '', 'function Pick(const A: Integer): string;', 'begin', '  Result:= '''';',
    '  if A = 1 then begin Result:= ''one'';   Exit; end;', '  if A = 2 then begin Result:= ''two'';   Exit; end;',
    '  if A = 3 then begin Result:= ''three''; Exit; end;', '  if A = 4 then begin Result:= ''four'';  Exit; end;',
    '  if A = 5 then begin Result:= ''five'';  Exit; end;', EXIT_SIX, 'end;', '', 'procedure Nudge(var B: Integer);', 'begin', '  B:= B;', 'end;', '', 'end.');

/// <summary>Writes the probe text (CRLF, plus a final CRLF).</summary>
procedure WriteProbe(const pPas, pText: string);
begin
  TFile.WriteAllText(pPas, pText + #13#10, TEncoding.ASCII);
end;

/// <summary>Stdout of `lint probe [extra]` with LF line ends.</summary>
function Lint(pFx: TC4Fx; const pPas: string; const pExtra: array of string): string;
begin
  var A: TArray<string>:= ['lint', pPas];
  for var E: string in pExtra do
    A:= A + [E];
  Result:= TT4cs3.Eng(pFx, A).StdOut.Replace(#13#10, #10);
end;

/// <summary>`allow probe --fix-line L --fix-rule R --apply`; returns stdout, the exit code in pCode.</summary>
function Allow(pFx: TC4Fx; const pPas: string; pLine: Integer; const pRule: string; out pCode: Integer): string;
begin
  var R: TDLProcResult:= TT4cs3.Eng(pFx, ['allow', pPas, '--fix-line', IntToStr(pLine), '--fix-rule', pRule, '--apply']);
  pCode:= R.ExitCode;
  Result:= R.StdOut.Replace(#13#10, #10);
end;

/// <summary>The probe lines that carry a dl:ok marker.</summary>
function Markers(const pPas: string; const pOnlyRule: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in TFile.ReadAllLines(pPas) do
    if L.Contains('dl:ok') and (pOnlyRule.IsEmpty or L.Contains(pOnlyRule)) then
      Result:= Result + [L];
end;

/// <summary>1-based line of the first probe line matching a pattern; 0 when none.</summary>
function FirstLine(const pPas, pPattern: string): Integer;
begin
  Result:= 0;
  var Ls: TArray<string>:= TFile.ReadAllLines(pPas);
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], pPattern, [roIgnoreCase]) then
      Exit(I + 1);
end;

/// <summary>The probe file with the seventh exit added after the sixth.</summary>
procedure Grow(const pPas: string);
begin
  TFile.WriteAllText(pPas, TFile.ReadAllText(pPas).Replace(EXIT_SIX, EXIT_SIX + #13#10 + EXIT_SEVEN), TEncoding.ASCII);
end;

procedure TDLT4cs3MarkerMetricScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3metric');
  try
    var Pas: string:= Fx.P('uT3Probe.pas');
    var Six: string:= string.Join(#13#10, PROBE);
    var Code: Integer;
    // 1. known-firing
    WriteProbe(Pas, Six);
    var R: string:= Lint(Fx, Pas, ['--rule', RULE]);
    FRec.Add(ID_FIRES, TT4cs3.Rx(R, RULE), R);
    FRec.Add(ID_ANCHOR, TT4cs3.Rx(R, ':' + IntToStr(HEADER_LINE) + ':'), 'expected line ' + IntToStr(HEADER_LINE));
    FRec.Add(ID_QUOTES, TT4cs3.Rx(R, 'has 6 Exit statements'));
    // 2. writer and checker agree
    var A: string:= Allow(Fx, Pas, HEADER_LINE, RULE, Code);
    FRec.Add(ID_ALLOW1, Code = 0, 'exit=' + IntToStr(Code) + ' ' + Trim(A));
    FRec.Add(ID_ONEMARK, Length(Markers(Pas, '')) = 1, 'markers=' + IntToStr(Length(Markers(Pas, ''))));
    R:= Lint(Fx, Pas, ['--rule', RULE]);
    FRec.Add(ID_SUPP, TT4cs3.Rx(R, '0 finding'), Trim(R));
    // 3. the metric grows, the declaration does not
    Grow(Pas);
    R:= Lint(Fx, Pas, []);
    FRec.Add(ID_AGAIN, TT4cs3.Rx(R, RULE + ': Routine has 7'), R);
    FRec.Add(ID_STALE, TT4cs3.Rx(R, 'review-marker-stale'));
    FRec.Add(ID_LIVE, TT4cs3.Rx(R, 'now measures 7'));
    FRec.Add(ID_REMEDY, TT4cs3.Rx(R, 'allow --fix-line ' + IntToStr(HEADER_LINE) + ' --fix-rule ' + RULE));
    // 4. design pin: a body edit that does not move the metric stays silent
    WriteProbe(Pas, Six.Replace('''three''', '''THREE''').Replace('  Result:= '''';', '  // an added comment'#13#10'  Result:= '''';'));
    A:= Allow(Fx, Pas, HEADER_LINE, RULE, Code);
    FRec.Add(ID_REALLOW, Code = 0, 'exit=' + IntToStr(Code));
    TFile.WriteAllText(Pas, TFile.ReadAllText(Pas).Replace('''five''', '''FIVE'''), TEncoding.ASCII);
    R:= Lint(Fx, Pas, ['--rule', RULE]);
    FRec.Add(ID_CHURN, not TT4cs3.Rx(R, RULE + ': Routine has'), Trim(R));
    FRec.Add(ID_NOHINT, not TT4cs3.Rx(R, 'review-marker-stale'));
    // 5. neighbour: a line-scope rule in the same file is untouched
    R:= Lint(Fx, Pas, ['--rule', 'self-assignment']);
    FRec.Add(ID_SELF_FIRES, TT4cs3.Rx(R, 'self-assignment'), Trim(R));
    var SelfLine: Integer:= FirstLine(Pas, '^\s*B:=\s*B;');
    FRec.Add(ID_SELF_LINE, SelfLine > 0, 'line=' + IntToStr(SelfLine));
    if SelfLine > 0 then
    begin
      A:= Allow(Fx, Pas, SelfLine, 'self-assignment', Code);
      FRec.Add(ID_SELF_ALLOW, Code = 0, 'exit=' + IntToStr(Code) + ' ' + Trim(A));
      R:= Lint(Fx, Pas, ['--rule', 'self-assignment']);
      FRec.Add(ID_SELF_SUPP, not TT4cs3.Rx(R, 'self-assignment: ''X := X'''), Trim(R));
    end;
    // 6. round trip: the printed remedy refreshes the marker in place
    Grow(Pas);
    R:= Lint(Fx, Pas, ['--rule', RULE]);
    var Stale: string:= '';
    for var L: string in R.Split([#10]) do
      if (Stale = '') and TT4cs3.Rx(L, 'review-marker-stale') then
        Stale:= L;
    FRec.Add(ID_STALE2, Stale <> '', Trim(R));
    var Remedy: Integer:= 0;
    var M: TMatch:= TRegEx.Match(Stale, 'allow --fix-line (\d+)');
    if M.Success then
      Remedy:= StrToInt(M.Groups[1].Value);
    FRec.Add(ID_HINT_LINE, Remedy > 0, 'line=' + IntToStr(Remedy));
    if Remedy > 0 then
    begin
      A:= Allow(Fx, Pas, Remedy, RULE, Code);
      FRec.Add(ID_VERBATIM, Code = 0, 'exit=' + IntToStr(Code) + ' ' + Trim(A));
      var Mk: TArray<string>:= Markers(Pas, RULE);
      FRec.Add(ID_REFRESHED, (Length(Mk) = 1) and (TRegEx.Matches(Mk[0], RULE + '@').Count = 1), 'markers=' + IntToStr(Length(Mk)));
      R:= Lint(Fx, Pas, ['--rule', RULE]);
      FRec.Add(ID_CLEAN, not TT4cs3.Rx(R, RULE + ': Routine has') and not TT4cs3.Rx(R, 'review-marker-stale'), Trim(R));
    end;
    // 7. allow refuses a line with no metric finding
    var BodyLine: Integer:= FirstLine(Pas, 'if A = 3 then');
    FRec.Add(ID_BODY_LINE, BodyLine > 0, 'line=' + IntToStr(BodyLine));
    if BodyLine > 0 then
    begin
      A:= Allow(Fx, Pas, BodyLine, RULE, Code);
      FRec.Add(ID_REFUSED, Code = 2, 'exit=' + IntToStr(Code));
      FRec.Add(ID_WHY, TT4cs3.Rx(A, 'whole-routine metric rule'), Trim(A));
      FRec.Add(ID_NOTHING, Length(Markers(Pas, RULE)) = 1, 'markers=' + IntToStr(Length(Markers(Pas, RULE))));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3MarkerMetricScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3MarkerMetricScopeTest.T1MarkerMetricScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MarkerMetricScopeCheck', [
    ID_FIRES,
    ID_ANCHOR,
    ID_QUOTES,
    ID_ALLOW1,
    ID_ONEMARK,
    ID_SUPP,
    ID_AGAIN,
    ID_STALE,
    ID_LIVE,
    ID_REMEDY,
    ID_REALLOW,
    ID_CHURN,
    ID_NOHINT,
    ID_SELF_FIRES,
    ID_SELF_LINE,
    ID_SELF_ALLOW,
    ID_SELF_SUPP,
    ID_STALE2,
    ID_HINT_LINE,
    ID_VERBATIM,
    ID_REFRESHED,
    ID_CLEAN,
    ID_BODY_LINE,
    ID_REFUSED,
    ID_WHY,
    ID_NOTHING]);
  TDUnitX.RegisterTestFixture(TDLT4cs3MarkerMetricScopeTest);

end.