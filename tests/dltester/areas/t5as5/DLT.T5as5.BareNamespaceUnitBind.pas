unit DLT.T5as5.BareNamespaceUnitBind;

/// <summary>Twin of tests\callresolve\run_bare_namespace_unit_bind.ps1: a bare `uses Forms` is read through the project's
/// DCC_Namespace when the library oracle binds (Vcl.Forms, never FMX.Forms), the stored namespace fact survives a .dproj edit
/// under --resolve-only, and without DCC_Namespace the tie stays unbound.</summary>
/// <remarks>6 checks -> 6 tests. The scan's "DCC" / "msbuild" are the DCC_Namespace element and the .dproj schema URL: nothing
/// compiles. Library DB (S5 redesign 2): --library-db is the ONE scratch copy per DLTester process (DLT.T3s5b.Common
/// TT3s5bLib.Path); a missing library is FATAL as in the runner. Fixture texts: fx\bn-*.txt. Category t5as5.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX / FireDAC are not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.T2c4.Common;

type
  /// <summary>run_bare_namespace_unit_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as5')]
  TDLT5as5BareNamespaceUnitBindTest = class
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
    procedure BareNamespaceCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Json,
  DLT.WorkDir,
  DLT.T3s5b.Common,
  DLT.T5as5.Common;

const
  VCL_NS = 'System;Xml;Data;Vcl;Vcl.Imaging;Winapi;$(DCC_Namespace)';

type
  TBn = class
  strict private
    FWork: string;
    FCwd: string;
    FUnit: string;
  public
    constructor Create(const pWork: string);
    function Build(const pName, pNs: string): string;
    function ExtAt(const pDb, pMarker, pName: string): TDLSqlResult;
    procedure WriteDproj(const pDir, pNs: string);
    property Cwd: string read FCwd;
  end;

constructor TBn.Create(const pWork: string);
begin
  inherited Create;
  FWork:= pWork;
  FCwd:= TPath.Combine(pWork, 'cwd');
  TDirectory.CreateDirectory(FCwd);
  FUnit:= T5S5.FxText('bn-uF.pas.txt');
end;

procedure TBn.WriteDproj(const pDir, pNs: string);  // dl:ok method-could-be-static@449c -- REVIEWED 2026-12-07 DTEST5A: helper of the per-run harness object; kept beside the state it is used with
begin
  T5S5.Put(TPath.Combine(pDir, 'App.dproj'), T5S5.FxText('bn-App.dproj.txt').Replace('__NS__',
    (if pNs <> '' then '<DCC_Namespace>' + pNs + '</DCC_Namespace>' else '')));
end;

function TBn.Build(const pName, pNs: string): string;
begin
  var D: string:= TPath.Combine(FWork, pName);
  TDirectory.CreateDirectory(D);
  T5S5.Put(TPath.Combine(D, 'uF.pas'), FUnit);
  T5S5.PutFx('bn-App.dpr.txt', TPath.Combine(D, 'App.dpr'));
  WriteDproj(D, pNs);
  Result:= TPath.Combine(D, 'App.sqlite');
  T5S5.Eng(['index', '--project', TPath.Combine(D, 'App.dproj'), '--db', Result, '--library-db', TT3s5bLib.Path], FCwd);
end;

function TBn.ExtAt(const pDb, pMarker, pName: string): TDLSqlResult;
begin
  Result:= T5S5.Sql(pDb, 'SELECT r.kind, r.external_target AS ext FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.kind IN (''call'', ''member-access'') AND r.name_text = ''' + pName + ''' AND r.start_line = ' +
    IntToStr(T5S5.MarkerLine(FUnit, pMarker)) + ' AND f.path LIKE ''%\uF.pas''', FCwd);
end;

function Show(const pR: TDLSqlResult): string;
begin
  Result:= 'rows=' + IntToStr(pR.RowCount);
  for var I: Integer:= 0 to pR.RowCount - 1 do
    Result:= Result + ' [' + pR.Cell(I, 'kind') + ' ext=' + pR.Cell(I, 'ext') + ']';
