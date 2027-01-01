unit DLT.V319fixes.FormPaths;

/// <summary>2.19: `--form` of the form commands names the same file for `C:/folder/uC.dfm`, `./uC.dfm` and the spelling with backslashes.</summary>
/// <remarks>Category v319fixes. Nothing is compiled; the classes come from the small library of tests\lint-project\visualrealign.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One form with a button that is too narrow for its text and a field in fixed white, named in three spellings.</summary>
  [TestFixture]
  [Category('v319fixes')]
  TDLV319FormPaths = class
  strict private
    FFx: TC4Fx;
    FBefore: TBytes;
    procedure PutForm(const pCode: string);
    function Command(const pVerb: string): TArray<string>;
    function Run(const pVerb, pHow: string; const pMore: TArray<string>): TC4Res;
  public
    /// <summary>The form, its unit and both indexes in a private folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>`--form X --apply` writes the form, keeps the old bytes beside it, and `--undo` gives them back.</summary>
    /// <param name="pVerb">The command.</param>
    /// <param name="pHow">How the path is spelled: whole, dot or back.</param>
    /// <param name="pNew">What the form holds then.</param>
    [Test]
    [TestCase('realign whole', 'form-realign,whole,Width = 107')]
    [TestCase('realign dot', 'form-realign,dot,Width = 107')]
    [TestCase('realign back', 'form-realign,back,Width = 107')]
    [TestCase('colours whole', 'form-colours,whole,Color = clWindow')]
    [TestCase('colours dot', 'form-colours,dot,Color = clWindow')]
    [TestCase('colours back', 'form-colours,back,Color = clWindow')]
    procedure Apply_WritesTheNamedForm(const pVerb, pHow, pNew: string);
    /// <summary>form-check finds the form, also by the path of its unit.</summary>
    /// <param name="pHow">How the path is spelled.</param>
    /// <param name="pFile">The form or its unit.</param>
    [Test]
    [TestCase('whole', 'whole,uC.dfm')]
    [TestCase('dot', 'dot,uC.dfm')]
    [TestCase('back', 'back,uC.dfm')]
    [TestCase('unit whole', 'whole,uC.pas')]
    procedure FormCheck_FindsTheNamedForm(const pHow, pFile: string);
    /// <summary>--apply that may write nothing leaves every byte and does not say that --apply is missing.</summary>
    [Test] procedure Realign_RefusedSaysNothingWritten;
    /// <summary>The same for a container that has to stay.</summary>
    [Test] procedure Container_RefusedSaysNothingWritten;
  end;

implementation

uses
  System.IOUtils,
  DLT.Paths;

const
  EOL = #13#10;
  FORM = 'uC.dfm';
  FORM_UNIT = 'uC.pas';
  APP_DB = 'p.sqlite';
  LIBRARY_DB = 'lib.sqlite';
  LIBRARY_SOURCE = 'tests\lint-project\visualrealign\lib';
  EXIT_REFUSED = 2;
  { ~ = line end }
  PAGE_DFM = 'object FormC: TFormC~  Caption = ''C''~  ClientHeight = 300~  ClientWidth = 400~  Font.Height = -12~  Font.Name = ''Segoe UI''~  TextHeight = 15~' +
    '  object Edit1: TEdit~    Left = 16~    Top = 16~    Width = 121~    Height = 23~    Color = clWhite~    TabOrder = 0~  end~' +
    '  object Button1: TButton~    Left = 16~    Top = 80~    Width = 60~    Height = 25~    Caption = ''A text that is cut off''~    TabOrder = 1~  end~' +
    '  object Box: TGroupBox~    Left = 16~    Top = 150~    Width = 200~    Height = 100~    TabOrder = 2~' +
    '    object Choice: TRadioButton~      Left = 8~      Top = 24~      Width = 75~      Height = 25~      Caption = ''R''~      TabOrder = 0~    end~  end~end~';
  PAGE_PAS = 'unit uC;~~interface~~uses~  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;~~type~  TFormC = class(TForm)~    Edit1: TEdit;~    Button1: TButton;~' +
    '    Box: TGroupBox;~    Choice: TRadioButton;~    procedure Put;~  end;~~implementation~~{$R *.dfm}~~procedure TFormC.Put;~begin~%send;~~end.~';

