unit DLT.T2h1.TaintIncremental;

/// <summary>An INCREMENTAL reindex gives the SAME taint facts and findings as a FRESH index of the same tree: after a comment-only edit in half the units (shifting every line below it, so cross-unit paths join edited and unedited files) the incremental run really skipped files, data_flows and call_edges row counts equal a fresh index, and the taint findings (rule, file, line, column, message) are identical.</summary>
/// <remarks>Twin of tests\autotest\run_taint_incremental.ps1 (7 tests, same expectations). Positive controls: the fixture yields taint findings at all and the edit moved them, so the equality cannot pass on two runs that both ignored the edit. Fixtures tests\lint-project\taint and taint-lib\lib. The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_taint_incremental.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1TaintIncrementalTest = class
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
    procedure H1TaintIncrementalCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  System.DateUtils,
  DLT.T2h1.Common;

function TaintKeys(pFx: TC4Fx; const pDb, pLib, pCfg: string): TStringList;
begin
  Result:= TStringList.Create;
  Result.Sorted:= True;
  Result.Duplicates:= dupAccept;
  for var F: TFinding in TT2h.Findings(TT2h.Eng(pFx, ['lint-all', '--db', pDb, '--db', pLib, '--json', '--quiet', '--config', pCfg]).StdOut) do
    if F.Rule.StartsWith('taint-') then
      Result.Add(Format('%s|%s|%d|%d|%s', [F.Rule, F.FileName, F.Line, F.Col, F.Message]));
end;

function RowCount(pFx: TC4Fx; const pDb, pTable: string): Integer;
begin
  var C: TArray<string>:= TT2h.Col0(pFx, pDb, 'SELECT COUNT(*) AS n FROM ' + pTable);  // dl:ok sql-injection-concat@3c07 -- REVIEWED 2026-12-03 DTEST2h: fixture query over fixed identifiers, run read-only against a scratch index
  Result:= (if Length(C) = 1 then StrToIntDef(C[0], -1) else -1);
end;

procedure TDLT2h1TaintIncrementalTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2htincr');
  var Before: TStringList:= nil;
  var After: TStringList:= nil;
  var Ref: TStringList:= nil;
  try
    Fx.CopyFixture('tests\lint-project\taint', 'src');
    Fx.CopyFixture('tests\lint-project\taint-lib\lib', 'lib');
    var IncDb: string:= Fx.P('inc.sqlite');
    var Fresh: string:= Fx.P('fresh.sqlite');
    var Lib: string:= Fx.P('lib.sqlite');
    var Cfg: string:= Fx.P('empty.json');
    TFile.WriteAllText(Cfg, '{}');
    Fx.Index(Fx.P('lib'), Lib);
    TT2h.Child(Fx, ['index', Fx.P('src'), '--db', IncDb, '--rule-cache-warm', 'off']);
    Before:= TaintKeys(Fx, IncDb, Lib, Cfg);
    FRec.Add('control_findings', Before.Count > 0, 'the fixture has no taint findings');
    var Units: TArray<string>:= TDirectory.GetFiles(Fx.P('src'), '*.pas');
    TArray.Sort<string>(Units, TComparer<string>.Construct(
      function(const pA, pB: string): Integer
      begin
        Result:= CompareText(TPath.GetFileName(pA), TPath.GetFileName(pB));
      end));
    var Edited: Integer:= 0;
    var I: Integer:= 0;
    while I < Length(Units) do
    begin
      var T: string:= TFile.ReadAllText(Units[I], TEncoding.ASCII);
      var M: TMatch:= TRegEx.Match(T, '^unit\s+[\w.]+\s*;\r\n', [roIgnoreCase, roMultiLine]);
      if M.Success then
      begin
        T:= T.Insert(M.Index + M.Length, '// incremental-taint edit: comment only'#13#10);
        TFile.WriteAllText(Units[I], T, TEncoding.ASCII);
        TFile.SetLastWriteTimeUtc(Units[I], IncMinute(TTimeZone.Local.ToUniversalTime(Now), 1));
        Inc(Edited);
      end;
      Inc(I, 2);
    end;
    FRec.Add('edit', (Edited > 0) and (Edited < Length(Units)), 'edited ' + IntToStr(Edited) + ' of ' + IntToStr(Length(Units)) + ' units');
    var Log: string:= TT2h.Child(Fx, ['index', Fx.P('src'), '--db', IncDb, '--rule-cache-warm', 'off']).Both;
    var Skipped: Integer:= 0;
    var M2: TMatch:= TRegEx.Match(Log, 'skipped (\d+) up-to-date', [roIgnoreCase]);
    if M2.Success then
      Skipped:= StrToInt(M2.Groups[1].Value);
    FRec.Add('incremental', Skipped > 0, 'the second run skipped no file up-to-date: ' + Log);
    TT2h.Child(Fx, ['index', Fx.P('src'), '--db', Fresh, '--rule-cache-warm', 'off']);
    var A: Integer:= RowCount(Fx, IncDb, 'data_flows');
    var B: Integer:= RowCount(Fx, Fresh, 'data_flows');
    FRec.Add('rows_data_flows', (A = B) and (A > 0), 'data_flows rows: incremental ' + IntToStr(A) + ', fresh ' + IntToStr(B));
    A:= RowCount(Fx, IncDb, 'call_edges');
    B:= RowCount(Fx, Fresh, 'call_edges');
    FRec.Add('rows_call_edges', (A = B) and (A > 0), 'call_edges rows: incremental ' + IntToStr(A) + ', fresh ' + IntToStr(B));
    After:= TaintKeys(Fx, IncDb, Lib, Cfg);
    Ref:= TaintKeys(Fx, Fresh, Lib, Cfg);
    var Diff: string:= '';
    for var K: string in After do
      if Ref.IndexOf(K) < 0 then
        Diff:= Diff + '< ' + K + '; ';
    for var K: string in Ref do
      if After.IndexOf(K) < 0 then
        Diff:= Diff + '> ' + K + '; ';
    FRec.Add('findings_equal', (Diff = '') and (Ref.Count > 0), 'incremental vs fresh taint findings differ: ' + Diff);
    FRec.Add('control_moved', Before.Text <> Ref.Text, 'pre-edit and post-edit findings are identical: the edit moved nothing');
  finally
    Ref.Free;
    After.Free;
    Before.Free;
    Fx.Free;
  end;
end;

procedure TDLT2h1TaintIncrementalTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1TaintIncrementalTest.H1TaintIncrementalCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1TaintIncrementalCheck', ['control_findings', 'edit', 'incremental', 'rows_data_flows', 'rows_call_edges', 'findings_equal', 'control_moved']);
  TDUnitX.RegisterTestFixture(TDLT2h1TaintIncrementalTest);

end.