end;

function AllExt(const pR: TDLSqlResult; const pExt: string): Boolean;
begin
  Result:= pR.RowCount >= 1;
  for var I: Integer:= 0 to pR.RowCount - 1 do
    if not SameText(pR.Cell(I, 'ext'), pExt) then
      Result:= False;
end;

function NoExt(const pR: TDLSqlResult): Boolean;
begin
  Result:= pR.RowCount >= 1;
  for var I: Integer:= 0 to pR.RowCount - 1 do
    if pR.Cell(I, 'ext') <> '' then
      Result:= False;
end;

procedure TDLT5as5BareNamespaceUnitBindTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if not TT3s5bLib.Available then
    Exit;
  var Work: string:= TDLWorkDir.New('t5as5barens');
  var B: TBn:= TBn.Create(Work);
  try
    var Vcl: string:= B.Build('vcl', VCL_NS);
    FRec.Add('V the VCL fixture index was built', TFile.Exists(Vcl), Vcl);
    var R: TDLSqlResult:= B.ExtAt(Vcl, 'Q1', 'Add');
    FRec.Add('Q1  S.Add (uses Classes, one candidate): System.Classes.TStringList.Add (positive control)', AllExt(R, 'System.Classes.TStringList.Add'), Show(R));
    R:= B.ExtAt(Vcl, 'F1', 'Show');
    FRec.Add('F1  F.Show (uses Forms, namespace Vcl): Vcl.Forms.TCustomForm.Show', AllExt(R, 'Vcl.Forms.TCustomForm.Show'), Show(R));
    R:= B.ExtAt(Vcl, 'F2', 'ProcessMessages');
    FRec.Add('F2  Application.ProcessMessages: Vcl.Forms.TApplication.ProcessMessages', AllExt(R, 'Vcl.Forms.TApplication.ProcessMessages'), Show(R));
    var Vd: string:= TPath.GetDirectoryName(Vcl);
    B.WriteDproj(Vd, '');
    T5S5.Eng(['index', '--project', TPath.Combine(Vd, 'App.dproj'), '--db', Vcl, '--resolve-only', '--library-db', TT3s5bLib.Path], B.Cwd);
    R:= B.ExtAt(Vcl, 'F1', 'Show');
    FRec.Add('S1  .dproj namespaces removed after the index, --resolve-only: F.Show still Vcl.Forms (stored DCC_Namespace fact)', AllExt(R, 'Vcl.Forms.TCustomForm.Show'), Show(R));
    var None: string:= B.Build('none', '');
    R:= B.ExtAt(None, 'F1', 'Show');
    FRec.Add('N1  no DCC_Namespace: F.Show stays unbound (negative control -- the tie is real)', NoExt(R), Show(R));
  finally
    B.Free;
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT5as5BareNamespaceUnitBindTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as5BareNamespaceUnitBindTest.BareNamespaceCheck(const pId: string);
begin
  if not TT3s5bLib.Available then
    Assert.Fail('FATAL: library not found: ' + TT3s5bLib.Source + ' (the runner exits 2)');
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('BareNamespaceCheck', [
    'V the VCL fixture index was built',
    'Q1  S.Add (uses Classes, one candidate): System.Classes.TStringList.Add (positive control)',
    'F1  F.Show (uses Forms, namespace Vcl): Vcl.Forms.TCustomForm.Show',
    'F2  Application.ProcessMessages: Vcl.Forms.TApplication.ProcessMessages',
    'S1  .dproj namespaces removed after the index, --resolve-only: F.Show still Vcl.Forms (stored DCC_Namespace fact)',
    'N1  no DCC_Namespace: F.Show stays unbound (negative control -- the tie is real)']);
  TDUnitX.RegisterTestFixture(TDLT5as5BareNamespaceUnitBindTest);

end.