function Spelled(const pPath, pHow: string): string;
begin
  if pHow = 'dot' then
    Exit('./' + ExtractFileName(pPath));
  Result:= if pHow = 'whole' then pPath.Replace('\', '/') else pPath;
end;

procedure TDLV319FormPaths.PutForm(const pCode: string);
begin
  FFx.Put(FORM_UNIT, Format(PAGE_PAS, [pCode]).Replace('~', EOL));
  var R: TC4Res:= FFx.Run(['index', FFx.Work, '--db', FFx.P(APP_DB), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, R.Out);
end;

procedure TDLV319FormPaths.Setup;
begin
  FFx:= TC4Fx.Create('v319fixesp');
  FFx.Put(FORM, PAGE_DFM.Replace('~', EOL));
  FBefore:= TFile.ReadAllBytes(FFx.P(FORM));
  PutForm('');
  var R: TC4Res:= FFx.Run(['index', TPath.Combine(TDLPaths.RepoRoot, LIBRARY_SOURCE), '--db', FFx.P(LIBRARY_DB), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, R.Out);
end;

procedure TDLV319FormPaths.TearDown;
begin
  FreeAndNil(FFx);
end;

function TDLV319FormPaths.Command(const pVerb: string): TArray<string>;
begin
  Result:= [pVerb, '--db', FFx.P(APP_DB), '--library-db', FFx.P(LIBRARY_DB)];
end;

function TDLV319FormPaths.Run(const pVerb, pHow: string; const pMore: TArray<string>): TC4Res;
begin
  Result:= FFx.Run(Command(pVerb) + ['--form', Spelled(FFx.P(FORM), pHow)] + pMore);
end;

procedure TDLV319FormPaths.Apply_WritesTheNamedForm(const pVerb, pHow, pNew: string);
begin
  var R: TC4Res:= Run(pVerb, pHow, ['--apply']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(FFx.Text(FORM), pNew, R.Out);
  var Backups: TArray<string>:= TDirectory.GetFiles(FFx.Work, FORM + '.before-*');
  Assert.AreEqual<Integer>(1, Length(Backups), 'one backup: ' + R.Out);
  Assert.AreEqual<TBytes>(FBefore, TFile.ReadAllBytes(Backups[0]), 'the backup, byte for byte');
  R:= FFx.Run(Command(pVerb) + ['--undo']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual<TBytes>(FBefore, TFile.ReadAllBytes(FFx.P(FORM)), 'taken back, byte for byte');
end;

procedure TDLV319FormPaths.FormCheck_FindsTheNamedForm(const pHow, pFile: string);
begin
  var R: TC4Res:= FFx.Run(Command('form-check') + ['--form', Spelled(FFx.P(pFile), pHow)]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, 'in 1 form(s)', R.Out);
end;

procedure TDLV319FormPaths.Realign_RefusedSaysNothingWritten;
begin
  PutForm('  Edit1.Left := 200;~');
  var R: TC4Res:= Run('form-realign', 'whole', ['--apply']);
  Assert.Contains(R.Out, 'NOT REPAIRED: the code of uc.pas decides', R.Out);
  Assert.Contains(R.Out, 'nothing written: there is no finding that can be repaired', R.Out);
  Assert.DoesNotContain(R.Out, 'add --apply', R.Out);
  Assert.AreEqual<TBytes>(FBefore, TFile.ReadAllBytes(FFx.P(FORM)), 'the form, byte for byte');
end;

procedure TDLV319FormPaths.Container_RefusedSaysNothingWritten;
begin
  var R: TC4Res:= Run('form-remove-container', 'whole', ['--name', 'Box', '--apply', '--no-compile-gate']);
  Assert.AreEqual(EXIT_REFUSED, R.Code, R.Out);
  Assert.Contains(R.Out, 'nothing written: the container stays, see the reasons above', R.Out);
  Assert.DoesNotContain(R.Out, 'preview:', R.Out);
  Assert.AreEqual<TBytes>(FBefore, TFile.ReadAllBytes(FFx.P(FORM)), 'the form, byte for byte');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV319FormPaths);

end.
