unit DLT.T4cs6.Gh15;

/// <summary>Twin of run_v152_GH15.ps1 (GitHub #15): `context` on a form event handler listed the DFM binding of EVERY form whose DFM says `OnShow = FormShow`, matched by handler name only. Fixture TFormA / TFormB (unrelated) and TFormA2 = class(TFormA) with an inherited DFM, plus a DFM whose root class the index does not know: context of FormA.TFormA.FormShow lists FormA.dfm and FormA2.dfm (a descendant) and the unknown-root Orphan.dfm (cannot tell = keep), not FormB.dfm; context of FormB.TFormB.FormShow lists FormB.dfm only.</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1 (ids = the runner Check names). Fixture written by the twin, indexed by the spawned engine; the dfm names are read from the "- ...\Name.dfm:" caller lines of the md output (stdout and stderr merged as 2&gt;&amp;1). Category t4cs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_GH15.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs6')]
  TDLT4cs6Gh15Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4cs6Gh15_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

const
  ID_INDEXED = 'fixture indexed';
  ID_A_FORMA = 'TFormA.FormShow: FormA.dfm listed';
  ID_A_FORMA2 = 'TFormA.FormShow: FormA2.dfm (descendant) listed';
  ID_A_NOT_B = 'TFormA.FormShow: FormB.dfm NOT listed';
  ID_ORPHAN = 'control: unknown root class (Orphan.dfm) kept';
  FORMS: array[0..1] of string = ('A', 'B');
  ID_B_ONLY = 'TFormB.FormShow: FormB.dfm listed, FormA / FormA2 not';

/// <summary>The runner's callers list: the dfm names of the "- ...\Name.dfm:" lines of a context md answer, comma-joined.</summary>
function DfmCallers(const pText: string): string;
begin
  Result:= '';
  for var M: TMatch in TRegEx.Matches(pText, '^- .*?\\(\w+)\.dfm:', [roMultiLine]) do
    Result:= Result + (if Result = '' then '' else ',') + M.Groups[1].Value;
end;

procedure TDLT4cs6Gh15Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs6gh15');
  try
    for var X: string in FORMS do
    begin
      Fx.Put('fx\Form' + X + '.pas', TT4cs6.Src(['unit Form' + X + ';', 'interface', 'uses Forms;', 'type', '  TForm' + X + ' = class(TForm)',
        '    procedure FormShow(Sender: TObject);', '  end;', 'implementation', '{$R *.dfm}',
        'procedure TForm' + X + '.FormShow(Sender: TObject); begin end;', 'end.']));
      Fx.Put('fx\Form' + X + '.dfm', TT4cs6.Src(['object Form' + X + ': TForm' + X, '  Left = 0', '  Top = 0', '  Caption = ''Form' + X + '''',
        '  OnShow = FormShow', 'end']));
    end;
    Fx.Put('fx\FormA2.pas', TT4cs6.Src(['unit FormA2;', 'interface', 'uses Forms, FormA;', 'type', '  TFormA2 = class(TFormA)', '  end;', 'implementation',
      '{$R *.dfm}', 'end.']));
    Fx.Put('fx\FormA2.dfm', TT4cs6.Src(['inherited FormA2: TFormA2', '  Caption = ''FormA2''', '  OnShow = FormShow', 'end']));
    Fx.Put('fx\Orphan.dfm', TT4cs6.Src(['object Orphan: TOrphanForm', '  Caption = ''Orphan''', '  OnShow = FormShow', 'end']));
    var Db: string:= Fx.P('fx.sqlite');
    var Idx: Integer:= TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]).ExitCode;
    FRec.Add(ID_INDEXED, (Idx = 0) and FileExists(Db), 'exit ' + IntToStr(Idx));
    var CA: string:= DfmCallers(TT3.Go(Fx, ['context', '--task', 'modify FormA.TFormA.FormShow', '--format', 'md', '--max-callers', '20', '--db', Db]).Both);
    FRec.Add(ID_A_FORMA, TT4cs6.Rx(CA, '\bFormA\b'), CA);
    FRec.Add(ID_A_FORMA2, TT4cs6.Rx(CA, '\bFormA2\b'), CA);
    FRec.Add(ID_A_NOT_B, not TT4cs6.Rx(CA, '\bFormB\b'), CA);
    FRec.Add(ID_ORPHAN, TT4cs6.Rx(CA, '\bOrphan\b'), CA);
    var CB: string:= DfmCallers(TT3.Go(Fx, ['context', '--task', 'modify FormB.TFormB.FormShow', '--format', 'md', '--max-callers', '20', '--db', Db]).Both);
    FRec.Add(ID_B_ONLY, TT4cs6.Rx(CB, '\bFormB\b') and not TT4cs6.Rx(CB, '\bFormA2?\b'), CB);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs6Gh15Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs6Gh15Test.T4cs6Gh15_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs6Gh15_Check', [
    ID_INDEXED,
    ID_A_FORMA,
    ID_A_FORMA2,
    ID_A_NOT_B,
    ID_ORPHAN,
    ID_B_ONLY]);
  TDUnitX.RegisterTestFixture(TDLT4cs6Gh15Test);

end.
