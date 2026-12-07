unit DLT.T4as4.UbaParamModes;

/// <summary>Twin of run_uba_param_modes.ps1: with an index, a bare identifier passed to a var / out parameter is a definition (silent), a const / value parameter is a read (reported), a pointer-typed value parameter stays silent, store-free `lint &lt;file&gt;` is unchanged, and `lint &lt;file&gt; --db` agrees with `lint-all`.</summary>
/// <remarks>Same 13 checks as the runner: one spawned `index` of the two-unit fixture, one `lint-all`, one store-free `lint` and one `lint --db`, all text mode. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uba_param_modes.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4UbaParamModesTest = class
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
    procedure T4ParamModeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4as1.Common,
  DLT.T4as3.Common,
  DLT.T4as4.Common,
  DLT.T4as4.Fixtures;

procedure TDLT4as4UbaParamModesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4parammodes');
  try
    Fx.Put('src\uCallee.pas', TT44Fix.UbaParamModes1);
    Fx.Put('src\uConsumer.pas', TT44Fix.UbaParamModes2);
    TT4.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var Consumer: string:= Fx.P('src\uConsumer.pas');
    var All: TArray<string>:= TT44.Reported(TT4.Go(Fx, ['lint-all', '--db', Fx.Db, '--rules-dir', TT43.Rules, '--quiet']).Both);
    var Shown: string:= TT44.Show(All);
    FRec.Add('A1 a `var` parameter arg is NOT reported', not TT44.Has(All, 'avar'), Shown);
    FRec.Add('A2 an `out` parameter arg is NOT reported', not TT44.Has(All, 'aout'), Shown);
    FRec.Add('C1 CONTROL a `const` parameter arg IS still reported', TT44.Has(All, 'aconst'), Shown);
    FRec.Add('C2 CONTROL a value parameter arg IS still reported', TT44.Has(All, 'aval'), Shown);
    FRec.Add('C3 VACUITY the run reported something at all', Length(All) > 0, 'no findings -- the fixture is measuring nothing');
    FRec.Add('S1 a never-assigned local passed BY VALUE is now reported', TT44.Has(All, 'ybare'), Shown);
    FRec.Add('S2 CONTROL the same local ASSIGNED first is NOT reported', not TT44.Has(All, 'yok'), Shown);
    FRec.Add('S3 a bare arg to a POINTER-typed value parameter stays silent', not TT44.Has(All, 'pbuf'), Shown);
    var Bare: TArray<string>:= TT44.Reported(TT4.Go(Fx, ['lint', Consumer, '--rules-dir', TT43.Rules]).Both);
    FRec.Add('C4 store-free `lint <file>` still reports avar', TT44.Has(Bare, 'avar'), TT44.Show(Bare));
    FRec.Add('C4 store-free `lint <file>` still reports aout', TT44.Has(Bare, 'aout'), TT44.Show(Bare));
    FRec.Add('C4 store-free `lint <file>` still reports aconst', TT44.Has(Bare, 'aconst'), TT44.Show(Bare));
    FRec.Add('C4 store-free `lint <file>` still reports aval', TT44.Has(Bare, 'aval'), TT44.Show(Bare));
    var One: TArray<string>:= TT44.Reported(TT4.Go(Fx, ['lint', Consumer, '--db', Fx.Db, '--rules-dir', TT43.Rules]).Both);
    FRec.Add('C5 `lint <file> --db` agrees with `lint-all`', TT44.Show(One) = Shown, 'lint=' + TT44.Show(One) + '; lint-all=' + Shown);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4UbaParamModesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4UbaParamModesTest.T4ParamModeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4ParamModeCheck', ['A1 a `var` parameter arg is NOT reported', 'A2 an `out` parameter arg is NOT reported', 'C1 CONTROL a `const` parameter arg IS still reported',
    'C2 CONTROL a value parameter arg IS still reported', 'C3 VACUITY the run reported something at all', 'S1 a never-assigned local passed BY VALUE is now reported',
    'S2 CONTROL the same local ASSIGNED first is NOT reported', 'S3 a bare arg to a POINTER-typed value parameter stays silent',
    'C4 store-free `lint <file>` still reports avar', 'C4 store-free `lint <file>` still reports aout', 'C4 store-free `lint <file>` still reports aconst',
    'C4 store-free `lint <file>` still reports aval', 'C5 `lint <file> --db` agrees with `lint-all`']);
  TDUnitX.RegisterTestFixture(TDLT4as4UbaParamModesTest);

end.
