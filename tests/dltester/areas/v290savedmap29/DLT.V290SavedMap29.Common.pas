unit DLT.V290SavedMap29.Common;

/// <summary>The fixture project of the `codemap` tests and short calls of the verb.</summary>

interface

uses
  DLT.T2c4.Common;

type
  /// <summary>Two units and a form, indexed; the maps go beside the index.</summary>
  TCodeMapFx = class
  strict private
    FFx: TC4Fx;
    FDb: string;
  public
    /// <summary>Writes and indexes the project.</summary>
    /// <param name="pTag">Readable tag of the scratch folder.</param>
    constructor Create(const pTag: string);
    /// <summary>Drops the scratch folder.</summary>
    destructor Destroy; override;
    /// <summary>The scratch folder and its helpers.</summary>
    property Fx: TC4Fx read FFx;
    /// <summary>The index.</summary>
    property Db: string read FDb;
    /// <summary>Indexes the project again; a failure is an assertion.</summary>
    procedure Reindex;
    /// <summary>Runs `codemap ARGS --db DB`.</summary>
    /// <param name="pArgs">The words after the verb.</param>
    /// <returns>Exit code and output (stdout and stderr).</returns>
    function Map(const pArgs: array of string): TC4Res;
    /// <summary>The same; an exit code other than 0 is an assertion.</summary>
    /// <param name="pArgs">The words after the verb.</param>
    /// <returns>stdout only.</returns>
    function Done(const pArgs: array of string): string;
    /// <summary>The nodes of a map from `show --json`: 'name' joined by '|'.</summary>
    /// <param name="pMap">The map.</param>
    /// <returns>The names in the order of the document.</returns>
    function Nodes(const pMap: string): string;
    /// <summary>The links of a map from `show --json`: 'from relation to' with short names, joined by '|'.</summary>
    /// <param name="pMap">The map.</param>
    /// <returns>The links in the order of the document.</returns>
    function Links(const pMap: string): string;
    /// <summary>The names `related --json` finds, joined by '|'.</summary>
    /// <param name="pMap">The map.</param>
    /// <param name="pName">The symbol.</param>
    /// <param name="pKind">The --kind.</param>
    /// <returns>The names in the order of the document.</returns>
    function Related(const pMap, pName, pKind: string): string;
    /// <summary>The text of a map file.</summary>
    /// <param name="pMap">The map.</param>
    /// <returns>The text.</returns>
    function MapFile(const pMap: string): string;
  end;

const
  /// <summary>Relative path of the unit with TOrder.</summary>
  ORDERS_UNIT = 'src\UOrders.pas';
  /// <summary>Its text.</summary>
  ORDERS_TEXT =
    'unit UOrders;'#10'interface'#10'uses'#10'  UBase, System.SysUtils;'#10'type'#10 +
    '  TOrder = class(TBaseItem)'#10'  private'#10'    FTotal: Integer;'#10'    FStore: TStore;'#10'  public'#10 +
    '    procedure Save;'#10'    procedure Add(pCount: Integer); overload;'#10'    procedure Add(const pName: string); overload;'#10 +
    '  end;'#10'procedure RunAll;'#10'implementation'#10 +
    'procedure TOrder.Save;'#10'begin'#10'  FTotal:= 1;'#10'  FStore.Put(FTotal);'#10'end;'#10 +
    'procedure TOrder.Add(pCount: Integer);'#10'begin'#10'  Save;'#10'  Save;'#10'end;'#10 +
    'procedure TOrder.Add(const pName: string);'#10'begin'#10'  Add(Length(pName));'#10'end;'#10 +
    'procedure RunAll;'#10'var'#10'  O: TOrder;'#10'begin'#10'  O:= TOrder.Create;'#10'  O.Add(1);'#10'end;'#10'end.'#10;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DUnitX.TestFramework;

