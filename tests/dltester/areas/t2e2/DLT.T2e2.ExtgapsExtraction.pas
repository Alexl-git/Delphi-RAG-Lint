unit DLT.T2e2.ExtgapsExtraction;

/// <summary>Extraction gaps of the happens-before fixtures: a class-const read through TEvgCfg.CInstances binds, a .dpr main block records arg rows under the program symbol, a handler shared by two DFM events lists both, and an event-handler assignment (H.OnEvt := H.Handler) binds Handler without a call edge while real calls stay certain.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (13 Checks -> 13 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_extgaps_extraction.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fExtgapsExtractionTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index events-global exits 0.</summary>
    [Test] procedure EventsGlobalIndexExitsZero;
    /// <summary>index events-args exits 0.</summary>
    [Test] procedure EventsArgsIndexExitsZero;
    /// <summary>TEvgCfg.CInstances (evgData.pas:83) binds to evgData.TEvgCfg.CInstances.</summary>
    [Test] procedure G1ClassConstBinds;
    /// <summary>Control: the unqualified write inside TEvgCfg.Init stays bound.</summary>
    [Test] procedure G1UnqualifiedWriteStaysBound;
    /// <summary>evArgs.dpr main block has an arg row Fill <- GDpr under the program symbol.</summary>
    [Test] procedure G2DprMainBlockArgRow;
    /// <summary>Control: evaData.pas extractor rows unchanged (7).</summary>
    [Test] procedure G2ExtractorRowsUnchanged;
    /// <summary>btnGoClick dfm_event = btnGo.OnClick, btnAgain.OnClick.</summary>
    [Test] procedure G4SharedHandlerBothEvents;
    /// <summary>Control: FormCreate keeps one binding.</summary>
    [Test] procedure G4FormCreateKeepsOne;
    /// <summary>index events-assign exits 0.</summary>
    [Test] procedure EventsAssignIndexExitsZero;
    /// <summary>H.OnEvt := H.Handler binds Handler with no call edge -- an 'address' edge since 1.68 (EXT168-GH24ADDR, GitHub #24).</summary>
    [Test] procedure G6AssignBindsWithoutEdge;
    /// <summary>Control: the statement H.Handler; stays a certain call.</summary>
    [Test] procedure G6StatementStaysCertain;
    /// <summary>Control: V := H.GetVal stays a certain call.</summary>
    [Test] procedure G6FunctionStaysCertain;
    /// <summary>Control: if ... then H.Handler; stays a certain call.</summary>
    [Test] procedure G6IfThenStaysCertain;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2e2.Common;

procedure CopyFixture(const pName, pDst: string);
begin
  TDirectory.CreateDirectory(pDst);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\happens-before\' + pName)) do
    TFile.Copy(F, TPath.Combine(pDst, ExtractFileName(F)), True);
end;

