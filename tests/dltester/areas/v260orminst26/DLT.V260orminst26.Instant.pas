unit DLT.V260orminst26.Instant;

/// <summary>2.6 ORMINST26: a domain AS TIMESTAMP WITH TIME ZONE. Load and save go through AsSQLTimeStampOffset, the object
/// and the stream keep the offset, a new object holds the empty instant of the binding (a zero record cannot be saved),
/// and generated tests compare moments, not bytes.</summary>
/// <remarks>Needs ORMTZDDL26 (the fixture is a script) and ORMBIND26 (reset, same). Category v260orminst26.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V260ormbind26.Common;

type
  /// <summary>Instants with their offset.</summary>
  [TestFixture]
  [Category('v260orminst26')]
  TDLV260OrmInst26 = class
  strict private
    FSetupError: string;
    FRig: TBindRig;
  public
    /// <summary>Generates the units with the saved binding (reset, same).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>InstTrip compiles and passes: autumn hour, half-hour zones, sort order, empty value, region name.</summary>
    [Test] procedure RoundTripKeepsOffset;
    /// <summary>Regions 8 and 9 use AsSQLTimeStampOffset for the domain column and the direct column, never AsDateTime.</summary>
    [Test] procedure LoadAndSaveThroughOffset;
    /// <summary>Region 3 sets the empty instant of the binding.</summary>
    [Test] procedure ResetUsesBinding;
    /// <summary>The generated tests compare the bound column with same, and the stream test still compares the offset.</summary>
    [Test] procedure TestsCompareMomentAndOffset;
    /// <summary>Control (GREEN before too): a plain TIMESTAMP column stays TSQLTimeStamp.</summary>
    [Test] procedure ControlPlainTimestamp;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, DLT.Process;

const
  AREA = 'v260orminst26';
  BIND = 'D_INSTANT:reset=uBindFx.NoInstant;same=uBindFx.SameInstant';
  U_PAS = 'bound\orm\uINST26.PAS';
  S_PAS = 'bound\srv\uINST26_SERVER.PAS';

procedure Has(const pText, pPattern: string);
begin
  Assert.IsTrue(TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]), pPattern + ' not in: ' + Copy(pText, 1, MSG_LEN));
end;

procedure TDLV260OrmInst26.SetupFixture;
begin
  try
    FRig:= TBindRig.Create(AREA, AREA, 'inst.sql');
    FRig.Generate('bound', [OPT_BIND, BIND, '--save']);
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-23 v260 ORMDESIGN26: kept in FSetupError, every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV260OrmInst26.TearDownFixture;
begin
  FreeAndNil(FRig);
end;

procedure TDLV260OrmInst26.RoundTripKeepsOffset;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('', FRig.CompileAndRun('bound', 'InstTrip'));
end;

procedure TDLV260OrmInst26.LoadAndSaveThroughOffset;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var S: string:= FRig.Text(S_PAS);
  for var C: string in ['ON_AT', 'DIRECT_AT'] do
  begin
    Has(S, 'pObj\.' + C + ':= FQryLoad\.Fields\[\d+\]\.AsSQLTimeStampOffset');
    Has(S, 'FQrySave\.Params\[\d+\]\.AsSQLTimeStampOffset:= pObj\.' + C + '\b');
  end;
  Assert.IsFalse(S.Contains('AsDateTime'), 'AsDateTime in the server unit');
end;

procedure TDLV260OrmInst26.ResetUsesBinding;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Has(FRig.Text(U_PAS), '\bfON_AT\s*:= NoInstant;');
end;

procedure TDLV260OrmInst26.TestsCompareMomentAndOffset;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  TDirectory.CreateDirectory(FRig.P('tests'));
  var R: TDLProcResult:= FRig.Verb('gen-orm-tests', ['--tests-dir', FRig.P('tests'), '--apply', '--no-backup']);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  var T: string:= FRig.Text('tests\Test.BinRoundTrip.INST26.pas');
  Has(T, 'SameInstant\(pA\.ON_AT, pB\.ON_AT\)');
  Has(T, 'SameZone\(A\.ON_AT, B\.ON_AT\)');
end;

procedure TDLV260OrmInst26.ControlPlainTimestamp;
begin
  Assert.IsNotNull(FRig, FSetupError);
  FRig.Generate('plain', []);
  Has(FRig.Text('plain\orm\uINST26.PAS'), 'property CREATED\s*:\s*TSQLTimeStamp\s+read');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260OrmInst26);

end.
