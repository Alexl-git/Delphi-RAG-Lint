unit DLT.V312msg.LintArgs;

/// <summary>Questions to lint and register-project that got no answer, or a misleading one (2.12).</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>A form file has the findings of its unit; --fix-rule takes one known rule; a manifest that cannot be written is
  /// named with the way out; a cancel reaches the build of a lint-all --fix.</summary>
  [TestFixture]
  [Category('v312msg')]
  TDLTV312msgLintArgsTest = class
  strict private
    FFx: TC4Fx;
    procedure PutProject;
    procedure PutForm;
  public
    /// <summary>An empty scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>lint on the .dfm shows what lint on the unit reports for the .dfm, and nothing of the .pas; with an index too.</summary>
    [TestCase('NoIndex', 'False')]
    [TestCase('Index', 'True')]
    procedure FormFile_ShowsItsFindings(pIndex: Boolean);
    /// <summary>--fix on the .dfm says that the repairs run with the unit.</summary>
    [Test] procedure FormFile_FixNamesTheUnit;
    /// <summary>--fix-rule with a list, or with an id that does not exist, is an error (exit 2) and not "no fixable findings".</summary>
    [TestCase('lint list', 'lint|unused-local,manual-inrange|takes one rule', '|')]
    [TestCase('lint unknown', 'lint|nosuch-rule|unknown rule "nosuch-rule"', '|')]
    [TestCase('lint-all list', 'lint-all|unused-local,manual-inrange|takes one rule', '|')]
    [TestCase('lint-all unknown', 'lint-all|nosuch-rule|unknown rule "nosuch-rule"', '|')]
    procedure FixRule_WrongValueIsRefused(const pVerb, pRules, pText: string);
    /// <summary>One known id still works.</summary>
    [Test] procedure FixRule_OneRuleWorks;
    /// <summary>The build of lint-all --fix --apply listens on the channel lint-all has opened: no line says that a cancel kills it.</summary>
    [Test] procedure LintAllFix_KeepsItsControlChannel;
    /// <summary>A write-protected drag-lint.json: exit 1, the file is named, no FATAL line, nothing is written.</summary>
    [Test] procedure Register_WriteProtectedFileIsNamed;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils;

const
  NL        = #13#10;
  UNIT_FILE = 'uA.pas'; { not UNITNAME: that is a function of TObject }
  EXIT_USAGE = 2;

procedure TDLTV312msgLintArgsTest.Setup;
begin
  FFx:= TC4Fx.Create('v312msgArgs');
end;

procedure TDLTV312msgLintArgsTest.TearDown;
begin
  FreeAndNil(FFx);
end;

{ A program that compiles, its unit has one needless variable. }
procedure TDLTV312msgLintArgsTest.PutProject;
begin
  FFx.Put(UNIT_FILE, 'unit uA;' + NL + 'interface' + NL + 'procedure Go(var N: Integer);' + NL + 'implementation' + NL +
    'procedure Go(var N: Integer);' + NL + 'var' + NL + '  Unneeded: Integer;' + NL + 'begin' + NL + '  N := N + 1;' + NL + 'end;' + NL + 'end.' + NL);
  FFx.Put('App.dpr', 'program App;' + NL + 'uses uA in ''uA.pas'';' + NL + 'var N: Integer;' + NL + 'begin' + NL + '  Go(N);' + NL + 'end.' + NL);
  FFx.Put('App.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<ProjectGuid>{11111111-2222-3333-4444-555555555555}</ProjectGuid><MainSource>App.dpr</MainSource><ProjectVersion>20.3</ProjectVersion>' +
    '<Config Condition="''$(Config)''==''''">Debug</Config><Platform Condition="''$(Platform)''==''''">Win32</Platform><AppType>Console</AppType></PropertyGroup>' +
    '<ItemGroup><DelphiCompile Include="App.dpr"><MainSource>MainSource</MainSource></DelphiCompile><DCCReference Include="uA.pas"/></ItemGroup>' +
    '<Import Project="$(BDS)\Bin\CodeGear.Delphi.Targets"/></Project>' + NL);
end;

{ Two buttons with one accelerator (a finding in the .dfm); the second has no click event (a finding in the .pas). }
procedure TDLTV312msgLintArgsTest.PutForm;
begin
  FFx.Put('uF.pas', 'unit uF;' + NL + 'interface' + NL + 'uses Vcl.Forms, Vcl.StdCtrls, System.Classes;' + NL + 'type' + NL + '  TF = class(TForm)' + NL +
    '    Button1: TButton;' + NL + '    Button2: TButton;' + NL + '    procedure Go(Sender: TObject);' + NL + '  end;' + NL + 'var F: TF;' + NL + 'implementation' + NL +
    '{$R *.dfm}' + NL + 'procedure TF.Go(Sender: TObject);' + NL + 'begin' + NL + '  Close;' + NL + 'end;' + NL + 'end.' + NL);
  FFx.Put('uF.dfm', 'object F: TF' + NL + '  ClientHeight = 200' + NL + '  ClientWidth = 300' + NL +
    '  object Button1: TButton' + NL + '    Left = 10' + NL + '    Top = 10' + NL + '    Width = 75' + NL + '    Height = 25' + NL + '    Caption = ''&Save''' + NL +
    '    OnClick = Go' + NL + '  end' + NL +
    '  object Button2: TButton' + NL + '    Left = 10' + NL + '    Top = 50' + NL + '    Width = 75' + NL + '    Height = 25' + NL + '    Caption = ''&Stop''' + NL + '  end' + NL +
    'end' + NL);
  FFx.Put('Forms.dpr', 'program Forms;' + NL + 'uses Vcl.Forms, uF in ''uF.pas'' {F};' + NL + 'begin' + NL + '  Application.CreateForm(TF, F);' + NL + 'end.' + NL);
