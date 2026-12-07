unit DLT.T4as1.LintallOrderStableAcrossReindex;

/// <summary>Twin of run_lintall_order_stable_across_reindex.ps1: lint-all emits class-metrics findings in source order (path, line), and its output is byte-identical after a --force-reparse reindex (30 files x 11 subclasses make too-many-children fire in each, large enough that dictionary order would diverge from file order).</summary>
/// <remarks>Same 3 checks as the runner (positive control, source order, byte-identical). The engine is SPAWNED (fresh-process output ordering is the property); fixtures are generated as the runner does. Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lintall_order_stable_across_reindex.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1LintallOrderStableAcrossReindexTest = class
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
    procedure T1OrderStableCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.T4as1.Common;

const
  UnitCount = 30;
  KidCount = 11;
  MinFindings = 25;

/// <summary>One generated fixture unit: a base class plus KidCount subclasses.</summary>
function UnitText(const pU: string): string;
begin
  var L: TArray<string>:= ['unit ' + pU + ';', '', 'interface', '', 'type', '  TBase' + pU + ' = class', '  public', '    procedure Go;', '  end;', ''];
  for var I: Integer:= 1 to KidCount do
    L:= L + ['  TKid' + pU + IntToStr(I) + ' = class(TBase' + pU + ')', '  end;'];
  L:= L + ['', 'implementation', '', 'procedure TBase' + pU + '.Go;', 'begin', 'end;', '', 'end.'];
  Result:= TT4.Ln(L);
end;

procedure TDLT4as1LintallOrderStableAcrossReindexTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as1order');
  try
    for var I: Integer:= 1 to UnitCount do
      Fx.Put('src\u' + Format('%.2d', [I]) + '.pas', UnitText('u' + Format('%.2d', [I])));
    var Db: string:= Fx.P('order.sqlite');
    TT4.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    var Out1: string:= TT4.Go(Fx, ['lint-all', '--db', Db, '--quiet']).StdOut;
    var N: Integer:= TRegEx.Matches(Out1, 'too-many-children').Count;
    FRec.Add('POSITIVE CONTROL: the fixture trips class-metrics in many files', N >= MinFindings, 'too-many-children findings=' + IntToStr(N));

    var Keys: TArray<string>:= nil;
    var Ls: TStringList:= TStringList.Create;
    try
      Ls.Text:= Out1;
      for var S: string in Ls do
        if S.Contains('too-many-children') then
        begin
          var M: TMatch:= TRegEx.Match(S, '^(.+?\.pas):(\d+):');
          if M.Success then
            Keys:= Keys + [M.Groups[1].Value + #1 + Format('%.8d', [StrToInt(M.Groups[2].Value)])];
        end;
    finally
      Ls.Free;
    end;
    var InOrder: Boolean:= True;
    var Bad: string:= '';
    for var I: Integer:= 1 to High(Keys) do
      if CompareText(Keys[I - 1], Keys[I]) > 0 then
      begin
        InOrder:= False;
        Bad:= 'first out-of-place at #' + IntToStr(I + 1);
        Break;
      end;
    FRec.Add('class-metrics findings are emitted in source order (path, line)', InOrder, Bad);

    TT4.Go(Fx, ['index', Fx.P('src'), '--db', Db, '--force-reparse']);
    var Out2: string:= TT4.Go(Fx, ['lint-all', '--db', Db, '--quiet']).StdOut;
    FRec.Add('lint-all output is byte-identical across a reindex', Out1 = Out2);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as1LintallOrderStableAcrossReindexTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1LintallOrderStableAcrossReindexTest.T1OrderStableCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OrderStableCheck', ['POSITIVE CONTROL: the fixture trips class-metrics in many files', 'class-metrics findings are emitted in source order (path, line)',
    'lint-all output is byte-identical across a reindex']);
  TDUnitX.RegisterTestFixture(TDLT4as1LintallOrderStableAcrossReindexTest);

end.
