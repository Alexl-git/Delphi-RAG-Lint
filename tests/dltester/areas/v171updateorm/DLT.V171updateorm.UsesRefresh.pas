unit DLT.V171updateorm.UsesRefresh;

/// <summary>update-orm refreshes the uses clauses of an existing unit with the index (OrmRefreshUses). Every case here is the
/// reduced form of a unit a real run either broke (a wrong unit added) or could not clean (a name wrongly called unknown).</summary>
/// <remarks>In-process; the index is a resolver function in the test. The unit a name resolves to is the answer of a real index.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Wrong additions and wrongly blocked removals of OrmRefreshUses.</summary>
  [TestFixture]
  [Category('v171updateorm')]
  TDLV171UpdateOrmUses = class
  public
    /// <summary>A name the generator's table places in a unit the clause already lists stays there, although the index names another unit (DWORD: a project that compiles a third-party unit with its own DWORD).</summary>
    [Test] procedure ListedUnitOfTheTableWinsOverTheIndex;
    /// <summary>A field of the class declared in the interface section, used in the implementation, adds no unit that happens to declare the same name.</summary>
    [Test] procedure InterfaceFieldUsedInTheImplementationAddsNoUnit;
    /// <summary>A property of the class used in the implementation adds no unit either.</summary>
    [Test] procedure InterfacePropertyUsedInTheImplementationAddsNoUnit;
    /// <summary>`on E: Exception do` is no unknown name: the unused unit goes.</summary>
    [Test] procedure ExceptOnIsAKeyword;
    /// <summary>A constant the unit declares is no unknown name: the unused unit goes.</summary>
    [Test] procedure OwnConstantIsKnown;
    /// <summary>Every name of a parameter list (A, B: T) is declared: the unused unit goes.</summary>
    [Test] procedure ParameterListNamesAreDeclared;
    /// <summary>The first word of a qualified name of a listed unit (Spring.Container.Common.Inject) is no unknown name.</summary>
    [Test] procedure QualifierOfAListedUnitIsKnown;
    /// <summary>A unit name written with blanks around its dots is the same unit: not added a second time.</summary>
    [Test] procedure BlanksInAUnitNameAreTheSameUnit;
    /// <summary>Control: a name that is declared nowhere still adds its unit.</summary>
    [Test] procedure ControlNeededUnitIsStillAdded;
    /// <summary>Control: a name no unit answers still blocks every removal.</summary>
    [Test] procedure ControlUnknownNameStillBlocksRemoval;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.FieldRepo.OrmUses;

const
  CRLF = #13#10;

{ the index of the cases: what a project + library index answered in the real run }
function Answer(const pSymbol: string): string;
begin
  Result:= '';
  if SameText(pSymbol, 'DWORD') then
    Result:= 'ThirdParty.Types'
  else if SameText(pSymbol, 'fnValue') then
    Result:= 'ThirdParty.Functions'
  else if SameText(pSymbol, 'TABLE_NAME') then
    Result:= 'Some.ViewModel'
  else if SameText(pSymbol, 'Exception') then
    Result:= 'System.SysUtils';
end;

{ the unit text after the refresh; pChanges = its change lines joined with ' | ' }
function Refreshed(const pUses, pIntf, pImpl: string; out pChanges: string): string;
var
  Map: TOrmUnitMap;
  Changes: TArray<string>;
begin
  Map:= OrmDefaultUnitMap;
  try
    Result:= OrmRefreshUses('unit uX;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'uses' + CRLF + '  ' + pUses + ';' + CRLF + CRLF +
      pIntf + CRLF + 'implementation' + CRLF + CRLF + pImpl + CRLF + 'end.' + CRLF, Answer, Map, Changes);
    pChanges:= string.Join(' | ', Changes);
  finally
    Map.Free;
  end;
end;

procedure TDLV171UpdateOrmUses.ListedUnitOfTheTableWinsOverTheIndex;
var
  Changes: string;
