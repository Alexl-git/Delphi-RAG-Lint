unit DLT.V171renelem.ParenRecord;

/// <summary>1.71: members read through a parenthesised receiver (`(MakeA()).Count`), and the field names of record
/// constants of a generic or an inline record type, bind to the declared member.</summary>
/// <remarks>The wanted symbol is written on the line of tests\fixtures\v171\renelem\rc\uRc.pas: `//@ group want`.
/// On the 1.70 engine the groups paren, recgen and recanon fail; control and empty pass.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Bindings per fixture line, read from one fresh index.</summary>
  [TestFixture]
  [Category('v171renelem')]
  TDLV171RenelemParenRecordTest = class
  strict private
    FFx  : TC4Fx;
    FRows: TTwinRows;
  public
    /// <summary>Indexes the fixture once and reads every X / Count reference.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The X / Count reference of every fixture line of pGroup binds the wanted symbol; `-` stays unbound.</summary>
    /// <param name="pGroup">The group word after `//@` on the fixture line.</param>
    /// <param name="pLines">How many fixture lines the group has (a lost marker must not pass).</param>
    [Test]
    [TestCase('control', 'control,5')]
    [TestCase('paren'  , 'paren,9')]
    [TestCase('recgen' , 'recgen,12')]
    [TestCase('recanon', 'recanon,7')]
    [TestCase('empty'  , 'empty,3')]
    procedure GroupBound(const pGroup: string; pLines: Integer);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  PROJ_DB  = 'rc.sqlite';
  FIX_UNIT = 'rc\uRc.pas';
  MARKER   = '//@ ';

{ TDLV171RenelemParenRecordTest }

procedure TDLV171RenelemParenRecordTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v171renelem-rc');
  FFx.CopyFixture('tests\fixtures\v171\renelem');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', FFx.P('rc'), '--db', FFx.P(PROJ_DB), '--library-db', 'none']).ExitCode, 'index exit code');
  FRows:= TTwinKit.Sql(FFx, FFx.P(PROJ_DB),
    'SELECT r.start_line AS l, COALESCE(s.qualified_name, ''-'') AS q FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.kind IN (''member-access'', ''record-field'') AND r.name_text IN (''X'', ''Count'')', '0');
end;

procedure TDLV171RenelemParenRecordTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV171RenelemParenRecordTest.GroupBound(const pGroup: string; pLines: Integer);
begin
  var Source: TArray<string>:= TFile.ReadAllLines(FFx.P(FIX_UNIT));
  var Seen: Integer:= 0;
  for var I: Integer:= 0 to High(Source) do
  begin
    var At: Integer:= Source[I].IndexOf(MARKER + pGroup + ' ');
    if At < 0 then Continue;
    Inc(Seen);
    var Want: string:= Trim(Source[I].Substring(At + Length(MARKER) + Length(pGroup)));
    Assert.AreEqual(1, FRows.CountWhere(['l', IntToStr(I + 1), 'q', Want]), Trim(Source[I]));
  end;
  Assert.AreEqual(pLines, Seen, 'fixture lines of group ' + pGroup);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171RenelemParenRecordTest);

end.
