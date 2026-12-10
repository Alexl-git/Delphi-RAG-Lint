unit DLT.T4fs5.TypeRefGapE;

/// <summary>Twin of run_type_ref_gap_e.ps1 (ref-gap E): under deep indexing a non-prefixed class `Widget` is referenced as an impl-header qualifier (`constructor Widget.Create`, `procedure Widget.Use`, `function Widget.Make`), a local-var type and an is-operand; phase 1 asserts all five sites are indexed as refs of the type, phase 2 runs the real `lint-all --rule type-name-prefix --fix --apply` (Widget -> TWidget), asserts NO stale `Widget` text on any of the five lines, reindexes and asserts zero refs / symbols still named `Widget` (case-sensitive) and the class under `TWidget`.</summary>
/// <remarks>17 checks as the runner (1:1). The runner's DlSqlite direct-DB reads are `sql --json` calls on the scratch DB (the same BINARY-collation query, through the guarded read-only verb). DRAGLINT_RENAME_TEST_UNGATED=1 (the rename proof's test seam: the fixture has no library) is set for the spawned engines and restored afterwards. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_type_ref_gap_e.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5TypeRefGapETest = class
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
    procedure T1TypeRefGapECheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  Fixture =
    'unit TypeRefE;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  Widget = class'#13#10'  private'#13#10'    FValue: Integer;'#13#10'  public'#13#10 +
    '    constructor Create;'#13#10'    procedure Use(pParam: Widget);'#13#10'    function Make: Widget;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10 +
    'constructor Widget.Create;'#13#10'begin'#13#10'end;'#13#10#13#10'procedure Widget.Use(pParam: Widget);'#13#10'var'#13#10'  Local: Widget;'#13#10'begin'#13#10 +
    '  Local := Widget.Create;'#13#10'  if pParam is Widget then Local.Free;'#13#10'end;'#13#10#13#10'function Widget.Make: Widget;'#13#10'begin'#13#10 +
    '  Result := Widget.Create;'#13#10'end;'#13#10#13#10'end.'#13#10;
  Cfg = '{ "autofix": ["type-name-prefix"], "naming": { "type_prefix": { "class": "T" } } }';
  ImplHeader1 = 17;
  ImplHeader2 = 21;
  ImplHeader3 = 29;
  LocalVarLine = 23;
  IsOperandLine = 26;
  UngatedVar = 'DRAGLINT_RENAME_TEST_UNGATED';

{ The number of rows of a `sql --json` answer (-1 when it does not parse). }
function RowCount(const pJson: string): Integer;
begin
  Result:= -1;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    if (V is TJSONObject) and (TJSONObject(V).GetValue('rows') is TJSONArray) then
      Result:= TJSONArray(TJSONObject(V).GetValue('rows')).Count;
  finally
    V.Free;
  end;
end;

{ A line still carrying the bare old name 'Widget' (not 'TWidget'), case-sensitive. }
function Stale(const pLines: TArray<string>; pLineNo: Integer): Boolean;
begin
  Result:= (pLineNo <= Length(pLines)) and TRegEx.IsMatch(pLines[pLineNo - 1], '(?<![.\w])Widget(?!\w)', []);
end;

function LineAt(const pLines: TArray<string>; pLineNo: Integer): string;
begin
  Result:= if pLineNo <= Length(pLines) then pLines[pLineNo - 1] else '';
end;

