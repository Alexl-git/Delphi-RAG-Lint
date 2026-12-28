unit DLT.V312rulefix.Rules;

/// <summary>2.12: interface-reference-cycle through containers and qualified names, one finding for one place the parser could not read,
/// secret-in-config-file beside a locked file, dfm-component-unused and components that work by being on the form.</summary>
/// <remarks>Every fixture is written, indexed and linted in a scratch folder. Category v312rulefix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>interface-reference-cycle: what a field holds.</summary>
  [TestFixture]
  [Category('v312rulefix')]
  TDLTV312CycleTest = class
  strict private
    FFound: string;
  public
    /// <summary>Writes, indexes and lints two units once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>A pair of classes that keep each other alive is reported.</summary>
    /// <param name="pClass">The class of the pair with the lowest name.</param>
    [Test]
    [TestCase('control: a plain field', 'TPlainA')]
    [TestCase('TList of the interface', 'TListA')]
    [TestCase('the values of a dictionary', 'TDictA')]
    [TestCase('a list in a dictionary', 'TNestA')]
    [TestCase('a dynamic array', 'TDynA')]
    [TestCase('a fixed array', 'TFixA')]
    [TestCase('a name with its unit', 'TQualA')]
    [TestCase('a list of a name with its unit', 'TQlistA')]
    [TestCase('an ancestor list with a unit name', 'TImplA')]
    [TestCase('a component that counts for itself', 'TCountedA')]
    procedure Reported(const pClass: string);
    /// <summary>No cycle: the field does not keep the object, or the name means another interface.</summary>
    /// <param name="pClass">The class of the pair with the lowest name.</param>
    [Test]
    [TestCase('a function type', 'TFuncA')]
    [TestCase('a comparer', 'TCompA')]
    [TestCase('a weak list', 'TWeakA')]
    [TestCase('a marked list', 'TMarkA')]
    [TestCase('a node of a tree: a filter made of filters', 'TTree')]
    [TestCase('a form is not counted', 'TShown')]
    [TestCase('nor is a descendant of an own form', 'TBased')]
    [TestCase('the interface of the same name in another unit', 'TTwinA')]
    procedure Silent(const pClass: string);
  end;

  /// <summary>parser-error and syntax-error name one place once.</summary>
  [TestFixture]
  [Category('v312rulefix')]
  TDLTV312ParserTest = class
  strict private
    FDir: string;
    class function Rows(const pArgs: TArray<string>): string;
  public
    /// <summary>Writes a broken unit, a file that is no unit and a damaged form.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>`lint` and `lint-all`: syntax-error only.</summary>
    [Test] procedure OnePlaceOnce;
    /// <summary>The language server publishes the place once.</summary>
    [Test] procedure ServerSaysItOnce;
    /// <summary>parser-error reports when it is asked for alone, when syntax-error is off, and for a form file.</summary>
    [Test] procedure ParserErrorIsNotLost;
    /// <summary>A file that is no unit at all: what lies inside a part that was not read is not reported again.</summary>
    [Test] procedure NothingInsideAnError;
  end;

  /// <summary>Configuration files and scripts beside the sources, one of them locked or empty.</summary>
  [TestFixture]
  [Category('v312rulefix')]
  TDLTV312LockedTest = class
  public
    /// <summary>The files beside the locked one are still scanned, and the locked one is named.</summary>
    /// <param name="pRule">The rule.</param>
    /// <param name="pLocked">The file another program holds.</param>
    /// <param name="pHit">The file the finding is in.</param>
    [Test]
    [TestCase('a key in an .ini', 'secret-in-config-file,aaa.json,zzz.ini')]
    [TestCase('a password in an .ini', 'secret-value-in-config-file,aaa.json,zzz.ini')]
    [TestCase('a script', 'sql-null-comparison,aaa.sql,zzz.sql')]
    procedure OthersAreScanned(const pRule, pLocked, pHit: string);
    /// <summary>An empty file, such as the one the output of the run is redirected to, is not read and not named.</summary>
    [Test] procedure EmptyLockedFileIsNoMatter;
  end;

  /// <summary>dfm-component-unused over components that work by being on the form.</summary>
  [TestFixture]
  [Category('v312rulefix')]
  TDLTV312LoadedTest = class
  strict private
    FMessages: string;
  public
    /// <summary>Writes, indexes and lints the form once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>An object that works by itself is silent.</summary>
    /// <param name="pObject">Name of the object in the form file.</param>
    [Test]
    [TestCase('the manager of FireDAC', 'mgrData')]
    [TestCase('a style book for the program', 'bokAll')]
    [TestCase('a visible tray icon', 'icoShown')]
    [TestCase('an anti freeze', 'frzOn')]
    [TestCase('Loaded does something at run time only', 'cmpLoads')]
    [TestCase('Loaded leaves at design time', 'cmpLeaves')]
    [TestCase('Loaded has a branch for run time', 'cmpElse')]
    [TestCase('a menu that works on its form', 'mnuSystem')]
    [TestCase('a render the print dialog offers', 'rndPdf')]
    [TestCase('a transport that names its server', 'trpLive')]
    [TestCase('Loaded calls a method that works at run time only', 'cmpCalls')]
    [TestCase('a descendant of such a class', 'cmpChild')]
    [TestCase('a class that offers nothing: it brings its unit', 'cmpDriver')]
    procedure Silent(const pObject: string);
    /// <summary>Control: a dead object beside them is reported.</summary>
    /// <param name="pObject">Name of the object in the form file.</param>
    [Test]
    [TestCase('a style book for nobody', 'bokNone')]
    [TestCase('a hidden tray icon', 'icoHidden')]
    [TestCase('an anti freeze that is off', 'frzOff')]
    [TestCase('Loaded does something at design time only', 'cmpDesign')]
    [TestCase('the words stand in a comment', 'cmpComment')]
    [TestCase('a class with a property', 'cmpPlain')]
    [TestCase('a dataset that opens itself', 'qryOpen')]
    [TestCase('a plain menu', 'mnuPlain')]
    [TestCase('a class that offers nothing, and its unit does nothing at the start', 'cmpStub')]
    [TestCase('Loaded only raises again at run time', 'cmpRaise')]
    [TestCase('the same with an inner else', 'cmpNested')]
    [TestCase('a menu that calls a method to paint itself', 'mnuDraw')]
    [TestCase('a transport without a server', 'trpDead')]
    procedure Reported(const pObject: string);
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.SysUtils,
  DLT.Json,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common,
  DLT.WorkDir;

