unit DLT.T3s8.LintCircularUsesPerFile;

/// <summary>Twin of run_lint_circular_uses_per_file.ps1 (E18 Task 15b): `lint FILE` (the Structure tree's call) reports circular-uses for EVERY unit of a cycle, at the uses entry a person would edit. Copies of circular-demo (no platform library: every run passes --library-db none): (d) lint-all, one finding per SCC at the first unit's intra-cycle uses entry, no fix_hint, the message ends with the fix pointer; (a) lint DemoUIConnect.pas: one finding, line 43, the same message up to the pointer, fix_hint with the placeholder / the given project; (b) the anchor unit, one finding at its own uses line 56; (c) a unit in no cycle; (e) rules --json keeps circular-uses fixable:false; (h) ONE dl:ok at the anchor reviews the cycle in both scopes; (f) the cycle cut by hand reports nothing; (g) tests\fixtures\cyclefix\incuses: a cycle closed inside an IFDEF gets one finding + fix_hint on each unit.</summary>
/// <remarks>47 runner checks -> 47 tests, 1:1 (ids = the runner's Check names; the three "d: PARITY lint X reports the anchor at the lint-all line N" checks carry no N in the id because the line is data). Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go; stdout alone where the runner discards stderr, merged for `index` and `allow`). The demo copies take only .pas / .dpr / .dproj files, as the runner's Copy-Tree does. Category t3s8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_circular_uses_per_file.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s8')]
  TDLT3s8LintCircularUsesPerFileTest = class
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
    procedure T1CircularCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.StrUtils,
  System.Generics.Collections,
  DLT.Paths,
  DLT.T3s1.Common;

const
  SFX_FMT = ' fix: drag-lint cycles --fix --project %s --unit %s';
  PLACEHOLDER = '<X.dproj>';
  ANCHOR_LINE = 56;
  UIC_LINE = 43;
  DEFA_LINE = 15;
  DEFB_LINE = 16;
  DEMO_UNITS = 10;
  CYCLES_IN_DEMO = 3;
  CYCLES_LEFT_AFTER_REVIEW = 2;
  MARKER_LINE_INDEX = 55;

  ID_D_COUNT = 'd: lint-all prints 3 circular-uses findings';
  ID_D_LINE = 'd: DemoGagePort cycle at start_line 56 (the line lint DemoGagePort.pas reports), start_col 1';
  ID_D_NOHEADER = 'd: no anchor left on the unit header :1:1';
  ID_D_ANCHORS = 'd: anchored at DemoAudit / DemoBlueprint / DemoGagePort';
  ID_D_NOHINT = 'd: no fix_hint on a lint-all finding';
  ID_D_MSG = 'd: lint-all message ends with the fix pointer (placeholder project, anchor stem)';
  ID_D_TXT = 'd: lint-all TEXT output carries the fix pointer';
  ID_D_TXTP = 'd: lint-all --project: the fix pointer names that project';
  ID_A_ONE = 'a: exactly 1 finding';
  ID_A_RULE = 'a: rule = circular-uses, severity warning';
  ID_A_FILE = 'a: file_path = DemoUIConnect.pas';
  ID_A_LINE = 'a: start_line 43 (DemoGagePort in the implementation uses), start_col 1';
  ID_A_SAMEMSG = 'a: the same message lint-all prints for the cycle, up to the fix pointer';
  ID_A_HINTUNIT = 'a: fix_hint names the unit';
  ID_A_HINTPH = 'a: fix_hint without --project carries the placeholder and the db';
  ID_A_HINTPRJ = 'a: with --project the fix_hint names it';
  ID_A_MSGPRJ = 'a: with --project the message fix pointer names it and the unit';
  ID_A_TXT = 'a: text output has the one-line finding at :43:1';
  ID_A_TXTPTR = 'a: lint <file> TEXT output carries the fix pointer for this unit';
  ID_B_ONE = 'b: DemoGagePort.pas: exactly 1 finding';
  ID_B_LINE = 'b: ... at start_line 56 (DemoUIConnect in its implementation uses)';
  ID_B_HINT = 'b: ... fix_hint --unit demogageport';
  ID_C_NONE = 'c: DemoBlueprint.Interfaces.pas -> 0 findings';
  ID_E_FIX = 'e: circular-uses listed, fixable = false';
  ID_H_MARKER = 'h: SANITY allow wrote the marker on DemoGagePort.pas:56';
  ID_H_GONE = 'h: lint-all: the reviewed 2-unit cycle is gone';
  ID_H_CTRL = 'h: lint-all: POSITIVE CONTROL the two unreviewed cycles still report';
  ID_H_NOSTALE = 'h: lint-all: the marker is neither unused nor stale';
  ID_H_ANCHOR = 'h: lint DemoGagePort.pas (the anchor) -> 0 findings';
  ID_H_FOLLOW = 'h: lint DemoUIConnect.pas (same cycle, not the anchor) -> 0 findings';
  ID_H_OTHER = 'h: POSITIVE CONTROL lint DemoAudit.pas (another cycle) still -> 1 finding';
  ID_F_CUT = 'f: SANITY the hand cut changed DemoUIConnect.pas';
  ID_F_NONE = 'f: DemoUIConnect.pas in the cut copy -> 0 findings';
  ID_F_CTRL = 'f: CONTROL the untouched 4-unit cycle still reports on DemoAudit.pas';
  ID_G_SANITY = 'g: SANITY incuses indexed with 0 errors';

