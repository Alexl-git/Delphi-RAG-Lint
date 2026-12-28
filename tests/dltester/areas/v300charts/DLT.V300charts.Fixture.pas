unit DLT.V300charts.Fixture;

/// <summary>The project the chart checks of 2.10 ask about, and readers for the drawings.</summary>

interface

uses
  DLT.D2b4.Util;

type
  /// <summary>A box of a drawing in points: its name, its rectangle and its widest text.</summary>
  TDrawnBox = record
    /// <summary>The dot name of the node.</summary>
    Name: string;
    /// <summary>The rectangle.</summary>
    Left, Right, Top, Bottom: Double;
    /// <summary>The widest line of text that starts in the box, for Consolas (0.55 of the font size per letter).</summary>
    TextWidth: Double;
    /// <summary>Whether two boxes share an area.</summary>
    /// <param name="pOther">The other box.</param>
    /// <returns>True when they overlap by more than half a point.</returns>
    function Covers(const pOther: TDrawnBox): Boolean;
  end;

  /// <summary>One project, its index, the index of its script folder, and the questions to them.</summary>
  /// <remarks>Create in SetupFixture, Drop in TearDownFixture.</remarks>
  TChartFx = record
  strict private
    procedure PutData;
    procedure PutCounters;
    procedure PutContainer;
    procedure PutRing;
    procedure PutCrowd;
  public
    /// <summary>The project.</summary>
    Fx: TD4Fx;
    /// <summary>The index of the .sql files.</summary>
    SqlDb: string;
    /// <summary>Writes and indexes the project.</summary>
    /// <param name="pTag">Names the work folder.</param>
    /// <returns>The fixture.</returns>
    class function Make(const pTag: string): TChartFx; static;
    /// <summary>Deletes the work folder.</summary>
    procedure Drop;
    /// <summary>`ask pQuestion`; the check fails unless the exit code is 0.</summary>
    /// <param name="pQuestion">The question.</param>
    /// <param name="pTarget">The target.</param>
    /// <param name="pMore">More arguments.</param>
    /// <returns>What the engine printed.</returns>
    function Ask(const pQuestion, pTarget: string; const pMore: TArray<string> = nil): string;
    /// <summary>Any verb; the check fails unless the exit code is 0.</summary>
    /// <param name="pArgs">The arguments; --db is added.</param>
    /// <returns>What the engine printed on stdout.</returns>
    function Run(const pArgs: TArray<string>): string;
    /// <summary>A file of the answer of a question that was asked.</summary>
    /// <param name="pQuestion">The question.</param>
    /// <param name="pName">graph.dot or graph.svg.</param>
    /// <returns>The text, `&#45;` read as a minus; the check fails when there is none.</returns>
    /// <remarks>Of two answers to one question the newer one is read.</remarks>
    function FileOf(const pQuestion, pName: string): string;
    /// <summary>The boxes of the drawing of a question.</summary>
    /// <param name="pQuestion">The question.</param>
    /// <returns>Every node with a rectangle; dots and texts without a box are left out.</returns>
    function Boxes(const pQuestion: string): TArray<TDrawnBox>;
    /// <summary>The texts beside the arrows of the drawing of a question, one rectangle for each line.</summary>
    /// <param name="pQuestion">The question.</param>
    /// <returns>The rectangles; Name is the text.</returns>
    function ArrowTexts(const pQuestion: string): TArray<TDrawnBox>;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  System.NetEncoding,
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.WorkDir;

const
  CROWD = 24;            // units with the same place in main-sequence
  CONSOLAS = 0.55;       // width of a letter / font size
  TOUCH = 0.5;

function TDrawnBox.Covers(const pOther: TDrawnBox): Boolean;
begin
  Result:= (Min(Right, pOther.Right) - Max(Left, pOther.Left) > TOUCH) and (Min(Bottom, pOther.Bottom) - Max(Top, pOther.Top) > TOUCH);
end;

