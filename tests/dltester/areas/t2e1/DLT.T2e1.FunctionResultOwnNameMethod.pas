unit DLT.T2e1.FunctionResultOwnNameMethod;

/// <summary>function-result-not-set: assigning a function's own name (Bar := 1, Get := Default(T), F := 1) sets Result and must not fire, while a method that never assigns Result still does (positive control).</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (6 Checks -> 6 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_function_result_own_name_method.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e1')]
  TDLT2eFunctionResultOwnNameMethodTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>All four routine headers located.</summary>
    [Test] procedure HeadersLocated;
    /// <summary>Positive control: TFoo.Baz never assigns Result -> fires.</summary>
    [Test] procedure PositiveBazFires;
    /// <summary>Every finding carries a start_line (shape check).</summary>
    [Test] procedure FindingsCarryStartLine;
    /// <summary>TFoo.Bar: Bar := 1 does not fire.</summary>
    [Test] procedure MethodOwnNameAssignQuiet;
    /// <summary>TBox<T>.Get: Get := Default(T) does not fire.</summary>
    [Test] procedure GenericOwnNameAssignQuiet;
    /// <summary>Free F: F := 1 (existing alias) does not fire.</summary>
    [Test] procedure FreeFunctionAliasQuiet;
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

function LineOfTrim(const pLines: TArray<string>; const pNeedle: string; pLast: Boolean): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Trim = pNeedle then
    begin
      Result:= I + 1;
      if not pLast then
        Exit;
    end;
end;

procedure TDLT2eFunctionResultOwnNameMethodTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('fresown');
  var Fx: string:= TPath.Combine(FWork, 'OwnNameMethod.pas');
  TT2e.Put(Fx, '''
    unit OwnNameMethod;
    interface
    type
      TFoo = class
        function Bar: Integer;
        function Baz: Integer;
      end;
      TBox<T> = class
        function Get: T;
      end;
    function F: Integer;
    implementation
    function TFoo.Bar: Integer;
    begin
      Bar := 1;
    end;
    function TFoo.Baz: Integer;
    begin
      Writeln('none');
    end;
    function TBox<T>.Get: T;
    begin
      Get := Default(T);
    end;
    function F: Integer;
    begin
      F := 1;
    end;
    end.
    ''');
  var Lines: TArray<string>:= TFile.ReadAllLines(Fx);
  var LnBar: Integer:= LineOfTrim(Lines, 'function TFoo.Bar: Integer;', False);
  var LnBaz: Integer:= LineOfTrim(Lines, 'function TFoo.Baz: Integer;', False);
  var LnGet: Integer:= LineOfTrim(Lines, 'function TBox<T>.Get: T;', False);
  var LnF: Integer:= LineOfTrim(Lines, 'function F: Integer;', True);
  FO.Rec('HeadersLocated', (LnBar > 0) and (LnBaz > 0) and (LnGet > 0) and (LnF > 0), 'a header was not found');
  var Hits: TDLFindings:= TDLJson.Findings(TT2e.Eng(['lint', Fx, '--rule', 'function-result-not-set', '--json'], FWork).StdOut);
  var InSpan: TFunc<Integer, Integer, Integer>:=
    function(pLo, pHi: Integer): Integer
    begin
      Result:= 0;
      for var H: TDLFinding in Hits.Items do
        if (H.Rule = 'function-result-not-set') and (H.StartLine >= pLo) and (H.StartLine <= pHi) then
          Inc(Result);
    end;
  FO.Rec('PositiveBazFires', InSpan(LnBaz, LnGet - 1) >= 1, 'Baz never assigns Result');
  var NoLine: Integer:= 0;
  for var H: TDLFinding in Hits.Items do
    if H.StartLine = 0 then
      Inc(NoLine);
  FO.Rec('FindingsCarryStartLine', Hits.Parsed and (NoLine = 0), 'a finding without start_line');
  FO.Rec('MethodOwnNameAssignQuiet', InSpan(LnBar, LnBaz - 1) = 0, 'fired on Bar');
  FO.Rec('GenericOwnNameAssignQuiet', InSpan(LnGet, LnF - 1) = 0, 'fired on Get');
  FO.Rec('FreeFunctionAliasQuiet', InSpan(LnF, Length(Lines)) = 0, 'fired on F');
end;

procedure TDLT2eFunctionResultOwnNameMethodTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2eFunctionResultOwnNameMethodTest.HeadersLocated;
begin
  FO.Expect('HeadersLocated');
end;

procedure TDLT2eFunctionResultOwnNameMethodTest.PositiveBazFires;
begin
  FO.Expect('PositiveBazFires');
end;

procedure TDLT2eFunctionResultOwnNameMethodTest.FindingsCarryStartLine;
begin
  FO.Expect('FindingsCarryStartLine');
end;

procedure TDLT2eFunctionResultOwnNameMethodTest.MethodOwnNameAssignQuiet;
begin
  FO.Expect('MethodOwnNameAssignQuiet');
end;

procedure TDLT2eFunctionResultOwnNameMethodTest.GenericOwnNameAssignQuiet;
begin
  FO.Expect('GenericOwnNameAssignQuiet');
end;

procedure TDLT2eFunctionResultOwnNameMethodTest.FreeFunctionAliasQuiet;
begin
  FO.Expect('FreeFunctionAliasQuiet');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2eFunctionResultOwnNameMethodTest);

end.