type
  /// <summary>One finding of `lint --json` (the fields the runner reads).</summary>
  TFind = record
    Rule: string;
    Severity: string;
    FilePath: string;
    Line: Integer;
    Col: Integer;
    Msg: string;
    FixHint: string;
    HasFixHint: Boolean;
  end;

  /// <summary>The runner's Lint-One result: raw stdout and the parsed rows (Parsed False = stdout was not a JSON array).</summary>
  TLintOne = record
    Out: string;
    Parsed: Boolean;
    Rows: TArray<TFind>;
  end;

/// <summary>The suffix `SFX` for a project text and a unit stem.</summary>
function Sfx(const pProject, pStem: string): string;
begin
  Result:= Format(SFX_FMT, [pProject, pStem]);
end;

/// <summary>Parses a `--json` array of findings (bare array; field start_line).</summary>
function ParseFinds(const pOut: string; out pParsed: Boolean): TArray<TFind>;
begin
  Result:= nil;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Trim(pOut));
  try
    pParsed:= Doc is TJSONArray;
    if pParsed then
      for var E: TJSONValue in TJSONArray(Doc) do
      begin
        var F: TFind:= Default(TFind);
        E.TryGetValue<string>('rule', F.Rule);
        E.TryGetValue<string>('severity', F.Severity);
        E.TryGetValue<string>('file_path', F.FilePath);
        E.TryGetValue<Integer>('start_line', F.Line);
        E.TryGetValue<Integer>('start_col', F.Col);
        E.TryGetValue<string>('message', F.Msg);
        F.HasFixHint:= E.TryGetValue<string>('fix_hint', F.FixHint);
        Result:= Result + [F];
      end;
  finally
    Doc.Free;
  end;
end;

/// <summary>The runner's Lint-One: `lint FILE --db DB --rule circular-uses --format json --library-db none EXTRA`.</summary>
function LintOne(pFx: TC4Fx; const pFile, pDb: string; const pExtra: array of string): TLintOne;
begin
  var A: TArray<string>:= ['lint', pFile, '--db', pDb, '--rule', 'circular-uses', '--format', 'json', '--library-db', 'none'];
  for var X: string in pExtra do
    A:= A + [X];
  Result.Out:= TT3.Go(pFx, A).StdOut;
  Result.Rows:= ParseFinds(Result.Out, Result.Parsed);
end;

/// <summary>Whether a path ends with a file name (the runner's -like '*Name').</summary>
function PathEnds(const pPath, pName: string): Boolean;
begin
  Result:= pPath.EndsWith(pName, True);
end;

/// <summary>The runner's Copy-Tree: only .pas / .dpr / .dproj of a repo folder, flat.</summary>
procedure CopyTree(const pRepoRel, pTo: string);
begin
  TDirectory.CreateDirectory(pTo);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(pRepoRel)) do
    if MatchText(LowerCase(TPath.GetExtension(F)), ['.pas', '.dpr', '.dproj']) then
      TFile.Copy(F, TPath.Combine(pTo, TPath.GetFileName(F)), True);
end;

/// <summary>The runner's Index-Copy: index a CircularDemo copy and record its SANITY check.</summary>
/// <returns>The DB path.</returns>
function IndexCopy(pRec: TC4Rec; pFx: TC4Fx; const pDir, pTag: string): string;
begin
  Result:= pFx.P(pTag + '.sqlite');
  var Idx: string:= TT3.Go(pFx, ['index', '--project', TPath.Combine(pDir, 'CircularDemo.dproj'), '--db', Result, '--library-db', 'none']).Both;
  pRec.Add(pTag + ': SANITY the 10 units indexed with 0 errors',
    TRegEx.Matches(Idx, 'Demo[\w.]+\.pas\s*->\s*\d+ symbols, \d+ refs, 0 errors').Count = DEMO_UNITS, Idx);
