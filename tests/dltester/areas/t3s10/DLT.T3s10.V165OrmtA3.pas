unit DLT.T3s10.V165OrmtA3;

/// <summary>Twin of run_v165_ORMT_A3.ps1 (1.65 lane ORMT-A3, ORM-redo; v166 ORMSF166): `repo update-orm` keeps enumerations streamed on a unit without regions 16 / 17. The legacy fixture is the gen-orm unit without regions 16 / 17, hashes and `stored False`: L0 / U1-U6 update-orm inserts regions 16 / 17 (the gen-orm bodies) after the AssignTo declaration and the end of the AssignTo body (1.67) and writes `stored False` only together with them, S1 / S2 the missing uMicStreamFields.pas is written like gen-orm does and an existing one is left alone, C1 control table PLAIN, D1 DLFR markers, F1 fallback without an AssignTo anchor, T1 Initialize closed by `end; // procedure`, H1 an own DefineProperties.</summary>
/// <remarks>All 17 of the runner's checks (2.2 PSF22D2; ids = the runner's Check names). R1 / R2 compile the updated legacy unit and the fallback unit with OrmEnumRun.dpr and the stubs of tests\fieldrepo\ormgen with dcc64 through the DLT.T4e.Dcc gate (TT10.StubRun: one slot per compile) and run it; a missing toolchain fails R1 (never a skip). Category t3s10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T3s10.Common;

type
  /// <summary>run_v165_ORMT_A3.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s10')]
  TDLT3s10V165OrmtA3Test = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FRp: string;
    FOrm: string;
    /// <summary>The runner's Update: one update-orm --apply over a folder holding i&lt;table&gt;.PAS plus the given u&lt;table&gt; text; returns the run and the new text.</summary>
    /// <param name="pDir">The case folder.</param>
    /// <param name="pText">The u&lt;table&gt; text to write.</param>
    /// <param name="pRun">The update-orm run.</param>
    /// <param name="pTable">The table.</param>
    /// <returns>The unit text after the run.</returns>
    function Update(const pDir, pText: string; out pRun: TOrmRun; const pTable: string = 'ORDERS'): string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1OrmtA3Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions;

const
  STAMP = '2026-12-02T00:00:00Z';
  ID_L0 = 'L0 the legacy fixture has no region 16 / 17, no hash, no stored False';
  ID_U1 = 'U1 update-orm --apply on the legacy unit exits 0';
  ID_U2 = 'U2 stored False is written only together with regions 16 / 17 (the gen-orm bodies)';
  ID_U3A = 'U3a region 16 follows the AssignTo declaration in the protected section';
  ID_U3B = 'U3b region 17 follows the end of the AssignTo body (region 6)';
  ID_U4 = 'U4 strip identity: the result minus regions 16 / 17 is the gen-orm unit minus regions 16 / 17';
  ID_U5 = 'U5 the i unit is unchanged';
  ID_U6 = 'U6 a second update-orm writes nothing';
  ID_S1 = 'S1 update-orm on a folder with no uMicStreamFields.pas writes it (the gen-orm helper, byte for byte)';
  ID_S2 = 'S2 a folder WITH a uMicStreamFields.pas: update-orm leaves it untouched (hash unchanged, no duplicate)';
  ID_C1 = 'C1 control: PLAIN gets no region 16 / 17, no DefineProperties, no stored False';
  ID_D1 = 'D1 DLFR markers: the inserted regions are spelled DLFR 16 / DLFR 17';
  ID_R1 = 'R1 the updated legacy unit compiles; OrmEnumRun streams each enumeration as its byte and round-trips';
  ID_R2 = 'R2 the fallback unit compiles and its enumerations still round-trip (streamed by identifier)';
  ID_F1 = 'F1 fallback: no AssignTo anchor -> no region inserted, no stored False, a note names the reason';
  ID_T1 = 'T1 Initialize closed by end; // procedure: regions 16 / 17 inserted, stored False written';
  ID_H1 = 'H1 own DefineProperties: no region inserted, no stored False, a note names it';
  RX_ASSIGN_TO = 'procedure AssignTo\(\w+: TPersistent\); override;';

