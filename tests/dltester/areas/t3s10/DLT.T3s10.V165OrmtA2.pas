unit DLT.T3s10.V165OrmtA2;

/// <summary>Twin of run_v165_ORMT_A2.ps1 (1.65 lane ORMT-A2, ORM-redo T1): `repo gen-orm` / `repo gen-dataservice` / `repo update-orm` emit the Template spec 1.3 items held since 1.55 (TRANSFER-AUDIT rows A5, A7, A9, A10, A11, A13, A14, A15, A16). Fixture table SHAPES (ID key, NAME, QTY, FLAG, AMOUNT, WHENAT TDateTime default '0:0:0', STAMP, NOTES TStringList, RAW TBytes size 144, PIC TPicture, STATUS enumeration) and table EK whose key KIND is an enumeration; U1 / U2 update-orm regenerates stale regions 3 / 7 / 10 / 11 / 14 / 15 and a second run writes nothing.</summary>
/// <remarks>All 19 of the runner's checks (2.2 PSF22D2; ids = the runner's Check names). R1a-R1c compile the generated units with the stubs of tests\fieldrepo\ormgen and OrmTemplateRun.dpr with dcc64 through the DLT.T4e.Dcc gate (TT10.StubRun: one slot per compile, scratch copy of the program) and run it; a missing toolchain fails R1a (never a skip). Category t3s10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_ORMT_A2.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s10')]
  TDLT3s10V165OrmtA2Test = class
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
    procedure T1OrmtA2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s10.Common;

