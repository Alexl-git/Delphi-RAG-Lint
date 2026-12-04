unit DLT.T2e2.FileFacts149;

/// <summary>The 1.49 file-fact tables (file_includes, dfm_objects, pp_regions) are filled for the file-facts-149 fixture: a uses clause behind {$I}, host sections after it, include ordinals and lines, cycles through the include, DFM object trees (inline and inherited blocks), preprocessor regions with branches, and an empty control project has no rows.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (18 Checks -> 18 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_file_facts_149.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fFileFacts149Test = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The three file-fact tables exist.</summary>
    [Test] procedure TablesExist;
    /// <summary>F4: FfIncA uses exactly FfIncB.</summary>
    [Test] procedure IncAUsesExactlyIncB;
    /// <summary>F4: the edge comes from FfIncUses.inc, interface.</summary>
    [Test] procedure EdgeComesFromIncludeFile;
    /// <summary>F4: no swallowed section, no placeholder entry.</summary>
    [Test] procedure NoSwallowedSectionNoPlaceholder;
    /// <summary>F4: the host sections after the uses clause are extracted.</summary>
    [Test] procedure HostSectionsExtracted;
    /// <summary>F4: the comma case keeps FfIncA, FfIncB, FfRegions.</summary>
    [Test] procedure CommaCaseKeepsAllUnits;
    /// <summary>F4: file_includes has 2 rows for FfIncA.</summary>
    [Test] procedure IncAHasTwoIncludeRows;
    /// <summary>F4: uses-list include = interface, in_uses 1, line 6, depth 0.</summary>
    [Test] procedure UsesListIncludeRow;
    /// <summary>F4: defines include = implementation, in_uses 0.</summary>
    [Test] procedure DefinesIncludeRow;
    /// <summary>F4: cycles sees FfIncA <-> FfIncB.</summary>
    [Test] procedure CyclesSeeIncludeCycle;
    /// <summary>F5: dfm_objects of FfForm.dfm.</summary>
    [Test] procedure DfmObjectsOfForm;
    /// <summary>F5: symbol_id joins the block symbol by name.</summary>
    [Test] procedure DfmSymbolIdJoinsByName;
    /// <summary>F5: inherited blocks.</summary>
    [Test] procedure InheritedBlocks;
    /// <summary>F6: pp_regions of FfRegions.pas.</summary>
    [Test] procedure PpRegionsOfFfRegions;
    /// <summary>Control: the control project was indexed.</summary>
    [Test] procedure ControlProjectIndexed;
    /// <summary>Control: file_includes has 0 rows.</summary>
    [Test] procedure ControlFileIncludesEmpty;
    /// <summary>Control: dfm_objects has 0 rows.</summary>
    [Test] procedure ControlDfmObjectsEmpty;
    /// <summary>Control: pp_regions has 0 rows.</summary>
    [Test] procedure ControlPpRegionsEmpty;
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
  System.StrUtils;

function Col(const pQ: TDLSqlResult; pRow: Integer; const pName: string): string;
begin
  Result:= pQ.Cell(pRow, pName);
end;

function Joined(const pQ: TDLSqlResult; const pName: string): string;
begin
  Result:= '';
  for var I: Integer:= 0 to pQ.RowCount - 1 do
    Result:= Result + IfThen(Result = '', '', ',') + pQ.Cell(I, pName);
end;

function Count(const pDb, pTable: string): Integer;
begin
  var Q: TDLSqlResult:= TT2e.Sql(pDb, 'SELECT COUNT(*) AS n FROM ' + pTable);  // dl:ok sql-injection-concat@5cae -- REVIEWED 2026-12-03 DTEST2e-B: SELECT on a scratch test DB; the concatenated part is a fixed identifier or number chosen by this test
  Result:= -1;
  if Q.RowCount = 1 then
    Result:= StrToIntDef(Q.Cell(0, 'n'), -1);
end;

