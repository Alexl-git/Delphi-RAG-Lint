unit DLT.T2e2.FactsRefTypes;

/// <summary>ref_types carries the static type of refs with the right via (decl, member, result, ctor, inline, cast), NULL ids for library types, no row for a procedure, typeat prints / serialises it, an edit or a removed type re-types the rows without orphans, a library store gives a ctor row by name, and the circular demo project fills the table.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (33 Checks -> 33 tests; the DROP TABLE arm runs through the FireDAC scratch-DB writer TH2.Exec of DLT.T4fs16.H2Common, the --resolve-only arm through the engine). A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_facts_ref_types.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@ea23 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2e2')]
  TDLT2fFactsRefTypesTest = class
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
    /// <summary>F1: ref_types has rows.</summary>
    [Test] procedure RefTypesHasRows;
    /// <summary>via decl: a library-typed local has a NULL id.</summary>
    [Test] procedure ViaDeclLibraryNullId;
    /// <summary>via decl: a project-typed param has an id.</summary>
    [Test] procedure ViaDeclProjectParam;
    /// <summary>via member: a field.</summary>
    [Test] procedure ViaMemberField;
    /// <summary>via member: a property.</summary>
    [Test] procedure ViaMemberProperty;
    /// <summary>via result: a method return type.</summary>
    [Test] procedure ViaResultMethod;
    /// <summary>via result: the implicit Result.</summary>
    [Test] procedure ViaResultImplicit;
    /// <summary>via ctor: the receiver, not the inherited ctor owner.</summary>
    [Test] procedure ViaCtorReceiver;
    /// <summary>Control: no library store, so a library Create has no row.</summary>
    [Test] procedure ControlLibraryCreateNoRow;
    /// <summary>via inline: an inline var the resolver typed.</summary>
    [Test] procedure ViaInline;
    /// <summary>via cast: a hard cast.</summary>
    [Test] procedure ViaCast;
    /// <summary>via decl: an enum value is its enum.</summary>
    [Test] procedure ViaDeclEnum;
    /// <summary>via decl: a type from another unit.</summary>
    [Test] procedure ViaDeclOtherUnit;
    /// <summary>A procedure has no static type, no row.</summary>
    [Test] procedure ProcedureHasNoRow;
    /// <summary>Every via is in the documented set.</summary>
    [Test] procedure ViaInDocumentedSet;
    /// <summary>No row has an empty type_qname.</summary>
    [Test] procedure NoEmptyTypeQname;
    /// <summary>typeat prints the stored static type.</summary>
    [Test] procedure TypeatPrintsStaticType;
    /// <summary>typeat --format json carries it.</summary>
    [Test] procedure TypeatJsonCarriesIt;
    /// <summary>typeat --format json keeps its old fields.</summary>
    [Test] procedure TypeatJsonKeepsOldFields;
    /// <summary>Control: the table is dropped.</summary>
    [Test] procedure ControlTableDropped;
    /// <summary>Without the table typeat is the old path, no static type line.</summary>
    [Test] procedure NoTableOldPath;
    /// <summary>--resolve-only runs.</summary>
    [Test] procedure ResolveOnlyRuns;
    /// <summary>--resolve-only recreates and refills the table.</summary>
    [Test] procedure ResolveOnlyRefills;
    /// <summary>The incremental reindex runs.</summary>
    [Test] procedure IncrementalReindexRuns;
    /// <summary>An edited declaration re-types its refs.</summary>
    [Test] procedure EditedDeclarationRetypes;
    /// <summary>A removed type leaves no id in the row.</summary>
    [Test] procedure RemovedTypeLeavesNoId;
    /// <summary>No row outlives its ref.</summary>
    [Test] procedure NoOrphanRows;
    /// <summary>No row names a dead symbol.</summary>
    [Test] procedure NoDanglingSymbolIds;
    /// <summary>An app with a library store indexes.</summary>
    [Test] procedure AppWithLibraryStoreIndexes;
    /// <summary>via ctor: a library class by name, NULL id.</summary>
    [Test] procedure ViaCtorLibraryByName;
    /// <summary>circular-demo indexes.</summary>
    [Test] procedure CircularDemoIndexes;
    /// <summary>circular-demo: ref_types has rows.</summary>
    [Test] procedure CircularDemoHasRows;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T4fs16.H2Common,
  System.JSON;

