unit DLT.V250classconstvis25.ClassConsts;

/// <summary>A class constant carries the visibility of the section it is declared in: query find --no-docs --public`r
/// leaves out a private, strict private or protected class constant and still lists a public one; unused-private-member
/// reports an unused private class constant and not a public one; a typed class constant keeps its 'typed' marker after
/// the visibility; proptree hides a private class constant even when a public member precedes it.</summary>
/// <remarks>Fixture written inline (FxCv.pas). The index stored no visibility on a class constant (modifiers '' or
/// 'typed'; fields, methods and, since MISSINGDOCALIAS25, nested types got one), so the public-only filter listed a private
/// constant, unused-private-member never saw one as private, and PropTree guessed a constant's visibility from the nearest preceding sibling.
/// The fix stamps the enclosing section's visibility on a class constant at extraction (a typed one becomes
/// '&lt;visibility&gt; typed') and the readers that took the whole modifiers value as a visibility read it through
/// VisibilityOfModifiers. Category v250classconstvis25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>Class constant visibility: extraction, missing-doc and proptree.</summary>
  [TestFixture]
  [Category('v250classconstvis25')]
  TDLV250classconstvis25ClassConstsTest = class
  strict private
    FFx: TT4e7Fx;
    FFind: string;
    FUnused: string;
    FMods: string;
    FTree: TC4Res;
  public
    /// <summary>Writes the fixture, indexes it, runs query find --no-docs --public, lint --rule unused-private-member,
    /// a modifiers query and proptree once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>An untyped constant in a `private const` section is not listed as public.</summary>
    [Test] procedure PrivateConstSkipped;
    /// <summary>A typed constant in a `strict private` section followed by `const` is not listed as public.</summary>
    [Test] procedure StrictPrivateTypedConstSkipped;
    /// <summary>A constant in a `protected const` section is not listed as public.</summary>
    [Test] procedure ProtectedConstSkipped;
    /// <summary>Positive control: an undocumented public class constant is listed.</summary>
    [Test] procedure PublicConstStillReported;
    /// <summary>Positive control: an undocumented public typed class constant is listed.</summary>
    [Test] procedure PublicTypedConstStillReported;
    /// <summary>unused-private-member reports the unused private and strict private constants.</summary>
    [Test] procedure UnusedPrivateConstReported;
    /// <summary>Control: unused-private-member leaves the unused public and protected constants alone.</summary>
    [Test] procedure UnusedPublicConstNotReported;
    /// <summary>The index row: a private constant reads 'private', a strict private typed one 'strict private typed'
    /// (the typed marker $IF refuses on survives), a public one 'public'; a strict private class var (a 'var' row,
    /// stamped the same way) reads 'strict private'.</summary>
    [Test] procedure ModifiersStampVisibilityKeepTyped;
    /// <summary>proptree hides private constants that follow a public field and keeps the public one.</summary>
    [Test] procedure PropTreeHidesPrivateConstAfterPublicField;
    /// <summary>VisibilityOfModifiers reads the visibility out of a compound modifiers value.</summary>
    [Test] procedure VisibilityOfModifiersReadsCompound;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DRagLint.Core.Model;

const
  SRC =
    'unit FxCv;'#10 +
    'interface'#10 +
    'type'#10 +
    '  /// <summary>Holder.</summary>'#10 +
    '  TCv = class(TPersistent)'#10 +
    '  public'#10 +
    '    /// <summary>Doc.</summary>'#10 +
    '    FPub: Integer;'#10 +
    '  private const'#10 +
    '    CPrivUntyped = 1;'#10 +
    '  strict private'#10 +
    '    const CStrictTyped: Integer = 2;'#10 +
    '  protected const'#10 +
    '    CProt = 3;'#10 +
    '  strict private class var'#10 +
    '    FStrictCv: Integer;'#10 +
    '  public const'#10 +
    '    CPubUndoc = 4;'#10 +
    '    CPubTypedUndoc: Integer = 5;'#10 +
    '  public'#10 +
    '    /// <summary>Doc.</summary>'#10 +
    '    procedure Foo;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TCv.Foo;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.'#10;

/// <summary>True when the query find output lists the class member pName.</summary>
function Listed(const pOut, pName: string): Boolean;
begin
  Result:= pOut.Contains('.TCv.' + pName + ' ');
end;

/// <summary>True when the lint output names pName in a finding.</summary>
function Reported(const pOut, pName: string): Boolean;
begin
  Result:= pOut.Contains(pName);
end;

/// <summary>The proptree leaf named pPath, or nil.</summary>
function Leaf(pJ: TJSONValue; const pPath: string): TJSONObject;
begin
  Result:= nil;
  if not Assigned(pJ) then Exit;
  for var O: TJSONObject in C4Objs(pJ, 'properties') do
    if SameText(C4Str(O, 'path'), pPath) then Exit(O);
end;