{ A data module whose form file holds the SQL, a form that shows one field, and an AfterPost handler. }
procedure TChartFx.PutData;
begin
  TD4.Put(Fx, 'uData.pas', ['unit uData;', 'interface', 'uses System.Classes, Data.DB, FireDAC.Comp.Client;', 'type',
    '  TdmShop = class(TDataModule)',
    '    qryOrders: TFDQuery;', '    dsrOrders: TDataSource;', '    qryOpen: TFDQuery;', '    dsrOpen: TDataSource;',
    '    procedure qryOrdersAfterPost(DataSet: TDataSet);',
    '    procedure qryOrdersAfterScroll(DataSet: TDataSet);',
    '  public', '    procedure CloseOrder;', '    procedure Quiet;', '  end;',
    'var', '  dmShop: TdmShop;', 'implementation', '{$R *.dfm}',
    'procedure TdmShop.CloseOrder;', 'begin', '  qryOrders.Edit;', '  qryOrders.Post;', 'end;',
    'procedure TdmShop.Quiet;', 'begin', '  if qryOrders.Active then Exit;', 'end;',
    'procedure TdmShop.qryOrdersAfterPost(DataSet: TDataSet);', 'begin', 'end;',
    'procedure TdmShop.qryOrdersAfterScroll(DataSet: TDataSet);', 'begin', 'end;', 'end.']);
  TD4.Put(Fx, 'uData.dfm', ['object dmShop: TdmShop',
    '  object qryOrders: TFDQuery', '    AfterPost = qryOrdersAfterPost', '    AfterScroll = qryOrdersAfterScroll',
    '    SQL.Strings = (', '      ''SELECT ID, STATUS FROM ORDERS'')', '  end',
    '  object dsrOrders: TDataSource', '    DataSet = qryOrders', '  end',
    '  object qryOpen: TFDQuery', '  end',
    '  object dsrOpen: TDataSource', '    DataSet = qryOpen', '  end', 'end']);
  TD4.Put(Fx, 'uShow.pas', ['unit uShow;', 'interface', 'uses System.Classes, Vcl.Forms, Vcl.DBCtrls, uData;', 'type',
    '  TfrmShow = class(TForm)', '    edtStatus: TDBEdit;', '    edtOpen: TDBEdit;', '  end;',
    'var', '  frmShow: TfrmShow;', 'implementation', '{$R *.dfm}', 'end.']);
  TD4.Put(Fx, 'uShow.dfm', ['object frmShow: TfrmShow',
    '  object edtStatus: TDBEdit', '    DataField = ''STATUS''', '    DataSource = dmShop.dsrOrders', '  end',
    '  object edtOpen: TDBEdit', '    DataField = ''STATUS''', '    DataSource = dmShop.dsrOpen', '  end', 'end']);
  var SqlDir: string:= TPath.Combine(Fx.Work, 'sql');
  TDirectory.CreateDirectory(SqlDir);
  TFile.WriteAllText(TPath.Combine(SqlDir, 'schema.sql'),
    'CREATE TABLE ORDERS (' + sLineBreak + '  ID INTEGER NOT NULL PRIMARY KEY,' + sLineBreak + '  STATUS VARCHAR(10)' + sLineBreak + ');' + sLineBreak, TEncoding.ASCII);
end;