function Scalar(const pDb, pSql: string): Integer;
begin
  var Q: TDLSqlResult:= TT2e.Sql(pDb, pSql);
  Result:= -1;
  if Q.RowCount > 0 then
    Result:= StrToIntDef(Q.Rows[0][0], -1);
end;

function Fact(const pDb, pName, pKind: string; pLine: Integer): string;
begin
  var Q: TDLSqlResult:= TT2e.Sql(pDb, 'SELECT t.type_qname, t.via, t.type_symbol_id IS NOT NULL FROM refs r JOIN ref_types t ON t.ref_id = r.id ' +
    'WHERE r.name_text = ''' + pName + ''' AND r.kind = ''' + pKind + ''' AND r.start_line = ' + IntToStr(pLine));
  Result:= '';
  if Q.RowCount > 0 then
    Result:= Q.Rows[0][0] + '|' + Q.Rows[0][1] + '|' + Q.Rows[0][2];
end;

function LineOf(const pLines: TArray<string>; const pText: string): Integer;
begin
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pText) then
      Exit(I + 1);
  Result:= -1;
end;

procedure TDLT2fFactsRefTypesTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('reftypes');
  var Src: string:= TPath.Combine(FWork, 'src');
  var Pas: string:= TPath.Combine(Src, 'TypeFx.pas');
  var PasB: string:= TPath.Combine(Src, 'TypeFxB.pas');
  var Db: string:= TPath.Combine(FWork, 'facts.sqlite');
  var UnitB: string:= '''
    unit TypeFxB;
    interface
    type
      TOther = class
      end;
    implementation
    end.
    ''';
  var UnitText: string:= '''
    unit TypeFx;
    interface
    uses
      System.Classes, TypeFxB;
    type
      TColor = (clRed, clBlue);
      TBase = class
      public
        constructor Create;
      end;
      TThing = class(TBase)
      public
        FName: string;
        procedure Ping;
        function Clone: TThing;
        property Name: string read FName;
      end;
    var
      GOther: TOther;
    implementation
    constructor TBase.Create;
    begin
    end;
    procedure TThing.Ping;
    begin
      FName:= Name;
    end;
    function TThing.Clone: TThing;
    begin
      Result:= TThing.Create;
    end;
    procedure Use(AArg: TThing);
    var
      Lib: TStringList;
      Own: TThing;
      C: TColor;
    begin
      Lib:= TStringList.Create;
      Own:= AArg.Clone;
      var Fresh:= TThing.Create;
      Own.Ping;
      C:= clBlue;
      TThing(Lib).Ping;
      Fresh.Ping;
      GOther.Free;
    end;
    end.
    ''';
  var Lines: TArray<string>:= UnitText.Split([#10]);
  TT2e.Put(Pas, UnitText);
  TT2e.Put(PasB, UnitB);
  FO.Rec('FixtureIndexes', TT2e.Idx(Src, Db).ExitCode = 0, 'index exit code not 0');
  var Count: Integer:= Scalar(Db, 'SELECT COUNT(*) FROM ref_types');
  FO.Rec('RefTypesHasRows', Count > 0, 'count=' + IntToStr(Count));
  var LLib: Integer:= LineOf(Lines, 'Lib:= TStringList.Create');
  var LOwn: Integer:= LineOf(Lines, 'Own:= AArg.Clone');
  var LCol: Integer:= LineOf(Lines, 'C:= clBlue');
  var LCast: Integer:= LineOf(Lines, 'TThing(Lib).Ping');
  var LFreshUse: Integer:= LineOf(Lines, 'Fresh.Ping');
  var LResult: Integer:= LineOf(Lines, 'Result:= TThing.Create');
  var LMem: Integer:= LineOf(Lines, 'FName:= Name');
  var LGOther: Integer:= LineOf(Lines, 'GOther.Free');
  FO.Rec('ViaDeclLibraryNullId', Fact(Db, 'Lib', 'write', LLib) = 'TStringList|decl|0', Fact(Db, 'Lib', 'write', LLib));
  FO.Rec('ViaDeclProjectParam', Fact(Db, 'AArg', 'read', LOwn) = 'TypeFx.TThing|decl|1', Fact(Db, 'AArg', 'read', LOwn));
  FO.Rec('ViaMemberField', Fact(Db, 'FName', 'write', LMem) = 'string|member|0', Fact(Db, 'FName', 'write', LMem));
  FO.Rec('ViaMemberProperty', Fact(Db, 'Name', 'read', LMem) = 'string|member|0', Fact(Db, 'Name', 'read', LMem));
  FO.Rec('ViaResultMethod', Fact(Db, 'Clone', 'member-access', LOwn) = 'TypeFx.TThing|result|1', Fact(Db, 'Clone', 'member-access', LOwn));
  FO.Rec('ViaResultImplicit', Fact(Db, 'Result', 'write', LResult) = 'TypeFx.TThing|result|1', Fact(Db, 'Result', 'write', LResult));
  FO.Rec('ViaCtorReceiver', Fact(Db, 'Create', 'member-access', LResult) = 'TypeFx.TThing|ctor|1', Fact(Db, 'Create', 'member-access', LResult));
  FO.Rec('ControlLibraryCreateNoRow', Fact(Db, 'Create', 'member-access', LLib) = '', Fact(Db, 'Create', 'member-access', LLib));
  FO.Rec('ViaInline', Fact(Db, 'Fresh', 'read', LFreshUse) = 'TypeFx.TThing|inline|1', Fact(Db, 'Fresh', 'read', LFreshUse));
  FO.Rec('ViaCast', Fact(Db, 'TThing', 'call', LCast) = 'TypeFx.TThing|cast|1', Fact(Db, 'TThing', 'call', LCast));
  FO.Rec('ViaDeclEnum', Fact(Db, 'clBlue', 'read', LCol) = 'TypeFx.TColor|decl|1', Fact(Db, 'clBlue', 'read', LCol));
  FO.Rec('ViaDeclOtherUnit', Fact(Db, 'GOther', 'read', LGOther) = 'TypeFxB.TOther|decl|1', Fact(Db, 'GOther', 'read', LGOther));
  FO.Rec('ProcedureHasNoRow', Fact(Db, 'Ping', 'call', LFreshUse) = '', Fact(Db, 'Ping', 'call', LFreshUse));
  var Via: Integer:= Scalar(Db, 'SELECT COUNT(*) FROM ref_types WHERE via NOT IN (''decl'',''result'',''member'',''cast'',''ctor'',''literal'',''inline'')');
  FO.Rec('ViaInDocumentedSet', Via = 0, 'bad=' + IntToStr(Via));
  var Empty: Integer:= Scalar(Db, 'SELECT COUNT(*) FROM ref_types WHERE type_qname = ''''');
  FO.Rec('NoEmptyTypeQname', Empty = 0, 'empty=' + IntToStr(Empty));
  var Col: Integer:= Lines[LResult - 1].IndexOf('Create') + 1;
  var Pos: string:= Pas + ':' + IntToStr(LResult) + ':' + IntToStr(Col);
  var T: string:= TT2e.Eng(['typeat', Pos, '--db', Db]).Both;
  FO.Rec('TypeatPrintsStaticType', TRegEx.IsMatch(T, 'StaticType:\s+TypeFx\.TThing \(via ctor\)'), T.Trim);
  var JText: string:= TT2e.Eng(['typeat', Pos, '--format', 'json', '--db', Db]).StdOut;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(JText.Substring(JText.IndexOf('{')));
  try
    var St, Sv, Rs: string;
    if J is TJSONObject then
      begin
        TJSONObject(J).TryGetValue<string>('static_type', St);
        TJSONObject(J).TryGetValue<string>('static_type_via', Sv);
        TJSONObject(J).TryGetValue<string>('resolved', Rs);
      end;
    FO.Rec('TypeatJsonCarriesIt', (St = 'TypeFx.TThing') and (Sv = 'ctor'), St + ' ' + Sv);
    FO.Rec('TypeatJsonKeepsOldFields', Rs = 'TypeFx.TBase.Create', 'resolved=' + Rs);
  finally
    J.Free;
  end;
  // Control: without the table typeat is what it was; a resolve-only run restores it.
  FO.Rec('ControlTableDropped', TH2.Exec(Db, 'DROP TABLE ref_types') >= 0, 'DROP TABLE ref_types failed');
  var T2: string:= TT2e.Eng(['typeat', Pos, '--db', Db]).Both;
  FO.Rec('NoTableOldPath', (not TRegEx.IsMatch(T2, 'StaticType')) and TRegEx.IsMatch(T2, 'TBase\.Create'), T2.Trim);
  FO.Rec('ResolveOnlyRuns', TT2e.Eng(['index', Src, '--db', Db, '--resolve-only']).ExitCode = 0, 'resolve-only exit code not 0');
  var Back: Integer:= Scalar(Db, 'SELECT COUNT(*) FROM ref_types');
  FO.Rec('ResolveOnlyRefills', Back = Count, 'count=' + IntToStr(Back) + ' of ' + IntToStr(Count));
  TT2e.Put(Pas, UnitText.Replace('Lib: TStringList;', 'Lib: TStrings;  '));
  TT2e.Put(PasB, UnitB.Replace('TOther = class', 'TOtherGone = class'));
  FO.Rec('IncrementalReindexRuns', TT2e.Idx(Src, Db).ExitCode = 0, 'reindex exit code not 0');
  FO.Rec('EditedDeclarationRetypes', Fact(Db, 'Lib', 'write', LLib) = 'TStrings|decl|0', Fact(Db, 'Lib', 'write', LLib));
  FO.Rec('RemovedTypeLeavesNoId', Fact(Db, 'GOther', 'read', LGOther) = 'TOther|decl|0', Fact(Db, 'GOther', 'read', LGOther));
  FO.Rec('NoOrphanRows', Scalar(Db, 'SELECT COUNT(*) FROM ref_types WHERE ref_id NOT IN (SELECT id FROM refs)') = 0, 'orphan rows');
  FO.Rec('NoDanglingSymbolIds', Scalar(Db, 'SELECT COUNT(*) FROM ref_types WHERE type_symbol_id IS NOT NULL AND type_symbol_id NOT IN (SELECT id FROM symbols)') = 0, 'dangling symbol ids');
  var LibDir: string:= TPath.Combine(FWork, 'lib');
  var AppDir: string:= TPath.Combine(FWork, 'app');
  TT2e.Put(TPath.Combine(LibDir, 'LibFx.pas'), '''
    unit LibFx;

    interface

    type
      TLibList = class
      public
        constructor Create;
      end;

    implementation

    constructor TLibList.Create;
    begin
    end;

    end.
    ''');
  TT2e.Put(TPath.Combine(AppDir, 'AppFx.pas'), '''
    unit AppFx;

    interface

    uses
      LibFx;

    procedure Go;

    implementation

    procedure Go;
    var
      L: TLibList;
    begin
      L:= TLibList.Create;
    end;

    end.
    ''');
  var LibDb: string:= TPath.Combine(FWork, 'lib.sqlite');
  var AppDb: string:= TPath.Combine(FWork, 'app.sqlite');
  TT2e.Eng(['index', LibDir, '--db', LibDb]);
  FO.Rec('AppWithLibraryStoreIndexes', TT2e.Eng(['index', AppDir, '--db', AppDb, '--library-db', LibDb]).ExitCode = 0, 'app index exit code not 0');
  FO.Rec('ViaCtorLibraryByName', Fact(AppDb, 'Create', 'member-access', 16) = 'TLibList|ctor|0', Fact(AppDb, 'Create', 'member-access', 16));
  var DemoDb: string:= TPath.Combine(FWork, 'demo.sqlite');
  FO.Rec('CircularDemoIndexes', TT2e.Eng(['index', '--project', TDLPaths.Repo('circular-demo\CircularDemo.dproj'), '--db', DemoDb]).ExitCode = 0, 'demo index exit code not 0');
  FO.Rec('CircularDemoHasRows', Scalar(DemoDb, 'SELECT COUNT(*) FROM ref_types') > 0, 'no ref_types rows in the demo DB');
