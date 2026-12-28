unit DLT.V170libwarn.NotRun;

/// <summary>1.70 lane LIBWARN: lint-all without a platform library no longer reports a library-dependent rule as
/// a clean 0. It names the rules it could not run (status not-run) and the rules that ran blind to library types
/// (status degraded) in a console note, in the summary line and in a --json note row
/// <c>library-rules-not-run</c>; the exit code is unchanged.</summary>
/// <remarks>New test (no PowerShell runner). Category v170libwarn. Incident (lane DMGLOBAL, 2026-12-18):
/// datamodule-form-global gave 0 instead of 75 on a Loader2025 copy and lint-all said only one stderr warning.
/// Fixture: a library folder declaring TForm / TDataModule / TRibbonForm and a project whose only form descends
/// from TRibbonForm, read by a data module -- the rule fires only with the library. Positive control: with
/// --library-db the finding is there and no note row is written. The default-engine case runs a private engine
/// copy whose drag-lint.json is "isolated" with settings.studio 37.0 and names no library section: CFGISOLATE's
/// default picks the library Studio, not a library index, so lint-all still attaches none.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The library-rules note of lint-all (text, summary, --json row).</summary>
  [TestFixture]
  [Category('v170libwarn')]
  TDLV170LibWarnTest = class
  strict private
    FFx: TC4Fx;
    FWithLib: string;
    FNoneJson: string;
    FNoneText: string;
    FReport: string;
    FRuleJson: string;
    FDefault: string;
  public
    /// <summary>Indexes the library and the project, then runs lint-all four ways.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Positive control: with --library-db the rule finds the data module's reach into the form, and no
    /// library-rules-not-run row is written.</summary>
    [Test] procedure WithLibraryFindsAndSaysNothing;
    /// <summary>No library (isolated engine) --json: the note row names datamodule-form-global, object-leak and hides-ancestor-virtual "degraded" and
    /// ancestor-not-in-project "not-run"; no datamodule-form-global finding. --library-db none writes no row.</summary>
    [Test] procedure NoLibraryJsonRowNamesTheRules;
    /// <summary>--library-db none (text): the summary suffix counts the rules, the report names them, the console
    /// names none.</summary>
    [Test] procedure NoLibraryTextSaysIt;
    /// <summary>--rule datamodule-form-global narrows the row to that one rule.</summary>
    [Test] procedure RuleNarrowsTheRow;
    /// <summary>An isolated engine (settings.studio 37.0, no library section): lint-all attaches no library, warns,
    /// and the note row is there.</summary>
    [Test] procedure IsolatedDefaultAttachesNoLibrary;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T4e4.Common;

const
  RULE = 'datamodule-form-global';
  GATED = 'ancestor-not-in-project';
  ROW = 'library-rules-not-run';
  LIB_DB = 'lib.sqlite';
  NO_LIB = 'none';
  REPORT = 'report.txt';

{ The --json document of a lint-all output (stdout and stderr merged): the lines from the first one that is '['
  to the next one that is ']'; nil when there is none. The caller frees it. }
function DocOf(const pOut: string): TJSONArray;
begin
  Result:= nil;
  var Doc: string:= '';
  var Inside: Boolean:= False;
  for var Line: string in pOut.Replace(#13, '').Split([#10]) do
  begin
    if not Inside and (Line = '[]') then
    begin
      Doc:= Line;
      Break;
    end;
    if not Inside and (Line = '[') then Inside:= True;
    if not Inside then Continue;
    Doc:= Doc + Line + #10;
    if Line = ']' then Break;
  end;
  if Doc = '' then Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Doc);
  if V is TJSONArray then Result:= TJSONArray(V) else V.Free;
end;

{ The rows of one rule id in a --json lint-all stdout. }
function RowCount(const pOut, pRule: string): Integer;
begin
  Result:= -1;
  var Doc: TJSONArray:= DocOf(pOut);
  if Doc = nil then Exit;
  try
    Result:= 0;
    for var V: TJSONValue in Doc do
      if SameText(V.GetValue<string>('rule', ''), pRule) then Inc(Result);
  finally
    Doc.Free;
  end;
end;

{ The status the library-rules-not-run row gives pRule ('' = not named, '(no row)' = no row). }
function StatusOf(const pOut, pRule: string): string;
begin
  Result:= '(no row)';
  var Doc: TJSONArray:= DocOf(pOut);
  if Doc = nil then Exit;
  try
    for var V: TJSONValue in Doc do
      if SameText(V.GetValue<string>('rule', ''), ROW) then
        Exit(V.GetValue<string>('rules.' + pRule, ''));
  finally
    Doc.Free;
  end;
end;

{ The number of rules the row names; -1 when there is no row. }
function RowRuleCount(const pOut: string): Integer;
begin
  Result:= -1;
  var Doc: TJSONArray:= DocOf(pOut);
  if Doc = nil then Exit;
  try
    for var V: TJSONValue in Doc do
      if SameText(V.GetValue<string>('rule', ''), ROW) then
        Exit((V as TJSONObject).GetValue<TJSONObject>('rules').Count);
  finally
    Doc.Free;
  end;
