unit DLT.V316fieldrepo.RuntimeSources;

/// <summary>2.16: repo runtime-sources: the data sources a program connects in code, and whose dataset each one gets.</summary>
/// <remarks>Spec: docs\wiki\repo-runtime-sources.md. Category v316fieldrepo.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.Engine;

type
  /// <summary>One project with a form, a view model and a data module.</summary>
  [TestFixture]
  [Category('v316fieldrepo')]
  TDLV316RuntimeSourcesTest = class
  strict private
    FDir: string;
    function Report(const pMore: TArray<string>; pExitCode: Integer = 0): string;
    procedure Index;
  public
    /// <summary>Writes the project and makes its index.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>S1: every kind of right side is told by its own words; a persistent field that is made in code is not listed.</summary>
    /// <param name="pText">A line of the report, without the folder.</param>
    [Test]
    [TestCase('view model', 'dsrOne.DataSet := FModel.OrdersMT  [view model TOrdersModel]')]
    [TestCase('two lines', 'dsrTwo.DataSet := FModel. LinesMT  [view model TOrdersModel]')]
    [TestCase('interface', 'dsrModule.DataSet := FView.NotesMT  [view model IOrdersView]')]
    [TestCase('data module', 'dsrModule.DataSet := dmMain.qryMain  [of TdmMain]')]
    [TestCase('own', 'dsrOwn.DataSet := mtOwn  [its own]')]
    [TestCase('parameter', 'dsrOwn.DataSet := pAny  [a parameter or local variable]')]
    [TestCase('nil', 'dsrOne.DataSet := nil  [taken away]')]
    [TestCase('call', 'dsrOne.DataSet := FModel.Find(''one {1}'')  [not clear]')]
    procedure S1_Kinds(const pText: string);
    /// <summary>S2: the counts, the data source nobody connects; the one the form designer connects is not listed.</summary>
    [Test] procedure S2_CountsAndOpen;
    /// <summary>S3: the JSON has the same.</summary>
    [Test] procedure S3_Json;
    /// <summary>S4: a unit that changed since: the place is not clear, with the reason, and no wrong right side.</summary>
    [Test] procedure S4_ChangedSince;
    /// <summary>S5: no index is exit 2; no byte of the project is written.</summary>
    [Test] procedure S5_NoIndexAndNoWrite;
    /// <summary>S6 (2.17): letters outside ASCII before the place and in its names, in each code a unit can have: line, names and owner are right.</summary>
    /// <param name="pCode">utf8 = with BOM, utf8-plain = without, ansi = Windows-1252.</param>
    [Test]
    [TestCase('UTF-8 with BOM', 'utf8')]
    [TestCase('UTF-8 without BOM', 'utf8-plain')]
    [TestCase('ANSI', 'ansi')]
    procedure S6_LettersOutsideAscii(const pCode: string);
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, DLT.WorkDir;

