unit DLT.UiReach.Walk;

/// <summary>ui-call-reachable-in-console-or-service (1.67 IB-D, INBOX-151 #1): the index walk from console / service entry points through interface and virtual dispatch, with no hop cap, into unit initialization sections; OFF by default; the ON host rule ui-call-in-console-or-service keeps its findings. Since 2.5 UICALLREACH25 the host rule IS that walk from console main blocks and TService methods (dispatch and deep chains included); the OFF rule adds service-program main blocks, initialization sections and ui_affinity seeds.</summary>
/// <remarks>
/// Fixtures tests\fixtures\v167-uireach\{console,service}; every expected finding is a marker in the fixture:
/// "// REACH ui-call-reachable-..." (only the new rule reports it), "// HOST ui-call-in-console-or-service" (the
/// host's cross-unit pass reports it; the new rule reports it too when the host is not run), "// HOSTTEXT ..." (the
/// dialog name only in a comment or string: since 1.67 TAILS167 neither rule reports it, the host's seed test is
/// masked like the new rule's) and "// DIRECT ..." (the host's per-file check; never the new rule). The gui case is the console fixture without {$APPTYPE CONSOLE}.
/// No runner twin: this is the lane's own test (category uireach); 28 checks, all runs happen once in the set-up.
/// </remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Checks of the cross-unit ui-call reachability rule.</summary>
  [TestFixture]
  [Category('uireach')]
  TDLTUiReachWalkTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixtures and runs every lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure UiReachCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.T2i1.Common;

const
  HostRule  = 'ui-call-in-console-or-service';
  ReachRule = 'ui-call-reachable-in-console-or-service';
  FixRel    = 'tests\fixtures\v167-uireach';
  MarkerRe  = '// (REACH|HOSTTEXT|HOST|DIRECT) ';
  ConsoleReachMarks = 2;  // UStart Boot, ShowMessage (2.5: I.Greet, B.Run, D.D1 moved to the host rule)
  ConsoleHostMarks  = 8;  // UiProg I.Greet, B.Run, Dv.Run, D.D1, F.Value, F.Run, LocalRun, ShowDone (F.Talk is HOSTTEXT: reported by neither rule)
  ServiceReachMarks = 1;  // SvcProg StartupCheck (2.5: USvc FWorker.Work, FDeep.D1 moved to the host rule)
  ServiceHostMarks  = 3;  // USvc FWorker.Work, FPlain.Hello, FDeep.D1

type
  /// <summary>The marker lines of one fixture folder, as "file:line rule" texts.</summary>
  TMarks = record
    Reach : TArray<string>;   // REACH lines under the new rule id
    Host  : TArray<string>;   // HOST lines under the host rule id
    Direct: TArray<string>;   // DIRECT lines under the host rule id
    HostAsReach: TArray<string>;  // HOST lines under the new rule id
    HostText: TArray<string>; // HOSTTEXT lines under the host rule id: a dialog name only in comment / string text, never reported
  end;

function MarksOf(const pDir: string): TMarks;
begin
  Result:= Default(TMarks);
  var Files: TArray<string>:= TDirectory.GetFiles(pDir, '*.*');
  TArray.Sort<string>(Files);
  for var F: string in Files do
  begin
    var Ext: string:= LowerCase(TPath.GetExtension(F));
    if (Ext <> '.pas') and (Ext <> '.dpr') then
      Continue;
    var Lines: TArray<string>:= TFile.ReadAllLines(F, TEncoding.ASCII);
    for var N: Integer:= 0 to High(Lines) do
    begin
      var M: TMatch:= TRegEx.Match(Lines[N], MarkerRe);
      if not M.Success then
        Continue;
      var Site: string:= TPath.GetFileName(F) + ':' + IntToStr(N + 1) + ' ';
      var Kind: string:= M.Groups[1].Value;
      if Kind = 'REACH' then
        Result.Reach:= Result.Reach + [Site + ReachRule]
      else if Kind = 'HOST' then
      begin
        Result.Host:= Result.Host + [Site + HostRule];
        Result.HostAsReach:= Result.HostAsReach + [Site + ReachRule];
      end
      else if Kind = 'HOSTTEXT' then
        Result.HostText:= Result.HostText + [Site + HostRule]  // a text-only seed: neither rule reports it (1.67 TAILS167)
      else
        Result.Direct:= Result.Direct + [Site + HostRule];
    end;
  end;
