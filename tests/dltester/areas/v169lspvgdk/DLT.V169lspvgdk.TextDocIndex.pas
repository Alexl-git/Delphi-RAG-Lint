unit DLT.V169lspvgdk.TextDocIndex;

/// <summary>1.69 GDK-1 extraction: a project index admits the .sql, .ini, .json and .pdf files beside its project
/// file; .ini / .json / .pdf become text nodes (string_literals sources ini / json / pdf), a .sql parses as SQL.</summary>
/// <remarks>Rows checked through the black-box engine (in-process or DLTESTER_ENGINE_MODE=exe). A directory walk admits
/// none of the text documents (positive control: the project index does). An encrypted PDF and an image stream give no
/// text. Category v169lspvgdk.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Text documents beside a project file, through `index --project` and `index &lt;dir&gt;`.</summary>
  [TestFixture]
  [Category('v169lspvgdk')]
  TDLV169GdkTextDocIndexTest = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FDirRc: Integer;
    FLits: TTwinRows;
    FDirLits: TTwinRows;
    function Lit(const pSource, pKind, pText: string): Integer;
    function Dump: string;
  public
    /// <summary>Writes the fixture, indexes the project and (separately) the folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Instrument: both index runs exit 0 and the project DB has the unit literal GdkDbPath.</summary>
    [Test] procedure I1_Indexed;
    /// <summary>The [Database] section and its two entries, trimmed, owned by the section, on their lines.</summary>
    [Test] procedure E1_IniNodes;
    /// <summary>JSON scalars: key=value inside objects, the bare value inside arrays, owner = dotted key path.</summary>
    [Test] procedure E2_JsonNodes;
    /// <summary>PDF: the Flate stream and the plain TJ stream give text; the image stream gives none.</summary>
    [Test] procedure E3_PdfNodes;
    /// <summary>An encrypted PDF gives no text node.</summary>
    [Test] procedure E4_EncryptedPdfSilent;
    /// <summary>orders.sql beside the project parses as SQL: GDK_ORDERS is a sql_table symbol.</summary>
    [Test] procedure E5_SqlScriptIndexed;
    /// <summary>The text documents are files of language 'text'.</summary>
    [Test] procedure E6_LanguageText;
    /// <summary>A directory walk admits no .ini / .json / .pdf (the project index above does: positive control).</summary>
    [Test] procedure X1_WalkAdmitsNone;
  end;

implementation

uses
  System.SysUtils,
  DLT.V169lspvgdk.Fixture;

