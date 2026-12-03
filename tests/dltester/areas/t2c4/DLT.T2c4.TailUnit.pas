unit DLT.T2c4.TailUnit;

/// <summary>`convert-apply` adds every tail unit of a #convert rule whose To type the conversion produced, once
/// (case-insensitive); a rule that converts nothing here adds no tail unit.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_tail_unit.ps1 (10 checks -> 10 tests, same expectations).
/// The fixture is written fresh into a scratch folder; the runs happen once, in order, in the fixture set-up.
/// Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_tail_unit.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4TailUnitTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixture, indexes it and runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TailUnitCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions;

function UsesLine(const pText: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '(?s)\buses\s+(.*?);');
  Result:= (if M.Success then TRegEx.Replace(M.Groups[1].Value, '\s+', ' ') else '<none>');
end;

procedure TDLT2c4TailUnitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2c4tail');
  try
    Fx.Put('LibOld.pas', 'unit LibOld;'#10#10'interface'#10#10'uses'#10'  Classes;'#10#10'type'#10'  TOldBtn = class(TComponent)'#10'  end;'#10'  TUnusedBtn = class(TComponent)'#10'  end;'#10#10'implementation'#10#10'end.'#10);
    Fx.Put('LibNew.pas', 'unit LibNew;'#10#10'interface'#10#10'uses'#10'  Classes;'#10#10'type'#10'  TNewBtn = class(TComponent)'#10'  end;'#10'  TOtherBtn = class(TComponent)'#10'  end;'#10#10'implementation'#10#10'end.'#10);
    Fx.Put('Extra.pas', 'unit Extra;'#10#10'interface'#10#10'implementation'#10#10'end.'#10);
    Fx.Put('Extra2.pas', 'unit Extra2;'#10#10'interface'#10#10'implementation'#10#10'end.'#10);
    var F1: string:= 'unit F1;'#10#10'interface'#10#10'uses'#10'  Classes, LibOld;'#10#10'type'#10'  TF1 = class(TComponent)'#10'    b1: TOldBtn;'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10;
    var Dfm: string:= 'object F1: TF1'#10'  object b1: TOldBtn'#10'  end'#10'end'#10;
    Fx.Put('F1.pas', F1);
    Fx.Put('F1.dfm', Dfm);
    Fx.Put('P.dpr', 'program P;'#10#10'uses'#10'  LibOld, LibNew, Extra, Extra2, F1;'#10#10'begin'#10'end.'#10);
    Fx.Put('a.rules', '#convert TOldBtn -> TNewBtn, LibNew, Extra'#10'#unuse LibOld'#10);
    Fx.Put('b.rules', '#convert TOldBtn -> TNewBtn, LibNew'#10'#unuse LibOld'#10);
    Fx.Put('c.rules', '#convert TOldBtn -> TNewBtn, LibNew, Extra'#10'#convert TUnusedBtn -> TOtherBtn, Extra2'#10'#unuse LibOld'#10);
    Fx.Put('d.rules', '#convert TOldBtn -> TNewBtn, LibNew, extra, Extra'#10'#unuse LibOld'#10);
    Fx.IndexProject(Fx.P('P.dpr'));
    FRec.Add('V', TFile.Exists(Fx.Db));

    var Orig: string:= Fx.Text('F1.pas');
    // dry run
    var R: TC4Res:= Fx.Apply(Fx.P('F1.pas'), Fx.P('a.rules'), []);
    FRec.Add('D1', (R.Code = 0) and C4Rx(R.Out, 'add LibNew') and C4Rx(R.Out, 'add Extra\b'), R.Out);
    FRec.Add('D2', Fx.Text('F1.pas') = Orig);
    // bytes
    R:= Fx.Apply(Fx.P('F1.pas'), Fx.P('a.rules'), ['--apply', '--no-backup', '--no-reindex']);
    var U: string:= UsesLine(Fx.Text('F1.pas'));
    FRec.Add('B1', R.Code = 0, R.Out);
    FRec.Add('B2', C4Rx(U, '\bLibNew\b') and C4Rx(U, '\bExtra\b') and not C4Rx(U, '\bLibOld\b'), U);
    FRec.Add('B3', C4Cnt(Fx.Text('F1.pas'), '\bExtra\b') = 1, Fx.Text('F1.pas'));
    // controls: a fresh unit each time
    Fx.Put('F1.pas', F1);
    Fx.Put('F1.dfm', Dfm);
    Fx.IndexProject(Fx.P('P.dpr'));
    R:= Fx.Apply(Fx.P('F1.pas'), Fx.P('b.rules'), ['--apply', '--no-backup', '--no-reindex']);
    U:= UsesLine(Fx.Text('F1.pas'));
    FRec.Add('C1', C4Rx(U, '\bLibNew\b') and not C4Rx(U, '\bExtra\b'), U + R.Out);
    Fx.Put('F1.pas', F1);
    Fx.Put('F1.dfm', Dfm);
    Fx.IndexProject(Fx.P('P.dpr'));
    R:= Fx.Apply(Fx.P('F1.pas'), Fx.P('c.rules'), ['--apply', '--no-backup', '--no-reindex']);
    U:= UsesLine(Fx.Text('F1.pas'));
    FRec.Add('C2', C4Rx(U, '\bExtra\b') and not C4Rx(U, '\bExtra2\b'), U + R.Out);
    Fx.Put('F1.pas', F1);
    Fx.Put('F1.dfm', Dfm);
    Fx.IndexProject(Fx.P('P.dpr'));
    R:= Fx.Apply(Fx.P('F1.pas'), Fx.P('d.rules'), ['--apply', '--no-backup', '--no-reindex']);
    FRec.Add('C3', C4Cnt(Fx.Text('F1.pas'), '(?i)\bExtra\b') = 1, Fx.Text('F1.pas') + R.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2c4TailUnitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2c4TailUnitTest.TailUnitCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TailUnitCheck', ['V', 'D1', 'D2', 'B1', 'B2', 'B3', 'C1', 'C2', 'C3']);
  TDUnitX.RegisterTestFixture(TDLT2c4TailUnitTest);

end.