end;

{ Message of the first finding of pRule at pFile:pLine in a lint --json output; '' when there is none. }
function MsgAt(const pOut, pFile: string; pLine: Integer; const pRule: string): string;
begin
  Result:= '';
  var B: Integer:= pOut.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pOut.Substring(B));
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
        if SameText(C4Str(V, 'rule'), pRule) and SameText(TPath.GetFileName(C4Str(V, 'file_path')), pFile) and
          (C4Int(V, 'start_line') = pLine) then
          Exit(C4Str(V, 'message'));
  finally
    J.Free;
  end;
end;

{ 1-based line of the first line of a fixture file that contains pText; 0 when none. }
function LineOf(const pPath, pText: string): Integer;
begin
  Result:= 0;
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath, TEncoding.ASCII);
  for var N: Integer:= 0 to High(Lines) do
    if Lines[N].Contains(pText) then
      Exit(N + 1);
end;

function SameSet(const pA, pB: TArray<string>): Boolean;
begin
  Result:= TT2i.Join(TT2i.Sorted(pA)) = TT2i.Join(TT2i.Sorted(pB));
end;

function Diff(const pWant, pGot: TArray<string>): string;
begin
  Result:= 'missing [' + TT2i.Join(TT2i.Minus(pWant, pGot)) + '] extra [' + TT2i.Join(TT2i.Minus(pGot, pWant)) + ']';
end;

function Both(const pA, pB: TArray<string>): TArray<string>;
begin
  Result:= pA + pB;
end;