const
  EXIT_USAGE = 2;
  DB = 'app.sqlite';
  PLACES = 8;
  FORM_DFM = 'object frmOrders: TfrmOrders'#10'  object dsrOne: TDataSource'#10'  end'#10'  object dsrTwo: TDataSource'#10'  end'#10 +
    '  object dsrModule: TDataSource'#10'  end'#10'  object dsrOwn: TDataSource'#10'  end'#10'  object dsrNever: TDataSource'#10'  end'#10 +
    '  object dsrForm: TDataSource'#10'    DataSet = mtOwn'#10'  end'#10'  object mtOwn: TFDMemTable'#10'  end'#10'end'#10;
  FORM_PAS = 'unit uOrders;'#10'interface'#10'uses System.Classes, Data.DB, Vcl.Forms, FireDAC.Comp.Client, uOrdersModel;'#10'type'#10'  TfrmOrders = class(TForm)'#10 +
    '    dsrOne: TDataSource;'#10'    dsrTwo: TDataSource;'#10'    dsrModule: TDataSource;'#10'    dsrOwn: TDataSource;'#10'    dsrNever: TDataSource;'#10 +
    '    dsrForm: TDataSource;'#10'    mtOwn: TFDMemTable;'#10'  private'#10'    FModel: TOrdersModel;'#10'    FView: IOrdersView;'#10'    procedure Connect(pAny: TFDMemTable);'#10'  end;'#10 +
    'implementation'#10'{$R *.dfm}'#10'uses uMain;'#10'procedure TfrmOrders.Connect(pAny: TFDMemTable);'#10'var F: TStringField; R: TORDER_ROW;'#10'begin'#10 +
    '  dsrOne.DataSet := FModel.OrdersMT; // := not this'#10'  dsrTwo .DataSet := FModel.'#10'    LinesMT;'#10'  dsrModule.DataSet := dmMain.qryMain;'#10 +
    '  dsrModule.DataSet := FView.NotesMT;'#10'  dsrOwn.DataSet := mtOwn;'#10'  F := TStringField.Create(nil);'#10'  F.DataSet := mtOwn;'#10'  R.DATASOURCE := 5;'#10'  dsrOwn.DataSet := pAny;'#10 +
    '  if pAny = nil then dsrOne.DataSet := nil else dsrOne.DataSet := FModel{ not nil }.Find(''one {1}'');'#10'end;'#10'end.'#10;
  MODEL_PAS = 'unit uOrdersModel;'#10'interface'#10'uses Data.DB, FireDAC.Comp.Client;'#10'type'#10'  TORDER_ROW = class'#10'    DATASOURCE: Integer;'#10'  end;'#10'  IOrdersView = interface'#10'    function GetNotes: TFDMemTable;'#10 +
    '    property NotesMT: TFDMemTable read GetNotes;'#10'  end;'#10'  TOrdersModel = class'#10'  private'#10 +
    '    FOrders: TFDMemTable;'#10'    FLines: TFDMemTable;'#10'  public'#10'    function Find(const pId: string): TFDMemTable;'#10 +
    '    property OrdersMT: TFDMemTable read FOrders;'#10'    property LinesMT: TFDMemTable read FLines;'#10'  end;'#10'implementation'#10 +
    'function TOrdersModel.Find(const pId: string): TFDMemTable;'#10'begin'#10'  Result := FOrders;'#10'end;'#10'end.'#10;
  MAIN_PAS = 'unit uMain;'#10'interface'#10'uses System.Classes, FireDAC.Comp.Client;'#10'type'#10'  TdmMain = class(TDataModule)'#10'    qryMain: TFDQuery;'#10'  end;'#10 +
    'var dmMain: TdmMain;'#10'implementation'#10'{$R *.dfm}'#10'end.'#10;
  MAIN_DFM = 'object dmMain: TdmMain'#10'  object qryMain: TFDQuery'#10'  end'#10'end'#10;
  APP_DPR = 'program App;'#10'uses uOrders in ''uOrders.pas'' {frmOrders}, uOrdersModel in ''uOrdersModel.pas'', uMain in ''uMain.pas'' {dmMain: TDataModule};'#10'begin'#10'end.'#10;

procedure TDLV316RuntimeSourcesTest.Setup;
begin
  FDir := TDLWorkDir.New('v316rtsrc');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FDir, 'uOrders.dfm'), FORM_DFM);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FDir, 'uOrders.pas'), FORM_PAS);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FDir, 'uOrdersModel.pas'), MODEL_PAS);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FDir, 'uMain.pas'), MAIN_PAS);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FDir, 'uMain.dfm'), MAIN_DFM);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FDir, 'App.dpr'), APP_DPR);
  Index;
end;

procedure TDLV316RuntimeSourcesTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV316RuntimeSourcesTest.Index;
var
  VR: TDLRunResult;
begin
  VR := TDLEngine.Run(['index', '--project', TPath.Combine(FDir, 'App.dpr'), '--db', TPath.Combine(FDir, DB), '--library-db', 'none'], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
end;

function TDLV316RuntimeSourcesTest.Report(const pMore: TArray<string>; pExitCode: Integer): string;
var
  VR: TDLRunResult;
begin
  VR := TDLEngine.Run(TArray<string>.Create('repo', 'runtime-sources', '--db', TPath.Combine(FDir, DB)) + pMore, FDir);
  Assert.AreEqual<Integer>(pExitCode, VR.ExitCode, VR.Both);
  Result := VR.StdOut;
end;

procedure TDLV316RuntimeSourcesTest.S1_Kinds(const pText: string);
var
  VOut: string;
begin
  VOut := Report([]);
  Assert.Contains(VOut, pText);
  Assert.DoesNotContain(VOut, ': F.DataSet');
  Assert.DoesNotContain(VOut, 'R.DATASOURCE', 'a column of a table');
end;

procedure TDLV316RuntimeSourcesTest.S2_CountsAndOpen;
var
  VOut: string;
begin
  VOut := Report([]);
  Assert.Contains(VOut, IntToStr(PLACES) + ' places connect');
  Assert.Contains(VOut, '  3 from view models');
  Assert.Contains(VOut, 'dsrNever of TfrmOrders gets no dataset');
  Assert.Contains(VOut, '1 data sources without a dataset');
  Assert.DoesNotContain(VOut, 'dsrForm');
end;

procedure TDLV316RuntimeSourcesTest.S3_Json;
var
  VRoot: TJSONObject;
begin
  VRoot := TJSONObject.ParseJSONValue(Report(['--json'])) as TJSONObject;
  try
    Assert.IsNotNull(VRoot);
    Assert.AreEqual<Integer>(PLACES, VRoot.GetValue<TJSONArray>('places').Count);
    Assert.AreEqual<Integer>(3, VRoot.GetValue<Integer>('counts.view-model'));
    Assert.AreEqual('TOrdersModel', VRoot.GetValue<string>('places[0].owner'));
    Assert.AreEqual('dsrNever', VRoot.GetValue<string>('open[0].component'));
  finally
    VRoot.Free;
  end;
end;

procedure TDLV316RuntimeSourcesTest.S4_ChangedSince;
var
  VOut: string;
begin
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FDir, 'uOrders.pas'), '// one more line'#10 + FORM_PAS);
  VOut := Report([]);
  Assert.Contains(VOut, 'dsrOne.DataSet := ?  [not clear: the unit is not as the index knows it, index it again]');
  Index;
  Assert.Contains(Report([]), 'dsrOne.DataSet := FModel.OrdersMT  [view model TOrdersModel]');
