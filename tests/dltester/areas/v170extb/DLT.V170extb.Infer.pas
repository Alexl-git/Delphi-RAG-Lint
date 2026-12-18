unit DLT.V170extb.Infer;

/// <summary>1.70 lane EXT170-B: an inline `var X := chain` and a `for var X in chain` take the type the chain
/// declares, and the .dfm objects of a form with a forward declaration link to the full class.</summary>
/// <remarks>Fixtures tests\fixtures\v170\ext_b\infer and \dfmfwd, copied to a scratch folder, no library.
/// Binds = the call on the variable reaches TFoo.Bar; Declines = it stays without a target, because a wrong one
/// is worse than none. Category v170extb.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>The variable types, read from the call edge of `Variable.Bar`.</summary>
  [TestFixture]
  [Category('v170extb')]
  TDLV170InferTest = class
  strict private
    FFx: TC4Fx;
    FRows: TTwinRows;
    function TargetOf(const pVar: string): string;
  public
    /// <summary>Indexes the fixture once and reads every Bar call with its target.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The call on the variable reaches TFoo.Bar.</summary>
    /// <param name="pVar">The variable of the fixture.</param>
    [TestCase('C0 control: a written type', 'C0')]
    [TestCase('A1 dotted field', 'A1')]
    [TestCase('A2 element of a dotted array', 'A2')]
    [TestCase('A3 indexed property of a dotted owner', 'A3')]
    [TestCase('A4 for-in over a dotted array', 'A4')]
    [TestCase('A5 for-in over a parenless method with an alias result', 'A5')]
    [TestCase('A6 for-in over a field behind a call', 'A6')]
    [TestCase('A7 for-in over a call behind a call', 'A7')]
    [TestCase('A8 field behind a call', 'A8')]
    [TestCase('A9 for-in over a class with its own enumerator', 'A9')]
    [TestCase('A10 the same, dotted', 'A10')]
    [TestCase('A11 overloads that agree on the result', 'A11')]
    [TestCase('A12 for-in over an element that is an array', 'A12')]
    [TestCase('A13 element through another inferred variable', 'A13')]
    [TestCase('M1 element of an own field''s member', 'M1')]
    [TestCase('M2 for-in over an own field''s member', 'M2')]
    procedure Binds(const pVar: string);
    /// <summary>The call on the variable has no target.</summary>
    /// <param name="pVar">The variable of the fixture.</param>
    [TestCase('X1 a comparison after the chain', 'X1')]
    [TestCase('X2 overloads that disagree on the result', 'X2')]
    [TestCase('X3 the type name means another unit''s type here', 'X3')]
    [TestCase('X4 an if-expression', 'X4')]
    [TestCase('X5 a concatenation', 'X5')]
    [TestCase('X7 a with target supplies the head', 'X7')]
    [TestCase('X8 for-in over a class without an enumerator', 'X8')]
    [TestCase('X9 one subscript of a two-dimensional array', 'X9')]
    [TestCase('X10 an unknown last member', 'X10')]
    [TestCase('X11 a call through a procedural field', 'X11')]
    [TestCase('X12 the array itself, no element', 'X12')]
    procedure Declines(const pVar: string);
  end;

  /// <summary>The same with a library index: results of library members, and a class derived from a library list.</summary>
  [TestFixture]
  [Category('v170extb')]
  TDLV170InferLibraryTest = class
  strict private
    FFx: TC4Fx;
    FRows: TTwinRows;
  public
    /// <summary>Indexes the library, then the project against it, and reads every Go call with its target.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The call on the variable has the given target; '' = none.</summary>
    /// <param name="pVar">The variable of the fixture.</param>
    /// <param name="pTarget">The qualified name of the target.</param>
    [TestCase('L0 control: a written type', 'L0,LibRx.TMt.Go')]
    [TestCase('L1 class function of a library type', 'L1,LibRx.TMt.Go')]
    [TestCase('L2 member of a library value behind a dot', 'L2,LibRx.TMt.Go')]
    [TestCase('L3 for-in over a library class function', 'L3,LibRx.TMt.Go')]
    [TestCase('L4 for-in over a class derived from TObjectList', 'L4,UseRx.TItem.Go')]
    [TestCase('L5 the same, dotted', 'L5,UseRx.TItem.Go')]
    [TestCase('L6 for-in over a library class with its own enumerator', 'L6,LibRx.TMt.Go')]
    [TestCase('N1 library overloads that disagree', 'N1,')]
    [TestCase('N3 for-in over a library class without an enumerator', 'N3,')]
    [TestCase('N2 the library unit is not used here', 'N2,')]
    procedure GoTarget(const pVar, pTarget: string);
  end;

  /// <summary>The object links of forms whose class is declared forward first.</summary>
  [TestFixture]
  [Category('v170extb')]
  TDLV170DfmForwardTest = class
  strict private
    FFx: TC4Fx;
    FRows: TTwinRows;
    function LinkOf(const pObject: string): string;
  public
    /// <summary>Indexes the fixture once and reads every object with its linked symbol.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The root links to the full declaration, the one that holds the fields.</summary>
    [Test] procedure F1_RootLinksFullDeclaration;
    /// <summary>Direct and nested children link to the fields of the full declaration.</summary>
    [Test] procedure F2_ChildrenLinkFields;
    /// <summary>An object without a field, and a child of a class that is only declared forward, stay unlinked.</summary>
    [Test] procedure F3_NoFieldNoLink;
  end;