procedure TDLT2fFileFacts149Test.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('ff149');
  var Fx: string:= TDLPaths.Repo('tests\fixtures\file-facts-149');
  var DbFacts: string:= TPath.Combine(FWork, 'facts.sqlite');
  var DbCtl: string:= TPath.Combine(FWork, 'control.sqlite');
  TT2e.Eng(['index', TPath.Combine(Fx, 'facts'), '--db', DbFacts]);
  TT2e.Eng(['index', TPath.Combine(Fx, 'control'), '--db', DbCtl]);
  var Tabs: TDLSqlResult:= TT2e.Sql(DbFacts, 'SELECT name FROM sqlite_master WHERE type = ''table'' AND name IN (''file_includes'', ''dfm_objects'', ''pp_regions'')');
  FO.Rec('TablesExist', Tabs.RowCount = 3, 'tables=' + IntToStr(Tabs.RowCount));  // dl:ok magic-literal@e7ea -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  var UsesA: TDLSqlResult:= TT2e.Sql(DbFacts, 'SELECT u.unit_name, u.section, u.origin_path FROM unit_uses u JOIN files f ON f.id = u.file_id WHERE f.path LIKE ''%\FfIncA.pas'' ORDER BY u.start_line');
  FO.Rec('IncAUsesExactlyIncB', (UsesA.RowCount = 1) and (Col(UsesA, 0, 'unit_name') = 'FfIncB'), '(' + Joined(UsesA, 'unit_name') + ')');
  FO.Rec('EdgeComesFromIncludeFile', (UsesA.RowCount = 1) and Col(UsesA, 0, 'origin_path').EndsWith('\FfIncUses.inc') and (Col(UsesA, 0, 'section') = 'interface'), 'origin=' + Col(UsesA, 0, 'origin_path'));
  var Junk: TDLSqlResult:= TT2e.Sql(DbFacts, 'SELECT unit_name FROM unit_uses WHERE unit_name IN (''type'', ''TFfIncA'', ''TFfComma'') OR unit_name LIKE ''DLINC%''');
  FO.Rec('NoSwallowedSectionNoPlaceholder', Junk.RowCount = 0, '(' + Joined(Junk, 'unit_name') + ')');
  var Cls: TDLSqlResult:= TT2e.Sql(DbFacts, 'SELECT name FROM symbols WHERE name IN (''TFfIncA'', ''TFfComma'') AND kind = ''class''');
  FO.Rec('HostSectionsExtracted', Cls.RowCount = 2, '(' + Joined(Cls, 'name') + ')');
  var UsesC: TDLSqlResult:= TT2e.Sql(DbFacts, 'SELECT u.unit_name FROM unit_uses u JOIN files f ON f.id = u.file_id WHERE f.path LIKE ''%\FfComma.pas'' ORDER BY u.unit_name');
  FO.Rec('CommaCaseKeepsAllUnits', Joined(UsesC, 'unit_name') = 'FfIncA,FfIncB,FfRegions', '(' + Joined(UsesC, 'unit_name') + ')');
  var IncA: TDLSqlResult:= TT2e.Sql(DbFacts, 'SELECT i.inc_path, i.section, i.in_uses, i.depth, i.host_line FROM file_includes i JOIN files f ON f.id = i.file_id WHERE f.path LIKE ''%\FfIncA.pas'' ORDER BY i.ordinal');
  FO.Rec('IncAHasTwoIncludeRows', IncA.RowCount = 2, 'rows=' + IntToStr(IncA.RowCount));
  FO.Rec('UsesListIncludeRow', (IncA.RowCount = 2) and Col(IncA, 0, 'inc_path').EndsWith('\FfIncUses.inc') and (Col(IncA, 0, 'section') = 'interface') and  // dl:ok boolean-expression-complexity@dc5c -- REVIEWED 2026-12-03 DTEST2e-B: one named-outcome predicate mirroring the runner's single Check
    (Col(IncA, 0, 'in_uses') = '1') and (Col(IncA, 0, 'host_line') = '6') and (Col(IncA, 0, 'depth') = '0'), 'row0=' + Col(IncA, 0, 'inc_path') + ' ' + Col(IncA, 0, 'section') + ' ' + Col(IncA, 0, 'in_uses') + ' ' + Col(IncA, 0, 'host_line'));
  FO.Rec('DefinesIncludeRow', (IncA.RowCount = 2) and Col(IncA, 1, 'inc_path').EndsWith('\FfDefs.inc') and (Col(IncA, 1, 'section') = 'implementation') and (Col(IncA, 1, 'in_uses') = '0'), 'row1=' + Col(IncA, 1, 'inc_path') + ' ' + Col(IncA, 1, 'section') + ' ' + Col(IncA, 1, 'in_uses'));
  var Cyc: string:= TT2e.Eng(['cycles', '--db', DbFacts]).Both;
  FO.Rec('CyclesSeeIncludeCycle', Cyc.ToLower.Contains('ffinca') and Cyc.ToLower.Contains('ffincb'), Cyc);
  var Dfm: TDLSqlResult:= TT2e.Sql(DbFacts, 'SELECT o.name, o.class_name, o.parent_name, o.obj_kind, o.depth, s.name AS sym_name FROM dfm_objects o JOIN files f ON f.id = o.file_id LEFT JOIN symbols s ON s.id = o.symbol_id WHERE f.path LIKE ''%\FfForm.dfm'' ORDER BY o.ordinal');
  var DfmText: string:= '';
  for var I: Integer:= 0 to Dfm.RowCount - 1 do
    DfmText:= DfmText + IfThen(DfmText = '', '', ' ') + Col(Dfm, I, 'name') + ':' + Col(Dfm, I, 'class_name') + ':' + Col(Dfm, I, 'parent_name') + ':' + Col(Dfm, I, 'obj_kind') + ':' + Col(Dfm, I, 'depth');
  FO.Rec('DfmObjectsOfForm', DfmText = 'FfForm:TFfForm::object:0 Panel1:TPanel:FfForm:object:1 Button1:TButton:Panel1:object:2 Frame1:TFfFrame:FfForm:inline:1', '(' + DfmText + ')');
  var SymOk: Boolean:= Dfm.RowCount = 4;  // dl:ok magic-literal@65b9 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  for var I: Integer:= 0 to Dfm.RowCount - 1 do
    if Col(Dfm, I, 'sym_name') <> Col(Dfm, I, 'name') then
      SymOk:= False;
  FO.Rec('DfmSymbolIdJoinsByName', SymOk, 'rows=' + IntToStr(Dfm.RowCount));
  var Inh: TDLSqlResult:= TT2e.Sql(DbFacts, 'SELECT o.obj_kind FROM dfm_objects o JOIN files f ON f.id = o.file_id WHERE f.path LIKE ''%\FfInh.dfm'' ORDER BY o.ordinal');
  FO.Rec('InheritedBlocks', Joined(Inh, 'obj_kind') = 'inherited,inherited', Joined(Inh, 'obj_kind'));  // dl:ok duplicate-code@7fb4 -- REVIEWED 2026-12-03 DTEST2e-B: twin of two parallel runner checks
  var Pp: TDLSqlResult:= TT2e.Sql(DbFacts, 'SELECT r.region, r.branch, r.parent, r.directive, r.condition, r.start_line, r.end_line, r.active FROM pp_regions r JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%\FfRegions.pas'' ORDER BY r.region, r.branch');
  var PpText: string:= '';
  for var I: Integer:= 0 to Pp.RowCount - 1 do
    PpText:= PpText + IfThen(PpText = '', '', ' ') + Col(Pp, I, 'region') + '.' + Col(Pp, I, 'branch') + '/' + Col(Pp, I, 'parent') + ':' + Col(Pp, I, 'directive') + '(' + Col(Pp, I, 'condition') + ')' +
      Col(Pp, I, 'start_line') + '-' + Col(Pp, I, 'end_line') + '=' + Col(Pp, I, 'active');
  FO.Rec('PpRegionsOfFfRegions', PpText = '0.0/-1:ifdef(FF_ON)6-13=1 0.1/-1:else()13-15=0 1.0/0:ifdef(FF_OFF)8-10=0 1.1/0:else()10-12=1 2.0/-1:if(FF_UNDEFINED_NAME)16-18=0 2.1/-1:elseif(Defined(FF_ON))18-20=1', PpText);
  var Files: Integer:= Count(DbCtl, 'files');
  FO.Rec('ControlProjectIndexed', Files >= 1, 'files=' + IntToStr(Files));
  FO.Rec('ControlFileIncludesEmpty', Count(DbCtl, 'file_includes') = 0, 'rows=' + IntToStr(Count(DbCtl, 'file_includes')));
  FO.Rec('ControlDfmObjectsEmpty', Count(DbCtl, 'dfm_objects') = 0, 'rows=' + IntToStr(Count(DbCtl, 'dfm_objects')));
  FO.Rec('ControlPpRegionsEmpty', Count(DbCtl, 'pp_regions') = 0, 'rows=' + IntToStr(Count(DbCtl, 'pp_regions')));