end;

/// <summary>Findings of one rule.</summary>
function OfRule(const pAll: TArray<TFind>; const pRule: string): TArray<TFind>;
begin
  Result:= nil;
  for var F: TFind in pAll do
    if F.Rule = pRule then
      Result:= Result + [F];
end;

/// <summary>A one-finding result: parsed, exactly one row.</summary>
function IsOne(const pR: TLintOne): Boolean;
begin
  Result:= pR.Parsed and (Length(pR.Rows) = 1);
end;

/// <summary>A zero-finding result: a parsed (possibly empty) array with no row.</summary>
function IsNone(const pR: TLintOne): Boolean;
begin
  Result:= pR.Parsed and (Length(pR.Rows) = 0);
end;

/// <summary>Part (d): lint-all, one finding per SCC at the first unit's intra-cycle uses entry.</summary>
procedure PartD(pRec: TC4Rec; pFx: TC4Fx; const pDb, pDproj: string; out pGageMsg: string);
begin
  var AllOut: string:= TT3.Go(pFx, ['lint-all', '--db', pDb, '--rule', 'circular-uses', '--json', '--library-db', 'none']).StdOut;
  var Parsed: Boolean;
  var All: TArray<TFind>:= OfRule(ParseFinds(AllOut, Parsed), 'circular-uses');
  pRec.Add(ID_D_COUNT, Length(All) = CYCLES_IN_DEMO, AllOut);
  var AtGage: Integer:= 0;
  for var F: TFind in All do
    if PathEnds(F.FilePath, 'DemoGagePort.pas') and (F.Line = ANCHOR_LINE) and (F.Col = 1) then
      Inc(AtGage);
  pRec.Add(ID_D_LINE, AtGage = 1, AllOut);
  // PARITY: lint <anchor> reports the anchor at the lint-all line (ids carry the file, not the data line)
  for var Nm: string in ['DemoAudit.pas', 'DemoBlueprint.pas', 'DemoGagePort.pas'] do
    for var F: TFind in All do
      if PathEnds(F.FilePath, Nm) then
      begin
        var One: TLintOne:= LintOne(pFx, F.FilePath, pDb, []);
        pRec.Add('d: PARITY lint ' + Nm + ' reports the anchor at the lint-all line', IsOne(One) and (One.Rows[0].Line = F.Line), 'lint: ' + One.Out + ' lint-all line: ' + IntToStr(F.Line));
      end;
  var AtOne: Integer:= 0;
  var Names: TArray<string>:= nil;
  var Hints: Integer:= 0;
  for var F: TFind in All do
  begin
    if F.Line = 1 then
      Inc(AtOne);
    Names:= Names + [TPath.GetFileName(F.FilePath)];
    if F.HasFixHint then
      Inc(Hints);
  end;
  TArray.Sort<string>(Names);
  pRec.Add(ID_D_NOHEADER, AtOne = 0, AllOut);
  pRec.Add(ID_D_ANCHORS, string.Join(',', Names) = 'DemoAudit.pas,DemoBlueprint.pas,DemoGagePort.pas', AllOut);
  pRec.Add(ID_D_NOHINT, Hints = 0, AllOut);
  pGageMsg:= '';
  for var F: TFind in All do
    if (pGageMsg = '') and PathEnds(F.FilePath, 'DemoGagePort.pas') then
      pGageMsg:= F.Msg;
  // E18 T16: the message carries the command pointer (the IDE Messages pane shows the message, not fix_hint)
  pRec.Add(ID_D_MSG, pGageMsg.EndsWith(Sfx(PLACEHOLDER, 'demogageport')), 'got: ' + pGageMsg);
  var AllTxt: string:= TT3.Go(pFx, ['lint-all', '--db', pDb, '--rule', 'circular-uses', '--library-db', 'none']).StdOut;
  pRec.Add(ID_D_TXT, AllTxt.Contains(Sfx(PLACEHOLDER, 'demogageport')), AllTxt);
  var AllTxtP: string:= TT3.Go(pFx, ['lint-all', '--db', pDb, '--project', pDproj, '--rule', 'circular-uses', '--library-db', 'none']).StdOut;
  pRec.Add(ID_D_TXTP, AllTxtP.Contains(Sfx(pDproj, 'demogageport')), AllTxtP);