{ Sites ("file:line") present under both rule ids. }
function Overlap(const pFound: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var H: string in TT2i.OfRule(pFound, HostRule) do
  begin
    var Site: string:= H.Substring(0, H.Length - HostRule.Length);
    if TT2i.Has(pFound, Site + ReachRule) then
      Result:= Result + [Site];
  end;
end;

procedure TDLTUiReachWalkTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('uireach');
  try
    Fx.CopyFixture(FixRel);
    // gui twin of the console fixture: the same sources without {$APPTYPE CONSOLE}
    for var F: string in TDirectory.GetFiles(Fx.P('console')) do
      Fx.Put('gui\' + TPath.GetFileName(F), Fx.Text('console\' + TPath.GetFileName(F)).Replace('{$APPTYPE CONSOLE}', ''));
    for var K: string in ['console', 'service', 'gui'] do
      Fx.Index(Fx.P(K), Fx.P(K + '.sqlite'));

    { console }
    var Db: string:= Fx.P('console.sqlite');
    FRec.Add('c:db', TFile.Exists(Db), 'no index for the console fixture');
    var Mk: TMarks:= MarksOf(Fx.P('console'));
    FRec.Add('c:marks', (Length(Mk.Reach) = ConsoleReachMarks) and (Length(Mk.Host) = ConsoleHostMarks) and (Length(Mk.Direct) = 1),
      Format('fixture markers: reach %d host %d direct %d (want 2/8/1)', [Length(Mk.Reach), Length(Mk.Host), Length(Mk.Direct)]));
    var Def: TArray<string>:= TT2i.Found(Fx, ['lint-all', '--db', Db]);
    // 1.67 TAILS167: the host's G-62 walk no longer starts from a routine whose only "dialog call" is comment / string text
    FRec.Add('c:hosttext', (Length(Mk.HostText) = 1) and (Length(TT2i.Minus(Mk.HostText, TT2i.OfRule(Def, HostRule))) = 1),
      'default run, host rule at the text-only site(s) ' + TT2i.Join(Mk.HostText) + ': ' + TT2i.Join(TT2i.OfRule(Def, HostRule)));
    FRec.Add('c:p0', SameSet(TT2i.OfRule(Def, HostRule), Both(Mk.Host, Mk.Direct)),
      'default run, host rule: ' + Diff(Both(Mk.Host, Mk.Direct), TT2i.OfRule(Def, HostRule)));
    FRec.Add('c:off', Length(TT2i.OfRule(Def, ReachRule)) = 0,
      'default run: the new rule is OFF by default, got ' + TT2i.Join(TT2i.OfRule(Def, ReachRule)));
    var OnOut: string:= TT2i.Eng(Fx, ['lint-all', '--db', Db, '--enable', ReachRule, '--json']).StdOut;
    var OnF: TArray<string>:= TT2i.FoundOf(OnOut);
    FRec.Add('c:on', SameSet(TT2i.OfRule(OnF, ReachRule), Mk.Reach),
      '--enable: ' + Diff(Mk.Reach, TT2i.OfRule(OnF, ReachRule)));
    FRec.Add('c:hostkeep', SameSet(TT2i.OfRule(OnF, HostRule), Both(Mk.Host, Mk.Direct)),
      '--enable, host rule unchanged: ' + Diff(Both(Mk.Host, Mk.Direct), TT2i.OfRule(OnF, HostRule)));
    FRec.Add('c:nodup', Length(Overlap(OnF)) = 0, 'sites under both ids: ' + TT2i.Join(Overlap(OnF)));
    var Solo: TArray<string>:= TT2i.Found(Fx, ['lint-all', '--db', Db, '--enable', ReachRule, '--disable', HostRule]);
    FRec.Add('c:solo', SameSet(TT2i.OfRule(Solo, ReachRule), Both(Mk.Reach, Mk.HostAsReach)),
      'host disabled: ' + Diff(Both(Mk.Reach, Mk.HostAsReach), TT2i.OfRule(Solo, ReachRule)));
    FRec.Add('c:solo-host', Length(TT2i.OfRule(Solo, HostRule)) = 0,
      'host disabled, host findings: ' + TT2i.Join(TT2i.OfRule(Solo, HostRule)));
    // --rule runs the OFF rule alone; the host rule is still ON in the configuration, so its sites stay out
    var Narrow: TArray<string>:= TT2i.Found(Fx, ['lint-all', '--db', Db, '--rule', ReachRule]);
    FRec.Add('c:rule', SameSet(Narrow, Mk.Reach), '--rule (host ON in the config): ' + Diff(Mk.Reach, Narrow));
    var NarrowSolo: TArray<string>:= TT2i.Found(Fx, ['lint-all', '--db', Db, '--rule', ReachRule, '--disable', HostRule]);
    FRec.Add('c:rule-solo', SameSet(NarrowSolo, Both(Mk.Reach, Mk.HostAsReach)),
      '--rule with the host disabled reports every reached site: ' + Diff(Both(Mk.Reach, Mk.HostAsReach), NarrowSolo));
    // a comma --rule runs the project checks once per id: the second pass must still skip the host's sites
    var Comma: TArray<string>:= TT2i.Found(Fx, ['lint-all', '--db', Db, '--rule', HostRule + ',' + ReachRule]);
    FRec.Add('c:comma', SameSet(TT2i.OfRule(Comma, ReachRule), Mk.Reach) and (Length(Overlap(Comma)) = 0),
      '--rule host,reach: ' + Diff(Mk.Reach, TT2i.OfRule(Comma, ReachRule)) + ' overlap [' + TT2i.Join(Overlap(Comma)) + ']');
    var Prog: string:= Fx.P('console\UiProg.dpr');
    var MGreet: string:= MsgAt(OnOut, 'UiProg.dpr', LineOf(Prog, 'I.Greet;'), HostRule);
    FRec.Add('c:msg-dispatch', MGreet.Contains('IGreeter.Greet => TGreeter.Greet') and MGreet.Contains('dispatch'),
      'message: ' + MGreet);
    var MDeep: string:= MsgAt(OnOut, 'UiProg.dpr', LineOf(Prog, 'D.D1;'), HostRule);
    FRec.Add('c:msg-deep', MDeep.Contains('TDeep.D1 -> TDeep.D2') and MDeep.Contains('TDeep.D10'), 'message: ' + MDeep);
    var MInit: string:= MsgAt(OnOut, 'UStart.pas', LineOf(Fx.P('console\UStart.pas'), 'ShowMessage(''init'')'), ReachRule);
    FRec.Add('c:msg-init', MInit.Contains('initialization') and MInit.Contains('UStart'), 'message: ' + MInit);
    FRec.Add('c:inherited', not TT2i.Has(OnF, 'UiProg.dpr:' + IntToStr(LineOf(Prog, 'O.Run;')) + ' ' + ReachRule) and
      not TT2i.Has(OnF, 'UiProg.dpr:' + IntToStr(LineOf(Prog, 'O.Run;')) + ' ' + HostRule) and
      TT2i.Has(OnF, 'UiProg.dpr:' + IntToStr(LineOf(Prog, 'B.Run;')) + ' ' + HostRule),
      'O.Run (TOther.Run only calls inherited TBase.Run) must be silent while B.Run (TBase.Run may dispatch to TDerived.Run) fires');
    var OnReach: TArray<string>:= TT2i.OfRule(OnF, ReachRule);
    FRec.Add('c:unused', (Length(TT2i.WithPrefix(OnReach, 'UUnused.pas:')) = 0) and (Length(TT2i.WithPrefix(OnReach, 'UStart.pas:')) = 2),
      'initialization sections: only units the console program uses (UStart 2, UUnused 0), got ' + TT2i.Join(OnReach));

    { service }
    Db:= Fx.P('service.sqlite');
    FRec.Add('s:db', TFile.Exists(Db), 'no index for the service fixture');
    Mk:= MarksOf(Fx.P('service'));
    FRec.Add('s:marks', (Length(Mk.Reach) = ServiceReachMarks) and (Length(Mk.Host) = ServiceHostMarks) and (Length(Mk.Direct) = 1),
      Format('fixture markers: reach %d host %d direct %d (want 1/3/1)', [Length(Mk.Reach), Length(Mk.Host), Length(Mk.Direct)]));
    Def:= TT2i.Found(Fx, ['lint-all', '--db', Db]);
    FRec.Add('s:p0', SameSet(TT2i.OfRule(Def, HostRule), Both(Mk.Host, Mk.Direct)),
      'default run, host rule: ' + Diff(Both(Mk.Host, Mk.Direct), TT2i.OfRule(Def, HostRule)));
    FRec.Add('s:off', Length(TT2i.OfRule(Def, ReachRule)) = 0, 'default run, new rule: ' + TT2i.Join(TT2i.OfRule(Def, ReachRule)));
    OnOut:= TT2i.Eng(Fx, ['lint-all', '--db', Db, '--enable', ReachRule, '--json']).StdOut;
    OnF:= TT2i.FoundOf(OnOut);
    FRec.Add('s:on', SameSet(TT2i.OfRule(OnF, ReachRule), Mk.Reach), '--enable: ' + Diff(Mk.Reach, TT2i.OfRule(OnF, ReachRule)));
    FRec.Add('s:nodup', Length(Overlap(OnF)) = 0, 'sites under both ids: ' + TT2i.Join(Overlap(OnF)));
    Solo:= TT2i.Found(Fx, ['lint-all', '--db', Db, '--enable', ReachRule, '--disable', HostRule]);
    FRec.Add('s:solo', SameSet(TT2i.OfRule(Solo, ReachRule), Both(Mk.Reach, Mk.HostAsReach)),
      'host disabled: ' + Diff(Both(Mk.Reach, Mk.HostAsReach), TT2i.OfRule(Solo, ReachRule)));
    var MMain: string:= MsgAt(OnOut, 'SvcProg.dpr', LineOf(Fx.P('service\SvcProg.dpr'), 'StartupCheck;'), ReachRule);
    FRec.Add('s:msg-main', MMain.Contains('StartupCheck') and MMain.Contains('Windows service'), 'message: ' + MMain);

    { gui: the console sources without the console directive }
    Db:= Fx.P('gui.sqlite');
    FRec.Add('g:db', TFile.Exists(Db), 'no index for the gui fixture');
    OnF:= TT2i.Found(Fx, ['lint-all', '--db', Db, '--enable', ReachRule]);
    FRec.Add('g:none', (Length(TT2i.OfRule(OnF, ReachRule)) = 0) and (Length(TT2i.OfRule(OnF, HostRule)) = 0),
      'gui program: no ui-call finding of either id, got ' + TT2i.Join(OnF));
  finally
    Fx.Free;
  end;
end;

procedure TDLTUiReachWalkTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTUiReachWalkTest.UiReachCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('UiReachCheck', ['c:db', 'c:marks', 'c:hosttext', 'c:p0', 'c:off', 'c:on', 'c:hostkeep', 'c:nodup', 'c:solo', 'c:solo-host',
    'c:rule', 'c:rule-solo', 'c:comma', 'c:msg-dispatch', 'c:msg-deep', 'c:msg-init', 'c:inherited', 'c:unused',
    's:db', 's:marks', 's:p0', 's:off', 's:on', 's:nodup', 's:solo', 's:msg-main', 'g:db', 'g:none']);
  TDUnitX.RegisterTestFixture(TDLTUiReachWalkTest);

end.
