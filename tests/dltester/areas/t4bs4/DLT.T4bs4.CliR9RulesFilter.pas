unit DLT.T4bs4.CliR9RulesFilter;

/// <summary>Twin of run_v1511_CLI_r9_rules_filter.ps1: rules --rule <id> lists that one rule (text and --json, summary counts the filtered set), --rule a,b lists both, an unknown id exits 2; a plain rules --json still lists the whole catalog.</summary>
/// <remarks>Same 6 checks as the runner (one test per Check line). No fixture; the engine catalog is read through spawned rules runs. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_CLI_r9_rules_filter.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4CliR9RulesFilterTest = class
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
    procedure T1CliR9RulesFilterCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;


procedure TDLT4bs4CliR9RulesFilterTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4r9');
  try
    var Cnt: TFunc<TArray<string>, string>:=
      function(pArgs: TArray<string>): string
      begin
        Result:= TT3.Go(Fx, pArgs).StdOut;
      end;
    var Ids: TFunc<string, string>:=
      function(pText: string): string
      begin
        Result:= '';
        var J: TJSONValue:= TJSONObject.ParseJSONValue(pText);
        try
          var Rs: TJSONValue:= (if J = nil then nil else J.FindValue('rules'));
          if Rs is TJSONArray then
          begin
            var L: TStringList:= TStringList.Create;
            try
              for var R: TJSONValue in TJSONArray(Rs) do
                L.Add(R.GetValue<string>('id', ''));
              L.Sort;
              L.Delimiter:= ',';
              L.StrictDelimiter:= True;
              Result:= IntToStr(L.Count) + ':' + L.DelimitedText;
            finally
              L.Free;
            end;
          end;
        finally
          J.Free;
        end;
      end;
    var AllCount: Integer:= StrToIntDef((Ids(Cnt(['rules', '--json'])) + ':').Split([':'])[0], 0);
    FRec.Add('control: rules --json lists more than 100 rules', AllCount > 100, IntToStr(AllCount));  // dl:ok magic-literal@fd5d -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    var One: string:= Cnt(['rules', '--rule', 'threadvar-managed', '--json']);
    FRec.Add('rules --rule <id> --json: exactly that rule', Ids(One) = '1:threadvar-managed', Ids(One));
    var Total: Integer:= -1;
    var J1: TJSONValue:= TJSONObject.ParseJSONValue(One);
    try
      if J1 <> nil then
        Total:= J1.GetValue<Integer>('summary.total', -1);
    finally
      J1.Free;
    end;
    FRec.Add('rules --rule <id> --json: summary.total = 1', Total = 1, IntToStr(Total));
    var Txt: string:= TT3.Go(Fx, ['rules', '--rule', 'threadvar-managed']).Both;
    FRec.Add('rules --rule <id> text: 1 rule, the id is listed', TT4s.Rx(Txt, '(?m)^1 rules across 1 categories') and TT4s.Rx(Txt, '(?m)^\s+threadvar-managed\s'), Txt);
    var Two: string:= Ids(Cnt(['rules', '--rule', 'dictionary-get-without-check,threadvar-managed', '--json']));
    FRec.Add('rules --rule a,b --json: both, nothing else', Two = '2:dictionary-get-without-check,threadvar-managed', Two);
    var Ex: Integer:= TT3.Go(Fx, ['rules', '--rule', 'no-such-rule-xyz']).ExitCode;
    FRec.Add('rules --rule <unknown>: exit 2', Ex = 2, 'exit=' + IntToStr(Ex));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4CliR9RulesFilterTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4CliR9RulesFilterTest.T1CliR9RulesFilterCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CliR9RulesFilterCheck', ['control: rules --json lists more than 100 rules',
    'rules --rule <id> --json: exactly that rule',
    'rules --rule <id> --json: summary.total = 1',
    'rules --rule <id> text: 1 rule, the id is listed',
    'rules --rule a,b --json: both, nothing else',
    'rules --rule <unknown>: exit 2']);
  TDUnitX.RegisterTestFixture(TDLT4bs4CliR9RulesFilterTest);

end.