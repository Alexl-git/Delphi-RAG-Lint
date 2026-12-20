unit DLT.V171lookupcache.Origin;

/// <summary>1.71 lane LOOKUPCACHE: repo read-dfm stores a lookup whose LookupDataSet is a memory table with the dataset home as
/// DESTTABLE and the origin of the cache in DL_DATASET_ORIGINS; repo write-dfm makes the field again; repo check reports an
/// unknown origin as a NOTE.</summary>
/// <remarks>Spec: docs\wiki\repo-lookup-caches.md. Fixture tests\fixtures\fieldrepo\lookupcache171: one memory table per fill
/// pattern. Category v171lookupcache.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.V169ttdfmevents.Common;

type
  /// <summary>Origins of lookup caches, end to end.</summary>
  [TestFixture]
  [Category('v171lookupcache')]
  TDLV171LookupCacheOriginTest = class
  strict private
    FKit: TDLGridEventsKit;
    FDb: string;
    function Scalar(const pSql: string): string;
    function Origin(const pHome: string): string;
    function Read(const pArgs: array of string): TDLRunResult;
  public
    /// <summary>A copy of the fixture, its index and an empty repository.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>O1: every lookup is stored; DESTTABLE is the home of the memory table, longer than 35 characters too; the
    /// lookup on a real table keeps its table name (control).</summary>
    [Test] procedure O1_LookupsStored;
    /// <summary>O2: CopyDataSet from a query: its table and its SQL, the unit and the routine.</summary>
    [Test] procedure O2_CopyDataSet;
    /// <summary>O3: LoadFromDataSet in the data module of the cache.</summary>
    [Test] procedure O3_LoadFromDataSetInModule;
    /// <summary>O4: an Append loop over a query whose SQL is set in code.</summary>
    [Test] procedure O4_AppendLoop;
    /// <summary>O5: LoadFromStream in a routine that asks for `TABLE=UNITS`.</summary>
    [Test] procedure O5_Stream;
    /// <summary>O6: the memory table is an argument of the routine that fills it, the table name is the other one.</summary>
    [Test] procedure O6_FilledByCallee;
    /// <summary>O7: Data := query.Data of a join: both tables.</summary>
    [Test] procedure O7_DataAssign;
    /// <summary>O8: CloneCursor of another cache: the tables of that cache.</summary>
    [Test] procedure O8_SharedCache;
    /// <summary>O9: no fill in the code: recorded as unknown, never guessed.</summary>
    [Test] procedure O9_Unknown;
    /// <summary>O10: without --db every origin is unknown and says why; a later read without --db keeps a stored origin.</summary>
    [Test] procedure O10_NoIndex;
    /// <summary>O11: the second read plans nothing.</summary>
    [Test] procedure O11_Stable;
    /// <summary>O12: repo check has no lookup error; the unknown origin is one NOTE; notes alone exit 0.</summary>
    [Test] procedure O12_Check;
    /// <summary>O13: a home nobody stored is still an error (positive control of O12).</summary>
    [Test] procedure O13_CheckHomeMissing;
    /// <summary>O14: write-dfm makes a deleted lookup field again, on the form and on the module's cache.</summary>
    [Test] procedure O14_WriteDfm;
    /// <summary>O15: a schema 11 repository: the lookup table is blocked and the text names repo migrate.</summary>
    [Test] procedure O15_OldSchema;
    /// <summary>O16: repo gen-lookup-layer and the lookup table list leave the caches out.</summary>
    [Test] procedure O16_CachesAreNoLookupTables;
    /// <summary>O17: the rows go into another memory table that shares the data of the cache (AttachTable).</summary>
    [Test] procedure O17_FilledThroughSharer;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.LookupTables,
  DRagLint.FieldRepo.LookupTier;

const
  HOME_CUSTOMERS = '@frmCache171.memCustomersPreloadedForFastLookup';
  DIRECTION = 'dfm-to-repo';
  LOOKUP_FIELDS: array[0..2] of string = ('CUSTNAME', 'REGNAME', 'STATNAME');
  OLD_SCHEMA = 11;

procedure TDLV171LookupCacheOriginTest.Setup;
const
  INSERT = 'INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "FIELD_TYPE") VALUES ';
var
  VR: TDLRunResult;