const
  SQL_LIMIT_ALL = '0';
  LITS_SQL = 'SELECT sl.source AS src, sl.kind AS kind, COALESCE(sl.owner_name, '''') AS owner, sl.text AS txt, ' +
    'sl.start_line AS line, f.path AS path, f.language AS lang FROM string_literals sl JOIN files f ON f.id = sl.file_id ' +
    'WHERE sl.source IN (''ini'', ''json'', ''pdf'', ''pas'')';
  SRC_INI = 'ini';
  SRC_JSON = 'json';
  SRC_PDF = 'pdf';
  LINE_SECTION = 2;
  LINE_KEY = 3;
  LINE_CLASS = 3;
  DUMP_MAX = 1500;

procedure TDLV169GdkTextDocIndexTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169lspvgdk-textdoc');
  TGdkFixture.Write(FFx);
  FRc:= TTwinKit.Eng(FFx, ['index', '--project', FFx.P(GDK_PROJECT), '--db', FFx.Db, '--library-db', 'none']).ExitCode;
  FLits:= TTwinKit.Sql(FFx, FFx.Db, LITS_SQL, SQL_LIMIT_ALL);
  var DirDb: string:= FFx.P('dir.sqlite');
  FDirRc:= TTwinKit.Eng(FFx, ['index', FFx.P('app'), '--db', DirDb, '--library-db', 'none']).ExitCode;
  FDirLits:= TTwinKit.Sql(FFx, DirDb, LITS_SQL, SQL_LIMIT_ALL);
end;

procedure TDLV169GdkTextDocIndexTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ Row index of the one literal with this source, kind and text; -1 when not exactly one. }
function TDLV169GdkTextDocIndexTest.Lit(const pSource, pKind, pText: string): Integer;
begin
  var Rows:= FLits.Idx(['src', pSource, 'kind', pKind, 'txt', pText]);
  Result:= if Length(Rows) = 1 then Rows[0] else -1;
end;

function TDLV169GdkTextDocIndexTest.Dump: string;
begin
  Result:= '';
  for var R:= 0 to FLits.Count - 1 do
    if FLits.Cell(R, 'src') <> 'pas' then
      Result:= Result + FLits.Cell(R, 'src') + '/' + FLits.Cell(R, 'kind') + '[' + FLits.Cell(R, 'owner') + ']@' +
        FLits.Cell(R, 'line') + '=' + FLits.Cell(R, 'txt') + '; ';
  Result:= Copy(Result, 1, DUMP_MAX);
end;

procedure TDLV169GdkTextDocIndexTest.I1_Indexed;
begin
  Assert.AreEqual(0, FRc, 'index --project exit code');
  Assert.AreEqual(0, FDirRc, 'index <dir> exit code');
  Assert.IsTrue(FLits.Has(['src', 'pas', 'txt', GDK_INI_KEY]), 'the unit literal ' + GDK_INI_KEY + ' is indexed');
end;

procedure TDLV169GdkTextDocIndexTest.E1_IniNodes;
begin
  var S:= Lit(SRC_INI, 'ini-section', 'Database');
  Assert.IsTrue(S >= 0, 'one ini-section Database: ' + Dump);
  Assert.AreEqual(IntToStr(LINE_SECTION), FLits.Cell(S, 'line'), 'section line');
  var K:= Lit(SRC_INI, 'ini-entry', GDK_INI_KEY + '=C:\data\gdk.fdb');
  Assert.IsTrue(K >= 0, 'one ini-entry for the key: ' + Dump);
  Assert.AreEqual('Database', FLits.Cell(K, 'owner'), 'entry owned by its section');
  Assert.AreEqual(IntToStr(LINE_KEY), FLits.Cell(K, 'line'), 'entry line');
  Assert.IsTrue(Lit(SRC_INI, 'ini-entry', 'Timeout=30') >= 0, 'both sides of = trimmed: ' + Dump);
  Assert.AreEqual(0, FLits.CountWhere(['src', SRC_INI, 'txt', '; GDK-1 fixture']), 'a ; comment is no node');
end;

procedure TDLV169GdkTextDocIndexTest.E2_JsonNodes;
begin
  var C:= Lit(SRC_JSON, 'json-value', 'class=TGdkWidget');
  Assert.IsTrue(C >= 0, 'class=TGdkWidget: ' + Dump);
  Assert.AreEqual('widget', FLits.Cell(C, 'owner'), 'owner = enclosing key path');
  Assert.AreEqual(IntToStr(LINE_CLASS), FLits.Cell(C, 'line'), 'value line');
  var A:= Lit(SRC_JSON, 'json-value', '2');
  Assert.IsTrue(A >= 0, 'array element 2: ' + Dump);
  Assert.AreEqual('widget.sizes', FLits.Cell(A, 'owner'), 'array owner path');
  var N:= Lit(SRC_JSON, 'json-value', 'name=demo');
  Assert.IsTrue(N >= 0, 'top-level name=demo: ' + Dump);
  Assert.AreEqual('', FLits.Cell(N, 'owner'), 'top level has no owner');
end;

procedure TDLV169GdkTextDocIndexTest.E3_PdfNodes;
begin
  Assert.IsTrue(Lit(SRC_PDF, 'pdf-text', 'The TGdkWidget manual second line') >= 0, 'Flate stream text: ' + Dump);
  Assert.IsTrue(Lit(SRC_PDF, 'pdf-text', 'Run it') >= 0, 'TJ gap of -300 is a space: ' + Dump);
  Assert.AreEqual(0, FLits.CountWhere(['src', SRC_PDF, 'txt', 'bogus image']), 'an image stream gives no text');
end;

procedure TDLV169GdkTextDocIndexTest.E4_EncryptedPdfSilent;
begin
  Assert.AreEqual(0, FLits.CountWhere(['src', SRC_PDF, 'txt', 'secret words']), 'encrypted PDF: no node');
  Assert.IsTrue(FLits.CountWhere(['src', SRC_PDF]) > 0, 'positive control: manual.pdf has nodes');
end;

procedure TDLV169GdkTextDocIndexTest.E5_SqlScriptIndexed;
begin
  var Syms:= TTwinKit.Sql(FFx, FFx.Db, 'SELECT s.name AS n, s.kind AS k, f.path AS p FROM symbols s JOIN files f ' +
    'ON f.id = s.file_id WHERE s.kind = ''sql_table''', SQL_LIMIT_ALL);
  Assert.IsTrue(Syms.Has(['n', 'GDK_ORDERS']), 'GDK_ORDERS is a sql_table symbol: ' + IntToStr(Syms.Count) + ' rows');
end;

procedure TDLV169GdkTextDocIndexTest.E6_LanguageText;
begin
  var K:= Lit(SRC_INI, 'ini-section', 'Database');
  Assert.IsTrue(K >= 0, 'section row present');
  Assert.AreEqual('text', FLits.Cell(K, 'lang'), 'files.language of settings.ini');
end;

procedure TDLV169GdkTextDocIndexTest.X1_WalkAdmitsNone;
begin
  Assert.IsTrue(FLits.CountWhere(['src', SRC_INI]) + FLits.CountWhere(['src', SRC_JSON]) > 0,
    'positive control: the project index admitted ini/json');
  Assert.AreEqual(0, FDirLits.CountWhere(['src', SRC_INI]) + FDirLits.CountWhere(['src', SRC_JSON]) +
    FDirLits.CountWhere(['src', SRC_PDF]), 'a directory walk admits no text document');
  Assert.IsTrue(FDirLits.Has(['src', 'pas', 'txt', GDK_INI_KEY]), 'positive control: the walk indexed the units');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169GdkTextDocIndexTest);

end.
