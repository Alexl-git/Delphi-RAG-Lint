unit DLT.V316fieldrepo.SetupCharset;

/// <summary>2.16: `repo setup-like` and the character set of the connection: --charset, a data module in another folder, the dialog.</summary>
/// <remarks>Spec: docs\wiki\repo-setup-like.md, "Text fields and the character set". Forms: tests\fixtures\fieldrepo\like314. Category
/// v316fieldrepo.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>The command over copies of the forms.</summary>
  [TestFixture]
  [Category('v316fieldrepo')]
  TDLV316SetupCharset = class
  strict private
    FDir: string;
    function Path(const pFile: string): string;
    procedure MakeRepository;
    function Like(const pMore: array of string): TDLRunResult;
    procedure ExpectNote(const pMore: array of string; const pClass: string);
  public
    /// <summary>A copy of the forms and a repository that knows NOTE as UTF8.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>--charset UTF8 gives the new text field the class TWideStringField although the source has a TStringField, and the plan
    /// says so; --charset WIN1252 gives TStringField, without a note.</summary>
    [Test] procedure C1_Stated;
    /// <summary>Without --charset and without a CharacterSet in the forms the class of the source is taken, with the warning; the
    /// positive control of C1.</summary>
    [Test] procedure C2_NotStated;
    /// <summary>The connection is in a data module of another folder: its CharacterSet counts.</summary>
    [Test] procedure C3_ModuleInAnotherFolder;
    /// <summary>A character set that gives another class is another plan: ids chosen under one are refused under the other.</summary>
    [Test] procedure C4_PlanId;
    /// <summary>C8 (2.17): the lookup dataset is in a data module whose unit name has letters outside ASCII, in each code a unit can have: it is found.</summary>
    /// <param name="pCode">utf8 = with BOM, utf8-plain = without, ansi = Windows-1252, ascii = the control: a unit name of ASCII letters.</param>
    [Test]
    [TestCase('ASCII name', 'ascii')]
    [TestCase('UTF-8 with BOM', 'utf8')]
    [TestCase('UTF-8 without BOM', 'utf8-plain')]
    [TestCase('ANSI', 'ansi')]
    procedure C8_ModuleWithLetters(const pCode: string);
    /// <summary>--charset without a value, with a name Firebird does not have, and OCTETS: exit code 2, nothing written.</summary>
    [Test] procedure C5_WrongValue;
    /// <summary>With a stated character set, but no repository that knows the one of the column, the warning asks for the repository and
    /// not for --charset.</summary>
    [Test] procedure C6_ColumnNotKnown;
    /// <summary>--charset with --apply: a second run has nothing to do.</summary>
    [Test] procedure C7_SecondRunIsEmpty;
    /// <summary>The dialog starts with "(as the form states it)" and adds --charset only for another choice; every name it offers is one
    /// the engine takes.</summary>
    [Test] procedure D1_Dialog;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DragLint.Plugin.SetupLikeDialog,
  DragLint.Plugin.SetupLikeModel,
  DRagLint.FieldRepo.ConnCharset,
  DLT.Paths,
  DLT.WorkDir;

const
  NL = #13#10;
  NEW_FORM = 'uNew.dfm';
  REPO = 'r.sqlite';
  WIDE = 'TWideStringField';
  NARROW = 'TStringField';
  TABLES = 'CREATE TABLE ORDERS (ORDER_ID INTEGER NOT NULL PRIMARY KEY, CUSTOMER_ID INTEGER, QTY INTEGER, PRICE NUMERIC(15,2), STATUS SMALLINT,'#10 +
    '  NOTE VARCHAR(60) CHARACTER SET UTF8);'#10 +
    'CREATE TABLE CUSTOMERS (CUSTOMER_ID INTEGER NOT NULL PRIMARY KEY, NAME VARCHAR(40) CHARACTER SET UTF8, DISCOUNT NUMERIC(9,2));'#10;

procedure TDLV316SetupCharset.Setup;
begin
  FDir := TDLWorkDir.New('v316charset');
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\fieldrepo\like314'), FDir);
end;

procedure TDLV316SetupCharset.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV316SetupCharset.Path(const pFile: string): string;
begin
  Result := TPath.Combine(FDir, pFile);
end;

procedure TDLV316SetupCharset.MakeRepository;
var
  VR: TDLRunResult;
