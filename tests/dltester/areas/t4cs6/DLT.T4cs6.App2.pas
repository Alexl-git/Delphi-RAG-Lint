unit DLT.T4cs6.App2;

/// <summary>Twin of run_v152_APP2.ps1 (1.52 lane APP2, owner ruling 2026-11-17): ui-call-in-console-or-service follows calls into OTHER units. A console program calling a routine of a used unit that shows a dialog (directly, or through another routine) is reported in the program by lint-all; Hello (no dialog) is silent, UOther.Hello (unused unit) never leaks, the same calls in a program without APPTYPE CONSOLE are silent, and --rule reaches the cross-unit findings.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1 (ids = the runner Check names). Fixtures tests\fixtures\v152-app2\console and gui are copied into the scratch folder and indexed into their own DBs by the spawned engine. Category t4cs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_APP2.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs6')]
  TDLT4cs6App2Test = class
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
    procedure T4cs6App2_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

const
  ID_C0 = 'c0 positive control: per-file rule fires on a direct dialog call';
  ID_C1 = 'c1 console: Hello (no dialog) is silent';
  ID_C2 = 'c2 console: ShowDone fires';
  ID_C3 = 'c3 console: WrapDone (transitive) fires';
  ID_C4 = 'c4 console: qualified UDialogs.ShowDone fires';
  ID_C5 = 'c5 console: exactly lines 10,11,12 (UOther.Hello does not leak)';
  ID_C6 = 'c6 gui: same calls are silent (twin of c2)';
  ID_C7 = 'c7 --rule reaches the cross-unit findings';
  RULE = 'ui-call-in-console-or-service';
  LINE_HELLO = 9;
  LINE_SHOWDONE = 10;
  LINE_WRAPDONE = 11;
  LINE_QUALIFIED = 12;
  CONSOLE_FINDINGS = 3;

/// <summary>The findings of one rule from lint-all over a DB (the runner's Get-Findings).</summary>
function RuleFinds(pFx: TC4Fx; const pDb: string; const pExtra: array of string): TArray<TTwinFind>;
begin
  var A: TArray<string>:= ['lint-all', '--db', pDb, '--json'];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= nil;
  for var F: TTwinFind in TTwinKit.FindsOf(TT3.Go(pFx, A).StdOut) do
    if SameText(F.Rule, RULE) then
      Result:= Result + [F];
end;

procedure TDLT4cs6App2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs6app2');
  try
    Fx.CopyFixture('tests\fixtures\v152-app2\console', 'console');
    Fx.CopyFixture('tests\fixtures\v152-app2\gui', 'gui');
    var DbC: string:= Fx.P('console.sqlite');
    var DbG: string:= Fx.P('gui.sqlite');
    TT3.Go(Fx, ['index', Fx.P('console'), '--db', DbC]);
    TT3.Go(Fx, ['index', Fx.P('gui'), '--db', DbG]);
    Fx.Put('Direct.pas', 'program Direct;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses Vcl.Dialogs;'#10#10'begin'#10'  ShowMessage(''x'');'#10'end.'#10);
    var D0: TArray<TTwinFind>:= TTwinKit.FindsOf(TT3.Go(Fx, ['lint', Fx.P('Direct.pas'), '--json']).StdOut);
    FRec.Add(ID_C0, Length(TT4cs6.Lines(D0, RULE)) >= 1, 'no finding on a direct dialog call');
    var Lines: TArray<Integer>:= TT4cs6.Lines(RuleFinds(Fx, DbC, []), RULE, 'ConsoleProg.dpr');
    FRec.Add(ID_C1, not TT4cs6.Has(Lines, LINE_HELLO), TT4cs6.SortedShow(Lines));
    FRec.Add(ID_C2, TT4cs6.Has(Lines, LINE_SHOWDONE), TT4cs6.SortedShow(Lines));
    FRec.Add(ID_C3, TT4cs6.Has(Lines, LINE_WRAPDONE), TT4cs6.SortedShow(Lines));
    FRec.Add(ID_C4, TT4cs6.Has(Lines, LINE_QUALIFIED), TT4cs6.SortedShow(Lines));
    FRec.Add(ID_C5, TT4cs6.SortedShow(Lines) = '10,11,12', 'got ' + TT4cs6.SortedShow(Lines));
    var Gui: TArray<Integer>:= TT4cs6.Lines(RuleFinds(Fx, DbG, []), RULE, 'GuiProg.dpr');
    FRec.Add(ID_C6, Length(Gui) = 0, 'got ' + TT4cs6.SortedShow(Gui));
    var Only: TArray<Integer>:= TT4cs6.Lines(RuleFinds(Fx, DbC, ['--rule', RULE]), RULE, 'ConsoleProg.dpr');
    FRec.Add(ID_C7, Length(Only) = CONSOLE_FINDINGS, 'got ' + IntToStr(Length(Only)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs6App2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs6App2Test.T4cs6App2_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs6App2_Check', [
    ID_C0,
    ID_C1,
    ID_C2,
    ID_C3,
    ID_C4,
    ID_C5,
    ID_C6,
    ID_C7]);
  TDUnitX.RegisterTestFixture(TDLT4cs6App2Test);

end.
