unit DLT.T2e1.FunctionResultWhileTrueExit;

/// <summary>function-result-not-set: a function whose only way out of an endless loop (while True / repeat until False) is Exit(x) sets its result and stays quiet, while a loop with Break, a bounded loop or a bounded repeat without a tail still fires.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (7 Checks -> 7 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_function_result_while_true_exit.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e1')]
  TDLT2eFunctionResultWhileTrueExitTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>All routine headers located.</summary>
    [Test] procedure HeadersLocated;
    /// <summary>P1: while True + Break, no Result -> fires.</summary>
    [Test] procedure P1WhileTrueBreakFires;
    /// <summary>P2: while A < 9, Exit inside, no tail -> fires.</summary>
    [Test] procedure P2BoundedWhileFires;
    /// <summary>P3: repeat until A > 3, Exit inside -> fires.</summary>
    [Test] procedure P3BoundedRepeatFires;
    /// <summary>G1: while True do case ... Exit(x) stays quiet.</summary>
    [Test] procedure G1WhileTrueCaseExitQuiet;
    /// <summary>G2: repeat ... until False, Exit inside stays quiet.</summary>
    [Test] procedure G2RepeatUntilFalseQuiet;
    /// <summary>G3: while True do begin ... Exit(x) end stays quiet.</summary>
    [Test] procedure G3WhileTrueBlockExitQuiet;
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

procedure TDLT2eFunctionResultWhileTrueExitTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('freswtrue');
  var Fx: string:= TPath.Combine(FWork, 'WhileTrue.pas');
  TT2e.Put(Fx, '''
    unit WhileTrue;
    interface
    type
      TStep = (seEnd, seLine, seCode);
    function G1(A: Integer): Boolean;
    function G2(A: Integer): Integer;
    function G3(A: Integer): Integer;
    function P1(A: Integer): Integer;
    function P2(A: Integer): Integer;
    function P3(A: Integer): Integer;
    implementation
    function Next(A: Integer): TStep;
    begin
      Result:= TStep(A mod 3);
    end;
    function G1(A: Integer): Boolean;
    var i: Integer;
    begin
      i:= 1;
      while True do
      case Next(i) of
        seEnd : Exit(False);
        seLine: Exit(True);
        seCode: Inc(i);
      end;
    end;
    function G2(A: Integer): Integer;
    begin
      repeat
        Inc(A);
        if A > 10 then Exit(A);
      until False;
    end;
    function G3(A: Integer): Integer;
    begin
      while True do
      begin
        Inc(A);
        if A > 10 then Exit(A);
      end;
    end;
    function P1(A: Integer): Integer;
    begin
      while True do
      begin
        Inc(A);
        if A > 10 then Break;
      end;
    end;
    function P2(A: Integer): Integer;
    begin
      while A < 9 do
      begin
        Inc(A);
        if A > 5 then Exit(A);
      end;
    end;
    function P3(A: Integer): Integer;
    begin
      repeat
        Inc(A);
        if A > 5 then Exit(A);
      until A > 3;
    end;
    end.
    ''');
  var Lines: TArray<string>:= TFile.ReadAllLines(Fx);
  var Names: TArray<string>:= ['G1', 'G2', 'G3', 'P1', 'P2', 'P3'];
  var Start: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var N: string in Names do
      for var I: Integer:= High(Lines) downto 0 do
        if Lines[I].StartsWith('function ' + N + '(') then
        begin
          Start.AddOrSetValue(N, I + 1);
          Break;
        end;
    FO.Rec('HeadersLocated', Start.Count = Length(Names), 'a header was not found');
    var Hits: TDLFindings:= TDLJson.Findings(TT2e.Eng(['lint', Fx, '--rule', 'function-result-not-set', '--json'], FWork).StdOut);
    var CountIn: TFunc<string, Integer>:=
      function(pName: string): Integer
      begin
        Result:= -1;
        if not Start.ContainsKey(pName) then
          Exit;
        var Idx: Integer:= TArray.IndexOf<string>(Names, pName);
        var Lo: Integer:= Start[pName];
        var Hi: Integer:= if Idx < High(Names) then Start[Names[Idx + 1]] else Length(Lines) + 1;
        Result:= 0;
        for var H: TDLFinding in Hits.Items do
          if (H.StartLine >= Lo) and (H.StartLine < Hi) then
            Inc(Result);
      end;
    FO.Rec('P1WhileTrueBreakFires', CountIn('P1') >= 1, 'P1 silent');
    FO.Rec('P2BoundedWhileFires', CountIn('P2') >= 1, 'P2 silent');
    FO.Rec('P3BoundedRepeatFires', CountIn('P3') >= 1, 'P3 silent');
    FO.Rec('G1WhileTrueCaseExitQuiet', CountIn('G1') = 0, 'G1 fired');
    FO.Rec('G2RepeatUntilFalseQuiet', CountIn('G2') = 0, 'G2 fired');
    FO.Rec('G3WhileTrueBlockExitQuiet', CountIn('G3') = 0, 'G3 fired');
  finally
    Start.Free;
  end;
end;

procedure TDLT2eFunctionResultWhileTrueExitTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2eFunctionResultWhileTrueExitTest.HeadersLocated;
begin
  FO.Expect('HeadersLocated');
end;

procedure TDLT2eFunctionResultWhileTrueExitTest.P1WhileTrueBreakFires;
begin
  FO.Expect('P1WhileTrueBreakFires');
end;

procedure TDLT2eFunctionResultWhileTrueExitTest.P2BoundedWhileFires;
begin
  FO.Expect('P2BoundedWhileFires');
end;

procedure TDLT2eFunctionResultWhileTrueExitTest.P3BoundedRepeatFires;
begin
  FO.Expect('P3BoundedRepeatFires');
end;

procedure TDLT2eFunctionResultWhileTrueExitTest.G1WhileTrueCaseExitQuiet;
begin
  FO.Expect('G1WhileTrueCaseExitQuiet');
end;

procedure TDLT2eFunctionResultWhileTrueExitTest.G2RepeatUntilFalseQuiet;
begin
  FO.Expect('G2RepeatUntilFalseQuiet');
end;

procedure TDLT2eFunctionResultWhileTrueExitTest.G3WhileTrueBlockExitQuiet;
begin
  FO.Expect('G3WhileTrueBlockExitQuiet');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2eFunctionResultWhileTrueExitTest);

end.
