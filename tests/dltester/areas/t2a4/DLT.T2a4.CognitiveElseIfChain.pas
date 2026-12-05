unit DLT.T2a4.CognitiveElseIfChain;

/// <summary>cognitive-complexity scores `else if` as +1 with NO nesting increment (SonarSource spec): a flat
/// 100-arm ladder scores linearly (E1), also inside a `while` (E2); 12 nested ifs still score exactly 78 (P1);
/// a deep nest inside an else-if arm still costs its nesting (P2).</summary>
/// <remarks>Twin of tests\autotest\run_cognitive_else_if_chain.ps1 (5 checks -> 5 tests, same expectations),
/// asserted on `lint --rule cognitive-complexity --json` (bare array, start_line). Category t2a4.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>run_cognitive_else_if_chain.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a4')]
  TDLT2a4CognitiveElseIfChainTest = class
  strict private
    FWork: string;
    FFx: string;
    FRoot: TJSONValue;
    function ScoreAt(const pName: string): Integer;
  public
    /// <summary>Writes the fixture and lints it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Findings carry start_line (shape).</summary>
    [Test] procedure FindingsCarryStartLine;
    /// <summary>E1: the flat ladder scores linearly.</summary>
    [Test] procedure FlatLadderLinear;
    /// <summary>E2: the ladder inside a while scores linearly.</summary>
    [Test] procedure LadderInWhileLinear;
    /// <summary>P1: POSITIVE CONTROL: twelve nested ifs score exactly 78.</summary>
    [Test] procedure NestedIfsScore78;
    /// <summary>P2: nesting inside an else-if arm still costs (at least 66).</summary>
    [Test] procedure NestInsideElseIfArmCosts;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a4.Common;

const
  ARMS = 100;
  NESTED_12_SCORE = 78;  // 1+2+..+12
  LINEAR_FACTOR = 2;  // linear = under two points per arm
  MIN_NESTED_SCORE = 66;  // the nest alone is 1+2+..+11

function TDLT2a4CognitiveElseIfChainTest.ScoreAt(const pName: string): Integer;
begin
  Result:= -1;
  var Lines: TArray<string>:= TFile.ReadAllLines(FFx);
  var Ln: Integer:= -1;
  for var I: Integer:= High(Lines) downto 0 do
    if TRegEx.IsMatch(Lines[I], '^function ' + pName + '\(') then
    begin
      Ln:= I + 1;
      Break;
    end;
  if FRoot is not TJSONArray then Exit;
  for var J: Integer:= 0 to TJSONArray(FRoot).Count - 1 do
  begin
    var O: TJSONObject:= TJSONArray(FRoot).Items[J] as TJSONObject;
    if TT2a.Str(O, 'start_line') = IntToStr(Ln) then
    begin
      var M: TMatch:= TRegEx.Match(TT2a.Str(O, 'message'), 'complexity (\d+)');
      if M.Success then Exit(StrToInt(M.Groups[1].Value));
    end;
  end;
end;

procedure TDLT2a4CognitiveElseIfChainTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('cogelseif');
  FFx:= TPath.Combine(FWork, 'CogElseIf.pas');
  var Ladder: string:= '  if A = 0 then begin R:= 0; end' + #13#10;
  for var K: Integer:= 1 to ARMS - 1 do
    Ladder:= Ladder + '  else if A = ' + IntToStr(K) + ' then begin R:= ' + IntToStr(K) + '; end' + #13#10;
  Ladder:= Ladder + '  else begin R:= -1; end;' + #13#10;
  var Body: string:= TT2a.Join(['unit CogElseIf;', 'interface', 'function E1(A: Integer): Integer;',
    'function E2(A: Integer): Integer;', 'function P1(A, B: Integer): Integer;', 'function P2(A, B: Integer): Integer;',
    'implementation', 'function E1(A: Integer): Integer;', 'var R: Integer;', 'begin', '  R:= 0;']) +
    Ladder + TT2a.Join(['  Result:= R;', 'end;', 'function E2(A: Integer): Integer;', 'var R: Integer;', 'begin', '  R:= 0;',
    '  while R < 3 do', '  begin']) + Ladder + TT2a.Join(['    Inc(R);', '  end;', '  Result:= R;', 'end;',
    'function P1(A, B: Integer): Integer;', 'begin', '  Result:= 0;',
    '  if A > 0 then if A > 1 then if A > 2 then if A > 3 then if A > 4 then if A > 5 then if A > 6 then',
    '  if A > 7 then if A > 8 then if A > 9 then if A > 10 then if A > 11 then', '    Result:= 1;', 'end;',
    'function P2(A, B: Integer): Integer;', 'var R: Integer;', 'begin', '  R:= 0;', '  if A = 0 then begin R:= 0; end',
    '  else if A = 1 then', '  begin',
    '    if B > 0 then if B > 1 then if B > 2 then if B > 3 then if B > 4 then if B > 5 then',
    '    if B > 6 then if B > 7 then if B > 8 then if B > 9 then if B > 10 then R:= 9;', '  end',
    '  else begin R:= -1; end;', '  Result:= R;', 'end;', 'end.']);
  TDLWorkDir.WriteAsciiCrlf(FFx, Body);
  FRoot:= TT2a.Parse(TDLEngine.Run(['lint', FFx, '--rule', 'cognitive-complexity', '--json'], FWork).StdOut);
end;

procedure TDLT2a4CognitiveElseIfChainTest.TearDownFixture;
begin
  FRoot.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a4CognitiveElseIfChainTest.FindingsCarryStartLine;
begin
  var F: TJSONObject:= TT2a.FirstObject(FRoot);
  Assert.IsTrue((F <> nil) and (TT2a.Str(F, 'start_line') <> '<absent>'), 'first finding has start_line');
end;

procedure TDLT2a4CognitiveElseIfChainTest.FlatLadderLinear;
begin
  var S: Integer:= ScoreAt('E1');
  Assert.IsTrue((S >= 0) and (S < LINEAR_FACTOR * ARMS), Format('score=%d arms=%d', [S, ARMS]));
end;

procedure TDLT2a4CognitiveElseIfChainTest.LadderInWhileLinear;
begin
  var S: Integer:= ScoreAt('E2');
  Assert.IsTrue((S >= 0) and (S < LINEAR_FACTOR * ARMS), Format('score=%d', [S]));
end;

procedure TDLT2a4CognitiveElseIfChainTest.NestedIfsScore78;
begin
  Assert.AreEqual(NESTED_12_SCORE, ScoreAt('P1'), 'score');
end;

procedure TDLT2a4CognitiveElseIfChainTest.NestInsideElseIfArmCosts;
begin
  var S: Integer:= ScoreAt('P2');
  Assert.IsTrue(S >= MIN_NESTED_SCORE, Format('score=%d', [S]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a4CognitiveElseIfChainTest);

end.
