unit DLT.V169parambyname.NameRef;

/// <summary>1.69 EXT-PARAMBYNAME (INBOX-query-text-multiline-sqladd part 2): a parameter or field named
/// through a constant -- `Q.ParamByName(FLD_STATUS)` -- is found by `query --text` on the constant's VALUE.</summary>
/// <remarks>Indexes tests\fixtures\v169\param_byname (folder mode). uPbnNames declares FLD_STATUS =
/// 'PBN_STATUS_FLAG' and FLD_UNUSED (named by no call); uPbnWriter.ClearStatus names params / fields through
/// FLD_STATUS (line 16, and qualified on line 20 through FindParam), a routine-local const LOCAL_COL (line 17,
/// FieldByName), a parameter sDyn (line 18) and a literal (line 19). P1 is the positive control (the const row,
/// found before 1.69); X1 the stored 'name-ref' rows; X2 the cross-unit answer; X3 the local const; X4 what must
/// NOT answer. Category v169parambyname.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The 'name-ref' rows the extractor stores and the const-value expansion of query --text.</summary>
  [TestFixture]
  [Category('v169parambyname')]
  TDLV169ParamByNameTest = class
  strict private
    FDir : string;
    FWork: string;
    FDb  : string;
    function QueryText(const pArgs: array of string): string;
  public
    /// <summary>Copies and indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1: query --text on the value finds the const declaration (control, worked before 1.69).</summary>
    [Test] procedure P1_ConstRowControl;
    /// <summary>X1: one 'name-ref' row per by-name call whose argument is an identifier, text = the bare
    /// identifier (a qualified one by its last segment); a literal argument stores none.</summary>
    [Test] procedure X1_StoredNameRefRows;
    /// <summary>X2: query --text on the value of a const declared in ANOTHER unit lists both call sites, kind
    /// name-ref, text `NAME = value`, owned by the calling routine; --kind name-ref keeps only those.</summary>
    [Test] procedure X2_CrossUnitConstValue;
    /// <summary>X3: a routine-local const is expanded the same way.</summary>
    [Test] procedure X3_LocalConstValue;
    /// <summary>X4: a const no call names expands to nothing, and --kind const switches the expansion off.</summary>
    [Test] procedure X4_NoFalseExpansion;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Core.Interfaces,
  DRagLint.Storage.SQLite,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir,
  DLT.V169store.FwRec3;

const
  FIXTURE = 'tests\fixtures\v169\param_byname';
  WRITER  = 'uPbnWriter.pas:';
  NAMEREF = '[pas/name-ref]';

function TDLV169ParamByNameTest.QueryText(const pArgs: array of string): string;
var
  Args: TArray<string>;
begin
  Args:= ['query'];
  for var A in pArgs do Args:= Args + [A];
  Args:= Args + ['--db', FDb, '--library-db', 'none'];
  Result:= TDLEngine.Run(Args, FDir).Both;
end;

procedure TDLV169ParamByNameTest.SetupFixture;
begin
  FDir := TDLWorkDir.New('v169parambyname');
  FWork:= TPath.Combine(FDir, 'fx');
  FDb  := TPath.Combine(FDir, 'fx.sqlite');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), FWork);
  var R: TDLRunResult:= TDLEngine.Run(['index', FWork, '--db', FDb, '--library-db', 'none'], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'index built no DB: ' + R.Both);
end;

procedure TDLV169ParamByNameTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV169ParamByNameTest.P1_ConstRowControl;
begin
  var Txt: string:= QueryText(['--text', 'PBN_STATUS_FLAG']);
  Assert.Contains(Txt, 'uPbnNames.pas:6:', 'P1: the const declaration answers: ' + Txt);
  Assert.Contains(Txt, '[pas/const]', 'P1: as a const row: ' + Txt);
end;

procedure TDLV169ParamByNameTest.X1_StoredNameRefRows;
begin
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(FDb, True);
  Assert.AreEqual('FLD_STATUS@16:18,LOCAL_COL@17:19,sDyn@18:18,FLD_STATUS@20:26',
    V169Rows(Store, FWork, 'SELECT group_concat(t, '','') FROM (SELECT text || ''@'' || start_line || '':'' || start_col AS t ' +
    'FROM string_literals WHERE kind = ''name-ref'' ORDER BY start_line, start_col)'),
    'X1: identifier arguments of ParamByName / FieldByName / FindParam, the literal one excluded');
end;

procedure TDLV169ParamByNameTest.X2_CrossUnitConstValue;
begin
  var Txt: string:= QueryText(['--text', 'PBN_STATUS_FLAG']);
  Assert.Contains(Txt, WRITER + '16:18', 'X2: ParamByName(FLD_STATUS) answers: ' + Txt);
  Assert.Contains(Txt, WRITER + '20:', 'X2: FindParam(uPbnNames.FLD_STATUS) answers: ' + Txt);
  Assert.Contains(Txt, NAMEREF + '  FLD_STATUS = PBN_STATUS_FLAG', 'X2: kind and text: ' + Txt);
  Assert.Contains(Txt, 'uPbnWriter.ClearStatus', 'X2: owned by the calling routine: ' + Txt);
  Txt:= QueryText(['--text', 'PBN_STATUS_FLAG', '--kind', 'name-ref']);
  Assert.Contains(Txt, WRITER + '16:18', 'X2: --kind name-ref still expands the const: ' + Txt);
  Assert.DoesNotContain(Txt, '[pas/const]', 'X2: --kind name-ref drops the const row it expanded: ' + Txt);
end;

procedure TDLV169ParamByNameTest.X3_LocalConstValue;
begin
  var Txt: string:= QueryText(['--text', 'PBN_LOCAL_COL']);
  Assert.Contains(Txt, WRITER + '17:19', 'X3: FieldByName(LOCAL_COL) answers: ' + Txt);
end;

procedure TDLV169ParamByNameTest.X4_NoFalseExpansion;
begin
  var Txt: string:= QueryText(['--text', 'PBN_NEVER_NAMED']);
  Assert.Contains(Txt, 'uPbnNames.pas:7:', 'X4: control -- the unused const itself answers: ' + Txt);
  Assert.DoesNotContain(Txt, NAMEREF, 'X4: no call names FLD_UNUSED: ' + Txt);
  Txt:= QueryText(['--text', 'PBN_STATUS_FLAG', '--kind', 'const']);
  Assert.Contains(Txt, 'uPbnNames.pas:6:', 'X4: control -- --kind const keeps the const row: ' + Txt);
  Assert.DoesNotContain(Txt, WRITER, 'X4: --kind const has no name-ref expansion: ' + Txt);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ParamByNameTest);

end.
