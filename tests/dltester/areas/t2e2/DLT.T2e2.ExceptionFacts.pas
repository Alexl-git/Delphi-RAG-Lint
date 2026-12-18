unit DLT.T2e2.ExceptionFacts;

/// <summary>`exception-facts --target / --name` returns the exact handles / raises / reraises rows (type, qualified type, via, line, col) of the raise-handle-types fixture, the trailing-part and qualified-name selectors work, text output has the count line, bad selectors exit 2, a missing DB exits non-zero and an unknown routine answers count 0.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (17 Checks -> 17 tests). The runner's optional baseline-engine arm (F) needs a second engine and is not twinned. A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_exception_facts.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fExceptionFactsTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The fixture indexes with exit 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>--target TypeFacts.Stamp: exact 14 rows.</summary>
    [Test] procedure StampExactRows;
    /// <summary>The count field equals the rows.</summary>
    [Test] procedure StampCountEqualsRows;
    /// <summary>Routine and file are right on every row.</summary>
    [Test] procedure RoutineAndFileOnEveryRow;
    /// <summary>--target Stamp selects the same rows.</summary>
    [Test] procedure TrailingPartSelectsSameRows;
    /// <summary>raise E outside a handler: the param type, via=local.</summary>
    [Test] procedure RaiseOutsideHandlerIsLocal;
    /// <summary>--name ELocal: raise, handler, handler-var raise, param raise.</summary>
    [Test] procedure NameELocalRows;
    /// <summary>--name EAbort: the handler and its stamped reraise.</summary>
    [Test] procedure NameEAbortHandlerAndReraise;
    /// <summary>Bare --name EDup lists both types.</summary>
    [Test] procedure BareNameListsBothEDup;
    /// <summary>Qualified --name ExcB.EDup picks one.</summary>
    [Test] procedure QualifiedNamePicksOne;
    /// <summary>--name Exception lists its own sites only.</summary>
    [Test] procedure NoAncestryForException;
    /// <summary>Text: the action, the type, the via, the count.</summary>
    [Test] procedure TextOutputHasCount;
    /// <summary>Neither selector exits 2.</summary>
    [Test] procedure NoSelectorExitsTwo;
    /// <summary>Both selectors exit 2.</summary>
    [Test] procedure BothSelectorsExitTwo;
    /// <summary>A missing DB exits non-zero.</summary>
    [Test] procedure MissingDbExitsNonZero;
    /// <summary>Control: the comparison fails on the set minus one row.</summary>
    [Test] procedure CompareControlFailsOnMissingRow;
    /// <summary>An unknown routine answers exit 0, count 0.</summary>
    [Test] procedure EmptyAnswerCountZero;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir,
  System.JSON,
  System.StrUtils;

function FieldText(pObj: TJSONObject; const pName: string): string;
begin
  var V: TJSONValue:= pObj.GetValue(pName);
  if (V = nil) or (V is TJSONNull) then
    Exit('');
  Result:= V.Value;
end;

function Facts(const pDb: string; const pSel: array of string; const pFields: array of string; out pCount: Integer; out pBadRoutineFile: Integer; const pRoutine: string = ''): TArray<string>;
begin
  var Args: TArray<string>:= ['exception-facts'];
  for var S: string in pSel do
    Args:= Args + [S];
  Args:= Args + ['--db', pDb, '--json'];
  var Raw: string:= TT2e.Eng(Args).StdOut;
  Result:= [];
  pCount:= -1;
  pBadRoutineFile:= 0;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(Raw.IndexOf('{')));
  try
    // as the runner: ConvertFrom-Json of an empty answer pipes ONE null row into its routine/file filter, so no answer at all counts as a bad row
    if pRoutine <> '' then
      pBadRoutineFile:= 1;
    var O: TJSONObject:= V as TJSONObject;
    if O = nil then
      Exit;
    pCount:= StrToIntDef(FieldText(O, 'count'), -1);
    var A: TJSONArray:= O.GetValue('facts') as TJSONArray;
    if A = nil then
      Exit;
    pBadRoutineFile:= 0;
    for var I: Integer:= 0 to A.Count - 1 do
      begin
        var F: TJSONObject:= A.Items[I] as TJSONObject;
        var Row: string:= '';
        for var N: string in pFields do
          Row:= Row + IfThen(Row = '', '', '|') + FieldText(F, N);
        Result:= Result + [Row];
        if (pRoutine <> '') and ((FieldText(F, 'routine') <> pRoutine) or not FieldText(F, 'file').EndsWith('TypeFacts.pas')) then
          Inc(pBadRoutineFile);
      end;
  finally
    V.Free;
  end;
