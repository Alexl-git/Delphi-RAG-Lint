unit DLT.T2l1.Marks;

/// <summary>Twins of the 1.56 FIRE-marker and console-chain runners run_v156_LEAKFP, MEMA and G62R: a fixture is indexed into a private DB, lint-all runs one rule, and the findings are compared with the expectations of the runner (firing controls, silent cases, defaults).</summary>
/// <remarks>Same expectations as the runners. The engine runs in-process (TDLEngine), one call at a time, stdout only (the runners discard stderr). Scratch folders come from TC4Fx. Category t2l1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_LEAKFP.ps1 twin: object-leak ignores a record Create and still fires on a leaked class.</summary>
  [TestFixture]
  [Category('t2l1')]
  TDLT2l1LeakfpTest = class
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
    procedure L1LeakfpCheck(const pId: string);
  end;

  /// <summary>run_v156_MEMA.ps1 twin: container-items-leak against FIRE markers, with and without the index, and its default state.</summary>
  [TestFixture]
  [Category('t2l1')]
  TDLT2l1MemaTest = class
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
    procedure L1MemaCheck(const pId: string);
  end;

  /// <summary>run_v156_G62R.ps1 twin: ui-call-in-console-or-service follows methods across units (console, service, gui fixtures).</summary>
  [TestFixture]
  [Category('t2l1')]
  TDLT2l1G62rTest = class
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
    procedure L1G62rCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.TwinKit;

const
  MemaRule = 'container-items-leak';
  G62rRule = 'ui-call-in-console-or-service';
  MinMemaControls = 3;
  MemaFires = 6;
  G62rChainFirstLine = 13;
  G62rChainWrapLine = 14;
  G62rQuietLine = 15;
  G62rPingLine = 16;
  G62rLoopLine = 17;
  G62rShowDoneLine = 18;
  G62rSvcGreetLine = 22;
  G62rSvcWrapLine = 23;

/// <summary>Sorted line numbers of the findings of one rule in one file, as "13,14,16".</summary>
function LinesIn(const pAll: TArray<TTwinFind>; const pRule, pFile: string): string;
begin
  var L: TList<Integer>:= TList<Integer>.Create;
  try
    for var F: TTwinFind in pAll do
      if (F.Rule = pRule) and SameText(F.FileName, pFile) then
        L.Add(F.Line);
    L.Sort;
    Result:= '';
    for var N: Integer in L do
      Result:= Result + (if Result = '' then '' else ',') + IntToStr(N);
  finally
    L.Free;
  end;
end;

/// <summary>The message of the first finding of one rule at one line of one file; empty when there is none.</summary>
function MsgAt(const pAll: TArray<TTwinFind>; const pRule, pFile: string; pLine: Integer): string;
begin
  Result:= '';
  for var F: TTwinFind in pAll do
    if (F.Rule = pRule) and SameText(F.FileName, pFile) and (F.Line = pLine) then
      Exit(F.Msg);
end;

