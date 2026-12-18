unit DLT.T2c3.Multidb;

/// <summary>`convert-apply` across THREE separate --db files (source type, target type and the
/// form instance each indexed alone): the freshness guard and the plan resolve cross-db, and a
/// qualified #convert header still locates the bare .dfm instance and re-emits a bare header.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_multidb.ps1 (17 checks -> 17 tests, same
/// expectations; fixtures in fixtures\multidb). Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_convert_apply_multidb.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3MultidbTest = class
  strict private
    FWork: string;
    FIdxCode: array[0..2] of Integer;
    FIdxOut: array[0..2] of string;
    FCode: array[0..1] of Integer;
    FRaw: array[0..1] of string;
    procedure RunLabel(pIdx: Integer; const pRules, pAppDir, pDbApp, pDbA, pDbB: string);
    procedure CheckLabel(pIdx: Integer; pCheck: Integer);
  public
    /// <summary>Builds the three folders, indexes each into its own db, runs both dry runs once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>I1: index libA exits 0.</summary>
    [Test] procedure I1_IndexLibA;
    /// <summary>I2: index libB exits 0.</summary>
    [Test] procedure I2_IndexLibB;
    /// <summary>I3: index app exits 0.</summary>
    [Test] procedure I3_IndexApp;
    /// <summary>B1: bare: exits 0.</summary>
    [Test] procedure B1_BareExit0;
    /// <summary>B2: bare: prints 1 instance(s) converted.</summary>
    [Test] procedure B2_BareInstanceConverted;
    /// <summary>B3: bare: no freshness 'not indexed'.</summary>
    [Test] procedure B3_BareNoNotIndexed;
    /// <summary>B4: bare: no 'could not resolve a unit declaring'.</summary>
    [Test] procedure B4_BareNoCouldNotResolve;
    /// <summary>B5: bare: no hard ERROR line.</summary>
    [Test] procedure B5_BareNoError;
    /// <summary>B6: bare: re-emitted .dfm header is bare.</summary>
    [Test] procedure B6_BareHeaderBare;
    /// <summary>B7: bare: re-emitted .dfm header is not qualified.</summary>
    [Test] procedure B7_BareHeaderNotQualified;
    /// <summary>Q1: qualified: exits 0.</summary>
    [Test] procedure Q1_QualifiedExit0;
    /// <summary>Q2: qualified: prints 1 instance(s) converted.</summary>
    [Test] procedure Q2_QualifiedInstanceConverted;
    /// <summary>Q3: qualified: no freshness 'not indexed'.</summary>
    [Test] procedure Q3_QualifiedNoNotIndexed;
    /// <summary>Q4: qualified: no 'could not resolve a unit declaring'.</summary>
    [Test] procedure Q4_QualifiedNoCouldNotResolve;
    /// <summary>Q5: qualified: no hard ERROR line.</summary>
    [Test] procedure Q5_QualifiedNoError;
    /// <summary>Q6: qualified: re-emitted .dfm header is bare.</summary>
    [Test] procedure Q6_QualifiedHeaderBare;
    /// <summary>Q7: qualified: re-emitted .dfm header is not qualified.</summary>
    [Test] procedure Q7_QualifiedHeaderNotQualified;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.T2c3.Common,
  DLT.WorkDir;

const
  ChkExitZero = 1;
  ChkConverted = 2;
  ChkNotIndexedAbsent = 3;
  ChkCouldNotResolveAbsent = 4;
  ChkNoErrorLine = 5;
  ChkBareBtnPresent = 6;
  ChkQualifiedBtnAbsent = 7;

procedure TDLT2c3MultidbTest.RunLabel(pIdx: Integer; const pRules, pAppDir, pDbApp, pDbA, pDbB: string);
begin
  var R: TDLRunResult:= TCA.Run(['convert-apply', '--unit', 'MyForm.pas', '--rules', pRules, '--db', pDbApp, '--db', pDbA, '--db', pDbB], pAppDir);
  FCode[pIdx]:= R.ExitCode;
  FRaw[pIdx]:= R.Both;
end;

procedure TDLT2c3MultidbTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-multidb');
  var LibA: string:= TPath.Combine(FWork, 'libA');
  var LibB: string:= TPath.Combine(FWork, 'libB');
  var App: string:= TPath.Combine(FWork, 'app');
  TDirectory.CreateDirectory(LibA);
  TDirectory.CreateDirectory(LibB);
  TDirectory.CreateDirectory(App);
  TCA.PutAs(LibA, 'multidb', 'LibA', 'LibA.pas');
  TCA.PutAs(LibB, 'multidb', 'LibB', 'LibB.pas');
  TCA.PutAs(App, 'multidb', 'MyForm_pas', 'MyForm.pas');
  TCA.PutAs(App, 'multidb', 'MyForm_dfm', 'MyForm.dfm');
  var RulesBare: string:= TPath.Combine(FWork, 'rules-bare.txt');
  var RulesQual: string:= TPath.Combine(FWork, 'rules-qualified.txt');
  TCA.PutAs(FWork, 'multidb', 'rules-bare', 'rules-bare.txt');
  TCA.PutAs(FWork, 'multidb', 'rules-qualified', 'rules-qualified.txt');
  var DbA: string:= TPath.Combine(FWork, 'dbA.sqlite');
  var DbB: string:= TPath.Combine(FWork, 'dbB.sqlite');
  var DbApp: string:= TPath.Combine(FWork, 'dbApp.sqlite');
  var Dirs: TArray<string>:= [LibA, LibB, App];
  var Dbs: TArray<string>:= [DbA, DbB, DbApp];
  for var I: Integer:= 0 to 2 do
  begin
    var R: TDLRunResult:= TCA.Run(['index', Dirs[I], '--db', Dbs[I]], FWork);
    FIdxCode[I]:= R.ExitCode;
    FIdxOut[I]:= R.Both;
  end;
  RunLabel(0, RulesBare, App, DbApp, DbA, DbB);
  RunLabel(1, RulesQual, App, DbApp, DbA, DbB);
