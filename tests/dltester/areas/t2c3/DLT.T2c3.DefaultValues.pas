unit DLT.T2c3.DefaultValues;

/// <summary>`convert-apply` default values: defaults resolved for absent properties (the
/// [Default] attribute does not supply them; enum, set and negative defaults are written as
/// declared), nothing is written through a non-published member (and that is reported), and every
/// streamed value kind is carried verbatim.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_default_values.ps1 (8 of 14 checks -> 8 tests, same
/// expectations; fixtures areas\t2c3\fixtures\default_values). NOT twinned: G1, G2, G3 (the positive
/// controls of the DfmLoadCheck guard itself), D3a, D3b and the 'load checker available' check -- they
/// need the compiled Delphi DfmLoadCheck driver; see TWINNED.txt. Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_default_values.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3DefaultValuesTest = class
  strict private
    FWork: string;
    FDb: string;
    FR: TCARuns;
    FAbsent: string;
    FStreamed: string;
    procedure Go(const pKey, pUnit: string; const pExtra: array of string);
  public
    /// <summary>Stages the fixtures, indexes and runs every scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_IndexBuilt;
    /// <summary>D2b: a default not written for a non-published path is reported.</summary>
    [Test] procedure D2b_NotWrittenReported;
    /// <summary>A0: --apply exits 0.</summary>
    [Test] procedure A0_ApplyExit0;
    /// <summary>D1: the attribute [Default(False)] does not supply the default: Flag = False.</summary>
    [Test] procedure D1_AttributeNotDefault;
    /// <summary>D1b: enum, set and negative Integer defaults written as declared.</summary>
    [Test] procedure D1b_DeclaredDefaults;
    /// <summary>D2: nothing written through a non-published hop.</summary>
    [Test] procedure D2_NothingThroughHop;
    /// <summary>S0: --apply exits 0, object v: TDstVal.</summary>
    [Test] procedure S0_StreamedApply;
    /// <summary>S1: every value kind carried verbatim.</summary>
    [Test] procedure S1_ValuesVerbatim;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir;

const
  SET_NAME = 'default_values';

procedure TDLT2c3DefaultValuesTest.Go(const pKey, pUnit: string; const pExtra: array of string);
begin
  var Args: TArray<string>:= ['convert-apply', '--unit', TPath.Combine(FWork, pUnit), '--rules', TPath.Combine(FWork, 'values.rules'),
    '--db', FDb];
  for var E: string in pExtra do
    Args:= Args + [E];
  FR.Run(pKey, Args, FWork);
end;

procedure TDLT2c3DefaultValuesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-defvalues');
  FR:= TCARuns.Create;
  TCA.Put(FWork, SET_NAME, ['LibA.pas', 'LibB.pas', 'AbsentDM.pas', 'AbsentDM.dfm', 'StreamedDM.pas', 'StreamedDM.dfm', 'values.rules']);
  FDb:= TPath.Combine(FWork, 'fx.sqlite');
  FR.Run('index', ['index', FWork, '--db', FDb], FWork);
  Go('D2b', 'AbsentDM.pas', ['--format', 'json']);
  Go('A0', 'AbsentDM.pas', ['--apply', '--no-backup']);
  FAbsent:= TCA.Text(TPath.Combine(FWork, 'AbsentDM.dfm'));
  Go('S0', 'StreamedDM.pas', ['--apply', '--no-backup']);
  FStreamed:= TCA.Text(TPath.Combine(FWork, 'StreamedDM.dfm'));
end;

procedure TDLT2c3DefaultValuesTest.TearDownFixture;
begin
  FR.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3DefaultValuesTest.V_IndexBuilt;
begin
  Assert.AreEqual(0, FR.Code('index'), FR.Out('index'));
  Assert.IsTrue(TFile.Exists(FDb), 'fx.sqlite exists');
end;

procedure TDLT2c3DefaultValuesTest.D2b_NotWrittenReported;
begin
  Assert.IsNotNull(FR.J('D2b'), FR.Out('D2b'));
  var N: Integer:= 0;
  for var S: string in TCA.Pluck(FR.J('D2b'), 'reemit_notes', '') do
    if TCA.Rx(S, '^v: 2 resolved default\(s\) not written -- Defs\.Items\.Size, Sub\.Level: the path runs through a non-published member') then
      Inc(N);
  Assert.AreEqual(1, N, TCA.Join(TCA.Pluck(FR.J('D2b'), 'reemit_notes', ''), ' | '));
end;

procedure TDLT2c3DefaultValuesTest.A0_ApplyExit0;
begin
  Assert.AreEqual(0, FR.Code('A0'), FR.Out('A0'));
end;

procedure TDLT2c3DefaultValuesTest.D1_AttributeNotDefault;
begin
  Assert.IsTrue(TCA.Rx(FAbsent, '(?m)^\s+Flag = False\r?$'), FAbsent);
  Assert.IsFalse(TCA.Rx(FAbsent, '\(False\)'), FAbsent);
end;

procedure TDLT2c3DefaultValuesTest.D1b_DeclaredDefaults;
begin
  Assert.IsTrue(TCA.Rx(FAbsent, '(?m)^\s+Mode = meB\r?$'), FAbsent);
  Assert.IsTrue(TCA.Rx(FAbsent, '(?m)^\s+Opts = \[meA, meC\]\r?$'), FAbsent);
  Assert.IsTrue(TCA.Rx(FAbsent, '(?m)^\s+Count = -1\r?$'), FAbsent);
end;

procedure TDLT2c3DefaultValuesTest.D2_NothingThroughHop;
begin
  Assert.IsFalse(TCA.Rx(FAbsent, 'Defs\.Items\.'), FAbsent);
  Assert.IsFalse(TCA.Rx(FAbsent, 'Sub\.Level'), FAbsent);
end;

procedure TDLT2c3DefaultValuesTest.S0_StreamedApply;
begin
  Assert.AreEqual(0, FR.Code('S0'), FR.Out('S0'));
  Assert.IsTrue(TCA.Rx(FStreamed, 'object v: TDstVal'), FStreamed);
end;

procedure TDLT2c3DefaultValuesTest.S1_ValuesVerbatim;
begin
  Assert.IsTrue(TCA.Rx(FStreamed, 'Ratio = 1\.500000000000000000'), 'float: ' + FStreamed);
  Assert.IsTrue(TCA.Rx(FStreamed, 'Text = ''it''''s quoted'''), 'quoted string: ' + FStreamed);
  Assert.IsTrue(TCA.Rx(FStreamed, '''first line''#13#10 \+'), 'multi-line string: ' + FStreamed);
  Assert.IsTrue(TCA.Rx(FStreamed, 'Ch = #39'), 'char #39: ' + FStreamed);
  Assert.IsTrue(TCA.Rx(FStreamed, '0A0B0C0D0E0F'), 'binary: ' + FStreamed);
  Assert.IsTrue(TCA.Rx(FStreamed, 'Name = ''k'''), 'collection: ' + FStreamed);
  Assert.IsTrue(TCA.Rx(FStreamed, 'Opts = \[meB\]'), 'set: ' + FStreamed);
  Assert.IsTrue(TCA.Rx(FStreamed, 'Count = -42'), 'negative integer: ' + FStreamed);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3DefaultValuesTest);

end.