const
  RULE_CYCLE  = 'interface-reference-cycle';
  RULE_UNUSED = 'dfm-component-unused';
  BOTH_RULES  = 'parser-error,syntax-error';
  LIMIT_MS    = 300000;
  MSG_LEN     = 900;

procedure Put(const pDir, pName: string; const pLines: TArray<string>);
begin
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(pDir, pName), string.Join(#10, pLines) + #10);
end;

procedure IndexIt(const pDir: string);
begin
  var Run: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', pDir, '--db', TPath.Combine(pDir, 'x.sqlite')], '', LIMIT_MS);
  Assert.AreEqual(0, Run.ExitCode, Copy(Run.Both, 1, MSG_LEN));
end;

function Lint(const pArgs: TArray<string>): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs + ['--json', '--library-db', 'none', '--rules-dir', TDLPaths.Repo('rules')], '', LIMIT_MS);
  Assert.IsTrue(Result.StdOut.TrimLeft.StartsWith('['), Copy(Result.Both, 1, MSG_LEN));
end;

function LintAll(const pDir, pRule: string): TDLProcResult;
begin
  Result:= Lint(['lint-all', '--db', TPath.Combine(pDir, 'x.sqlite'), '--no-reindex', '--rule', pRule]);
end;

{ TDLTV312CycleTest }

{ Two interfaces and two classes: T<Name>A holds I<Name>B in a field of type pHolds, T<Name>B holds I<Name>A. }
function Pair(const pName, pHolds: string; const pBefore: string = ''; const pImplements: string = ''): TArray<string>;
begin
  var Implemented: string:= if pImplements = '' then 'I' + pName + 'B' else pImplements;
  Result:= ['  I' + pName + 'A = interface', '  end;', '  I' + pName + 'B = interface', '  end;',
    '  T' + pName + 'A = class(TInterfacedObject, I' + pName + 'A)', '  private', '    ' + pBefore + 'FOther: ' + pHolds + ';', '  end;',
    '  T' + pName + 'B = class(TInterfacedObject, ' + Implemented + ')', '  private', '    FBack: I' + pName + 'A;', '  end;'];
