unit DLT.V169conststr.ConstStrParamMutated;

/// <summary>Tests of the rule const-string-param-mutated (1.69, docs\INBOX-t4e10-hang.md): a routine that mutates a `const` string parameter in place (the shape of DLT.T4e10.V166OrmT2A.InsertAfterUses before commit 7914ff3f8: `pText.Insert(...)`) corrupts the caller's heap string.</summary>
/// <remarks>One fixture unit with `// HIT` on every line that must be reported (the real shape, System.Insert / Insert / Delete / SetLength / UniqueString on the parameter, a PChar write, a nested routine, an AnsiString parameter) and negatives that must stay silent (non-const and var parameters, local copies, Remove / Replace, the parameter as the Insert SOURCE, a non-string const parameter, plain reads). The engine is spawned through TDLEngine in a scratch directory. Category v169conststr.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>const-string-param-mutated: fixture hits, negatives, default state.</summary>
  [TestFixture]
  [Category('v169conststr')]
  TDLV169ConstStrParamMutatedTest = class
  strict private
    FDir: string;
    FFile: string;
    FHitLines: TArray<Integer>;
  public
    /// <summary>Writes the fixture unit into a scratch directory.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch directory.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>With --rule: exactly the `// HIT` lines are reported (positives found, negatives silent).</summary>
    [Test] procedure H1_ReportsExactlyTheHitLines;
    /// <summary>A plain lint (no --rule) reports the rule too: it is ON by default.</summary>
    [Test] procedure H2_OnByDefault;
    /// <summary>The rules catalog row: id present, category bug-patterns, default_enabled true.</summary>
    [Test] procedure H3_CatalogRow;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine;

const
  RULE = 'const-string-param-mutated';
  HIT_MARK = '// HIT';
  FIXTURE: array[0..56] of string = (
    'unit uFx;',
    '',
    'interface',
    '',
    'function InsertAfterUses(const pText, pLine: string): string;',
    '',
    'implementation',
    '',
    'uses System.SysUtils;',
    '',
    'function InsertAfterUses(const pText, pLine: string): string;',
    'begin',
    '  Result:= (if pText <> '''' then pText.Insert(3, pLine + #13#10) else pText);  // HIT',
    'end;',
    '',
    'procedure SysInsert(const pText: string);',
    'begin',
    '  System.Insert(''x'', pText, 1);  // HIT',
    '  Insert(''x'', pText, 1);  // HIT',
    '  System.Delete(pText, 1, 2);  // HIT',
    '  SetLength(pText, 1);  // HIT',
    '  UniqueString(pText);  // HIT',
    '  PChar(pText)[0]:= ''x'';  // HIT',
    'end;',
    '',
    'procedure Outer(pText: string);',
    '  procedure Inner(const pInner: AnsiString);',
    '  begin',
    '    pInner.Insert(0, ''x'');  // HIT',
    '  end;',
    'begin',
    '  pText.Insert(0, ''x'');',
    'end;',
    '',
    'procedure Quiet(var pVar: string; pValue: string; const pOther: TStringBuilder; const pText: string);',
    'var',
    '  LCopy: string;',
    'begin',
    '  pVar.Insert(0, ''x'');',
    '  Insert(''x'', pValue, 1);',
    '  pOther.Insert(0, ''x'');',
    '  LCopy:= pText;',
    '  System.Insert(''x'', LCopy, 1);',
    '  LCopy:= LCopy.Insert(0, ''x'');',
    '  LCopy:= pText.Remove(1).Replace(''a'', ''b'');',
    '  Insert(pText, LCopy, 1);',
    '  if pText.Length > 0 then LCopy:= pText + LCopy;',
    'end;',
    '',
    'function Copied(const pText: string): string;',
    'begin',
    '  Result:= pText;',
    '  System.Insert(''x'', Result, 1);',
    '  Result.Insert(0, ''x'');',
    'end;',
    '',
    'end.');

procedure TDLV169ConstStrParamMutatedTest.SetupFixture;
begin
  FDir:= TPath.Combine(TPath.GetTempPath, 'dlt-v169conststr-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(FDir);
  FFile:= TPath.Combine(FDir, 'uFx.pas');
  var LText: TStringBuilder:= TStringBuilder.Create;
  var LHits: TList<Integer>:= TList<Integer>.Create;
  try
    for var I: Integer:= 0 to High(FIXTURE) do
    begin
      LText.Append(FIXTURE[I]).Append(#13#10);
      if FIXTURE[I].EndsWith(HIT_MARK) then LHits.Add(I + 1);
    end;
    FHitLines:= LHits.ToArray;
    TFile.WriteAllText(FFile, LText.ToString, TEncoding.ASCII);
  finally
    LHits.Free;
    LText.Free;
  end;
end;

procedure TDLV169ConstStrParamMutatedTest.TearDownFixture;
begin
  if TDirectory.Exists(FDir) then TDirectory.Delete(FDir, True);
end;

{ The start lines of the RULE findings in a `lint --json` output (a bare array of finding objects). }
function RuleLines(const pJson: string): TArray<Integer>;
begin
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  var LLines: TList<Integer>:= TList<Integer>.Create;
  try
    if LRoot is TJSONArray then
      for var LItem: TJSONValue in TJSONArray(LRoot) do
        if (LItem is TJSONObject) and (TJSONObject(LItem).GetValue<string>('rule', '') = RULE) then
          LLines.Add(TJSONObject(LItem).GetValue<Integer>('start_line', 0));
    LLines.Sort;
    Result:= LLines.ToArray;
  finally
    LLines.Free;
    LRoot.Free;
  end;
end;

function Joined(const pLines: TArray<Integer>): string;
begin
  Result:= '';
  for var N: Integer in pLines do Result:= Result + N.ToString + ' ';
end;

procedure TDLV169ConstStrParamMutatedTest.H1_ReportsExactlyTheHitLines;
begin
  var R: TDLRunResult:= TDLEngine.Run(['lint', FFile, '--rule', RULE, '--json'], FDir);
  Assert.AreEqual(Joined(FHitLines), Joined(RuleLines(R.StdOut)), 'finding lines; engine said: ' + R.StdErr);
end;

procedure TDLV169ConstStrParamMutatedTest.H2_OnByDefault;
begin
  var R: TDLRunResult:= TDLEngine.Run(['lint', FFile, '--json'], FDir);
  Assert.AreEqual(Joined(FHitLines), Joined(RuleLines(R.StdOut)), 'plain lint finding lines; engine said: ' + R.StdErr);
end;

procedure TDLV169ConstStrParamMutatedTest.H3_CatalogRow;
begin
  var R: TDLRunResult:= TDLEngine.Run(['rules', '--json'], FDir);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    var LFound: Boolean:= False;
    if LRoot is TJSONObject then
      for var LRow: TJSONValue in (TJSONObject(LRoot).GetValue('rules') as TJSONArray) do
        if (LRow is TJSONObject) and (TJSONObject(LRow).GetValue<string>('id', '') = RULE) then
        begin
          LFound:= True;
          Assert.AreEqual('bug-patterns', TJSONObject(LRow).GetValue<string>('category', ''), 'category');
          Assert.IsTrue(TJSONObject(LRow).GetValue<Boolean>('default_enabled', False), 'default_enabled');
        end;
    Assert.IsTrue(LFound, 'rules --json has a row for ' + RULE);
  finally
    LRoot.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ConstStrParamMutatedTest);

end.
