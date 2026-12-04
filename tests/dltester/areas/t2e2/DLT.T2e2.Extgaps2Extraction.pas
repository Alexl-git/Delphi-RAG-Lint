unit DLT.T2e2.Extgaps2Extraction;

/// <summary>Extraction gaps closed in the 1.52 gap wave: .dpr exports entries are export refs bound without call edges, var / out arguments write the global passed in (data_flows argout, re-index derives them once), and ref columns count UTF-16 units after a non-ASCII or surrogate-pair comment.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (15 Checks -> 15 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_extgaps2_extraction.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fExtgaps2ExtractionTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exports exits 0.</summary>
    [Test] procedure ExportsIndexExitsZero;
    /// <summary>exports Exported1 -> kind export, bound to ExpLib.Exported1, 0 call edges.</summary>
    [Test] procedure ExportedOneIsExportRef;
    /// <summary>exports Exported2 name 'E2' -> kind export, bound, 0 call edges.</summary>
    [Test] procedure ExportedTwoNamedIsExportRef;
    /// <summary>Control: Helper; stays a call with 1 call edge.</summary>
    [Test] procedure HelperCallStaysCall;
    /// <summary>No exports entry is a call ref any more.</summary>
    [Test] procedure NoExportsEntryIsCall;
    /// <summary>index argout exits 0.</summary>
    [Test] procedure ArgoutIndexExitsZero;
    /// <summary>Fill(GCount) (var) -> global GCount at 34:8 <- argout 0 of Fill at 34:3.</summary>
    [Test] procedure VarArgWritesGlobal;
    /// <summary>Load(GName) (out) -> global GName at 35:8 <- argout 0 of Load at 35:3.</summary>
    [Test] procedure OutArgWritesGlobal;
    /// <summary>Control: Show(GName) (const) and Fill(L) (a local) write no global.</summary>
    [Test] procedure ConstAndLocalWriteNoGlobal;
    /// <summary>Control: the extractor's 3 arg rows are unchanged.</summary>
    [Test] procedure ArgRowsUnchanged;
    /// <summary>A forced re-index re-derives the rows once (2, not 4).</summary>
    [Test] procedure ReindexDerivesOnce;
    /// <summary>index nonascii exits 0.</summary>
    [Test] procedure NonasciiIndexExitsZero;
    /// <summary>Foo after a 2-char non-ASCII comment: start_col 8, end_col 11.</summary>
    [Test] procedure ColAfterNonAsciiComment;
    /// <summary>Foo after a surrogate-pair comment: start_col 8.</summary>
    [Test] procedure ColAfterSurrogateComment;
    /// <summary>Control: Foo on an ASCII line keeps start_col 3.</summary>
    [Test] procedure ColAsciiControl;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2e2.Common;

