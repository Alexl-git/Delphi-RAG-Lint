unit DLT.T2e2.FinallyLeadingComment;

/// <summary>A leading line or brace comment inside a finally block does not hide a use-before-assignment (the finally body is in the CFG) nor create a write-only-local false positive; except bodies and the plain finally shape stay silent; two liveness controls prove the rules are on.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (8 Checks -> 8 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_finally_leading_comment.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fFinallyLeadingCommentTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1: write-only-local is live.</summary>
    [Test] procedure P1WriteOnlyLocalIsLive;
    /// <summary>P2: used-before-assignment is live.</summary>
    [Test] procedure P2UbaIsLive;
    /// <summary>P3: finally bodies are analysed.</summary>
    [Test] procedure P3FinallyBodiesAnalysed;
    /// <summary>P4: a line comment does not hide a use-before-assignment.</summary>
    [Test] procedure P4LineCommentKeepsUba;
    /// <summary>P5: a line comment does not hide the read of a local.</summary>
    [Test] procedure P5LineCommentKeepsRead;
    /// <summary>P6: a brace comment does not either.</summary>
    [Test] procedure P6BraceCommentKeepsRead;
    /// <summary>P7: except was never affected and still is not.</summary>
    [Test] procedure P7ExceptStaysSilent;
    /// <summary>P8: the plain finally shape stays silent.</summary>
    [Test] procedure P8PlainFinallyStaysSilent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

function RoutineAt(const pLines: TArray<string>; pLine: Integer): string;
begin
  Result:= '?';
  for var I: Integer:= 0 to pLine - 1 do
    if I <= High(pLines) then
      begin
        var M: TMatch:= TRegEx.Match(pLines[I], '^(?:procedure|function)\s+(\w+)\s*(?:\(|:|;)');
        if M.Success then
          Result:= M.Groups[1].Value;
      end;
end;

function Fired(const pOut: TArray<string>; const pLines: TArray<string>; const pRule, pRoutine: string): Boolean;
begin
  Result:= False;
  for var L: string in pOut do
    begin
      var M: TMatch:= TRegEx.Match(L, 'uFinallyComment\.pas:(\d+):\d+\s+\[\w+\]\s+' + TRegEx.Escape(pRule));
      if M.Success and (RoutineAt(pLines, StrToInt(M.Groups[1].Value)) = pRoutine) then
        Exit(True);
    end;
end;

procedure TDLT2fFinallyLeadingCommentTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('finlead');
  var Pas: string:= TPath.Combine(FWork, 'uFinallyComment.pas');
  TT2e.Put(Pas, '''
    unit uFinallyComment;
    interface
    procedure P1_RuleIsLive;
    procedure P2_UbaPlainControl;
    procedure P3_UbaFinallyNoComment;
    procedure P4_UbaFinallyLineComment;
    procedure P5_WolFinallyLineComment;
    procedure P6_WolFinallyBraceComment;
    procedure P7_ExceptLeadingComment;
    procedure P8_WolFinallyNoComment;
    implementation
    type
      TThing = class
        procedure Go;
      end;
    var
      GFlag: Boolean;
    procedure TThing.Go;
    begin
    end;
    { P1: a genuine write-only local. MUST FIRE. }
    procedure P1_RuleIsLive;
    var
      Z: Integer;
    begin
      Z := 1;
      GFlag := True;
    end;
    { P2: a genuine use-before-assignment with no try at all. MUST FIRE. }
    procedure P2_UbaPlainControl;
    var
      A, B: Integer;
    begin
      B := A;
      GFlag := B > 0;
    end;
    { P3: use-before-assignment inside a finally, no comment. MUST FIRE. }
    procedure P3_UbaFinallyNoComment;
    var
      A, B: Integer;
    begin
      try
        GFlag := True;
      finally
        B := A;
        GFlag := B > 0;
      end;
    end;
    { P4: identical, but the finally opens with a line comment. MUST FIRE. }
    procedure P4_UbaFinallyLineComment;
    var
      A, B: Integer;
    begin
      try
        GFlag := True;
      finally
        // leading comment
        B := A;
        GFlag := B > 0;
      end;
    end;
    { P5: the local's ONLY read is in the finally, after a line comment. MUST NOT FIRE. }
    procedure P5_WolFinallyLineComment;
    var
      LThread: TThing;
    begin
      LThread := TThing.Create;
      try
        GFlag := True;
      finally
        // leading comment
        LThread.Free;
      end;
    end;
    { P6: the same with a BRACE comment. MUST NOT FIRE. }
    procedure P6_WolFinallyBraceComment;
    var
      LThread: TThing;
    begin
      LThread := TThing.Create;
      try
        GFlag := True;
      finally
        { brace comment }
        LThread.Free;
      end;
    end;
    { P7: except was never affected. MUST NOT FIRE. }
    procedure P7_ExceptLeadingComment;
    var
      LThread: TThing;
    begin
      LThread := TThing.Create;
      try
        GFlag := True;
      except
        // leading comment
        LThread.Free;
      end;
    end;
    { P8: the plain shape, no comment. MUST NOT FIRE. }
    procedure P8_WolFinallyNoComment;
    var
      LThread: TThing;
    begin
      LThread := TThing.Create;
      try
        GFlag := True;
      finally
        LThread.Free;
      end;
    end;
    end.
    ''');
  var Db: string:= TPath.Combine(FWork, 'fc.sqlite');
  TT2e.Idx(FWork, Db);
  var Out: TArray<string>:= TT2e.Eng(['lint', Pas, '--db', Db]).Both.Split([#10]);
  var Lines: TArray<string>:= TFile.ReadAllLines(Pas);
  FO.Rec('P1WriteOnlyLocalIsLive', Fired(Out, Lines, 'write-only-local', 'P1_RuleIsLive'), 'a genuine write-only local must be reported');
  FO.Rec('P2UbaIsLive', Fired(Out, Lines, 'used-before-assignment', 'P2_UbaPlainControl'), 'needs --db; without an index this rule does not run');
  FO.Rec('P3FinallyBodiesAnalysed', Fired(Out, Lines, 'used-before-assignment', 'P3_UbaFinallyNoComment'), 'a use-before-assignment inside a plain finally');
  FO.Rec('P4LineCommentKeepsUba', Fired(Out, Lines, 'used-before-assignment', 'P4_UbaFinallyLineComment'), 'the finally block was not in the CFG');
  FO.Rec('P5LineCommentKeepsRead', not Fired(Out, Lines, 'write-only-local', 'P5_WolFinallyLineComment'), 'write-only-local false positive after a line comment');
  FO.Rec('P6BraceCommentKeepsRead', not Fired(Out, Lines, 'write-only-local', 'P6_WolFinallyBraceComment'), 'write-only-local false positive after a brace comment');
  FO.Rec('P7ExceptStaysSilent', not Fired(Out, Lines, 'write-only-local', 'P7_ExceptLeadingComment'), 'write-only-local fired in the except shape');
  FO.Rec('P8PlainFinallyStaysSilent', not Fired(Out, Lines, 'write-only-local', 'P8_WolFinallyNoComment'), 'write-only-local fired on the plain shape');
end;

procedure TDLT2fFinallyLeadingCommentTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fFinallyLeadingCommentTest.P1WriteOnlyLocalIsLive;
begin
  FO.Expect('P1WriteOnlyLocalIsLive');
end;

procedure TDLT2fFinallyLeadingCommentTest.P2UbaIsLive;
begin
  FO.Expect('P2UbaIsLive');
end;

procedure TDLT2fFinallyLeadingCommentTest.P3FinallyBodiesAnalysed;
begin
  FO.Expect('P3FinallyBodiesAnalysed');
end;

procedure TDLT2fFinallyLeadingCommentTest.P4LineCommentKeepsUba;
begin
  FO.Expect('P4LineCommentKeepsUba');
end;

procedure TDLT2fFinallyLeadingCommentTest.P5LineCommentKeepsRead;
begin
  FO.Expect('P5LineCommentKeepsRead');
end;

procedure TDLT2fFinallyLeadingCommentTest.P6BraceCommentKeepsRead;
begin
  FO.Expect('P6BraceCommentKeepsRead');
end;

procedure TDLT2fFinallyLeadingCommentTest.P7ExceptStaysSilent;
begin
  FO.Expect('P7ExceptStaysSilent');
end;

procedure TDLT2fFinallyLeadingCommentTest.P8PlainFinallyStaysSilent;
begin
  FO.Expect('P8PlainFinallyStaysSilent');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fFinallyLeadingCommentTest);

end.
