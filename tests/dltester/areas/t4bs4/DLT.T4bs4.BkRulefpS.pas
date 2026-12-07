unit DLT.T4bs4.BkRulefpS;

/// <summary>Twin of run_v152_BK-RULEFP-S.ps1: BK-RULEFP-S false-positive fixes: used-before-assignment ignores an `on E:` read before a later inline var E (B02) and dfm-duplicate-binding reads assignment targets from the paired unit AST (B35), each with a must-fire control.</summary>
/// <remarks>Same 7 checks as the runner (one test per Check line). B02 lints the checked-in tests\lint fixture in place (cwd = its folder); the B35 forms and units are written under the scratch folder. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-RULEFP-S.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4BkRulefpSTest = class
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
    procedure T1BkRulefpSCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;


procedure TDLT4bs4BkRulefpSTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4bks');
  try
    var Hits: TFunc<string, string, TArray<Integer>>:=
      function(pFile, pRule: string): TArray<Integer>
      begin
        Result:= nil;
        Fx.Cwd:= TPath.GetDirectoryName(pFile);
        for var F: TS4Find in TT4s.Parse(TT3.Go(Fx, ['lint', pFile, '--json', '--rule', pRule]).StdOut, pRule) do
          Result:= Result + [F.Line];
      end;
    var Has: TFunc<TArray<Integer>, Integer, Boolean>:=
      function(pL: TArray<Integer>; pLine: Integer): Boolean
      begin
        Result:= False;
        for var L: Integer in pL do
          if L = pLine then
            Result:= True;
      end;
    var H: TArray<Integer>:= Hits(TT4s.Repo('tests\lint\used-before-assignment-on-e-inline-var.pas'), 'used-before-assignment');
    FRec.Add('B02 positive control: plain unassigned local (line 37) fires', Has(H, 37));  // dl:ok large-magic-number@b922, magic-literal@b922 -- REVIEWED 2026-12-06 DTEST4B: expected fixture value copied from the runner check; REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('B02 `on E:` read (line 27) before a later inline var E is silent', not Has(H, 27));  // dl:ok large-magic-number@c749, magic-literal@c749 -- REVIEWED 2026-12-06 DTEST4B: expected fixture value copied from the runner check; REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    var Form: string:= 'object Form1: TForm1'#10'  object dsA: TDataSource'#10'    DataSet = tblA'#10'  end'#10'  object tblA: TFDTable'#10'  end'#10'  object edtA: TDBEdit'#10'    DataSource = dsA'#10'    DataField = ''Fld'''#10'  end'#10'  object edtB: TDBEdit'#10'    DataSource = dsA'#10'    DataField = ''Fld'''#10'  end'#10'end'#10;
    var MakeUnit: TFunc<string, string, string>:=
      function(pName, pBody: string): string
      begin
        Fx.Put(pName + '\' + pName + '.dfm', Form);
        Fx.Put(pName + '\' + pName + '.pas', 'unit ' + pName + ';'#10#10'interface'#10#10'type'#10'  TForm1 = class'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'procedure Rebind;'#10'begin'#10 + pBody + 'end;'#10#10'end.'#10);
        Result:= Fx.P(pName + '\' + pName + '.pas');
      end;
    var Dup: string:= 'dfm-duplicate-binding';
    FRec.Add('B35 positive control: no assignment -> duplicate fires', Length(Hits(MakeUnit('FxNone', '  Beep;'#10), Dup)) = 1);
    FRec.Add('B35 bare edtB.DataField := silences', Length(Hits(MakeUnit('FxBare', '  edtB.DataField:= ''X'';'#10), Dup)) = 0);
    FRec.Add('B35 Self.edtB.DataField := silences', Length(Hits(MakeUnit('FxSelf', '  Self.edtB.DataField:= ''X'';'#10), Dup)) = 0);
    FRec.Add('B35 OtherForm.edtB.DataField := (another instance) does NOT silence', Length(Hits(MakeUnit('FxOther', '  OtherForm.edtB.DataField:= ''X'';'#10), Dup)) = 1);
    FRec.Add('B35 comment / string mentions do NOT silence', Length(Hits(MakeUnit('FxNoise', '  // edtB.DataField:= ''X'';'#10'  Writeln(''edtB.DataField:= 1'');'#10), Dup)) = 1);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4BkRulefpSTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4BkRulefpSTest.T1BkRulefpSCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1BkRulefpSCheck', ['B02 positive control: plain unassigned local (line 37) fires',
    'B02 `on E:` read (line 27) before a later inline var E is silent',
    'B35 positive control: no assignment -> duplicate fires',
    'B35 bare edtB.DataField := silences',
    'B35 Self.edtB.DataField := silences',
    'B35 OtherForm.edtB.DataField := (another instance) does NOT silence',
    'B35 comment / string mentions do NOT silence']);
  TDUnitX.RegisterTestFixture(TDLT4bs4BkRulefpSTest);

end.