end;

procedure TDLT2fFactsRefTypesTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fFactsRefTypesTest.FixtureIndexes;
begin
  FO.Expect('FixtureIndexes');
end;

procedure TDLT2fFactsRefTypesTest.RefTypesHasRows;
begin
  FO.Expect('RefTypesHasRows');
end;

procedure TDLT2fFactsRefTypesTest.ViaDeclLibraryNullId;
begin
  FO.Expect('ViaDeclLibraryNullId');
end;

procedure TDLT2fFactsRefTypesTest.ViaDeclProjectParam;
begin
  FO.Expect('ViaDeclProjectParam');
end;

procedure TDLT2fFactsRefTypesTest.ViaMemberField;
begin
  FO.Expect('ViaMemberField');
end;

procedure TDLT2fFactsRefTypesTest.ViaMemberProperty;
begin
  FO.Expect('ViaMemberProperty');
end;

procedure TDLT2fFactsRefTypesTest.ViaResultMethod;
begin
  FO.Expect('ViaResultMethod');
end;

procedure TDLT2fFactsRefTypesTest.ViaResultImplicit;
begin
  FO.Expect('ViaResultImplicit');
end;

procedure TDLT2fFactsRefTypesTest.ViaCtorReceiver;
begin
  FO.Expect('ViaCtorReceiver');