implementation

uses
  System.SysUtils;

const
  FIXTURE_ROOT = 'tests\fixtures\v170\ext_b\';
  NO_LIBRARY   = 'none';
  NO_LIMIT     = '0';
  T_FOO_BAR    = 'InfDefs.TFoo.Bar';
  NOT_SINGLE   = '(no single row)';
  LIB_DB       = 'lib.sqlite';
  SQL_GOES = 'SELECT r.receiver_text AS rcv, COALESCE(t.qualified_name, r.external_target, '''') AS tgt FROM refs r ' +
    'LEFT JOIN call_edges e ON e.ref_id = r.id LEFT JOIN symbols t ON t.id = e.target_symbol_id ' +
    'WHERE r.kind = ''call'' AND r.name_text = ''Go''';
  { name of a linked symbol, marked when it is the forward line and not the class with the fields }
  SQL_LINKS = 'SELECT o.name AS obj, COALESCE(s.qualified_name || CASE WHEN s.kind = ''class'' AND NOT EXISTS ' +
    '(SELECT 1 FROM symbols k WHERE k.parent_id = s.id) THEN '' (forward)'' ELSE '''' END, '''') AS link ' +
    'FROM dfm_objects o LEFT JOIN symbols s ON s.id = o.pas_symbol_id';
  SQL_BARS = 'SELECT r.receiver_text AS rcv, COALESCE(t.qualified_name, '''') AS tgt FROM refs r ' +
    'LEFT JOIN call_edges e ON e.ref_id = r.id LEFT JOIN symbols t ON t.id = e.target_symbol_id ' +
    'WHERE r.kind = ''call'' AND r.name_text = ''Bar''';

{ The pCol cell of the one row whose pKey column is pValue. }
function CellOf(const pRows: TTwinRows; const pKey, pValue, pCol: string): string;
begin
  var R: TArray<Integer>:= pRows.Idx([pKey, pValue]);
  Result:= if Length(R) = 1 then pRows.Cell(R[0], pCol) else NOT_SINGLE;
end;

{ TDLV170InferTest }

procedure TDLV170InferTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v170extb1');
  FFx.CopyFixture(FIXTURE_ROOT + 'infer', 'src');
  TTwinKit.Eng(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', NO_LIBRARY]);
  FRows:= TTwinKit.Sql(FFx, FFx.Db, SQL_BARS, NO_LIMIT);
end;

procedure TDLV170InferTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV170InferTest.TargetOf(const pVar: string): string;
begin
  Result:= CellOf(FRows, 'rcv', pVar, 'tgt');
end;

procedure TDLV170InferTest.Binds(const pVar: string);
begin
  Assert.AreEqual(T_FOO_BAR, TargetOf(pVar));
end;

procedure TDLV170InferTest.Declines(const pVar: string);
begin
  Assert.AreEqual('', TargetOf(pVar));
end;

{ TDLV170InferLibraryTest }

procedure TDLV170InferLibraryTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v170extb3');
  FFx.CopyFixture(FIXTURE_ROOT + 'lib');
  TTwinKit.Eng(FFx, ['index', FFx.P('lib'), '--db', FFx.P(LIB_DB), '--library-db', NO_LIBRARY]);
  TTwinKit.Eng(FFx, ['index', FFx.P('proj'), '--db', FFx.Db, '--library-db', FFx.P(LIB_DB)]);
  FRows:= TTwinKit.Sql(FFx, FFx.Db, SQL_GOES, NO_LIMIT);
end;

procedure TDLV170InferLibraryTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV170InferLibraryTest.GoTarget(const pVar, pTarget: string);
begin
  Assert.AreEqual(pTarget, CellOf(FRows, 'rcv', pVar, 'tgt'));
end;

{ TDLV170DfmForwardTest }

procedure TDLV170DfmForwardTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v170extb2');
  FFx.CopyFixture(FIXTURE_ROOT + 'dfmfwd', 'src');
  TTwinKit.Eng(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', NO_LIBRARY]);
  FRows:= TTwinKit.Sql(FFx, FFx.Db, SQL_LINKS, NO_LIMIT);
end;

procedure TDLV170DfmForwardTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV170DfmForwardTest.LinkOf(const pObject: string): string;
begin
  Result:= CellOf(FRows, 'obj', pObject, 'link');
end;

procedure TDLV170DfmForwardTest.F1_RootLinksFullDeclaration;
begin
  Assert.AreEqual('uFwdForm.TFwdForm', LinkOf('FwdForm'));
end;

procedure TDLV170DfmForwardTest.F2_ChildrenLinkFields;
begin
  Assert.AreEqual('uFwdForm.TFwdForm.Button1', LinkOf('Button1'));
  Assert.AreEqual('uFwdForm.TFwdForm.Panel1', LinkOf('Panel1'));
  Assert.AreEqual('uFwdForm.TFwdForm.Inner1', LinkOf('Inner1'));
end;

procedure TDLV170DfmForwardTest.F3_NoFieldNoLink;
begin
  Assert.AreEqual('', LinkOf('Orphan'));
  Assert.AreEqual('', LinkOf('Button9'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170InferTest);
  TDUnitX.RegisterTestFixture(TDLV170InferLibraryTest);
  TDUnitX.RegisterTestFixture(TDLV170DfmForwardTest);

end.
