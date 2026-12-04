unit DLT.T2e2.FactsInitSection;

/// <summary>Refs inside initialization / finalization sections have an enclosing symbol (no NULL inside a section, also after an incremental re-emit), a dotted receiver binds there, call-path from <Unit>.initialization works, a routine called only from a section is not dead while a never-called one still is.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (14 Checks -> 14 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_facts_init_section.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fFactsInitSectionTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The fixture indexes.</summary>
    [Test] procedure FixtureIndexes;
    /// <summary>F2: 0 NULL enclosing refs inside a section range.</summary>
    [Test] procedure NoNullEnclosingInSections;
    /// <summary>Initialization owns its refs (at least 5).</summary>
    [Test] procedure InitializationOwnsRefs;
    /// <summary>Finalization owns its refs (at least 1).</summary>
    [Test] procedure FinalizationOwnsRefs;
    /// <summary>A ref outside every section stays NULL.</summary>
    [Test] procedure RefOutsideSectionStaysNull;
    /// <summary>A dotted receiver in a section binds (GThing.Ping).</summary>
    [Test] procedure DottedReceiverBinds;
    /// <summary>call-path from <Unit>.initialization finds a direct callee.</summary>
    [Test] procedure CallPathDirectCallee;
    /// <summary>call-path from <Unit>.initialization reaches TThing.Ping.</summary>
    [Test] procedure CallPathReachesPing;
    /// <summary>Finalization has no such path (exit 1).</summary>
    [Test] procedure FinalizationHasNoSuchPath;
    /// <summary>A routine nothing calls is still reported dead.</summary>
    [Test] procedure NeverCalledStillDead;
    /// <summary>A routine called only from a section is not dead.</summary>
    [Test] procedure SectionOnlyCalleeNotDead;
    /// <summary>The edited fixture reindexes.</summary>
    [Test] procedure EditedFixtureReindexes;
    /// <summary>F2: 0 NULL after an incremental re-emit.</summary>
    [Test] procedure NoNullAfterIncrementalReemit;
    /// <summary>The re-emitted section still owns the same number of refs.</summary>
    [Test] procedure ReemittedSectionKeepsRefs;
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
  DLT.WorkDir;

function Scalar(const pDb, pSql: string): Integer;
begin
  var Q: TDLSqlResult:= TT2e.Sql(pDb, pSql);
  Result:= -1;
  if Q.RowCount > 0 then
    Result:= StrToIntDef(Q.Rows[0][0], -1);
end;

