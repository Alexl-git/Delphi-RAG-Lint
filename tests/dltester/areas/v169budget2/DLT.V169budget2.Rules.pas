unit DLT.V169budget2.Rules;

/// <summary>1.69 BUDGET2: three rules were cut (or nearly cut) by the per-rule time budget on the 914 KB M2022 unit
/// VARINSP, so their count changed from run to run: query-in-loop (29.5 s, always skipped), onchange-assigns-own-control
/// (3.3 s) and field-could-be-local (4.8 s against 4 s).</summary>
/// <remarks>One test per rule, each on a generated unit that is cheap for the fixed rule and far over a 1000 ms budget
/// for the 1.68.3 / DFMFLAKY code: Q1 the second-level cache-name test of the call facts ran once per reference row of
/// the called routine (quadratic); F1 the unit was read twice per candidate field; C1 the form was parsed with one
/// regex compile per line and the handler routines found with one regex compile per object and routine. Every test
/// asserts the full finding count (positive control: the rule does fire) and that no skip is named.
/// Every engine call is a spawned process. Category v169budget2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Budget fit of query-in-loop, field-could-be-local and onchange-assigns-own-control.</summary>
  [TestFixture]
  [Category('v169budget2')]
  TDLV169Budget2RulesTest = class
  strict private
    FFx: TC4Fx;
    class function RuleHits(const pOut, pRule: string): Integer; static;
    function LintAllOf(const pRule: string; out pStdErr: string): string;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Q1: a routine of 1500 calls to a SQL-running routine and 3000 filler lines, called in a loop, is
    /// reported once, inside a 1000 ms budget and with no skip line (1.68.3: seconds in the call facts, rule skipped).</summary>
    [Test] procedure Q1_QueryInLoopThroughBigRoutine;
    /// <summary>F1: 500 private fields, each written then read in one routine of a 15000-line unit, are all reported
    /// inside a 1000 ms budget and with no skip line (1.68.3: the unit is read twice per field, rule skipped).</summary>
    [Test] procedure F1_ManyFieldsInsideBudget;
    /// <summary>C1: a form with 500 objects, each with an OnChange handler that assigns its own control, gives 500
    /// findings and no skip note inside a 1000 ms budget (1.68.3: per-object regex compiles, rule skipped).</summary>
    [Test] procedure C1_ManyHandlersInsideBudget;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.Classes,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s2.Common;

const
  CRLF = #13#10;
  CFG = '{ "rule_time_budget_ms": 1000 }';
  NOTE_RULE = 'rule-skipped-budget';
  Q_CALLS = 1500;
  Q_FILLER = 3000;
  F_FIELDS = 500;
  F_FILLER = 25;
  C_OBJECTS = 500;
  /// <summary>Characters of engine stdout quoted in a failed count assertion.</summary>
  SHOWN = 600;
  /// <summary>Q1 expects the loop call reported exactly once.</summary>
  Q_EXPECTED = 1;

procedure TDLV169Budget2RulesTest.Setup;
begin
  FFx:= TC4Fx.Create('v169budget2');
end;

procedure TDLV169Budget2RulesTest.TearDown;
begin
  FreeAndNil(FFx);
end;

