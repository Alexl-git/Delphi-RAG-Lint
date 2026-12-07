unit DLT.T4bs4.InitOrderAndHeavy;

/// <summary>Twin of run_v1511_INIT_order_and_heavy.ps1: finalization-after-dependency follows a call through a unit-level procedural variable and depends on the .dpr unit order (B08 c1/c2); heavy-initialization counts a paren-less method reference as a call only when it can be one (B05 c3-c5).</summary>
/// <remarks>Same 5 checks as the runner (one test per Check line). Fixture tests\autotest\fixtures\v1511-INIT is copied whole; the c2 copy of b08 swaps the two FinP3.dpr uses lines. Check names omit the runner's dynamic "got N" tail (it is the failure detail). The engine is SPAWNED (DLT.T3s1.Common). Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_INIT_order_and_heavy.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4InitOrderAndHeavyTest = class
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
    procedure T1InitOrderAndHeavyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;


procedure TDLT4bs4InitOrderAndHeavyTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4ini');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v1511-INIT');
    var Names: TFunc<TArray<TS4Find>, string>:=
      function(pAll: TArray<TS4Find>): string
      begin
        Result:= '';
        for var F: TS4Find in pAll do
          Result:= Result + (if Result = '' then '' else ', ') + TPath.GetFileName(F.FilePath) + ':' + IntToStr(F.Line);
      end;
    var Db1: string:= Fx.P('b08.sqlite');
    TT3.Go(Fx, ['index', Fx.P('b08'), '--db', Db1]);
    var Fin: TArray<TS4Find>:= TT4s.LintAll(Fx, Db1, 'finalization-after-dependency', True, []);
    var Hit: Integer:= 0;
    for var F: TS4Find in Fin do
      if SameText(TPath.GetFileName(F.FilePath), 'FP3A.pas') and TT4s.Rx(F.Msg, 'GName') then
        Inc(Hit);
    FRec.Add('c1 FP3B first: one finalization-after-dependency on FP3A.pas naming GName', (Hit = 1) and (Length(Fin) = 1), 'got ' + IntToStr(Length(Fin)) + ': ' + Names(Fin));
    TDirectory.Copy(Fx.P('b08'), Fx.P('b08n'));
    var Dpr: string:= Fx.P('b08n\FinP3.dpr');
    TFile.WriteAllText(Dpr, TFile.ReadAllText(Dpr, TEncoding.ASCII).Replace('  FP3B in ''FP3B.pas'',' + #13#10 + '  FP3A in ''FP3A.pas'',', '  FP3A in ''FP3A.pas'',' + #13#10 + '  FP3B in ''FP3B.pas'','), TEncoding.ASCII);
    var Db2: string:= Fx.P('b08n.sqlite');
    TT3.Go(Fx, ['index', Fx.P('b08n'), '--db', Db2]);
    var Fin2: TArray<TS4Find>:= TT4s.LintAll(Fx, Db2, 'finalization-after-dependency', True, []);
    FRec.Add('c2 FP3A first: no finalization-after-dependency', Length(Fin2) = 0, 'got ' + IntToStr(Length(Fin2)));
    var Db3: string:= Fx.P('b05.sqlite');
    TT3.Go(Fx, ['index', Fx.P('b05'), '--db', Db3]);
    var Heavy: TArray<TS4Find>:= TT4s.LintAll(Fx, Db3, 'heavy-initialization', True, []);
    FRec.Add('c3 routines passed as values: no heavy-initialization on uB05Value.pas', Length(TT4s.InFile(Heavy, 'uB05Value.pas')) = 0, 'got: ' + Names(Heavy));
    FRec.Add('c4 positive control: TB05Checks.CheckFile; fires on uB05Call.pas', Length(TT4s.InFile(Heavy, 'uB05Call.pas')) > 0);
    FRec.Add('c5 positive control: WorkFile; fires on uB05Bare.pas', Length(TT4s.InFile(Heavy, 'uB05Bare.pas')) > 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4InitOrderAndHeavyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4InitOrderAndHeavyTest.T1InitOrderAndHeavyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1InitOrderAndHeavyCheck', ['c1 FP3B first: one finalization-after-dependency on FP3A.pas naming GName',
    'c2 FP3A first: no finalization-after-dependency',
    'c3 routines passed as values: no heavy-initialization on uB05Value.pas',
    'c4 positive control: TB05Checks.CheckFile; fires on uB05Call.pas',
    'c5 positive control: WorkFile; fires on uB05Bare.pas']);
  TDUnitX.RegisterTestFixture(TDLT4bs4InitOrderAndHeavyTest);

end.