procedure TDLT2fFactsInitSectionTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('factsinit');
  var Src: string:= TPath.Combine(FWork, 'src');
  var Pas: string:= TPath.Combine(Src, 'InitFx.pas');
  var Db: string:= TPath.Combine(FWork, 'facts.sqlite');
  var UnitText: string:= '''
    unit InitFx;
    interface
    type
      TThing = class
      public
        procedure Ping;
      end;
    var
      GThing: TThing;
    procedure Boot;
    procedure NeverCalled;
    procedure OnlyFromSection;
    function MakeThing: TThing;
    implementation
    procedure TThing.Ping;
    begin
    end;
    function MakeThing: TThing;
    begin
      Result:= TThing.Create;
    end;
    procedure Boot;
    begin
      GThing.Ping;
    end;
    procedure NeverCalled;
    begin
    end;
    procedure OnlyFromSection;
    begin
    end;
    initialization
      GThing:= MakeThing;
      Boot;
      OnlyFromSection;
      GThing.Ping;
    finalization
      GThing.Free;
    end.
    ''';
  TT2e.Put(Pas, UnitText);
  FO.Rec('FixtureIndexes', TT2e.Idx(Src, Db).ExitCode = 0, 'index exit code not 0');
  var Sections: string:= '(SELECT id, file_id, start_line, end_line FROM symbols WHERE kind IN (''initialization'',''finalization''))';
  var NullIn: string:= 'SELECT COUNT(*) FROM refs r JOIN ' + Sections + ' s ON s.file_id = r.file_id AND r.start_line BETWEEN s.start_line AND s.end_line WHERE r.enclosing_symbol_id IS NULL';
  FO.Rec('NoNullEnclosingInSections', Scalar(Db, NullIn) = 0, 'null refs in sections=' + IntToStr(Scalar(Db, NullIn)));
  var OwnInit: string:= 'SELECT COUNT(*) FROM refs r JOIN symbols s ON s.id = r.enclosing_symbol_id WHERE s.qualified_name = ''InitFx.initialization''';
  var InitCount: Integer:= Scalar(Db, OwnInit);
  FO.Rec('InitializationOwnsRefs', InitCount >= 5, 'count=' + IntToStr(InitCount));  // dl:ok magic-literal@cedd -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  var FinCount: Integer:= Scalar(Db, 'SELECT COUNT(*) FROM refs r JOIN symbols s ON s.id = r.enclosing_symbol_id WHERE s.qualified_name = ''InitFx.finalization''');
  FO.Rec('FinalizationOwnsRefs', FinCount >= 1, 'count=' + IntToStr(FinCount));
  var Outside: Integer:= Scalar(Db, 'SELECT COUNT(*) FROM refs r WHERE r.enclosing_symbol_id IS NULL AND NOT EXISTS (SELECT 1 FROM ' + Sections + ' s WHERE s.file_id = r.file_id AND r.start_line BETWEEN s.start_line AND s.end_line)');
  FO.Rec('RefOutsideSectionStaysNull', Outside >= 1, 'count=' + IntToStr(Outside));
  var Dotted: Integer:= Scalar(Db, 'SELECT COUNT(*) FROM refs r JOIN symbols s ON s.id = r.enclosing_symbol_id WHERE s.qualified_name = ''InitFx.initialization'' AND r.kind = ''call'' AND r.name_text = ''Ping'' AND r.symbol_id IS NOT NULL');
  FO.Rec('DottedReceiverBinds', Dotted = 1, 'count=' + IntToStr(Dotted));
  var Direct: TDLRunResult:= TT2e.Eng(['call-path', '--from', 'InitFx.initialization', '--to', 'OnlyFromSection', '--json', '--db', Db]);
  FO.Rec('CallPathDirectCallee', (Direct.ExitCode = 0) and Direct.Both.Contains('OnlyFromSection'), 'exit=' + IntToStr(Direct.ExitCode));
  var Hops: TDLRunResult:= TT2e.Eng(['call-path', '--from', 'InitFx.initialization', '--to', 'TThing.Ping', '--json', '--db', Db]);
  FO.Rec('CallPathReachesPing', (Hops.ExitCode = 0) and Hops.Both.Contains('Ping'), 'exit=' + IntToStr(Hops.ExitCode));
  var Fin: TDLRunResult:= TT2e.Eng(['call-path', '--from', 'InitFx.finalization', '--to', 'OnlyFromSection', '--json', '--db', Db]);
  FO.Rec('FinalizationHasNoSuchPath', Fin.ExitCode = 1, 'exit=' + IntToStr(Fin.ExitCode));
  var Dead: string:= TT2e.Eng(['find-deadcode', '--db', Db]).Both;
  FO.Rec('NeverCalledStillDead', Dead.Contains('NeverCalled'), 'NeverCalled not reported dead');
  FO.Rec('SectionOnlyCalleeNotDead', not Dead.Contains('OnlyFromSection'), 'OnlyFromSection reported dead');
  TT2e.Put(Pas, UnitText.Replace('procedure NeverCalled;' + #13#10 + 'begin', 'procedure NeverCalled;' + #13#10 + #13#10 + 'begin').Replace('procedure NeverCalled;' + #10 + 'begin', 'procedure NeverCalled;' + #10 + #10 + 'begin'));
  FO.Rec('EditedFixtureReindexes', TT2e.Idx(Src, Db).ExitCode = 0, 'reindex exit code not 0');
  FO.Rec('NoNullAfterIncrementalReemit', Scalar(Db, NullIn) = 0, 'null refs in sections=' + IntToStr(Scalar(Db, NullIn)));
  var Again: Integer:= Scalar(Db, OwnInit);
  FO.Rec('ReemittedSectionKeepsRefs', Again = InitCount, 'count=' + IntToStr(Again) + ' before=' + IntToStr(InitCount));
end;

procedure TDLT2fFactsInitSectionTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fFactsInitSectionTest.FixtureIndexes;
begin
  FO.Expect('FixtureIndexes');
end;

procedure TDLT2fFactsInitSectionTest.NoNullEnclosingInSections;
begin
  FO.Expect('NoNullEnclosingInSections');
end;

procedure TDLT2fFactsInitSectionTest.InitializationOwnsRefs;
begin
  FO.Expect('InitializationOwnsRefs');
end;

procedure TDLT2fFactsInitSectionTest.FinalizationOwnsRefs;
begin
  FO.Expect('FinalizationOwnsRefs');
end;

procedure TDLT2fFactsInitSectionTest.RefOutsideSectionStaysNull;
begin
  FO.Expect('RefOutsideSectionStaysNull');
end;

procedure TDLT2fFactsInitSectionTest.DottedReceiverBinds;
begin
  FO.Expect('DottedReceiverBinds');
end;

procedure TDLT2fFactsInitSectionTest.CallPathDirectCallee;
begin
  FO.Expect('CallPathDirectCallee');
end;

procedure TDLT2fFactsInitSectionTest.CallPathReachesPing;
begin
  FO.Expect('CallPathReachesPing');
end;

procedure TDLT2fFactsInitSectionTest.FinalizationHasNoSuchPath;
begin
  FO.Expect('FinalizationHasNoSuchPath');
end;

procedure TDLT2fFactsInitSectionTest.NeverCalledStillDead;
begin
  FO.Expect('NeverCalledStillDead');
end;

procedure TDLT2fFactsInitSectionTest.SectionOnlyCalleeNotDead;
begin
  FO.Expect('SectionOnlyCalleeNotDead');
end;

procedure TDLT2fFactsInitSectionTest.EditedFixtureReindexes;
begin
  FO.Expect('EditedFixtureReindexes');
end;

procedure TDLT2fFactsInitSectionTest.NoNullAfterIncrementalReemit;
begin
  FO.Expect('NoNullAfterIncrementalReemit');
end;

procedure TDLT2fFactsInitSectionTest.ReemittedSectionKeepsRefs;
begin
  FO.Expect('ReemittedSectionKeepsRefs');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fFactsInitSectionTest);

end.