/// The findings of one rule in an engine stdout (JSON array).
class function TDLV169Budget2RulesTest.RuleHits(const pOut, pRule: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in TTwinKit.FindsOf(pOut) do
    if SameText(F.Rule, pRule) then Inc(Result);
end;

/// Indexes the scratch src folder and runs `lint-all --rule pRule --json` over it with the 1000 ms budget; stdout back, stderr in pStdErr.
function TDLV169Budget2RulesTest.LintAllOf(const pRule: string; out pStdErr: string): string;
begin
  FFx.Put('cfg.json', CFG);
  var Ix: TDLProcResult:= TT3s2.GoEnv(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none'], []);
  Assert.AreEqual(0, Ix.ExitCode, 'index: ' + Ix.StdErr);
  var R: TDLProcResult:= TT3s2.GoEnv(FFx, ['lint-all', '--db', FFx.Db, '--library-db', 'none', '--config', FFx.P('cfg.json'),
    '--rule', pRule, '--json'], []);
  pStdErr:= R.StdErr;
  Result:= R.StdOut;
end;

procedure TDLV169Budget2RulesTest.Q1_QueryInLoopThroughBigRoutine;
begin
  TDirectory.CreateDirectory(FFx.P('src'));
  TFile.Copy(TDLPaths.Repo('tests\fixtures\v154\SQL\SqlStubs.pas'), FFx.P('src\SqlStubs.pas'));
  var Src: TStringBuilder:= TStringBuilder.Create;
  try
    Src.Append('unit GenLoop;' + CRLF + 'interface' + CRLF + 'uses SqlStubs;' + CRLF + 'type' + CRLF + '  TRepo = class' + CRLF +
      '  private' + CRLF + '    function Lookup(I: Integer): Integer;' + CRLF + '    function Big(I: Integer): Integer;' + CRLF +
      '  public' + CRLF + '    procedure Fires(Q: TFDQuery);' + CRLF + '  end;' + CRLF + 'implementation' + CRLF + CRLF +
      'function TRepo.Lookup(I: Integer): Integer;' + CRLF + 'var' + CRLF + '  Q: TFDQuery;' + CRLF + 'begin' + CRLF +
      '  Q := TFDQuery.Create(nil);' + CRLF + '  Q.SQL.Text := ''SELECT A FROM ORDERS WHERE ID = :ID'';' + CRLF +
      '  Q.ParamByName(''ID'').AsInteger := I;' + CRLF + '  Q.Open;' + CRLF + '  Result := Q.FieldByName(''A'').AsInteger;' + CRLF +
      'end;' + CRLF + CRLF + 'function TRepo.Big(I: Integer): Integer;' + CRLF + 'begin' + CRLF + '  Result := 0;' + CRLF);
    for var K: Integer:= 1 to Q_CALLS do Src.Append('  Result := Result + Lookup(I);' + CRLF);
    for var K: Integer:= 1 to Q_FILLER do Src.Append('  Result := Result + I;' + CRLF);
    Src.Append('end;' + CRLF + CRLF + 'procedure TRepo.Fires(Q: TFDQuery);' + CRLF + 'var' + CRLF + '  I: Integer;' + CRLF + 'begin' + CRLF +
      '  for I := 0 to Q.Tag do' + CRLF + '    Big(I);' + CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF);
    FFx.Put('src\GenLoop.pas', Src.ToString);
  finally
    Src.Free;
  end;
  var Err: string;
  var Got: string:= LintAllOf('query-in-loop', Err);
  Assert.IsFalse(ContainsText(Err, 'rule budget:'), 'skip line on stderr: ' + Err);
  Assert.AreEqual(Q_EXPECTED, RuleHits(Got, 'query-in-loop'), 'findings: ' + Copy(Got, 1, SHOWN));
end;

procedure TDLV169Budget2RulesTest.F1_ManyFieldsInsideBudget;
begin
  TDirectory.CreateDirectory(FFx.P('src'));
  var Src: TStringBuilder:= TStringBuilder.Create;
  try
    Src.Append('unit GenFields;' + CRLF + 'interface' + CRLF + 'type' + CRLF + '  TGen = class' + CRLF + '  private' + CRLF);
    for var I: Integer:= 1 to F_FIELDS do Src.Append('    F' + IntToStr(I) + ': Integer;' + CRLF);
    Src.Append('  public' + CRLF);
    for var I: Integer:= 1 to F_FIELDS do Src.Append('    procedure P' + IntToStr(I) + ';' + CRLF);
    Src.Append('  end;' + CRLF + 'implementation' + CRLF + CRLF);
    for var I: Integer:= 1 to F_FIELDS do
    begin
      Src.Append('procedure TGen.P' + IntToStr(I) + ';' + CRLF + 'var' + CRLF + '  X: Integer;' + CRLF + 'begin' + CRLF +
        '  F' + IntToStr(I) + ' := 1;' + CRLF + '  X := F' + IntToStr(I) + ' + 1;' + CRLF);
      for var K: Integer:= 1 to F_FILLER do Src.Append('  X := X + 1;' + CRLF);
      Src.Append('end;' + CRLF + CRLF);
    end;
    Src.Append('end.' + CRLF);
    FFx.Put('src\GenFields.pas', Src.ToString);
  finally
    Src.Free;
  end;
  var Err: string;
  var Got: string:= LintAllOf('field-could-be-local', Err);
  Assert.IsFalse(ContainsText(Err, 'rule budget:'), 'skip line on stderr: ' + Err);
  Assert.AreEqual(F_FIELDS, RuleHits(Got, 'field-could-be-local'), 'findings: ' + Copy(Got, 1, SHOWN));
end;

procedure TDLV169Budget2RulesTest.C1_ManyHandlersInsideBudget;
begin
  var Src: TStringBuilder:= TStringBuilder.Create;
  var Dfm: TStringBuilder:= TStringBuilder.Create;
  try
    Src.Append('unit GenChange;' + CRLF + 'interface' + CRLF + 'uses Vcl.Forms, Vcl.StdCtrls;' + CRLF + 'type' + CRLF +
      '  TGenChange = class(TForm)' + CRLF);
    Dfm.Append('object GenChange: TGenChange' + CRLF);
    for var I: Integer:= 1 to C_OBJECTS do
    begin
      Src.Append('    Ed' + IntToStr(I) + ': TEdit;' + CRLF + '    procedure Ed' + IntToStr(I) + 'Change(Sender: TObject);' + CRLF);
      Dfm.Append('  object Ed' + IntToStr(I) + ': TEdit' + CRLF + '    Left = 8' + CRLF + '    Top = 8' + CRLF + '    Width = 121' + CRLF +
        '    Height = 21' + CRLF + '    TabOrder = 0' + CRLF + '    OnChange = Ed' + IntToStr(I) + 'Change' + CRLF + '  end' + CRLF);
    end;
    Dfm.Append('end' + CRLF);
    Src.Append('  end;' + CRLF + 'implementation' + CRLF + CRLF + '{$R *.dfm}' + CRLF + CRLF);
    for var I: Integer:= 1 to C_OBJECTS do
      Src.Append('procedure TGenChange.Ed' + IntToStr(I) + 'Change(Sender: TObject);' + CRLF + 'begin' + CRLF + '  Ed' + IntToStr(I) +
        '.Text := ''a'';' + CRLF + 'end;' + CRLF + CRLF);
    Src.Append('end.' + CRLF);
    FFx.Put('GenChange.pas', Src.ToString);
    FFx.Put('GenChange.dfm', Dfm.ToString);
  finally
    Dfm.Free;
    Src.Free;
  end;
  FFx.Put('cfg.json', CFG);
  var R: TDLProcResult:= TT3s2.GoEnv(FFx, ['lint', FFx.P('GenChange.pas'), '--config', FFx.P('cfg.json'), '--enable',
    'onchange-assigns-own-control', '--json'], []);
  var Notes: Integer:= 0;
  for var F: TTwinFind in TTwinKit.FindsOf(R.StdOut) do
    if SameText(F.Rule, NOTE_RULE) and ContainsText(F.Msg, 'onchange-assigns-own-control (') then Inc(Notes);
  Assert.AreEqual(0, Notes, 'skip notes naming the rule');
  Assert.AreEqual(C_OBJECTS, RuleHits(R.StdOut, 'onchange-assigns-own-control'), 'findings');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169Budget2RulesTest);

end.