function Rows: string;
begin
  Result:= TT10.FieldA('ORDERS', 'ID', 'Integer', 'AsInteger', 'true', 'false', '') +
    TT10.FieldA('ORDERS', 'STATUS', 'TOrderStatus', 'AsByte', 'false', 'true', 'TOrderStatus') +
    TT10.FieldA('ORDERS', 'KIND', 'TOrderKind', 'AsSmallInt', 'false', 'true', 'TOrderKind') +
    TT10.FieldA('ORDERS', 'NOTE', 'string', 'AsString', 'false', 'false', '') +
    TT10.FieldA('PLAIN', 'ID', 'Integer', 'AsInteger', 'true', 'false', '') +
    TT10.FieldA('PLAIN', 'NAME', 'string', 'AsString', 'false', 'false', '');
end;

/// <summary>The text without its regions 16 / 17 (marker lines and body).</summary>
function Strip1617(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '(?s)\{\$REGION ''(?:DB-RAD|DLFR) (1[67])(?: hash=[0-9a-f]{16})?''\}\r\n.*?\{\$ENDREGION ''(?:DB-RAD|DLFR) \1''\}\r\n', '');
end;

/// <summary>What ORM3 holds today: no region 16 / 17, no hash, no stored False.</summary>
function Legacy(const pText: string): string;
begin
  Result:= TT10.ReplaceEach(Strip1617(pText), '(\{\$REGION ''DB-RAD [^'' ]+) hash=[0-9a-f]{16}''',
    function(pM: TMatch): string
    begin
      Result:= pM.Groups[1].Value + '''';
    end).Replace(' stored False', '');
end;

function TDLT3s10V165OrmtA3Test.Update(const pDir, pText: string; out pRun: TOrmRun; const pTable: string): string;
begin
  TDirectory.CreateDirectory(pDir);
  TFile.Copy(TPath.Combine(FOrm, 'i' + pTable + '.PAS'), TPath.Combine(pDir, 'i' + pTable + '.PAS'), True);
  TT10.WriteText(TPath.Combine(pDir, 'u' + pTable + '.PAS'), pText);
  pRun:= TT10.Run(FFx, ['repo', 'update-orm', '--repo', FRp, '--code-dir', pDir, '--table', pTable, '--no-backup', '--apply']);
  Result:= TT10.ReadText(TPath.Combine(pDir, 'u' + pTable + '.PAS'));
end;

procedure TDLT3s10V165OrmtA3Test.SetupFixture;  // dl:ok cyclomatic-complexity@138b -- REVIEWED 2026-12-06 DTEST3: one runner script transcribed check for check; each check id maps to one Add in run order
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t3s10a3');
  try
    FRp:= TT10.MakeRepo(FFx, Rows, 6, STAMP);  // dl:ok magic-literal@17df -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    FOrm:= FFx.P('orm');
    var S: string:= FFx.P('srv');
    var C: string:= FFx.P('cli');
    for var D: string in [FOrm, S, C] do
      TDirectory.CreateDirectory(D);
    var R: TOrmRun:= TT10.Run(FFx, ['repo', 'gen-orm', '--stream-form', 'both', '--repo', FRp, '--code-dir', FOrm, '--table', 'ORDERS,PLAIN', '--apply', '--no-backup']);
    if R.Code <> 0 then
      raise EInOutError.Create('gen-orm failed: ' + R.Out);
    R:= TT10.Run(FFx, ['repo', 'gen-dataservice', '--stream-form', 'both', '--repo', FRp, '--server-dir', S, '--client-dir', C, '--code-dir', FOrm, '--table', 'ORDERS', '--apply', '--no-backup']);
    if R.Code <> 0 then
      raise EInOutError.Create('gen-dataservice failed: ' + R.Out);
    var U: string:= TT10.ReadText(TPath.Combine(FOrm, 'uORDERS.PAS'));
    var Up: string:= TT10.ReadText(TPath.Combine(FOrm, 'uPLAIN.PAS'));
    var R16: string:= TT10.Region(U, '16');
    var R17: string:= TT10.Region(U, '17');
    if (R16 = '') or (R17 = '') then
      raise EInOutError.Create('gen-orm wrote no region 16 / 17 for ORDERS');

    var Leg: string:= Legacy(U);
    FRec.Add(ID_L0, not C4Rx(Leg, 'DB-RAD 1[67]') and not C4Rx(Leg, 'stored False') and not C4Rx(Leg, 'hash=') and C4Rx(Leg, 'DB-RAD 2'''));

    var Ud: string:= FFx.P('upd');
    var Un: string:= Update(Ud, Leg, R);
    FRec.Add(ID_U1, R.Code = 0, R.Out);
    var HasStored: Boolean:= C4Rx(Un, 'stored False');
    FRec.Add(ID_U2, HasStored and (TT10.Region(Un, '16') = R16) and (TT10.Region(Un, '17') = R17), 'stored=' + BoolToStr(HasStored, True));
    var I16: Integer:= Un.IndexOf('{$REGION ''DB-RAD 16');
    var MAt: TMatch:= TRegEx.Match(Un, RX_ASSIGN_TO);
    var IAt: Integer:= (if MAt.Success then MAt.Index else -1);
    var I17: Integer:= Un.IndexOf('{$REGION ''DB-RAD 17');
    var IE6: Integer:= Un.IndexOf('{$ENDREGION ''DB-RAD 6''}');  // 1.67 L2E (57a795876): region 17 follows the AssignTo body (region 6)
    var Between16: string:= (if (I16 > IAt) and (IAt >= 0) then Un.Substring(IAt, I16 - IAt) else '');
    var Between17: string:= (if (I17 > IE6) and (IE6 >= 0) then Un.Substring(IE6, I17 - IE6) else '');
    FRec.Add(ID_U3A, (I16 > IAt) and (IAt > Un.IndexOf('  protected')) and (I16 < Un.IndexOf('  public')) and (Length(Between16.Split([#10])) = 2),
      Format('at=%d r16=%d', [IAt, I16]));
    FRec.Add(ID_U3B, (I17 > IE6) and TRegEx.IsMatch(Between17, '\A\{\$ENDREGION ''DB-RAD 6''\}[^\r\n]*\r\n(?:[ \t]*\r\n)*[ \t]*end;[^\r\n]*\r\n(?:[ \t]*\r\n)*end;[^\r\n]*\r\n(?:[ \t]*\r\n)*\z'), Format('e6=%d r17=%d', [IE6, I17]));
    FRec.Add(ID_U4, Strip1617(Un) = Strip1617(U));
    FRec.Add(ID_U5, TT10.Hash(TPath.Combine(Ud, 'iORDERS.PAS')) = TT10.Hash(TPath.Combine(FOrm, 'iORDERS.PAS')));
    TT10.SecondUpdateCheck(FFx, FRec, ID_U6, FRp, Ud, 'ORDERS');

    // v166 ORMSF166: regions 10 / 11 name uMicStreamFields; update-orm plans the helper like gen-orm when the folder has none, never touches an existing one
    var GenHelper: string:= TPath.Combine(FOrm, 'uMicStreamFields.PAS');
    var UpdHelper: string:= TPath.Combine(Ud, 'uMicStreamFields.PAS');
    FRec.Add(ID_S1, TFile.Exists(GenHelper) and TFile.Exists(UpdHelper) and (TT10.Hash(UpdHelper) = TT10.Hash(GenHelper)), 'helper missing or differs');
    var Sd: string:= FFx.P('helper');
    TDirectory.CreateDirectory(Sd);
    TT10.WriteText(TPath.Combine(Sd, 'uMicStreamFields.PAS'), 'unit uMicStreamFields; // hand-kept'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    var Hh: string:= TT10.Hash(TPath.Combine(Sd, 'uMicStreamFields.PAS'));
    var Rs: TOrmRun;
    Update(Sd, Leg, Rs);
    FRec.Add(ID_S2, (Rs.Code = 0) and (TT10.Hash(TPath.Combine(Sd, 'uMicStreamFields.PAS')) = Hh) and (Length(TDirectory.GetFiles(Sd, 'uMicStreamFields*')) = 1), Rs.Out);
    var Rp: TOrmRun;
    var PlainText: string:= Update(FFx.P('plain'), Legacy(Up), Rp, 'PLAIN');
    FRec.Add(ID_C1, (Rp.Code = 0) and not C4Rx(PlainText, 'DB-RAD 1[67]') and not C4Rx(PlainText, 'DefineProperties') and not C4Rx(PlainText, 'stored False') and
      (Strip1617(PlainText) = Strip1617(Up)), Rp.Out);

    var Rd: TOrmRun;
    var DlfrText: string:= Update(FFx.P('dlfr'), TT10.ReplaceEach(Leg, '(\{\$(?:END)?REGION '')DB-RAD ',
      function(pM: TMatch): string
      begin
        Result:= pM.Groups[1].Value + 'DLFR ';
      end, [roIgnoreCase]), Rd);
    FRec.Add(ID_D1, (Rd.Code = 0) and (TT10.Region(DlfrText, '16', 'DLFR') = R16) and (TT10.Region(DlfrText, '17', 'DLFR') = R17) and not C4Rx(DlfrText, 'DB-RAD'), Rd.Out);

    var AtLine: string:= TRegEx.Match(Leg, '(?m)^[ \t]*' + RX_ASSIGN_TO + '\r\n').Value;
    var NoAt: string:= (if AtLine <> '' then Leg.Replace(AtLine, '') else Leg);
    var Rf: TOrmRun;
    var FbText: string:= Update(FFx.P('fallback'), NoAt, Rf);
    FRec.Add(ID_F1, (Rf.Code = 0) and (NoAt <> Leg) and not C4Rx(FbText, 'DB-RAD 1[67]') and not C4Rx(FbText, 'stored False') and C4Rx(Rf.Out, 'region(s)? 16 / 17 not inserted'), Rf.Out);

    // ORM3 closes Initialize with 'end; // procedure'
    var Tail: string:= TT10.ReplaceEach(Leg, '(\{\$ENDREGION ''DB-RAD 3''\}\r\n(?:[ \t]*\r\n)*)end;\r\n',
      function(pM: TMatch): string
      begin
        Result:= pM.Groups[1].Value + 'end; // procedure'#13#10;
      end);
    var Rt: TOrmRun;
    var TailText: string:= Update(FFx.P('tail'), Tail, Rt);
    FRec.Add(ID_T1, (Rt.Code = 0) and (Tail <> Leg) and (TT10.Region(TailText, '16') = R16) and (TT10.Region(TailText, '17') = R17) and C4Rx(TailText, 'stored False'), Rt.Out);
    // ORM3 uFOLDERS / uINSPRSLT declare their own DefineProperties (hand-written stream of time stamps)
    var Own: string:= Leg.Replace(AtLine, AtLine + '     procedure DefineProperties(Filer: TFiler); override;'#13#10);
    var Ro: TOrmRun;
    var OwnText: string:= Update(FFx.P('own'), Own, Ro);
    FRec.Add(ID_H1, (Ro.Code = 0) and (Own <> Leg) and not C4Rx(OwnText, 'DB-RAD 1[67]') and not C4Rx(OwnText, 'stored False') and
      C4Rx(Ro.Out, 'declares its own DefineProperties'), Ro.Out);
    var Sr: TStubRun:= TT10.StubRun(FFx, 'upd', 'OrmEnumRun.dpr', Ud + ';' + S);
    FRec.Add(ID_R1, C4Rx(Sr.Out, '(?m)^SUMMARY pass=4 fail=0\r?$'), Sr.Out);
    // the fallback unit has no AssignTo: give it back (hand code) so it compiles, without regions 16 / 17
    var Fixed: string:= FbText;
    var Pm: TMatch:= TRegEx.Match(FbText, '(?m)^  protected[ \t]*\r\n');
    if Pm.Success then
      Insert(AtLine, Fixed, Pm.Index + Pm.Length);
    TT10.WriteText(TPath.Combine(FFx.P('fallback'), 'uORDERS.PAS'), Fixed);
    Sr:= TT10.StubRun(FFx, 'fallback', 'OrmEnumRun.dpr', FFx.P('fallback') + ';' + S);
    FRec.Add(ID_R2, C4Rx(Sr.Out, '(?m)^PASS E4 '), Sr.Out);
  finally
    FFx.Free;
    FFx:= nil;
  end;
end;

procedure TDLT3s10V165OrmtA3Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s10V165OrmtA3Test.T1OrmtA3Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OrmtA3Check', [ID_L0, ID_U1, ID_U2, ID_U3A, ID_U3B, ID_U4, ID_U5, ID_U6, ID_S1, ID_S2, ID_C1, ID_D1, ID_F1, ID_T1, ID_H1, ID_R1, ID_R2]);
  TDUnitX.RegisterTestFixture(TDLT3s10V165OrmtA3Test);

end.