end;

procedure TDLT2fFileFacts149Test.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fFileFacts149Test.TablesExist;
begin
  FO.Expect('TablesExist');
end;

procedure TDLT2fFileFacts149Test.IncAUsesExactlyIncB;
begin
  FO.Expect('IncAUsesExactlyIncB');
end;

procedure TDLT2fFileFacts149Test.EdgeComesFromIncludeFile;
begin
  FO.Expect('EdgeComesFromIncludeFile');
end;

procedure TDLT2fFileFacts149Test.NoSwallowedSectionNoPlaceholder;
begin
  FO.Expect('NoSwallowedSectionNoPlaceholder');
end;

procedure TDLT2fFileFacts149Test.HostSectionsExtracted;
begin
  FO.Expect('HostSectionsExtracted');
end;

procedure TDLT2fFileFacts149Test.CommaCaseKeepsAllUnits;
begin
  FO.Expect('CommaCaseKeepsAllUnits');
end;

procedure TDLT2fFileFacts149Test.IncAHasTwoIncludeRows;
begin
  FO.Expect('IncAHasTwoIncludeRows');
end;

procedure TDLT2fFileFacts149Test.UsesListIncludeRow;
begin
  FO.Expect('UsesListIncludeRow');
end;

procedure TDLT2fFileFacts149Test.DefinesIncludeRow;
begin
  FO.Expect('DefinesIncludeRow');
