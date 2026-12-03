unit DLT.CR.ForinNamedIterable;

/// <summary>1.61 EXTFIX (E6 c): a for-in whose iterable is literally named Current, MoveNext or
/// GetEnumerator. The three implied for-in refs bind (the intrinsic over arrays, the enumerator members over
/// a class), `rename` of the enumerator's Current refuses [for-in-site] at the loop token, and renaming the
/// FIELD the loop reads plans the token as an edit, not a refusal.</summary>
/// <remarks>Twin of tests\callresolve\run_forin_named_iterable.ps1 (7 checks -> 7 tests, same
/// expectations; fixtures\forin-named). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_forin_named_iterable.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrForinNamedIterableTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexExit: Integer;
    FRename3: string;
    FRename4: string;
    function RenameOut(const pQName, pTo: string): string;
  public
    /// <summary>Indexes the fixture and runs both renames once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>E1 9 implied refs over arrays named Current / MoveNext / GetEnumerator bind the intrinsic.</summary>
    [Test] procedure E1ArraysBindIntrinsic;
    /// <summary>E2 `for I in Current` (TFnColl): the 3 implied refs bind the enumerator members.</summary>
    [Test] procedure E2ClassEnumeratorBinds;
    /// <summary>E3 rename TFnEnum.Current refused [for-in-site] at uFnColl.pas:27:12.</summary>
    [Test] procedure E3RenameRefusedForInSite;
    /// <summary>NC2 the explicit E.Current at 30:29 is still a planned edit.</summary>
    [Test] procedure Nc2ExplicitCurrentStillEdited;
    /// <summary>NC1 rename the field TFnHost.Current: no for-in-site refusal.</summary>
    [Test] procedure Nc1FieldRenameNoRefusal;
    /// <summary>F1 rename the field TFnHost.Current: 27:12 is an edit, not a refusal.</summary>
    [Test] procedure F1LoopTokenIsFieldEdit;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

const
  IMPLIED_COL = 12;
  ARRAY_REFS = 9;
  CLASS_REFS = 3;
  LOOP_LINE = 27;

function TDLCrForinNamedIterableTest.RenameOut(const pQName, pTo: string): string;
begin
  Result:= TDLEngine.Run(['rename', '--kind', 'symbol', '--name', pQName, '--to', pTo, '--no-compile', '--library-db', 'none',
    '--db', FDb], FWork).Both;
end;

procedure TDLCrForinNamedIterableTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('forinnamed', ['forin-named\System.pas', 'forin-named\pFnRun.dpr', 'forin-named\uFnArr.pas',
    'forin-named\uFnColl.pas'], Src);
  FDb:= TPath.Combine(FWork, 'forin-named.sqlite');
  FIndexExit:= TCR.Index(Src, FDb, FWork).ExitCode;
  FRename3:= RenameOut('uFnColl.TFnEnum.Current', 'Cur');
  FRename4:= RenameOut('uFnColl.TFnHost.Current', 'Coll');
end;

procedure TDLCrForinNamedIterableTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrForinNamedIterableTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TDLCrForinNamedIterableTest.E1ArraysBindIntrinsic;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'select r.name_text n, r.start_line l, coalesce(s.qualified_name,'''') q, coalesce(r.external_target,'''') ext ' +
    'from refs r join files f on f.id = r.file_id left join symbols s on s.id = r.symbol_id ' +
    'where f.path like ''%\uFnArr.pas'' and r.kind in (''call'',''member-access'') and r.receiver_text is not null ' +
    'and r.start_col = ' + IntToStr(IMPLIED_COL) + ' order by r.start_line, r.name_text');
  var Ok: Integer:= 0;
  for var I: Integer:= 0 to R.RowCount - 1 do
    if (R.Cell(I, 'ext') = 'System.@intrinsic.ForIn.' + R.Cell(I, 'n')) and (R.Cell(I, 'q') = '') then
      Inc(Ok);
  Assert.IsTrue((R.RowCount = ARRAY_REFS) and (Ok = ARRAY_REFS), 'refs=' + IntToStr(R.RowCount) + ' intrinsic=' + IntToStr(Ok));
end;

procedure TDLCrForinNamedIterableTest.E2ClassEnumeratorBinds;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'select r.name_text n, r.start_line l, coalesce(s.qualified_name,'''') q, coalesce(r.external_target,'''') ext ' +
    'from refs r join files f on f.id = r.file_id left join symbols s on s.id = r.symbol_id ' +
    'where f.path like ''%\uFnColl.pas'' and r.kind in (''call'',''member-access'') and r.receiver_text is not null ' +
    'and r.start_col = ' + IntToStr(IMPLIED_COL) + ' order by r.start_line, r.name_text');
  var Ok: Integer:= 0;
  for var I: Integer:= 0 to R.RowCount - 1 do
    if R.Cell(I, 'l') = IntToStr(LOOP_LINE) then
    begin
      var Name: string:= R.Cell(I, 'n');
      var Want: string:= if Name = 'GetEnumerator' then 'uFnColl.TFnColl.GetEnumerator'
        else if Name = 'MoveNext' then 'uFnColl.TFnEnum.MoveNext'
        else if Name = 'Current' then 'uFnColl.TFnEnum.Current'
        else '';
      if R.Cell(I, 'q') = Want then
        Inc(Ok);
    end;
  Assert.IsTrue((R.RowCount = CLASS_REFS) and (Ok = CLASS_REFS), 'refs=' + IntToStr(R.RowCount) + ' bound=' + IntToStr(Ok));
end;

procedure TDLCrForinNamedIterableTest.E3RenameRefusedForInSite;
begin
  Assert.IsTrue(TRegEx.IsMatch(FRename3, 'uFnColl\.pas:27:12: refused \[for-in-site\]'), FRename3);
end;

procedure TDLCrForinNamedIterableTest.Nc2ExplicitCurrentStillEdited;
begin
  Assert.IsTrue(TRegEx.IsMatch(FRename3, 'L30:C29\s+Current -> Cur'), FRename3);
end;

procedure TDLCrForinNamedIterableTest.Nc1FieldRenameNoRefusal;
begin
  Assert.IsTrue(not FRename4.Contains('for-in-site') and TRegEx.IsMatch(FRename4, 'L16:C5\s+Current -> Coll'), FRename4);
end;

procedure TDLCrForinNamedIterableTest.F1LoopTokenIsFieldEdit;
begin
  Assert.IsTrue(not TRegEx.IsMatch(FRename4, 'uFnColl\.pas:27:12: refused') and TRegEx.IsMatch(FRename4, 'L27:C12\s+Current -> Coll'), FRename4);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrForinNamedIterableTest);

end.