{ Every way to change a field, one routine each, and two ways to only read it. }
procedure TChartFx.PutCounters;
begin
  TD4.Put(Fx, 'uCount.pas', ['unit uCount;', 'interface', 'type', '  TSmall = set of Byte;', '  TCounter = class', '  public',
    '    FTotal: Integer;', '    FSet: TSmall;', '    procedure ByAssign;', '    procedure ByInc;', '    procedure ByDec;', '    procedure ByVar;', '    procedure ByOut;',
    '    procedure ByInclude;', '    function OnlyReads: Integer;', '    procedure ByValue;', '  end;',
    'procedure TakeVar(var pValue: Integer);', 'procedure TakeOut(out pValue: Integer);', 'procedure TakeValue(pValue: Integer);',
    'implementation',
    'procedure TakeVar(var pValue: Integer);', 'begin', '  pValue:= 1;', 'end;',
    'procedure TakeOut(out pValue: Integer);', 'begin', '  pValue:= 1;', 'end;',
    'procedure TakeValue(pValue: Integer);', 'begin', 'end;',
    'procedure TCounter.ByAssign;', 'begin', '  FTotal:= 1;', 'end;',
    'procedure TCounter.ByInc;', 'begin', '  Inc(FTotal);', 'end;',
    'procedure TCounter.ByDec;', 'begin', '  Dec(FTotal, 2);', 'end;',
    'procedure TCounter.ByVar;', 'begin', '  TakeVar(FTotal);', 'end;',
    'procedure TCounter.ByOut;', 'begin', '  TakeOut(FTotal);', 'end;',
    'procedure TCounter.ByInclude;', 'begin', '  Include(FSet, 1);', 'end;',
    'function TCounter.OnlyReads: Integer;', 'begin', '  Result:= FTotal + Abs(FTotal);', 'end;',
    'procedure TCounter.ByValue;', 'begin', '  TakeValue(FTotal);', 'end;', 'end.']);
end;

{ The two ways to register a service, one class without a service, and a routine that calls one method nine times. }
procedure TChartFx.PutContainer;
begin
  TD4.Put(Fx, 'uReg.pas', ['unit uReg;', 'interface', 'type',
    '  IStore = interface', '    [''{6B0D5A7E-0C0E-4C62-8E0C-1B2B7A1F0001}'']', '    procedure Save(pNo: Integer);', '  end;',
    '  ILog = interface', '    [''{6B0D5A7E-0C0E-4C62-8E0C-1B2B7A1F0002}'']', '    procedure Write;', '  end;',
    '  TStore = class(TInterfacedObject, IStore)', '    procedure Save(pNo: Integer);', '  end;',
    '  TLog = class(TInterfacedObject, ILog)', '    procedure Write;', '  end;',
    '  TPlain = class', '  end;',
    'procedure RegisterAll;', 'procedure UseMuch(const pStore: IStore);', 'procedure UseOnce(const pStore: IStore);', 'implementation', 'uses Spring.Container;',
    'procedure TStore.Save(pNo: Integer);', 'begin', 'end;', 'procedure TLog.Write;', 'begin', 'end;',
    'procedure RegisterAll;', 'begin',
    '  GlobalContainer.RegisterType<IStore, TStore>.AsSingleton;',
    '  GlobalContainer.RegisterType<TLog>.Implements<ILog>;',
    '  GlobalContainer.RegisterType<TPlain>;', 'end;',
    'procedure UseMuch(const pStore: IStore);', 'begin',
    '  pStore.Save(1);', '  pStore.Save(2);', '  pStore.Save(3);', '  pStore.Save(4);', '  pStore.Save(5);', '  pStore.Save(6);', '  pStore.Save(7);',
    '  pStore.Save(8);', '  pStore.Save(9);', 'end;', 'procedure UseOnce(const pStore: IStore);', 'begin', '  pStore.Save(1);', 'end;', 'end.']);
end;

{ Two units that use each other, and three. }
procedure TChartFx.PutRing;
begin
  TD4.Put(Fx, 'uPairA.pas', ['unit uPairA;', 'interface', 'type', '  TPairA = class', '  end;', 'implementation', 'uses uPairB;',
    'var', '  GB: TPairB;', 'end.']);
  TD4.Put(Fx, 'uPairB.pas', ['unit uPairB;', 'interface', 'type', '  TPairB = class', '  end;', 'implementation', 'uses uPairA;',
    'var', '  GA: TPairA;', 'end.']);
  TD4.Put(Fx, 'uRingA.pas', ['unit uRingA;', 'interface', 'type', '  TRingA = class', '  end;', 'implementation', 'uses uRingB, uRingC;',
    'var', '  GB: TRingB;', '  GC: TRingC;', 'end.']);
  TD4.Put(Fx, 'uRingB.pas', ['unit uRingB;', 'interface', 'type', '  TRingB = class', '  end;', 'implementation', 'uses uRingA, uRingC;',
    'var', '  GA: TRingA;', '  GC: TRingC;', 'end.']);
  TD4.Put(Fx, 'uRingC.pas', ['unit uRingC;', 'interface', 'type', '  TRingC = class', '  end;', 'implementation', 'uses uRingA, uRingB;',
    'var', '  GA: TRingA;', '  GB: TRingB;', 'end.']);
