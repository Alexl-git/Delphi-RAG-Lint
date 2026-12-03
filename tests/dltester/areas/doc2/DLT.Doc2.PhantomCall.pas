unit DLT.Doc2.PhantomCall;

/// <summary>Prose that merely names a sibling routine must NOT become a "Calls:" fact; a real call still does (positive control).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_phantom_call.ps1 (5 checks -> 5 tests). Category doc2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_phantom_call.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2PhantomCallTest = class
  strict private
    FWork: string;
    FIdxRc: Integer;
    FApplyRc: Integer;
    FAlpha: string;
    FGamma: string;
    FCallsBeta: string;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>document --apply exits 0.</summary>
    [Test] procedure ApplyExitsZero;
    /// <summary>Alpha (nearest declaration below the prose) has no Calls fact.</summary>
    [Test] procedure AlphaNoCallsFact;
    /// <summary>Gamma has no Calls fact.</summary>
    [Test] procedure GammaNoCallsFact;
    /// <summary>POSITIVE CONTROL: CallsBeta reports Calls naming TGate.Beta (without it the two assertions above would pass with call-fact generation off).</summary>
    [Test] procedure CallsBetaReportsCall;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.FX,
  DLT.Doc2.Util,
  DLT.WorkDir;

const
  CALLS_BETA_RE = 'Calls:.*TGate.Beta';

procedure TDLD2PhantomCallTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('d2phantomcall', ['tests\autodoc\fixtures\phantomcall\uPhantomCall.pas'], Src);
  var Target: string:= TPath.Combine(Src, 'uPhantomCall.pas');
  var Db: string:= TPath.Combine(FWork, 'phantomcall.sqlite');
  FIdxRc:= TFX.Index(Src, Db, FWork).ExitCode;
  FApplyRc:= TD2.Apply(Target, Db, FWork).ExitCode;
  var Lines: TArray<string>:= TFile.ReadAllLines(Target);
  FAlpha:= TD2.BlockAbove(Lines, 'function Alpha\(');
  FGamma:= TD2.BlockAbove(Lines, 'function Gamma\(');
  FCallsBeta:= TD2.BlockAbove(Lines, 'function CallsBeta\(');
end;

procedure TDLD2PhantomCallTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2PhantomCallTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLD2PhantomCallTest.ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLD2PhantomCallTest.AlphaNoCallsFact;
begin
  Assert.IsFalse(FAlpha.Contains('Calls:'), TD2.Flat(FAlpha));
end;

procedure TDLD2PhantomCallTest.GammaNoCallsFact;
begin
  Assert.IsFalse(FGamma.Contains('Calls:'), TD2.Flat(FGamma));
end;

procedure TDLD2PhantomCallTest.CallsBetaReportsCall;
begin
  Assert.IsTrue(TRegEx.IsMatch(FCallsBeta, CALLS_BETA_RE), TD2.Flat(FCallsBeta));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2PhantomCallTest);

end.
