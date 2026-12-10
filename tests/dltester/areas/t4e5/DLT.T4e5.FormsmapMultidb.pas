unit DLT.T4e5.FormsmapMultidb;

/// <summary>Twin of run_formsmap_multidb.ps1: forms-csv over several --db: a form reachable only through a unit that lives in a second (common) DB is "no caller found" with the client DB alone and traced with both; the chain carries the Plan caption; --out footer names the algorithm version.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (one test per Check of the runner, ids in the runner's order). Fixture: client\ (ClientMulti.dpr/.dproj, 2 forms with .dfm, an interface unit) and common\uPlansMulti.pas, each indexed to its own scratch DB (`index <dir> --db`). Scratch is a TDLWorkDir folder; engine calls are spawned processes against the lane engine (DLTESTER_ENGINE_EXE), --db always on scratch. No compiler is started. Category t4e5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_formsmap_multidb.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e5')]
  TDLT4e5FormsmapMultidbTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pKey: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FormsmapMultidbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.T4e5.Common;

const
  KEYS: array[0..8] of string = (
  'I1',
  'I2',
  'I3',
  'F1',
  'F2',
  'F3',
  'F4',
  'F5',
  'F6');
  CHECKS: array[0..8] of string = (
  'client db indexed exits 0',
  'common db indexed exits 0',
  'dbs built',
  'client-only shows PlanEditMulti with no caller',
  'multi-db resolves PlanEditMulti chain',
  'chain carries Plan caption',
  'multi-db PlanEditMulti traced, not unresolved',
  'forms-csv (multi-db, --out) exits 0',
  'footer has forms-csv algorithm version');