procedure TDLT4fs5TypeRefGapETest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-typerefe');
  var Saved: string:= GetEnvironmentVariable(UngatedVar);
  Winapi.Windows.SetEnvironmentVariable(UngatedVar, '1');
  try
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src);
    var FixtureFile: string:= TPath.Combine(Src, 'TypeRefE.pas');
    TFile.WriteAllText(FixtureFile, Fixture, TEncoding.ASCII);
    var Db: string:= TT4fDb.Guard(Fx.P('typeRefE.sqlite'));
    var CfgFile: string:= Fx.P('drag-lint-lint.json');
    TFile.WriteAllText(CfgFile, Cfg, TEncoding.ASCII);

    // PHASE 1: the five shapes are indexed as refs
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Src, '--db', Db, '--deep']);
    FRec.Add('index exits 0', Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode) + '; ' + Idx.Both.Trim);
    var Callers: TDLProcResult:= TT3.Go(Fx, ['query', 'find-callers', '--name', 'Widget', '--db', Db, '--json']);
    var Lines1: TArray<Integer>:= nil;
    var V: TJSONValue:= TJSONObject.ParseJSONValue(Callers.StdOut);
    try
      if V is TJSONArray then
        for var E: TJSONValue in TJSONArray(V) do
          if (E is TJSONObject) and (TJSONObject(E).GetValue('start_line') <> nil) then
            Lines1:= Lines1 + [StrToIntDef(TJSONObject(E).GetValue('start_line').Value, 0)];
    finally
      V.Free;
    end;
    var Has: TFunc<Integer, Boolean>:= function(pLine: Integer): Boolean
      begin
        Result:= False;
        for var L: Integer in Lines1 do
          if L = pLine then Exit(True);
      end;
    var Seen: string:= '';
    for var L: Integer in Lines1 do Seen:= Seen + IntToStr(L) + ',';
    FRec.Add('impl-header qualifier ''Widget.Create'' indexed as a ref (line 17)', Has(ImplHeader1), 'lines=' + Seen);
    FRec.Add('impl-header qualifier ''Widget.Use'' indexed as a ref (line 21)', Has(ImplHeader2), 'lines=' + Seen);
    FRec.Add('impl-header qualifier ''Widget.Make'' indexed as a ref (line 29)', Has(ImplHeader3), 'lines=' + Seen);
    FRec.Add('local-var type ''Local: Widget;'' indexed as a ref (line 23)', Has(LocalVarLine), 'lines=' + Seen);
    FRec.Add('is-operand ''pParam is Widget'' indexed as a ref (line 26)', Has(IsOperandLine), 'lines=' + Seen);

    // PHASE 2: type-name-prefix --fix --apply, reindex, zero stale old-name sites
    var Fix: TDLProcResult:= TT3.Go(Fx, ['lint-all', '--db', Db, '--config', CfgFile, '--rule', 'type-name-prefix', '--fix', '--apply', '--quiet']);
    var FixText: string:= Fix.Both.Replace(#13#10, ' | ').Replace(#10, ' | ');
    FRec.Add('type-name-prefix --fix --apply exits 0 and reports an applied fix',
      (Fix.ExitCode = 0) and TRegEx.IsMatch(FixText, 'applied [1-9]\d* edit\(s\) across 1 file\(s\)'), 'exit=' + IntToStr(Fix.ExitCode) + '; ' + FixText);
    var After: string:= TFile.ReadAllText(FixtureFile, TEncoding.ASCII);
    FRec.Add('autofix renamed the class declaration to TWidget (real autofix fired)', TRegEx.IsMatch(After, 'TWidget\s*=\s*class'), 'decl not renamed -- autofix did not fire');
    var AfterLines: TArray<string>:= After.Replace(#13#10, #10).Split([#10]);
    FRec.Add('impl-header line 17 has NO stale ''Widget'' after autofix (round-trip clean)', not Stale(AfterLines, ImplHeader1), 'line: ' + LineAt(AfterLines, ImplHeader1));
    FRec.Add('impl-header line 21 has NO stale ''Widget'' after autofix (round-trip clean)', not Stale(AfterLines, ImplHeader2), 'line: ' + LineAt(AfterLines, ImplHeader2));
    FRec.Add('impl-header line 29 has NO stale ''Widget'' after autofix (round-trip clean)', not Stale(AfterLines, ImplHeader3), 'line: ' + LineAt(AfterLines, ImplHeader3));
    FRec.Add('local-var line 23 has NO stale ''Widget'' after autofix (round-trip clean)', not Stale(AfterLines, LocalVarLine), 'line: ' + LineAt(AfterLines, LocalVarLine));
    FRec.Add('is-operand line 26 has NO stale ''Widget'' after autofix (round-trip clean)', not Stale(AfterLines, IsOperandLine), 'line: ' + LineAt(AfterLines, IsOperandLine));
    var Re: TDLProcResult:= TT3.Go(Fx, ['index', Src, '--db', Db, '--deep']);
    FRec.Add('reindex after autofix exits 0', Re.ExitCode = 0, 'exit=' + IntToStr(Re.ExitCode) + '; ' + Re.Both.Trim);
    var StaleRefs: Integer:= RowCount(TT3.Go(Fx, ['sql', '--query', 'SELECT name_text FROM refs WHERE name_text = ''Widget''', '--db', Db, '--json']).StdOut);
    FRec.Add('direct refs-table query: zero rows with name_text = "Widget" (case-sensitive)', StaleRefs = 0, 'count=' + IntToStr(StaleRefs));
    var OldSym: Integer:= RowCount(TT3.Go(Fx, ['sql', '--query', 'SELECT name FROM symbols WHERE name = ''Widget''', '--db', Db, '--json']).StdOut);
    FRec.Add('zero symbols still named (case-sensitive) "Widget"', OldSym = 0, 'count=' + IntToStr(OldSym));
    var NewSym: Integer:= RowCount(TT3.Go(Fx, ['sql', '--query', 'SELECT name FROM symbols WHERE name = ''TWidget''', '--db', Db, '--json']).StdOut);
    FRec.Add('class now resolves under the new name "TWidget" (case-sensitive)', NewSym >= 1, 'count=' + IntToStr(NewSym));
  finally
    if Saved = '' then Winapi.Windows.SetEnvironmentVariable(UngatedVar, nil)
    else Winapi.Windows.SetEnvironmentVariable(UngatedVar, PChar(Saved));
    Fx.Free;
  end;
end;

procedure TDLT4fs5TypeRefGapETest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5TypeRefGapETest.T1TypeRefGapECheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TypeRefGapECheck', ['index exits 0', 'impl-header qualifier ''Widget.Create'' indexed as a ref (line 17)', 'impl-header qualifier ''Widget.Use'' indexed as a ref (line 21)',
    'impl-header qualifier ''Widget.Make'' indexed as a ref (line 29)', 'local-var type ''Local: Widget;'' indexed as a ref (line 23)', 'is-operand ''pParam is Widget'' indexed as a ref (line 26)',
    'type-name-prefix --fix --apply exits 0 and reports an applied fix', 'autofix renamed the class declaration to TWidget (real autofix fired)',
    'impl-header line 17 has NO stale ''Widget'' after autofix (round-trip clean)', 'impl-header line 21 has NO stale ''Widget'' after autofix (round-trip clean)',
    'impl-header line 29 has NO stale ''Widget'' after autofix (round-trip clean)', 'local-var line 23 has NO stale ''Widget'' after autofix (round-trip clean)',
    'is-operand line 26 has NO stale ''Widget'' after autofix (round-trip clean)', 'reindex after autofix exits 0',
    'direct refs-table query: zero rows with name_text = "Widget" (case-sensitive)', 'zero symbols still named (case-sensitive) "Widget"',
    'class now resolves under the new name "TWidget" (case-sensitive)']);
  TDUnitX.RegisterTestFixture(TDLT4fs5TypeRefGapETest);

end.
