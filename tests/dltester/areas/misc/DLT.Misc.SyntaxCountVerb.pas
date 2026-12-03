unit DLT.Misc.SyntaxCountVerb;

/// <summary>The `syntax-count` verb: per-feature totals (decoys excluded) from --in and from a --db index,
/// --feature filter with --hits line numbers, exit 2 for an unknown feature or a missing source, exit 3 for an
/// unknown flag, and the text form.</summary>
/// <remarks>Twin of tests\query\run_syntax_count_verb.ps1 (11 checks -> 11 tests, same expectations).
/// Category misc.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>run_syntax_count_verb.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscSyntaxCountTest = class
  strict private
    FWork: string;
    FFx: string;
    FDb: string;
    function RunJson(const pArgs: array of string; out pCode: Integer; out pRaw: string): TJSONObject;
    function Totals(pJson: TJSONObject; const pKey: string): Integer;
  public
    /// <summary>Writes the fixture unit and indexes its folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>S1: --in --json exits 0.</summary>
    [Test] procedure InJsonExitsZero;
    /// <summary>S1: totals per feature, decoys excluded.</summary>
    [Test] procedure TotalsPerFeature;
    /// <summary>S1: files_scanned=1, no parse errors.</summary>
    [Test] procedure FilesScannedNoErrors;
    /// <summary>S2: --feature keeps only the named totals.</summary>
    [Test] procedure FeatureFilter;
    /// <summary>S2: --hits lists is-not at line 9.</summary>
    [Test] procedure HitsLine;
    /// <summary>S3: --db reads the index file list (same totals).</summary>
    [Test] procedure DbSameTotals;
    /// <summary>S4: an unknown --feature exits 2 and names it.</summary>
    [Test] procedure UnknownFeatureExitsTwo;
    /// <summary>S4: no --db and no --in exits 2.</summary>
    [Test] procedure NoSourceExitsTwo;
    /// <summary>S5: an unknown flag exits 3 with error[unknown-flag].</summary>
    [Test] procedure UnknownFlagExitsThree;
    /// <summary>S6: the text form has an is-not row with count 1 and Delphi 13.</summary>
    [Test] procedure TextIsNotRow;
    /// <summary>S6: --per-file names the file.</summary>
    [Test] procedure TextPerFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Misc,
  DLT.WorkDir;

const
  WANT_FEATURE: array[0..6] of string = ('if-expr', 'is-not', 'not-in', 'inline-var', 'inline-const', 'anon-method', 'multiline-string');  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1b: the seven feature names of the old runner table
  WANT_COUNT: array[0..6] of Integer = (1, 1, 1, 3, 1, 1, 1);  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1b: expected counts of the old runner table

