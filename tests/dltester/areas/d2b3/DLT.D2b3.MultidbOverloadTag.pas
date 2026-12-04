unit DLT.D2b3.MultidbOverloadTag;

/// <summary>The overload arity tag of a cross-DB caller comes from the EXTRA store (run_doc_multidb_overload_tag.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_multidb_overload_tag.ps1 (7 tests, same expectations). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>document --unit with a primary DB and one extra --db holding the callers.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3MultidbOverloadTagTest = class
  strict private
    FWork: string;
    FAppDbOk: Boolean;
    FPrimDbOk: Boolean;
    FDocExit: Integer;
    FSrc: string;
  public
    /// <summary>Stages the fixture, builds both databases and documents once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>app (extra store) db built.</summary>
    [Test] procedure AppDbBuilt;
    /// <summary>primary db built.</summary>
    [Test] procedure PrimaryDbBuilt;
    /// <summary>document --apply exits 0.</summary>
    [Test] procedure DocumentExitsZero;
    /// <summary>precondition: a Called from: line exists.</summary>
    [Test] procedure PreCalledFromExists;
    /// <summary>precondition: the EXTRA store surfaced uApp as a caller.</summary>
    [Test] procedure PreExtraStoreCaller;
    /// <summary>The overloaded caller renders uApp.Run WITH its arity tag.</summary>
    [Test] procedure OverloadedCallerTagged;
    /// <summary>de-vacuator: uApp.Solo renders WITHOUT a tag.</summary>
    [Test] procedure SoloNotTagged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Doc1.Util,
  DLT.Engine,
  DLT.WorkDir;

const
  CLib = '''
unit uLib;
interface
function Compute(const A: Integer): Integer;
function Tally(const A: Integer): Integer;
implementation
function Compute(const A: Integer): Integer;
begin
  Result := A * 2;
end;
function Tally(const A: Integer): Integer;
begin
  Result := A + 1;
end;
end.
''';
  CApp = '''
unit uApp;
interface
uses uLib;
procedure Run(A: Integer); overload;
procedure Run(const A: string); overload;
procedure Solo;
implementation
procedure Run(A: Integer);
begin
  Compute(21);
end;
procedure Run(const A: string);
begin
end;
procedure Solo;
begin
  Tally(7);
end;
end.
''';

procedure TDLD2b3MultidbOverloadTagTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('d2b3mdbtag');
  var LibDir: string:= FWork + '\lib';
  var AppDir: string:= FWork + '\app';
  var ApplyDir: string:= FWork + '\apply';
  TDirectory.CreateDirectory(LibDir);
  TDirectory.CreateDirectory(AppDir);
  TDirectory.CreateDirectory(ApplyDir);
  TD1.Put(LibDir + '\uLib.pas', CLib);
  TD1.Put(AppDir + '\uApp.pas', CApp);
  var AppDb: string:= FWork + '\app.sqlite';
  TDLEngine.Run(['index', AppDir, '--db', AppDb, '--quiet'], FWork);
  FAppDbOk:= TFile.Exists(AppDb);
  var ApplyFile: string:= ApplyDir + '\uLib.pas';
  TFile.Copy(LibDir + '\uLib.pas', ApplyFile, True);
  var PrimDb: string:= FWork + '\prim.sqlite';
  TDLEngine.Run(['index', ApplyDir, '--db', PrimDb, '--quiet'], FWork);
  FPrimDbOk:= TFile.Exists(PrimDb);
  FDocExit:= TD1.Spawn(['document', '--unit', ApplyFile, '--db', PrimDb, '--db', AppDb, '--apply', '--no-backup', '--quiet'], FWork).ExitCode;
  FSrc:= TD1.Get(ApplyFile);
end;

procedure TDLD2b3MultidbOverloadTagTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3MultidbOverloadTagTest.AppDbBuilt;
begin
  Assert.IsTrue(FAppDbOk, 'app.sqlite missing');
end;

procedure TDLD2b3MultidbOverloadTagTest.PrimaryDbBuilt;
begin
  Assert.IsTrue(FPrimDbOk, 'prim.sqlite missing');
end;

procedure TDLD2b3MultidbOverloadTagTest.DocumentExitsZero;
begin
  Assert.AreEqual(0, FDocExit, 'exit');
end;

procedure TDLD2b3MultidbOverloadTagTest.PreCalledFromExists;
begin
  Assert.IsTrue(TD1.M(FSrc, 'Called from:'), FSrc);
end;

procedure TDLD2b3MultidbOverloadTagTest.PreExtraStoreCaller;
begin
  Assert.IsTrue(TD1.M(FSrc, 'Called from:[^\r\n]*uApp'), 'the extra-store fan-out never ran -- ' + FSrc);
end;

procedure TDLD2b3MultidbOverloadTagTest.OverloadedCallerTagged;
begin
  Assert.IsTrue(TD1.M(FSrc, 'uApp\.Run/\d'), FSrc);
end;

procedure TDLD2b3MultidbOverloadTagTest.SoloNotTagged;
begin
  Assert.IsTrue(TD1.M(FSrc, 'uApp\.Solo') and not TD1.M(FSrc, 'uApp\.Solo/'), FSrc);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3MultidbOverloadTagTest);

end.
