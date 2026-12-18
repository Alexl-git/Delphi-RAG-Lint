unit DLT.T2h1.TaintLibrary;

/// <summary>The taint walk crosses into the LIBRARY store: a mini library indexed into a temp library database and a project calling MyTrim, MyQuote and GetLine give, for the project indexed with and without --library-db, a hit through MyTrim (the path names the library hop), a hit through the library out parameter GetLine, a hit through the uncatalogued MyQuote, and NO MyQuote hit once a config names it a sql sanitizer (MyTrim still hits).</summary>
/// <remarks>Twin of tests\autotest\run_taint_library.ps1 (17 tests: the runner's 15 checks plus 2 that re-read the hits with the hand rows on top). The 12 hit/path/sanitizer checks run on the extractor's own data_flows (the runner's mode real); the 3 "rows inserted" checks and the 2 extra re-reads are the runner's default fixture mode, whose hand rows are written through FireDAC SQLite on the scratch indexes (DLT.T2h1.FlowRows, port of fixture_rows.ps1). Fixtures tests\lint-project\taint-lib\lib and proj. The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_taint_library.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1TaintLibraryTest = class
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
    procedure H1TaintLibraryCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2h1.Common,
  DLT.T2h1.FlowRows;

function LineOf(const pLines: TArray<string>; const pAnchor: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pAnchor) then
      Exit(I + 1);
end;

function AtLine(const pList: TArray<TFinding>; pLine: Integer; out pFirst: TFinding): Integer;
begin
  Result:= 0;
  pFirst:= Default(TFinding);
  for var F: TFinding in pList do
    if (F.Rule = 'taint-sql-injection') and (F.Line = pLine) then
    begin
      if Result = 0 then
        pFirst:= F;
      Inc(Result);
    end;
end;

procedure TDLT2h1TaintLibraryTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2htlib');
  try
    Fx.CopyFixture('tests\lint-project\taint-lib\lib', 'lib');
    Fx.CopyFixture('tests\lint-project\taint-lib\proj', 'proj');
    var Lib: string:= Fx.P('lib.sqlite');
    var Empty: string:= Fx.P('empty.json');
    var Quote: string:= Fx.P('quote-sanitizer.json');
    TFile.WriteAllText(Empty, '{}');
    TFile.WriteAllText(Quote, '{"taint": {"sanitizers": [{"name": "MyQuote", "sanitizes": ["sql"]}]}}');
    Fx.Index(Fx.P('lib'), Lib);
    var Src: TArray<string>:= Fx.Text('proj\uUseLib.pas').Replace(#13, '').Split([#10]);
    var TrimLine: Integer:= LineOf(Src, 'MyTrim(ParamStr(1))');
    var QuoteLine: Integer:= LineOf(Src, 'MyQuote(ParamStr(1))');
    var GetLine: Integer:= LineOf(Src, 'GDb.ExecSQL(S)');
    for var Mode: string in ['with', 'without'] do
    begin
      var Db: string:= Fx.P('proj-' + Mode + '.sqlite');
      if Mode = 'with' then
        Fx.Run(['index', Fx.P('proj'), '--db', Db, '--library-db', Lib])
      else
        Fx.Run(['index', Fx.P('proj'), '--db', Db]);
      var F: TArray<TFinding>:= TT2h.Findings(TT2h.Eng(Fx, ['lint-all', '--db', Db, '--db', Lib, '--json', '--quiet', '--config', Empty]).StdOut);
      var First: TFinding;
      var N: Integer:= AtLine(F, TrimLine, First);
      FRec.Add(Mode + '_trim', N = 1, '[' + Mode + '-library-db] findings at MyTrim line ' + IntToStr(TrimLine) + ': ' + IntToStr(N));
      FRec.Add(Mode + '_trim_path', (N = 1) and First.PathNotes.Contains('through MyTrim'), '[' + Mode + '-library-db] path lacks the library hop: ' + First.PathNotes);
      FRec.Add(Mode + '_getline', AtLine(F, GetLine, First) = 1, '[' + Mode + '-library-db] no single finding at the GetLine sink line ' + IntToStr(GetLine));
      FRec.Add(Mode + '_quote', AtLine(F, QuoteLine, First) = 1, '[' + Mode + '-library-db] uncatalogued MyQuote does not propagate (line ' + IntToStr(QuoteLine) + ')');
      var G: TArray<TFinding>:= TT2h.Findings(TT2h.Eng(Fx, ['lint-all', '--db', Db, '--db', Lib, '--json', '--quiet', '--config', Quote]).StdOut);
      FRec.Add(Mode + '_sanitizer_stops', AtLine(G, QuoteLine, First) = 0, '[' + Mode + '-library-db] a sanitizer named in config does not stop MyQuote (line ' + IntToStr(QuoteLine) + ')');
      FRec.Add(Mode + '_sanitizer_only', AtLine(G, TrimLine, First) = 1, '[' + Mode + '-library-db] the MyQuote sanitizer also stopped MyTrim');
    end;
    // The runner's default fixture mode: hand-populated data_flows rows on top of what the extractor wrote (fixture_rows.ps1, ported in DLT.T2h1.FlowRows).
    var LibRows: string:= TT2hFlowRows.Insert(Lib, Fx.P('lib'), 'minirtl');
    FRec.Add('rows_lib', LibRows = '3', 'library rows inserted: ' + LibRows + ', expected 3');
    for var Mode: string in ['with', 'without'] do
    begin
      var Db: string:= Fx.P('proj-' + Mode + '.sqlite');
      var Rows: string:= TT2hFlowRows.Insert(Db, Fx.P('proj'), 'uselib');
      FRec.Add('rows_' + Mode, Rows = '5', '[' + Mode + '-library-db] project rows inserted: ' + Rows + ', expected 5');
      var F: TArray<TFinding>:= TT2h.Findings(TT2h.Eng(Fx, ['lint-all', '--db', Db, '--db', Lib, '--json', '--quiet', '--config', Empty]).StdOut);
      var First: TFinding;
      FRec.Add('fx_' + Mode + '_hits', (AtLine(F, TrimLine, First) = 1) and (AtLine(F, GetLine, First) = 1) and (AtLine(F, QuoteLine, First) = 1),
        '[' + Mode + '-library-db] with the hand rows on top, MyTrim, GetLine and MyQuote each keep exactly one finding');
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT2h1TaintLibraryTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1TaintLibraryTest.H1TaintLibraryCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1TaintLibraryCheck', [
    'with_trim', 'with_trim_path', 'with_getline', 'with_quote', 'with_sanitizer_stops', 'with_sanitizer_only', 'without_trim', 'without_trim_path',
    'without_getline', 'without_quote', 'without_sanitizer_stops', 'without_sanitizer_only', 'rows_lib', 'rows_with', 'rows_without', 'fx_with_hits',
    'fx_without_hits']);
  TDUnitX.RegisterTestFixture(TDLT2h1TaintLibraryTest);

end.
