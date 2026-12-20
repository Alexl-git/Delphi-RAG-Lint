unit DLT.T2d1.CyclefixC3FalsePositives;

/// <summary>Two `cycles --plan` refusals that fired on text the compiler does not see: init-order on a routine
/// named only in a comment (three comment shapes: mechanical), and edge-still-used on an inherited class member
/// (mechanical), each with a positive control that is still refused / inverted.</summary>
/// <remarks>Twin of the retired tests\autotest\run_cyclefix_c3_false_positives.ps1 (19 checks -> 19 tests, check for check:
/// m0/m1/m2 per mechanical case, r0/r1 per refused case, m3 and not-in-chain r0/r1). The script runs once in [SetupFixture]
/// into a TC4Rec; one test case per Check id asserts it. Fixtures tests\fixtures\cyclefix\initorder and r1stillused.
/// Category t2d1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One planned case: exit code, plan text, and the plan dump's verdict and refusals for cycle 1.</summary>
  TC3Plan = record
    Exit: Integer;
    Text: string;
    Verdict: string;
    Refusals: string;
  end;

  /// <summary>run_cyclefix_c3_false_positives.ps1 twin.</summary>
  [TestFixture]
  [Category('t2d1')]
  TDLT2d1CyclefixC3FalsePositivesTest = class
  strict private
    FWork: string;
    FRec: TC4Rec;
    function GetPlan(const pDproj, pTag, pFile: string; pDropShow: Boolean; const pInsert, pFrom, pTo: string): TC3Plan;
    procedure Mechanical(const pTag: string; const pPlan: TC3Plan; const pKind: string);
    procedure Refused(const pTag: string; const pPlan: TC3Plan; const pKind: string);
  public
    /// <summary>Plans every case once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT2d1CyclefixC3Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2d1.Common;

function TDLT2d1CyclefixC3FalsePositivesTest.GetPlan(const pDproj, pTag, pFile: string; pDropShow: Boolean; const pInsert, pFrom,
  pTo: string): TC3Plan;
