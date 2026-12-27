unit DLT.V290w58.Forms;

/// <summary>2.9 W5-8: dfm-input-control-on-form-root and dfm-component-unused.</summary>
/// <remarks>Both fixtures declare the few component classes they need, so no library index is asked. Category v290w58.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Two units that each declare TEdit = class(TEdit): both form rules answer within the time limit.</summary>
  [TestFixture]
  [Category('v290w58')]
  TDLTV290w58CircleTest = class
  strict private
    FDir: string;
    function MessagesOf(const pRule: string): string;
  public
    /// <summary>Writes and indexes the form with the two classes of one name.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The rule ends, is silent for the edit whose class leads in a circle and reports the memo beside it.</summary>
    [Test] procedure InputControlRuleEnds;
    /// <summary>The rule that shares the class walk ends too and reports the timer beside the edit.</summary>
    [Test] procedure UnusedComponentRuleEnds;
  end;

  /// <summary>dfm-component-unused over components that work by themselves and dead ones of the same classes.</summary>
  [TestFixture]
  [Category('v290w58')]
  TDLTV290w58ActingTest = class
  strict private
    FMessages: string;
  public
    /// <summary>Writes, indexes and lints the form once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>An object that works by itself is silent.</summary>
    /// <param name="pObject">Name of the object in the form file.</param>
    [Test]
    [TestCase('a link that names its control', 'lnkLive')]
    [TestCase('a link of an own class', 'lnkOwn')]
    [TestCase('an expression that names its control', 'expLive')]
    [TestCase('the list that holds them', 'lstLinks')]
    [TestCase('a storage format', 'stoJson')]
    [TestCase('an error dialog', 'dlgError')]
    [TestCase('a local SQL engine that is on', 'sqlOn')]
    [TestCase('a layout group that names its parent', 'grpShown')]
    [TestCase('a standard action with a short cut', 'actKey')]
    [TestCase('a properties store', 'stoOn')]
    procedure Silent(const pObject: string);
    /// <summary>Control: a dead object beside them is reported.</summary>
    /// <param name="pObject">Name of the object in the form file.</param>
    [Test]
    [TestCase('a link without a control', 'lnkDead')]
    [TestCase('an expression with a source only', 'expDead')]
    [TestCase('a list without links', 'lstEmpty')]
    [TestCase('a timer', 'tmrDead')]
    [TestCase('a login dialog no connection names', 'dlgLogin')]
    [TestCase('a local SQL engine that is off', 'sqlOff')]
    [TestCase('a layout group without a parent', 'grpLost')]
    [TestCase('a standard action without a short cut', 'actNoKey')]
    [TestCase('a plain action: its short cut runs nothing', 'actPlain')]
    [TestCase('a properties store that is off', 'stoOff')]
    procedure Reported(const pObject: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  RULE_INPUT  = 'dfm-input-control-on-form-root';
  RULE_UNUSED = 'dfm-component-unused';
  LIMIT_MS    = 120000;  { the walk of 2.8 takes 2 to the power of 64 steps }
  MSG_LEN     = 900;

procedure Put(const pDir, pName: string; const pLines: array of string);
begin
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(pDir, pName), string.Join(#10, pLines) + #10);
end;

procedure IndexIt(const pDir: string);
begin
  var Run: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', pDir, '--db', TPath.Combine(pDir, 'x.sqlite')], '', LIMIT_MS);
  Assert.AreEqual(0, Run.ExitCode, Copy(Run.Both, 1, MSG_LEN));
end;

function Lint(const pDir, pRule: string): string;
begin
  var Run: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe,
    ['lint-all', '--db', TPath.Combine(pDir, 'x.sqlite'), '--no-reindex', '--rule', pRule, '--json'], '', LIMIT_MS);
  Assert.IsFalse(Run.TimedOut, pRule + ' does not end');
  Assert.IsTrue(Run.StdOut.TrimLeft.StartsWith('['), Copy(Run.Both, 1, MSG_LEN));
  Result:= Run.StdOut;
end;

{ TDLTV290w58CircleTest }

procedure TDLTV290w58CircleTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v290w58c');
  Put(FDir, 'uBase.pas', ['unit uBase;', 'interface', 'type', '  TComponent = class', '  end;', '  TControl = class(TComponent)', '  end;',
    '  TCustomForm = class(TControl)', '  end;', '  TForm = class(TCustomForm)', '  end;', '  TCustomEdit = class(TControl)', '  end;', '  TMemo = class(TCustomEdit)', '  end;',
    '  TTimer = class(TComponent)', '  end;', 'implementation', 'end.']);
  Put(FDir, 'uEditA.pas', ['unit uEditA;', 'interface', 'uses', '  Vcl.StdCtrls;', 'type', '  TEdit = class(TEdit)', '  end;', 'implementation', 'end.']);
  Put(FDir, 'uEditB.pas', ['unit uEditB;', 'interface', 'uses', '  Vcl.StdCtrls;', 'type', '  TEdit = class(TEdit)', '  end;', 'implementation', 'end.']);
  Put(FDir, 'uMain.pas', ['unit uMain;', 'interface', 'uses', '  uBase, uEditA, uEditB;', 'type', '  TfrmMain = class(TForm)', '    edtName: TEdit;',
    '    memNote: TMemo;', '    tmrDead: TTimer;', '  end;', 'implementation', '{$R *.dfm}', 'end.']);
  Put(FDir, 'uMain.dfm', ['object frmMain: TfrmMain', '  object edtName: TEdit', '    Left = 8', '  end', '  object memNote: TMemo', '    Left = 8',
    '  end', '  object tmrDead: TTimer', '    Left = 8', '  end', 'end']);
  IndexIt(FDir);
end;

procedure TDLTV290w58CircleTest.TearDownFixture;
begin
  if FDir <> '' then TDLWorkDir.Drop(FDir);
end;

function TDLTV290w58CircleTest.MessagesOf(const pRule: string): string;
begin
  Result:= Lint(FDir, pRule);
end;

procedure TDLTV290w58CircleTest.InputControlRuleEnds;
begin
  var Text: string:= MessagesOf(RULE_INPUT);
  Assert.Contains(Text, 'memNote: TMemo');
  Assert.DoesNotContain(Text, 'edtName: TEdit');
end;

procedure TDLTV290w58CircleTest.UnusedComponentRuleEnds;
begin
  var Text: string:= MessagesOf(RULE_UNUSED);
  Assert.Contains(Text, 'tmrDead: TTimer');
  Assert.DoesNotContain(Text, 'edtName: TEdit');
end;

{ TDLTV290w58ActingTest }

procedure TDLTV290w58ActingTest.SetupFixture;
begin
  var Dir: string:= TDLWorkDir.New('v290w58a');
  try
    Put(Dir, 'uBase.pas', ['unit uBase;', 'interface', 'type', '  TComponent = class', '  end;', '  TControl = class(TComponent)', '  end;',
      '  TForm = class(TControl)', '  end;', '  TEdit = class(TControl)', '  end;', '  TTimer = class(TComponent)', '  end;',
      '  TBindingsList = class(TComponent)', '  end;', '  TContainedBindComponent = class(TComponent)', '  end;',
      '  TLinkControlToField = class(TContainedBindComponent)', '  end;', '  TOwnLink = class(TLinkControlToField)', '  end;',
      '  TBindExpression = class(TContainedBindComponent)', '  end;', '  TBindSourceDB = class(TComponent)', '  end;',
      '  TFDStanStorageJSONLink = class(TComponent)', '  end;', '  TcxCustomPropertiesStore = class(TComponent)', '  end;', '  TFDGUIxErrorDialog = class(TComponent)', '  end;',
      '  TFDGUIxLoginDialog = class(TComponent)', '  end;', '  TFDCustomLocalSQL = class(TComponent)', '  end;',
      '  TFDLocalSQL = class(TFDCustomLocalSQL)', '  end;', '  TdxCustomLayoutItem = class(TComponent)', '  end;',
      '  TdxLayoutGroup = class(TdxCustomLayoutItem)', '  end;', '  TCustomAction = class(TComponent)', '  end;', '  TAction = class(TCustomAction)',
      '  end;', '  TWindowClose = class(TAction)', '  end;', 'implementation', 'end.']);
    Put(Dir, 'uMain.pas', ['unit uMain;', 'interface', 'uses', '  uBase;', 'type', '  TfrmMain = class(TForm)', '    edtName: TEdit;', '  end;',
      'implementation', '{$R *.dfm}', 'end.']);
    Put(Dir, 'uMain.dfm', ['object frmMain: TfrmMain', '  object edtName: TEdit', '    Left = 8', '  end', '  object srcData: TBindSourceDB', '    Left = 8', '  end',
      '  object lstLinks: TBindingsList', '    Left = 8', '    object lnkLive: TLinkControlToField', '      Category = ''Quick Bindings''',
      '      DataSource = srcData', '      FieldName = ''NAME''', '      Control = edtName', '      Track = True', '    end',
      '    object lnkOwn: TOwnLink', '      DataSource = srcData', '      Control = edtName', '    end',
      '    object expLive: TBindExpression', '      SourceComponent = srcData', '      ControlComponent = edtName', '    end',
      '    object lnkDead: TLinkControlToField', '      DataSource = srcData', '      FieldName = ''NAME''', '      Track = True', '    end',
      '    object expDead: TBindExpression', '      SourceComponent = srcData', '    end', '  end',
      '  object lstEmpty: TBindingsList', '    Left = 8', '  end', '  object tmrDead: TTimer', '    Enabled = True', '  end',
      '  object stoJson: TFDStanStorageJSONLink', '    Left = 8', '  end', '  object dlgError: TFDGUIxErrorDialog', '    Left = 8', '  end',
      '  object dlgLogin: TFDGUIxLoginDialog', '    Left = 8', '  end', '  object sqlOn: TFDLocalSQL', '    Active = True', '  end',
      '  object sqlOff: TFDLocalSQL', '    Active = False', '  end', '  object grpRoot: TdxLayoutGroup', '    Index = -1', '  end',
      '  object grpShown: TdxLayoutGroup', '    Parent = grpRoot', '    Index = 0', '  end', '  object grpLost: TdxLayoutGroup', '    Index = -1', '  end',
      '  object stoOn: TcxCustomPropertiesStore', '    Left = 8', '  end', '  object stoOff: TcxCustomPropertiesStore', '    Active = False', '  end',
      '  object actKey: TWindowClose', '    ShortCut = 16471', '  end', '  object actNoKey: TWindowClose', '    Caption = ''Close''', '  end',
      '  object actPlain: TAction', '    ShortCut = 16472', '  end', 'end']);
    IndexIt(Dir);
    FMessages:= Lint(Dir, RULE_UNUSED);
  finally
    TDLWorkDir.Drop(Dir);
  end;
end;

procedure TDLTV290w58ActingTest.Silent(const pObject: string);
begin
  Assert.DoesNotContain(FMessages, pObject + ': T');
end;

procedure TDLTV290w58ActingTest.Reported(const pObject: string);
begin
  Assert.Contains(FMessages, pObject + ': T');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290w58CircleTest);
  TDUnitX.RegisterTestFixture(TDLTV290w58ActingTest);

end.