begin
  FKit := TDLGridEventsKit.New('lookupcache171', 'uCache171');
  FDb := TPath.Combine(FKit.Dir, 'form.sqlite');
  VR := TDLEngine.Run(['index', TPath.GetDirectoryName(FKit.Dfm), '--db', FDb], FKit.Dir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  FKit.Sql([INSERT + '(''UNITS'', ''NAME'', 1, 37)', INSERT + '(''CODES'', ''NAME'', 1, 37)', INSERT + '(''PLAINS'', ''NAME'', 1, 37)']);
end;

procedure TDLV171LookupCacheOriginTest.TearDown;
begin
  FKit.Drop;
end;

function TDLV171LookupCacheOriginTest.Scalar(const pSql: string): string;
var
  VConn: TFDConnection;
begin
  VConn := OpenRepository(FKit.Repo, True);
  try
    Result := string(VConn.ExecSQLScalar(pSql));
  finally
    VConn.Free;
  end;
end;

{ PATTERN|SOURCE_DATASET|SOURCE_TABLES|FILL_UNIT|FILL_ROUTINE, one line per row. }
function TDLV171LookupCacheOriginTest.Origin(const pHome: string): string;
begin
  Result := Scalar('SELECT COALESCE(GROUP_CONCAT(T, '' / ''), '''') FROM (SELECT "PATTERN" || ''|'' || COALESCE("SOURCE_DATASET", '''') || ' +
    '''|'' || COALESCE("SOURCE_TABLES", '''') || ''|'' || COALESCE("FILL_UNIT", '''') || ''|'' || COALESCE("FILL_ROUTINE", '''') AS T ' +
    'FROM "DL_DATASET_ORIGINS" WHERE "HOME_NAME" = ' + QuotedStr(pHome) + ' ORDER BY "POSITION")');
end;

function TDLV171LookupCacheOriginTest.Read(const pArgs: array of string): TDLRunResult;
var
  VArgs: TArray<string>;
  VArg: string;
begin
  VArgs := ['--direction', DIRECTION, '--db', FDb];
  for VArg in pArgs do
    VArgs := VArgs + [VArg];
  Result := FKit.Repo_('read-dfm', VArgs);
  Assert.AreEqual<Integer>(0, Result.ExitCode, Result.Both);
end;

procedure TDLV171LookupCacheOriginTest.O1_LookupsStored;
var
  VR: TDLRunResult;
begin
  VR := Read(['--apply']);
  Assert.DoesNotContain(VR.Both, 'unresolved lookup dataset');
  Assert.AreEqual(HOME_CUSTOMERS + '|ID|NAME|CUST', Scalar('SELECT "DESTTABLE" || ''|'' || "DESTKEY" || ''|'' || "DESTVALUE" || ''|'' || ' +
    '"SOURCEKEY" FROM "DL_FIELDS_INFO" WHERE "FIELD_NAME" = ''CUSTNAME'''));
  Assert.AreEqual('@dmCacheData171.tblRegionMem', Scalar('SELECT "DESTTABLE" FROM "DL_FIELDS_INFO" WHERE "FIELD_NAME" = ''REGNAME'''));
  Assert.AreEqual('PLAINS', Scalar('SELECT "DESTTABLE" FROM "DL_FIELDS_INFO" WHERE "FIELD_NAME" = ''PLAINNAME'''));
  Assert.AreEqual('', Origin('PLAINS'), 'a real table has no origin');
  Assert.AreEqual('9', Scalar('SELECT COUNT(*) FROM "DL_DATASET_HOMES" WHERE "HOME_NAME" IN (SELECT "DESTTABLE" FROM ' +
    '"DL_FIELDS_INFO")'), 'one home per cache, the module''s too');
end;

procedure TDLV171LookupCacheOriginTest.O2_CopyDataSet;
begin
  Read(['--apply']);
  Assert.AreEqual('copy-dataset|frmCache171.qryCustomers|CUSTOMERS|uCache171|TfrmCache171.PreloadCaches', Origin(HOME_CUSTOMERS));
  Assert.AreEqual('SELECT ID, NAME FROM CUSTOMERS', Scalar('SELECT TRIM("SOURCE_SQL") FROM "DL_DATASET_ORIGINS" WHERE "HOME_NAME" = ' +
    QuotedStr(HOME_CUSTOMERS)));
end;

procedure TDLV171LookupCacheOriginTest.O3_LoadFromDataSetInModule;
begin
  Read(['--apply']);
  Assert.AreEqual('copy-dataset|dmCacheData171.tblRegionLive|REGIONS|uCacheData171|TdmCacheData171.RefreshRegions',
    Origin('@dmCacheData171.tblRegionMem'));
end;

procedure TDLV171LookupCacheOriginTest.O4_AppendLoop;
begin
  Read(['--apply']);
  Assert.AreEqual('append-loop|frmCache171.qryStatus|STATUSES|uCache171|TfrmCache171.PreloadStatus', Origin('@frmCache171.memStatus'));
end;

procedure TDLV171LookupCacheOriginTest.O5_Stream;
begin
  Read(['--apply']);
  Assert.AreEqual('stream||UNITS|uCache171|TfrmCache171.LoadUnits', Origin('@frmCache171.memUnit'));
end;

procedure TDLV171LookupCacheOriginTest.O6_FilledByCallee;
begin
  Read(['--apply']);
  Assert.AreEqual('stream||CODES|uCache171|TfrmCache171.LoadByName', Origin('@frmCache171.memCode'));
  Assert.Contains(Scalar('SELECT "NOTE" FROM "DL_DATASET_ORIGINS" WHERE "HOME_NAME" = ''@frmCache171.memCode'''),
    'TfrmCache171.PreloadCaches');
end;

procedure TDLV171LookupCacheOriginTest.O7_DataAssign;
begin
  Read(['--apply']);
  Assert.AreEqual('data-assign|frmCache171.qryTax|TAXES;TAXGROUPS|uCache171|TfrmCache171.PreloadCaches', Origin('@frmCache171.memTax'));
end;

procedure TDLV171LookupCacheOriginTest.O8_SharedCache;
begin
  Read(['--apply']);
  Assert.AreEqual('shared-data|frmCache171.memTax|TAXES;TAXGROUPS|uCache171|TfrmCache171.PreloadCaches', Origin('@frmCache171.memShared'));
end;

procedure TDLV171LookupCacheOriginTest.O9_Unknown;
begin
  Read(['--apply']);
  Assert.AreEqual('unknown||||', Origin('@frmCache171.memMystery'));
  Assert.Contains(Scalar('SELECT "NOTE" FROM "DL_DATASET_ORIGINS" WHERE "HOME_NAME" = ''@frmCache171.memMystery'''), 'no code');
end;

procedure TDLV171LookupCacheOriginTest.O10_NoIndex;
var
  VR: TDLRunResult;
begin
  VR := FKit.Repo_('read-dfm', ['--direction', DIRECTION, '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.AreEqual('unknown||||', Origin(HOME_CUSTOMERS));
  Assert.Contains(Scalar('SELECT "NOTE" FROM "DL_DATASET_ORIGINS" WHERE "HOME_NAME" = ' + QuotedStr(HOME_CUSTOMERS)), '--db');
  Read(['--apply']);
  Assert.StartsWith('copy-dataset|', Origin(HOME_CUSTOMERS));
  VR := FKit.Repo_('read-dfm', ['--direction', DIRECTION, '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.StartsWith('copy-dataset|', Origin(HOME_CUSTOMERS), 'a read without an index does not erase an origin');
end;

procedure TDLV171LookupCacheOriginTest.O11_Stable;
var
  VR: TDLRunResult;
begin
  VR := Read([]);
  Assert.Contains(VR.Both, 'DL_DATASET_ORIGINS ' + HOME_CUSTOMERS, 'control: the first read plans origins');
  Read(['--apply']);
  VR := Read([]);
  Assert.DoesNotContain(VR.Both, 'DL_DATASET_ORIGINS');
  Assert.DoesNotContain(VR.Both, 'DESTTABLE');
end;

procedure TDLV171LookupCacheOriginTest.O12_Check;
var
  VR: TDLRunResult;
begin
  Read(['--apply']);
  VR := TDLEngine.Run(['repo', 'check', '--repo', FKit.Repo], FKit.Dir);
  Assert.DoesNotContain(VR.Both, 'lookup-incomplete');
  Assert.DoesNotContain(VR.Both, 'lookup-unknown');
  Assert.Contains(VR.Both, 'NOTE lookup-origin-unknown home @frmCache171.memMystery');
  Assert.AreEqual<Integer>(1, TRegEx.Matches(VR.Both, 'NOTE ').Count, VR.Both);
  Assert.Contains(VR.Both, 'check: clean, 1 note');
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VR := TDLEngine.Run(['repo', 'check', '--repo', FKit.Repo, '--json'], FKit.Dir);
  Assert.Contains(VR.Both, '"severity":"note"');
  Assert.Contains(VR.Both, '"errors":0,"warnings":0,"notes":1');
end;

procedure TDLV171LookupCacheOriginTest.O13_CheckHomeMissing;
var
  VR: TDLRunResult;
begin
  Read(['--apply']);
  FKit.Sql(['DELETE FROM "DL_DATASET_HOMES" WHERE "HOME_NAME" = ''@frmCache171.memUnit''',
    'UPDATE "DL_FIELDS_INFO" SET "DESTVALUE" = ''NOPE'' WHERE "FIELD_NAME" = ''STATNAME''']);
  VR := TDLEngine.Run(['repo', 'check', '--repo', FKit.Repo], FKit.Dir);
  Assert.Contains(VR.Both, 'ERROR lookup-unknown-table ORDERS.UNITNAME');
  Assert.Contains(VR.Both, 'ERROR lookup-unknown-value ORDERS.STATNAME', 'the fields of memStatus are known');
  Assert.AreEqual<Integer>(1, VR.ExitCode, VR.Both);
end;

procedure TDLV171LookupCacheOriginTest.O14_WriteDfm;
var
  VR: TDLRunResult;
  VText, VField: string;
begin
  Read(['--apply']);
  VText := FKit.DfmText;
  for VField in LOOKUP_FIELDS do
    VText := TRegEx.Replace(VText, '    object tblOrders' + VField + ': TStringField\r\n(      .*\r\n)+    end\r\n', '');
  Assert.DoesNotContain(VText, 'CUSTNAME', 'control: the field is gone');
  TFile.WriteAllText(FKit.Dfm, VText, TEncoding.ANSI);
  VR := FKit.Repo_('write-dfm', ['--dataset', 'tblOrders', '--names',
    'CUSTNAME,REGNAME,STATNAME,REGION,CUST,STAT,UNITID,CODE,TAX,SHAR,MYST,PLAIN,UNITNAME,CODENAME,TAXNAME,SHARNAME,MYSTNAME,PLAINNAME,BASE,BASENAME',
    '--direction', 'repo-to-dfm', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VText := FKit.DfmText;
  Assert.IsTrue(TRegEx.IsMatch(VText, 'FieldName = ''CUSTNAME''\r\n\s+LookupDataSet = memCustomersPreloadedForFastLookup\r\n' +
    '\s+LookupKeyFields = ''ID''\r\n\s+LookupResultField = ''NAME''\r\n\s+KeyFields = ''CUST'''), VR.Both + VText);
  Assert.IsTrue(TRegEx.IsMatch(VText, 'FieldName = ''REGNAME''\r\n\s+LookupDataSet = dmCacheData171\.tblRegionMem\r\n'), VR.Both);
  Assert.IsTrue(TRegEx.IsMatch(VText, 'FieldName = ''STATNAME''\r\n\s+LookupDataSet = memStatus\r\n'), VR.Both);
  VR := Read([]);
  Assert.DoesNotContain(VR.Both, 'DESTTABLE', 'the written form reads back the same');
end;

procedure TDLV171LookupCacheOriginTest.O15_OldSchema;
var
  VR: TDLRunResult;
begin
  FKit.Repo := TPath.Combine(FKit.Dir, 'old.dlrepo');
  CreateRepository(FKit.Repo, OLD_SCHEMA);
  VR := Read([]);
  Assert.Contains(VR.Both, 'repo migrate');
  Assert.DoesNotContain(VR.Both, 'DL_DATASET_ORIGINS');
end;

procedure TDLV171LookupCacheOriginTest.O16_CachesAreNoLookupTables;
var
  VConn: TFDConnection;
  VTables: TArray<TLookupTableInfo>;
begin
  Read(['--apply']);
  VConn := OpenRepository(FKit.Repo, True);
  try
    VTables := LookupTables(VConn, Default(TLookupSettings), nil);
  finally
    VConn.Free;
  end;
  Assert.AreEqual<Integer>(1, Length(VTables));
  Assert.AreEqual('PLAINS', VTables[0].Table);
end;

procedure TDLV171LookupCacheOriginTest.O17_FilledThroughSharer;
begin
  Read(['--apply']);
  Assert.AreEqual('copy-dataset|frmCache171.qryCustomers|CUSTOMERS|uCache171|TfrmCache171.PreloadCaches', Origin('@frmCache171.memBase'));
  Assert.Contains(Scalar('SELECT "NOTE" FROM "DL_DATASET_ORIGINS" WHERE "HOME_NAME" = ''@frmCache171.memBase'''), 'memBaseLoad');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171LookupCacheOriginTest);

end.