procedure TDLV250classconstvis25ClassConstsTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v250classconstvis25');
  FFx.Put('fx\FxCv.pas', SRC);
  var Ix: TC4Res:= FFx.Run(['index', FFx.P('fx'), '--db', FFx.P('fx.sqlite')]);
  Assert.AreEqual(0, Ix.Code, 'index: ' + Ix.Out);
  FFind:= FFx.Run(['query', 'find', '--no-docs', '--kind', 'const', '--public', '--db', FFx.P('fx.sqlite')]).Out;
  FUnused:= FFx.Run(['lint', FFx.P('fx\FxCv.pas'), '--db', FFx.P('fx.sqlite'), '--rule', 'unused-private-member']).Out;
  FMods:= FFx.Run(['sql', '--db', FFx.P('fx.sqlite'), '--query',
    'SELECT name || ''='' || COALESCE(modifiers, '''') || '';'' AS m FROM symbols WHERE kind IN (''const'', ''field'', ''var'') ' +
    'ORDER BY name']).Out;
  FTree:= FFx.Run(['proptree', '--qname', 'FxCv.TCv', '--min-visibility', 'public', '--format', 'json', '--no-write-back',
    '--db', FFx.P('fx.sqlite')]);
end;

procedure TDLV250classconstvis25ClassConstsTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV250classconstvis25ClassConstsTest.PrivateConstSkipped;
begin
  Assert.IsFalse(Listed(FFind, 'CPrivUntyped'), FFind);
end;

procedure TDLV250classconstvis25ClassConstsTest.StrictPrivateTypedConstSkipped;
begin
  Assert.IsFalse(Listed(FFind, 'CStrictTyped'), FFind);
end;

procedure TDLV250classconstvis25ClassConstsTest.ProtectedConstSkipped;
begin
  Assert.IsFalse(Listed(FFind, 'CProt'), FFind);
end;

procedure TDLV250classconstvis25ClassConstsTest.PublicConstStillReported;
begin
  Assert.IsTrue(Listed(FFind, 'CPubUndoc'), FFind);
end;

procedure TDLV250classconstvis25ClassConstsTest.PublicTypedConstStillReported;
begin
  Assert.IsTrue(Listed(FFind, 'CPubTypedUndoc'), FFind);
end;

procedure TDLV250classconstvis25ClassConstsTest.UnusedPrivateConstReported;
begin
  Assert.IsTrue(Reported(FUnused, 'CPrivUntyped'), FUnused);
  Assert.IsTrue(Reported(FUnused, 'CStrictTyped'), FUnused);
end;

procedure TDLV250classconstvis25ClassConstsTest.UnusedPublicConstNotReported;
begin
  Assert.IsFalse(Reported(FUnused, 'CPubUndoc') or Reported(FUnused, 'CPubTypedUndoc') or Reported(FUnused, 'CProt'), FUnused);
end;

procedure TDLV250classconstvis25ClassConstsTest.ModifiersStampVisibilityKeepTyped;
begin
  Assert.IsTrue(FMods.Contains('CPrivUntyped=private;'), FMods);
  Assert.IsTrue(FMods.Contains('CStrictTyped=strict private typed;'), FMods);
  Assert.IsTrue(FMods.Contains('CProt=protected;'), FMods);
  Assert.IsTrue(FMods.Contains('CPubUndoc=public;'), FMods);
  Assert.IsTrue(FMods.Contains('CPubTypedUndoc=public typed;'), FMods);
  Assert.IsTrue(FMods.Contains('FStrictCv=strict private;'), FMods);
end;

procedure TDLV250classconstvis25ClassConstsTest.PropTreeHidesPrivateConstAfterPublicField;
begin
  Assert.AreEqual(0, FTree.Code, FTree.Out);
  Assert.IsNotNull(Leaf(FTree.J, 'CPubUndoc'), 'public const missing: ' + FTree.Out);
  Assert.IsNotNull(Leaf(FTree.J, 'CPubTypedUndoc'), 'public typed const missing: ' + FTree.Out);
  Assert.IsNull(Leaf(FTree.J, 'CPrivUntyped'), 'private const shown: ' + FTree.Out);
  Assert.IsNull(Leaf(FTree.J, 'CStrictTyped'), 'strict private typed const shown: ' + FTree.Out);
end;

procedure TDLV250classconstvis25ClassConstsTest.VisibilityOfModifiersReadsCompound;
begin
  Assert.AreEqual('private', VisibilityOfModifiers('private typed'));
  Assert.AreEqual('strict private', VisibilityOfModifiers('strict private typed'));
  Assert.AreEqual('strict protected', VisibilityOfModifiers('Strict  Protected'));
  Assert.AreEqual('published', VisibilityOfModifiers('published'));
  Assert.AreEqual('', VisibilityOfModifiers('typed'));
  Assert.AreEqual('', VisibilityOfModifiers('inline'));
  Assert.AreEqual('', VisibilityOfModifiers(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250classconstvis25ClassConstsTest);

end.