end;

procedure TDLV170LibWarnTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v170libwarn');
  FFx.Put('lib\LibForms.pas', TT4.L(['unit LibForms;', 'interface', 'type',
    '  TForm = class end;', '  TDataModule = class end;', '  TRibbonForm = class(TForm) end;',
    'implementation', 'end.']));
  FFx.Put('proj\MainForm.pas', TT4.L(['unit MainForm;', 'interface', 'uses LibForms;', 'type',
    '  TfrmMain = class(TRibbonForm) end;', 'var', '  frmMain: TfrmMain;', 'implementation', 'end.']));
  FFx.Put('proj\DataMod.pas', TT4.L(['unit DataMod;', 'interface', 'uses LibForms;', 'type',
    '  TDM = class(TDataModule)', '    procedure Go;', '  end;', 'implementation', 'uses MainForm;',
    'procedure TDM.Go;', 'begin', '  frmMain.Free;', 'end;', 'end.']));
  var Lib: string:= FFx.P(LIB_DB);
  FFx.Run(['index', FFx.P('lib'), '--db', Lib, '--library-db', NO_LIB]);
  FFx.Run(['index', FFx.P('proj'), '--db', FFx.Db, '--library-db', Lib]);
  FWithLib := FFx.Run(['lint-all', '--db', FFx.Db, '--library-db', Lib, '--json', '--notices-in-findings']).Out;
  FNoneJson:= FFx.Run(['lint-all', '--db', FFx.Db, '--library-db', NO_LIB, '--json', '--notices-in-findings']).Out;
  FNoneText:= FFx.Run(['lint-all', '--db', FFx.Db, '--library-db', NO_LIB, '--output', FFx.P(REPORT)]).Out;
  FReport:= TFile.ReadAllText(FFx.P(REPORT));
  { the CFGISOLATE question: an isolated engine copy, Delphi 13 pinned, no library section }
  var Iso: string:= TT4.PrivateEngine(FFx, 'iso');
  FFx.Put('iso\drag-lint.json', '{ "isolated": true, "settings": { "studio": "37.0", "maxJobs": 1 }, ' +
    '"indexes": { "outDir": "' + FFx.P('iso').Replace('\', '\\') + '", "sections": [] } }');
  FDefault:= TT4.OutOf(Iso, FFx.P('proj'), ['lint-all', '--db', FFx.Db, '--json', '--notices-in-findings']);
  FRuleJson:= TT4.OutOf(Iso, FFx.P('proj'), ['lint-all', '--db', FFx.Db, '--rule', RULE, '--json', '--notices-in-findings']);
end;

procedure TDLV170LibWarnTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV170LibWarnTest.WithLibraryFindsAndSaysNothing;
begin
  Assert.AreEqual(1, RowCount(FWithLib, RULE), 'the data module reach into frmMain, found through the library');
  Assert.AreEqual(0, RowCount(FWithLib, ROW), 'no note row when the library is attached');
end;

procedure TDLV170LibWarnTest.NoLibraryJsonRowNamesTheRules;
begin
  Assert.AreEqual(0, RowCount(FDefault, RULE), 'without the library the form is unknown');
  Assert.AreEqual(1, RowCount(FDefault, ROW), 'one note row');
  Assert.AreEqual('degraded', StatusOf(FDefault, RULE));
  Assert.AreEqual('degraded', StatusOf(FDefault, 'object-leak'), 'without a library it knows the well-known classes only');
  Assert.AreEqual('degraded', StatusOf(FDefault, 'hides-ancestor-virtual'));
  Assert.AreEqual('not-run', StatusOf(FDefault, GATED));
  Assert.AreEqual(0, RowCount(FNoneJson, ROW), '--library-db none declares no library: the document stays as it was');
  Assert.AreEqual(0, RowCount(FNoneJson, RULE));
end;

procedure TDLV170LibWarnTest.NoLibraryTextSaysIt;
begin
  Assert.Contains(FNoneText, ' -- no platform library: 2 rule(s) not run, ');
  Assert.IsFalse(FNoneText.Contains('NOT RUN: ' + GATED), 'the console names no rule: text consumers grep lines by rule id');
  Assert.Contains(FReport, 'lint-all: note: no platform library: 2 rule(s) NOT RUN: used-unit-not-resolvable, ' + GATED);
  Assert.IsTrue(FReport.Contains(RULE + ',') or FReport.Contains(RULE + ' --'), 'the degraded list names ' + RULE);
end;

procedure TDLV170LibWarnTest.RuleNarrowsTheRow;
begin
  Assert.AreEqual(1, RowRuleCount(FRuleJson), 'only the --rule id');
  Assert.AreEqual('degraded', StatusOf(FRuleJson, RULE));
end;

procedure TDLV170LibWarnTest.IsolatedDefaultAttachesNoLibrary;
begin
  Assert.Contains(FDefault, 'no platform library for this run');
  Assert.AreEqual('degraded', StatusOf(FDefault, RULE));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170LibWarnTest);

end.