end;

function SameRows(const pExp, pAct: TArray<string>): Boolean;
begin
  Result:= Length(pExp) = Length(pAct);
  if Result then
    for var I: Integer:= 0 to High(pExp) do
      if (I > High(pAct)) or (pExp[I] <> pAct[I]) then
        Exit(False);
end;

function SortedRows(const pRows: TArray<string>): TArray<string>;
begin
  Result:= Copy(pRows);
  TArray.Sort<string>(Result);
end;

function Join(const pRows: TArray<string>): string;
begin
  Result:= string.Join('; ', pRows);
end;

procedure TDLT2fExceptionFactsTest.SetupFixture;
var
  Db: string;
  Cnt, Bad: Integer;
  Act, Rows, Exp: TArray<string>;
  Ix, Run: TDLRunResult;
  Txt: string;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('excfacts');
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\raise-handle-types')) do
    if F.EndsWith('.pas') or F.EndsWith('.dpr') then
      TFile.Copy(F, TPath.Combine(FWork, ExtractFileName(F)));
  Db:= TPath.Combine(FWork, 'facts.sqlite');
  Ix:= TT2e.Idx(FWork, Db);
  FO.Rec('IndexExitsZero', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
  Exp:= ['handles|ELocal|TypeFacts.ELocal|bound|27|11', 'raises-expr|ELocal|TypeFacts.ELocal|handler|27|27', 'handles|EDup|ExcA.EDup|bound|28|11',
    'raises-expr|Exception||local|28|25', 'handles|EAbort||spelled|29|8', 'reraises|EAbort||handler|29|18', 'handles|EConvertError||spelled|30|11',
    'handles-all||||34|7', 'reraises|||unknown|35|9', 'handles|EArgumentException||spelled|38|11', 'reraises|EArgumentException||handler|41|9',
    'handles|EOnlyA|ExcA.EOnlyA|bound|43|12', 'handles-all||||46|3', 'reraises|||unknown|47|5'];
  Act:= Facts(Db, ['--target', 'TypeFacts.Stamp'], ['action', 'type', 'type_qname', 'via', 'line', 'col'], Cnt, Bad, 'TypeFacts.Stamp');
  FO.Rec('StampExactRows', SameRows(Exp, Act), 'actual=' + Join(Act));
  FO.Rec('StampCountEqualsRows', Cnt = Length(Exp), 'count=' + IntToStr(Cnt));
  FO.Rec('RoutineAndFileOnEveryRow', Bad = 0, 'rows with a wrong routine or file: ' + IntToStr(Bad));
  Rows:= Facts(Db, ['--target', 'Stamp'], ['action', 'type', 'type_qname', 'via', 'line', 'col'], Cnt, Bad);
  FO.Rec('TrailingPartSelectsSameRows', SameRows(Exp, Rows), 'actual=' + Join(Rows));
  Rows:= Facts(Db, ['--target', 'OutsideHandler'], ['action', 'type', 'type_qname', 'via', 'line', 'col'], Cnt, Bad);
  FO.Rec('RaiseOutsideHandlerIsLocal', SameRows(['raises-expr|ELocal|TypeFacts.ELocal|local|53|9'], Rows), Join(Rows));
  Rows:= Facts(Db, ['--name', 'ELocal'], ['action', 'routine', 'line'], Cnt, Bad);
  FO.Rec('NameELocalRows', SameRows(SortedRows(['raises|TypeFacts.Thrower|16', 'raises-expr|TypeFacts.OutsideHandler|53', 'handles|TypeFacts.Stamp|27', 'raises-expr|TypeFacts.Stamp|27']), SortedRows(Rows)), Join(Rows));
  Rows:= Facts(Db, ['--name', 'EAbort'], ['action'], Cnt, Bad);
  FO.Rec('NameEAbortHandlerAndReraise', SameRows(['handles', 'reraises'], Rows), Join(Rows));
  Rows:= SortedRows(Facts(Db, ['--name', 'EDup'], ['type_qname'], Cnt, Bad));
  FO.Rec('BareNameListsBothEDup', SameRows(['ExcA.EDup', 'ExcB.EDup'], Rows), Join(Rows));
  Rows:= Facts(Db, ['--name', 'ExcB.EDup'], ['routine'], Cnt, Bad);
  FO.Rec('QualifiedNamePicksOne', SameRows(['TypeFactsB.ThrowB'], Rows), Join(Rows));
  Rows:= Facts(Db, ['--name', 'Exception'], ['routine'], Cnt, Bad);
  FO.Rec('NoAncestryForException', not (TArray.IndexOf<string>(Rows, 'TypeFacts.Thrower') >= 0) and not (TArray.IndexOf<string>(Rows, 'TypeFactsB.ThrowB') >= 0), Join(Rows));
  Txt:= TT2e.Eng(['exception-facts', '--target', 'TypeFacts.Thrower', '--db', Db]).StdOut;
  FO.Rec('TextOutputHasCount', TRegEx.IsMatch(Txt, 'raises\s+TypeFacts\.ELocal\s+bound\s+TypeFacts\.Thrower') and Txt.Contains('1 exception fact'), Txt);
  Run:= TT2e.Eng(['exception-facts', '--db', Db]);
  FO.Rec('NoSelectorExitsTwo', Run.ExitCode = 2, 'exit=' + IntToStr(Run.ExitCode));
  Run:= TT2e.Eng(['exception-facts', '--target', 'A', '--name', 'B', '--db', Db]);
  FO.Rec('BothSelectorsExitTwo', Run.ExitCode = 2, 'exit=' + IntToStr(Run.ExitCode));
  Run:= TT2e.Eng(['exception-facts', '--target', 'A', '--db', TPath.Combine(FWork, 'none.sqlite')]);
  FO.Rec('MissingDbExitsNonZero', Run.ExitCode <> 0, 'exit=' + IntToStr(Run.ExitCode));
  FO.Rec('CompareControlFailsOnMissingRow', not SameRows(Copy(Exp, 1, Length(Exp) - 1), Act), 'the comparison passed on the set minus one row');
  Rows:= Facts(Db, ['--target', 'NoSuchRoutine'], ['action'], Cnt, Bad);
  FO.Rec('EmptyAnswerCountZero', (Cnt = 0) and (Length(Rows) = 0), 'count=' + IntToStr(Cnt));
end;

procedure TDLT2fExceptionFactsTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fExceptionFactsTest.IndexExitsZero;
begin
  FO.Expect('IndexExitsZero');
end;

procedure TDLT2fExceptionFactsTest.StampExactRows;
begin
  FO.Expect('StampExactRows');
end;

procedure TDLT2fExceptionFactsTest.StampCountEqualsRows;
begin
  FO.Expect('StampCountEqualsRows');
end;

procedure TDLT2fExceptionFactsTest.RoutineAndFileOnEveryRow;
begin
  FO.Expect('RoutineAndFileOnEveryRow');
end;

procedure TDLT2fExceptionFactsTest.TrailingPartSelectsSameRows;
begin
  FO.Expect('TrailingPartSelectsSameRows');
end;

procedure TDLT2fExceptionFactsTest.RaiseOutsideHandlerIsLocal;
begin
  FO.Expect('RaiseOutsideHandlerIsLocal');
end;

procedure TDLT2fExceptionFactsTest.NameELocalRows;
begin
  FO.Expect('NameELocalRows');
end;

procedure TDLT2fExceptionFactsTest.NameEAbortHandlerAndReraise;
begin
  FO.Expect('NameEAbortHandlerAndReraise');
end;

procedure TDLT2fExceptionFactsTest.BareNameListsBothEDup;
begin
  FO.Expect('BareNameListsBothEDup');
end;

procedure TDLT2fExceptionFactsTest.QualifiedNamePicksOne;
begin
  FO.Expect('QualifiedNamePicksOne');
end;

procedure TDLT2fExceptionFactsTest.NoAncestryForException;
begin
  FO.Expect('NoAncestryForException');
end;

procedure TDLT2fExceptionFactsTest.TextOutputHasCount;
begin
  FO.Expect('TextOutputHasCount');
end;

procedure TDLT2fExceptionFactsTest.NoSelectorExitsTwo;
begin
  FO.Expect('NoSelectorExitsTwo');
end;

procedure TDLT2fExceptionFactsTest.BothSelectorsExitTwo;
begin
  FO.Expect('BothSelectorsExitTwo');
end;

procedure TDLT2fExceptionFactsTest.MissingDbExitsNonZero;
begin
  FO.Expect('MissingDbExitsNonZero');
end;

procedure TDLT2fExceptionFactsTest.CompareControlFailsOnMissingRow;
begin
  FO.Expect('CompareControlFailsOnMissingRow');
end;

procedure TDLT2fExceptionFactsTest.EmptyAnswerCountZero;
begin
  FO.Expect('EmptyAnswerCountZero');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fExceptionFactsTest);

end.