end;

procedure TDLT2fFactsRefTypesTest.ControlLibraryCreateNoRow;
begin
  FO.Expect('ControlLibraryCreateNoRow');
end;

procedure TDLT2fFactsRefTypesTest.ViaInline;
begin
  FO.Expect('ViaInline');
end;

procedure TDLT2fFactsRefTypesTest.ViaCast;
begin
  FO.Expect('ViaCast');
end;

procedure TDLT2fFactsRefTypesTest.ViaDeclEnum;
begin
  FO.Expect('ViaDeclEnum');
end;

procedure TDLT2fFactsRefTypesTest.ViaDeclOtherUnit;
begin
  FO.Expect('ViaDeclOtherUnit');
end;

procedure TDLT2fFactsRefTypesTest.ProcedureHasNoRow;
begin
  FO.Expect('ProcedureHasNoRow');
end;

procedure TDLT2fFactsRefTypesTest.ViaInDocumentedSet;
begin
  FO.Expect('ViaInDocumentedSet');
end;

procedure TDLT2fFactsRefTypesTest.NoEmptyTypeQname;
begin
  FO.Expect('NoEmptyTypeQname');
end;

procedure TDLT2fFactsRefTypesTest.TypeatPrintsStaticType;
begin
  FO.Expect('TypeatPrintsStaticType');