function RefAt(const pDb: string; pLine: Integer; const pName: string): string;
begin
  Result:= TT2f.SqlText(pDb, 'select r.kind, coalesce(s.qualified_name,''unbound''), (select count(*) from call_edges c where c.ref_id=r.id) ' +
    'from refs r left join symbols s on s.id=r.symbol_id where r.start_line=' + IntToStr(pLine) + ' and r.name_text=''' + pName + '''');
end;

procedure TDLT2fExtgaps2ExtractionTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('extgap2');
  var ExDir: string:= TPath.Combine(FWork, 'exports');
  TT2e.Put(TPath.Combine(ExDir, 'ExpLib.dpr'), '''
    library ExpLib;

    procedure Exported1;
    begin
    end;

    function Exported2(A: Integer): Integer;
    begin
      Result := A;
    end;

    procedure Helper;
    begin
    end;

    procedure Caller;
    begin
      Helper;
    end;

    exports
      Exported1,
      Exported2 name 'E2';

    begin
      Caller;
    end.
    ''');
  var X6: string:= TPath.Combine(FWork, 'exports.sqlite');
  FO.Rec('ExportsIndexExitsZero', TT2e.Eng(['index', ExDir, '--db', X6]).ExitCode = 0, 'exit code not 0');
  var E1: string:= RefAt(X6, 22, 'Exported1');  // dl:ok large-magic-number@d518 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  FO.Rec('ExportedOneIsExportRef', TRegEx.IsMatch(E1, '^export\s+ExpLib\.Exported1\s+0\s*$'), E1);
  var E2: string:= RefAt(X6, 23, 'Exported2');  // dl:ok large-magic-number@9f2e -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  FO.Rec('ExportedTwoNamedIsExportRef', TRegEx.IsMatch(E2, '^export\s+ExpLib\.Exported2\s+0\s*$'), E2);
  var C1: string:= RefAt(X6, 18, 'Helper');  // dl:ok large-magic-number@82db -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  FO.Rec('HelperCallStaysCall', TRegEx.IsMatch(C1, '^call\s+ExpLib\.Helper\s+1\s*$'), C1);
  var Nc: string:= TT2f.SqlText(X6, 'select count(*) from refs where kind=''call'' and name_text like ''Exported%''');
  FO.Rec('NoExportsEntryIsCall', TRegEx.IsMatch(Nc, '^\s*0\s*$'), Nc);
  var AoDir: string:= TPath.Combine(FWork, 'argout');
  TT2e.Put(TPath.Combine(AoDir, 'HbOut.pas'), '''
    unit HbOut;

    interface

    var
      GCount: Integer;
      GName: string;

    procedure Fill(var A: Integer);
    procedure Load(out S: string);
    procedure Show(const S: string);
    procedure Run;

    implementation

    procedure Fill(var A: Integer);
    begin
      A := 1;
    end;

    procedure Load(out S: string);
    begin
      S := 'x';
    end;

    procedure Show(const S: string);
    begin
    end;

    procedure Run;
    var
      L: Integer;
    begin
      Fill(GCount);
      Load(GName);
      Show(GName);
      Fill(L);
    end;

    end.
    ''');
  var X3: string:= TPath.Combine(FWork, 'argout.sqlite');
  FO.Rec('ArgoutIndexExitsZero', TT2e.Eng(['index', AoDir, '--db', X3]).ExitCode = 0, 'exit code not 0');
  var G: string:= TT2f.SqlText(X3, 'select dst_line, dst_col, dst_index, dst_name, src_index, src_line, src_col, src_name from data_flows where dst_kind=''global'' and src_kind=''argout'' order by dst_line');
  FO.Rec('VarArgWritesGlobal', TRegEx.IsMatch(G, '(?m)^34\s+8\s+0\s+GCount\s+0\s+34\s+3\s+Fill\s*$'), G);
  FO.Rec('OutArgWritesGlobal', TRegEx.IsMatch(G, '(?m)^35\s+8\s+0\s+GName\s+0\s+35\s+3\s+Load\s*$'), G);
  FO.Rec('ConstAndLocalWriteNoGlobal', not TRegEx.IsMatch(G, '(?m)^3[67]\s'), G);
  var A: string:= TT2f.SqlText(X3, 'select count(*) from data_flows where dst_kind=''arg'' and coalesce(val_class, '''') = ''''');
  FO.Rec('ArgRowsUnchanged', TRegEx.IsMatch(A, '^\s*3\s*$'), A);
  TT2e.Eng(['index', AoDir, '--db', X3, '--force-reparse']);
  var N: string:= TT2f.SqlText(X3, 'select count(*) from data_flows where dst_kind=''global'' and src_kind=''argout''');
  FO.Rec('ReindexDerivesOnce', TRegEx.IsMatch(N, '^\s*2\s*$'), N);
  var NaDir: string:= TPath.Combine(FWork, 'nonascii');
  TDirectory.CreateDirectory(NaDir);
  var Acc: string:= Char($E9) + Char($E8);  // dl:ok magic-literal@39d0 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  var Sp: string:= Char($D83D) + Char($DE00);  // dl:ok magic-literal@6fda -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  var Src: string:= 'unit NonAsc;' + #13#10 +
    '' + #13#10 +
    'interface' + #13#10 +
    '' + #13#10 +
    'procedure Foo;' + #13#10 +
    'procedure Bar;' + #13#10 +
    '' + #13#10 +
    'implementation' + #13#10 +
    '' + #13#10 +
    'procedure Foo;' + #13#10 +
    'begin' + #13#10 +
    'end;' + #13#10 +
    '' + #13#10 +
    'procedure Bar;' + #13#10 +
    'begin' + #13#10 +
    '  {' + Acc + '} Foo;' + #13#10 +
    '  {' + Sp + '} Foo;' + #13#10 +
    '  Foo;' + #13#10 +
    'end;' + #13#10 +
    '' + #13#10 +
    'end.' + #13#10;
  TFile.WriteAllText(TPath.Combine(NaDir, 'NonAsc.pas'), Src, TUTF8Encoding.Create(False));
  var Xc: string:= TPath.Combine(FWork, 'nonascii.sqlite');
  FO.Rec('NonasciiIndexExitsZero', TT2e.Eng(['index', NaDir, '--db', Xc]).ExitCode = 0, 'exit code not 0');
  var Rr: string:= TT2f.SqlText(Xc, 'select start_line, start_col, end_col from refs where name_text=''Foo'' and kind=''call'' order by start_line');
  FO.Rec('ColAfterNonAsciiComment', TRegEx.IsMatch(Rr, '(?m)^16\s+8\s+11\s*$'), Rr);
  FO.Rec('ColAfterSurrogateComment', TRegEx.IsMatch(Rr, '(?m)^17\s+8\s+11\s*$'), Rr);
  FO.Rec('ColAsciiControl', TRegEx.IsMatch(Rr, '(?m)^18\s+3\s+6\s*$'), Rr);
