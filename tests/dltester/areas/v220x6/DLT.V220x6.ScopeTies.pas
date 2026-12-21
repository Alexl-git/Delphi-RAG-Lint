unit DLT.V220x6.ScopeTies;

/// <summary>2.2 row X6: three bare-name sites the resolver left unbound or ambiguous although Delphi's scope rules
/// decide them. (b) A routine name declared in several used units, where the LAST unit in uses order that
/// declares the name declares it as a procedural VARIABLE (EurekaLog's ELowLevel.FreeAndNil): the call goes
/// through that variable -- identity only, refs.symbol_id = the variable, no call edge. (c) A bare compiler
/// intrinsic (`Length(S)`, `SetLength`, `Odd`, `Exit`) nothing in scope declares: external_kind 'intrinsic',
/// target `System.@intrinsic.Name`. (d) A parenless overloaded name used as a receiver (`X6Log.Info`) in a unit
/// that declares its OWN `overload` procedures of the name: the used unit's zero-argument function joins the
/// overload set and types the receiver.</summary>
/// <remarks>Fixture tests\fixtures\v220x6. RED on the base (resolver 2.0.0 + X1 + X2): B1 B2 C1 C2 C3 D1 D2 (the base binds the read to the own procedure).
/// Controls (green before and after): BC1 (no variable in scope: the later routine wins, certain), CC1 (a method
/// of the class answers `Insert`), CC2 (an own-unit `Sqr` answers `Sqr`), DC1 (the own overload with the right
/// arity binds). Negatives: BN1 (an unresolved unit after the variable's unit: undecided, the base answer
/// stays), CN1 (a method of a class whose ancestor the index does not hold: `Insert` stays unbound), DN1 (an own
/// routine WITHOUT `overload` hides the used unit's function: stays unbound). Category v220x6.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Uses-order value winners, bare intrinsics and cross-unit overload receivers (2.2 row X6).</summary>
  [TestFixture]
  [Category('v220x6')]
  TDLV220x6ScopeTiesTest = class
  strict private
    FWork: string;
    FDb: string;
    function Site(const pFile: string; pLine: Integer; const pName, pKind: string): string;
  public
    /// <summary>Indexes tests\fixtures\v220x6 into a scratch DB.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>B1 `X6Free(O)` with X6Leaks, X6Rtl (routines) and then X6Low (a variable) in uses: the variable.</summary>
    [Test] procedure B1LaterVariableWinsOverTwoRoutines;
    /// <summary>B2 one routine (X6Leaks) and then the variable (X6Low): the variable, not the certain routine.</summary>
    [Test] procedure B2LaterVariableWinsOverOneRoutine;
    /// <summary>BC1 CONTROL X6Leaks, X6Rtl and no variable: the later routine X6Rtl, certain.</summary>
    [Test] procedure BC1LaterRoutineWins;
    /// <summary>BN1 NEGATIVE an unresolved unit after X6Low may declare the name: the base answer stays.</summary>
    [Test] procedure BN1UnresolvedLaterUnitStaysUndecided;
    /// <summary>C1 `Length(S)`: the intrinsic.</summary>
    [Test] procedure C1BareLengthIsIntrinsic;
    /// <summary>C2 `SetLength(S, N)`: the intrinsic.</summary>
    [Test] procedure C2BareSetLengthIsIntrinsic;
    /// <summary>C3 `Odd(N)` and `Exit`: intrinsics.</summary>
    [Test] procedure C3BareOddAndExitAreIntrinsic;
    /// <summary>CC1 CONTROL `Insert(1)` inside TX6Box binds the method TX6Box.Insert.</summary>
    [Test] procedure CC1MethodAnswersBeforeIntrinsic;
    /// <summary>CC2 CONTROL `Sqr(N)` binds the own unit's Sqr.</summary>
    [Test] procedure CC2OwnRoutineAnswersBeforeIntrinsic;
    /// <summary>CN1 NEGATIVE `Insert(2)` in a class with an ancestor the index does not hold: unbound.</summary>
    [Test] procedure CN1UnknownAncestorStaysUnbound;
    /// <summary>D1 `X6Log.Info` in X6Base (own X6Log overloads): Info binds IX6Logger.Info, certain.</summary>
    [Test] procedure D1CrossUnitOverloadTypesReceiver;
    /// <summary>D2 the receiver read X6Log itself binds X6Logging's zero-argument function, not the own procedure.</summary>
    [Test] procedure D2ReceiverReadBindsUsedUnitFunction;
    /// <summary>DC1 CONTROL `X6Log('own', 1)` binds the own two-argument overload, certain.</summary>
    [Test] procedure DC1OwnOverloadStillBinds;
    /// <summary>DN1 NEGATIVE `X6Hide.Info`: the own X6Hide has no `overload`, so it hides X6Logging's.</summary>
    [Test] procedure DN1NonOverloadOwnRoutineHides;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  UNIT_USE  = 'uX6Use.pas';
  LINE_FREE = 49;
  LINE_LEN  = 50;
  LINE_SETL = 51;
  LINE_SQR  = 52;
  LINE_ODD  = 53;
  LINE_INS1 = 36;
  LINE_INS2 = 41;
  LINE_FREE2 = 14;
  LINE_FREE3 = 18;
  LINE_FREE4 = 17;
  LINE_LOGRCV  = 24;
  LINE_HIDERCV = 25;
  LINE_OWNLOG  = 26;
  INTRINSIC = 'intrinsic|System.@intrinsic.';
  VAR_WINS  = '-|-|X6Low.X6Free|-|-';

