unit DLT.V250ancestorfield25.NestedTypes;

/// <summary>2.5 row ANCESTORFIELD25: ORACLESPLIT24 moved TLibraryOracle's lookup half (and its nested record
/// TLibCand) into the ancestor TLibraryOracleLookup in another unit and re-aliased `TLibCand =
/// TLibraryOracleLookup.TLibCand` in the descendant. On identical code three findings vanished: two
/// string-equality-comparison on `H.UnitStem` / `T.UnitStem` and one local-only-out-arg on `Hit` passed to the
/// inherited overloaded DeclaringMember. Cause 1 (resolver): a declared type text was resolved in UNIT scope only,
/// so `TAfRec` (two symbols: the ancestor's record and the descendant's alias) and `TAfBase.TAfRec` (a nested
/// type named through its class) stayed unresolved, and `R.Name` was never typed. Cause 2 (flow): a bare call of a
/// METHOD answered its out position only from a same-unit signature, so an inherited method in another unit was
/// pmUnknown.</summary>
/// <remarks>Fixture tests\fixtures\v250ancestorfield25. RED on the base (3ac2f3d6c): X1 X2 X3 (no
/// string-equality-comparison on lines 43 / 63 / 75), X4 (no local-only-out-arg on line 68), X5 (R typed `TAfRec`,
/// no symbol). Controls (green before and after): C1 a field declared in the ancestor (`FTag = APrefix`), C2 / C3 /
/// C4 the same code in ONE class (own nested record, own field, own out call), C5 an inherited non-overloaded out
/// call, N1 no other finding of either rule. Category v250ancestorfield25.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Nested types of an ancestor class and inherited out parameters (2.5 row ANCESTORFIELD25).</summary>
  [TestFixture]
  [Category('v250ancestorfield25')]
  TDLV250ancestorfield25NestedTypesTest = class
  strict private
    FWork: string;
    FDb: string;
    FLint: string;
    function Lines(const pRule: string): string;
    function Fires(const pRule: string; pLine: Integer): Boolean;
  public
    /// <summary>Indexes tests\fixtures\v250ancestorfield25 into a scratch DB and lints AfDesc.pas once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>X1 `R: TAfRec` (the descendant's alias of the ancestor's nested record): `R.Name = APrefix` is a
    /// string comparison.</summary>
    [Test] procedure X1AliasOfAncestorNestedType;
    /// <summary>X2 `R: TAfBase.TAfRec` (the nested type named through its class).</summary>
    [Test] procedure X2QualifiedNestedType;
    /// <summary>X3 a parameter `ACand: TAfRec` of the alias type.</summary>
    [Test] procedure X3AliasTypedParameter;
    /// <summary>X4 `Find(ACand, AName, Hit)`: Find is an inherited OVERLOADED method declared in AfBase; Hit only
    /// receives its out argument.</summary>
    [Test] procedure X4InheritedOverloadOutInOtherUnit;
    /// <summary>X5 ref_types: R (line 43) is typed by the ancestor's record AfBase.TAfBase.TAfRec.</summary>
    [Test] procedure X5LocalTypedByAncestorRecord;
    /// <summary>C1 `FTag = APrefix`, FTag declared in the ancestor class.</summary>
    [Test] procedure C1AncestorFieldUnchanged;
    /// <summary>C2 `R: TOneRec`, the class's own nested record.</summary>
    [Test] procedure C2OwnNestedRecordUnchanged;
    /// <summary>C3 the class's own field.</summary>
    [Test] procedure C3OwnFieldUnchanged;
    /// <summary>C4 the class's own out method.</summary>
    [Test] procedure C4OwnOutUnchanged;
    /// <summary>C5 an inherited non-overloaded out method.</summary>
    [Test] procedure C5InheritedOutUnchanged;
    /// <summary>N1 the exact line sets: no other finding of either rule.</summary>
    [Test] procedure N1ExactLineSets;
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  RULE_SEC  = 'string-equality-comparison';
  RULE_LOOA = 'local-only-out-arg';
  UNIT_DESC = 'AfDesc.pas';
  { AfDesc.pas lines (tests\fixtures\v250ancestorfield25) }
  L_ALIAS_LOCAL   = 43;
  L_ANC_FIELD     = 48;
  L_INH_OUT       = 53;
  L_QUALIFIED     = 63;
  L_OVERLOAD_OUT  = 68;
  L_ALIAS_PARAM   = 75;
  L_OWN_REC       = 89;
  L_OWN_FIELD     = 94;
  L_OWN_OUT       = 99;

