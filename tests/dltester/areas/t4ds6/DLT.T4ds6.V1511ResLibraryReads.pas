unit DLT.T4ds6.V1511ResLibraryReads;

/// <summary>Twin of run_v1511_RES_library_reads.ps1: a bare read of a library unit-level var / const (GResApp in a .dpr main block or a unit routine) binds refs.external_target to the library declaration, external_kind value; a project symbol of the same name wins; with no library store nothing binds; the stage reports the reads it bound.</summary>
/// <remarks>All 6 checks (1:1). Fixture tests\autotest\fixtures\v1511-RES built in a scratch folder (library index, project index with --library-db, no-library control index). Spawned engine. Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_RES_library_reads.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6V1511ResLibraryReadsTest = class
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
    procedure T1V1511ResLibraryReadsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T4ds6.Common;

procedure TDLT4ds6V1511ResLibraryReadsTest.SetupFixture;
const
  CWant = 'ResLib.GResApp';
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6reslibreads');
  try
    var Db: TT46Res:= TT46.BuildRes(Fx);
    var Refs: TTwinRows:= TT46.ResRefs(Fx, Db.Proj);
    var Bare: TTwinRows:= TT46.ResRefs(Fx, Db.NoLib);
    var Main: TArray<Integer>:= TT46.ResSel(Refs, 'ResProg.dpr', '*', 'read', 'GResApp');
    var Ok: Integer:= 0;
    for var R: Integer in Main do
      if SameText(Refs.Cell(R, 'target'), CWant) and SameText(Refs.Cell(R, 'xkind'), 'value') then
        Inc(Ok);
    FRec.Add('c1 .dpr main block: both GResApp reads -> ResLib.GResApp [value]', (Length(Main) = 2) and (Ok = 2), Format('%d of %d (expected 2 of 2)', [Ok, Length(Main)]));
    var U: Integer:= TT46.ResOne(Refs, 'uResUse.pas', 'ReadApp', 'read', 'GResApp');
    FRec.Add('c2 unit routine: GResApp -> ResLib.GResApp [value]', TT46.Tgt(Refs, U, CWant) and SameText(Refs.Cell(U, 'xkind'), 'value'), 'row ' + IntToStr(U));
    var M: TArray<Integer>:= TT46.ResSel(Refs, 'ResProg.dpr', '*', 'call', 'OpenKey');
    var MOk: Integer:= 0;
    for var R: Integer in M do
      if SameText(Refs.Cell(R, 'target'), 'ResLib.TResStore.OpenKey') then
        Inc(MOk);
    FRec.Add('c3 the member calls keep ResLib.TResStore.OpenKey', (Length(M) = 2) and (MOk = 2), Format('%d of %d', [MOk, Length(M)]));
    var Own: Integer:= TT46.ResOne(Refs, 'uResShadow.pas', 'ReadOwn', 'read', 'GResOwn');
    FRec.Add('c4 a project GResOwn wins: symbol bound, no external_target', (Own >= 0) and (Refs.Cell(Own, 'target') = '') and (StrToIntDef(Refs.Cell(Own, 'sid'), 0) > 0), 'row ' + IntToStr(Own));
    var Leak: Integer:= 0;
    for var R: Integer in TT46.ResSel(Bare, '*', '*', 'read', '*') do
      if Bare.Cell(R, 'target') <> '' then
        Inc(Leak);
    FRec.Add('c5 no library store: no read carries an external_target', Leak = 0, 'got ' + IntToStr(Leak));
    FRec.Add('c6 the stage reports the library reads it bound', C4Rx(Db.Log, 'library-reads: [1-9]\d* of \d+ bare read\(s\) bound'), 'log');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds6V1511ResLibraryReadsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6V1511ResLibraryReadsTest.T1V1511ResLibraryReadsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V1511ResLibraryReadsCheck', ['c1 .dpr main block: both GResApp reads -> ResLib.GResApp [value]',
    'c2 unit routine: GResApp -> ResLib.GResApp [value]',
    'c3 the member calls keep ResLib.TResStore.OpenKey',
    'c4 a project GResOwn wins: symbol bound, no external_target',
    'c5 no library store: no read carries an external_target',
    'c6 the stage reports the library reads it bound']);
  TDUnitX.RegisterTestFixture(TDLT4ds6V1511ResLibraryReadsTest);

end.