end;

{ Units that only use uBase: all at one place of the main-sequence drawing. }
procedure TChartFx.PutCrowd;
begin
  TD4.Put(Fx, 'uBase.pas', ['unit uBase;', 'interface', 'type', '  TBase = class', '  end;', 'implementation', 'end.']);
  var Uses_: string:= '';
  for var K: Integer:= 1 to CROWD do
  begin
    var UnitName: string:= Format('uCrowdWithAVeryLongUnitNameThatNoBoxCanHold%.2d', [K]);
    TD4.Put(Fx, UnitName + '.pas', ['unit ' + UnitName + ';', 'interface', 'uses uBase;', 'type', Format('  TCrowd%d = class(TBase)', [K]), '    procedure Go;', '  end;',
      'implementation', Format('procedure TCrowd%d.Go;', [K]), 'begin', '  if Self = nil then Exit;', 'end;', 'end.']);
    Uses_:= Uses_ + Format(', %s in ''%0:s.pas''', [UnitName]); // dl:ok concat-in-loop@3ad4 -- a test, 24 passes
  end;
  TD4.Put(Fx, 'P.dpr', ['program P;', 'uses uBase in ''uBase.pas'', uData in ''uData.pas'', uShow in ''uShow.pas'', uCount in ''uCount.pas'', uReg in ''uReg.pas'',',
    '  uRingA in ''uRingA.pas'', uRingB in ''uRingB.pas'', uRingC in ''uRingC.pas'', uPairA in ''uPairA.pas'', uPairB in ''uPairB.pas''' + Uses_ + ';', 'begin', 'end.']);
end;

class function TChartFx.Make(const pTag: string): TChartFx;
begin
  Result.Fx:= TD4.NewFx(pTag);
  Result.PutData;
  Result.PutCounters;
  Result.PutContainer;
  Result.PutRing;
  Result.PutCrowd;
  Assert.AreEqual(0, TD4.IndexProject(Result.Fx, 'P.dpr'), 'the project did not index');
  Result.SqlDb:= TPath.Combine(Result.Fx.Work, 'sql.sqlite');
  var Sql: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(Result.Fx.Work, 'sql\schema.sql'), '--db', Result.SqlDb], Result.Fx.Dir);
  Assert.AreEqual(0, Sql.ExitCode, Sql.Both);
end;

procedure TChartFx.Drop;
begin
  TDLWorkDir.Drop(Fx.Work);
end;

