unit DLT.T4ds2.GenericSymbolNames;

/// <summary>Twin of run_generic_symbol_names.ps1: a generic type or method is indexed under its BARE name; the parameter list lives in symbols.generic_params; an ancestor written with type arguments resolves by ARITY before any scope rule (a same-unit generic wins over a used non-generic homonym; no args + two candidates declines; arity counts parameters, not constraint commas); `query --name` strips &lt;...&gt; per dotted segment; a dotted unit name (gn.Dotted) is looked up verbatim first; the impl range of a generic class's method body is stamped.</summary>
/// <remarks>34 runner checks -> 34 tests, 1:1 (ids = the runner's Check names). Six fixture units in tests\dltester\areas\t4ds2\fixtures (gn_*.txt), indexed once into a scratch DB; every engine call is a SPAWNED engine. The sql rows are positional (TT3.Sql maps them onto the columns; a JSON null reads as ''). Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_generic_symbol_names.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2GenericSymbolNamesTest = class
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
    procedure T1GenericCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds2.Common;

const
  IDS: array[0..33] of string = (
    'index exits 0',
    'G1 query --name TList --exact returns BOTH TList rows (bare name)',
    'G1 gnB.TList qualified_name is bare',
    'G1 gnB.TList generic_params = T',
    'G1 record TPair bare, generic_params = "K, V"',
    'G1 interface IRepo bare, generic_params = I',
    'G1 proc type TMapFn bare, generic_params = T',
    'G1 constraint kept as written: TObjectList generic_params = "T: class"',
    'G1 generic METHOD BindAs bare, generic_params = "T: TObject"',
    'G1 no symbol name still carries <',
    'G2 TPlain generic_params is null/empty',
    'G2 SendList overload pair still TWO rows with distinct signatures',
    'G3 gnB.TObjectList edge: ancestor_name=TList, ancestor_type_args=T',
    'G3 gnA.TObjectList edge has NULL type args',
    'G6 gnB.TObjectList -> gnB.TList (not gnA.TList)',
    'G4 gnC.TWithArgs (TObjectList<TPlain>) -> gnB.TObjectList by arity',
    'G5/G9 gnC.TNoArgs (TObjectList, no args) -> gnA.TObjectList, the one without type parameters, as the compiler does',
    'G7 query --name "TList<T>" finds gnB.TList (arity-preferred)',
    'G8 text table shows TPair<K, V>',
    'G8 ancestors climbs TWithArgs -> TObjectList<T: class> -> TList<T>',
    'B2 ancestors --json first hop carries type_args = TPlain',
    'A1 gnB.TRepo generic_params = "T: class, constructor" (as written)',
    'A1 gnB.TImport generic_params = "S: IUnknown; I: IUnknown" (as written)',
    'A2 gnC.TRepoOfPlain (TRepo<TPlain>, 1 arg) -> gnB.TRepo (arity 1, constraint comma ignored)',
    'A3 gnC.TImportOfTwo (TImport<IUnknown, IUnknown>, 2 args) -> gnB.TImport (arity 2, ; separates groups)',
    'A4 control: gnC.TWrongArity (TImport<IUnknown>, 1 arg vs arity 2) stays UNRESOLVED',
    'Q1 query --name "gnB.TBinder.BindAs<T>" returns the METHOD row (gnB.TBinder.BindAs), not the class',
    'Q1 query --name "gnB.TList<T>.Add" returns the METHOD gnB.TList.Add (per-segment strip), not the class',
    'R2 query --name "TList<T>.Add" (no unit) returns the METHOD gnB.TList.Add via the by-name path, not the class',
    'Q2 query --name "gnB.TList<T>" still returns the class gnB.TList',
    'I1 gnB.TList.Add (procedure TList<T>.Add impl) has a non-null impl_start_line',
    'D1 query unit-usage --unit "gn.Dotted" resolves the UNIT by its verbatim dotted name: gnD.pas listed with exports_known:true and referenced:true',
    'D1 query --name "gn.Dotted.TDotted" returns the CLASS gn.Dotted.TDotted (per-segment fallback still reaches it)',
    'control: TPair exists exactly once (delete it from the fixture and G1 goes red)');

/// <summary>The runner's Get-Rows / the by-name queries: `query --name &lt;pName&gt; --json --exact` rows; the JSON holder goes into pKeep (freed by the caller).</summary>
function ByName(pFx: TC4Fx; pKeep: TObjectList<TJSONValue>; const pDb, pName: string): TArray<TJSONObject>;
begin
  var H: TJSONValue;
  Result:= TT4s2.Rows(pFx, ['query', '--name', pName, '--db', pDb, '--json', '--exact'], H);
  pKeep.Add(H);
end;

