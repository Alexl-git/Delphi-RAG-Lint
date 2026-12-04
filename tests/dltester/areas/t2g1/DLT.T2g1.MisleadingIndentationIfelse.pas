unit DLT.T2g1.MisleadingIndentationIfelse;

/// <summary>lane 150 LN item 3: misleading-indentation also checks `if .. else` (the else branch is the controlled single statement).
/// Fixture tests\lint\misleading-indentation.pas: line 56 (indented under an if..else) fires, line 61 (aligned) does not; controls: the
/// plain `if` at line 11 fires (the rule is on) and the hit set is exactly lines 11,16,19,36,56.</summary>
/// <remarks>Twin of tests\autotest\run_misleading_indentation_ifelse.ps1, complete (4 tests). Category t2g1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_misleading_indentation_ifelse.ps1 twin.</summary>
  [TestFixture]
  [Category('t2g1')]
  TDLT2g1MisleadingIndentationIfelseTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the lint once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure G1MisleadingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  DLT.Engine,
  DLT.Paths,
  DLT.T2g1.Common;

procedure TDLT2g1MisleadingIndentationIfelseTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2g1misleading');
  try
    var R: TDLRunResult:= TT2g.Eng(Fx, ['lint', TDLPaths.Repo('tests\lint\misleading-indentation.pas'), '--rule', 'misleading-indentation', '--json']);
    var Lines: TStringList:= TStringList.Create;
    try
      Lines.Sorted:= False;
      var B: Integer:= R.StdOut.IndexOf('[');
      var J: TJSONValue:= (if B < 0 then nil else TJSONObject.ParseJSONValue(R.StdOut.Substring(B)));
      try
        if J is TJSONArray then
          for var V: TJSONValue in TJSONArray(J) do
            Lines.Add(Format('%.4d', [C4Int(V, 'start_line')]));
      finally
        J.Free;
      end;
      Lines.Sort;
      var Hits: string:= '';
      for var L: string in Lines do
        Hits:= Hits + (if Hits = '' then '' else ',') + IntToStr(StrToInt(L));
      var Has: TFunc<string, Boolean>:=
        function(pLine: string): Boolean
        begin
          Result:= (',' + Hits + ',').Contains(',' + pLine + ',');
        end;
      var Msg: string:= 'hit lines: [' + Hits + '] exit=' + IntToStr(R.ExitCode);
      FRec.Add('C1', Has('11'), 'control: plain-if line 11 must fire (rule is on). ' + Msg);
      FRec.Add('E1', Has('56'), 'if..else dangling statement line 56 must fire. ' + Msg);
      FRec.Add('E2', not Has('61'), 'aligned statement after if..else line 61 must be silent. ' + Msg);
      FRec.Add('E3', Hits = '11,16,19,36,56', 'expected exactly 11,16,19,36,56. ' + Msg);
    finally
      Lines.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT2g1MisleadingIndentationIfelseTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2g1MisleadingIndentationIfelseTest.G1MisleadingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('G1MisleadingCheck', ['C1', 'E1', 'E2', 'E3']);
  TDUnitX.RegisterTestFixture(TDLT2g1MisleadingIndentationIfelseTest);

end.
