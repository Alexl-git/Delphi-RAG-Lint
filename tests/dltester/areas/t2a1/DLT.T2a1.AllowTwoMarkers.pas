unit DLT.T2a1.AllowTwoMarkers;

/// <summary>`allow` on a line carrying two `dl:ok` comments re-hashes only the comment of the named rule, keeps each
/// reason with its rule, and adds a new rule to the last comment.</summary>
/// <remarks>Twin of tests\autotest\run_allow_two_markers.ps1 (6 checks -> 6 tests, same expectations; the four
/// successive allow calls run once in the fixture set-up, each test reads the line after its step). Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_allow_two_markers.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a1')]
  TDLT2a1AllowTwoMarkersTest = class
  strict private
    FWork: string;
    FStep1, FStep3, FStep4, FStep5: string;
  public
    /// <summary>Writes the fixture and applies the four allow steps.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>1 rule A re-hashed.</summary>
    [Test] procedure RuleARehashed;
    /// <summary>1 comment B untouched.</summary>
    [Test] procedure CommentBUntouched;
    /// <summary>2 each reason exactly once.</summary>
    [Test] procedure EachReasonOnce;
    /// <summary>3 CONTROL single marker re-hashed, reason kept.</summary>
    [Test] procedure ControlSingleMarkerRehashed;
    /// <summary>4 second click re-hashes B, reasons stay with their rule.</summary>
    [Test] procedure SecondClickRehashesB;
    /// <summary>5 CONTROL new rule goes to the last comment, first untouched.</summary>
    [Test] procedure ControlNewRuleGoesToLastComment;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a1;

procedure TDLT2a1AllowTwoMarkersTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a1twomarkers');
  var Pas: string:= TPath.Combine(FWork, 'uTwo.pas');
  TT2a1.PutLines(Pas, ['unit uTwo;', '', 'interface', '', 'procedure P(const A: array of string; out O: string);', '',
    'implementation', '', 'procedure P(const A: array of string; out O: string);', 'var', '  I: Integer;',
    '  S: string;', 'begin', '  S := '''';', '  for I := 0 to High(A) do',
    '    begin S := S + A[I]; Beep; end; // dl:ok concat-in-loop@0000 -- reason one // dl:ok magic-literal@0000 -- reason two',
    '  O := S; // dl:ok concat-in-loop@0000 -- solo reason', 'end;', '', 'end.']);
  TDLEngine.Run(['allow', Pas, '--fix-line', '16', '--fix-rule', 'concat-in-loop', '--apply'], FWork);
  FStep1:= TT2a1.GetLines(Pas)[15];
  TDLEngine.Run(['allow', Pas, '--fix-line', '17', '--fix-rule', 'concat-in-loop', '--apply'], FWork);
  FStep3:= TT2a1.GetLines(Pas)[16];
  TDLEngine.Run(['allow', Pas, '--fix-line', '16', '--fix-rule', 'magic-literal', '--apply'], FWork);
  FStep4:= TT2a1.GetLines(Pas)[15];
  TDLEngine.Run(['allow', Pas, '--fix-line', '16', '--fix-rule', 'multiple-statements-per-line', '--apply'], FWork);
  FStep5:= TT2a1.GetLines(Pas)[15];
end;

procedure TDLT2a1AllowTwoMarkersTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1AllowTwoMarkersTest.RuleARehashed;
begin
  Assert.IsTrue(TRegEx.IsMatch(FStep1, 'concat-in-loop@(?!0000)[0-9a-f]{4} -- reason one'), '1 rule A re-hashed: ' + FStep1);
end;

procedure TDLT2a1AllowTwoMarkersTest.CommentBUntouched;
begin
  Assert.IsTrue(FStep1.EndsWith('// dl:ok magic-literal@0000 -- reason two'), '1 comment B untouched: ' + FStep1);
end;

procedure TDLT2a1AllowTwoMarkersTest.EachReasonOnce;
begin
  Assert.IsTrue((TRegEx.Matches(FStep1, 'reason one').Count = 1) and (TRegEx.Matches(FStep1, 'reason two').Count = 1), '2 each reason exactly once: ' + FStep1);
end;

procedure TDLT2a1AllowTwoMarkersTest.ControlSingleMarkerRehashed;
begin
  Assert.IsTrue(TRegEx.IsMatch(FStep3, 'concat-in-loop@(?!0000)[0-9a-f]{4} -- solo reason'), '3 CONTROL single marker re-hashed, reason kept: ' + FStep3);
end;

procedure TDLT2a1AllowTwoMarkersTest.SecondClickRehashesB;
begin
  Assert.IsTrue(TRegEx.IsMatch(FStep4, 'concat-in-loop@(?!0000)[0-9a-f]{4} -- reason one //') and
    TRegEx.IsMatch(FStep4, 'magic-literal@(?!0000)[0-9a-f]{4} -- reason two$'), '4 second click re-hashes B, reasons stay with their rule: ' + FStep4);
end;

procedure TDLT2a1AllowTwoMarkersTest.ControlNewRuleGoesToLastComment;
begin
  Assert.IsTrue(TRegEx.IsMatch(FStep5, '-- reason one // dl:ok magic-literal@[0-9a-f]{4}, multiple-statements-per-line@[0-9a-f]{4} -- reason two$'),
    '5 CONTROL new rule goes to the last comment, first untouched: ' + FStep5);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1AllowTwoMarkersTest);

end.