{ ek|et|refs.symbol_id qname|edge confidence|edge target qname -- or '<n refs>' when the site is not unique. }
function TDLV220x6ScopeTiesTest.Site(const pFile: string; pLine: Integer; const pName, pKind: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(r.external_kind,''-'') AS ek, COALESCE(r.external_target,''-'') AS et, ' +
    'COALESCE(s.qualified_name,''-'') AS sq, COALESCE(ce.confidence,''-'') AS c, ' +
    'COALESCE(t.qualified_name,''-'') AS tq FROM refs r JOIN files f ON f.id=r.file_id ' +
    'LEFT JOIN symbols s ON s.id=r.symbol_id LEFT JOIN call_edges ce ON ce.ref_id=r.id ' +
    'LEFT JOIN symbols t ON t.id=ce.target_symbol_id ' +
    'WHERE f.path LIKE ''%\' + pFile + ''' AND r.start_line=' + IntToStr(pLine) +
    ' AND r.name_text=''' + pName + ''' AND r.kind=''' + pKind + '''');
  if R.RowCount <> 1 then Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'ek') + '|' + R.Cell(0, 'et') + '|' + R.Cell(0, 'sq') + '|' + R.Cell(0, 'c') + '|' + R.Cell(0, 'tq');
end;

procedure TDLV220x6ScopeTiesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v220x6');
  FDb:= TPath.Combine(FWork, 'v220x6.sqlite');
  Assert.AreEqual(0, TCR.Index(TDLPaths.Repo('tests\fixtures\v220x6'), FDb, FWork).ExitCode, 'index exit');
end;

procedure TDLV220x6ScopeTiesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV220x6ScopeTiesTest.B1LaterVariableWinsOverTwoRoutines;
begin
  var E: string:= Site(UNIT_USE, LINE_FREE, 'X6Free', 'call');
  Assert.IsTrue(E = VAR_WINS, 'X6Free=' + E);
end;

procedure TDLV220x6ScopeTiesTest.B2LaterVariableWinsOverOneRoutine;
begin
  var E: string:= Site('uX6Use4.pas', LINE_FREE4, 'X6Free', 'call');
  Assert.IsTrue(E = VAR_WINS, 'X6Free=' + E);
end;

procedure TDLV220x6ScopeTiesTest.BC1LaterRoutineWins;
begin
  var E: string:= Site('uX6Use2.pas', LINE_FREE2, 'X6Free', 'call');
  Assert.IsTrue(E = '-|-|X6Rtl.X6Free|certain|X6Rtl.X6Free', 'X6Free=' + E);
end;

procedure TDLV220x6ScopeTiesTest.BN1UnresolvedLaterUnitStaysUndecided;
begin
  var E: string:= Site('uX6Use3.pas', LINE_FREE3, 'X6Free', 'call');
  Assert.IsTrue(E = '-|-|X6Leaks.X6Free|certain|X6Leaks.X6Free', 'X6Free=' + E);
end;

procedure TDLV220x6ScopeTiesTest.C1BareLengthIsIntrinsic;
begin
  var E: string:= Site(UNIT_USE, LINE_LEN, 'Length', 'call');
  Assert.IsTrue(E = INTRINSIC + 'Length|-|-|-', 'Length=' + E);
end;

procedure TDLV220x6ScopeTiesTest.C2BareSetLengthIsIntrinsic;
begin
  var E: string:= Site(UNIT_USE, LINE_SETL, 'SetLength', 'call');
  Assert.IsTrue(E = INTRINSIC + 'SetLength|-|-|-', 'SetLength=' + E);
end;

procedure TDLV220x6ScopeTiesTest.C3BareOddAndExitAreIntrinsic;
begin
  var E: string:= Site(UNIT_USE, LINE_ODD, 'Odd', 'call');
  Assert.IsTrue(E = INTRINSIC + 'Odd|-|-|-', 'Odd=' + E);
  E:= Site(UNIT_USE, LINE_ODD, 'Exit', 'call');
  Assert.IsTrue(E = INTRINSIC + 'Exit|-|-|-', 'Exit=' + E);
end;

procedure TDLV220x6ScopeTiesTest.CC1MethodAnswersBeforeIntrinsic;
begin
  var E: string:= Site(UNIT_USE, LINE_INS1, 'Insert', 'call');
  Assert.IsTrue(E = '-|-|uX6Use.TX6Box.Insert|certain|uX6Use.TX6Box.Insert', 'Insert=' + E);
end;

procedure TDLV220x6ScopeTiesTest.CC2OwnRoutineAnswersBeforeIntrinsic;
begin
  var E: string:= Site(UNIT_USE, LINE_SQR, 'Sqr', 'call');
  Assert.IsTrue(E = '-|-|uX6Use.Sqr|certain|uX6Use.Sqr', 'Sqr=' + E);
end;

procedure TDLV220x6ScopeTiesTest.CN1UnknownAncestorStaysUnbound;
begin
  var E: string:= Site(UNIT_USE, LINE_INS2, 'Insert', 'call');
  Assert.IsTrue(E = '-|-|-|-|-', 'Insert=' + E);
end;

procedure TDLV220x6ScopeTiesTest.D1CrossUnitOverloadTypesReceiver;
begin
  var E: string:= Site('X6Base.pas', LINE_LOGRCV, 'Info', 'call');
  Assert.IsTrue(E.EndsWith('|certain|X6Logging.IX6Logger.Info'), 'Info=' + E);
end;

procedure TDLV220x6ScopeTiesTest.D2ReceiverReadBindsUsedUnitFunction;
begin
  var E: string:= Site('X6Base.pas', LINE_LOGRCV, 'X6Log', 'read');
  Assert.IsTrue(E = '-|-|X6Logging.X6Log|certain|X6Logging.X6Log', 'X6Log=' + E);
end;

procedure TDLV220x6ScopeTiesTest.DC1OwnOverloadStillBinds;
begin
  var E: string:= Site('X6Base.pas', LINE_OWNLOG, 'X6Log', 'call');
  Assert.IsTrue(E = '-|-|X6Base.X6Log|certain|X6Base.X6Log', 'X6Log=' + E);
end;

procedure TDLV220x6ScopeTiesTest.DN1NonOverloadOwnRoutineHides;
begin
  var E: string:= Site('X6Base.pas', LINE_HIDERCV, 'Info', 'call');
  Assert.IsTrue(E = '-|-|-|-|-', 'Info=' + E);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220x6ScopeTiesTest);

end.