end;

procedure TDLT2fExtgaps2ExtractionTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fExtgaps2ExtractionTest.ExportsIndexExitsZero;
begin
  FO.Expect('ExportsIndexExitsZero');
end;

procedure TDLT2fExtgaps2ExtractionTest.ExportedOneIsExportRef;
begin
  FO.Expect('ExportedOneIsExportRef');
end;

procedure TDLT2fExtgaps2ExtractionTest.ExportedTwoNamedIsExportRef;
begin
  FO.Expect('ExportedTwoNamedIsExportRef');
end;

procedure TDLT2fExtgaps2ExtractionTest.HelperCallStaysCall;
begin
  FO.Expect('HelperCallStaysCall');
end;

procedure TDLT2fExtgaps2ExtractionTest.NoExportsEntryIsCall;
begin
  FO.Expect('NoExportsEntryIsCall');
end;

procedure TDLT2fExtgaps2ExtractionTest.ArgoutIndexExitsZero;
begin
  FO.Expect('ArgoutIndexExitsZero');
end;

procedure TDLT2fExtgaps2ExtractionTest.VarArgWritesGlobal;
begin
  FO.Expect('VarArgWritesGlobal');
end;

procedure TDLT2fExtgaps2ExtractionTest.OutArgWritesGlobal;
begin
  FO.Expect('OutArgWritesGlobal');
end;

procedure TDLT2fExtgaps2ExtractionTest.ConstAndLocalWriteNoGlobal;
begin
  FO.Expect('ConstAndLocalWriteNoGlobal');
end;

procedure TDLT2fExtgaps2ExtractionTest.ArgRowsUnchanged;
begin
  FO.Expect('ArgRowsUnchanged');
end;

procedure TDLT2fExtgaps2ExtractionTest.ReindexDerivesOnce;
begin
  FO.Expect('ReindexDerivesOnce');
end;

procedure TDLT2fExtgaps2ExtractionTest.NonasciiIndexExitsZero;
begin
  FO.Expect('NonasciiIndexExitsZero');
end;

procedure TDLT2fExtgaps2ExtractionTest.ColAfterNonAsciiComment;
begin
  FO.Expect('ColAfterNonAsciiComment');
end;

procedure TDLT2fExtgaps2ExtractionTest.ColAfterSurrogateComment;
begin
  FO.Expect('ColAfterSurrogateComment');
end;

procedure TDLT2fExtgaps2ExtractionTest.ColAsciiControl;
begin
  FO.Expect('ColAsciiControl');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fExtgaps2ExtractionTest);

end.