end;

procedure TDLTV312CycleTest.SetupFixture;
begin
  var Dir: string:= TDLWorkDir.New('v312cyc');
  try
    Put(Dir, 'uOther.pas', ['unit uOther;', 'interface', 'type', '  ITwinB = interface', '  end;', 'implementation', 'end.']);
    Put(Dir, 'uPairs.pas', TArray<string>.Create('unit uPairs;', 'interface', 'uses', '  System.Generics.Collections, System.SysUtils, uOther;', 'type')
      + Pair('Plain', 'IPlainB') + Pair('List', 'TList<IListB>') + Pair('Dict', 'TDictionary<string, IDictB>')
      + Pair('Nest', 'TObjectDictionary<Integer, TList<INestB>>') + Pair('Dyn', 'array of IDynB') + Pair('Fix', 'array [0..3] of IFixB')
      + Pair('Qual', 'uPairs.IQualB') + Pair('Qlist', 'TList<uPairs.IQlistB>') + Pair('Impl', 'IImplB', '', 'uPairs.IImplB')
      + Pair('Func', 'TFunc<IFuncB>') + Pair('Comp', 'TComparison<ICompB>') + Pair('Weak', 'TWeakList<IWeakB>')
      + Pair('Mark', 'TList<IMarkB>', '[weak] ') + Pair('Twin', 'uOther.ITwinB') + ['  ITree = interface', '  end;', '  TTreeA = class(TInterfacedObject, ITree)', '  private',
      '    FParts: TList<ITree>;', '  end;', '  TTreeB = class(TInterfacedObject, ITree)', '  private', '    FPart: ITree;', '    FParts: TList<ITree>;', '  end;',
      '  TBaseForm = class(TForm)', '  end;', '  IShown = interface', '  end;', '  IRunner = interface', '  end;',
      '  TShownRunner = class(TInterfacedObject, IRunner)', '  private', '    FLog: TList<IShown>;', '  end;',
      '  TShownForm1 = class(TForm, IShown)', '  private', '    FRun: IRunner;', '  end;', '  TBased1 = class(TBaseForm, IShown)', '  private',
      '    FRun: IRunner;', '  end;', '  ICountedA = interface', '  end;', '  ICountedB = interface', '  end;',
      '  TCountedA = class(TComponent, ICountedA)', '  private', '    FOther: ICountedB;', '    function _AddRef: Integer; stdcall;', '  end;',
      '  TCountedB = class(TInterfacedObject, ICountedB)', '  private', '    FBack: ICountedA;', '  end;'] + ['implementation',
      'function TCountedA._AddRef: Integer;', 'begin', '  Result:= 1;', 'end;', 'end.']);
    IndexIt(Dir);
    FFound:= LintAll(Dir, RULE_CYCLE).StdOut;
  finally
    TDLWorkDir.Drop(Dir);
  end;
end;

procedure TDLTV312CycleTest.Reported(const pClass: string);
begin
  Assert.Contains(FFound, 'cycle: ' + pClass + ' and ');
end;

procedure TDLTV312CycleTest.Silent(const pClass: string);
begin
  Assert.DoesNotContain(FFound, pClass);
end;

{ TDLTV312ParserTest }

procedure TDLTV312ParserTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v312par');
  Put(FDir, 'uBroken.pas', ['unit uBroken;', 'interface', 'procedure Go;', 'implementation', 'procedure Go;', 'begin', '  if then ) else;', 'end;', 'end.']);
  Put(FDir, 'uNone.pas', ['TOne = class', '  constructor Create;', '  property A: Integer; read write;', '  property B: Integer; read write;', 'end;', '',
    'TTwo = class(TOne)', '  property C: Integer; read write;', '  property D: Integer; read write;', 'end;']);
  Put(FDir, 'uForm.dfm', ['object Form1: TForm1', '  Left = = 3', 'end']);
  IndexIt(FDir);
end;

procedure TDLTV312ParserTest.TearDownFixture;
begin
  if FDir <> '' then TDLWorkDir.Drop(FDir);
end;

