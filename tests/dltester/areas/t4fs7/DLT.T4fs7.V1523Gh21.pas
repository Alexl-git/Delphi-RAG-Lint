unit DLT.T4fs7.V1523Gh21;

/// <summary>Twin of run_v1523_GH21.ps1: GitHub #21: `wiring --qname <Unit.TForm>` and the MCP get_wiring list the DFM event bindings of the form, its descendants and DFMs whose root class is unknown, but NOT those of an unrelated form that binds the same handler name (OnShow = FormShow); MCP answers equal the CLI sets.</summary>
/// <remarks>Same 7 checks as the runner (1:1). One scratch fixture DB (TFormA, TFormB unrelated, TFormA2 = class(TFormA), Orphan.dfm with an unknown root); spawned CLI calls and one spawned `serve` session with its stdin read from a file. Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_GH21.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7V1523Gh21Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V1523Gh21Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Classes,
  DLT.T4fs1.Common,
  DLT.T4fs7.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

/// <summary>The sorted distinct DFM base names of the event_handlers of a wiring JSON answer.</summary>
function DfmSet(const pJson: string): string;
begin
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pJson.Trim);
  try
    if J = nil then
      Exit('unparsed: ' + pJson);
    var L: TStringList:= TStringList.Create;
    try
      L.Sorted:= True;
      L.Duplicates:= dupIgnore;
      for var H: TJSONValue in TT4s1.Arr(J, 'event_handlers') do
        L.Add(TPath.GetFileNameWithoutExtension(TT4s1.Str(H, 'file')));
      L.Delimiter:= ',';
      L.StrictDelimiter:= True;
      Result:= L.DelimitedText;
    finally
      L.Free;
    end;
  finally
    J.Free;
  end;
end;

function FormPas(const pX: string): string;
begin
  Result:= 'unit Form' + pX + ';'#10'interface'#10'uses Forms;'#10'type'#10'  TForm' + pX + ' = class(TForm)'#10'    procedure FormShow(Sender: TObject);'#10'  end;'#10 +
    'implementation'#10'{$R *.dfm}'#10'procedure TForm' + pX + '.FormShow(Sender: TObject); begin end;'#10'end.'#10;
end;

function FormDfm(const pX: string): string;
begin
  Result:= 'object Form' + pX + ': TForm' + pX + #10'  Left = 0'#10'  Top = 0'#10'  Caption = ''Form' + pX + ''''#10'  OnShow = FormShow'#10'end'#10;
end;

procedure TDLT4fs7V1523Gh21Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7-gh21');
  try
    for var X: string in ['A', 'B'] do
    begin
      Fx.Put('fx\Form' + X + '.pas', FormPas(X));
      Fx.Put('fx\Form' + X + '.dfm', FormDfm(X));
    end;
    Fx.Put('fx\FormA2.pas', 'unit FormA2;'#10'interface'#10'uses Forms, FormA;'#10'type'#10'  TFormA2 = class(TFormA)'#10'  end;'#10'implementation'#10'{$R *.dfm}'#10'end.'#10);
    Fx.Put('fx\FormA2.dfm', 'inherited FormA2: TFormA2'#10'  Caption = ''FormA2'''#10'  OnShow = FormShow'#10'end'#10);
    Fx.Put('fx\Orphan.dfm', 'object Orphan: TOrphanForm'#10'  Caption = ''Orphan'''#10'  OnShow = FormShow'#10'end'#10);
    var Ix: Integer:= TT4s1.Idx(Fx, Fx.P('fx'), '');
    FRec.Add('fixture indexed', (Ix = 0) and TFile.Exists(Fx.Db), 'exit ' + IntToStr(Ix));
    var Sa: string:= DfmSet(TT3.Go(Fx, ['wiring', '--qname', 'FormA.TFormA', '--format', 'json', '--db', TT4fDb.Guard(Fx.Db)]).StdOut);
    FRec.Add('CLI wiring TFormA: FormA, FormA2 (descendant), Orphan (unknown root) kept', Sa = 'FormA,FormA2,Orphan', Sa);
    FRec.Add('CLI wiring TFormA: FormB.dfm NOT listed', not Sa.Contains('FormB'), Sa);
    var Sb: string:= DfmSet(TT3.Go(Fx, ['wiring', '--qname', 'FormB.TFormB', '--format', 'json', '--db', TT4fDb.Guard(Fx.Db)]).StdOut);
    FRec.Add('CLI wiring TFormB: FormB and Orphan only (no FormA / FormA2)', Sb = 'FormB,Orphan', Sb);
    var Ta: string:= TT3.Go(Fx, ['wiring', '--qname', 'FormA.TFormA', '--db', TT4fDb.Guard(Fx.Db)]).Both;
    FRec.Add('CLI wiring TFormA text: no FormB.dfm line', not Ta.Contains('FormB.dfm') and Ta.Contains('FormA.dfm'), Ta);
    var R: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, Fx.Work, Fx.Db, [TT4s7.InitLineId(0), TT4s7.CallLine(1, 'get_wiring', '{"qname":"FormA.TFormA"}'),
      TT4s7.CallLine(2, 'get_wiring', '{"qname":"FormB.TFormB"}')], []);
    try
      var Ma: string:= DfmSet(TT4s7.ToolText(R, 1));
      var Mb: string:= DfmSet(TT4s7.ToolText(R, 2));
      FRec.Add('MCP get_wiring TFormA = CLI set', Ma = 'FormA,FormA2,Orphan', Ma);
      FRec.Add('MCP get_wiring TFormB = CLI set', Mb = 'FormB,Orphan', Mb);
    finally
      R.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs7V1523Gh21Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs7V1523Gh21Test.T1V1523Gh21Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V1523Gh21Check', ['fixture indexed',
    'CLI wiring TFormA: FormA, FormA2 (descendant), Orphan (unknown root) kept',
    'CLI wiring TFormA: FormB.dfm NOT listed',
    'CLI wiring TFormB: FormB and Orphan only (no FormA / FormA2)',
    'CLI wiring TFormA text: no FormB.dfm line',
    'MCP get_wiring TFormA = CLI set',
    'MCP get_wiring TFormB = CLI set']);
  TDUnitX.RegisterTestFixture(TDLT4fs7V1523Gh21Test);

end.