const
  BASE_TEXT =
    'unit UBase;'#10'interface'#10'type'#10'  TRoot = class'#10'  end;'#10'  TBaseItem = class(TRoot)'#10'  end;'#10 +
    '  TList2 = class'#10'  end;'#10'  TList2<T> = class'#10'    procedure Push(const pItem: T);'#10'  end;'#10 +
    '  TStore = class'#10'    procedure Put(pValue: Integer);'#10'    function Twin: TStore;'#10'  end;'#10'implementation'#10 +
    'procedure TList2<T>.Push(const pItem: T);'#10'begin'#10'end;'#10 +
    'procedure TStore.Put(pValue: Integer);'#10'begin'#10'end;'#10'function TStore.Twin: TStore;'#10'begin'#10'  Result:= Self;'#10'end;'#10'end.'#10;
  MAIN_TEXT =
    'unit UMain;'#10'interface'#10'uses'#10'  Vcl.Forms, Vcl.StdCtrls, UOrders;'#10'type'#10'  TMainForm = class(TForm)'#10 +
    '    BtnGo: TButton;'#10'    procedure BtnGoClick(Sender: TObject);'#10'  end;'#10'implementation'#10'{$R *.dfm}'#10 +
    'procedure TMainForm.BtnGoClick(Sender: TObject);'#10'begin'#10'  RunAll;'#10'end;'#10'end.'#10;
  MAIN_DFM = 'object MainForm: TMainForm'#10'  object BtnGo: TButton'#10'    OnClick = BtnGoClick'#10'  end'#10'end'#10;

constructor TCodeMapFx.Create(const pTag: string);
begin
  inherited Create;
  FFx:= TC4Fx.Create(pTag);
  FFx.Put('src\UBase.pas', BASE_TEXT);
  FFx.Put(ORDERS_UNIT, ORDERS_TEXT);
  FFx.Put('src\UMain.pas', MAIN_TEXT);
  FFx.Put('src\UMain.dfm', MAIN_DFM);
  FDb:= FFx.P('src\_D-RAG\p.sqlite');
  TDirectory.CreateDirectory(FFx.P('src\_D-RAG'));
  Reindex;
end;

destructor TCodeMapFx.Destroy;
begin
  FFx.Free;
  inherited Destroy;
end;

procedure TCodeMapFx.Reindex;
begin
  var Ran: TC4Res:= FFx.Index(FFx.P('src'), FDb);
  Assert.AreEqual(0, Ran.Code, Ran.Out);
end;

function TCodeMapFx.Map(const pArgs: array of string): TC4Res;
begin
  var Args: TArray<string>:= ['codemap'];
  for var Arg: string in pArgs do Args:= Args + [Arg];
  Result:= FFx.Run(Args + ['--db', FDb]);
end;

function TCodeMapFx.Done(const pArgs: array of string): string;
begin
  FFx.OutOnly:= True;
  try
    var Ran: TC4Res:= Map(pArgs);
    Assert.AreEqual(0, Ran.Code, 'codemap ' + pArgs[0] + ': ' + Ran.Out);
    Result:= Ran.Out;
  finally
    FFx.OutOnly:= False;
  end;
end;

function Short(const pName: string): string;
begin
  Result:= pName.Replace('UOrders.', '').Replace('UBase.', '').Replace('UMain.', '');
end;

{ pField of each item of the list pList, by pOne }
function ListOf(const pJson, pList: string; const pOne: TFunc<TJSONValue, string>): string;
begin
  Result:= '';
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsNotNull(Doc, 'no JSON: ' + pJson);
    for var Item: TJSONValue in Doc.GetValue<TJSONArray>(pList) do Result:= Result + (if Result = '' then '' else '|') + pOne(Item);
  finally
    Doc.Free;
  end;
end;

function NameOf(pItem: TJSONValue): string;
begin
  Result:= pItem.GetValue<string>('name');
end;

function TCodeMapFx.Nodes(const pMap: string): string;
begin
  Result:= ListOf(Done(['show', pMap, '--json']), 'nodes', NameOf);
end;

function TCodeMapFx.Links(const pMap: string): string;
begin
  Result:= ListOf(Done(['show', pMap, '--json']), 'links',
    function(pItem: TJSONValue): string
    begin
      Result:= Format('%s %s %s', [Short(pItem.GetValue<string>('from')), pItem.GetValue<string>('relation'), Short(pItem.GetValue<string>('to'))]);
    end);
end;

function TCodeMapFx.Related(const pMap, pName, pKind: string): string;
begin
  Result:= ListOf(Done(['related', pMap, pName, '--kind', pKind, '--json']), 'found', NameOf);
end;

function TCodeMapFx.MapFile(const pMap: string): string;
begin
  Result:= TFile.ReadAllText(FFx.P('src\_D-RAG\maps\' + pMap + '.dlmap.json'), TEncoding.UTF8);
end;

end.