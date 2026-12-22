unit DLT.V230xres23d.HelpersForIn;

/// <summary>2.3 row XRES23D. C: a class helper method called through the TYPE NAME (`TArray.Add&lt;Integer&gt;`,
/// `TArray.Hello`, `TGUID.NewGuid`) binds the helper's method; a helper's method hides a same-named method of the
/// type it helps (`TArray.Contains&lt;Integer&gt;` binds the project helper, never the RTL TArray.Contains). D: the
/// element of a for-in over a library collection reached by a chain (`D.Values`, `D.Keys`, `D` itself,
/// `TList&lt;T&gt;.Create`) types the loop variable. E: a member named through a nested alias to a generic instance
/// (`TItems(P)[I].Key`, TItem = TXrdNode&lt;TKey, TValue&gt;) binds the generic declaration's member.</summary>
/// <remarks>Fixture tests\fixtures\v230xres23d-lib (project index with the platform library DB, read only). Written
/// rule (E): the member SET of a generic declaration is the same for every instantiation, so a member named on a
/// receiver whose generic declaration is known binds whether or not the arguments are concrete; a member's TYPE that
/// names a type parameter types the next step only when the argument is concrete at the site, so a member of the
/// bare parameter (`.Value.Touch` with Value: TValue) never binds. Controls (green before and after): CC1 CC2 DC1 EC1.
/// Negatives: CN1 DN1 EN1 EN2; HN1 HN2 (XRESCHK23: a helper declared in another unit's implementation section is visible
/// to no other unit and hides nothing). Category v230xres23d.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Type-name helper calls, for-in over library collections, nested generic aliases (2.3 row XRES23D).</summary>
  [TestFixture]
  [Category('v230xres23d')]
  TDLV230xres23dTest = class
  strict private
    FWork: string;
    FDb: string;
    FSetupError: string;
    function Site(pLine: Integer; const pName, pKind: string): string;
    function Sym(pLine: Integer; const pName, pKind: string): string;
  public
    /// <summary>Indexes the fixture into a scratch DB with the platform library DB (read only).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>C1 `TArray.Add&lt;Integer&gt;(AI, 1)`: the project helper's Add, certain.</summary>
    [Test] procedure C1HelperGenericMethodThroughTypeName;
    /// <summary>C2 `TArray.Drop&lt;Integer&gt;(AI, 0)`: the project helper's Drop, certain.</summary>
    [Test] procedure C2HelperOnlyMethodThroughTypeName;
    /// <summary>C3 `TArray.Hello`: the project helper's non-generic Hello, certain.</summary>
    [Test] procedure C3HelperPlainMethodThroughTypeName;
    /// <summary>C4 `TArray.Contains&lt;Integer&gt;`: the helper hides the RTL TArray.Contains -- the helper's, certain.</summary>
    [Test] procedure C4HelperHidesTypeMember;
    /// <summary>C5 `TGUID.NewGuid`: the library helper System.SysUtils.TGuidHelper.NewGuid.</summary>
    [Test] procedure C5LibraryHelperThroughTypeName;
    /// <summary>CC1 CONTROL `TArray.IndexOf&lt;Integer&gt;`: no helper declares it -- the RTL TArray.IndexOf.</summary>
    [Test] procedure CC1TypeMemberWithoutHelperStaysLibrary;
    /// <summary>CC2 CONTROL `TXrdUtil.Pick&lt;TXrdItem&gt;(AO)`: the project generic method, certain.</summary>
    [Test] procedure CC2ProjectGenericMethodBinds;
    /// <summary>CN1 NEGATIVE `TArray.NoSuch&lt;Integer&gt;`: neither the helper nor TArray declares it.</summary>
    [Test] procedure CN1UndeclaredStaysUnbound;
    /// <summary>D1 `for var S in D.Values do S.Touch`: TXrdItem.Touch, certain.</summary>
    [Test] procedure D1ForInDictionaryValues;
    /// <summary>D2 `for var K in D.Keys do K.ToUpper`: System.SysUtils.TStringHelper.ToUpper.</summary>
    [Test] procedure D2ForInDictionaryKeys;
    /// <summary>D3 `for var P in D do P.Value.Touch`: TXrdItem.Touch, certain.</summary>
    [Test] procedure D3ForInDictionaryPairs;
    /// <summary>D4 `for var L in TList&lt;TXrdItem&gt;.Create do L.Touch`: TXrdItem.Touch, certain.</summary>
    [Test] procedure D4ForInConstructedList;
    /// <summary>DC1 CONTROL `N.Value.Touch` on a concrete project generic record: certain.</summary>
    [Test] procedure DC1ConcreteGenericFieldBinds;
    /// <summary>DN1 NEGATIVE `for var V in D.Values do V.NoSuch`: unbound.</summary>
    [Test] procedure DN1UndeclaredElementMemberStaysUnbound;
    /// <summary>E1 `TItems(FItems)[I].Key`: XrdCases.TXrdNode.Key.</summary>
    [Test] procedure E1NestedGenericAliasField;
    /// <summary>E2 `TItems(FItems)[I].Value`: XrdCases.TXrdNode.Value.</summary>
    [Test] procedure E2NestedGenericAliasFieldValue;
    /// <summary>EC1 CONTROL `PNode(FNode).Key`: XrdCases.TXrdMap.TNode.Key.</summary>
    [Test] procedure EC1PointerCastFieldBinds;
    /// <summary>EN1 NEGATIVE `TItems(FItems)[I].Value.Touch` (Value: TValue, a bare parameter): unbound.</summary>
    [Test] procedure EN1BareParameterThroughAliasStaysUnbound;
    /// <summary>EN2 NEGATIVE `PNode(FNode).Value.Touch` (Value: TValue): unbound.</summary>
    [Test] procedure EN2BareParameterThroughPointerStaysUnbound;
    /// <summary>HN1 NEGATIVE (XRESCHK23) `E.Convert(..)` on a TEncoding instance: dxXMLReader.TEncodingHelper is declared in
    /// that unit's IMPLEMENTATION section, visible to no other unit, so it hides nothing -- System.SysUtils.TEncoding.Convert.</summary>
    [Test] procedure HN1ImplementationHelperDoesNotHideInstanceMember;
    /// <summary>HN2 NEGATIVE (XRESCHK23) `TEncoding.Convert(..)` through the type name: the same implementation-section helper
    /// hides nothing -- System.SysUtils.TEncoding.Convert.</summary>
    [Test] procedure HN2ImplementationHelperDoesNotHideTypeNameMember;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 XRES23D: the platform library DB lives at this fixed machine path (as v230xres23b); read only
  MSG_LEN = 900;
  UNIT_CASES = 'XrdCases.pas';
  LINE_ALIAS_KEY = 47;
  LINE_PTR_KEY = 48;
  LINE_ALIAS_VALUE = 49;
  LINE_PTR_VALUE = 50;
  LINE_ADD = 60;
  LINE_DROP = 61;
  LINE_PICK = 62;
  LINE_INDEXOF = 63;
  LINE_NOSUCH = 64;
  LINE_VALUES = 65;
  LINE_KEYS = 66;
  LINE_PAIRS = 67;
  LINE_NODE = 68;
  LINE_VNOSUCH = 69;
  LINE_HELLO = 70;
  LINE_LIST = 71;
  LINE_CONTAINS = 73;
  LINE_GUID = 74;
  LINE_ENC_INSTANCE = 76;
  LINE_ENC_TYPE = 77;
  ENC_CONVERT = 'System.SysUtils.TEncoding.Convert';
  KIND_CALL = 'call';
  KIND_MEMBER = 'member-access';
  HELPER = 'XrdHelper.TXrdArrayHelper.';
  TOUCH = '-|certain|XrdCases.TXrdItem.Touch';
  NO_EDGE = '|-|-';
  UNBOUND = '-' + NO_EDGE;

