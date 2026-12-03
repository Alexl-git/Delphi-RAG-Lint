unit DLT.T2a1.AliasRhsRefs;

/// <summary>The right-hand side of a type alias (`TTokList = TList&lt;TTok&gt;`, plain and strong aliases) emits
/// type_use refs exactly once; the alias NAME gets none; the alias symbols are still emitted.</summary>
/// <remarks>Twin of tests\autotest\run_alias_rhs_refs.ps1 (9 checks -> 9 tests, same expectations, index with
/// --library-db none). Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_alias_rhs_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a1')]
  TDLT2a1AliasRhsRefsTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexExit: Integer;
    function TypeUses(pLine: Integer; const pName: string): Integer;
  public
    /// <summary>Writes the fixture and indexes it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>control: field emits type_use TList.</summary>
    [Test] procedure ControlFieldEmitsTList;
    /// <summary>control: field emits type_use TTok.</summary>
    [Test] procedure ControlFieldEmitsTTok;
    /// <summary>alias rhs emits type_use TList exactly once.</summary>
    [Test] procedure GenericAliasEmitsTListOnce;
    /// <summary>alias rhs emits type_use TTok exactly once.</summary>
    [Test] procedure GenericAliasEmitsTTokOnce;
    /// <summary>alias NAME gets no type_use.</summary>
    [Test] procedure AliasNameGetsNoTypeUse;
    /// <summary>plain alias emits type_use TBase exactly once.</summary>
    [Test] procedure PlainAliasEmitsTBaseOnce;
    /// <summary>strong alias emits type_use TBase2 exactly once.</summary>
    [Test] procedure StrongAliasEmitsTBase2Once;
    /// <summary>the three alias symbols are still emitted.</summary>
    [Test] procedure AliasSymbolsStillEmitted;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a1,
  DLT.FX;

const
  FIXTURE = '''
unit ua;

interface

uses
  System.Generics.Collections;

type
  TTok = record
    Kind: Integer;
  end;
  TBase = class
  end;
  TBase2 = class
  end;
  TTokList = TList<TTok>;
  TAliased = TBase;
  TStrong = type TBase2;
  THolder = class
    FList: TList<TTok>;
  end;

implementation

end.
''';

function TDLT2a1AliasRhsRefsTest.TypeUses(pLine: Integer; const pName: string): Integer;
begin
  Result:= TFX.Sql(FDb, FWork, 'select name_text from refs where kind=''type_use'' and start_line=' + IntToStr(pLine) +
    ' and name_text=''' + pName + '''').RowCount;
end;

procedure TDLT2a1AliasRhsRefsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a1aliasrhs');
  var Src: string:= TPath.Combine(FWork, 'fixture');
  TDirectory.CreateDirectory(Src);
  TT2a1.Put(TPath.Combine(Src, 'ua.pas'), FIXTURE);
  FDb:= TPath.Combine(FWork, 'alias.sqlite');
  FIndexExit:= TDLEngine.Run(['index', Src, '--db', FDb, '--library-db', 'none'], FWork).ExitCode;
end;

procedure TDLT2a1AliasRhsRefsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1AliasRhsRefsTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exits 0');
end;

procedure TDLT2a1AliasRhsRefsTest.ControlFieldEmitsTList;
begin
  Assert.AreEqual(1, TypeUses(20, 'TList'), 'control: field emits type_use TList');
end;

procedure TDLT2a1AliasRhsRefsTest.ControlFieldEmitsTTok;
begin
  Assert.AreEqual(1, TypeUses(20, 'TTok'), 'control: field emits type_use TTok');
end;

procedure TDLT2a1AliasRhsRefsTest.GenericAliasEmitsTListOnce;
begin
  Assert.AreEqual(1, TypeUses(16, 'TList'), 'alias rhs emits type_use TList exactly once');
end;

procedure TDLT2a1AliasRhsRefsTest.GenericAliasEmitsTTokOnce;
begin
  Assert.AreEqual(1, TypeUses(16, 'TTok'), 'alias rhs emits type_use TTok exactly once');
end;

procedure TDLT2a1AliasRhsRefsTest.AliasNameGetsNoTypeUse;
begin
  Assert.AreEqual(0, TypeUses(16, 'TTokList'), 'alias NAME gets no type_use');
end;

procedure TDLT2a1AliasRhsRefsTest.PlainAliasEmitsTBaseOnce;
begin
  Assert.AreEqual(1, TypeUses(17, 'TBase'), 'plain alias emits type_use TBase exactly once');  // dl:ok large-magic-number@f3f9 -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
end;

procedure TDLT2a1AliasRhsRefsTest.StrongAliasEmitsTBase2Once;
begin
  Assert.AreEqual(1, TypeUses(18, 'TBase2'), 'strong alias emits type_use TBase2 exactly once');  // dl:ok large-magic-number@8710 -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
end;

procedure TDLT2a1AliasRhsRefsTest.AliasSymbolsStillEmitted;
begin
  Assert.AreEqual(3, TFX.Sql(FDb, FWork, 'select kind from symbols where name in (''TTokList'',''TAliased'',''TStrong'')').RowCount,
    'the three alias symbols are still emitted');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1AliasRhsRefsTest);

end.