end;

procedure TDLTV312msgLintArgsTest.FormFile_ShowsItsFindings(pIndex: Boolean);
begin
  PutForm;
  var Args: TArray<string>:= ['lint', FFx.P('uF.dfm')];
  if pIndex then
  begin
    var Idx: TC4Res:= FFx.Run(['index', '--project', FFx.P('Forms.dpr'), '--db', FFx.P('p.sqlite'), '--library-db', 'none']);
    Assert.AreEqual(0, Idx.Code, Idx.Out);
    Args:= Args + ['--db', FFx.P('p.sqlite')];
  end;
  var R: TC4Res:= FFx.Run(Args);
  Assert.Contains(R.Out, 'dfm-conflicting-accelerator', R.Out);
  Assert.Contains(R.Out, '1 finding(s)', R.Out);
  Assert.DoesNotContain(R.Out, 'command-does-nothing');
  Assert.AreEqual(1, R.Code, R.Out);
end;

procedure TDLTV312msgLintArgsTest.FormFile_FixNamesTheUnit;
begin
  PutForm;
  var R: TC4Res:= FFx.Run(['lint', FFx.P('uF.dfm'), '--fix']);
  Assert.Contains(R.Out, 'the rules of a form run with its unit', R.Out);
  Assert.Contains(R.Out, 'uF.pas', R.Out);
end;

procedure TDLTV312msgLintArgsTest.FixRule_WrongValueIsRefused(const pVerb, pRules, pText: string);
begin
  PutProject;
  var Args: TArray<string>:= [pVerb];
  if pVerb = 'lint' then Args:= Args + [FFx.P(UNIT_FILE)]
  else
  begin
    var Idx: TC4Res:= FFx.Run(['index', '--project', FFx.P('App.dproj'), '--db', FFx.P('p.sqlite'), '--library-db', 'none']);
    Assert.AreEqual(0, Idx.Code, Idx.Out);
    Args:= Args + ['--db', FFx.P('p.sqlite')];
  end;
  var R: TC4Res:= FFx.Run(Args + ['--fix', '--fix-rule', pRules]);
  Assert.AreEqual(EXIT_USAGE, R.Code, R.Out);
  Assert.Contains(R.Out, pText, R.Out);
end;

procedure TDLTV312msgLintArgsTest.FixRule_OneRuleWorks;
begin
  PutProject;
  var R: TC4Res:= FFx.Run(['lint', FFx.P(UNIT_FILE), '--fix', '--fix-rule', 'Unused-Local']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, 'fix: 1 certain (dry run)', R.Out);
end;

procedure TDLTV312msgLintArgsTest.LintAllFix_KeepsItsControlChannel;
begin
  PutProject;
  var Idx: TC4Res:= FFx.Run(['index', '--project', FFx.P('App.dproj'), '--db', FFx.P('p.sqlite'), '--library-db', 'none']);
  Assert.AreEqual(0, Idx.Code, Idx.Out);
  var R: TC4Res:= FFx.Run(['lint-all', '--db', FFx.P('p.sqlite'), '--project', FFx.P('App.dproj'), '--rule', 'unused-local', '--fix', '--apply']);
  Assert.Contains(R.Out, 'control channel listening', R.Out);
  Assert.DoesNotContain(R.Out, 'NOT started');
  Assert.Contains(R.Out, 'proof: build 2 compiled', R.Out);
  Assert.DoesNotContain(FFx.Text(UNIT_FILE), 'Unneeded');
end;

procedure TDLTV312msgLintArgsTest.Register_WriteProtectedFileIsNamed;
const
  EMPTY = '{ "indexes": { "sections": [] } }';
begin
  PutProject;
  FFx.Put('.drag-lint.json', EMPTY);
  var Manifest: string:= FFx.P('.drag-lint.json');
  TFile.SetAttributes(Manifest, [TFileAttribute.faReadOnly]);
  try
    var R: TC4Res:= FFx.Run(['register-project', FFx.P('App.dproj'), '--apply']);
    Assert.AreEqual(1, R.Code, R.Out);
    Assert.DoesNotContain(R.Out, 'FATAL');
    Assert.Contains(R.Out, 'FAILED: ' + Manifest + ' cannot be written', R.Out);
    Assert.AreEqual(EMPTY, FFx.Text('.drag-lint.json').Trim, 'the file');
  finally
    TFile.SetAttributes(Manifest, [TFileAttribute.faNormal]);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312msgLintArgsTest);

end.
