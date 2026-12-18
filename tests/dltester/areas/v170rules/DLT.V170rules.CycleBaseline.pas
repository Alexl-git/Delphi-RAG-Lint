unit DLT.V170rules.CycleBaseline;

/// <summary>Tests of NEWONLY-CYCLE (1.70): `lint-all --write-baseline` also records the circular-uses finding that `lint` shows on every OTHER unit of a cycle.</summary>
/// <remarks>lint-all reports one finding per cycle, on its first unit; `lint FILE` (and the IDE's Structure panel) reports the cycle on each of its units. Before 1.70 only the first unit's fingerprint was written, so the panel's "new only" view showed the cycle as new on every other unit. Positive control: a cycle that appears after the baseline is still reported. Category v170rules.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A lint-all baseline read by `lint FILE` on the units of a cycle.</summary>
  [TestFixture]
  [Category('v170rules')]
  TDLV170CycleBaselineTest = class
  strict private
    FDir: string;
    FDb: string;
    function Cycles(const pUnit: string; const pExtra: TArray<string>): Integer;
  public
    /// <summary>Indexes the cycle uCycA / uCycB / uCycC, writes the baseline, then adds the cycle uNewA / uNewB.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch directory.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The finding exists without the baseline and is filtered with it, on every unit of the cycle.</summary>
    /// <param name="pUnit">The unit.</param>
    [Test]
    [TestCase('first unit', 'uCycA')]
    [TestCase('second unit', 'uCycB')]
    [TestCase('third unit', 'uCycC')]
    procedure BaselinedCycleIsNotNew(const pUnit: string);
    /// <summary>Positive control: a cycle added after the baseline is reported on both of its units.</summary>
    /// <param name="pUnit">The unit.</param>
    [Test]
    [TestCase('first unit', 'uNewA')]
    [TestCase('second unit', 'uNewB')]
    procedure LaterCycleIsNew(const pUnit: string);
  end;

implementation

uses
  DLT.WorkDir,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine;

const
  RULE = 'circular-uses';

procedure PutUnit(const pDir, pName, pUses: string);
begin
  TFile.WriteAllText(TPath.Combine(pDir, pName + '.pas'), 'unit ' + pName + ';'#13#10'interface'#13#10'procedure P' + pName +
    ';'#13#10'implementation'#13#10'uses'#13#10'  ' + pUses + ';'#13#10'procedure P' + pName + ';'#13#10'begin'#13#10'  P' +
    pUses + ';'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
end;

function TDLV170CycleBaselineTest.Cycles(const pUnit: string; const pExtra: TArray<string>): Integer;
begin
  Result:= 0;
  var LArgs: TArray<string>:= ['lint', TPath.Combine(FDir, 'src\' + pUnit + '.pas'), '--db', FDb, '--json'];
  LArgs:= LArgs + pExtra;
  var R: TDLRunResult:= TDLEngine.Run(LArgs, FDir);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Assert.IsTrue(LRoot is TJSONArray, 'lint gave no JSON array: ' + R.StdOut + R.StdErr);
    for var LItem: TJSONValue in TJSONArray(LRoot) do
      if LItem.GetValue<string>('rule', '') = RULE then Inc(Result);
  finally
    LRoot.Free;
  end;
end;

procedure TDLV170CycleBaselineTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v170cycbase');
  var LSrc: string:= TPath.Combine(FDir, 'src');
  TDirectory.CreateDirectory(LSrc);
  PutUnit(LSrc, 'uCycA', 'uCycB');
  PutUnit(LSrc, 'uCycB', 'uCycC');
  PutUnit(LSrc, 'uCycC', 'uCycA');
  FDb:= TPath.Combine(FDir, 'cyc.sqlite');
  TDLEngine.Run(['index', LSrc, '--db', FDb], FDir);
  TDLEngine.Run(['lint-all', '--db', FDb, '--library-db', 'none', '--write-baseline', 'base.json'], FDir);
  PutUnit(LSrc, 'uNewA', 'uNewB');
  PutUnit(LSrc, 'uNewB', 'uNewA');
  TDLEngine.Run(['index', LSrc, '--db', FDb], FDir);
end;

procedure TDLV170CycleBaselineTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV170CycleBaselineTest.BaselinedCycleIsNotNew(const pUnit: string);
begin
  Assert.AreEqual(1, Cycles(pUnit, []), 'without the baseline');
  Assert.AreEqual(0, Cycles(pUnit, ['--baseline', 'base.json']), 'with the baseline');
end;

procedure TDLV170CycleBaselineTest.LaterCycleIsNew(const pUnit: string);
begin
  Assert.AreEqual(1, Cycles(pUnit, ['--baseline', 'base.json']));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170CycleBaselineTest);

end.