{ external target|edge confidence|edge target qname -- or '<n refs>' when the site is not unique. }
function TDLV230xres23dTest.Site(pLine: Integer; const pName, pKind: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(r.external_target,''-'') AS et, COALESCE(ce.confidence,''-'') AS c, ' +
    'COALESCE(t.qualified_name,''-'') AS tq FROM refs r JOIN files f ON f.id=r.file_id ' +
    'LEFT JOIN call_edges ce ON ce.ref_id=r.id LEFT JOIN symbols t ON t.id=ce.target_symbol_id ' +
    'WHERE f.path LIKE ''%\' + UNIT_CASES + ''' AND r.start_line=' + IntToStr(pLine) +
    ' AND r.name_text=''' + pName + ''' AND r.kind=''' + pKind + '''');
  if R.RowCount <> 1 then Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'et') + '|' + R.Cell(0, 'c') + '|' + R.Cell(0, 'tq');
end;

{ refs.symbol_id's qualified name (a field has no call edge), or '-'; '<n refs>' when the site is not unique. }
function TDLV230xres23dTest.Sym(pLine: Integer; const pName, pKind: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(s.qualified_name,''-'') AS sq FROM refs r JOIN files f ON f.id=r.file_id ' +
    'LEFT JOIN symbols s ON s.id=r.symbol_id ' +
    'WHERE f.path LIKE ''%\' + UNIT_CASES + ''' AND r.start_line=' + IntToStr(pLine) +
    ' AND r.name_text=''' + pName + ''' AND r.kind=''' + pKind + '''');
  if R.RowCount <> 1 then Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'sq');
end;

procedure TDLV230xres23dTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230xres23d');
  FDb:= TPath.Combine(FWork, 'xrd.sqlite');
  var Ix: TDLRunResult:= TDLEngine.Run(['index', '--project', TDLPaths.Repo('tests\fixtures\v230xres23d-lib\XrdLib.dpr'),
    '--db', FDb, '--library-db', LIBRARY_DB], FWork);
  if not TFile.Exists(FDb) then
    FSetupError:= 'library index made no db: ' + Copy(Ix.StdOut + Ix.StdErr, 1, MSG_LEN);
end;

procedure TDLV230xres23dTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV230xres23dTest.C1HelperGenericMethodThroughTypeName;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('-|certain|' + HELPER + 'Add', Site(LINE_ADD, 'Add', KIND_MEMBER), 'TArray.Add<Integer>');
end;

procedure TDLV230xres23dTest.C2HelperOnlyMethodThroughTypeName;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('-|certain|' + HELPER + 'Drop', Site(LINE_DROP, 'Drop', KIND_MEMBER), 'TArray.Drop<Integer>');
end;

procedure TDLV230xres23dTest.C3HelperPlainMethodThroughTypeName;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('-|certain|' + HELPER + 'Hello', Site(LINE_HELLO, 'Hello', KIND_CALL), 'TArray.Hello');
end;

procedure TDLV230xres23dTest.C4HelperHidesTypeMember;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('-|certain|' + HELPER + 'Contains', Site(LINE_CONTAINS, 'Contains', KIND_MEMBER),
    'TArray.Contains<Integer>');
end;

procedure TDLV230xres23dTest.C5LibraryHelperThroughTypeName;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('System.SysUtils.TGuidHelper.NewGuid' + NO_EDGE, Site(LINE_GUID, 'NewGuid', KIND_CALL), 'TGUID.NewGuid');
end;

procedure TDLV230xres23dTest.CC1TypeMemberWithoutHelperStaysLibrary;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('System.Generics.Collections.TArray.IndexOf' + NO_EDGE, Site(LINE_INDEXOF, 'IndexOf', KIND_MEMBER),
    'TArray.IndexOf<Integer>');
end;

procedure TDLV230xres23dTest.CC2ProjectGenericMethodBinds;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('-|certain|XrdHelper.TXrdUtil.Pick', Site(LINE_PICK, 'Pick', KIND_MEMBER), 'TXrdUtil.Pick');
end;

procedure TDLV230xres23dTest.CN1UndeclaredStaysUnbound;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(UNBOUND, Site(LINE_NOSUCH, 'NoSuch', KIND_MEMBER), 'TArray.NoSuch<Integer>');
end;

procedure TDLV230xres23dTest.D1ForInDictionaryValues;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(TOUCH, Site(LINE_VALUES, 'Touch', KIND_CALL), 'S.Touch');
end;

procedure TDLV230xres23dTest.D2ForInDictionaryKeys;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('System.SysUtils.TStringHelper.ToUpper' + NO_EDGE, Site(LINE_KEYS, 'ToUpper', KIND_CALL), 'K.ToUpper');
end;

procedure TDLV230xres23dTest.D3ForInDictionaryPairs;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(TOUCH, Site(LINE_PAIRS, 'Touch', KIND_CALL), 'P.Value.Touch');
end;

procedure TDLV230xres23dTest.D4ForInConstructedList;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(TOUCH, Site(LINE_LIST, 'Touch', KIND_CALL), 'L.Touch');
end;

procedure TDLV230xres23dTest.DC1ConcreteGenericFieldBinds;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(TOUCH, Site(LINE_NODE, 'Touch', KIND_CALL), 'N.Value.Touch');
end;

procedure TDLV230xres23dTest.DN1UndeclaredElementMemberStaysUnbound;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(UNBOUND, Site(LINE_VNOSUCH, 'NoSuch', KIND_CALL), 'V.NoSuch');
end;

procedure TDLV230xres23dTest.E1NestedGenericAliasField;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('XrdCases.TXrdNode.Key', Sym(LINE_ALIAS_KEY, 'Key', KIND_MEMBER), 'TItems(FItems)[I].Key');
end;

procedure TDLV230xres23dTest.E2NestedGenericAliasFieldValue;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('XrdCases.TXrdNode.Value', Sym(LINE_ALIAS_VALUE, 'Value', KIND_MEMBER), 'TItems(FItems)[I].Value');
end;

procedure TDLV230xres23dTest.EC1PointerCastFieldBinds;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('XrdCases.TXrdMap.TNode.Key', Sym(LINE_PTR_KEY, 'Key', KIND_MEMBER), 'PNode(FNode).Key');
end;

procedure TDLV230xres23dTest.EN1BareParameterThroughAliasStaysUnbound;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(UNBOUND, Site(LINE_ALIAS_VALUE, 'Touch', KIND_CALL), 'TItems(FItems)[I].Value.Touch');
end;

procedure TDLV230xres23dTest.EN2BareParameterThroughPointerStaysUnbound;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(UNBOUND, Site(LINE_PTR_VALUE, 'Touch', KIND_CALL), 'PNode(FNode).Value.Touch');
end;

procedure TDLV230xres23dTest.HN1ImplementationHelperDoesNotHideInstanceMember;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(ENC_CONVERT + NO_EDGE, Site(LINE_ENC_INSTANCE, 'Convert', KIND_MEMBER), 'E.Convert');
end;

procedure TDLV230xres23dTest.HN2ImplementationHelperDoesNotHideTypeNameMember;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(ENC_CONVERT + NO_EDGE, Site(LINE_ENC_TYPE, 'Convert', KIND_MEMBER), 'TEncoding.Convert');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230xres23dTest);
end.