end;

procedure TDLT2fFactsRefTypesTest.TypeatJsonCarriesIt;
begin
  FO.Expect('TypeatJsonCarriesIt');
end;

procedure TDLT2fFactsRefTypesTest.TypeatJsonKeepsOldFields;
begin
  FO.Expect('TypeatJsonKeepsOldFields');
end;

procedure TDLT2fFactsRefTypesTest.ControlTableDropped;
begin
  FO.Expect('ControlTableDropped');
end;

procedure TDLT2fFactsRefTypesTest.NoTableOldPath;
begin
  FO.Expect('NoTableOldPath');
end;

procedure TDLT2fFactsRefTypesTest.ResolveOnlyRuns;
begin
  FO.Expect('ResolveOnlyRuns');
end;

procedure TDLT2fFactsRefTypesTest.ResolveOnlyRefills;
begin
  FO.Expect('ResolveOnlyRefills');
end;

procedure TDLT2fFactsRefTypesTest.IncrementalReindexRuns;
begin
  FO.Expect('IncrementalReindexRuns');
end;

procedure TDLT2fFactsRefTypesTest.EditedDeclarationRetypes;
begin
  FO.Expect('EditedDeclarationRetypes');
end;

procedure TDLT2fFactsRefTypesTest.RemovedTypeLeavesNoId;
begin
  FO.Expect('RemovedTypeLeavesNoId');
end;

procedure TDLT2fFactsRefTypesTest.NoOrphanRows;
begin
  FO.Expect('NoOrphanRows');
end;

procedure TDLT2fFactsRefTypesTest.NoDanglingSymbolIds;
begin
  FO.Expect('NoDanglingSymbolIds');
end;

procedure TDLT2fFactsRefTypesTest.AppWithLibraryStoreIndexes;
begin
  FO.Expect('AppWithLibraryStoreIndexes');
end;

procedure TDLT2fFactsRefTypesTest.ViaCtorLibraryByName;
begin
  FO.Expect('ViaCtorLibraryByName');
end;

procedure TDLT2fFactsRefTypesTest.CircularDemoIndexes;
begin
  FO.Expect('CircularDemoIndexes');
end;

procedure TDLT2fFactsRefTypesTest.CircularDemoHasRows;
begin
  FO.Expect('CircularDemoHasRows');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fFactsRefTypesTest);

end.
