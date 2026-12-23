unit DLT.T3s10.V165OrmtA1;

/// <summary>Twin of run_v165_ORMT_A1.ps1 (1.65 lane ORMT-A1, ORM-redo E2b + T6): `repo gen-orm`, `repo gen-dataservice` and `repo update-orm` honour a column the repository marks as an enumeration (ISENUM + ENUMTYPE). Fixture table ORDERS (ID key, STATUS enum TOrderStatus stored as a byte, KIND enum TOrderKind stored as a SMALLINT, NOTE) and the control table PLAIN: G1 region 3 sets each enumeration to Low(T), G2 region 2 stores it False, G3 regions 16 / 17 declare / implement the DefineProperties byte pair, G4 control, D1-D3 the _SERVER save / load forms, U1 / U2 update-orm regenerates stale regions 3 / 16 / 17 and a second run writes nothing.</summary>
/// <remarks>All 15 of the runner's checks (2.2 PSF22D2; ids = the runner's Check names). R1a-R1c compile the generated units with the stub units of tests\fieldrepo\ormgen and OrmEnumRun.dpr with dcc64 through the DLT.T4e.Dcc gate (TT10.StubRun: one slot per compile, scratch copy of the program) and run it; a missing toolchain fails R1a (never a skip). The repository is made through the product's own text format (DLT.T3s10.Common TT10.MakeRepo), every engine call is a SPAWNED engine, unit text is Windows-1252 as in the runner. Category t3s10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_ORMT_A1.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s10')]
  TDLT3s10V165OrmtA1Test = class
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
    procedure T1OrmtA1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s10.Common;

const
  STAMP = '2026-12-02T00:00:00Z';
  ID_WROTE = 'gen-orm wrote the units';
  ID_G1 = 'G1 region 3 sets each enumeration to Low(T)';
  ID_G2 = 'G2 region 2: each enumeration property is stored False, NOTE is not';
  ID_G3A = 'G3a region 16 declares DefineProperties and one Read/Write pair per enumeration';
  ID_G3B = 'G3b region 17 defines each enumeration as its byte';
  ID_G3C = 'G3c region 16 sits in the protected section of the class';
  ID_G4 = 'G4 control: PLAIN has no region 16 / 17, no DefineProperties, no stored False';
  ID_D1 = 'D1 _SERVER: STATUS loaded with FromByte(Get1Byte), saved as Set1Byte + ToByte';
  ID_D2 = 'D2 _SERVER: KIND (SMALLINT) loaded with FromInteger, saved as AsSmallInt + ToInteger';
  ID_D3 = 'D3 --save-form current: STATUS Set1Byte + ToByte, KIND AsSmallInt + ToInteger';
  ID_U1 = 'U1 update-orm regenerates stale regions 3 / 16 / 17, exit 0';
  ID_R1A = 'R1a the generated units compile with the stubs';
  ID_R1B = 'R1b no compiler hint or warning in uORDERS / uORDERS_SERVER';
  ID_R1C = 'R1c OrmEnumRun: Initialize Low(T), stream by byte, round trip';
  ID_U2 = 'U2 a second update-orm writes nothing';

function Rows: string;
begin
  Result:= TT10.FieldA('ORDERS', 'ID', 'Integer', 'AsInteger', 'true', 'false', '') +
    TT10.FieldA('ORDERS', 'STATUS', 'TOrderStatus', 'AsByte', 'false', 'true', 'TOrderStatus') +
    TT10.FieldA('ORDERS', 'KIND', 'TOrderKind', 'AsSmallInt', 'false', 'true', 'TOrderKind') +
    TT10.FieldA('ORDERS', 'NOTE', 'string', 'AsString', 'false', 'false', '') +
    TT10.FieldA('PLAIN', 'ID', 'Integer', 'AsInteger', 'true', 'false', '') +
    TT10.FieldA('PLAIN', 'NAME', 'string', 'AsString', 'false', 'false', '');
end;