function RowOf(const pText: string): string;
begin
  Result:= '';
  for var L: string in pText.Replace(#13, '').Split([#10]) do
    if L.Contains('"frmPlanEditMulti"') then
      Exit(L);
end;


/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e5FormsmapMultidbTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e5FormsmapMultidbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e5formsmap');
  try
    Fx.Put('client\uPlanIntfMulti.pas', TT5.L(['unit uPlanIntfMulti;', 'interface', 'type', '  IPlanMulti = interface', '    [''{9C1D2E30-5F4A-4B6C-8D2E-3F4A5B6C7D8E}'']', '    procedure EditForm;', '  end;', 'implementation', 'end.']));
    Fx.Put('client\uRootMulti.pas', TT5.L(['unit uRootMulti;', 'interface', 'uses Vcl.Forms, Vcl.StdCtrls, uPlanIntfMulti;', 'type', '  TfrmRootMulti = class(TForm)', '    btnPlan: TButton;',
      '    procedure btnPlanClick(Sender: TObject);', '  end;', 'var frmRootMulti: TfrmRootMulti;', 'implementation', 'uses uPlansMulti;', '{$R *.dfm}', 'procedure TfrmRootMulti.btnPlanClick(Sender: TObject);',
      'var', '  APlan: IPlanMulti;', 'begin', '  APlan := TDirectPlanMulti.Create;', '  APlan.EditForm;', 'end;', 'end.']));
    Fx.Put('client\uRootMulti.dfm', TT5.L(['object frmRootMulti: TfrmRootMulti', '  Left = 0', '  Top = 0', '  Caption = ''RootMulti''', '  ClientHeight = 200', '  ClientWidth = 300', '  object btnPlan: TButton',
      '    Left = 8', '    Top = 8', '    Width = 75', '    Height = 25', '    Caption = ''Plan''', '    OnClick = btnPlanClick', '  end', 'end']));
    Fx.Put('client\uPlanEditMulti.pas', TT5.L(['unit uPlanEditMulti;', 'interface', 'uses Vcl.Forms;', 'type', '  TfrmPlanEditMulti = class(TForm)', '  end;', 'implementation', '{$R *.dfm}', 'end.']));
    Fx.Put('client\uPlanEditMulti.dfm', TT5.L(['object frmPlanEditMulti: TfrmPlanEditMulti', '  Left = 0', '  Top = 0', '  Caption = ''PlanEditMulti''', '  ClientHeight = 150', '  ClientWidth = 250', 'end']));
    Fx.Put('client\ClientMulti.dpr', TT5.L(['program ClientMulti;', 'uses', '  Vcl.Forms,', '  uRootMulti in ''uRootMulti.pas'' {frmRootMulti},', '  uPlanIntfMulti in ''uPlanIntfMulti.pas'',',
      '  uPlanEditMulti in ''uPlanEditMulti.pas'' {frmPlanEditMulti};', '', 'begin', '  Application.Initialize;', '  Application.CreateForm(TfrmRootMulti, frmRootMulti);', '  Application.Run;', 'end.']));
    Fx.Put('client\ClientMulti.dproj', TT5.L(['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '  <PropertyGroup>', '    <MainSource>ClientMulti.dpr</MainSource>', '  </PropertyGroup>', '  <ItemGroup>',
      '    <DCCReference Include="uRootMulti.pas"><Form>frmRootMulti</Form><FormType>dfm</FormType></DCCReference>', '    <DCCReference Include="uPlanIntfMulti.pas"/>',
      '    <DCCReference Include="uPlanEditMulti.pas"><Form>frmPlanEditMulti</Form><FormType>dfm</FormType></DCCReference>', '  </ItemGroup>', '</Project>']));
    Fx.Put('common\uPlansMulti.pas', TT5.L(['unit uPlansMulti;', 'interface', 'uses uPlanIntfMulti;', 'type', '  TDirectPlanMulti = class(TInterfacedObject, IPlanMulti)', '    procedure EditForm;', '  end;', 'implementation',
      'uses uPlanEditMulti;', 'procedure TDirectPlanMulti.EditForm;', 'begin', '  TfrmPlanEditMulti.Create(nil).ShowModal;', 'end;', 'end.']));
    var ClientDb: string:= Fx.P('client.sqlite');
    var CommonDb: string:= Fx.P('common.sqlite');
    var Proj: string:= Fx.P('client\ClientMulti.dproj');
    Chk('I1', TT5.Code(Fx, ['index', Fx.P('client'), '--db', ClientDb]) = 0);
    Chk('I2', TT5.Code(Fx, ['index', Fx.P('common'), '--db', CommonDb]) = 0);
    Chk('I3', FileExists(ClientDb) and FileExists(CommonDb));
    var Only: string:= TT5.Both(Fx, ['forms-csv', '--project', Proj, '--db', ClientDb, '--root', 'TfrmRootMulti']);
    var OnlyRow: string:= RowOf(Only);
    Chk('F1', C4Rx(OnlyRow, '"unresolved"') and C4Rx(OnlyRow, 'no caller found'), Only);
    var Both: string:= TT5.Both(Fx, ['forms-csv', '--project', Proj, '--db', ClientDb, '--db', CommonDb, '--root', 'TfrmRootMulti']);
    Chk('F2', C4Rx(Both, 'PlanEditMulti'), Both);
    var Row: string:= RowOf(Both);
    Chk('F3', C4Rx(Row, '^\d+,"frmPlanEditMulti","uPlanEditMulti","Plan","Plan",'), Both);
    Chk('F4', C4Rx(Row, '"traced"'), Both);
    var OutFile: string:= Fx.P('out.csv');
    Chk('F5', TT5.Code(Fx, ['forms-csv', '--project', Proj, '--db', ClientDb, '--db', CommonDb, '--root', 'TfrmRootMulti', '--out', OutFile]) = 0);
    Chk('F6', FileExists(OutFile) and C4Rx(Fx.Text('out.csv'), 'forms-csv algorithm v'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e5FormsmapMultidbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e5FormsmapMultidbTest.T1FormsmapMultidbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: string in CHECKS do
    Result:= Result + [C];
end;

initialization
  TC4Registry.Add('T1FormsmapMultidbCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e5FormsmapMultidbTest);

end.
