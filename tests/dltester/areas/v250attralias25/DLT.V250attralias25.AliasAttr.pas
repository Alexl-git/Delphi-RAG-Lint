unit DLT.V250attralias25.AliasAttr;

/// <summary>2.5 ATTRALIAS25 (resolver): an attribute ref binds to the class Name or Name + 'Attribute' names, and
/// a type ALIAS of that name (`TestFixtureAttribute = DUnitX.Attributes.TestFixtureAttribute`, as
/// DUnitX.TestFramework re-exports its attributes) is followed to the real class, through an alias chain.
/// An alias of an instantiated generic stays unbound (dcc64 13.2: E2565 "Cannot use parameterized or
/// instantiated type as custom attribute"), an alias of a non-class stays unbound, and an unknown attribute stays
/// unbound (dcc: W1074).</summary>
/// <remarks>One scratch fixture (fx\), written here, indexed by the engine under test into a scratch DB; the bound
/// symbol of each `attribute` ref is read with `sql --json`. A check on an unbound ref also checks the ref exists,
/// so a missing ref never passes as unbound. Controls: a direct attribute class (bound before this change).
/// Category v250attralias25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Attribute refs through type aliases, direct, generic and unknown.</summary>
  [TestFixture]  // dl:ok middle-man -- REVIEWED 2026-12-23 ATTRALIAS25: DLTester twin house shape (TC4Rec recorder + TestCaseProvider), the fixture forwards to the recorder by design
  [Category('v250attralias25')]
  TDLTV250attralias25AliasAttrTest = class
  strict private
    FRec: TC4Rec;
    /// <summary>Records check pId: the attribute ref at pFile:pLine binds pWant ('' = unbound; a missing ref
    /// fails).</summary>
    procedure Expect(pFx: TC4Fx; const pId, pFile: string; pLine: Integer; const pWant: string);
  public
    /// <summary>Writes the fixture, indexes it and reads each attribute ref's bound symbol.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250attralias25Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  CRLF     = #13#10;
  NO_REF   = '<no ref>';
  UNBOUND  = '';
  BASE_FIX = 'uAttrBase.MyFixtureAttribute';

/// <summary>Joins pLines with CRLF (fixture sources are 7-bit ASCII, CRLF).</summary>
function Src(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + CRLF;  // dl:ok concat-in-loop@cde3 -- REVIEWED 2026-12-23 ATTRALIAS25: test helper joins a handful of fixture lines
end;

/// <summary>The qualified name of the symbol the `attribute` ref at pFile:pLine binds; '' when unbound,
/// NO_REF when no such ref was indexed.</summary>
function BoundAt(pFx: TC4Fx; const pFile: string; pLine: Integer): string;
begin
  var R: TTwinRows:= TT3.Sql(pFx, pFx.Db,
    'SELECT COALESCE(s.qualified_name, '''') AS q FROM refs r JOIN files f ON f.id = r.file_id ' +
    'LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = ''attribute'' AND r.start_line = ' +
    IntToStr(pLine) + ' AND f.path LIKE ''%\' + pFile + '''');  // dl:ok sql-like-leading-wildcard@c147 -- REVIEWED 2026-12-23 ATTRALIAS25: a suffix match on the five-file scratch fixture DB; the temp folder prefix is not known here
  if Length(R.Rows) <> 1 then
    Exit(NO_REF);
  Result:= R.Rows[0][0];
end;

procedure TDLTV250attralias25AliasAttrTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250attralias25');
  try
    Fx.Put('fx\uAttrBase.pas', Src(['unit uAttrBase;', 'interface', 'type',
      '  MyFixtureAttribute = class(TCustomAttribute)', '  end;',
      '  DirectAttribute = class(TCustomAttribute)', '  end;',
      '  TGenAttr<T> = class(TCustomAttribute)', '  end;',
      'implementation', 'end.']));
    { uAttr re-exports by alias as DUnitX.TestFramework does; ChainAttribute is an alias of that alias }
    Fx.Put('fx\uAttr.pas', Src(['unit uAttr;', 'interface', 'uses', '  uAttrBase;', 'type',
      '  MyFixtureAttribute = uAttrBase.MyFixtureAttribute;', '  ChainAttribute = MyFixtureAttribute;',
      '  IntGenAttribute = TGenAttr<Integer>;', '  IntAttribute = Integer;',
      'implementation', 'end.']));
    Fx.Put('fx\uUse.pas', Src(['unit uUse;', 'interface', 'uses', '  uAttr;', 'type',
      '  [MyFixture]', '  TA = class', '  end;',
      '  [Chain]', '  TB = class', '  end;',
      '  [Nope]', '  TD = class', '  end;',
      'implementation', 'end.']));
    Fx.Put('fx\uDirect.pas', Src(['unit uDirect;', 'interface', 'uses', '  uAttrBase;', 'type',
      '  [Direct]', '  TE = class', '  end;',
      '  [MyFixture]', '  TF = class', '  end;',
      'implementation', 'end.']));
    { uGen does not compile (E2565 on line 6): neither attribute names a usable class }
    Fx.Put('fx\uGen.pas', Src(['unit uGen;', 'interface', 'uses', '  uAttr;', 'type',
      '  [IntGen]', '  TC = class', '  end;',
      '  [Int]', '  TG = class', '  end;',
      'implementation', 'end.']));
    FRec.Add('index exits 0', TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Fx.Db]).ExitCode = 0);
    Expect(Fx, 'alias_binds: [MyFixture] via uAttr alias binds uAttrBase.MyFixtureAttribute', 'uUse.pas', 6, BASE_FIX);
    Expect(Fx, 'chain_binds: [Chain] alias of an alias binds uAttrBase.MyFixtureAttribute', 'uUse.pas', 9, BASE_FIX);
    Expect(Fx, 'unknown_unbound: [Nope] stays unbound', 'uUse.pas', 12, UNBOUND);
    Expect(Fx, 'direct_ctl: [Direct] binds uAttrBase.DirectAttribute', 'uDirect.pas', 6, 'uAttrBase.DirectAttribute');
    Expect(Fx, 'direct_class_ctl: [MyFixture] in uDirect binds the class', 'uDirect.pas', 9, BASE_FIX);
    Expect(Fx, 'generic_unbound: [IntGen] alias of TGenAttr<Integer> stays unbound (E2565)', 'uGen.pas', 6, UNBOUND);
    Expect(Fx, 'nonclass_unbound: [Int] alias of Integer stays unbound', 'uGen.pas', 9, UNBOUND);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250attralias25AliasAttrTest.Expect(pFx: TC4Fx; const pId, pFile: string; pLine: Integer;
  const pWant: string);
begin
  var Got: string:= BoundAt(pFx, pFile, pLine);
  FRec.Add(pId, SameText(Got, pWant), 'got=' + Got);
end;

procedure TDLTV250attralias25AliasAttrTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250attralias25AliasAttrTest.V250attralias25Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250attralias25Check', ['index exits 0',
    'alias_binds: [MyFixture] via uAttr alias binds uAttrBase.MyFixtureAttribute',
    'chain_binds: [Chain] alias of an alias binds uAttrBase.MyFixtureAttribute',
    'unknown_unbound: [Nope] stays unbound',
    'direct_ctl: [Direct] binds uAttrBase.DirectAttribute',
    'direct_class_ctl: [MyFixture] in uDirect binds the class',
    'generic_unbound: [IntGen] alias of TGenAttr<Integer> stays unbound (E2565)',
    'nonclass_unbound: [Int] alias of Integer stays unbound']);
  TDUnitX.RegisterTestFixture(TDLTV250attralias25AliasAttrTest);

end.
