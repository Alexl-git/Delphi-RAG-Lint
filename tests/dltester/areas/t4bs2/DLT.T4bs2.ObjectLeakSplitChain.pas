unit DLT.T4bs2.ObjectLeakSplitChain;

/// <summary>Twin of run_object_leak_split_chain.ps1 (DTEST4B slice 2, 1.68): object-leak with a library DB: a split class chain whose owner-parented TMyForm.Create(AOwner) is not flagged while TMyForm.Create(nil) and TPlainThing.Create still are.</summary>
/// <remarks>Spawned engine on a scratch copy of tests\lint-project\objleak-split (lib and app indexed into two private DBs). The line numbers 36 / 44 / 52 in the check ids are those of the shipped fixture. Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_object_leak_split_chain.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2ObjectLeakSplitChainTest = class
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
    procedure T1ObjectLeakSplitChainCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  System.RegularExpressions,
  DLT.T4bs2.Common;

procedure TDLT4bs2ObjectLeakSplitChainTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2leaksplit');
  try
    Fx.CopyFixture('tests\lint-project\objleak-split');
    var LibDb: string:= Fx.P('objleak_split_lib.sqlite');
    var AppDb: string:= Fx.P('objleak_split_app.sqlite');
    var Pas: string:= Fx.P('app\objleaksplitapp.pas');
    FRec.Add('library index exits 0', TT3.Go(Fx, ['index', Fx.P('lib'), '--db', LibDb]).ExitCode = 0);
    FRec.Add('project index exits 0', TT3.Go(Fx, ['index', Fx.P('app'), '--db', AppDb]).ExitCode = 0);
    FRec.Add('both dbs built', TFile.Exists(LibDb) and TFile.Exists(AppDb));
    FRec.Add('precondition: fixture indexed TMyForm in the project db', C4Rx(TT3.Go(Fx, ['query', '--name', 'TMyForm', '--db', AppDb, '--json']).StdOut, 'TMyForm'));
    var Finds: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Pas, '--db', AppDb, '--library-db', LibDb, '--rule', 'object-leak']);
    var Lines: TArray<Integer>:= TT3.LinesOf(Finds, 'object-leak');
    var Src: string:= Fx.Text('app\objleaksplitapp.pas');
    var Owned: Integer:= TT4.LineRx(Src, TRegEx.Escape('f := TMyForm.Create(AOwner);'));
    var NilL: Integer:= TT4.LineRx(Src, TRegEx.Escape('f := TMyForm.Create(nil);'));
    var Plain: Integer:= TT4.LineRx(Src, TRegEx.Escape('p := TPlainThing.Create;'));
    FRec.Add('fixture lines located', (Owned > 0) and (NilL > 0) and (Plain > 0), Format('owned=%d nil=%d plain=%d', [Owned, NilL, Plain]));
    FRec.Add('split-chain owner-parented TMyForm.Create(AOwner) NOT flagged (line 36)', not TT3.Has(Lines, Owned), TT3.Show(Lines));
    FRec.Add('control: TMyForm.Create(nil) IS still flagged (line 44)', TT3.Has(Lines, NilL), TT3.Show(Lines));
    FRec.Add('control: TPlainThing.Create IS still flagged (line 52)', TT3.Has(Lines, Plain), TT3.Show(Lines));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs2ObjectLeakSplitChainTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2ObjectLeakSplitChainTest.T1ObjectLeakSplitChainCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1ObjectLeakSplitChainCheck', [
    'library index exits 0', 'project index exits 0', 'both dbs built', 'precondition: fixture indexed TMyForm in the project db', 'fixture lines located',
    'split-chain owner-parented TMyForm.Create(AOwner) NOT flagged (line 36)', 'control: TMyForm.Create(nil) IS still flagged (line 44)',
    'control: TPlainThing.Create IS still flagged (line 52)']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2ObjectLeakSplitChainTest);

end.