end;

/// <summary>Part (a): lint DemoUIConnect.pas, the finding on the uses line.</summary>
procedure PartA(pRec: TC4Rec; pFx: TC4Fx; const pDemo, pDb, pDproj, pGageMsg: string);
begin
  var Uic: string:= TPath.Combine(pDemo, 'DemoUIConnect.pas');
  var R: TLintOne:= LintOne(pFx, Uic, pDb, []);
  var Have: Boolean:= R.Parsed and (Length(R.Rows) >= 1);
  var F: TFind:= (if Have then R.Rows[0] else Default(TFind));
  var GageBase: string:= TRegEx.Replace(pGageMsg, ' fix: drag-lint cycles --fix .*$', '');
  pRec.Add(ID_A_ONE, IsOne(R), R.Out);
  pRec.Add(ID_A_RULE, Have and (F.Rule = 'circular-uses') and (F.Severity = 'warning'), R.Out);
  pRec.Add(ID_A_FILE, Have and PathEnds(F.FilePath, 'DemoUIConnect.pas'), R.Out);
  pRec.Add(ID_A_LINE, Have and (F.Line = UIC_LINE) and (F.Col = 1), R.Out);
  pRec.Add(ID_A_SAMEMSG, Have and (GageBase <> '') and (F.Msg = GageBase + Sfx(PLACEHOLDER, 'demouiconnect')), 'per-file: ' + F.Msg + ' | lint-all: ' + pGageMsg);
  pRec.Add(ID_A_HINTUNIT, Have and F.FixHint.Contains('--unit demouiconnect'), R.Out);
  pRec.Add(ID_A_HINTPH, Have and (F.FixHint = Format('cycles --fix --project "<X.dproj>" --db "%s" --unit demouiconnect', [pDb])), 'got: ' + F.FixHint);
  R:= LintOne(pFx, Uic, pDb, ['--project', pDproj]);
  Have:= R.Parsed and (Length(R.Rows) >= 1);
  F:= (if Have then R.Rows[0] else Default(TFind));
  pRec.Add(ID_A_HINTPRJ, Have and (F.FixHint = Format('cycles --fix --project "%s" --db "%s" --unit demouiconnect', [pDproj, pDb])), 'got: ' + F.FixHint + ' out: ' + R.Out);
  pRec.Add(ID_A_MSGPRJ, Have and F.Msg.EndsWith(Sfx(pDproj, 'demouiconnect')), 'got: ' + F.Msg);
  var Txt: string:= TT3.Go(pFx, ['lint', Uic, '--db', pDb, '--rule', 'circular-uses', '--library-db', 'none']).StdOut;
  pRec.Add(ID_A_TXT, C4Rx(Txt, 'DemoUIConnect\.pas:43:1  \[warning\] circular-uses: Circular unit dependency among 2 units'), Txt);
  pRec.Add(ID_A_TXTPTR, TRegEx.IsMatch(Txt, 'DemoUIConnect\.pas:43:1 .*' + TRegEx.Escape(Sfx(PLACEHOLDER, 'demouiconnect')) + '\r?$', [roMultiLine, roIgnoreCase]), Txt);
end;

/// <summary>Whether the `rules --json` document lists circular-uses with fixable = false.</summary>
function RuleNotFixable(const pOut: string): Boolean;
begin
  Result:= False;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Trim(pOut));
  try
    var Arr: TJSONValue:= (if Doc is TJSONArray then Doc else if Doc <> nil then Doc.FindValue('rules') else nil);
    if Arr is TJSONArray then
      for var E: TJSONValue in TJSONArray(Arr) do
      begin
        var Id: string;
        var Fixable: TJSONValue:= E.FindValue('fixable');
        if E.TryGetValue<string>('id', Id) and (Id = 'circular-uses') then
          Exit((Fixable is TJSONBool) and not TJSONBool(Fixable).AsBoolean);
      end;
  finally
    Doc.Free;
  end;
end;

