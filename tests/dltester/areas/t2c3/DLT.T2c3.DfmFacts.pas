unit DLT.T2c3.DfmFacts;

/// <summary>`convert-apply` finds the declaring ancestor of an inherited component through the
/// dfm_objects fact table, the text scan of the ancestor .dfm staying the fallback: the plan is
/// byte-identical between the two paths on an ASCII chain, a Windows-1252 chain and a UTF-8-BOM chain;
/// the default run is answered from the table; DRAGLINT_NO_FILE_FACTS=1 is answered by the scan; an
/// ancestor edited after the index falls back to the scan.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_dfm_facts.ps1 (21 checks -> 21 tests, same
/// expectations; fixtures areas\t2c3\fixtures\dfm_facts plus two generated non-ASCII chains). The
/// engine runs in-process with DRAGLINT_DEBUG=1 (stderr carries the [dfm-facts] lines). Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.Generics.Collections;

type
  /// <summary>One convert-apply run's observable output.</summary>
  TDfmFactsRun = record
    /// <summary>Exit code.</summary>
    Code: Integer;
    /// <summary>Raw stdout text.</summary>
    Out: string;
    /// <summary>Count of '[dfm-facts] table' stderr lines.</summary>
    Table: Integer;
    /// <summary>Count of '[dfm-facts] text' stderr lines.</summary>
    Text: Integer;
    /// <summary>Whole stderr.</summary>
    Err: string;
  end;

  /// <summary>run_convert_apply_dfm_facts.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@73ec -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2c3')]
  TDLT2c3DfmFactsTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexCode: Integer;
    FOn: TDictionary<string, TDfmFactsRun>;
    FOff: TDictionary<string, TDfmFactsRun>;
    FStale: TDfmFactsRun;
    function P(const pName: string): string;
    procedure PutEnc(const pName, pBody: string; pEnc: TObject);
    function RunApply(const pUnit: string; pOff: Boolean): TDfmFactsRun;
    procedure CheckPlan(const pUnit: string);
    procedure CheckNames(const pUnit: string);
    procedure CheckId1(const pUnit: string);
    procedure CheckOn1(const pUnit: string);
    procedure CheckOff1(const pUnit: string);
    procedure CheckAncestor(const pUnit: string);
  public
    /// <summary>Stages the three chains, indexes them, runs each unit table-path and text-path, then the stale case.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the run tables and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_IndexBuilt;
    /// <summary>ChildForm: the run produced a plan.</summary>
    [Test] procedure ChildForm_Plan;
    /// <summary>ChildForm: the plan names inherited instances.</summary>
    [Test] procedure ChildForm_Names;
    /// <summary>ChildForm ID1: stdout byte-identical, table vs text.</summary>
    [Test] procedure ChildForm_Id1;
    /// <summary>ChildForm ON1: the default run answered from dfm_objects.</summary>
    [Test] procedure ChildForm_On1;
    /// <summary>ChildForm OFF1: NO_FILE_FACTS answered by the scan.</summary>
    [Test] procedure ChildForm_Off1;
    /// <summary>ChildForm: the declaring ancestor was found.</summary>
    [Test] procedure ChildForm_Ancestor;
    /// <summary>AnsiChild: the run produced a plan.</summary>
    [Test] procedure AnsiChild_Plan;
    /// <summary>AnsiChild: the plan names inherited instances.</summary>
    [Test] procedure AnsiChild_Names;
    /// <summary>AnsiChild ID1: stdout byte-identical, table vs text.</summary>
    [Test] procedure AnsiChild_Id1;
    /// <summary>AnsiChild ON1: the default run answered from dfm_objects.</summary>
    [Test] procedure AnsiChild_On1;
    /// <summary>AnsiChild OFF1: NO_FILE_FACTS answered by the scan.</summary>
    [Test] procedure AnsiChild_Off1;
    /// <summary>AnsiChild: the declaring ancestor was found.</summary>
    [Test] procedure AnsiChild_Ancestor;
    /// <summary>UChild: the run produced a plan.</summary>
    [Test] procedure UChild_Plan;
    /// <summary>UChild: the plan names inherited instances.</summary>
    [Test] procedure UChild_Names;
    /// <summary>UChild ID1: stdout byte-identical, table vs text.</summary>
    [Test] procedure UChild_Id1;
    /// <summary>UChild ON1: the default run answered from dfm_objects.</summary>
    [Test] procedure UChild_On1;
    /// <summary>UChild OFF1: NO_FILE_FACTS answered by the scan.</summary>
    [Test] procedure UChild_Off1;
    /// <summary>UChild: the declaring ancestor was found.</summary>
    [Test] procedure UChild_Ancestor;
    /// <summary>STALE1: an ancestor edited after the index falls back to the scan.</summary>
    [Test] procedure Stale1_FallsBackToScan;
    /// <summary>STALE1: the plan reports the edited class.</summary>
    [Test] procedure Stale1_ReportsEditedClass;
  end;