begin
  Refreshed('Winapi.Windows', 'type T = class F: DWORD; end;', '', Changes);
  Assert.AreEqual('', Changes);
end;

procedure TDLV171UpdateOrmUses.InterfaceFieldUsedInTheImplementationAddsNoUnit;
var
  Changes: string;
begin
  Refreshed('MyHand', 'type T = class fNVALUE: Double; procedure P; end;', 'procedure T.P; begin fNVALUE:= 0; end;', Changes);
  Assert.AreEqual('', Changes);
end;

procedure TDLV171UpdateOrmUses.InterfacePropertyUsedInTheImplementationAddsNoUnit;
var
  Changes: string;
begin
  Refreshed('MyHand', 'type T = class fX: string; procedure P; property TABLE_NAME: string read fX; end;',
    'procedure T.P; begin fX:= TABLE_NAME; end;', Changes);
  Assert.AreEqual('', Changes);
end;

procedure TDLV171UpdateOrmUses.ExceptOnIsAKeyword;
var
  Changes: string;
begin
  Refreshed('System.SysUtils, Data.FmtBcd', 'type T = class end;',
    'procedure P; begin try except on E: Exception do raise; end; end;', Changes);
  Assert.AreEqual('uses -Data.FmtBcd', Changes);
end;

procedure TDLV171UpdateOrmUses.OwnConstantIsKnown;
var
  Changes: string;
begin
  Refreshed('Data.FmtBcd', 'type T = class end;',
    'const' + CRLF + '  FIRST = 1;' + CRLF + '  TABLE_PREFIX = ''TABLE=X'';' + CRLF + '  TYPED: string = ''a'';' + CRLF +
    'function F: string; begin F:= TABLE_PREFIX + TYPED; end;', Changes);
  Assert.AreEqual('uses -Data.FmtBcd', Changes);
end;

procedure TDLV171UpdateOrmUses.ParameterListNamesAreDeclared;
var
  Changes: string;
begin
  Refreshed('Data.FmtBcd', 'type T = class end;',
    'function F(const ATable, AField: string): string; begin F:= ATable + AField; end;', Changes);
  Assert.AreEqual('uses -Data.FmtBcd', Changes);
end;

procedure TDLV171UpdateOrmUses.QualifierOfAListedUnitIsKnown;
var
  Changes, Text: string;
begin
  Text:= Refreshed('Spring.Container.Common, Data.FmtBcd', 'type T = class [Spring.Container.Common.Inject] procedure P; end;',
    'procedure T.P; begin end;', Changes);
  Assert.AreEqual('uses -Data.FmtBcd', Changes);
  Assert.IsTrue(Text.Contains('  Spring.Container.Common;'), Text);
end;

procedure TDLV171UpdateOrmUses.BlanksInAUnitNameAreTheSameUnit;
var
  Changes: string;
begin
  Refreshed('FireDAC.Comp     .Client', 'type T = class F: TFDQuery; end;', '', Changes);
  Assert.AreEqual('', Changes);
end;

procedure TDLV171UpdateOrmUses.ControlNeededUnitIsStillAdded;
var
  Changes, Text: string;
begin
  Text:= Refreshed('MyHand', 'type T = class end;', 'procedure P; var V: DWORD; begin V:= 0; end;', Changes);
  Assert.AreEqual('uses +ThirdParty.Types', Changes);
  Assert.IsTrue(Text.Contains('  ThirdParty.Types;'), Text);
end;

procedure TDLV171UpdateOrmUses.ControlUnknownNameStillBlocksRemoval;
var
  Changes: string;
begin
  Refreshed('Data.FmtBcd', 'type T = class end;', 'procedure P; begin Mystery; end;', Changes);
  Assert.AreEqual('uses ?-Data.FmtBcd (kept: no unit is known for Mystery)', Changes);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171UpdateOrmUses);

end.