end;

procedure TDLT2fFileFacts149Test.CyclesSeeIncludeCycle;
begin
  FO.Expect('CyclesSeeIncludeCycle');
end;

procedure TDLT2fFileFacts149Test.DfmObjectsOfForm;
begin
  FO.Expect('DfmObjectsOfForm');
end;

procedure TDLT2fFileFacts149Test.DfmSymbolIdJoinsByName;
begin
  FO.Expect('DfmSymbolIdJoinsByName');
end;

procedure TDLT2fFileFacts149Test.InheritedBlocks;
begin
  FO.Expect('InheritedBlocks');
end;

procedure TDLT2fFileFacts149Test.PpRegionsOfFfRegions;
begin
  FO.Expect('PpRegionsOfFfRegions');
end;

procedure TDLT2fFileFacts149Test.ControlProjectIndexed;
begin
  FO.Expect('ControlProjectIndexed');
end;

procedure TDLT2fFileFacts149Test.ControlFileIncludesEmpty;
begin
  FO.Expect('ControlFileIncludesEmpty');
end;

procedure TDLT2fFileFacts149Test.ControlDfmObjectsEmpty;
begin
  FO.Expect('ControlDfmObjectsEmpty');
end;

procedure TDLT2fFileFacts149Test.ControlPpRegionsEmpty;
begin
  FO.Expect('ControlPpRegionsEmpty');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fFileFacts149Test);

end.