/// <summary>Part (h): ONE dl:ok at the anchor reviews the cycle in both scopes, for every unit of it.</summary>
procedure PartH(pRec: TC4Rec; pFx: TC4Fx);
begin
  var Rev: string:= pFx.P('rev');
  CopyTree('circular-demo', Rev);
  var Rdb: string:= IndexCopy(pRec, pFx, Rev, 'rev');
  var Gp: string:= TPath.Combine(Rev, 'DemoGagePort.pas');
  var Al: string:= TT3.Go(pFx, ['allow', Gp, '--fix-line', IntToStr(ANCHOR_LINE), '--fix-rule', 'circular-uses', '--apply', '--db', Rdb, '--library-db', 'none']).Both;
  var Lines: TArray<string>:= TFile.ReadAllLines(Gp);
  pRec.Add(ID_H_MARKER, (Length(Lines) > MARKER_LINE_INDEX) and C4Rx(Lines[MARKER_LINE_INDEX], 'dl:ok circular-uses@[0-9a-f]{4}'), Al);
  var Ra: string:= TT3.Go(pFx, ['lint-all', '--db', Rdb, '--json', '--library-db', 'none']).StdOut;
  var Parsed: Boolean;
  var Rows: TArray<TFind>:= ParseFinds(Ra, Parsed);
  var Gone: Integer:= 0;
  var Cu: Integer:= 0;
  var Marks: Integer:= 0;
  for var F: TFind in Rows do
  begin
    if (F.Rule = 'circular-uses') and PathEnds(F.FilePath, 'DemoGagePort.pas') then
      Inc(Gone);
    if F.Rule = 'circular-uses' then
      Inc(Cu);
    if F.Rule.StartsWith('review-marker-') and PathEnds(F.FilePath, 'DemoGagePort.pas') then
      Inc(Marks);
  end;
  pRec.Add(ID_H_GONE, Gone = 0, Ra);
  pRec.Add(ID_H_CTRL, Cu = CYCLES_LEFT_AFTER_REVIEW, Ra);
  pRec.Add(ID_H_NOSTALE, Marks = 0, Ra);
  var R: TLintOne:= LintOne(pFx, Gp, Rdb, []);
  pRec.Add(ID_H_ANCHOR, IsNone(R), R.Out);
  R:= LintOne(pFx, TPath.Combine(Rev, 'DemoUIConnect.pas'), Rdb, []);
  pRec.Add(ID_H_FOLLOW, IsNone(R), R.Out);
  R:= LintOne(pFx, TPath.Combine(Rev, 'DemoAudit.pas'), Rdb, []);
  pRec.Add(ID_H_OTHER, IsOne(R), R.Out);
end;

/// <summary>Part (f): POSITIVE CONTROL, the cycle cut by hand reports nothing.</summary>
procedure PartF(pRec: TC4Rec; pFx: TC4Fx);
begin
  var Cut: string:= pFx.P('cut');
  CopyTree('circular-demo', Cut);
  var P: string:= TPath.Combine(Cut, 'DemoUIConnect.pas');
  var Txt: string:= TFile.ReadAllText(P);
  var M: TMatch:= TRegEx.Match(Txt, '^(\s*)DemoGagePort(\s*[,;])', [roMultiLine]);
  var New: string:= Txt;
  if M.Success then
    New:= Copy(Txt, 1, M.Groups[1].Index - 1 + M.Groups[1].Length) + 'System.Types' + Copy(Txt, M.Groups[2].Index, MaxInt);
  pRec.Add(ID_F_CUT, New <> Txt, '');
  TFile.WriteAllText(P, New, TEncoding.ASCII);
  var Cdb: string:= IndexCopy(pRec, pFx, Cut, 'cut');
  var R: TLintOne:= LintOne(pFx, P, Cdb, []);
  pRec.Add(ID_F_NONE, IsNone(R), R.Out);
  R:= LintOne(pFx, TPath.Combine(Cut, 'DemoAudit.pas'), Cdb, []);
  pRec.Add(ID_F_CTRL, IsOne(R), R.Out);
end;

/// <summary>Part (g): fix round 1, a closing edge inside an IFDEF (tests\fixtures\cyclefix\incuses).</summary>
procedure PartG(pRec: TC4Rec; pFx: TC4Fx);
begin
  var Inc_: string:= pFx.P('incuses');
  TDirectory.CreateDirectory(Inc_);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\cyclefix\incuses')) do
    TFile.Copy(F, TPath.Combine(Inc_, TPath.GetFileName(F)), True);
  var Idb: string:= pFx.P('incuses.sqlite');
  var IOut: string:= TT3.Go(pFx, ['index', '--project', TPath.Combine(Inc_, 'IncUses.dproj'), '--db', Idb, '--library-db', 'none']).Both;
  pRec.Add(ID_G_SANITY, TRegEx.IsMatch(IOut, 'DefB\.pas\s*->.*0 errors') and not TRegEx.IsMatch(IOut, '[1-9]\d* errors'), IOut);
  for var Pair: TArray<string> in [['DefA.pas', IntToStr(DEFA_LINE), 'defa'], ['DefB.pas', IntToStr(DEFB_LINE), 'defb']] do
  begin
    var R: TLintOne:= LintOne(pFx, TPath.Combine(Inc_, Pair[0]), Idb, []);
    var Have: Boolean:= R.Parsed and (Length(R.Rows) >= 1);
    pRec.Add('g: ' + Pair[0] + ': exactly 1 circular-uses finding', IsOne(R), R.Out);
    pRec.Add('g: ' + Pair[0] + ': on its uses entry, line ' + Pair[1], Have and (IntToStr(R.Rows[0].Line) = Pair[1]), R.Out);
    pRec.Add('g: ' + Pair[0] + ': fix_hint --unit ' + Pair[2], Have and R.Rows[0].FixHint.EndsWith('--unit ' + Pair[2]), R.Out);
  end;
