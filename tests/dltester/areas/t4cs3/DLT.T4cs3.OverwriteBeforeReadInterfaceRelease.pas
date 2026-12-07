unit DLT.T4cs3.OverwriteBeforeReadInterfaceRelease;

/// <summary>Twin of run_overwrite_before_read_interface_release.ps1: assigning nil to an INTERFACE local is the release (the destructor runs), not a dead store: `LCfg := nil` between two uses (ReleaseRoundTrip) and an early release (ReleaseThenExit) are NOT reported by overwrite-before-read, while three positive controls still fire: ObjectNilDead (:= nil on a CLASS local), IntfNonNilDead (an interface overwritten with another non-nil value) and GenuineDead (an integer dead store).</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1 (ids = the runner Check names). The fixture is fixtures\obr_interface.txt (extracted verbatim from the runner here-string); one spawned hermetic `lint <file>` call (2>&1), findings are attributed to the routine whose implementation header precedes the row. Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_overwrite_before_read_interface_release.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3OverwriteBeforeReadInterfaceReleaseTest = class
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
    procedure T1OverwriteBeforeReadInterfaceReleaseCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4cs3.Common;

const
  ID_ROUNDTRIP = 'ReleaseRoundTrip: LCfg := nil between two uses is NOT reported';
  ID_EARLY = 'ReleaseThenExit: an early release is NOT reported';
  ID_OBJ = 'ObjectNilDead: := nil on a CLASS local STILL fires';
  ID_INTF = 'IntfNonNilDead: a non-nil interface dead store STILL fires';
  ID_GEN = 'GenuineDead: an ordinary dead store STILL fires';


procedure TDLT4cs3OverwriteBeforeReadInterfaceReleaseTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3obrintf');
  try
    var Names: TArray<string>:= ['ReleaseRoundTrip', 'ReleaseThenExit', 'ObjectNilDead', 'IntfNonNilDead', 'GenuineDead'];
    Fx.Put('uObrIntf.pas', TT4cs3.Fixture('obr_interface.txt'));
    var Pas: string:= Fx.P('uObrIntf.pas');
    var Out1: string:= TT4cs3.Eng(Fx, ['lint', Pas]).Both;
    var Rows: TArray<string>:= TT4cs3.RowsByRoutine(Pas, Out1, Names, 'overwrite-before-read');
    if Length(Rows) <> Length(Names) then
      Exit;
    FRec.Add(ID_ROUNDTRIP, Rows[0] = '', 'rows=' + Rows[0]);
    FRec.Add(ID_EARLY, Rows[1] = '', 'rows=' + Rows[1]);
    FRec.Add(ID_OBJ, Rows[2] <> '', 'rows=' + Rows[2]);
    FRec.Add(ID_INTF, Rows[3] <> '', 'rows=' + Rows[3]);
    FRec.Add(ID_GEN, Rows[4] <> '', 'rows=' + Rows[4]);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3OverwriteBeforeReadInterfaceReleaseTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3OverwriteBeforeReadInterfaceReleaseTest.T1OverwriteBeforeReadInterfaceReleaseCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OverwriteBeforeReadInterfaceReleaseCheck', [
    ID_ROUNDTRIP,
    ID_EARLY,
    ID_OBJ,
    ID_INTF,
    ID_GEN]);
  TDUnitX.RegisterTestFixture(TDLT4cs3OverwriteBeforeReadInterfaceReleaseTest);

end.