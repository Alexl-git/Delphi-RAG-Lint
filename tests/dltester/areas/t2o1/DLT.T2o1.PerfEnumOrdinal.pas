unit DLT.T2o1.PerfEnumOrdinal;

/// <summary>Twin of run_v160_perf_enum_ordinal.ps1: the enum-ordinal-persisted rule asks the index for the persistence-sink refs first and reads the full refs only of the files that have one; under DRAGLINT_PROFILE it prints "scanned n of m file(s)" on stderr, and its findings stay one per // TRIGGER marker.</summary>
/// <remarks>Same four checks as the runner. Fixture: the rule's own uEnumPersist.pas plus 20 generated filler units without a sink name. The engine runs in-process (TDLEngine), stdout and stderr apart; DRAGLINT_PROFILE and DRAGLINT_RULE_CACHE are set for the lint call only. Category t2o1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v160_perf_enum_ordinal.ps1 twin.</summary>
  [TestFixture]
  [Category('t2o1')]
  TDLT2o1PerfEnumOrdinalTest = class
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
    procedure O1PerfEnumOrdinalCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Engine,
  DLT.Paths,
  DLT.TwinKit;

const
  FillerCount = 20;
  TriggerLines = 3;
  Rule = 'enum-ordinal-persisted';

procedure TDLT2o1PerfEnumOrdinalTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2operf');
  try
    var FixPath: string:= TDLPaths.Repo('tests\lint-project\enum-ordinal-persisted\uEnumPersist.pas');
    TDirectory.CreateDirectory(Fx.P('src'));
    TFile.Copy(FixPath, Fx.P('src\uEnumPersist.pas'), True);
    for var I: Integer:= 1 to FillerCount do
      Fx.Put('src\uFiller' + IntToStr(I) + '.pas', 'unit uFiller' + IntToStr(I) + ';'#10#10'interface'#10#10'uses System.SysUtils;'#10#10 +
        'function Calc' + IntToStr(I) + '(A: Integer): string;'#10#10'implementation'#10#10 +
        'function Calc' + IntToStr(I) + '(A: Integer): string;'#10'begin'#10'  Result:= IntToStr(A + ' + IntToStr(I) + ') + Trim('' x '');'#10'end;'#10#10'end.'#10);
    var Ix: TDLRunResult:= TDLEngine.Run(['index', Fx.P('src'), '--db', Fx.Db], Fx.Work);
    FRec.Add('index exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));

    var JsonFile: string:= Fx.P('lint.json');
    SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
    SetEnvironmentVariable('DRAGLINT_RULE_CACHE', '0');
    var Lr: TDLRunResult;
    try
      Lr:= TDLEngine.Run(['lint', Fx.P('src\uEnumPersist.pas'), '--db', Fx.Db, '--rule', Rule, '--json', '--output', JsonFile], Fx.Work);
    finally
      SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
      SetEnvironmentVariable('DRAGLINT_RULE_CACHE', nil);
    end;
    var Prof: TMatchCollection:= TRegEx.Matches(Lr.StdErr, Rule + ': scanned (\d+) of (\d+) file');
    FRec.Add('profile line printed', Prof.Count = 1, 'lines=' + IntToStr(Prof.Count));
    var Scanned: Integer:= -1;
    var Total: Integer:= -1;
    if Prof.Count = 1 then
    begin
      Scanned:= StrToInt(Prof[0].Groups[1].Value);
      Total:= StrToInt(Prof[0].Groups[2].Value);
    end;
    FRec.Add('only the sink file is read in full', (Scanned = 1) and (Total = FillerCount + 1), 'scanned=' + IntToStr(Scanned) + ' total=' + IntToStr(Total));

    var Rows: TArray<TTwinFind>:= TTwinKit.FindsOf(TFile.ReadAllText(JsonFile));
    var InFixture: Integer:= 0;
    for var F: TTwinFind in Rows do
      if SameText(F.FileName, 'uEnumPersist.pas') then
        Inc(InFixture);
    var Want: Integer:= 0;
    for var L: string in TFile.ReadAllLines(FixPath, TEncoding.ASCII) do
      if L.Contains('// TRIGGER') then
        Inc(Want);
    FRec.Add('findings unchanged: one per TRIGGER marker, all in the fixture', (Want = TriggerLines) and (Length(Rows) = Want) and (InFixture = Want),
      'want=' + IntToStr(Want) + ' n=' + IntToStr(Length(Rows)) + ' inFixture=' + IntToStr(InFixture));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2o1PerfEnumOrdinalTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2o1PerfEnumOrdinalTest.O1PerfEnumOrdinalCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('O1PerfEnumOrdinalCheck', ['index exits 0', 'profile line printed', 'only the sink file is read in full', 'findings unchanged: one per TRIGGER marker, all in the fixture']);
  TDUnitX.RegisterTestFixture(TDLT2o1PerfEnumOrdinalTest);

end.