begin
  var Root: string:= TPath.Combine(FWork, pTag);
  TDirectory.CreateDirectory(Root);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\cyclefix\' + LowerCase(ChangeFileExt(pDproj, '')))) do
    if MatchStr(ExtractFileExt(F).ToLower, ['.pas', '.dpr', '.dproj']) then
      TFile.Copy(F, TPath.Combine(Root, TPath.GetFileName(F)), True);
  if pFile <> '' then
  begin
    var P: string:= TPath.Combine(Root, pFile);
    var T: string:= TDA.Text(P).Replace(#13#10, #10);
    if pDropShow then
      T:= T.Replace('  GStartupDrawing.Show;'#10, '');
    if pInsert <> '' then
      T:= T.Replace('initialization'#10, 'initialization'#10 + pInsert + #10);
    if pFrom <> '' then
    begin
      Assert.IsTrue(T.Contains(pFrom), 'fixture edit: text not found: ' + pFrom);
      T:= T.Replace(pFrom, pTo);
    end;
    TDA.Write(P, T);
  end;
  var Db: string:= TPath.Combine(FWork, pTag + '.sqlite');
  TDA.Run(['index', '--project', TPath.Combine(Root, pDproj), '--db', Db], FWork);
  var Dump: string:= TPath.Combine(FWork, 'dump-' + pTag + '.txt');
  TDA.Env('DRAGLINT_TEST_DUMP_PLAN', Dump);
  try
    var R:= TDA.Run(['cycles', '--db', Db, '--plan', '--library-db', 'none'], FWork);
    Result.Exit:= R.ExitCode;
    Result.Text:= R.Both;
  finally
    TDA.Env('DRAGLINT_TEST_DUMP_PLAN', '');
  end;
  Result.Verdict:= '';
  Result.Refusals:= '';
  if TFile.Exists(Dump) then
    for var L: string in TFile.ReadAllLines(Dump) do
    begin
      var Cycle1: Boolean:= False;
      var V, Rf: string;
      for var Kv: string in L.Split([#9]) do
      begin
        var I: Integer:= Kv.IndexOf('=');
        if I > 0 then
        begin
          var K: string:= Kv.Substring(0, I);
          if (K = 'cycle') and (Kv.Substring(I + 1) = '1') then
            Cycle1:= True
          else if K = 'verdict' then
            V:= Kv.Substring(I + 1)
          else if K = 'refusals' then
            Rf:= Kv.Substring(I + 1);
        end;
      end;
      if Cycle1 then
      begin
        Result.Verdict:= V;
        Result.Refusals:= Rf;
      end;
    end;
end;

procedure TDLT2d1CyclefixC3FalsePositivesTest.Mechanical(const pTag: string; const pPlan: TC3Plan; const pKind: string);
begin
  FRec.Add(pTag + ' m0', pPlan.Exit = 0, 'exit=' + pPlan.Exit.ToString);
  FRec.Add(pTag + ' m1', not pPlan.Text.Contains('refused: ' + pKind), 'refused: ' + pKind + ' in plan');
  FRec.Add(pTag + ' m2', pPlan.Verdict = 'mechanical', '[' + pPlan.Verdict + ' / ' + pPlan.Refusals + ']');
end;

procedure TDLT2d1CyclefixC3FalsePositivesTest.Refused(const pTag: string; const pPlan: TC3Plan; const pKind: string);
begin
  FRec.Add(pTag + ' r0', pPlan.Exit = 0, 'exit=' + pPlan.Exit.ToString);
  FRec.Add(pTag + ' r1', pPlan.Text.Contains('refused: ' + pKind) and (',' + pPlan.Refusals + ',').Contains(',' + pKind + ','),
    '[' + pPlan.Verdict + ' / ' + pPlan.Refusals + ']');
end;

function Ids: TArray<string>;
begin
  Result:= nil;
  for var T: string in ['brace-multi', 'paren-star', 'brace-one']  do
    Result:= Result + [T + ' m0', T + ' m1', T + ' m2'];
  Result:= Result + ['real-call r0', 'real-call r1', 'comment-then-call r0', 'comment-then-call r1'];
  Result:= Result + ['inherited m0', 'inherited m1', 'inherited m2', 'inherited m3', 'not-in-chain r0', 'not-in-chain r1'];
end;

procedure TDLT2d1CyclefixC3FalsePositivesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FWork:= TDLWorkDir.New('t2d1-cfc3');
  Mechanical('brace-multi', GetPlan('InitOrder.dproj', 'brace-multi', 'DemoBlueprint.pas', True,
    '  { the drawing'#10'    is opened by Show later }', '', ''), 'init-order');
  Mechanical('paren-star', GetPlan('InitOrder.dproj', 'paren-star', 'DemoBlueprint.pas', True,
    '  (* the drawing'#10'     is opened by Show later *)', '', ''), 'init-order');
  Mechanical('brace-one', GetPlan('InitOrder.dproj', 'brace-one', 'DemoBlueprint.pas', True, '  { Show is called later }', '', ''),
    'init-order');
  Refused('real-call', GetPlan('InitOrder.dproj', 'real-call', '', False, '', '', ''), 'init-order');
  Refused('comment-then-call', GetPlan('InitOrder.dproj', 'comment-then-call', 'DemoBlueprint.pas', False,
    '  { Show is called below }'#10'  (* and again *)', '', ''), 'init-order');
  var Inh: TC3Plan:= GetPlan('R1StillUsed.dproj', 'inherited', '', False, '', '', '');
  FRec.Add('inherited m0', Inh.Exit = 0, 'exit=' + Inh.Exit.ToString);
  FRec.Add('inherited m1', not Inh.Text.Contains('refused: edge-still-used'), 'refused: edge-still-used in plan');
  FRec.Add('inherited m2', Inh.Verdict = 'mechanical', '[' + Inh.Verdict + ' / ' + Inh.Refusals + ']');
  FRec.Add('inherited m3', not Inh.Text.Contains('R1NotePtr'), 'no R1NotePtr for the inherited member');
  var Nc: TC3Plan:= GetPlan('R1StillUsed.dproj', 'not-in-chain', 'R1Form.pas', False, '', 'TR1Form = class(TR1Base)',
    'TR1Form = class');
  FRec.Add('not-in-chain r0', Nc.Exit = 0, 'planned (exit 0)');
  FRec.Add('not-in-chain r1', Nc.Text.Contains('  R1NotePtr := R1Note;'), '[' + Nc.Verdict + ' / ' + Nc.Refusals + ']');
end;

procedure TDLT2d1CyclefixC3FalsePositivesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT2d1CyclefixC3FalsePositivesTest.TT2d1CyclefixC3Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT2d1CyclefixC3Check', Ids);
  TDUnitX.RegisterTestFixture(TDLT2d1CyclefixC3FalsePositivesTest);

end.
