unit DLT.T4ds6.V152Dfmbind;

/// <summary>Twin of run_v152_DFMBIND.ps1: dfm-duplicate-binding skips an editor whose DataField (directly or through DataBinding.DataField) the OWNING unit assigns in code; B, C, D and E are the positive controls of A (the rule is on and the fixture shape does fire).</summary>
/// <remarks>All 5 checks (1:1). One form + unit per scratch sub-folder (fixtures\dfmbind_form.dfm.txt, units generated as the runner does); `lint &lt;unit&gt; --json` with the unit folder as the working directory, stdout only. Spawned engine. Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_DFMBIND.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6V152DfmbindTest = class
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
    procedure T1V152DfmbindCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  DLT.T4ds6.Common;

/// <summary>Writes the form and a unit with a Rebind routine holding the given body lines into a scratch sub-folder.</summary>
procedure MakeUnit(pFx: TC4Fx; const pDir, pUnit: string; const pBody: array of string);
begin
  pFx.Put(pDir + '\' + pUnit + '.dfm', TT46.Fix('dfmbind_form.dfm.txt'));
  var Src: string:= 'unit ' + pUnit + ';'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TForm1 = class'#13#10'  end;'#13#10#13#10 +
    'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'procedure Rebind;'#13#10'begin'#13#10;
  for var L: string in pBody do
    Src:= Src + L + #13#10;
  pFx.Put(pDir + '\' + pUnit + '.pas', Src + 'end;'#13#10#13#10'end.'#13#10);
end;

/// <summary>Number of dfm-duplicate-binding findings of one unit, linted with its folder as the working directory.</summary>
function DupCount(pFx: TC4Fx; const pDir, pUnit: string): Integer;
begin
  pFx.Cwd:= pFx.P(pDir);
  Result:= Length(TT3.LinesOf(TT3.Finds(pFx, ['lint', pFx.P(pDir + '\' + pUnit + '.pas')]), 'dfm-duplicate-binding'));
end;

procedure TDLT4ds6V152DfmbindTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6dfmbind');
  try
    MakeUnit(Fx, 'A', 'FxA', ['  edtF1.DataSource:= DS;', '  edtF1.DataField:= Fields[0];', '  edtF2.DataBinding.DataSource:= DS;',
      '  edtF2.DataBinding.DataField:= Fields[1];', '  Self.edtF3.DataField:= Fields[2];']);
    MakeUnit(Fx, 'B', 'FxB', ['  Beep;']);
    MakeUnit(Fx, 'C', 'FxC', ['  Beep;']);
    Fx.Put('C\Other.pas', 'unit Other;'#13#10'interface'#13#10'implementation'#13#10'procedure Rebind2;'#13#10'begin'#13#10 +
      '  edtF1.DataField:= ''X'';'#13#10'  edtF2.DataBinding.DataField:= ''Y'';'#13#10'  edtF3.DataField:= ''Z'';'#13#10'end;'#13#10'end.'#13#10);
    MakeUnit(Fx, 'D', 'FxD', ['  edtF1.DataField:= Fields[0];']);
    MakeUnit(Fx, 'E', 'FxE', ['  // edtF1.DataField:= ''X'';', '  { edtF2.DataBinding.DataField:= ''Y''; }', '  Memo.Add(''edtF3.DataField:= Z'');']);
    var A: Integer:= DupCount(Fx, 'A', 'FxA');
    FRec.Add('A: all editors assigned in code -> silent', A = 0, 'got ' + IntToStr(A));
    var B: Integer:= DupCount(Fx, 'B', 'FxB');
    FRec.Add('B (control): twin without assignments -> 2 findings', B = 2, 'got ' + IntToStr(B));
    var C: Integer:= DupCount(Fx, 'C', 'FxC');
    FRec.Add('C: assignment in ANOTHER unit does not silence -> 2', C = 2, 'got ' + IntToStr(C));
    var D: Integer:= DupCount(Fx, 'D', 'FxD');
    FRec.Add('D: only edtF1 assigned -> edtF2/edtF3 pair still fires (1)', D = 1, 'got ' + IntToStr(D));
    var E: Integer:= DupCount(Fx, 'E', 'FxE');
    FRec.Add('E: assignments in comments/strings do not silence -> 2', E = 2, 'got ' + IntToStr(E));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds6V152DfmbindTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6V152DfmbindTest.T1V152DfmbindCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V152DfmbindCheck', ['A: all editors assigned in code -> silent',
    'B (control): twin without assignments -> 2 findings',
    'C: assignment in ANOTHER unit does not silence -> 2',
    'D: only edtF1 assigned -> edtF2/edtF3 pair still fires (1)',
    'E: assignments in comments/strings do not silence -> 2']);
  TDUnitX.RegisterTestFixture(TDLT4ds6V152DfmbindTest);

end.