end;

procedure TDLT2c3MultidbTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3MultidbTest.CheckLabel(pIdx: Integer; pCheck: Integer);
begin
  case pCheck of
    ChkExitZero: Assert.AreEqual(0, FCode[pIdx], FRaw[pIdx]);
    ChkConverted: Assert.IsTrue(TCA.Rx(FRaw[pIdx], TRegEx.Escape('1 instance(s) converted')), FRaw[pIdx]);
    ChkNotIndexedAbsent: Assert.IsFalse(TCA.Rx(FRaw[pIdx], 'not indexed \(no skClass symbol found\)'), FRaw[pIdx]);
    ChkCouldNotResolveAbsent: Assert.IsFalse(TCA.Rx(FRaw[pIdx], 'could not resolve a unit declaring'), FRaw[pIdx]);
    ChkNoErrorLine: Assert.IsFalse(TRegEx.IsMatch(FRaw[pIdx], '^ERROR:', [roIgnoreCase, roMultiLine]), FRaw[pIdx]);
    ChkBareBtnPresent: Assert.IsTrue(TCA.Rx(FRaw[pIdx], TRegEx.Escape('object btn1: TDstBtn')), FRaw[pIdx]);
    ChkQualifiedBtnAbsent: Assert.IsFalse(TCA.Rx(FRaw[pIdx], TRegEx.Escape('object btn1: LibB.TDstBtn')), FRaw[pIdx]);
  end;
end;

procedure TDLT2c3MultidbTest.I1_IndexLibA;
begin
  Assert.AreEqual(0, FIdxCode[0], FIdxOut[0]);
end;

procedure TDLT2c3MultidbTest.I2_IndexLibB;
begin
  Assert.AreEqual(0, FIdxCode[1], FIdxOut[1]);
end;

procedure TDLT2c3MultidbTest.I3_IndexApp;
begin
  Assert.AreEqual(0, FIdxCode[2], FIdxOut[2]);
end;

procedure TDLT2c3MultidbTest.B1_BareExit0;
begin
  CheckLabel(0, ChkExitZero);
end;

procedure TDLT2c3MultidbTest.B2_BareInstanceConverted;
begin
  CheckLabel(0, ChkConverted);
end;

procedure TDLT2c3MultidbTest.B3_BareNoNotIndexed;
begin
  CheckLabel(0, ChkNotIndexedAbsent);
end;

procedure TDLT2c3MultidbTest.B4_BareNoCouldNotResolve;
begin
  CheckLabel(0, ChkCouldNotResolveAbsent);
end;

procedure TDLT2c3MultidbTest.B5_BareNoError;
begin
  CheckLabel(0, ChkNoErrorLine);
end;

procedure TDLT2c3MultidbTest.B6_BareHeaderBare;
begin
  CheckLabel(0, ChkBareBtnPresent);
end;

procedure TDLT2c3MultidbTest.B7_BareHeaderNotQualified;
begin
  CheckLabel(0, ChkQualifiedBtnAbsent);
end;

procedure TDLT2c3MultidbTest.Q1_QualifiedExit0;
begin
  CheckLabel(1, ChkExitZero);
end;

procedure TDLT2c3MultidbTest.Q2_QualifiedInstanceConverted;
begin
  CheckLabel(1, ChkConverted);
end;

procedure TDLT2c3MultidbTest.Q3_QualifiedNoNotIndexed;
begin
  CheckLabel(1, ChkNotIndexedAbsent);
end;

procedure TDLT2c3MultidbTest.Q4_QualifiedNoCouldNotResolve;
begin
  CheckLabel(1, ChkCouldNotResolveAbsent);
end;

procedure TDLT2c3MultidbTest.Q5_QualifiedNoError;
begin
  CheckLabel(1, ChkNoErrorLine);
end;

procedure TDLT2c3MultidbTest.Q6_QualifiedHeaderBare;
begin
  CheckLabel(1, ChkBareBtnPresent);
end;

procedure TDLT2c3MultidbTest.Q7_QualifiedHeaderNotQualified;
begin
  CheckLabel(1, ChkQualifiedBtnAbsent);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3MultidbTest);

end.
