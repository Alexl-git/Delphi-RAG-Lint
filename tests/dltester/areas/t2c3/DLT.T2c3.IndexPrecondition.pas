unit DLT.T2c3.IndexPrecondition;

/// <summary>`convert-apply` on a unit that is in NO supplied index must name the INDEX precondition
/// instead of falsely claiming the .dfm block is missing; with the covering --db it converts; and an
/// indexed unit whose .dfm holds an object the index does not know keeps the original message.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_index_precondition.ps1 (V, T1, T2, P1, P2, T3pre,
/// T3, T3b = 8 checks -> 8 tests, same expectations; fixtures areas\t2c3\fixtures\index_precondition).
/// Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_index_precondition.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3IndexPreconditionTest = class
  strict private
    FWork: string;
    FApp: string;
    FDbA: string;
    FDbB: string;
    FDbApp: string;
    FR: TCARuns;
    procedure Apply(const pKey: string; const pDbs: array of string);
  public
    /// <summary>Stages the fixtures, indexes and runs every scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the three fixture indexes were built.</summary>
    [Test] procedure V_IndexesBuilt;
    /// <summary>T1: an UNINDEXED unit does not claim the .dfm block is missing.</summary>
    [Test] procedure T1_NoFalseDfmClaim;
    /// <summary>T2: the message names the INDEX precondition instead.</summary>
    [Test] procedure T2_NamesIndexPrecondition;
    /// <summary>P1: positive control: the covering --db converts both instances.</summary>
    [Test] procedure P1_CoveringDbConverts;
    /// <summary>P2: positive control: a successful run emits neither message.</summary>
    [Test] procedure P2_CleanRunNoMessage;
    /// <summary>T3pre: the R3 fixture leaves exactly one unknown object.</summary>
    [Test] procedure T3pre_OneUnknownObject;
    /// <summary>T3: an indexed unit whose .dfm object is unknown keeps the original message.</summary>
    [Test] procedure T3_KeepsOriginalMessage;
    /// <summary>T3b: that case does NOT blame the index precondition.</summary>
    [Test] procedure T3b_NoIndexBlame;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir;

const
  SET_NAME = 'index_precondition';
  OLD_MSG = 'could not locate .dfm object block';
  NEW_MSG = 'not covered by any supplied --db';

procedure TDLT2c3IndexPreconditionTest.Apply(const pKey: string; const pDbs: array of string);
begin
  var Args: TArray<string>:= ['convert-apply', '--unit', 'MyForm.pas', '--rules', TPath.Combine(FWork, 'rules.txt')];
  for var D: string in pDbs do
    Args:= Args + ['--db', D];
  FR.Run(pKey, Args, FApp);
end;

procedure TDLT2c3IndexPreconditionTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-idxprec');
  FR:= TCARuns.Create;
  var LibA: string:= TPath.Combine(FWork, 'libA');
  var LibB: string:= TPath.Combine(FWork, 'libB');
  FApp:= TPath.Combine(FWork, 'app');
  TDirectory.CreateDirectory(LibA);
  TDirectory.CreateDirectory(LibB);
  TDirectory.CreateDirectory(FApp);
  TCA.Put(LibA, SET_NAME, ['LibA.pas']);
  TCA.Put(LibB, SET_NAME, ['LibB.pas']);
  TCA.Put(FApp, SET_NAME, ['MyForm.pas', 'MyForm.dfm']);
  TCA.PutAs(FWork, SET_NAME, 'v_rules', 'rules.txt');
  FDbA:= TPath.Combine(FWork, 'dbA.sqlite');
  FDbB:= TPath.Combine(FWork, 'dbB.sqlite');
  FDbApp:= TPath.Combine(FWork, 'dbApp.sqlite');
  TCA.Index(LibA, FDbA, FWork);
  TCA.Index(LibB, FDbB, FWork);
  TCA.Index(FApp, FDbApp, FWork);
  Apply('R1', [FDbA, FDbB]);
  Apply('R2', [FDbApp, FDbA, FDbB]);
  TCA.PutAs(FApp, SET_NAME, 'v_dfmPath', 'MyForm.dfm');
  Apply('R3', [FDbApp, FDbA, FDbB]);
end;

procedure TDLT2c3IndexPreconditionTest.TearDownFixture;
begin
  FR.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3IndexPreconditionTest.V_IndexesBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDbA) and TFile.Exists(FDbB) and TFile.Exists(FDbApp), 'three indexes');
end;

procedure TDLT2c3IndexPreconditionTest.T1_NoFalseDfmClaim;
begin
  Assert.IsFalse(FR.Out('R1').Contains(OLD_MSG), 'still asserts something false about the .dfm: ' + FR.Out('R1'));
end;

procedure TDLT2c3IndexPreconditionTest.T2_NamesIndexPrecondition;
begin
  Assert.IsTrue(TCA.Rx(FR.Out('R1'), NEW_MSG + '|resolves \.dfm blocks through the index'), FR.Out('R1'));
end;

procedure TDLT2c3IndexPreconditionTest.P1_CoveringDbConverts;
begin
  Assert.IsTrue(TCA.Rx(FR.Out('R2'), '2 instance\(s\) converted'), FR.Out('R2'));
end;

procedure TDLT2c3IndexPreconditionTest.P2_CleanRunNoMessage;
begin
  Assert.IsFalse(FR.Out('R2').Contains(OLD_MSG) or TCA.Rx(FR.Out('R2'), NEW_MSG), FR.Out('R2'));
end;

procedure TDLT2c3IndexPreconditionTest.T3pre_OneUnknownObject;
begin
  Assert.IsTrue(TCA.Rx(FR.Out('R3'), '2 instance\(s\) converted') and (TCA.RxCount(FR.Out('R3'), OLD_MSG.Replace('.', '\.')) = 1), FR.Out('R3'));
end;

procedure TDLT2c3IndexPreconditionTest.T3_KeepsOriginalMessage;
begin
  Assert.IsTrue(FR.Out('R3').Contains(OLD_MSG), FR.Out('R3'));
end;

procedure TDLT2c3IndexPreconditionTest.T3b_NoIndexBlame;
begin
  Assert.IsFalse(TCA.Rx(FR.Out('R3'), NEW_MSG), FR.Out('R3'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3IndexPreconditionTest);

end.