/// <summary>Number of findings of one rule.</summary>
function CountRule(const pAll: TArray<TTwinFind>; const pRule: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if F.Rule = pRule then
      Inc(Result);
end;

/// <summary>The sorted, space-joined keys of the list (the runner's "sort | join").</summary>
function SortedJoin(const pList: TArray<string>): string;
begin
  var A: TArray<string>:= Copy(pList);
  TArray.Sort<string>(A);
  Result:= string.Join(' ', A);
end;

procedure TDLT2l1LeakfpTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2lleakfp');
  try
    Fx.CopyFixture('tests\fixtures\v156\LEAKFP', 'src');
    Fx.Put('cfg.json', '{}');
    FRec.Add('index exit 0', TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]).ExitCode = 0, 'the scratch index failed');
    var Want: TArray<string>:= TTwinKit.Wanted(Fx.P('src'), 'object-leak');
    var Got: TArray<string>:= TTwinKit.Keys(TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--config', Fx.P('cfg.json'), '--rule', 'object-leak']));
    FRec.Add('controls', Length(Want) = 1, 'the fixture must have exactly one firing control: ' + IntToStr(Length(Want)));
    FRec.Add('fires', Length(TTwinKit.Minus(Want, Got)) = 0, 'the leaked class is not reported: ' + TTwinKit.Join(Got));
    FRec.Add('silent', Length(TTwinKit.Minus(Got, Want)) = 0, 'object-leak fires on a record Create: ' + TTwinKit.Join(TTwinKit.Minus(Got, Want)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2l1LeakfpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2l1LeakfpTest.L1LeakfpCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: container-items-leak
procedure TDLT2l1MemaTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2lmema');
  try
    Fx.CopyFixture('tests\fixtures\v156\MEMA', 'src');
    Fx.Put('cfg.json', '{}');
    TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    FRec.Add('catalog', TTwinKit.Eng(Fx, ['rules', '--json']).StdOut.Contains('"' + MemaRule + '"'), 'rules --json does not list ' + MemaRule);
    var Want: TArray<string>:= TTwinKit.Wanted(Fx.P('src'), MemaRule);
    var Got: TArray<string>:= TTwinKit.Keys(TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--config', Fx.P('cfg.json'), '--rule', MemaRule]));
    FRec.Add('controls', Length(Want) >= MinMemaControls, 'firing controls: ' + IntToStr(Length(Want)));
    TTwinKit.FireEach(FRec, 'fires', MemaFires, Want, TTwinKit.Minus(Want, Got));
    FRec.Add('silent', Length(TTwinKit.Minus(Got, Want)) = 0, 'false findings: ' + TTwinKit.Join(TTwinKit.Minus(Got, Want)));
    FRec.Add('once', Length(TTwinKit.Dups(Got)) = 0, 'a line is reported twice: ' + TTwinKit.Join(TTwinKit.Dups(Got)));

    // a file the index does not know: the rule must not depend on the index of the file
    Fx.Put('other\Lone.pas', 'unit Lone;'#10'interface'#10'implementation'#10'end.'#10);
    var OtherDb: string:= Fx.P('other.sqlite');
    TTwinKit.Eng(Fx, ['index', Fx.P('other'), '--db', OtherDb]);
    var One: TArray<string>:= nil;
    for var W: string in Want do
      if W.StartsWith('MemaItems.pas:') then
        One:= One + [W];
    var Solo: TArray<string>:= TTwinKit.Keys(TTwinKit.Lint(Fx, ['lint', Fx.P('src\MemaItems.pas'), '--db', OtherDb, '--config', Fx.P('cfg.json'), '--rule', MemaRule]));
    FRec.Add('no-index same', SortedJoin(Solo) = SortedJoin(One), 'got: ' + TTwinKit.Join(Solo) + ' want: ' + TTwinKit.Join(One));
    Solo:= TTwinKit.Keys(TTwinKit.Lint(Fx, ['lint', Fx.P('src\MemaUser.pas'), '--db', OtherDb, '--config', Fx.P('cfg.json'), '--rule', MemaRule]));
    FRec.Add('no-index user silent', Length(Solo) = 0, 'got: ' + TTwinKit.Join(Solo));

    var Dflt: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--config', Fx.P('cfg.json')]);
    FRec.Add('default on', (Length(Want) > 0) and (CountRule(Dflt, MemaRule) = Length(Want)), 'findings by default: ' + IntToStr(CountRule(Dflt, MemaRule)));
    var Off: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--config', Fx.P('cfg.json'), '--disable', MemaRule]);
    FRec.Add('disable', CountRule(Off, MemaRule) = 0, 'findings with --disable: ' + IntToStr(CountRule(Off, MemaRule)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2l1MemaTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2l1MemaTest.L1MemaCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT2l1G62rTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2lg62r');
  try
    for var K: string in ['console', 'service', 'gui'] do
    begin
      Fx.CopyFixture('tests\fixtures\v156-g62r\' + K, K);
      TTwinKit.Eng(Fx, ['index', Fx.P(K), '--db', Fx.P(K + '.sqlite')]);
    end;
    Fx.Put('Direct.pas', 'program Direct;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses Vcl.Dialogs;'#10#10'begin'#10'  ShowMessage(''x'');'#10'end.'#10);
    FRec.Add('p0', CountRule(TTwinKit.Lint(Fx, ['lint', Fx.P('Direct.pas')]), G62rRule) >= 1, 'the per-file rule does not fire on a direct dialog call');

    var Fc: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.P('console.sqlite')]);
    var Lines: string:= LinesIn(Fc, G62rRule, 'ConsoleProg.dpr');
    var M14: string:= MsgAt(Fc, G62rRule, 'ConsoleProg.dpr', G62rChainWrapLine);
    var M18: string:= MsgAt(Fc, G62rRule, 'ConsoleProg.dpr', G62rShowDoneLine);
    var Has: TFunc<Integer, Boolean>:=
      function(pLine: Integer): Boolean
      begin
        Result:= TTwinKit.Has(Lines.Split([',']), IntToStr(pLine));
      end;
    FRec.Add('c1', Has(G62rChainFirstLine), 'F.Greet (a method) does not fire; lines: ' + Lines);
    FRec.Add('c2', Has(G62rChainWrapLine) and M14.Contains('Wrap') and M14.Contains('Greet') and M14.Contains('->'), 'F.Wrap must fire and name the chain: ' + M14);
    FRec.Add('c3', not Has(G62rQuietLine), 'F.Quiet fires; lines: ' + Lines);
    FRec.Add('c4', Has(G62rPingLine), 'F.Ping (a cycle reaching a dialog) does not fire; lines: ' + Lines);
    FRec.Add('c5', not Has(G62rLoopLine), 'F.Loop1 (a cycle with no dialog) fires; lines: ' + Lines);
    // 2.5 UICALLREACH25: the 1.52 text-pass message ("Call to ShowDone (unit ufoo) shows a dialog") is gone; every
    // finding names its entry point and a path that ends in the UI call
    FRec.Add('c6', Has(G62rShowDoneLine) and M18.Contains('reachable from the main block of console program ConsoleProg') and
      M18.Contains('ConsoleProg -> UFoo.ShowDone -> '), 'ShowDone message: ' + M18);
    FRec.Add('c7', Lines = '13,14,16,18', 'lines: ' + Lines);

    var Fs: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.P('service.sqlite')]);
    var Sl: string:= LinesIn(Fs, G62rRule, 'USvc.pas');
    FRec.Add('c8', Sl = IntToStr(G62rSvcGreetLine) + ',' + IntToStr(G62rSvcWrapLine), 'service lines: ' + Sl);

    var Fg: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.P('gui.sqlite')]);
    FRec.Add('c9', CountRule(Fg, G62rRule) = 0, 'gui findings: ' + IntToStr(CountRule(Fg, G62rRule)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2l1G62rTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2l1G62rTest.L1G62rCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The check ids of the fixture, in the order the runner prints its checks (one fires id per FIRE line).</summary>
function L1MemaCheckIds: TArray<string>;
begin
  Result:= ['catalog', 'controls'];
  Result:= Result + TTwinKit.FireIds('fires', MemaFires) + ['silent', 'once', 'no-index same', 'no-index user silent', 'default on', 'disable'];
end;

initialization
  TC4Registry.Add('L1LeakfpCheck', ['index exit 0', 'controls', 'fires', 'silent']);
  TC4Registry.Add('L1MemaCheck', L1MemaCheckIds);
  TC4Registry.Add('L1G62rCheck', ['p0', 'c1', 'c2', 'c3', 'c4', 'c5', 'c6', 'c7', 'c8', 'c9']);
  TDUnitX.RegisterTestFixture(TDLT2l1LeakfpTest);
  TDUnitX.RegisterTestFixture(TDLT2l1MemaTest);
  TDUnitX.RegisterTestFixture(TDLT2l1G62rTest);

end.