begin
  TDLWorkDir.WriteAsciiCrlf(Path('t.sql'), TABLES);
  VR := TDLEngine.Run(['repo', 'init', '--repo', REPO], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VR := TDLEngine.Run(['repo', 'seed-fb', '--ddl', 't.sql', '--apply', '--repo', REPO], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
end;

function TDLV316SetupCharset.Like(const pMore: array of string): TDLRunResult;
var
  VArgs: TArray<string>;
  VArg: string;
begin
  VArgs := ['repo', 'setup-like', '--from', 'uSrc.dfm', '--dataset', 'qA', '--to', NEW_FORM, '--to-dataset', 'qN'];
  for VArg in pMore do
    VArgs := VArgs + [VArg];
  Result := TDLEngine.Run(VArgs, FDir);
end;

{ The class the plan gives the field NOTE. }
procedure TDLV316SetupCharset.ExpectNote(const pMore: array of string; const pClass: string);
var
  VR: TDLRunResult;
begin
  VR := Like(pMore);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'qNNOTE:  -> ' + pClass + ';');
end;

function PlanLine(const pText: string): string;
var
  VLine: string;
begin
  Result := '';
  for VLine in pText.Split([NL]) do
    if VLine.StartsWith('# plan ') then
      Exit(VLine);
end;

procedure TDLV316SetupCharset.C1_Stated;
const
  WHY = 'qNNOTE is a TWideStringField where the source has a TStringField: the connection has the character set UTF8';
begin
  MakeRepository;
  ExpectNote(['--repo', REPO, '--charset', 'utf8'], WIDE);
  Assert.Contains(Like(['--repo', REPO, '--charset', 'utf8']).Both, WHY);
  ExpectNote(['--repo', REPO, '--charset', 'WIN1252'], NARROW);
  Assert.DoesNotContain(Like(['--repo', REPO, '--charset', 'WIN1252']).Both, 'where the source has');
end;

procedure TDLV316SetupCharset.C2_NotStated;
begin
  MakeRepository;
  ExpectNote(['--repo', REPO], NARROW);
  Assert.Contains(Like(['--repo', REPO]).Both, 'state it with --charset <name|none>');
end;

procedure TDLV316SetupCharset.C3_ModuleInAnotherFolder;
var
  VText: string;
begin
  MakeRepository;
  TDirectory.CreateDirectory(Path('dm'));
  TDLWorkDir.WriteAsciiCrlf(Path('dm\uData.dfm'), 'object dmData: TdmData'#10'  object Conn: TFDConnection'#10'    Params.Strings = ('#10 +
    '      ''CharacterSet=UTF8'''#10'      ''DriverID=FB'')'#10'  end'#10'end'#10);
  TDLWorkDir.WriteAsciiCrlf(Path('dm\uData.pas'), 'unit uData;'#10'interface'#10'uses System.Classes, FireDAC.Comp.Client;'#10 +
    'type'#10'  TdmData = class(TDataModule)'#10'    Conn: TFDConnection;'#10'  end;'#10'var dmData: TdmData;'#10'implementation'#10'{$R *.dfm}'#10'end.'#10);
  VText := TFile.ReadAllText(Path(NEW_FORM), TEncoding.ANSI);
  TFile.WriteAllText(Path(NEW_FORM), VText.Replace('  object qN: TFDQuery' + NL, '  object qN: TFDQuery' + NL + '    Connection = dmData.Conn' + NL), TEncoding.ANSI);
  VText := TFile.ReadAllText(Path('uNew.pas'), TEncoding.ANSI);
  TFile.WriteAllText(Path('uNew.pas'), VText.Replace('implementation', 'implementation' + NL + NL + 'uses' + NL + '  uData in ''dm\uData.pas'';'), TEncoding.ANSI);
  TDLWorkDir.WriteAsciiCrlf(Path('App.dpr'), 'program App;'#10'uses'#10'  uNew in ''uNew.pas'' {frmNew},'#10'  uData in ''dm\uData.pas'' {dmData: TDataModule};'#10'begin'#10'end.'#10);
  ExpectNote(['--repo', REPO], WIDE);
end;

procedure TDLV316SetupCharset.C8_ModuleWithLetters(const pCode: string);
const
  LETTERS = #$DC'berGr'#$F6#$DF'e';
  ANSI_PAGE = 1252;
var
  VText, VModule: string;
  VCode: TEncoding;
  VR: TDLRunResult;

  procedure Put(const pFile, pText: string);
  begin
    TFile.WriteAllBytes(Path(pFile), (if pCode = 'utf8' then VCode.GetPreamble else nil) + VCode.GetBytes(pText));
  end;

begin
  MakeRepository;
  VModule := if pCode = 'ascii' then 'uData' else LETTERS;
  TDLWorkDir.WriteAsciiCrlf(Path(VModule + '.dfm'), 'object dmData: TdmData'#10'  object qryCust: TFDQuery'#10'    SQL.Strings = ('#10 +
    '      ''SELECT CUSTOMER_ID, NAME, DISCOUNT FROM CUSTOMERS'')'#10'  end'#10'end'#10);
  VText := TFile.ReadAllText(Path(NEW_FORM), TEncoding.ANSI);
  TFile.WriteAllText(Path(NEW_FORM), VText.Remove(VText.IndexOf('  object qryCust'), VText.IndexOf('  object qN:') - VText.IndexOf('  object qryCust')), TEncoding.ANSI);
  VText := TFile.ReadAllText(Path('uNew.pas'), TEncoding.ANSI).Replace('    qryCust: TFDQuery;' + NL, '');
  VCode := if pCode = 'ansi' then TEncoding.GetEncoding(ANSI_PAGE) else TEncoding.UTF8;
  try
    Put('uNew.pas', '{ ' + LETTERS + ' }' + NL + VText.Replace('implementation', 'implementation' + NL + NL + 'uses' + NL + '  { ' + LETTERS + ' } ' + VModule + ';'));
    Put(VModule + '.pas', 'unit ' + VModule + ';' + NL + 'interface' + NL + 'uses System.Classes, FireDAC.Comp.Client;' + NL + 'type' + NL +
      '  TdmData = class(TDataModule)' + NL + '    qryCust: TFDQuery;' + NL + '  end;' + NL + 'var dmData: TdmData;' + NL + 'implementation' + NL +
      '{$R *.dfm}' + NL + 'end.' + NL);
  finally
    if pCode = 'ansi' then
      VCode.Free;
  end;
  VR := Like(['--repo', REPO]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'dmData.qryCust');
  Assert.DoesNotContain(VR.Both, 'no dataset of the form');
end;

procedure TDLV316SetupCharset.C4_PlanId;
var
  VPlan: string;
  VR: TDLRunResult;
begin
  MakeRepository;
  VPlan := PlanLine(Like(['--repo', REPO, '--charset', 'UTF8']).Both);
  Assert.AreEqual(VPlan, PlanLine(Like(['--repo', REPO, '--charset', 'utf8']).Both));
  Assert.AreNotEqual(VPlan, PlanLine(Like(['--repo', REPO, '--charset', 'WIN1252']).Both));
  TDLWorkDir.WriteAsciiCrlf(Path('s.txt'), VPlan + #10'1'#10);
  VR := Like(['--repo', REPO, '--charset', 'WIN1252', '--select', 's.txt']);
  Assert.AreEqual<Integer>(1, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'the plan is now');
  VR := Like(['--repo', REPO, '--charset', 'UTF8', '--select', 's.txt']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
end;

procedure TDLV316SetupCharset.C5_WrongValue;
var
  VOld, VMessage: string;
  VR: TDLRunResult;
begin
  VOld := TFile.ReadAllText(Path(NEW_FORM));
  VR := Like(['--charset', '--apply']);
  Assert.AreEqual<Integer>(2, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'give the character set of the connection');
  for VMessage in ['UTF9', 'OCTETS'] do
  begin
    VR := Like(['--charset', VMessage, '--apply']);
    Assert.AreEqual<Integer>(2, VR.ExitCode, VR.Both);
    Assert.Contains(VR.Both, VMessage + ' is no character set for text in Firebird');
  end;
  Assert.AreEqual(VOld, TFile.ReadAllText(Path(NEW_FORM)));
end;

procedure TDLV316SetupCharset.C6_ColumnNotKnown;
var
  VR: TDLRunResult;
begin
  VR := Like(['--charset', 'UTF8']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'The character set of a column is not known: give --repo');
  Assert.DoesNotContain(VR.Both, 'state it with --charset');
  Assert.DoesNotContain(Like(['--charset', 'WIN1252']).Both, 'new text fields', 'one byte a letter: certain without a repository');
end;

procedure TDLV316SetupCharset.C7_SecondRunIsEmpty;
var
  VR: TDLRunResult;
begin
  MakeRepository;
  VR := Like(['--repo', REPO, '--charset', 'UTF8', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(TFile.ReadAllText(Path(NEW_FORM)), 'object qNNOTE: TWideStringField');
  Assert.Contains(TFile.ReadAllText(Path('uNew.pas')), 'qNNOTE: TWideStringField;');
  VR := Like(['--repo', REPO, '--charset', 'UTF8']);
  Assert.Contains(VR.Both, 'repo-to-dfm, 0 changes');
end;

procedure TDLV316SetupCharset.D1_Dialog;
var
  VForm: TSetupLikeForm;
  VName, VWithout: string;
begin
  VForm := TSetupLikeForm.CreateFor(Path(NEW_FORM), ['qN'], False,
    function(const pDfm: string; out pDatasets: TArray<TSlDataset>): string
    begin
      pDatasets := nil;
      Result := '';
    end, 0);
  try
    Assert.AreEqual('(as the form states it)', VForm.CharsetBox.Text);
    VWithout := VForm.Request.Args;
    Assert.DoesNotContain(VWithout, '--charset');
    VForm.CharsetBox.ItemIndex := VForm.CharsetBox.Items.IndexOf('UTF8');
    Assert.AreEqual(VWithout + ' --charset UTF8', VForm.Request.Args);
  finally
    VForm.Free;
  end;
  for VName in SL_CHARSETS do
    Assert.AreEqual('', CharsetOptionError(True, VName), VName);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV316SetupCharset);

end.