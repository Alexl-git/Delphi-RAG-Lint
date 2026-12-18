unit DLT.T2e1.FindCallersJsonOneDocument;

/// <summary>`query find-callers` over two --db stores answers with ONE JSON document (an array of both stores' callers, with --context rows carrying context) and ONE total line in text mode; an empty answer exits 1 and prints [] in --json.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (12 Checks -> 12 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_find_callers_json_one_document.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e1')]
  TDLT2eFindCallersJsonOneDocumentTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Precondition: index A exits 0.</summary>
    [Test] procedure IndexAExitsZero;
    /// <summary>Precondition: index B exits 0.</summary>
    [Test] procedure IndexBExitsZero;
    /// <summary>Two --db, --json: exit 0 with callers.</summary>
    [Test] procedure TwoDbJsonExitsZero;
    /// <summary>ASSERT: stdout is ONE JSON document.</summary>
    [Test] procedure TwoDbJsonOneDocument;
    /// <summary>ASSERT: the document is an array holding BOTH stores' callers.</summary>
    [Test] procedure TwoDbJsonBothStores;
    /// <summary>Control: rows keep the full (rooted) file_path.</summary>
    [Test] procedure ControlRowsKeepFullFilePath;
    /// <summary>ASSERT: --context keeps ONE document, rows carry context.</summary>
    [Test] procedure ContextKeepsOneDocument;
    /// <summary>ASSERT: ONE total line for the whole answer.</summary>
    [Test] procedure TextOneTotalLine;
    /// <summary>ASSERT: the total counts both stores (2 caller(s)).</summary>
    [Test] procedure TextTotalCountsBothStores;
    /// <summary>An empty answer exits 1.</summary>
    [Test] procedure EmptyAnswerExitsOne;
    /// <summary>ASSERT: --json with no hit prints [] -- a document, not nothing.</summary>
    [Test] procedure EmptyJsonPrintsArray;
    /// <summary>Control: --resolved --json already printed [] -- the two paths agree.</summary>
    [Test] procedure ControlResolvedJsonPrintsArray;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  System.JSON;

function Arr(const pText: string): TJSONArray;
begin
  Result:= TJSONObject.ParseJSONValue(pText.Trim) as TJSONArray;
end;

function WithContext(pArr: TJSONArray): Integer;
begin
  Result:= 0;
  for var V: TJSONValue in pArr do
    if (V is TJSONObject) and (TJSONObject(V).GetValue('context') <> nil) and (TJSONObject(V).GetValue('context') is not TJSONNull) then
      Inc(Result);
end;

function Rooted(pArr: TJSONArray): Integer;
begin
  Result:= 0;
  for var V: TJSONValue in pArr do
    if (V is TJSONObject) and TPath.IsPathRooted(TJSONObject(V).GetValue<string>('file_path')) then
      Inc(Result);
end;