function EdgeAt(const pDb: string; pLine: Integer): string;
begin
  { 1.68 (EXT168-GH24ADDR, GitHub #24): an address edge prints as '<confidence>:address', a call as '<confidence>'. }
  Result:= TT2e2.SqlText(pDb, 'select s.qualified_name, coalesce((select ce.confidence || coalesce('':'' || ce.edge_kind, '''') from call_edges ce where ce.ref_id=r.id), ''no-edge'') ' +
    'from refs r join symbols s on s.id=r.symbol_id where r.start_line=' + IntToStr(pLine) + ' and r.name_text in (''Handler'',''GetVal'') ' +
    'and r.kind in (''member-access'',''call'') order by r.kind');
end;

procedure TDLT2fExtgapsExtractionTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('extgap1');
  var GDir: string:= TPath.Combine(FWork, 'events-global');
  var ADir: string:= TPath.Combine(FWork, 'events-args');
  CopyFixture('events-global', GDir);
  CopyFixture('events-args', ADir);
  var G: string:= TPath.Combine(FWork, 'events-global.sqlite');
  var A: string:= TPath.Combine(FWork, 'events-args.sqlite');
  FO.Rec('EventsGlobalIndexExitsZero', TT2e.Eng(['index', GDir, '--db', G]).ExitCode = 0, 'exit code not 0');
  FO.Rec('EventsArgsIndexExitsZero', TT2e.Eng(['index', ADir, '--db', A]).ExitCode = 0, 'exit code not 0');
  var Rr: string:= TT2e2.SqlText(G, 'select s.qualified_name from refs r join files f on f.id=r.file_id join symbols s on s.id=r.symbol_id where f.path like ''%evgData.pas'' and r.start_line=83 and r.name_text=''CInstances''');
  FO.Rec('G1ClassConstBinds', Rr.Contains('evgData.TEvgCfg.CInstances'), Rr);
  var C: string:= TT2e2.SqlText(G, 'select s.qualified_name from refs r join files f on f.id=r.file_id join symbols s on s.id=r.symbol_id where f.path like ''%evgData.pas'' and r.start_line=89 and r.name_text=''CInstances'' and r.kind=''write''');
  FO.Rec('G1UnqualifiedWriteStaysBound', C.Contains('evgData.TEvgCfg.CInstances'), C);
  var D: string:= TT2e2.SqlText(A, 'select d.dst_kind, d.dst_name, d.src_name, s.kind from data_flows d join files f on f.id=d.file_id join symbols s on s.id=d.symbol_id where f.path like ''%evArgs.dpr''');
  FO.Rec('G2DprMainBlockArgRow', TRegEx.IsMatch(D, 'arg\s+Fill\s+GDpr\s+program'), D);
  var N: string:= TT2e2.SqlText(A, 'select count(*) from data_flows d join files f on f.id=d.file_id where f.path like ''%evaData.pas'' and coalesce(d.val_class, '''') = '''' and not (d.dst_kind=''global'' and d.src_kind=''argout'' and d.dst_index >= 0)');
  FO.Rec('G2ExtractorRowsUnchanged', TRegEx.IsMatch(N, '(?m)^\s*7\s*$'), N);
  var E: string:= TT2e2.SqlText(G, 'select sf.dfm_event from symbol_facts sf join symbols s on s.id=sf.symbol_id where s.name=''btnGoClick'' and s.kind=''method'' and sf.dfm_event is not null and sf.dfm_event <> ''''');
  FO.Rec('G4SharedHandlerBothEvents', E.Contains('btnGo.OnClick, btnAgain.OnClick'), E);
  var Fc: string:= TT2e2.SqlText(G, 'select sf.dfm_event from symbol_facts sf join symbols s on s.id=sf.symbol_id where s.name=''FormCreate'' and sf.dfm_event <> ''''');
  FO.Rec('G4FormCreateKeepsOne', Fc.Contains('.OnCreate') and not Fc.Contains(','), Fc);
  var Ev: string:= TPath.Combine(FWork, 'events-assign');
  TT2e.Put(TPath.Combine(Ev, 'EvAssign.pas'), '''
    unit EvAssign;

    interface

    type
      TEvt = procedure of object;
      THolder = class
      private
        FOnEvt: TEvt;
      public
        procedure Handler;
        function GetVal: Integer;
        property OnEvt: TEvt read FOnEvt write FOnEvt;
      end;

    procedure Wire(H: THolder);

    implementation

    procedure THolder.Handler;
    begin
    end;

    function THolder.GetVal: Integer;
    begin
      Result := 1;
    end;

    procedure Wire(H: THolder);
    var
      V: Integer;
    begin
      H.OnEvt := H.Handler;
      H.Handler;
      V := H.GetVal;
      if V > 0 then H.Handler;
    end;

    end.
    ''');
  var Edb: string:= TPath.Combine(FWork, 'events-assign.sqlite');
  FO.Rec('EventsAssignIndexExitsZero', TT2e.Eng(['index', Ev, '--db', Edb]).ExitCode = 0, 'exit code not 0');
  var A1: string:= EdgeAt(Edb, 33);  // dl:ok large-magic-number@c925, magic-literal@c925 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  FO.Rec('G6AssignBindsWithoutEdge', TRegEx.IsMatch(A1, 'THolder\.Handler\s+certain:address'), A1);
  var A2: string:= EdgeAt(Edb, 34);  // dl:ok large-magic-number@de53, magic-literal@de53 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  FO.Rec('G6StatementStaysCertain', TRegEx.IsMatch(A2, '(?m)THolder\.Handler\s+certain\s*$'), A2);
  var A3: string:= EdgeAt(Edb, 35);  // dl:ok large-magic-number@24ad, magic-literal@24ad -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  FO.Rec('G6FunctionStaysCertain', TRegEx.IsMatch(A3, '(?m)THolder\.GetVal\s+certain\s*$'), A3);
  var A4: string:= EdgeAt(Edb, 36);  // dl:ok large-magic-number@ee33, magic-literal@ee33 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  FO.Rec('G6IfThenStaysCertain', TRegEx.IsMatch(A4, '(?m)THolder\.Handler\s+certain\s*$'), A4);
end;

procedure TDLT2fExtgapsExtractionTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fExtgapsExtractionTest.EventsGlobalIndexExitsZero;
begin
  FO.Expect('EventsGlobalIndexExitsZero');
end;

procedure TDLT2fExtgapsExtractionTest.EventsArgsIndexExitsZero;
begin
  FO.Expect('EventsArgsIndexExitsZero');
end;

procedure TDLT2fExtgapsExtractionTest.G1ClassConstBinds;
begin
  FO.Expect('G1ClassConstBinds');
end;

procedure TDLT2fExtgapsExtractionTest.G1UnqualifiedWriteStaysBound;
begin
  FO.Expect('G1UnqualifiedWriteStaysBound');
end;

procedure TDLT2fExtgapsExtractionTest.G2DprMainBlockArgRow;
begin
  FO.Expect('G2DprMainBlockArgRow');
end;

procedure TDLT2fExtgapsExtractionTest.G2ExtractorRowsUnchanged;
begin
  FO.Expect('G2ExtractorRowsUnchanged');
end;

procedure TDLT2fExtgapsExtractionTest.G4SharedHandlerBothEvents;
begin
  FO.Expect('G4SharedHandlerBothEvents');
end;

procedure TDLT2fExtgapsExtractionTest.G4FormCreateKeepsOne;
begin
  FO.Expect('G4FormCreateKeepsOne');
end;

procedure TDLT2fExtgapsExtractionTest.EventsAssignIndexExitsZero;
begin
  FO.Expect('EventsAssignIndexExitsZero');
end;

procedure TDLT2fExtgapsExtractionTest.G6AssignBindsWithoutEdge;
begin
  FO.Expect('G6AssignBindsWithoutEdge');
end;

procedure TDLT2fExtgapsExtractionTest.G6StatementStaysCertain;
begin
  FO.Expect('G6StatementStaysCertain');
end;

procedure TDLT2fExtgapsExtractionTest.G6FunctionStaysCertain;
begin
  FO.Expect('G6FunctionStaysCertain');
end;

procedure TDLT2fExtgapsExtractionTest.G6IfThenStaysCertain;
begin
  FO.Expect('G6IfThenStaysCertain');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fExtgapsExtractionTest);

end.