end;

procedure TDLT3s8LintCircularUsesPerFileTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s8circular');
  try
    var Demo: string:= Fx.P('demo');
    CopyTree('circular-demo', Demo);
    var Db: string:= IndexCopy(FRec, Fx, Demo, 'demo');
    var Dproj: string:= TPath.Combine(Demo, 'CircularDemo.dproj');
    var GageMsg: string;
    PartD(FRec, Fx, Db, Dproj, GageMsg);
    PartA(FRec, Fx, Demo, Db, Dproj, GageMsg);
    // (b) the anchor unit: one finding, on its own uses line
    var R: TLintOne:= LintOne(Fx, TPath.Combine(Demo, 'DemoGagePort.pas'), Db, []);
    FRec.Add(ID_B_ONE, IsOne(R), R.Out);
    FRec.Add(ID_B_LINE, IsOne(R) and (R.Rows[0].Line = ANCHOR_LINE), R.Out);
    FRec.Add(ID_B_HINT, IsOne(R) and R.Rows[0].FixHint.EndsWith('--unit demogageport'), R.Out);
    // (c) a unit in no cycle
    R:= LintOne(Fx, TPath.Combine(Demo, 'DemoBlueprint.Interfaces.pas'), Db, []);
    FRec.Add(ID_C_NONE, IsNone(R), R.Out);
    // (e) rules --json: circular-uses stays fixable:false
    FRec.Add(ID_E_FIX, RuleNotFixable(TT3.Go(Fx, ['rules', '--json']).StdOut), 'circular-uses not listed as fixable = false');
    PartH(FRec, Fx);
    PartF(FRec, Fx);
    PartG(FRec, Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s8LintCircularUsesPerFileTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s8LintCircularUsesPerFileTest.T1CircularCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CircularCheck', [
    'demo: SANITY the 10 units indexed with 0 errors', ID_D_COUNT, ID_D_LINE,
    'd: PARITY lint DemoAudit.pas reports the anchor at the lint-all line', 'd: PARITY lint DemoBlueprint.pas reports the anchor at the lint-all line',
    'd: PARITY lint DemoGagePort.pas reports the anchor at the lint-all line', ID_D_NOHEADER, ID_D_ANCHORS, ID_D_NOHINT, ID_D_MSG, ID_D_TXT, ID_D_TXTP,
    ID_A_ONE, ID_A_RULE, ID_A_FILE, ID_A_LINE, ID_A_SAMEMSG, ID_A_HINTUNIT, ID_A_HINTPH, ID_A_HINTPRJ, ID_A_MSGPRJ, ID_A_TXT, ID_A_TXTPTR,
    ID_B_ONE, ID_B_LINE, ID_B_HINT, ID_C_NONE, ID_E_FIX,
    'rev: SANITY the 10 units indexed with 0 errors', ID_H_MARKER, ID_H_GONE, ID_H_CTRL, ID_H_NOSTALE, ID_H_ANCHOR, ID_H_FOLLOW, ID_H_OTHER,
    ID_F_CUT, 'cut: SANITY the 10 units indexed with 0 errors', ID_F_NONE, ID_F_CTRL,
    ID_G_SANITY, 'g: DefA.pas: exactly 1 circular-uses finding', 'g: DefA.pas: on its uses entry, line 15', 'g: DefA.pas: fix_hint --unit defa',
    'g: DefB.pas: exactly 1 circular-uses finding', 'g: DefB.pas: on its uses entry, line 16', 'g: DefB.pas: fix_hint --unit defb']);
  TDUnitX.RegisterTestFixture(TDLT3s8LintCircularUsesPerFileTest);

end.
