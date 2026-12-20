unit DLT.V171renelem.Shapes;

/// <summary>1.71: the receiver type of `A[i].X` -- every receiver shape of tests\fixtures\v171\renelem binds X to the
/// element's type and stores that type in ref_element_types; rename then accepts the reference.</summary>
/// <remarks>The wanted type is written on the fixture line itself: `//@ group want`. On the 1.70 engine the groups
/// qualified, dims, pointer, result, cast, with, const, generic, byname and empty fail, control passes.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Element types per receiver shape, read from one fresh index of the fixture.</summary>
  [TestFixture]
  [Category('v171renelem')]
  TDLV171RenelemShapesTest = class
  strict private
    FFx  : TC4Fx;
    FRows: TTwinRows;
  public
    /// <summary>Indexes the fixture library and project once and reads every `X` reference.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Every fixture line of pGroup binds X to the wanted type's X and stores that element type; `?Name` keeps
    /// the written name of a type no index holds, unbound; `-` stays untyped and unbound.</summary>
    /// <param name="pGroup">The group word after `//@` on the fixture line.</param>
    /// <param name="pLines">How many fixture lines the group has (a lost marker must not pass).</param>
    [Test]
    [TestCase('control'  , 'control,25')]
    [TestCase('qualified', 'qualified,7')]
    [TestCase('dims'     , 'dims,8')]
    [TestCase('pointer'  , 'pointer,2')]
    [TestCase('result'   , 'result,5')]
    [TestCase('cast'     , 'cast,6')]
    [TestCase('with'     , 'with,3')]
    [TestCase('const'    , 'const,1')]
    [TestCase('generic'  , 'generic,2')]
    [TestCase('byname'   , 'byname,2')]
    [TestCase('empty'    , 'empty,6')]
    procedure GroupTyped(const pGroup: string; pLines: Integer);
    /// <summary>The plan of rename uEl.TRec.X refuses no line whose X is TRec's, `Self.FArr[0].X` included; an
    /// untyped receiver is still refused.</summary>
    [Test] procedure RenameAcceptsSelfField;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  PROJ_DB   = 'p.sqlite';
  LIB_DB    = 'lib.sqlite';
  FIX_UNIT  = 'proj\uEl.pas';
  MARKER    = '//@ ';
  UNTYPED   = '-';
  SELF_LINE = 'Self.FArr[0].X';

{ TDLV171RenelemShapesTest }

procedure TDLV171RenelemShapesTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v171renelem-shapes');
  FFx.CopyFixture('tests\fixtures\v171\renelem');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', FFx.P('lib'), '--db', FFx.P(LIB_DB), '--library-db', 'none']).ExitCode, 'library index');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', FFx.P('proj'), '--db', FFx.P(PROJ_DB), '--library-db', FFx.P(LIB_DB)]).ExitCode, 'project index');
  FRows:= TTwinKit.Sql(FFx, FFx.P(PROJ_DB),
    'SELECT r.start_line AS l, COALESCE(s.qualified_name, ''-'') AS q, COALESCE(e.type_qname, ''-'') AS el FROM refs r ' +
    'JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN ref_element_types e ON e.ref_id = r.id ' +
    'WHERE r.name_text = ''X'' AND f.path LIKE ''%uEl.pas''', '0');
end;

procedure TDLV171RenelemShapesTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV171RenelemShapesTest.GroupTyped(const pGroup: string; pLines: Integer);
begin
  var Source: TArray<string>:= TFile.ReadAllLines(FFx.P(FIX_UNIT));
  var Seen: Integer:= 0;
  for var I: Integer:= 0 to High(Source) do
  begin
    var At: Integer:= Source[I].IndexOf(MARKER + pGroup + ' ');
    if At < 0 then Continue;
    Inc(Seen);
    var Want: string:= Trim(Source[I].Substring(At + Length(MARKER) + Length(pGroup)));
    var Bound: string:= Want + '.X';
    if Want.StartsWith('?') or (Want = UNTYPED) then Bound:= UNTYPED;
    Assert.AreEqual(1, FRows.CountWhere(['l', IntToStr(I + 1), 'q', Bound, 'el', Want.TrimLeft(['?'])]), Trim(Source[I]));
  end;
  Assert.AreEqual(pLines, Seen, 'fixture lines of group ' + pGroup);
end;

procedure TDLV171RenelemShapesTest.RenameAcceptsSelfField;
begin
  var Source: TArray<string>:= TFile.ReadAllLines(FFx.P(FIX_UNIT));
  var R:= TTwinKit.Eng(FFx, ['rename', '--kind', 'symbol', '--name', 'uEl.TRec.X', '--to', 'Width', '--plan',
    '--db', FFx.P(PROJ_DB), '--library-db', FFx.P(LIB_DB)]);
  Assert.IsTrue(R.StdOut.Contains('the receiver "MO[0]"'), 'positive control: an untyped receiver is refused: ' + R.StdOut);
  var SelfSeen: Boolean:= False;
  for var I: Integer:= 0 to High(Source) do
    if Source[I].Contains(MARKER) and Source[I].EndsWith(' uEl.TRec') then
    begin
      SelfSeen:= SelfSeen or Source[I].Contains(SELF_LINE);
      for var Line: string in R.StdOut.Split([#10]) do
        Assert.IsFalse(Line.Contains(Format('uEl.pas:%d:', [I + 1])) and Line.Contains('refused'), 'refused: ' + Trim(Source[I]));
    end;
  Assert.IsTrue(SelfSeen, 'the fixture holds ' + SELF_LINE);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171RenelemShapesTest);

end.