{ The lines (ascending, comma-joined) on which pRule fired in AfDesc.pas. }
function TDLV250ancestorfield25NestedTypesTest.Lines(const pRule: string): string;
begin
  Result:= '';
  for var L: string in FLint.Split([#10]) do
  begin
    var P: Integer:= Pos(UNIT_DESC + ':', L);
    if (P = 0) or not ContainsText(L, '] ' + pRule + ':') then Continue;
    var Rest: string:= Copy(L, P + Length(UNIT_DESC) + 1, MaxInt);
    var Line: string:= Copy(Rest, 1, Pos(':', Rest) - 1);
    Result:= if Result = '' then Line else Result + ',' + Line;
  end;
end;

function TDLV250ancestorfield25NestedTypesTest.Fires(const pRule: string; pLine: Integer): Boolean;
begin
  Result:= MatchStr(IntToStr(pLine), Lines(pRule).Split([',']));
end;

procedure TDLV250ancestorfield25NestedTypesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v250ancestorfield25');
  FDb:= TPath.Combine(FWork, 'v250ancestorfield25.sqlite');
  var Src: string:= TDLPaths.Repo('tests\fixtures\v250ancestorfield25');
  Assert.AreEqual(0, TCR.Index(Src, FDb, FWork).ExitCode, 'index exit');
  FLint:= TDLEngine.Run(['lint', TPath.Combine(Src, UNIT_DESC), '--db', FDb,
                         '--enable', RULE_SEC + ',' + RULE_LOOA], FWork).StdOut;
end;

procedure TDLV250ancestorfield25NestedTypesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV250ancestorfield25NestedTypesTest.X1AliasOfAncestorNestedType;
begin
  Assert.IsTrue(Fires(RULE_SEC, L_ALIAS_LOCAL), 'SEC lines=' + Lines(RULE_SEC));
end;

procedure TDLV250ancestorfield25NestedTypesTest.X2QualifiedNestedType;
begin
  Assert.IsTrue(Fires(RULE_SEC, L_QUALIFIED), 'SEC lines=' + Lines(RULE_SEC));
end;

procedure TDLV250ancestorfield25NestedTypesTest.X3AliasTypedParameter;
begin
  Assert.IsTrue(Fires(RULE_SEC, L_ALIAS_PARAM), 'SEC lines=' + Lines(RULE_SEC));
end;

procedure TDLV250ancestorfield25NestedTypesTest.X4InheritedOverloadOutInOtherUnit;
begin
  Assert.IsTrue(Fires(RULE_LOOA, L_OVERLOAD_OUT), 'LOOA lines=' + Lines(RULE_LOOA));
end;

procedure TDLV250ancestorfield25NestedTypesTest.X5LocalTypedByAncestorRecord;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(rt.type_qname,''-'') AS q FROM refs r JOIN files f ON f.id=r.file_id ' +
    'LEFT JOIN ref_types rt ON rt.ref_id=r.id ' +
    'WHERE f.path LIKE ''%\' + UNIT_DESC + ''' AND r.start_line=' + IntToStr(L_ALIAS_LOCAL) + ' AND r.name_text=''R'' AND r.kind=''read''');  // dl:ok sql-like-leading-wildcard@9ce1 -- REVIEWED 2026-12-23 ANCESTORFIELD25: a scratch fixture DB of two files; the stored path is absolute under a temp folder, only its tail is known
  Assert.AreEqual(1, R.RowCount, 'one R read on line 43');
  Assert.AreEqual('AfBase.TAfBase.TAfRec', R.Cell(0, 'q'));
end;

procedure TDLV250ancestorfield25NestedTypesTest.C1AncestorFieldUnchanged;
begin
  Assert.IsTrue(Fires(RULE_SEC, L_ANC_FIELD), 'SEC lines=' + Lines(RULE_SEC));
end;

procedure TDLV250ancestorfield25NestedTypesTest.C2OwnNestedRecordUnchanged;
begin
  Assert.IsTrue(Fires(RULE_SEC, L_OWN_REC), 'SEC lines=' + Lines(RULE_SEC));
end;

procedure TDLV250ancestorfield25NestedTypesTest.C3OwnFieldUnchanged;
begin
  Assert.IsTrue(Fires(RULE_SEC, L_OWN_FIELD), 'SEC lines=' + Lines(RULE_SEC));
end;

procedure TDLV250ancestorfield25NestedTypesTest.C4OwnOutUnchanged;
begin
  Assert.IsTrue(Fires(RULE_LOOA, L_OWN_OUT), 'LOOA lines=' + Lines(RULE_LOOA));
end;

procedure TDLV250ancestorfield25NestedTypesTest.C5InheritedOutUnchanged;
begin
  Assert.IsTrue(Fires(RULE_LOOA, L_INH_OUT), 'LOOA lines=' + Lines(RULE_LOOA));
end;

procedure TDLV250ancestorfield25NestedTypesTest.N1ExactLineSets;
begin
  Assert.AreEqual('43,48,63,75,89,94', Lines(RULE_SEC), RULE_SEC);
  Assert.AreEqual('53,68,99', Lines(RULE_LOOA), RULE_LOOA);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250ancestorfield25NestedTypesTest);

end.
