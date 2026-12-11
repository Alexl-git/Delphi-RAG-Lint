unit DLT.V169resa.Index;

/// <summary>1.69 EXT169-RES-A, index route: L-OPAQUE (a) + FACTS-REF-3 -- an inline var initialised from a
/// lone value identifier (`var R := AObj;`) takes that value's declared type (TCallResolver.DecideInlineInitType),
/// read back from a fresh folder index of tests\fixtures\v169\res_a_inline_alias (engine in-process).</summary>
/// <remarks>Two classes declare DoIt, so a certain edge to TResA.DoIt / TResB.DoIt and a ref_types row for the
/// receiver R exist only when R is typed. P* = positive control green on 1.68.3, X* = the contract
/// (RED on 1.68.3: no edge, no ref_types row). Category v169resa.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Inline var typed from a lone value initializer.</summary>
  [TestFixture]
  [Category('v169resa')]
  TDLV169ResAInlineAliasTest = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FCalls: TTwinRows;
    FTypes: TTwinRows;
    FSrc: TArray<string>;
    function Bad(const pMarker, pWantTarget, pWantType: string): string;
  public
    /// <summary>Indexes tests\fixtures\v169\res_a_inline_alias once and reads call edges + receiver ref_types.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Instrument: the index ran and four call refs read back.</summary>
    [Test] procedure RA_I1_Indexed;
    /// <summary>P1: `var R: TResB := AObj; R.DoIt` -- certain edge to TResB.DoIt, receiver typed TResB.</summary>
    [Test] procedure RA_P1_TypedInline;
    /// <summary>X1: `var R := AObj` (parameter of type TResA) -- certain edge to TResA.DoIt, receiver typed TResA.</summary>
    [Test] procedure RA_X1_FromParam;
    /// <summary>X2: `var R := L` (local of type TResB) -- certain edge to TResB.DoIt, receiver typed TResB.</summary>
    [Test] procedure RA_X2_FromLocal;
    /// <summary>X3: `var R := FObj` (field of type TResA) -- certain edge to TResA.DoIt, receiver typed TResA.</summary>
    [Test] procedure RA_X3_FromField;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  SQL_LIMIT_ALL = '0';
  CONF_CERTAIN = 'certain';
  CALL_REFS = 4;

{ TDLV169ResAInlineAliasTest }

procedure TDLV169ResAInlineAliasTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169resa-inl');
  FFx.CopyFixture('tests\fixtures\v169\res_a_inline_alias');
  FSrc:= TFile.ReadAllLines(FFx.P('uResAInline.pas'));
  FRc:= TTwinKit.Eng(FFx, ['index', FFx.Work, '--db', FFx.Db, '--library-db', 'none']).ExitCode;
  FCalls:= TTwinKit.Sql(FFx, FFx.Db,
    'SELECT r.start_line AS l, COALESCE(t.qualified_name, '''') AS tgt, COALESCE(ce.confidence, '''') AS conf ' +
    'FROM refs r LEFT JOIN call_edges ce ON ce.ref_id = r.id LEFT JOIN symbols t ON t.id = ce.target_symbol_id ' +
    'WHERE r.kind = ''call'' AND r.name_text = ''DoIt''', SQL_LIMIT_ALL);
  FTypes:= TTwinKit.Sql(FFx, FFx.Db,
    'SELECT r.start_line AS l, t.type_qname AS ty FROM ref_types t JOIN refs r ON r.id = t.ref_id WHERE r.name_text = ''R''',
    SQL_LIMIT_ALL);
end;

procedure TDLV169ResAInlineAliasTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ '' when the marker line has one DoIt call with a certain edge to pWantTarget and one ref_types row of type
  pWantType for its receiver R; else what was found. }
function TDLV169ResAInlineAliasTest.Bad(const pMarker, pWantTarget, pWantType: string): string;
begin
  Result:= '';
  var Ln:= IntToStr(TTwinKit.LineOf(FSrc, pMarker));
  var C:= FCalls.Idx(['l', Ln]);
  if (Length(C) <> 1) or (FCalls.Cell(C[0], 'tgt') <> pWantTarget) or (FCalls.Cell(C[0], 'conf') <> CONF_CERTAIN) then
    Result:= 'edge@' + Ln + ' calls=' + IntToStr(Length(C)) +
      (if Length(C) = 1 then ' tgt=''' + FCalls.Cell(C[0], 'tgt') + ''' conf=' + FCalls.Cell(C[0], 'conf') else '') + '; ';
  var T:= FTypes.Idx(['l', Ln]);
  if (Length(T) <> 1) or (FTypes.Cell(T[0], 'ty') <> pWantType) then
    Result:= Result + 'ref_types@' + Ln + ' rows=' + IntToStr(Length(T)) +
      (if Length(T) = 1 then ' ty=' + FTypes.Cell(T[0], 'ty') else '');
end;

procedure TDLV169ResAInlineAliasTest.RA_I1_Indexed;
begin
  Assert.AreEqual(0, FRc, 'index exit code');
  Assert.AreEqual(CALL_REFS, FCalls.Count, 'DoIt call refs read back');
end;

procedure TDLV169ResAInlineAliasTest.RA_P1_TypedInline;
begin
  var Why:= Bad('ra-typed', 'uResAInline.TResB.DoIt', 'uResAInline.TResB');
  Assert.IsTrue(Why = '', Why);
end;

procedure TDLV169ResAInlineAliasTest.RA_X1_FromParam;
begin
  var Why:= Bad('ra-param', 'uResAInline.TResA.DoIt', 'uResAInline.TResA');
  Assert.IsTrue(Why = '', Why);
end;

procedure TDLV169ResAInlineAliasTest.RA_X2_FromLocal;
begin
  var Why:= Bad('ra-local', 'uResAInline.TResB.DoIt', 'uResAInline.TResB');
  Assert.IsTrue(Why = '', Why);
end;

procedure TDLV169ResAInlineAliasTest.RA_X3_FromField;
begin
  var Why:= Bad('ra-field', 'uResAInline.TResA.DoIt', 'uResAInline.TResA');
  Assert.IsTrue(Why = '', Why);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ResAInlineAliasTest);

end.