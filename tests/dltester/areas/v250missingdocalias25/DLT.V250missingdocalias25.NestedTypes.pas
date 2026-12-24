unit DLT.V250missingdocalias25.NestedTypes;

/// <summary>missing-doc is a public-surface rule: a type alias, record or class nested in a private, strict private or
/// protected section of a class is not reported; the same nested type in a public section, and an undocumented top-level
/// type, still are.</summary>
/// <remarks>Fixture written inline (FxAlias.pas). The index stamped no visibility on a nested TYPE (fields and methods
/// got one), so the rule's public-only SQL could not tell a strict private alias from a public one and asked for a
/// doc-comment on it (LibraryOracle.pas:77-78). The fix stamps the enclosing section's visibility on a nested type.
/// Category v250missingdocalias25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>missing-doc on nested types by section visibility.</summary>
  [TestFixture]
  [Category('v250missingdocalias25')]
  TDLV250missingdocalias25NestedTypesTest = class
  strict private
    FFx: TT4e7Fx;
    FOut: string;
  public
    /// <summary>Writes the fixture, indexes it and runs lint --rule missing-doc once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A strict private alias is not reported.</summary>
    [Test] procedure StrictPrivateAliasSkipped;
    /// <summary>A strict private record is not reported.</summary>
    [Test] procedure StrictPrivateRecordSkipped;
    /// <summary>A private alias is not reported.</summary>
    [Test] procedure PrivateAliasSkipped;
    /// <summary>A protected alias is not reported.</summary>
    [Test] procedure ProtectedAliasSkipped;
    /// <summary>Positive control: an undocumented alias in a public section is reported.</summary>
    [Test] procedure PublicNestedAliasStillReported;
    /// <summary>Positive control: an undocumented top-level type is reported.</summary>
    [Test] procedure TopLevelUndocumentedStillReported;
    /// <summary>Control: a documented class and its documented method are not reported.</summary>
    [Test] procedure DocumentedNotReported;
  end;

implementation

uses
  System.SysUtils;

const
  SRC =
    'unit FxAlias;'#10 +
    'interface'#10 +
    'type'#10 +
    '  /// <summary>Base.</summary>'#10 +
    '  TBase = class'#10 +
    '  end;'#10 +
    '  /// <summary>Holder.</summary>'#10 +
    '  TPublicHolder = class(TBase)'#10 +
    '  strict private type'#10 +
    '    TStrictAlias = TBase;'#10 +
    '    TStrictRec = record'#10 +
    '      A: Integer;'#10 +
    '    end;'#10 +
    '  strict private'#10 +
    '    FX: Integer;'#10 +
    '  private type'#10 +
    '    TPrivAlias = TBase;'#10 +
    '  protected type'#10 +
    '    TProtAlias = TBase;'#10 +
    '  public type'#10 +
    '    TPubAlias = TBase;'#10 +
    '  public'#10 +
    '    /// <summary>Doc.</summary>'#10 +
    '    procedure Foo;'#10 +
    '  end;'#10 +
    '  TPubUndoc = TBase;'#10 +
    'implementation'#10 +
    'procedure TPublicHolder.Foo;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.'#10;

function Reported(const pOut, pName: string): Boolean;
begin
  Result:= pOut.Contains('''' + pName + '''');
end;

procedure TDLV250missingdocalias25NestedTypesTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v250missingdocalias25');
  FFx.Put('fx\FxAlias.pas', SRC);
  var Ix: TC4Res:= FFx.Run(['index', FFx.P('fx'), '--db', FFx.P('fx.sqlite')]);
  Assert.AreEqual(0, Ix.Code, 'index: ' + Ix.Out);
  FOut:= FFx.Run(['lint', FFx.P('fx\FxAlias.pas'), '--db', FFx.P('fx.sqlite'), '--rule', 'missing-doc']).Out;
end;

procedure TDLV250missingdocalias25NestedTypesTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV250missingdocalias25NestedTypesTest.StrictPrivateAliasSkipped;
begin
  Assert.IsFalse(Reported(FOut, 'TStrictAlias'), FOut);
end;

procedure TDLV250missingdocalias25NestedTypesTest.StrictPrivateRecordSkipped;
begin
  Assert.IsFalse(Reported(FOut, 'TStrictRec'), FOut);
end;

procedure TDLV250missingdocalias25NestedTypesTest.PrivateAliasSkipped;
begin
  Assert.IsFalse(Reported(FOut, 'TPrivAlias'), FOut);
end;

procedure TDLV250missingdocalias25NestedTypesTest.ProtectedAliasSkipped;
begin
  Assert.IsFalse(Reported(FOut, 'TProtAlias'), FOut);
end;

procedure TDLV250missingdocalias25NestedTypesTest.PublicNestedAliasStillReported;
begin
  Assert.IsTrue(Reported(FOut, 'TPubAlias'), FOut);
end;

procedure TDLV250missingdocalias25NestedTypesTest.TopLevelUndocumentedStillReported;
begin
  Assert.IsTrue(Reported(FOut, 'TPubUndoc'), FOut);
end;

procedure TDLV250missingdocalias25NestedTypesTest.DocumentedNotReported;
begin
  Assert.IsFalse(Reported(FOut, 'TPublicHolder') or Reported(FOut, 'Foo') or Reported(FOut, 'TBase'), FOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250missingdocalias25NestedTypesTest);

end.