/// <summary>Whether a row's kind matches the runner's `(?i)class`.</summary>
function IsClass(pRow: TJSONObject): Boolean;
begin
  Result:= TT4s2.Fld(pRow, 'kind').ToLower.Contains('class');
end;

procedure TDLT4ds2GenericSymbolNamesTest.SetupFixture;  // dl:ok cyclomatic-complexity@3c0e -- REVIEWED 2026-12-06 DTEST4D: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds2generic');
  var Keep: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
  try
    for var N: string in ['gnA', 'gnB', 'gnC', 'gn.Dotted', 'gnD'] do
      TT4s2.PutFix(Fx, 'gn_' + N + '.pas.txt', 'src\' + N + '.pas');
    var Db: string:= Fx.P('gn.sqlite');
    FRec.Add(IDS[0], TT4s2.Idx(Fx, Fx.P('src'), Db) = 0, '');

    // G1: bare name + generic_params, every generic kind
    var Tl: TArray<TJSONObject>:= ByName(Fx, Keep, Db, 'TList');
    FRec.Add(IDS[1], Length(Tl) = 2, 'rows=' + IntToStr(Length(Tl)));
    var Gen: TArray<TJSONObject>:= nil;
    var Qn: string:= '';
    for var R: TJSONObject in Tl do
    begin
      Qn:= Qn + (if Qn = '' then '' else ', ') + TT4s2.Fld(R, 'qualified_name');
      if SameText(TT4s2.Fld(R, 'qualified_name'), 'gnB.TList') then
        Gen:= Gen + [R];
    end;
    FRec.Add(IDS[2], Length(Gen) = 1, 'qnames=' + Qn);
    FRec.Add(IDS[3], (Length(Gen) = 1) and (TT4s2.Fld(Gen[0], 'generic_params') = 'T'), '');
    var Pair: TArray<TJSONObject>:= ByName(Fx, Keep, Db, 'TPair');
    FRec.Add(IDS[4], (Length(Pair) = 1) and (TT4s2.Fld(Pair[0], 'generic_params') = 'K, V'), '');
    var Repo: TArray<TJSONObject>:= ByName(Fx, Keep, Db, 'IRepo');
    FRec.Add(IDS[5], (Length(Repo) = 1) and (TT4s2.Fld(Repo[0], 'generic_params') = 'I'), '');
    var Fn: TArray<TJSONObject>:= ByName(Fx, Keep, Db, 'TMapFn');
    FRec.Add(IDS[6], (Length(Fn) = 1) and (TT4s2.Fld(Fn[0], 'generic_params') = 'T'), '');
    var Ol: TArray<TJSONObject>:= nil;
    for var R: TJSONObject in ByName(Fx, Keep, Db, 'TObjectList') do
      if TT4s2.Fld(R, 'qualified_name').ToLower.StartsWith('gnb.') then
        Ol:= Ol + [R];
    FRec.Add(IDS[7], (Length(Ol) = 1) and (TT4s2.Fld(Ol[0], 'generic_params') = 'T: class'), '');
    var Ba: TArray<TJSONObject>:= ByName(Fx, Keep, Db, 'BindAs');
    FRec.Add(IDS[8], (Length(Ba) >= 1) and (TT4s2.Fld(Ba[0], 'generic_params') = 'T: TObject'), 'rows=' + IntToStr(Length(Ba)));
    FRec.Add(IDS[9], TT3.Sql(Fx, Db, 'SELECT COUNT(*) AS n FROM symbols WHERE name LIKE ''%<%'' OR qualified_name LIKE ''%<%''').Cell(0, 'n') = '0', '');  // dl:ok duplicate-code@967c -- REVIEWED 2026-12-06 DTEST4D: parallel check blocks of one runner with the same arrange/assert shape per case, kept 1:1 with the runner checks

    // G2: non-generic rows untouched
    var Pl: TArray<TJSONObject>:= ByName(Fx, Keep, Db, 'TPlain');
    FRec.Add(IDS[10], (Length(Pl) = 1) and (TT4s2.Fld(Pl[0], 'generic_params') = ''), '');
    var Sl: TArray<TJSONObject>:= ByName(Fx, Keep, Db, 'SendList');
    FRec.Add(IDS[11], (Length(Sl) = 2) and (TT4s2.Fld(Sl[0], 'signature') <> TT4s2.Fld(Sl[1], 'signature')), 'rows=' + IntToStr(Length(Sl)));

    // G3: edge carries the type args
    var Edge: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT ta.ancestor_name, ta.ancestor_type_args FROM type_ancestors ta JOIN symbols s ON s.id=ta.symbol_id ' +
      'WHERE s.qualified_name=''gnB.TObjectList'' AND ta.ordinal=0');
    FRec.Add(IDS[12], (Edge.Count = 1) and (Edge.Cell(0, 'ancestor_name') = 'TList') and (Edge.Cell(0, 'ancestor_type_args') = 'T'), '');
    var EdgeNa: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT ta.ancestor_type_args FROM type_ancestors ta JOIN symbols s ON s.id=ta.symbol_id ' +
      'WHERE s.qualified_name=''gnA.TObjectList''');
    FRec.Add(IDS[13], (EdgeNa.Count = 1) and (EdgeNa.Cell(0, 'ancestor_type_args') = ''), '');

    // G6 / G4 / G5: resolution by arity
    const Resolved = 'SELECT ta.ancestor_symbol_id AS id, a.qualified_name AS t FROM type_ancestors ta JOIN symbols s ON s.id=ta.symbol_id ' +
      'LEFT JOIN symbols a ON a.id=ta.ancestor_symbol_id WHERE s.qualified_name=';
    var R6: TTwinRows:= TT3.Sql(Fx, Db, Resolved + '''gnB.TObjectList''');
    FRec.Add(IDS[14], (R6.Count = 1) and (R6.Cell(0, 't') = 'gnB.TList'), 'resolved_to=' + R6.Cell(0, 't'));
    var R4: TTwinRows:= TT3.Sql(Fx, Db, Resolved + '''gnC.TWithArgs''');
    FRec.Add(IDS[15], (R4.Count = 1) and (R4.Cell(0, 't') = 'gnB.TObjectList'), 'resolved_to=' + R4.Cell(0, 't'));
    var R5: TTwinRows:= TT3.Sql(Fx, Db, Resolved + '''gnC.TNoArgs''');
    FRec.Add(IDS[16], (R5.Count = 1) and (R5.Cell(0, 't') = 'gnA.TObjectList'), 'resolved_to=' + R5.Cell(0, 't'));

    // G7 / G8
    var Q7: TArray<TJSONObject>:= ByName(Fx, Keep, Db, 'TList<T>');
    var Hit7: Integer:= 0;
    for var R: TJSONObject in Q7 do
      if TT4s2.Fld(R, 'qualified_name') = 'gnB.TList' then
        Inc(Hit7);
    FRec.Add(IDS[17], (Length(Q7) >= 1) and (Hit7 = 1), 'rows=' + IntToStr(Length(Q7)));
    var Txt: string:= TT3.Go(Fx, ['query', '--name', 'TPair', '--db', Db, '--exact']).StdOut;
    FRec.Add(IDS[18], Txt.Contains('TPair<K, V>'), '');
    var Anc: string:= TT3.Go(Fx, ['query', 'ancestors', '--name', 'TWithArgs', '--db', Db]).StdOut;
    FRec.Add(IDS[19], Anc.Contains('TObjectList<T: class>') and Anc.Contains('TList<T>'), 'out=' + Anc);
    var H2: TJSONValue;
    var AncRows: TArray<TJSONObject>:= TT4s2.Rows(Fx, ['query', 'ancestors', '--name', 'TWithArgs', '--db', Db, '--json'], H2, 'ancestors');
    Keep.Add(H2);
    FRec.Add(IDS[20], (Length(AncRows) >= 1) and (TT4s2.Fld(AncRows[0], 'type_args') = 'TPlain'), '');  // dl:ok duplicate-code@977a -- REVIEWED 2026-12-06 DTEST4D: parallel check blocks of one runner with the same arrange/assert shape per case, kept 1:1 with the runner checks

    // A1..A4: arity counts parameters, not constraint commas
    var RepoT: TArray<TJSONObject>:= ByName(Fx, Keep, Db, 'TRepo');
    FRec.Add(IDS[21], (Length(RepoT) = 1) and (TT4s2.Fld(RepoT[0], 'generic_params') = 'T: class, constructor'), '');
    var Imp: TArray<TJSONObject>:= ByName(Fx, Keep, Db, 'TImport');
    FRec.Add(IDS[22], (Length(Imp) = 1) and (TT4s2.Fld(Imp[0], 'generic_params') = 'S: IUnknown; I: IUnknown'), '');
    var RA: TTwinRows:= TT3.Sql(Fx, Db, Resolved + '''gnC.TRepoOfPlain''');
    FRec.Add(IDS[23], (RA.Count = 1) and (RA.Cell(0, 'id') <> '') and (RA.Cell(0, 't') = 'gnB.TRepo'), 'resolved_to=' + RA.Cell(0, 't'));
    var RB: TTwinRows:= TT3.Sql(Fx, Db, Resolved + '''gnC.TImportOfTwo''');
    FRec.Add(IDS[24], (RB.Count = 1) and (RB.Cell(0, 'id') <> '') and (RB.Cell(0, 't') = 'gnB.TImport'), 'resolved_to=' + RB.Cell(0, 't'));  // dl:ok duplicate-code@73c0 -- REVIEWED 2026-12-06 DTEST4D: parallel check blocks of one runner with the same arrange/assert shape per case, kept 1:1 with the runner checks
    var RC: TTwinRows:= TT3.Sql(Fx, Db, Resolved + '''gnC.TWrongArity''');
    FRec.Add(IDS[25], (RC.Count = 1) and (RC.Cell(0, 'id') = ''), 'id=' + RC.Cell(0, 'id'));

    // Q1 / R2 / Q2: per-segment strip finds the METHOD
    var Q3: TArray<TJSONObject>:= ByName(Fx, Keep, Db, 'gnB.TBinder.BindAs<T>');
    FRec.Add(IDS[26], (Length(Q3) = 1) and (TT4s2.Fld(Q3[0], 'qualified_name') = 'gnB.TBinder.BindAs') and not IsClass(Q3[0]), 'rows=' + IntToStr(Length(Q3)));
    var Q3m: TArray<TJSONObject>:= ByName(Fx, Keep, Db, 'gnB.TList<T>.Add');
    FRec.Add(IDS[27], (Length(Q3m) = 1) and (TT4s2.Fld(Q3m[0], 'qualified_name') = 'gnB.TList.Add') and not IsClass(Q3m[0]), 'rows=' + IntToStr(Length(Q3m)));  // dl:ok duplicate-code@4f0f -- REVIEWED 2026-12-06 DTEST4D: parallel check blocks of one runner with the same arrange/assert shape per case, kept 1:1 with the runner checks
    var Q3n: TArray<TJSONObject>:= ByName(Fx, Keep, Db, 'TList<T>.Add');
    FRec.Add(IDS[28], (Length(Q3n) = 1) and (TT4s2.Fld(Q3n[0], 'qualified_name') = 'gnB.TList.Add') and not IsClass(Q3n[0]), 'rows=' + IntToStr(Length(Q3n)));
    var Q3c: TArray<TJSONObject>:= ByName(Fx, Keep, Db, 'gnB.TList<T>');
    FRec.Add(IDS[29], (Length(Q3c) = 1) and (TT4s2.Fld(Q3c[0], 'qualified_name') = 'gnB.TList') and IsClass(Q3c[0]), 'rows=' + IntToStr(Length(Q3c)));

    // I1: impl range of a generic class's method body
    var Impl: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT impl_start_line FROM symbols WHERE qualified_name=''gnB.TList.Add''');
    FRec.Add(IDS[30], (Impl.Count = 1) and (StrToIntDef(Impl.Cell(0, 'impl_start_line'), 0) > 0), 'impl_start_line=' + Impl.Cell(0, 'impl_start_line'));

    // D1: a dotted unit name is a verbatim name
    var Qd: TDLProcResult:= TT3.Go(Fx, ['query', 'unit-usage', '--unit', 'gn.Dotted', '--db', Db, '--json']);
    var Jd: TJSONValue:= nil;
    var Bd: Integer:= Qd.StdOut.IndexOfAny(['[', '{']);
    if Bd >= 0 then
      Jd:= TJSONObject.ParseJSONValue(Qd.StdOut.Substring(Bd));
    Keep.Add(Jd);
    var RowsD: TArray<TJSONValue>:= nil;
    if Jd is TJSONArray then
      for var V: TJSONValue in TJSONArray(Jd) do
        RowsD:= RowsD + [V];
    var Ok: Boolean:= (Qd.ExitCode = 0) and (Length(RowsD) = 1) and TT4s2.Fld(RowsD[0], 'file').ToLower.EndsWith('\gnd.pas') and
      (TT4s2.Fld(RowsD[0], 'exports_known') = 'true') and (TT4s2.Fld(RowsD[0], 'referenced') = 'true');
    FRec.Add(IDS[31], Ok, 'exit=' + IntToStr(Qd.ExitCode) + ' rows=' + IntToStr(Length(RowsD)));
    var Dc: TArray<TJSONObject>:= ByName(Fx, Keep, Db, 'gn.Dotted.TDotted');
    FRec.Add(IDS[32], (Length(Dc) = 1) and (TT4s2.Fld(Dc[0], 'qualified_name') = 'gn.Dotted.TDotted') and IsClass(Dc[0]), 'rows=' + IntToStr(Length(Dc)));

    // positive control
    FRec.Add(IDS[33], TT3.Sql(Fx, Db, 'SELECT COUNT(*) AS n FROM symbols WHERE name=''TPair''').Cell(0, 'n') = '1', '');
  finally
    Keep.Free;
    Fx.Free;
  end;
end;

procedure TDLT4ds2GenericSymbolNamesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2GenericSymbolNamesTest.T1GenericCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1GenericCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds2GenericSymbolNamesTest);

end.
