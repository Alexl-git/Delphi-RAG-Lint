unit DLT.T2d1.CyclefixC3FalsePositives;

/// <summary>Two `cycles --plan` refusals that fired on text the compiler does not see: init-order on a routine
/// named only in a comment (three comment shapes: mechanical), and edge-still-used on an inherited class member
/// (mechanical), each with a positive control that is still refused / inverted.</summary>
/// <remarks>Twin of tests\autotest\run_cyclefix_c3_false_positives.ps1 (17 checks -> 17 tests, same
/// expectations). Fixtures tests\fixtures\cyclefix\initorder and r1stillused. Category t2d1.</remarks>

interface

uses
  DUnitX.TestFramework;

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
    FBraceMulti, FParenStar, FBraceOne, FRealCall, FCommentCall, FInherited, FNotInChain: TC3Plan;
    function GetPlan(const pDproj, pTag, pFile: string; pDropShow: Boolean; const pInsert, pFrom, pTo: string): TC3Plan;
    procedure Mechanical(const pPlan: TC3Plan; const pKind: string);
    procedure Refused(const pPlan: TC3Plan; const pKind: string);
  public
    /// <summary>Plans every case once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>a: a multi-line brace comment naming Show is mechanical.</summary>
    [Test] procedure A_BraceMultiMechanical;
    /// <summary>a: a (* *) comment naming Show is mechanical.</summary>
    [Test] procedure A_ParenStarMechanical;
    /// <summary>a: a one-line brace comment naming Show is mechanical.</summary>
    [Test] procedure A_BraceOneMechanical;
    /// <summary>a: control, the shipped real call is refused init-order.</summary>
    [Test] procedure A_RealCallRefused;
    /// <summary>a: control, closed comments then a real call is refused init-order.</summary>
    [Test] procedure A_CommentThenCallRefused;
    /// <summary>b: the inherited class member is mechanical, no edge-still-used.</summary>
    [Test] procedure B_InheritedMechanical;
    /// <summary>b: the inherited R1Note is not inverted (no R1NotePtr).</summary>
    [Test] procedure B_InheritedNotInverted;
    /// <summary>b: control, without the inheritance R1Note binds to the unit routine and is inverted.</summary>
    [Test] procedure B_NotInChainInverted;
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

procedure TDLT2d1CyclefixC3FalsePositivesTest.Mechanical(const pPlan: TC3Plan; const pKind: string);
begin
  Assert.AreEqual(0, pPlan.Exit, 'planned (exit 0)');
  Assert.IsFalse(pPlan.Text.Contains('refused: ' + pKind), 'refused: ' + pKind + ' in plan');
  Assert.AreEqual('mechanical', pPlan.Verdict, '[' + pPlan.Verdict + ' / ' + pPlan.Refusals + ']');
end;

procedure TDLT2d1CyclefixC3FalsePositivesTest.Refused(const pPlan: TC3Plan; const pKind: string);
begin
  Assert.AreEqual(0, pPlan.Exit, 'planned (exit 0)');
  Assert.IsTrue(pPlan.Text.Contains('refused: ' + pKind) and (',' + pPlan.Refusals + ',').Contains(',' + pKind + ','),
    '[' + pPlan.Verdict + ' / ' + pPlan.Refusals + ']');
end;

procedure TDLT2d1CyclefixC3FalsePositivesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d1-cfc3');
  FBraceMulti:= GetPlan('InitOrder.dproj', 'brace-multi', 'DemoBlueprint.pas', True,
    '  { the drawing'#10'    is opened by Show later }', '', '');
  FParenStar:= GetPlan('InitOrder.dproj', 'paren-star', 'DemoBlueprint.pas', True,
    '  (* the drawing'#10'     is opened by Show later *)', '', '');
  FBraceOne:= GetPlan('InitOrder.dproj', 'brace-one', 'DemoBlueprint.pas', True, '  { Show is called later }', '', '');
  FRealCall:= GetPlan('InitOrder.dproj', 'real-call', '', False, '', '', '');
  FCommentCall:= GetPlan('InitOrder.dproj', 'comment-then-call', 'DemoBlueprint.pas', False,
    '  { Show is called below }'#10'  (* and again *)', '', '');
  FInherited:= GetPlan('R1StillUsed.dproj', 'inherited', '', False, '', '', '');
  FNotInChain:= GetPlan('R1StillUsed.dproj', 'not-in-chain', 'R1Form.pas', False, '', 'TR1Form = class(TR1Base)',
    'TR1Form = class');
end;

procedure TDLT2d1CyclefixC3FalsePositivesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d1CyclefixC3FalsePositivesTest.A_BraceMultiMechanical;
begin
  Mechanical(FBraceMulti, 'init-order');
end;

procedure TDLT2d1CyclefixC3FalsePositivesTest.A_ParenStarMechanical;
begin
  Mechanical(FParenStar, 'init-order');
end;

procedure TDLT2d1CyclefixC3FalsePositivesTest.A_BraceOneMechanical;
begin
  Mechanical(FBraceOne, 'init-order');
end;

procedure TDLT2d1CyclefixC3FalsePositivesTest.A_RealCallRefused;
begin
  Refused(FRealCall, 'init-order');
end;

procedure TDLT2d1CyclefixC3FalsePositivesTest.A_CommentThenCallRefused;
begin
  Refused(FCommentCall, 'init-order');
end;

procedure TDLT2d1CyclefixC3FalsePositivesTest.B_InheritedMechanical;
begin
  Mechanical(FInherited, 'edge-still-used');
end;

procedure TDLT2d1CyclefixC3FalsePositivesTest.B_InheritedNotInverted;
begin
  Assert.IsFalse(FInherited.Text.Contains('R1NotePtr'), 'no R1NotePtr for the inherited member');
end;

procedure TDLT2d1CyclefixC3FalsePositivesTest.B_NotInChainInverted;
begin
  Assert.AreEqual(0, FNotInChain.Exit, 'planned (exit 0)');
  Assert.IsTrue(FNotInChain.Text.Contains('  R1NotePtr := R1Note;'), '[' + FNotInChain.Verdict + ' / ' + FNotInChain.Refusals + ']');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d1CyclefixC3FalsePositivesTest);

end.