procedure TDLT2eFindCallersJsonOneDocumentTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('fcjson');
  var DbA: string:= TPath.Combine(FWork, 'a.sqlite');
  var DbB: string:= TPath.Combine(FWork, 'b.sqlite');
  for var T: string in ['A', 'B'] do
  begin
    var D: string:= TPath.Combine(FWork, T);
    TT2e.Put(TPath.Combine(D, 'u' + T + '.pas'), 'unit u' + T + ';' + sLineBreak + 'interface' + sLineBreak + 'procedure Touch;' + sLineBreak + 'procedure Caller' + T + ';' + sLineBreak +
      'implementation' + sLineBreak + 'procedure Touch;' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak + 'procedure Caller' + T + ';' + sLineBreak + 'begin' + sLineBreak +
      '  Touch;' + sLineBreak + 'end;' + sLineBreak + 'end.' + sLineBreak);
    var Ix: TDLRunResult:= TT2e.Idx(D, if T = 'A' then DbA else DbB);
    FO.Rec('Index' + T + 'ExitsZero', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
  end;
  var R: TDLRunResult:= TT2e.Eng(['query', 'find-callers', '--name', 'Touch', '--json', '--db', DbA, '--db', DbB], FWork);
  FO.Rec('TwoDbJsonExitsZero', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
  var A: TJSONArray:= Arr(R.StdOut);
  try
    FO.Rec('TwoDbJsonOneDocument', A <> nil, 'stdout: ' + R.StdOut);
    FO.Rec('TwoDbJsonBothStores', (A <> nil) and (A.Count = 2), 'stdout: ' + R.StdOut);
    FO.Rec('ControlRowsKeepFullFilePath', (A <> nil) and (Rooted(A) = 2), 'stdout: ' + R.StdOut);
  finally
    A.Free;
  end;
  R:= TT2e.Eng(['query', 'find-callers', '--name', 'Touch', '--json', '--context', '1', '--db', DbA, '--db', DbB], FWork);
  A:= Arr(R.StdOut);
  try
    FO.Rec('ContextKeepsOneDocument', (A <> nil) and (A.Count = 2) and (WithContext(A) = 2), 'stdout: ' + R.StdOut);
  finally
    A.Free;
  end;
  R:= TT2e.Eng(['query', 'find-callers', '--name', 'Touch', '--db', DbA, '--db', DbB], FWork);
  var Totals: TList<string>:= TList<string>.Create;
  try
    for var L: string in R.StdOut.Split([#10]) do
      if TRegEx.IsMatch(L.TrimRight, '^\d+ caller\(s\)( \(.*\))?$') then
        Totals.Add(L.TrimRight);
    FO.Rec('TextOneTotalLine', Totals.Count = 1, 'total lines: ' + string.Join(' | ', Totals.ToArray));
    FO.Rec('TextTotalCountsBothStores', (Totals.Count = 1) and Totals[0].StartsWith('2 caller(s)'), string.Join(' | ', Totals.ToArray));
  finally
    Totals.Free;
  end;
  R:= TT2e.Eng(['query', 'find-callers', '--name', 'NoSuchRoutine', '--json', '--db', DbA, '--db', DbB], FWork);
  FO.Rec('EmptyAnswerExitsOne', R.ExitCode = 1, 'exit=' + IntToStr(R.ExitCode));
  A:= Arr(R.StdOut);
  try
    FO.Rec('EmptyJsonPrintsArray', (A <> nil) and (A.Count = 0), 'stdout: ' + R.StdOut);
  finally
    A.Free;
  end;
  R:= TT2e.Eng(['query', 'find-callers', '--name', 'NoSuchRoutine', '--resolved', '--json', '--db', DbA, '--db', DbB], FWork);
  A:= Arr(R.StdOut);
  try
    FO.Rec('ControlResolvedJsonPrintsArray', (A <> nil) and (A.Count = 0), 'stdout: ' + R.StdOut);
  finally
    A.Free;
  end;
end;

procedure TDLT2eFindCallersJsonOneDocumentTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2eFindCallersJsonOneDocumentTest.IndexAExitsZero;
begin
  FO.Expect('IndexAExitsZero');
end;

procedure TDLT2eFindCallersJsonOneDocumentTest.IndexBExitsZero;
begin
  FO.Expect('IndexBExitsZero');
end;

procedure TDLT2eFindCallersJsonOneDocumentTest.TwoDbJsonExitsZero;
begin
  FO.Expect('TwoDbJsonExitsZero');
end;

procedure TDLT2eFindCallersJsonOneDocumentTest.TwoDbJsonOneDocument;
begin
  FO.Expect('TwoDbJsonOneDocument');
end;

procedure TDLT2eFindCallersJsonOneDocumentTest.TwoDbJsonBothStores;
begin
  FO.Expect('TwoDbJsonBothStores');
end;

procedure TDLT2eFindCallersJsonOneDocumentTest.ControlRowsKeepFullFilePath;
begin
  FO.Expect('ControlRowsKeepFullFilePath');
end;

procedure TDLT2eFindCallersJsonOneDocumentTest.ContextKeepsOneDocument;
begin
  FO.Expect('ContextKeepsOneDocument');
end;

procedure TDLT2eFindCallersJsonOneDocumentTest.TextOneTotalLine;
begin
  FO.Expect('TextOneTotalLine');
end;

procedure TDLT2eFindCallersJsonOneDocumentTest.TextTotalCountsBothStores;
begin
  FO.Expect('TextTotalCountsBothStores');
end;

procedure TDLT2eFindCallersJsonOneDocumentTest.EmptyAnswerExitsOne;
begin
  FO.Expect('EmptyAnswerExitsOne');
end;

procedure TDLT2eFindCallersJsonOneDocumentTest.EmptyJsonPrintsArray;
begin
  FO.Expect('EmptyJsonPrintsArray');
end;

procedure TDLT2eFindCallersJsonOneDocumentTest.ControlResolvedJsonPrintsArray;
begin
  FO.Expect('ControlResolvedJsonPrintsArray');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2eFindCallersJsonOneDocumentTest);

end.
