unit DLT.T4bs5.Int14AllowMovedReason;

/// <summary>Twin of run_v152_INT14_allow_moved_reason.ps1 (1.52 INT14 tail): `allow --apply` keeps the human-written reason of a marker it MOVES from a continuation line to the anchor line (the REVIEWED stamp is dropped with a note; an unstamped reason is carried verbatim without a note); a stale marker on its own line keeps its reason and loses its stamp; another rule's stamped marker is kept when a new rule is added; `allow --reason` replaces the reason of a stale or an old-stamped current marker, and the same --reason again is a byte-identical no-op.</summary>
/// <remarks>Same 17 checks as the runner. Fixtures are written into the scratch folder (CRLF, the `S := S + ...` concat-in-loop shape of the runner); stamps are computed from today's date as in the runner. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_INT14_allow_moved_reason.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5Int14AllowMovedReasonTest = class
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
    procedure T1Int14AllowMovedReasonCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.DateUtils,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

type
  /// <summary>One `allow --apply` run: output and file lines.</summary>
  TAllow = record
    Out: string;
    Lines: TArray<string>;
  end;

/// <summary>Writes the fixture unit and returns its path.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pName">Unit name.</param>
/// <param name="pL1">Line 20 text.</param>
/// <param name="pL2">Line 21 text.</param>
/// <returns>The path.</returns>
function NewFixture(pFx: TC4Fx; const pName, pL1, pL2: string): string;
begin
  var T: string:= 'unit ' + pName + ';'#13#10#13#10'interface'#13#10#13#10'procedure P;'#13#10#13#10'implementation'#13#10#13#10'uses'#13#10 +
    '  System.SysUtils;'#13#10#13#10'procedure P;'#13#10'var'#13#10'  I: Integer;'#13#10'  S: string;'#13#10'begin'#13#10 +
    '  S := '''';'#13#10'  for I := 0 to 999 do'#13#10'  begin'#13#10 + pL1 + #13#10 + pL2 + #13#10'  end;'#13#10'end;'#13#10#13#10'end.'#13#10;
  Result:= pFx.P(pName + '.pas');
  TFile.WriteAllText(Result, T, TEncoding.ASCII);
end;

/// <summary>Reads a file as lines (CRLF or LF).</summary>
/// <param name="pPath">The file.</param>
/// <returns>The lines.</returns>
function ReadLines(const pPath: string): TArray<string>;
begin
  Result:= TFile.ReadAllLines(pPath);
end;

/// <summary>allow &lt;path&gt; --fix-line 20 --fix-rule concat-in-loop --apply [extra].</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pPath">The unit.</param>
/// <param name="pExtra">Extra arguments.</param>
/// <returns>Output and the lines of the file afterwards.</returns>
function InvokeAllow(pFx: TC4Fx; const pPath: string; const pExtra: array of string): TAllow;
begin
  var A: TArray<string>:= ['allow', pPath, '--fix-line', '20', '--fix-rule', 'concat-in-loop', '--apply'];
  for var S: string in pExtra do
    A:= A + [S];
  Result.Out:= TT3.Go(pFx, A).Both;
  Result.Lines:= ReadLines(pPath);
end;

/// <summary>Plain lint output lines mentioning the given rules.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pPath">The unit.</param>
/// <param name="pEnable">Extra --enable rule ('' for none).</param>
/// <param name="pPattern">Line filter regex.</param>
/// <returns>The matching lines.</returns>
function LintLines(pFx: TC4Fx; const pPath, pEnable, pPattern: string): TArray<string>;
begin
  Result:= nil;
  var A: TArray<string>:= ['lint', pPath];
  if pEnable <> '' then
    A:= A + ['--enable', pEnable];
  for var L: string in TT3.Go(pFx, A).Both.Split([#10]) do
    if TT4s.Rx(L, pPattern) then
      Result:= Result + [L.TrimRight([#13])];
end;

/// <summary>Line n (1-based) of an allow run, or '' when absent.</summary>
/// <param name="pR">The run.</param>
/// <param name="pN">Line number.</param>
/// <returns>The line.</returns>
function LineN(const pR: TAllow; pN: Integer): string;
begin
  Result:= (if pN <= Length(pR.Lines) then pR.Lines[pN - 1] else '');
end;

procedure TDLT4bs5Int14AllowMovedReasonTest.SetupFixture;
const
  AnchorLine = 20;
  NextLine = 21;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5int14');
  try
    var Stamp: string:= 'REVIEWED ' + FormatDateTime('yyyy-mm-dd', IncDay(Now, -3));  // dl:ok magic-literal@efd7 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    var Today: string:= 'REVIEWED ' + FormatDateTime('yyyy-mm-dd', Now);
    var P: string:= NewFixture(Fx, 'MovedStamped', '    S := S +', '      IntToStr(I); // dl:ok concat-in-loop -- ' + Stamp + ' bounded by the 4-pass loop');
    var R: TAllow:= InvokeAllow(Fx, P, []);
    FRec.Add('M1 marker moved to the anchor line', TT4s.Rx(LineN(R, AnchorLine), 'dl:ok concat-in-loop@[0-9a-f]{4}'), LineN(R, AnchorLine));
    FRec.Add('M1 continuation line no longer carries the marker', not TT4s.Rx(LineN(R, NextLine), 'dl:ok'), LineN(R, NextLine));
    FRec.Add('M1 reason text survives the move', TT4s.Rx(LineN(R, AnchorLine), '-- bounded by the 4-pass loop$'), LineN(R, AnchorLine));
    FRec.Add('M1 REVIEWED stamp dropped (re-hash is not a re-review)', not TT4s.Rx(LineN(R, AnchorLine), 'REVIEWED'), LineN(R, AnchorLine));
    FRec.Add('M1 note names the dropped stamp', TT4s.Rx(R.Out, 'REVIEWED stamp was dropped'), R.Out);
    var F: TArray<string>:= LintLines(Fx, P, '', 'concat-in-loop|review-marker-stale');
    FRec.Add('M1 lint: finding suppressed, marker not stale', Length(F) = 0, string.Join(' | ', F));
    P:= NewFixture(Fx, 'MovedPlain', '    S := S +', '      IntToStr(I); // dl:ok concat-in-loop -- bounded, four passes');
    R:= InvokeAllow(Fx, P, []);
    FRec.Add('M2 reason carried verbatim', TT4s.Rx(LineN(R, AnchorLine), 'dl:ok concat-in-loop@[0-9a-f]{4} -- bounded, four passes$'), LineN(R, AnchorLine));
    FRec.Add('M2 no stamp note when there was no stamp', not TT4s.Rx(R.Out, 'REVIEWED stamp was dropped'), R.Out);
    P:= NewFixture(Fx, 'StaleOwnLine', '    S := S + IntToStr(I); // dl:ok concat-in-loop@ffff -- ' + Stamp + ' bounded', '');
    R:= InvokeAllow(Fx, P, []);
    FRec.Add('C1 stale re-hash keeps the reason', TT4s.Rx(LineN(R, AnchorLine), 'concat-in-loop@[0-9a-f]{4} -- bounded$'), LineN(R, AnchorLine));
    FRec.Add('C1 stale re-hash drops the stamp with a note', not TT4s.Rx(LineN(R, AnchorLine), 'REVIEWED') and TT4s.Rx(R.Out, 'REVIEWED stamp was dropped'), R.Out);
    P:= NewFixture(Fx, 'OtherRule', '    S := S + IntToStr(I); // dl:ok other-rule@abcd -- ' + Stamp + ' other reason', '');
    R:= InvokeAllow(Fx, P, []);
    FRec.Add('C2 other rule stamp kept, new rule appended', TT4s.Rx(LineN(R, AnchorLine), 'other-rule@abcd, concat-in-loop@[0-9a-f]{4} -- ' + Stamp + ' other reason$'), LineN(R, AnchorLine));
    P:= NewFixture(Fx, 'RestampStale', '    S := S + IntToStr(I); // dl:ok concat-in-loop@ffff -- ' + Stamp + ' bounded', '');
    R:= InvokeAllow(Fx, P, ['--reason', Today + ' bounded, re-read after the move']);
    FRec.Add('R1 --reason re-hashes and writes the new reason with its stamp', TT4s.Rx(LineN(R, AnchorLine), 'concat-in-loop@[0-9a-f]{4} -- ' + Today + ' bounded, re-read after the move$'), LineN(R, AnchorLine));
    FRec.Add('R1 no stamp-dropped note when --reason re-stamps', not TT4s.Rx(R.Out, 'REVIEWED stamp was dropped'), R.Out);
    P:= NewFixture(Fx, 'RestampCurrent', '    S := S + IntToStr(I);', '');
    InvokeAllow(Fx, P, []);
    var Hashed: string:= ReadLines(P)[AnchorLine - 1];
    var Old: string:= 'REVIEWED ' + FormatDateTime('yyyy-mm-dd', IncDay(Now, -400));  // dl:ok large-magic-number@4030, magic-literal@4030 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    var Ls: TArray<string>:= ReadLines(P);
    Ls[AnchorLine - 1]:= Hashed + ' -- ' + Old + ' bounded';
    TFile.WriteAllText(P, string.Join(#13#10, Ls) + #13#10, TEncoding.ASCII);
    var Before: TArray<string>:= LintLines(Fx, P, 'review-marker-reason-unreviewed', 'review-marker-reason-unreviewed');
    FRec.Add('R2 control: the 400-day stamp is reported before the re-stamp', Length(Before) >= 1, string.Join(' | ', Before));
    R:= InvokeAllow(Fx, P, ['--reason', Today + ' bounded']);
    FRec.Add('R2 current marker re-stamped (hash kept, reason replaced)', LineN(R, AnchorLine) = Hashed + ' -- ' + Today + ' bounded', LineN(R, AnchorLine));
    var After: TArray<string>:= LintLines(Fx, P, 'review-marker-reason-unreviewed', 'review-marker-reason-unreviewed|concat-in-loop|review-marker-stale');
    FRec.Add('R2 after the re-stamp: no unreviewed, stale or concat finding', Length(After) = 0, string.Join(' | ', After));
    var Snap: string:= TFile.ReadAllText(P);
    InvokeAllow(Fx, P, ['--reason', Today + ' bounded']);
    FRec.Add('R3 re-running the same --reason leaves the file byte-identical', TFile.ReadAllText(P) = Snap);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5Int14AllowMovedReasonTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5Int14AllowMovedReasonTest.T1Int14AllowMovedReasonCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Int14AllowMovedReasonCheck', ['M1 marker moved to the anchor line', 'M1 continuation line no longer carries the marker',
    'M1 reason text survives the move', 'M1 REVIEWED stamp dropped (re-hash is not a re-review)', 'M1 note names the dropped stamp',
    'M1 lint: finding suppressed, marker not stale', 'M2 reason carried verbatim', 'M2 no stamp note when there was no stamp',
    'C1 stale re-hash keeps the reason', 'C1 stale re-hash drops the stamp with a note', 'C2 other rule stamp kept, new rule appended',
    'R1 --reason re-hashes and writes the new reason with its stamp', 'R1 no stamp-dropped note when --reason re-stamps',
    'R2 control: the 400-day stamp is reported before the re-stamp', 'R2 current marker re-stamped (hash kept, reason replaced)',
    'R2 after the re-stamp: no unreviewed, stale or concat finding', 'R3 re-running the same --reason leaves the file byte-identical']);
  TDUnitX.RegisterTestFixture(TDLT4bs5Int14AllowMovedReasonTest);

end.
