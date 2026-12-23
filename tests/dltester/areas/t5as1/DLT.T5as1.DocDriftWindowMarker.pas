unit DLT.T5as1.DocDriftWindowMarker;

/// <summary>doc-drift on stale "(+N more)" fact windows: grown, shifted and closed windows are fixable, foreign, hidden-loss, pushed-out, store-order and confidence-only windows are reported but refused, and --fix rewrites only the fixable ones (run_doc_drift_window_marker.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_drift_window_marker.ps1 (51 tests, one per Check). Category t5as1. The runner's fixture is generated; the twin generates the same units with the same names.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5as1.Common;

type
  /// <summary>Window-marker drift on the generated Prod project (run_doc_drift_window_marker.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as1')]
  TDLT5as1DocDriftWindowMarkerTest = class
  strict private
    FWork: string;
    FRec: TT5Rec;
  public
    /// <summary>Generates the project and drives every phase once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('setup: project index built', 'c01')]
    [TestCase('setup: fact blocks written', 'c02')]
    [TestCase('FIXTURE: Target block carries a (+1 more) window', 'c03')]
    [TestCase('FIXTURE: the foreign window landed in Target2 block', 'c04')]
    [TestCase('FIXTURE: Target4 engine-written block is un-windowed', 'c05')]
    [TestCase('FIXTURE: the hidden window landed in Target4 block', 'c06')]
    [TestCase('FIXTURE: GoMixed engine window is K1..K5 (+1 more), unverified A1 hidden', 'c07')]
    [TestCase('FIXTURE: GoFlat engine list is whole and marks A2 unverified', 'c08')]
    [TestCase('FIXTURE: the store-order window landed in GoMixed block', 'c09')]
    [TestCase('FIXTURE: the plain-A2 window landed in GoFlat block', 'c10')]
    [TestCase('FIXTURE: Target3 stored window ends at S6 (+1 more)', 'c11')]
    [TestCase('FIXTURE: Target5 stored window ends at U5 (+1 more)', 'c12')]
    [TestCase('FIXTURE: Target6 stored window ends at P6 (+2 more)', 'c13')]
    [TestCase('setup: reindexed after the new caller', 'c14')]
    [TestCase('FIXTURE: the fresh render carries (+2 more)', 'c15')]
    [TestCase('FIXTURE: the fresh render keeps C5 as the last visible entry', 'c16')]
    [TestCase('FIXTURE: Target3 fresh window shifted to S5 (+2 more)', 'c17')]
    [TestCase('FIXTURE: Target5 fresh render is un-windowed and ends at U6', 'c18')]
    [TestCase('FIXTURE: Target6 fresh window is P1..P5 (+1 more)', 'c19')]
    [TestCase('CASE-WINDOW a grown window is reported', 'c20')]
    [TestCase('CASE-WINDOW a grown window is FIXABLE', 'c21')]
    [TestCase('CASE-WINDOW no not-auto-fixed refusal', 'c22')]
    [TestCase('CONTROL-FOREIGN the foreign window is not reported (2.4 O-FP1: the index cannot vouch)', 'c23')]
    [TestCase('CONTROL-FOREIGN the foreign window is NOT fixable', 'c24')]
    [TestCase('CONTROL-FOREIGN no not-auto-fixed refusal (nothing reported)', 'c25')]
    [TestCase('CASE-SHIFT a shifted window is reported', 'c26')]
    [TestCase('CASE-SHIFT a shifted window is FIXABLE', 'c27')]
    [TestCase('CASE-SHIFT no not-auto-fixed refusal', 'c28')]
    [TestCase('CASE-UNWINDOWED a window that closed on a visible drop is reported', 'c29')]
    [TestCase('CASE-UNWINDOWED a window that closed on a visible drop is FIXABLE', 'c30')]
    [TestCase('CASE-UNWINDOWED no not-auto-fixed refusal', 'c31')]
    [TestCase('CASE-HIDDEN-LOSS a shrunken hidden window is not reported (2.4 O-FP1)', 'c32')]
    [TestCase('CASE-HIDDEN-LOSS a shrunken hidden window is NOT fixable', 'c33')]
    [TestCase('CASE-HIDDEN-LOSS no not-auto-fixed refusal (nothing reported)', 'c34')]
    [TestCase('CASE-PUSHED-OUT a pushed-out window with a hidden loss is not reported (2.4 O-FP1)', 'c35')]
    [TestCase('CASE-PUSHED-OUT a pushed-out window with a hidden loss is NOT fixable', 'c36')]
    [TestCase('CASE-PUSHED-OUT no not-auto-fixed refusal (nothing reported)', 'c37')]
    [TestCase('CASE-STORE-ORDER a store-order window with a hidden loss is not reported (2.4 O-FP1)', 'c38')]
    [TestCase('CASE-STORE-ORDER a store-order window with a hidden loss is NOT fixable', 'c39')]
    [TestCase('CASE-STORE-ORDER no not-auto-fixed refusal (nothing reported)', 'c40')]
    [TestCase('CASE-CONFIDENCE a confidence-only difference with a hidden loss is not reported (2.4 O-FP1)', 'c41')]
    [TestCase('CASE-CONFIDENCE a confidence-only difference with a hidden loss is NOT fixable', 'c42')]
    [TestCase('CASE-CONFIDENCE no not-auto-fixed refusal (nothing reported)', 'c43')]
    [TestCase('FIX --fix --apply rewrote Target window to (+2 more)', 'c44')]
    [TestCase('FIX --fix --apply kept the foreign entry in Target2 block', 'c45')]
    [TestCase('FIX --fix --apply shifted Target3 window to S1..S5 (+2 more)', 'c46')]
    [TestCase('FIX --fix --apply kept Target4 hidden window', 'c47')]
    [TestCase('FIX --fix --apply closed Target5 window on U2..U6', 'c48')]
    [TestCase('FIX --fix --apply kept Target6 stored window', 'c49')]
    [TestCase('FIX --fix --apply kept GoMixed stored window', 'c50')]
    [TestCase('FIX --fix --apply kept GoFlat stored window', 'c51')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Doc1.Util;

type
  /// <summary>One generated caller: its name and the routine it calls ('' = empty body).</summary>
  TCaller = record
    Name: string;
    Call: string;
  end;

/// <summary>Writes lines as 7-bit ASCII text with CRLF after every line.</summary>
procedure WriteLines(const pPath: string; const pLines: TList<string>);
begin
  TFile.WriteAllText(pPath, string.Join(#13#10, pLines.ToArray) + #13#10, TEncoding.ASCII);
end;

/// <summary>uCallers: n callers C1..Cn of Target, plus D1 calling Target2.</summary>
procedure WriteCallers(const pPath: string; pN: Integer);
begin
  var L: TList<string>:= TList<string>.Create;
  try
    L.AddRange(['unit uCallers;', 'interface']);
    for var I: Integer:= 1 to pN do
      L.Add('procedure C' + IntToStr(I) + ';');
    L.AddRange(['procedure D1;', 'implementation', 'uses uTarget;']);
    for var I: Integer:= 1 to pN do
      L.Add('procedure C' + IntToStr(I) + '; begin Target; end;');
    L.AddRange(['procedure D1; begin Target2; end;', 'end.']);
    WriteLines(pPath, L);
  finally
    L.Free;
  end;
end;

/// <summary>The (name, call) pairs of uCallers2 before and after the new callers.</summary>
function Callers2Pairs(pAfter: Boolean): TArray<TCaller>;  // dl:ok boolean-flag-parameter@f3a7 -- REVIEWED 2026-12-07 DTEST5A: two fixed call shapes mirrored from the runner
  procedure Add(const pName, pCall: string);
  begin
    var P: TCaller;
    P.Name:= pName;
    P.Call:= pCall;
    Result:= Result + [P];
  end;
begin
  Result:= nil;
  if pAfter then Add('S1', 'Target3');
  for var I: Integer:= 2 to 7 do  // dl:ok magic-literal@fc20 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
    Add('S' + IntToStr(I), 'Target3');
  for var I: Integer:= 1 to 5 do  // dl:ok magic-literal@fce9 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
    Add('H' + IntToStr(I), 'Target4');
  Add('U1', if pAfter then '' else 'Target5');
  for var I: Integer:= 2 to 6 do  // dl:ok magic-literal@6538 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
    Add('U' + IntToStr(I), 'Target5');
  if pAfter then Add('P1', 'Target6');
  for var I: Integer:= 2 to 8 do  // dl:ok magic-literal@a4f1 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
    Add('P' + IntToStr(I), if pAfter and (I >= 7) then '' else 'Target6');  // dl:ok magic-literal@7479 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
end;

/// <summary>uCallers2 from the pairs.</summary>
procedure WriteCallers2(const pPath: string; const pPairs: TArray<TCaller>);
begin
  var L: TList<string>:= TList<string>.Create;
  try
    L.AddRange(['unit uCallers2;', 'interface']);
    for var P: TCaller in pPairs do
      L.Add('procedure ' + P.Name + ';');
    L.AddRange(['implementation', 'uses uTarget;']);
    for var P: TCaller in pPairs do
      L.Add('procedure ' + P.Name + '; begin ' + (if P.Call <> '' then P.Call + '; ' else '') + 'end;');
    L.Add('end.');
    WriteLines(pPath, L);
  finally
    L.Free;
  end;
end;

/// <summary>uCallers3: unverified A-callers through an interface-typed receiver, K-callers through TTgt.</summary>
procedure WriteCallers3(const pPath: string);
begin
  var L: TList<string>:= TList<string>.Create;
  try
    var Names: TArray<string>:= ['A1', 'K1', 'K2', 'K3', 'K4', 'K5', 'A2', 'B2', 'C2', 'D2', 'E2'];
    L.AddRange(['unit uCallers3;', 'interface']);
    for var N: string in Names do
      L.Add('procedure ' + N + ';');
    L.AddRange(['implementation', 'uses uTarget;']);
    for var N: string in Names do
    begin
      var M: string:= if TRegEx.IsMatch(N, '^[AK]1$|^K') then 'GoMixed' else 'GoFlat';
      if N.StartsWith('A') then L.Add('procedure ' + N + '; var U: IUnknownThing; begin U.' + M + '; end;')
      else L.Add('procedure ' + N + '; var T: TTgt; begin T.' + M + '; end;');
    end;
    L.Add('end.');
    WriteLines(pPath, L);
  finally
    L.Free;
  end;
end;

/// <summary>uTarget: the routines every caller unit calls.</summary>
procedure WriteTarget(const pPath: string);
begin
  var L: TList<string>:= TList<string>.Create;
  try
    L.AddRange(['unit uTarget;', 'interface', 'type', '  TTgt = class', '    procedure GoMixed;', '    procedure GoFlat;', '  end;',
      'procedure Target;', 'procedure Target2;', 'procedure Target3;', 'procedure Target4;', 'procedure Target5;', 'procedure Target6;',
      'implementation', 'procedure Target; begin end;', 'procedure Target2; begin end;', 'procedure Target3; begin end;',
      'procedure Target4; begin end;', 'procedure Target5; begin end;', 'procedure Target6; begin end;',
      'procedure TTgt.GoMixed; begin end;', 'procedure TTgt.GoFlat; begin end;', 'end.']);
    WriteLines(pPath, L);
  finally
    L.Free;
  end;
end;

/// <summary>The doc-drift text of one symbol (stdout + stderr).</summary>
function Drift(const pQ, pDb, pWork: string): string;
begin
  Result:= TT5.Both(['doc-drift', '--qname', pQ, '--db', pDb], pWork);
end;

/// <summary>Records the three checks of one drift case: reported-or-silent, then fixable-or-not, then no refusal line.</summary>
/// <remarks>2.4 FPFIX24-8 P1 (REJUDGE24, owner ruling O-FP1): a block that names facts the index cannot vouch for (a foreign
/// unit, a hidden loss behind "(+N more)") is a limit of the index, not drift: doc-drift reports it no more. Every
/// not-fixable case here is such a block, so it is now SILENT (and prints no "not auto-fixed" refusal); a fixable case
/// is reported and FIXABLE, the positive control that the drift is still seen.</remarks>
procedure Case3(pRec: TT5Rec; const pFirst: Integer; const pText: string; pFixable: Boolean);
begin
  var T: string:= pText.Trim;
  pRec.Note('c' + Format('%.2d', [pFirst]), TD1.M(pText, 'ddFactsBlockStale') = pFixable, T);
  pRec.Note('c' + Format('%.2d', [pFirst + 1]), TD1.M(pText, '\[FIXABLE\]') = pFixable, T);
  pRec.Note('c' + Format('%.2d', [pFirst + 2]), not TD1.M(pText, 'not auto-fixed'), T);
end;

procedure TDLT5as1DocDriftWindowMarkerTest.SetupFixture;
begin
  FRec:= TT5Rec.Create;
  FWork:= TDLWorkDir.New('t5winmark');
  var Tgt: string:= FWork + '\uTarget.pas';
  var Db: string:= FWork + '\prod.sqlite';
  var Dpr: string:= FWork + '\Prod.dpr';
  WriteTarget(Tgt);
  WriteCallers(FWork + '\uCallers.pas', 6);  // dl:ok magic-literal@2d67 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
  WriteCallers2(FWork + '\uCallers2.pas', Callers2Pairs(False));
  WriteCallers3(FWork + '\uCallers3.pas');
  TFile.WriteAllText(Dpr, 'program Prod;'#13#10 +
    'uses uTarget in ''uTarget.pas'', uCallers in ''uCallers.pas'', uCallers2 in ''uCallers2.pas'', uCallers3 in ''uCallers3.pas'';'#13#10 +
    'begin'#13#10'end.'#13#10, TEncoding.ASCII);
  FRec.Note('c01', TD1.Spawn(['index', '--project', Dpr, '--db', Db], FWork).ExitCode = 0);
  FRec.Note('c02', TD1.Spawn(['document', '--unit', Tgt, '--db', Db, '--apply'], FWork).ExitCode = 0);
  var Blk: string:= TD1.BlockAbove(TD1.Lines(TD1.Get(Tgt)), '^procedure Target;');
  FRec.Note('c03', TD1.M(Blk, '\(\+1 more\)'), Blk);
  var Src: string:= TD1.Get(Tgt);
  var Src2: string:= TRegEx.Replace(Src, '(?m)^(///\s*<para>Called from: uCallers\.D1 \(uCallers\.pas\))(</para>)',
    '$1, uGone.Lost (uGone.pas) ? (+1 more)$2', [roIgnoreCase]);
  FRec.Note('c04', Src2 <> Src);
  var B4: string:= TD1.BlockAbove(TD1.Lines(Src), '^procedure Target4;');
  FRec.Note('c05', TD1.M(B4, 'uCallers2\.H5 \(uCallers2\.pas\)</para>') and not TD1.M(B4, 'more\)'), B4);
  var Src3: string:= TRegEx.Replace(Src2, '(?m)^(///\s*<para>Called from: uCallers2\.H1 [^<]*uCallers2\.H5 \(uCallers2\.pas\))(</para>)', '$1 (+2 more)$2', [roIgnoreCase]);
  FRec.Note('c06', Src3 <> Src2);
  var BM: string:= TD1.BlockAbove(TD1.Lines(Src), '^\s*procedure GoMixed;');
  FRec.Note('c07', TD1.M(BM, 'uCallers3\.K5 \(uCallers3\.pas\) \(\+1 more\)') and not TD1.M(BM, 'uCallers3\.A1'), BM);  // dl:ok duplicate-code@becc -- REVIEWED 2026-12-07 DTEST5A: twin check block mirrors the runner assertion shape
  var BF: string:= TD1.BlockAbove(TD1.Lines(Src), '^\s*procedure GoFlat;');
  FRec.Note('c08', TD1.M(BF, 'uCallers3\.A2 \(uCallers3\.pas\) \?') and not TD1.M(BF, 'more\)'), BF);
  var Src4: string:= TRegEx.Replace(Src3, '(?m)^(\s*///\s*<para>Called from: )uCallers3\.K1 [^<]*uCallers3\.K5 \(uCallers3\.pas\) \(\+1 more\)(</para>)',
    '$1uCallers3.A1 (uCallers3.pas), uCallers3.K1 (uCallers3.pas), uCallers3.K2 (uCallers3.pas), uCallers3.K3 (uCallers3.pas), uCallers3.K4 (uCallers3.pas) (+2 more)$2', [roIgnoreCase]);
  FRec.Note('c09', Src4 <> Src3);
  var Src5: string:= TRegEx.Replace(Src4, '(?m)^(\s*///\s*<para>Called from: )uCallers3\.A2 [^<]*uCallers3\.E2 \(uCallers3\.pas\)(</para>)',
    '$1uCallers3.A2 (uCallers3.pas), uCallers3.B2 (uCallers3.pas), uCallers3.C2 (uCallers3.pas), uCallers3.D2 (uCallers3.pas), uCallers3.E2 (uCallers3.pas) (+1 more)$2', [roIgnoreCase]);
  FRec.Note('c10', Src5 <> Src4);
  TFile.WriteAllText(Tgt, Src5, TEncoding.ASCII);
  var B3: string:= TD1.BlockAbove(TD1.Lines(TD1.Get(Tgt)), '^procedure Target3;');
  FRec.Note('c11', TD1.M(B3, 'uCallers2\.S6 \(uCallers2\.pas\) \(\+1 more\)'), B3);
  var B5: string:= TD1.BlockAbove(TD1.Lines(TD1.Get(Tgt)), '^procedure Target5;');
  FRec.Note('c12', TD1.M(B5, 'uCallers2\.U5 \(uCallers2\.pas\) \(\+1 more\)'), B5);
  var B6: string:= TD1.BlockAbove(TD1.Lines(TD1.Get(Tgt)), '^procedure Target6;');
  FRec.Note('c13', TD1.M(B6, 'uCallers2\.P6 \(uCallers2\.pas\) \(\+2 more\)'), B6);
  WriteCallers(FWork + '\uCallers.pas', 7);  // dl:ok magic-literal@a6c9 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
  WriteCallers2(FWork + '\uCallers2.pas', Callers2Pairs(True));
  FRec.Note('c14', TD1.Spawn(['index', '--project', Dpr, '--db', Db], FWork).ExitCode = 0);
  var Fresh: string:= TT5.Both(['document', '--qname', 'uTarget.Target', '--db', Db], FWork);
  FRec.Note('c15', TD1.M(Fresh, '\(\+2 more\)'), Fresh);
  FRec.Note('c16', TD1.M(Fresh, 'uCallers\.C5 \(uCallers\.pas\) \(\+2 more\)'), Fresh);
  var F3: string:= TT5.Both(['document', '--qname', 'uTarget.Target3', '--db', Db], FWork);
  FRec.Note('c17', TD1.M(F3, 'uCallers2\.S5 \(uCallers2\.pas\) \(\+2 more\)'), F3);
  var F5: string:= TT5.Both(['document', '--qname', 'uTarget.Target5', '--db', Db], FWork);
  FRec.Note('c18', TD1.M(F5, 'uCallers2\.U6 \(uCallers2\.pas\)') and not TD1.M(F5, 'more\)'), F5);
  var F6: string:= TT5.Both(['document', '--qname', 'uTarget.Target6', '--db', Db], FWork);
  FRec.Note('c19', TD1.M(F6, 'uCallers2\.P5 \(uCallers2\.pas\) \(\+1 more\)'), F6);
  Case3(FRec, 20, Drift('uTarget.Target', Db, FWork), True);  // dl:ok magic-literal@e52d -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
  Case3(FRec, 23, Drift('uTarget.Target2', Db, FWork), False);  // dl:ok large-magic-number@f644, magic-literal@f644 -- REVIEWED 2026-12-07 DTEST5A: fixture literal mirrored 1:1 from the runner; fixture literal or runner threshold mirrored 1:1 from the runner
  Case3(FRec, 26, Drift('uTarget.Target3', Db, FWork), True);  // dl:ok large-magic-number@ec23, magic-literal@ec23 -- REVIEWED 2026-12-07 DTEST5A: fixture literal mirrored 1:1 from the runner; fixture literal or runner threshold mirrored 1:1 from the runner
  Case3(FRec, 29, Drift('uTarget.Target5', Db, FWork), True);  // dl:ok large-magic-number@d37a, magic-literal@d37a -- REVIEWED 2026-12-07 DTEST5A: fixture literal mirrored 1:1 from the runner; fixture literal or runner threshold mirrored 1:1 from the runner
  Case3(FRec, 32, Drift('uTarget.Target4', Db, FWork), False);  // dl:ok magic-literal@3a3f -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
  Case3(FRec, 35, Drift('uTarget.Target6', Db, FWork), False);  // dl:ok large-magic-number@9948, magic-literal@9948 -- REVIEWED 2026-12-07 DTEST5A: fixture literal mirrored 1:1 from the runner; fixture literal or runner threshold mirrored 1:1 from the runner
  Case3(FRec, 38, Drift('uTarget.TTgt.GoMixed', Db, FWork), False);  // dl:ok large-magic-number@7090, magic-literal@7090 -- REVIEWED 2026-12-07 DTEST5A: fixture literal mirrored 1:1 from the runner; fixture literal or runner threshold mirrored 1:1 from the runner
  Case3(FRec, 41, Drift('uTarget.TTgt.GoFlat', Db, FWork), False);  // dl:ok large-magic-number@55a1, magic-literal@55a1 -- REVIEWED 2026-12-07 DTEST5A: fixture literal mirrored 1:1 from the runner; fixture literal or runner threshold mirrored 1:1 from the runner
  TD1.Spawn(['lint-all', '--db', Db, '--rule', 'doc-engine-refresh', '--fix', '--apply', '--no-compile-gate'], FWork);
  var Lines: TArray<string>:= TD1.Lines(TD1.Get(Tgt));
  var A1: string:= TD1.BlockAbove(Lines, '^procedure Target;');
  var A2: string:= TD1.BlockAbove(Lines, '^procedure Target2;');
  var A3: string:= TD1.BlockAbove(Lines, '^procedure Target3;');
  var A4: string:= TD1.BlockAbove(Lines, '^procedure Target4;');
  var A5: string:= TD1.BlockAbove(Lines, '^procedure Target5;');
  var A6: string:= TD1.BlockAbove(Lines, '^procedure Target6;');
  var A7: string:= TD1.BlockAbove(Lines, '^\s*procedure GoMixed;');
  var A8: string:= TD1.BlockAbove(Lines, '^\s*procedure GoFlat;');
  FRec.Note('c44', TD1.M(A1, '\(\+2 more\)'), A1);
  FRec.Note('c45', TD1.M(A2, 'uGone\.Lost'), A2);
  FRec.Note('c46', TD1.M(A3, 'uCallers2\.S1 ') and TD1.M(A3, 'uCallers2\.S5 \(uCallers2\.pas\) \(\+2 more\)'), A3);
  FRec.Note('c47', TD1.M(A4, 'uCallers2\.H5 \(uCallers2\.pas\) \(\+2 more\)'), A4);
  FRec.Note('c48', TD1.M(A5, 'uCallers2\.U6 \(uCallers2\.pas\)</para>') and not TD1.M(A5, 'uCallers2\.U1 '), A5);
  FRec.Note('c49', TD1.M(A6, 'uCallers2\.P6 \(uCallers2\.pas\) \(\+2 more\)'), A6);
  FRec.Note('c50', TD1.M(A7, 'uCallers3\.A1 \(uCallers3\.pas\), [^<]*uCallers3\.K4 \(uCallers3\.pas\) \(\+2 more\)'), A7);
  FRec.Note('c51', TD1.M(A8, 'uCallers3\.E2 \(uCallers3\.pas\) \(\+1 more\)'), A8);
end;

procedure TDLT5as1DocDriftWindowMarkerTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as1DocDriftWindowMarkerTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as1DocDriftWindowMarkerTest);

end.
