unit DLT.V300r8.AutoWorkers;

/// <summary>2.10 R8: an index run that names no number of extraction workers takes four on the process heap; a number in the
/// environment is kept, and the children of index --all --jobs N take one each.</summary>
/// <remarks>That the rows do not depend on the number is the matter of area v210parwalk. Category v300r8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The number of workers a run settles on.</summary>
  [TestFixture]
  [Category('v300r8')]
  TDLTV300r8AutoWorkersTest = class
  strict private
    FRec: TC4Rec;
    FFx : TC4Fx;
  public
    /// <summary>Does all runs.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V300r8AutoWorkersCheck(const pId: string);
  end;

implementation

uses
  System.Classes,
  System.Math,
  System.RegularExpressions,
  System.SysUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common;

const
  ENV_WORKERS = 'DRAGLINT_INDEX_WORKERS';
  ENV_PROFILE = 'DRAGLINT_PROFILE';
  SECTIONS    = 2;
  AUTOMATIC   = 4;
  CPU_RESERVE = 2;
  IDS: TArray<string> = TArray<string>.Create(
    'W index without a number: four workers on the process heap',
    'W DRAGLINT_INDEX_WORKERS=1: one worker on the memory manager of Delphi',
    'W index --all --jobs 2: each child extracts on one thread');

procedure TDLTV300r8AutoWorkersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx := TC4Fx.Create('v300r8w');
  for var I: Integer:= 1 to SECTIONS do
    FFx.Put(Format('Part%0:d\uPart%0:d.pas', [I]), Format('unit uPart%d;'#10#10'interface'#10#10'implementation'#10#10'end.'#10, [I]));
  FFx.Put('all.json', '{ "isolated": true, "indexes": { "outDir": ".", "sections": ['#10 +
    '  { "name": "PartA", "include": [".\\Part1"] },'#10'  { "name": "PartB", "include": [".\\Part2"] } ] } }'#10);
  var Before: string:= GetEnvironmentVariable(ENV_WORKERS); { the tester itself may run with the variable set }
  SetEnvironmentVariable(ENV_WORKERS, nil);
  SetEnvironmentVariable(ENV_PROFILE, '1');
  try
    var Run: TDLProcResult:= TT3.Go(FFx, ['index', FFx.P('Part1'), '--db', FFx.P('auto.sqlite')], True);
    var Most: Integer:= Max(1, Min(AUTOMATIC, TThread.ProcessorCount - CPU_RESERVE));
    FRec.Add(IDS[0], TRegEx.IsMatch(Run.Both, Format('INDEX WORKERS: %d, memory manager: %s', [Most, if Most > 1 then 'process heap' else 'rtl'])), Run.Both);
    SetEnvironmentVariable(ENV_WORKERS, '1');
    Run:= TT3.Go(FFx, ['index', FFx.P('Part1'), '--db', FFx.P('one.sqlite')], True);
    FRec.Add(IDS[1], TRegEx.IsMatch(Run.Both, 'INDEX WORKERS: 1, memory manager: rtl'), Run.Both);
    SetEnvironmentVariable(ENV_WORKERS, nil);
    Run:= TT3.Go(FFx, ['index', '--all', '--config', FFx.P('all.json'), '--jobs', '2'], True);
    FRec.Add(IDS[2], TRegEx.Matches(Run.Both, 'INDEX WORKERS: 1, memory manager: rtl').Count >= SECTIONS, Run.Both);
  finally
    SetEnvironmentVariable(ENV_PROFILE, nil);
    if Before <> '' then SetEnvironmentVariable(ENV_WORKERS, PChar(Before)) else SetEnvironmentVariable(ENV_WORKERS, nil);
  end;
end;

procedure TDLTV300r8AutoWorkersTest.TearDownFixture;
begin
  FFx.Free;
  FRec.Free;
end;

procedure TDLTV300r8AutoWorkersTest.V300r8AutoWorkersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V300r8AutoWorkersCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLTV300r8AutoWorkersTest);

end.