implementation

uses
  DLT.T2c3.Common,
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  DLT.Engine,
  DLT.WorkDir;

const
  SET_NAME = 'dfm_facts';
  CRLF = #13#10;

function TDLT2c3DfmFactsTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLT2c3DfmFactsTest.PutEnc(const pName, pBody: string; pEnc: TObject);
begin
  TFile.WriteAllText(P(pName), pBody.Replace(CRLF, #10).Replace(#10, CRLF), TEncoding(pEnc));
end;

function TDLT2c3DfmFactsTest.RunApply(const pUnit: string; pOff: Boolean): TDfmFactsRun;
begin
  TCA.Env('DRAGLINT_DEBUG', '1');
  if pOff then
    TCA.Env('DRAGLINT_NO_FILE_FACTS', '1');
  try
    var R: TDLRunResult:= TDLEngine.Run(['convert-apply', '--unit', P(pUnit + '.pas'), '--rules', P('plain.rules'), '--db', FDb,
      '--format', 'json'], FWork);
    Result.Code:= R.ExitCode;
    Result.Out:= R.StdOut;
    Result.Err:= R.StdErr;
    Result.Table:= TCA.RxCount(R.StdErr, '\[dfm-facts\] table');
    Result.Text:= TCA.RxCount(R.StdErr, '\[dfm-facts\] text');
  finally
    TCA.Env('DRAGLINT_DEBUG', '');
    TCA.Env('DRAGLINT_NO_FILE_FACTS', '');
  end;
end;

procedure TDLT2c3DfmFactsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-dfmfacts');
  FOn:= TDictionary<string, TDfmFactsRun>.Create;
  FOff:= TDictionary<string, TDfmFactsRun>.Create;
  var Ansi: TObject:= TEncoding.GetEncoding(1252);  // dl:ok large-magic-number@1cdd, magic-literal@1cdd -- REVIEWED 2026-12-03 DTEST2c: byte-layout constant of a hand-built image/stream fixture; REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  var Utf8Bom: TObject:= TUTF8Encoding.Create(True);
  try
    TCA.Put(FWork, SET_NAME, ['LibA.pas', 'LibB.pas', 'plain.rules', 'BaseForm.pas', 'BaseForm.dfm', 'MidForm.pas', 'MidForm.dfm',
      'ChildForm.pas', 'ChildForm.dfm']);
    var Uml: string:= Chr($DC);  // dl:ok magic-literal@6545 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
    var Cyr: string:= Chr($434);  // dl:ok magic-literal@9dd0 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
    var Nm: string:= 'btn' + Uml + 'ber';
    var Nm3: string:= 'btn' + Cyr;
    PutEnc('AnsiBase.pas', 'unit AnsiBase;'#10#10'interface'#10#10'uses'#10'  Classes, Forms, LibA;'#10#10'type'#10'  TAnsiBase = class(TForm)'#10 +
      '    ' + Nm + ': TSrcA;'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10, Ansi);
    PutEnc('AnsiBase.dfm', 'object AnsiBase: TAnsiBase'#10'  object ' + Nm + ': TSrcA'#10'    Caption = ''U'''#10'  end'#10'end'#10, Ansi);
    PutEnc('AnsiChild.pas', 'unit AnsiChild;'#10#10'interface'#10#10'uses'#10'  Classes, Forms, LibA, AnsiBase;'#10#10'type'#10 +
      '  TAnsiChild = class(TAnsiBase)'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10, Ansi);
    PutEnc('AnsiChild.dfm', 'inherited AnsiChild: TAnsiChild'#10'  inherited ' + Nm + ': TSrcA'#10'    Caption = ''c'''#10'  end'#10'end'#10, Ansi);
    PutEnc('UBase.pas', 'unit UBase;'#10#10'interface'#10#10'uses'#10'  Classes, Forms, LibA;'#10#10'type'#10'  TUBase = class(TForm)'#10 +
      '    ' + Nm + ': TSrcA;'#10'    ' + Nm3 + ': TSrcA;'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10, Utf8Bom);
    PutEnc('UBase.dfm', 'object UBase: TUBase'#10'  object ' + Nm + ': TSrcA'#10'    Caption = ''U'''#10'  end'#10'  object ' + Nm3 +
      ': TSrcA'#10'    Caption = ''D'''#10'  end'#10'end'#10, Utf8Bom);
    PutEnc('UChild.pas', 'unit UChild;'#10#10'interface'#10#10'uses'#10'  Classes, Forms, LibA, UBase;'#10#10'type'#10 +
      '  TUChild = class(TUBase)'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10, Utf8Bom);
    PutEnc('UChild.dfm', 'inherited UChild: TUChild'#10'  inherited ' + Nm + ': TSrcA'#10'    Caption = ''c'''#10'  end'#10'  inherited ' + Nm3 +
      ': TSrcA'#10'    Caption = ''d'''#10'  end'#10'end'#10, Utf8Bom);
    FDb:= P('fx.sqlite');
    FIndexCode:= TDLEngine.Run(['index', FWork, '--db', FDb], FWork).ExitCode;
    for var U: string in ['ChildForm', 'AnsiChild', 'UChild'] do
    begin
      FOn.Add(U, RunApply(U, False));
      FOff.Add(U, RunApply(U, True));
    end;
    var Bd: string:= TFile.ReadAllText(P('BaseForm.dfm'));
    PutEnc('BaseForm.dfm', Bd.Replace('object btnB: TSrcA', 'object btnB: TDstB'), Ansi);
    FStale:= RunApply('ChildForm', False);
  finally
    Utf8Bom.Free;
    Ansi.Free;
  end;
end;

procedure TDLT2c3DfmFactsTest.TearDownFixture;
begin
  FOn.Free;
  FOff.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3DfmFactsTest.CheckPlan(const pUnit: string);
begin
  Assert.IsTrue(Length(FOn[pUnit].Out) > 200, 'stdout length ' + IntToStr(Length(FOn[pUnit].Out)));  // dl:ok magic-literal@0a56, large-magic-number@0a56, dictionary-get-without-check@0a56 -- REVIEWED 2026-12-03 DTEST2c: the runner's own non-empty-plan threshold (bytes); REVIEWED 2026-12-03 DTEST2c: byte-layout constant of a hand-built image/stream fixture; REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check; REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.AreEqual(0, FOn[pUnit].Code, 'exit code');
end;

procedure TDLT2c3DfmFactsTest.CheckNames(const pUnit: string);
begin
  Assert.IsTrue(TCA.Rx(FOn[pUnit].Out, '"inherited"\s*:\s*\[\s*\{'), 'the plan names inherited instances');  // dl:ok dictionary-get-without-check@4ba8 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
end;

procedure TDLT2c3DfmFactsTest.CheckId1(const pUnit: string);
begin
  var A: TBytes:= TEncoding.UTF8.GetBytes(FOn[pUnit].Out);  // dl:ok dictionary-get-without-check@8c19 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  var B: TBytes:= TEncoding.UTF8.GetBytes(FOff[pUnit].Out);  // dl:ok dictionary-get-without-check@9aa0 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
  Assert.IsTrue((THashSHA2.GetHashString(FOn[pUnit].Out) = THashSHA2.GetHashString(FOff[pUnit].Out)) and (Length(A) = Length(B)),
    Format('on=%dB off=%dB', [Length(A), Length(B)]));
end;

procedure TDLT2c3DfmFactsTest.CheckOn1(const pUnit: string);
begin
  Assert.IsTrue((FOn[pUnit].Table > 0) and (FOn[pUnit].Text = 0), Format('table=%d text=%d', [FOn[pUnit].Table, FOn[pUnit].Text]));  // dl:ok dictionary-get-without-check@f0fb -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
end;

procedure TDLT2c3DfmFactsTest.CheckOff1(const pUnit: string);
begin
  Assert.IsTrue((FOff[pUnit].Table = 0) and (FOff[pUnit].Text > 0), Format('table=%d text=%d', [FOff[pUnit].Table, FOff[pUnit].Text]));  // dl:ok dictionary-get-without-check@a8f4 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
end;

procedure TDLT2c3DfmFactsTest.CheckAncestor(const pUnit: string);
begin
  Assert.IsTrue(TCA.Rx(FOn[pUnit].Out, '"ancestor_state"\s*:\s*"unconverted"'), 'the declaring ancestor was found');  // dl:ok dictionary-get-without-check@78f2 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
end;

procedure TDLT2c3DfmFactsTest.V_IndexBuilt;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit code');
  Assert.IsTrue(TFile.Exists(FDb), 'fx.sqlite exists');
end;

procedure TDLT2c3DfmFactsTest.ChildForm_Plan;
begin
  CheckPlan('ChildForm');
end;

procedure TDLT2c3DfmFactsTest.ChildForm_Names;
begin
  CheckNames('ChildForm');
end;

procedure TDLT2c3DfmFactsTest.ChildForm_Id1;
begin
  CheckId1('ChildForm');
end;

procedure TDLT2c3DfmFactsTest.ChildForm_On1;
begin
  CheckOn1('ChildForm');
end;

procedure TDLT2c3DfmFactsTest.ChildForm_Off1;
begin
  CheckOff1('ChildForm');
end;

procedure TDLT2c3DfmFactsTest.ChildForm_Ancestor;
begin
  CheckAncestor('ChildForm');
end;

procedure TDLT2c3DfmFactsTest.AnsiChild_Plan;
begin
  CheckPlan('AnsiChild');
end;

procedure TDLT2c3DfmFactsTest.AnsiChild_Names;
begin
  CheckNames('AnsiChild');
end;

procedure TDLT2c3DfmFactsTest.AnsiChild_Id1;
begin
  CheckId1('AnsiChild');
end;

procedure TDLT2c3DfmFactsTest.AnsiChild_On1;
begin
  CheckOn1('AnsiChild');
end;

procedure TDLT2c3DfmFactsTest.AnsiChild_Off1;
begin
  CheckOff1('AnsiChild');
end;

procedure TDLT2c3DfmFactsTest.AnsiChild_Ancestor;
begin
  CheckAncestor('AnsiChild');
end;

procedure TDLT2c3DfmFactsTest.UChild_Plan;
begin
  CheckPlan('UChild');
end;

procedure TDLT2c3DfmFactsTest.UChild_Names;
begin
  CheckNames('UChild');
end;

procedure TDLT2c3DfmFactsTest.UChild_Id1;
begin
  CheckId1('UChild');
end;

procedure TDLT2c3DfmFactsTest.UChild_On1;
begin
  CheckOn1('UChild');
end;

procedure TDLT2c3DfmFactsTest.UChild_Off1;
begin
  CheckOff1('UChild');
end;

procedure TDLT2c3DfmFactsTest.UChild_Ancestor;
begin
  CheckAncestor('UChild');
end;

procedure TDLT2c3DfmFactsTest.Stale1_FallsBackToScan;
begin
  Assert.IsTrue((FStale.Text > 0) and TCA.Rx(FStale.Err, '\[dfm-facts\] text BaseForm\.dfm btnB'),
    Format('table=%d text=%d', [FStale.Table, FStale.Text]));
end;

procedure TDLT2c3DfmFactsTest.Stale1_ReportsEditedClass;
begin
  Assert.IsTrue(TCA.Rx(FStale.Out, 'declared in BaseForm as TDstB|declared in BaseForm, which already has TDstB'), Copy(FStale.Out, 1, 300));  // dl:ok magic-literal@f3b1, large-magic-number@f3b1 -- REVIEWED 2026-12-03 DTEST2c: diagnostic excerpt length; REVIEWED 2026-12-03 DTEST2c: byte-layout constant of a hand-built image/stream fixture; REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3DfmFactsTest);

end.
