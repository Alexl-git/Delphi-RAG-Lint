unit DLT.D2b3.DriftTypedecl;

/// <summary>doc-drift param/return analysis does not run on a class type declaration (run_doc_drift_typedecl.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_drift_typedecl.ps1 (8 tests, same expectations). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>doc-drift on documented class types TX and TY: no ancestor name becomes a parameter finding.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3DriftTypedeclTest = class
  strict private
    FWork: string;
    FIdxExit: Integer;
    FDbExists: Boolean;
    FTX: TDLProcResult;
    FTY: TDLProcResult;
    function BadDetail(const pOut: string): Boolean;
  public
    /// <summary>Stages the fixture, indexes it and runs doc-drift on both types.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>db built.</summary>
    [Test] procedure DbBuilt;
    /// <summary>TX: doc-drift exits 0.</summary>
    [Test] procedure TxExitsZero;
    /// <summary>TX: no ddParamMissing finding at all.</summary>
    [Test] procedure TxNoParamMissing;
    /// <summary>TX: no finding mentions the ancestor names.</summary>
    [Test] procedure TxNoAncestorDetail;
    /// <summary>TY: doc-drift exits 0.</summary>
    [Test] procedure TyExitsZero;
    /// <summary>TY: no ddParamMissing finding at all.</summary>
    [Test] procedure TyNoParamMissing;
    /// <summary>TY: no finding mentions the ancestor or interface names.</summary>
    [Test] procedure TyNoAncestorDetail;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Doc1.Util,
  DLT.WorkDir;

const
  CFixture = '''
unit DriftTypeDecl;
interface
type
  TFrame = class(TObject)
  end;
  ISomeIntf = interface
    ['{12345678-1234-1234-1234-123456789ABC}']
    procedure DoIt;
  end;
  /// <summary>A documented frame type.</summary>
  TX = class(TFrame)
  end;
  /// <summary>A documented options page.</summary>
  TY = class(TInterfacedObject, ISomeIntf)
  public
    procedure DoIt;
  end;
implementation
procedure TY.DoIt;
begin
end;
end.
''';

function TDLD2b3DriftTypedeclTest.BadDetail(const pOut: string): Boolean;
begin
  Result:= TD1.M(pOut, '"detail":"[^"]*(TFrame|TInterfacedObject|ISomeIntf)');
end;

procedure TDLD2b3DriftTypedeclTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD1.NewWork('d2b3typedecl', Src);
  var Db: string:= FWork + '\typedecl.sqlite';
  TD1.Put(Src + '\DriftTypeDecl.pas', CFixture);
  FIdxExit:= TD1.Idx(Src, Db, FWork);
  FDbExists:= TFile.Exists(Db);
  FTX:= TD1.Spawn(['doc-drift', '--qname', 'DriftTypeDecl.TX', '--db', Db, '--json'], FWork);
  FTY:= TD1.Spawn(['doc-drift', '--qname', 'DriftTypeDecl.TY', '--db', Db, '--json'], FWork);
end;

procedure TDLD2b3DriftTypedeclTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3DriftTypedeclTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxExit, 'index exit code');
end;

procedure TDLD2b3DriftTypedeclTest.DbBuilt;
begin
  Assert.IsTrue(FDbExists, 'db missing');
end;

procedure TDLD2b3DriftTypedeclTest.TxExitsZero;
begin
  Assert.AreEqual(0, FTX.ExitCode, FTX.StdOut + FTX.StdErr);
end;

procedure TDLD2b3DriftTypedeclTest.TxNoParamMissing;
begin
  Assert.IsFalse(TD1.M(FTX.StdOut + FTX.StdErr, '"kind":"ddParamMissing"'), FTX.StdOut);
end;

procedure TDLD2b3DriftTypedeclTest.TxNoAncestorDetail;
begin
  Assert.IsFalse(BadDetail(FTX.StdOut), FTX.StdOut);
end;

procedure TDLD2b3DriftTypedeclTest.TyExitsZero;
begin
  Assert.AreEqual(0, FTY.ExitCode, FTY.StdOut + FTY.StdErr);
end;

procedure TDLD2b3DriftTypedeclTest.TyNoParamMissing;
begin
  Assert.IsFalse(TD1.M(FTY.StdOut + FTY.StdErr, '"kind":"ddParamMissing"'), FTY.StdOut);
end;

procedure TDLD2b3DriftTypedeclTest.TyNoAncestorDetail;
begin
  Assert.IsFalse(BadDetail(FTY.StdOut), FTY.StdOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3DriftTypedeclTest);

end.