{ 'rule@line rule@line' of a run. }
class function TDLTV312ParserTest.Rows(const pArgs: TArray<string>): string;
begin
  var Found: TDLFindings:= TDLJson.Findings(Lint(pArgs).StdOut);
  Assert.IsTrue(Found.Parsed, 'no JSON');
  Result:= '';
  for var Item: TDLFinding in Found.Items do
    if Item.Rule.EndsWith('-error') then Result:= Trim(Result + Format(' %s@%d', [Item.Rule, Item.StartLine]));
end;

procedure TDLTV312ParserTest.OnePlaceOnce;
begin
  Assert.AreEqual('syntax-error@7', Rows(['lint', TPath.Combine(FDir, 'uBroken.pas')]));
  var All: string:= LintAll(FDir, BOTH_RULES).StdOut;
  Assert.Contains(All, 'uBroken.pas');
  Assert.AreEqual<Integer>(1, Length(All.Split(['uBroken.pas'])) - 1, 'lint-all: ' + Copy(All, 1, MSG_LEN));
end;

procedure TDLTV312ParserTest.ServerSaysItOnce;
begin
  var Name: string:= TPath.Combine(FDir, 'uBroken.pas');
  var Uri: string:= 'file:///' + Name.Replace('\', '/');
  var Session: TT4fRpcResult:= TT4fRpc.LspSession(TDLPaths.EngineExe, FDir, TPath.Combine(FDir, 'x.sqlite'),
    [TT4fLspReq.Note('textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + ',"languageId":"pascal","version":1,"text":'
      + TT4fRpc.JStr(TFile.ReadAllText(Name)) + '}}')], []);
  try
    var Codes: string:= '';
    for var Note: TJSONObject in Session.Notifications('textDocument/publishDiagnostics') do
    begin
      Codes:= ''; { the last one stands }
      for var Row: TJSONValue in Note.GetValue<TJSONArray>('params.diagnostics') do
        if Row.GetValue<string>('code', '').EndsWith('-error') then Codes:= Trim(Codes + ' ' + Row.GetValue<string>('code'));
    end;
    Assert.AreEqual('syntax-error', Codes);
  finally
    Session.Free;
  end;
end;

procedure TDLTV312ParserTest.ParserErrorIsNotLost;
begin
  var Broken: string:= TPath.Combine(FDir, 'uBroken.pas');
  Assert.AreEqual('parser-error@7', Rows(['lint', Broken, '--rule', 'parser-error']));
  Assert.AreEqual('parser-error@7', Rows(['lint', Broken, '--disable', 'syntax-error']));
  Assert.Contains(Rows(['lint', TPath.Combine(FDir, 'uForm.dfm')]), 'parser-error@2');
end;

procedure TDLTV312ParserTest.NothingInsideAnError;
begin
  var Whole: string:= Rows(['lint', TPath.Combine(FDir, 'uNone.pas')]);
  Assert.StartsWith('syntax-error@1', Whole);
  Assert.AreEqual(Whole.Replace('syntax-error', 'parser-error'), Rows(['lint', TPath.Combine(FDir, 'uNone.pas'), '--rule', 'parser-error']));
end;

{ TDLTV312LockedTest }

{ Lints a folder while another program holds one file of it. }
function LintHeld(const pRule, pLocked, pText: string): TDLProcResult;
begin
  var Dir: string:= TDLWorkDir.New('v312lock');
  try
    Put(Dir, 'uOne.pas', ['unit uOne;', 'interface', 'implementation', 'end.']);
    { the key is put together here, so that no file of the repository holds the shape }
    Put(Dir, 'zzz.ini', ['[cloud]', 'key=AKIA' + 'Q3ZR7TKW9LPX2MNB', 'password=Tr0ub4dor' + 'x9Lq']);
    Put(Dir, 'zzz.sql', ['select NAME from CUSTOMER where CITY = null;']);  // dl:ok sql-null-comparison@208f -- REVIEWED 2026-12-28: the fixture is the fault itself
    IndexIt(Dir);
    TFile.WriteAllText(TPath.Combine(Dir, pLocked), pText, TEncoding.ASCII);
    var Held: TFileStream:= TFileStream.Create(TPath.Combine(Dir, pLocked), fmOpenReadWrite or fmShareExclusive);
    try
      Result:= LintAll(Dir, pRule);
    finally
      Held.Free;
    end;
  finally
    TDLWorkDir.Drop(Dir);
  end;
end;

procedure TDLTV312LockedTest.OthersAreScanned(const pRule, pLocked, pHit: string);
begin
  var Run: TDLProcResult:= LintHeld(pRule, pLocked, '{ "held": 1 }');
  Assert.Contains(Run.StdOut, pHit, Copy(Run.Both, 1, MSG_LEN));
  Assert.Contains(Run.Both, pLocked, 'the file that was not read is named');
end;

procedure TDLTV312LockedTest.EmptyLockedFileIsNoMatter;
begin
  var Run: TDLProcResult:= LintHeld('secret-in-config-file', 'aaa.json', '');
  Assert.Contains(Run.StdOut, 'zzz.ini');
  Assert.DoesNotContain(Run.Both, 'aaa.json');
end;

{ TDLTV312LoadedTest }

procedure TDLTV312LoadedTest.SetupFixture;
const
  NOT_DESIGNING = 'not (csDesigning in ComponentState)';

  function Family(const pClass, pParent: string): TArray<string>;
  begin
    Result:= ['  ' + pClass + ' = class(' + pParent + ')', '  end;'];
  end;

  { a component with a property and an own Loaded }
  function Loading(const pClass: string): TArray<string>;
  begin
    Result:= ['  ' + pClass + ' = class(TComponent)', '  private', '    FLevel: Integer;', '    procedure Start;', '  protected', '    procedure Loaded; override;',
      '  published', '    property Level: Integer read FLevel write FLevel;', '  end;'];
  end;

  function Code(const pClass, pLoaded, pStart: string): TArray<string>;
  begin
    Result:= ['procedure ' + pClass + '.Start;', 'begin', '  ' + pStart, 'end;', 'procedure ' + pClass + '.Loaded;', 'begin', '  inherited;', '  ' + pLoaded, 'end;'];
  end;

begin
  var Dir: string:= TDLWorkDir.New('v312load');
  try
    Put(Dir, 'uBase.pas', TArray<string>.Create('unit uBase;', 'interface', 'type', '  TComponent = class', '  protected', '    procedure Loaded; virtual;',
      '  public', '    ComponentState: set of (csLoading, csDesigning);', '    Tag: Integer;', '  end;')
      + Family('TControl', 'TComponent') + Family('TForm', 'TControl') + Family('TFDCustomManager', 'TComponent') + Family('TFDManager', 'TFDCustomManager')
      + Family('TIdAntiFreezeBase', 'TComponent') + Family('TIdAntiFreeze', 'TIdAntiFreezeBase')
      + ['  TStyleBook = class(TComponent)', '  public', '    UseStyleManager: Boolean;', '  end;', '  TCustomTrayIcon = class(TComponent)', '  public', '    Visible: Boolean;', '  end;']
      + Family('TTrayIcon', 'TCustomTrayIcon') + Loading('TLoads') + Loading('TLeaves') + Loading('TCalls') + Family('TChild', 'TCalls') + Loading('TDesign') + Loading('TBranch') + Loading('TRaise') + Loading('TNested')
      + ['  TMenu = class(TComponent)', '  end;', '  TSystemMenu = class(TMenu)', '  protected', '    procedure Loaded; override;', '  end;']
      + ['  TDrawMenu = class(TMenu)', '  private', '    FLevel: Integer;', '    procedure Start;', '  protected', '    procedure Loaded; override;', '  end;']
      + Family('TPopupMenu', 'TMenu') + Family('TRPRender', 'TComponent') + ['  TRenderPdf = class(TRPRender)', '  public', '    Level: Integer;', '  end;',
      '  TkbmMWCustomServerTransport = class(TComponent)', '  public', '    Server: TComponent;', '  end;']
      + Loading('TComment') + ['  TPlain = class(TComponent)', '  published', '    property Level: Integer read Tag write Tag;', '  end;']
      + Family('TStub', 'TComponent') + ['  TDataSet = class(TComponent)', '  protected', '    procedure Loaded; override;', '  public', '    Active: Boolean;', '  end;']
      + Family('TQuery', 'TDataSet')
      + ['implementation', 'procedure TComponent.Loaded;', 'begin', 'end;']
      + Code('TLoads', 'if ' + NOT_DESIGNING + ' then Start;', 'FLevel:= 1;')
      + Code('TLeaves', 'if (csDesigning in ComponentState) or (FLevel = 0) then Exit; Start;', 'FLevel:= 1;')
      + Code('TCalls', 'Start;', 'if ' + NOT_DESIGNING + ' then FLevel:= 1;')
      + Code('TDesign', 'if csDesigning in ComponentState then Start;', 'FLevel:= 1;')
      + Code('TComment', '{ if ' + NOT_DESIGNING + ' then } Start; // ' + NOT_DESIGNING, 'FLevel:= 1;')
      + Code('TBranch', 'if csDesigning in ComponentState then FLevel:= 0 else Start;', 'FLevel:= 1;')
      + Code('TRaise', 'try Start; except if csDesigning in ComponentState then FLevel:= 0 else raise; end;', 'FLevel:= 1;')
      + Code('TNested', 'try Start; except if csDesigning in ComponentState then if Tag = 0 then FLevel:= 0 else FLevel:= 2 else raise; end;', 'FLevel:= 1;')
      + Code('TDrawMenu', 'Start;', 'FLevel:= Ord(' + NOT_DESIGNING + ');')
      + ['procedure TSystemMenu.Loaded;', 'begin', '  if ' + NOT_DESIGNING + ' then Tag:= 1;', 'end;', 'procedure TDataSet.Loaded;', 'begin', '  if ' + NOT_DESIGNING + ' then Active:= True;', 'end;', 'end.']);
    Put(Dir, 'uDriver.pas', TArray<string>.Create('unit uDriver;', 'interface', 'uses', '  uBase;', 'type') + Family('TDriver', 'TComponent')
      + ['implementation', 'var', '  GReady: Boolean;', 'initialization', '  GReady:= True;', 'end.']);
    Put(Dir, 'uMain.pas', ['unit uMain;', 'interface', 'uses', '  uBase, uDriver;', 'type', '  TfrmMain = class(TForm)', '  end;', 'implementation', '{$R *.dfm}', 'end.']);
    var Form: TArray<string>:= ['object frmMain: TfrmMain'];
    for var Row: string in ['mgrData: TFDManager', 'bokAll: TStyleBook|UseStyleManager = True', 'bokNone: TStyleBook', 'icoShown: TTrayIcon|Visible = True',
      'icoHidden: TTrayIcon', 'frzOn: TIdAntiFreeze', 'frzOff: TIdAntiFreeze|Active = False', 'cmpLoads: TLoads', 'cmpLeaves: TLeaves', 'cmpCalls: TCalls',
      'cmpChild: TChild', 'cmpDriver: TDriver', 'cmpStub: TStub', 'cmpDesign: TDesign', 'cmpComment: TComment', 'cmpPlain: TPlain', 'qryOpen: TQuery',
      'cmpElse: TBranch', 'cmpRaise: TRaise', 'cmpNested: TNested', 'mnuDraw: TDrawMenu', 'mnuSystem: TSystemMenu', 'mnuPlain: TPopupMenu', 'rndPdf: TRenderPdf', 'cmpServer: TLoads',
      'trpLive: TkbmMWCustomServerTransport|Server = cmpServer', 'trpDead: TkbmMWCustomServerTransport'] do
    begin
      var Part: TArray<string>:= Row.Split(['|']);
      Form:= Form + ['  object ' + Part[0], '    Left = 8'];
      if Length(Part) > 1 then Form:= Form + ['    ' + Part[1]];
      Form:= Form + ['  end'];
    end;
    Put(Dir, 'uMain.dfm', Form + ['end']);
    IndexIt(Dir);
    FMessages:= LintAll(Dir, RULE_UNUSED).StdOut;
  finally
    TDLWorkDir.Drop(Dir);
  end;
end;

procedure TDLTV312LoadedTest.Silent(const pObject: string);
begin
  Assert.DoesNotContain(FMessages, pObject + ': T');
end;

procedure TDLTV312LoadedTest.Reported(const pObject: string);
begin
  Assert.Contains(FMessages, pObject + ': T');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312CycleTest);
  TDUnitX.RegisterTestFixture(TDLTV312ParserTest);
  TDUnitX.RegisterTestFixture(TDLTV312LockedTest);
  TDUnitX.RegisterTestFixture(TDLTV312LoadedTest);

end.