procedure TDLT3s10V165OrmtA1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s10a1');
  try
    var Rp: string:= TT10.MakeRepo(Fx, Rows, 6, STAMP);  // dl:ok magic-literal@3a35 -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    var O: string:= Fx.P('orm');
    var S: string:= Fx.P('srv');
    var C: string:= Fx.P('cli');
    for var D: string in [O, S, C] do
      TDirectory.CreateDirectory(D);
    var R: TOrmRun:= TT10.Run(Fx, ['repo', 'gen-orm', '--repo', Rp, '--code-dir', O, '--table', 'ORDERS,PLAIN', '--apply', '--no-backup']);
    FRec.Add(ID_WROTE, (R.Code = 0) and TFile.Exists(TPath.Combine(O, 'uORDERS.PAS')) and TFile.Exists(TPath.Combine(O, 'uPLAIN.PAS')), R.Out);
    var U: string:= TT10.ReadText(TPath.Combine(O, 'uORDERS.PAS'));
    var Up: string:= TT10.ReadText(TPath.Combine(O, 'uPLAIN.PAS'));

    var R3: string:= TT10.Region(U, '3');
    FRec.Add(ID_G1, C4Rx(R3, '(?m)^    fSTATUS\s*:= Low\(TOrderStatus\);\r$') and C4Rx(R3, '(?m)^    fKIND\s*:= Low\(TOrderKind\);\r$'), R3);
    var R2: string:= TT10.Region(U, '2');
    FRec.Add(ID_G2, C4Rx(R2, '(?m)^    property STATUS\s*: TOrderStatus read GetSTATUS write SetSTATUS stored False;') and
      C4Rx(R2, '(?m)^    property KIND\s*: TOrderKind read GetKIND write SetKIND stored False;') and not C4Rx(R2, 'NOTE[^\r\n]*stored False'), R2);
    var R16: string:= TT10.Region(U, '16');
    var R17: string:= TT10.Region(U, '17');
    FRec.Add(ID_G3A, C4Rx(R16, 'procedure DefineProperties\(pFiler: TFiler\); override;') and C4Rx(R16, 'procedure ReadSTATUSByte\(pReader: TReader\);') and  // dl:ok boolean-expression-complexity@7b1a -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed
      C4Rx(R16, 'procedure WriteSTATUSByte\(pWriter: TWriter\);') and C4Rx(R16, 'procedure ReadKINDByte\(pReader: TReader\);') and
      C4Rx(R16, 'procedure WriteKINDByte\(pWriter: TWriter\);') and not C4Rx(R16, 'NOTE'), R16);
    FRec.Add(ID_G3B, R17.Contains('pFiler.DefineProperty(''STATUSByte'', ReadSTATUSByte, WriteSTATUSByte, True);') and
      R17.Contains('fSTATUS:= TOrderStatus.FromByte(Byte(pReader.ReadInteger));') and R17.Contains('pWriter.WriteInteger(fSTATUS.ToByte);') and
      R17.Contains('pFiler.DefineProperty(''KINDByte'', ReadKINDByte, WriteKINDByte, True);') and R17.Contains('inherited DefineProperties(pFiler);'), R17);
    var I16: Integer:= U.IndexOf('{$REGION ''DB-RAD 16');
    FRec.Add(ID_G3C, (I16 > U.IndexOf('  protected')) and (I16 < U.IndexOf('  public')));
    FRec.Add(ID_G4, not C4Rx(Up, 'DB-RAD 1[67]') and not C4Rx(Up, 'DefineProperties') and not C4Rx(Up, 'stored False'));

    R:= TT10.Run(Fx, ['repo', 'gen-dataservice', '--repo', Rp, '--server-dir', S, '--client-dir', C, '--code-dir', O, '--table', 'ORDERS', '--apply', '--no-backup']);
    var Sv: string:= TT10.ReadText(TPath.Combine(S, 'uORDERS_SERVER.PAS'));
    FRec.Add(ID_D1, (R.Code = 0) and C4Rx(Sv, 'STATUS:= TOrderStatus\.FromByte\(Get1Byte\(') and C4Rx(Sv, 'Set1Byte\(\w+\.Params\[\d+\], pObj\.STATUS\.ToByte\)') and not C4Rx(Sv, '\.AsByte:='), R.Out);
    FRec.Add(ID_D2, C4Rx(Sv, 'KIND:= TOrderKind\.FromInteger\(') and C4Rx(Sv, 'Params\[\d+\]\.AsSmallInt:= pObj\.KIND\.ToInteger') and not C4Rx(Sv, 'KIND\.ToByte'), Sv);
    var S2: string:= Fx.P('srv2');
    var C2: string:= Fx.P('cli2');
    TDirectory.CreateDirectory(S2);
    TDirectory.CreateDirectory(C2);
    R:= TT10.Run(Fx, ['repo', 'gen-dataservice', '--repo', Rp, '--server-dir', S2, '--client-dir', C2, '--code-dir', O, '--table', 'ORDERS', '--save-form', 'current', '--apply', '--no-backup']);
    var Sv2: string:= TT10.ReadText(TPath.Combine(S2, 'uORDERS_SERVER.PAS'));
    FRec.Add(ID_D3, (R.Code = 0) and C4Rx(Sv2, 'Set1Byte\(\w+\.Params\[\d+\], pObj\.STATUS\.ToByte\)') and C4Rx(Sv2, 'Params\[\d+\]\.AsSmallInt:= pObj\.KIND\.ToInteger'), Sv2);

    // update-orm: a copy of the generated units with stale bodies in regions 3, 16 and 17
    var Uo: string:= Fx.P('upd');
    TDirectory.CreateDirectory(Uo);
    TFile.Copy(TPath.Combine(O, 'iORDERS.PAS'), TPath.Combine(Uo, 'iORDERS.PAS'));
    var Stl: string:= TT10.StaleRegions(U, ['3', '16', '17']);
    TT10.WriteText(TPath.Combine(Uo, 'uORDERS.PAS'), Stl);
    // 1.66 ORMT2-E: '// stale' in a region without a hash is hand code now; --overwrite-edited all keeps this case about regeneration
    R:= TT10.Run(Fx, ['repo', 'update-orm', '--repo', Rp, '--code-dir', Uo, '--table', 'ORDERS', '--no-backup', '--apply', '--overwrite-edited', 'all']);
    var Un: string:= TT10.ReadText(TPath.Combine(Uo, 'uORDERS.PAS'));
    FRec.Add(ID_U1, (R.Code = 0) and C4Rx(Stl, '// stale') and not C4Rx(Un, '// stale') and (TT10.Region(Un, '3') = R3) and  // dl:ok boolean-expression-complexity@1bed -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed
      (TT10.Region(Un, '16') = R16) and (TT10.Region(Un, '17') = R17), R.Out);
    TT10.SecondUpdateCheck(Fx, FRec, ID_U2, Rp, Uo, 'ORDERS');
    var Sr: TStubRun:= TT10.StubRun(Fx, 'enum', 'OrmEnumRun.dpr', O + ';' + S);
    FRec.Add(ID_R1A, Sr.Built, Sr.Log);
    FRec.Add(ID_R1B, not C4Rx(Sr.Log, '(?i)uORDERS(_SERVER)?\.pas\(\d+\).*(Hint|Warning)'), Sr.Log);
    FRec.Add(ID_R1C, C4Rx(Sr.Out, '(?m)^SUMMARY pass=4 fail=0\r?$'), Sr.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s10V165OrmtA1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s10V165OrmtA1Test.T1OrmtA1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OrmtA1Check', [ID_WROTE, ID_G1, ID_G2, ID_G3A, ID_G3B, ID_G3C, ID_G4, ID_D1, ID_D2, ID_D3, ID_U1, ID_U2, ID_R1A, ID_R1B, ID_R1C]);
  TDUnitX.RegisterTestFixture(TDLT3s10V165OrmtA1Test);

end.