end;

procedure TDLV316RuntimeSourcesTest.S5_NoIndexAndNoWrite;
var
  VR: TDLRunResult;
  VBefore: string;
begin
  VR := TDLEngine.Run(['repo', 'runtime-sources', '--db', TPath.Combine(FDir, 'none.sqlite')], FDir);
  Assert.AreEqual<Integer>(EXIT_USAGE, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'no project index');
  VBefore := TFile.ReadAllText(TPath.Combine(FDir, 'uOrders.pas')) + TFile.ReadAllText(TPath.Combine(FDir, 'uOrders.dfm'));
  Report([]);
  Assert.AreEqual(VBefore, TFile.ReadAllText(TPath.Combine(FDir, 'uOrders.pas')) + TFile.ReadAllText(TPath.Combine(FDir, 'uOrders.dfm')));
end;

procedure TDLV316RuntimeSourcesTest.S6_LettersOutsideAscii(const pCode: string);
const
  SIZE = 'Gr'#$F6#$DF'e';
  ANSI_PAGE = 1252;
  PLACE_LINE = 23;
  MODEL = '{ '#$C4'nderung der '#$DC'bersicht }'#10'unit uOrdersModel;'#10'interface'#10'uses FireDAC.Comp.Client;'#10'type'#10'  T'#$C4'nderung = class'#10'  public'#10 +
    '    '#$DC'bersicht: TFDMemTable;'#10'  end;'#10'implementation'#10'end.'#10;
  FORM = '{ '#$C4#$D6#$DC' '#$E4#$F6#$FC' }'#10'unit uOrders;'#10'interface'#10'uses System.Classes, Data.DB, Vcl.Forms, FireDAC.Comp.Client, uOrdersModel;'#10'type'#10 +
    '  TfrmOrders = class(TForm)'#10'    dsr' + SIZE + ': TDataSource;'#10'  private'#10'    F' + SIZE + ': T'#$C4'nderung;'#10'    procedure Connect;'#10'  end;'#10 +
    'implementation'#10'{$R *.dfm}'#10'// '#$E4#$F6#$FC#$DF#10'procedure TfrmOrders.Connect;'#10'const'#10'  TEXT = '''#$E4#$F6#$FC''';'#10 +
    'begin'#10'  if TEXT = '''' then'#10'    Exit;'#10'  { '#$E4#$F6#$FC#10'    '#$DF' }'#10'  { '#$E4#$F6#$FC' } dsr' + SIZE + '.DataSet := { '#$DF' } F' + SIZE + '.'#$DC'bersicht;'#10'end;'#10'end.'#10;
var
  VCode: TEncoding;
  VRoot: TJSONObject;

  procedure Put(const pFile, pText: string);
  begin
    TFile.WriteAllBytes(TPath.Combine(FDir, pFile), (if pCode = 'utf8' then VCode.GetPreamble else nil) + VCode.GetBytes(pText.Replace(#10, #13#10)));
  end;

begin
  VCode := if pCode = 'ansi' then TEncoding.GetEncoding(ANSI_PAGE) else TEncoding.UTF8;
  try
    Put('uOrdersModel.pas', MODEL);
    Put('uOrders.pas', FORM);
  finally
    if pCode = 'ansi' then
      VCode.Free;
  end;
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FDir, 'uOrders.dfm'), 'object frmOrders: TfrmOrders'#10'end'#10);
  Index;
  VRoot := TJSONObject.ParseJSONValue(Report(['--json'])) as TJSONObject;
  try
    Assert.IsNotNull(VRoot);
    Assert.AreEqual<Integer>(1, VRoot.GetValue<TJSONArray>('places').Count);
    Assert.AreEqual('dsr' + SIZE, VRoot.GetValue<string>('places[0].component'));
    Assert.AreEqual('F' + SIZE + '.'#$DC'bersicht', VRoot.GetValue<string>('places[0].value'));
    Assert.AreEqual('T'#$C4'nderung', VRoot.GetValue<string>('places[0].owner'));
    Assert.AreEqual<Integer>(PLACE_LINE, VRoot.GetValue<Integer>('places[0].line'));
  finally
    VRoot.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV316RuntimeSourcesTest);

end.
