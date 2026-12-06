unit DLT.T4bs2.ObjectLeakOwnerArgNoStore;

/// <summary>Twin of run_object_leak_owner_arg_no_store.ps1 (DTEST4B slice 2, 1.68): store-free object-leak: an owner argument (Self, Application, AOwner) transfers ownership, nil / another variable / no owner still report.</summary>
/// <remarks>Spawned `lint <file> --rule object-leak` with no index; the flagged variable names are read from the plain output (stdout only). Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_object_leak_owner_arg_no_store.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2ObjectLeakOwnerArgNoStoreTest = class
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
    procedure T1ObjectLeakOwnerArgNoStoreCheck(const pId: string);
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

procedure TDLT4bs2ObjectLeakOwnerArgNoStoreTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2ownerarg');
  try
    TT4.PutFix(Fx, 'uLeakOwner.pas', 'uLeakOwner.pas');
    var Pas: string:= Fx.P('uLeakOwner.pas');
    var R: TDLProcResult:= TT3.Go(Fx, ['lint', Pas, '--rule', 'object-leak']);
    var Flagged: string:= ',';
    for var M: TMatch in TRegEx.Matches(R.StdOut, 'object-leak: Object "(\w+)"', [roIgnoreCase]) do
      Flagged:= Flagged + LowerCase(M.Groups[1].Value) + ',';
    FRec.Add('the run is store-free (the lint says no index covers the file)', C4Rx(R.Both, 'no index covers this file'), R.Both);
    FRec.Add('TButton.Create(Self), parented to a PANEL (the converter shape) is NOT reported', not Flagged.Contains(',b1,'), Flagged);
    FRec.Add('TButton.Create(Self), parented to Self is NOT reported', not Flagged.Contains(',b2,'), Flagged);
    FRec.Add('TTimer.Create(Application) is NOT reported', not Flagged.Contains(',t3,'), Flagged);
    FRec.Add('TButton.Create(AOwner) is NOT reported', not Flagged.Contains(',b4,'), Flagged);
    FRec.Add('TButton.Create(nil) IS reported (explicit nil owner: nobody frees it)', Flagged.Contains(',b5,'), Flagged);
    FRec.Add('TButton.Create(<other variable>) IS still reported store-free (not the idiom)', Flagged.Contains(',b6,'), Flagged);
    FRec.Add('an unowned TStringList.Create IS reported (the rule still works)', Flagged.Contains(',l7,'), Flagged);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs2ObjectLeakOwnerArgNoStoreTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2ObjectLeakOwnerArgNoStoreTest.T1ObjectLeakOwnerArgNoStoreCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1ObjectLeakOwnerArgNoStoreCheck', [
    'the run is store-free (the lint says no index covers the file)', 'TButton.Create(Self), parented to a PANEL (the converter shape) is NOT reported',
    'TButton.Create(Self), parented to Self is NOT reported', 'TTimer.Create(Application) is NOT reported', 'TButton.Create(AOwner) is NOT reported',
    'TButton.Create(nil) IS reported (explicit nil owner: nobody frees it)', 'TButton.Create(<other variable>) IS still reported store-free (not the idiom)',
    'an unowned TStringList.Create IS reported (the rule still works)']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2ObjectLeakOwnerArgNoStoreTest);

end.