const
  STAMP = '2026-12-02T00:00:00Z';
  ID_WROTE = 'gen-orm wrote the units';
  ID_A5 = 'A5 SetNOTES copies the content (Assign / Clear), never the pointer';
  ID_A7A = 'A7a SetRAW takes a copy of the array';
  ID_A7B = 'A7b region 10 writes the byte count before the bytes';
  ID_A7C = 'A7c region 11 reads the byte count, then that many bytes (no fixed 144)';
  ID_A9A = 'A9a regions 14 / 15 create and free the TPicture';
  ID_A9B = 'A9b SetPIC assigns into the own picture';
  ID_A9C = 'A9c regions 4 / 5 / 6 copy the picture by content';
  ID_A10 = 'A10 region 11 reads the list into a temporary and assigns it';
  ID_A11 = 'A11 region 11 reads the enumeration into its field, only when the read succeeded';
  ID_A13 = 'A13 region 3 resets every column (one line each)';
  ID_A14 = 'A14 region 3: no StrToDateTime for a zero time';
  ID_A15 = 'A15 base Load: Result:= not IsEmpty; the row is read only when there is one';
  ID_A16 = 'A16 EK region 8K: no Ord(..) > 0 test on the enumeration key';
  ID_U1 = 'U1 update-orm regenerates the stale regions as gen-orm writes them, exit 0';
  ID_R1A = 'R1a the generated units compile with the stubs (object units and the _SERVER units)';
  ID_R1B = 'R1b no compiler hint or warning in the generated units';
  ID_R1C = 'R1c OrmTemplateRun: setters, stream round trip, Initialize';
  ID_U2 = 'U2 a second update-orm writes nothing';
  WANT3: array[0..10] of string = ('fID\s*:= 0;', 'fNAME\s*:= '''';', 'fQTY\s*:= 0;', 'fFLAG\s*:= False;', 'fAMOUNT\s*:= 0;', 'fSTAMP\s*:= NullSQLTimeStamp;',
    'fNOTES\.Clear;', 'fRAW\s*:= nil;', 'fPIC\.Graphic:= nil;', 'fSTATUS\s*:= Low\(TOrderStatus\);', 'fWHENAT\s*:= 0;');
  STALE_IDS: array[0..5] of string = ('3', '7', '10', '11', '14', '15');

function Rows: string;
begin
  Result:= TT10.FieldA('SHAPES', 'ID', 'Integer', 'AsInteger', 'true', 'false', '') + TT10.FieldA('SHAPES', 'NAME', 'string', 'AsString', 'false', 'false', '') +
    TT10.FieldA('SHAPES', 'QTY', 'Integer', 'AsInteger', 'false', 'false', '') + TT10.FieldA('SHAPES', 'FLAG', 'Boolean', 'AsBoolean', 'false', 'false', '') +
    TT10.FieldA('SHAPES', 'AMOUNT', 'Double', 'AsFloat', 'false', 'false', '') + TT10.FieldA('SHAPES', 'WHENAT', 'TDateTime', 'AsDateTime', 'false', 'false', '', '''0:0:0''') +
    TT10.FieldA('SHAPES', 'STAMP', 'TSQLTimeStamp', 'AsSQLTimeStamp', 'false', 'false', '') + TT10.FieldA('SHAPES', 'NOTES', 'TStringList', 'AsString', 'false', 'false', '') +
    TT10.FieldA('SHAPES', 'RAW', 'TBytes', 'AsBytes', 'false', 'false', '', '', '144') + TT10.FieldA('SHAPES', 'PIC', 'TPicture', 'AsBlob', 'false', 'false', '') +
    TT10.FieldA('SHAPES', 'STATUS', 'TOrderStatus', 'AsByte', 'false', 'true', 'TOrderStatus') +
    TT10.FieldA('EK', 'KIND', 'TOrderKind', 'AsByte', 'true', 'true', 'TOrderKind') + TT10.FieldA('EK', 'NAME', 'string', 'AsString', 'false', 'false', '');
end;

/// <summary>The text of one routine of region 7 (from its header to the next end; line).</summary>
function Routine(const pText, pHead: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '(?s)' + TRegEx.Escape(pHead) + '.*?\r\nend;');
  Result:= (if M.Success then M.Value else '');
end;

procedure TDLT3s10V165OrmtA2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s10a2');
  try
    var Rp: string:= TT10.MakeRepo(Fx, Rows, 13, STAMP);  // dl:ok magic-literal@2e7a -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    var O: string:= Fx.P('orm');
    var S: string:= Fx.P('srv');
    var C: string:= Fx.P('cli');
    for var D: string in [O, S, C] do
      TDirectory.CreateDirectory(D);
    var R: TOrmRun:= TT10.Run(Fx, ['repo', 'gen-orm', '--stream-form', 'both', '--repo', Rp, '--code-dir', O, '--table', 'SHAPES,EK', '--apply', '--no-backup']);
    FRec.Add(ID_WROTE, (R.Code = 0) and TFile.Exists(TPath.Combine(O, 'uSHAPES.PAS')) and TFile.Exists(TPath.Combine(O, 'uEK.PAS')), R.Out);
    var U: string:= TT10.ReadText(TPath.Combine(O, 'uSHAPES.PAS'));
    var R7: string:= TT10.Region(U, '7');
    var SetNotes: string:= Routine(R7, 'procedure TmcSHAPES.SetNOTES(');
    FRec.Add(ID_A5, C4Rx(SetNotes, 'fNOTES\.Assign\(Value\)') and C4Rx(SetNotes, 'fNOTES\.Clear;') and not C4Rx(SetNotes, 'fNOTES:= Value;') and C4Rx(SetNotes, 'fModified:= True;'), SetNotes);
    var SetRaw: string:= Routine(R7, 'procedure TmcSHAPES.SetRAW(');
    FRec.Add(ID_A7A, C4Rx(SetRaw, 'fRAW:= Copy\(Value\);') and not C4Rx(SetRaw, 'fRAW:= Value;'), SetRaw);
    var R10: string:= TT10.Region(U, '10');
    var R11: string:= TT10.Region(U, '11');
    FRec.Add(ID_A7B, C4Rx(R10, 'StreamOut\(Result, AStream, Integer\(Length\(fRAW\)\)\)') and C4Rx(R10, '(?m)^  if Length\(fRAW\) > 0 then\r$'), R10);
    FRec.Add(ID_A7C, C4Rx(R11, 'StreamIn\(Result, AStream, RAWLen\)') and C4Rx(R11, 'AStream\.Read\(fRAW, RAWLen\)') and not C4Rx(R11, 'Read\(fRAW, 144\)'), R11);
    FRec.Add(ID_A9A, C4Rx(TT10.Region(U, '14'), 'fPIC:= TPicture\.Create;') and C4Rx(TT10.Region(U, '15'), 'fPIC\.Free;'));
    var SetPic: string:= Routine(R7, 'procedure TmcSHAPES.SetPIC(');
    FRec.Add(ID_A9B, C4Rx(SetPic, 'fPIC\.Assign\(Value\)') and not C4Rx(SetPic, 'fPIC:= Value;'), SetPic);
    FRec.Add(ID_A9C, C4Rx(TT10.Region(U, '4'), 'Self\.fPIC\.Assign\(LSource\.PIC\)') and C4Rx(TT10.Region(U, '5'), 'Self\.fPIC\.Assign\(LPIC\)') and
      C4Rx(TT10.Region(U, '6'), 'LDest\.PIC\.Assign\(Self\.fPIC\)'));
    FRec.Add(ID_A10, not C4Rx(R11, 'StreamIn\(Result, AStream, fNOTES\)') and C4Rx(R11, 'StreamIn\(Result, AStream, LNOTES\)') and
      C4Rx(R11, 'fNOTES\.Assign\(LNOTES\)') and C4Rx(R11, 'LNOTES\.Free;'), R11);
    FRec.Add(ID_A11, C4Rx(R11, '(?m)^  if Result then\r\n  begin\r\n    fSTATUS:= TOrderStatus\.FromByte\(EnumByte\);') and not C4Rx(R11, '(?m)^  STATUS:='), R11);
    var R3: string:= TT10.Region(U, '3');
    var Miss3: string:= '';
    for var P: string in WANT3 do
      if not C4Rx(R3, P) then
        Miss3:= Miss3 + (if Miss3 = '' then '' else ', ') + P;
    FRec.Add(ID_A13, (Miss3 = '') and (C4Cnt(R3, '(?m)^    \S') = 11), 'missing: ' + Miss3 + ' | ' + R3);  // dl:ok magic-literal@efbe -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(ID_A14, not C4Rx(R3, 'StrToDateTime'), R3);

    R:= TT10.Run(Fx, ['repo', 'gen-dataservice', '--stream-form', 'both', '--repo', Rp, '--server-dir', S, '--client-dir', C, '--code-dir', O, '--table', 'SHAPES,EK', '--apply', '--no-backup']);
    var Base: string:= TT10.ReadText(TPath.Combine(S, 'uMicServerDataService.PAS'));
    FRec.Add(ID_A15, (R.Code = 0) and C4Rx(Base, 'Result:= not FQryLoad\.IsEmpty;\r\n\s+if Result then\r\n\s+begin\r\n\s+ReadRow\(pObj\);') and not C4Rx(Base, 'RecordCount > 0'), R.Out);
    var Ek: string:= TT10.ReadText(TPath.Combine(S, 'uEK_SERVER.PAS'));
    var R8K: string:= TT10.Region(Ek, '8K');
    FRec.Add(ID_A16, (R8K <> '') and not C4Rx(R8K, 'Ord\(') and C4Rx(R8K, 'Set1Byte\(\w+\.ParamByName\(''KIND''\), pObj\.KIND\.ToByte\);') { 2.5 ORMBINDTS25: .AsByte raises on BINARY(1) }, R8K);

    // update-orm: a copy of the generated units with stale bodies in regions 3, 7, 10, 11, 14 and 15
    var Uo: string:= Fx.P('upd');
    TDirectory.CreateDirectory(Uo);
    TFile.Copy(TPath.Combine(O, 'iSHAPES.PAS'), TPath.Combine(Uo, 'iSHAPES.PAS'));
    var Stl: string:= TT10.StaleRegions(U, STALE_IDS);
    TT10.WriteText(TPath.Combine(Uo, 'uSHAPES.PAS'), Stl);
    // 1.66 ORMT2-E: '// stale' in a region without a hash is hand code now; --overwrite-edited all keeps this case about regeneration
    R:= TT10.Run(Fx, ['repo', 'update-orm', '--repo', Rp, '--code-dir', Uo, '--table', 'SHAPES', '--no-backup', '--apply', '--overwrite-edited', 'all']);
    var Un: string:= TT10.ReadText(TPath.Combine(Uo, 'uSHAPES.PAS'));
    var Same: string:= '';
    for var Id: string in STALE_IDS do
      if TT10.Region(Un, Id) <> TT10.Region(U, Id) then
        Same:= Same + (if Same = '' then '' else ',') + Id;
    FRec.Add(ID_U1, (R.Code = 0) and C4Rx(Stl, '// stale') and not C4Rx(Un, '// stale') and (Same = ''), 'differ: ' + Same + ' | ' + R.Out);
    TT10.SecondUpdateCheck(Fx, FRec, ID_U2, Rp, Uo, 'SHAPES');
    var Sr: TStubRun:= TT10.StubRun(Fx, 'tmpl', 'OrmTemplateRun.dpr', O + ';' + S);
    FRec.Add(ID_R1A, Sr.Built, Sr.Log);
    FRec.Add(ID_R1B, not C4Rx(Sr.Log, '(?i)u(SHAPES|EK)(_SERVER)?\.pas\(\d+\).*(Hint|Warning)'), Sr.Log);
    FRec.Add(ID_R1C, C4Rx(Sr.Out, '(?m)^SUMMARY pass=20 fail=0\r?$'), Sr.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s10V165OrmtA2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s10V165OrmtA2Test.T1OrmtA2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OrmtA2Check', [ID_WROTE, ID_A5, ID_A7A, ID_A7B, ID_A7C, ID_A9A, ID_A9B, ID_A9C, ID_A10, ID_A11, ID_A13, ID_A14, ID_A15, ID_A16, ID_U1, ID_U2, ID_R1A, ID_R1B, ID_R1C]);
  TDUnitX.RegisterTestFixture(TDLT3s10V165OrmtA2Test);

end.
