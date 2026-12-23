unit DLT.V250implfield25.Rules;

/// <summary>2.5 IMPLFIELD25: public-writable-field no longer fires on a class declared in the implementation section
/// of a unit (nor on a type nested in one): such a class is invisible outside the unit, so its public fields are no
/// part of any public surface.</summary>
/// <remarks>One fixture unit, one lint-all with the rule enabled. Controls: a public field of an interface-section
/// class, and of a class nested in an interface-section class, is still reported. Category v250implfield25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.Paths,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>One index of one unit, one lint-all.</summary>
  [TestFixture]
  [Category('v250implfield25')]
  TDLV250ImplField25RulesTest = class
  strict private
    FFx : TC4Fx;
    FAll: TArray<TTwinFind>;
    function Hits(const pField: string): Integer;
  public
    /// <summary>Writes the unit, indexes it and runs lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: a public field of an interface-section class is reported.</summary>
    [Test] procedure InterfaceClass_Reported;
    /// <summary>Control: a public field of a class nested in an interface-section class is reported.</summary>
    [Test] procedure InterfaceNested_Reported;
    /// <summary>A public field of an implementation-section class is silent.</summary>
    [Test] procedure ImplClass_Silent;
    /// <summary>A public field of a class nested in an implementation-section class is silent.</summary>
    [Test] procedure ImplNested_Silent;
  end;

implementation

uses
  System.SysUtils;

const
  CR = #13#10;
  FIX_UNIT =
    'unit uFix;' + CR + 'interface' + CR +
    'type' + CR +
    '  TPub = class' + CR + '  public' + CR + '    PubIface: Integer;' + CR +
    '    type TPubIn = class' + CR + '    public' + CR + '      PubIfaceNested: Integer;' + CR + '    end;' + CR +
    '  end;' + CR +
    'implementation' + CR +
    'type' + CR +
    '  THelper = class' + CR + '  public' + CR + '    PubImpl: Integer;' + CR +
    '    type THelperIn = class' + CR + '    public' + CR + '      PubImplNested: Integer;' + CR + '    end;' + CR +
    '  end;' + CR +
    'end.' + CR;

{ TDLV250ImplField25RulesTest }

procedure TDLV250ImplField25RulesTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v250implfield25');
  FFx.Put('src\uFix.pas', FIX_UNIT);
  FFx.Put('empty.json', '{ }');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none', '--quiet']).ExitCode, 'index exit code');
  var R: TDLRunResult:= TTwinKit.Eng(FFx, ['lint-all', '--db', FFx.Db, '--config', FFx.P('empty.json'), '--quiet', '--no-budget',
    '--library-db', 'none', '--enable', 'public-writable-field', '--rules-dir', TDLPaths.Repo('rules'), '--json']);
  Assert.IsFalse(R.StdErr.Contains('FATAL'), R.StdErr);  { a run that dies reports nothing: every _Silent test would pass }
  FAll:= TTwinKit.FindsOf(R.StdOut);
  Assert.IsTrue(Length(FAll) > 0, 'the run reported nothing at all');
end;

procedure TDLV250ImplField25RulesTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV250ImplField25RulesTest.Hits(const pField: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in FAll do
    if (F.Rule = 'public-writable-field') and F.Msg.Contains('"' + pField + '"') then Inc(Result);
end;

procedure TDLV250ImplField25RulesTest.InterfaceClass_Reported;
begin
  Assert.AreEqual(1, Hits('PubIface'));
end;

procedure TDLV250ImplField25RulesTest.InterfaceNested_Reported;
begin
  Assert.AreEqual(1, Hits('PubIfaceNested'));
end;

procedure TDLV250ImplField25RulesTest.ImplClass_Silent;
begin
  Assert.AreEqual(0, Hits('PubImpl'));
end;

procedure TDLV250ImplField25RulesTest.ImplNested_Silent;
begin
  Assert.AreEqual(0, Hits('PubImplNested'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250ImplField25RulesTest);

end.