function TChartFx.Ask(const pQuestion, pTarget: string; const pMore: TArray<string>): string;
begin
  var Args: TArray<string>:= ['ask', pQuestion, '--target', pTarget, '--db', Fx.Db, '--sql-db', SqlDb, '--plain',
    '--out-root', TPath.Combine(Fx.Work, 'out\' + pQuestion)];
  var Answer: TDLRunResult:= TDLEngine.Run(Args + pMore, Fx.Dir);
  Assert.AreEqual(0, Answer.ExitCode, Answer.Both);
  Result:= Answer.StdOut;
end;

function TChartFx.Run(const pArgs: TArray<string>): string;
begin
  var Answer: TDLRunResult:= TDLEngine.Run(pArgs + TArray<string>.Create('--db', Fx.Db), Fx.Dir);
  Assert.AreEqual(0, Answer.ExitCode, Answer.Both);
  Result:= Answer.StdOut;
end;

function TChartFx.FileOf(const pQuestion, pName: string): string;
begin
  var Found: TArray<string>:= TDirectory.GetFiles(TPath.Combine(Fx.Work, 'out\' + pQuestion), pName, TSearchOption.soAllDirectories);
  Assert.IsTrue(Length(Found) > 0, 'no ' + pName + ' of ' + pQuestion);
  var Newest: string:= Found[0];
  for var One: string in Found do
    if TFile.GetLastWriteTimeUtc(One) > TFile.GetLastWriteTimeUtc(Newest) then Newest:= One;
  Result:= TFile.ReadAllText(Newest, TEncoding.UTF8).Replace('&#45;', '-');
end;

function TChartFx.Boxes(const pQuestion: string): TArray<TDrawnBox>;
const
  NODE = '(?s)<g id="node\d+" class="node">\s*<title>([^<]*)</title>(.*?)(?=<!-- |</svg>)';
begin
  Result:= nil;
  var Dot: TFormatSettings:= TFormatSettings.Invariant;
  for var Group: TMatch in TRegEx.Matches(FileOf(pQuestion, 'graph.svg'), NODE) do
  begin
    var Shape: TMatch:= TRegEx.Match(Group.Groups[2].Value, '<(?:polygon|path) [^>]*?(?:points|d)="([^"]+)"'); // dl:ok regex-created-in-loop@9174 -- a test, few passes
    if not Shape.Success then Continue;
    var Box: TDrawnBox:= Default(TDrawnBox);
    Box.Name:= Group.Groups[1].Value;
    Box.Left:= MaxDouble;
    Box.Top:= MaxDouble;
    Box.Right:= -MaxDouble;
    Box.Bottom:= -MaxDouble;
    for var Corner: TMatch in TRegEx.Matches(Shape.Groups[1].Value, '(-?[\d.]+),(-?[\d.]+)') do // dl:ok regex-created-in-loop@213b -- a test, few passes
    begin
      var X: Double:= StrToFloat(Corner.Groups[1].Value, Dot);
      var Y: Double:= StrToFloat(Corner.Groups[2].Value, Dot);
      Box.Left:= Min(Box.Left, X);
      Box.Right:= Max(Box.Right, X);
      Box.Top:= Min(Box.Top, Y);
      Box.Bottom:= Max(Box.Bottom, Y);
    end;
    for var Line: TMatch in TRegEx.Matches(Group.Groups[2].Value, '<text [^>]*font-size="([\d.]+)"[^>]*>([^<]*)</text>') do // dl:ok regex-created-in-loop@b0da -- a test, few passes
      Box.TextWidth:= Max(Box.TextWidth, StrToFloat(Line.Groups[1].Value, Dot) * CONSOLAS * Length(TNetEncoding.HTML.Decode(Line.Groups[2].Value)));
    Result:= Result + [Box];
  end;
end;

function TChartFx.ArrowTexts(const pQuestion: string): TArray<TDrawnBox>;
const
  ARROW = '(?s)<g id="edge\d+" class="edge">(.*?)(?=<!-- |</svg>)';
  TEXT = '<text [^>]*text-anchor="(\w+)" x="(-?[\d.]+)" y="(-?[\d.]+)"[^>]*font-size="([\d.]+)"[^>]*>([^<]+)</text>';
begin
  Result:= nil;
  var Dot: TFormatSettings:= TFormatSettings.Invariant;
  for var Group: TMatch in TRegEx.Matches(FileOf(pQuestion, 'graph.svg'), ARROW) do
    for var Line: TMatch in TRegEx.Matches(Group.Groups[1].Value, TEXT) do // dl:ok regex-created-in-loop@68dd -- a test, few passes
    begin
      var Box: TDrawnBox:= Default(TDrawnBox);
      Box.Name:= TNetEncoding.HTML.Decode(Line.Groups[5].Value).Trim;
      if Box.Name = '' then Continue;
      var Size: Double:= StrToFloat(Line.Groups[4].Value, Dot);
      Box.TextWidth:= Size * CONSOLAS * Length(Box.Name);
      Box.Left:= StrToFloat(Line.Groups[2].Value, Dot) - (if Line.Groups[1].Value = 'middle' then Box.TextWidth / 2 else 0);
      Box.Right:= Box.Left + Box.TextWidth;
      Box.Bottom:= StrToFloat(Line.Groups[3].Value, Dot);
      Box.Top:= Box.Bottom - Size * CONSOLAS;
      Result:= Result + [Box];
    end;
end;

end.