function TDLMiscSyntaxCountTest.RunJson(const pArgs: array of string; out pCode: Integer; out pRaw: string): TJSONObject;
begin
  var R: TDLRunResult:= TDLEngine.Run(pArgs, FWork);
  pCode:= R.ExitCode;
  pRaw:= R.Both;
  Result:= nil;
  for var L: string in pRaw.Split([#10]) do
    if L.TrimLeft.StartsWith('{') then
    begin
      Result:= TJSONObject.ParseJSONValue(L.Trim) as TJSONObject;
      Break;
    end;
end;

function TDLMiscSyntaxCountTest.Totals(pJson: TJSONObject; const pKey: string): Integer;
begin
  Result:= -1;
  var T: TJSONObject:= pJson.GetValue('totals') as TJSONObject;
  if (T <> nil) and (T.GetValue(pKey) <> nil) then
    Result:= (T.GetValue(pKey) as TJSONNumber).AsInt;
end;

procedure TDLMiscSyntaxCountTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('syntaxcount');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  FFx:= TPath.Combine(Src, 'Fx.pas');
  TMisc.Put(FFx, TMisc.Crlf(['unit Fx;', 'interface', 'implementation', 'procedure X;', 'var a: Integer; o: TObject;', 'begin',
    '  a := if a > 1 then 2 else 3;', '  a := IfThen(a > 1, 2, 3);', '  if o is not TList then a := 1;',
    '  if not (o is TList) then a := 1;', '  if a not in [1, 2] then a := 2;', '  if not (a in [1, 2]) then a := 2;',
    '  var b := 5;', '  const k = 3;', '  var f: TFunc<Integer> := function: Integer begin Result := 1; end;',
    '  var s := ''''''', '    multi', '    '''''';', '  s := '''''''';', 'end;', 'end.']));
  FDb:= TPath.Combine(FWork, 'fx.sqlite');
  TDLEngine.Run(['index', Src, '--db', FDb], FWork);
end;

procedure TDLMiscSyntaxCountTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscSyntaxCountTest.InJsonExitsZero;
begin
  var Rc: Integer;
  var Raw: string;
  var J: TJSONObject:= RunJson(['syntax-count', '--in', FFx, '--json'], Rc, Raw);
  J.Free;
  Assert.AreEqual(0, Rc, Raw);
end;

procedure TDLMiscSyntaxCountTest.TotalsPerFeature;
begin
  var Rc: Integer;
  var Raw: string;
  var J: TJSONObject:= RunJson(['syntax-count', '--in', FFx, '--json'], Rc, Raw);
  try
    Assert.IsNotNull(J, 'no JSON: ' + Raw);
    var Bad: string:= '';
    for var I: Integer:= 0 to High(WANT_FEATURE) do
      if Totals(J, WANT_FEATURE[I]) <> WANT_COUNT[I] then
        Bad:= Bad + Format('%s=%d want %d; ', [WANT_FEATURE[I], Totals(J, WANT_FEATURE[I]), WANT_COUNT[I]]);
    Assert.AreEqual('', Bad, 'totals per feature (decoys excluded)');
  finally
    J.Free;
  end;
end;

procedure TDLMiscSyntaxCountTest.FilesScannedNoErrors;
begin
  var Rc: Integer;
  var Raw: string;
  var J: TJSONObject:= RunJson(['syntax-count', '--in', FFx, '--json'], Rc, Raw);
  try
    Assert.IsNotNull(J, 'no JSON: ' + Raw);
    Assert.AreEqual(1, (J.GetValue('files_scanned') as TJSONNumber).AsInt, 'files_scanned');
    Assert.AreEqual(0, (J.GetValue('files_with_parse_errors') as TJSONNumber).AsInt, 'files_with_parse_errors');
  finally
    J.Free;
  end;
end;

procedure TDLMiscSyntaxCountTest.FeatureFilter;
begin
  var Rc: Integer;
  var Raw: string;
  var J: TJSONObject:= RunJson(['syntax-count', '--in', FFx, '--feature', 'is-not,not-in', '--hits', '--json'], Rc, Raw);
  try
    Assert.IsNotNull(J, 'no JSON: ' + Raw);
    var Named: Integer:= (J.GetValue('totals') as TJSONObject).Count;
    Assert.AreEqual(2, Named, 'named totals only: ' + Raw);
    Assert.AreEqual(1, Totals(J, 'is-not'), 'is-not total');
  finally
    J.Free;
  end;
end;

procedure TDLMiscSyntaxCountTest.HitsLine;
begin
  var Rc: Integer;
  var Raw: string;
  var J: TJSONObject:= RunJson(['syntax-count', '--in', FFx, '--feature', 'is-not,not-in', '--hits', '--json'], Rc, Raw);
  try
    Assert.IsNotNull(J, 'no JSON: ' + Raw);
    var N: Integer:= 0;
    var Line: Integer:= -1;
    for var H: TJSONValue in (J.GetValue('hits') as TJSONArray) do
      if (H as TJSONObject).GetValue('feature').Value = 'is-not' then
      begin
        Inc(N);
        Line:= ((H as TJSONObject).GetValue('line') as TJSONNumber).AsInt;
      end;
    Assert.IsTrue((N = 1) and (Line = 9), Format('is-not hits=%d line=%d', [N, Line]));  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1b: expected line of the is-not hit in the fixture
  finally
    J.Free;
  end;
end;

procedure TDLMiscSyntaxCountTest.DbSameTotals;
begin
  var Rc: Integer;
  var Raw: string;
  var J: TJSONObject:= RunJson(['syntax-count', '--db', FDb, '--json'], Rc, Raw);
  try
    Assert.IsNotNull(J, 'no JSON: ' + Raw);
    Assert.IsTrue((Rc = 0) and ((J.GetValue('files_scanned') as TJSONNumber).AsInt = 1) and (Totals(J, 'inline-var') = 3)  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1b: expected inline-var count of the fixture
      and (Totals(J, 'if-expr') = 1), Format('exit %d: %s', [Rc, Raw]));
  finally
    J.Free;
  end;
end;

procedure TDLMiscSyntaxCountTest.UnknownFeatureExitsTwo;
begin
  var R: TDLRunResult:= TDLEngine.Run(['syntax-count', '--in', FFx, '--feature', 'bogus'], FWork);
  Assert.IsTrue((R.ExitCode = 2) and R.Both.Contains('bogus'), Format('exit %d: %s', [R.ExitCode, R.Both]));
end;

procedure TDLMiscSyntaxCountTest.NoSourceExitsTwo;
begin
  Assert.AreEqual(2, TDLEngine.Run(['syntax-count', '--json'], FWork).ExitCode, 'exit code');
end;

procedure TDLMiscSyntaxCountTest.UnknownFlagExitsThree;
begin
  var R: TDLRunResult:= TDLEngine.Run(['syntax-count', '--in', FFx, '--bogus-flag'], FWork);
  Assert.IsTrue((R.ExitCode = 3) and R.Both.Contains('error[unknown-flag]'), Format('exit %d: %s', [R.ExitCode, R.Both]));  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1b: the unknown-flag exit code of the verb
end;

procedure TDLMiscSyntaxCountTest.TextIsNotRow;
begin
  var R: TDLRunResult:= TDLEngine.Run(['syntax-count', '--in', FFx, '--per-file'], FWork);
  Assert.IsTrue((R.ExitCode = 0) and TRegEx.IsMatch(R.Both, '(?m)^\s+is-not\s+1\s+Delphi 13'), R.Both);
end;

procedure TDLMiscSyntaxCountTest.TextPerFile;
begin
  var R: TDLRunResult:= TDLEngine.Run(['syntax-count', '--in', FFx, '--per-file'], FWork);
  Assert.IsTrue(TRegEx.IsMatch(R.Both, TRegEx.Escape('Fx.pas') + '.*if-expr=1'), R.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscSyntaxCountTest);

end.
