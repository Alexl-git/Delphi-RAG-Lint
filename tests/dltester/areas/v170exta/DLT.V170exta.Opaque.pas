unit DLT.V170exta.Opaque;

/// <summary>1.70 lane EXT170-A, plan row L-OPAQUE-a2: an inline var (or for-in variable) initialised from a routine
/// whose result is a LIBRARY type, or from a library helper / class method, takes that type.</summary>
/// <remarks>X2 / X4 / X5 / X6 / X12 of the L-OPAQUE contract (tests\fixtures\v169\l_opaque) plus the declines of
/// tests\fixtures\v170\ext_a\a2; the lib folder is indexed as the library. X* = RED before the lane, P* / N* =
/// green before and after. Category v170exta.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Inline vars typed from library and helper results.</summary>
  [TestFixture]
  [Category('v170exta')]
  TDLV170OpaqueTest = class
  strict private
    FOpq: TC4Fx;
    FA2: TC4Fx;
    FOpqRows: TTwinRows;
    FA2Rows: TTwinRows;
    function Target(const pRows: TTwinRows; const pReceiver: string): string;
  public
    /// <summary>Indexes both fixtures (library, then project) and reads the external targets of the member calls.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1 / P2: the declared variables S0 and D0 bind their library members.</summary>
    [Test] procedure A2_P1_DeclaredVars;
    /// <summary>X2: `var Doc := NewDoc;` (parenless project function, library result).</summary>
    [Test] procedure A2_X2_ParenlessLibraryResult;
    /// <summary>X4: `var T := pText.Trim;` (string helper, string result).</summary>
    [Test] procedure A2_X4_HelperResult;
    /// <summary>X5: `for var Part in pText.Split(',') do` (element of a helper's array-alias result).</summary>
    [Test] procedure A2_X5_HelperElement;
    /// <summary>X6: `var W := Make;` (own method, library result).</summary>
    [Test] procedure A2_X6_OwnMethod;
    /// <summary>X12: `var Doc2 := NewDoc2(1);` (call with parens, library result).</summary>
    [Test] procedure A2_X12_CallWithParens;
    /// <summary>X13: `var B := pMaker.Build;` (method of a library class).</summary>
    [Test] procedure A2_X13_LibraryMethod;
    /// <summary>X14: `for var E in Docs do` (parenless own method, array of a library class).</summary>
    [Test] procedure A2_X14_OwnMethodElement;
    /// <summary>N1: overloads of a library method that disagree on the result type leave the var untyped.</summary>
    [Test] procedure A2_N1_OverloadsDisagree;
    /// <summary>N2: the result type's name means LibA.TDup where the function is declared and LibB.TDup at the var: untyped.</summary>
    [Test] procedure A2_N2_NameMeansAnotherType;
  end;

implementation

uses
  System.SysUtils;

const
  NO_LIMIT    = '0';
  T_ADDPAIR   = 'LibStr.TJObj.AddPair';
  T_STARTS    = 'LibStr.TStrHelper.StartsWith';
  T_DOC_ADD   = 'LibA.TDoc.Add';
  LIB_DB      = 'lib.sqlite';

{ Indexes lib\ as the library and proj\ against it, then the member calls with receiver and external target. }
function IndexAndRead(pFx: TC4Fx): TTwinRows;
begin
  TTwinKit.Eng(pFx, ['index', pFx.P('lib'), '--db', pFx.P(LIB_DB), '--library-db', 'none']);
  TTwinKit.Eng(pFx, ['index', pFx.P('proj'), '--db', pFx.Db, '--library-db', pFx.P(LIB_DB)]);
  Result:= TTwinKit.Sql(pFx, pFx.Db, 'SELECT r.receiver_text AS rcv, COALESCE(r.external_target, '''') AS tgt FROM refs r ' +
    'WHERE r.kind = ''call'' AND r.receiver_text <> ''''', NO_LIMIT);
end;

{ TDLV170OpaqueTest }

procedure TDLV170OpaqueTest.SetupFixture;
begin
  FOpq:= TC4Fx.Create('v170exta4');
  FOpq.CopyFixture('tests\fixtures\v169\l_opaque');
  FOpqRows:= IndexAndRead(FOpq);
  FA2:= TC4Fx.Create('v170exta5');
  FA2.CopyFixture('tests\fixtures\v170\ext_a\a2');
  FA2Rows:= IndexAndRead(FA2);
end;

procedure TDLV170OpaqueTest.TearDownFixture;
begin
  FreeAndNil(FOpq);
  FreeAndNil(FA2);
end;

{ The external target of the one member call on pReceiver; '(no single call)' when there is not exactly one. }
function TDLV170OpaqueTest.Target(const pRows: TTwinRows; const pReceiver: string): string;
begin
  var R: TArray<Integer>:= pRows.Idx(['rcv', pReceiver]);
  Result:= if Length(R) = 1 then pRows.Cell(R[0], 'tgt') else '(no single call)';
end;

procedure TDLV170OpaqueTest.A2_P1_DeclaredVars;
begin
  Assert.AreEqual(T_STARTS, Target(FOpqRows, 'S0'));
  Assert.AreEqual(T_ADDPAIR, Target(FOpqRows, 'D0'));
end;

procedure TDLV170OpaqueTest.A2_X2_ParenlessLibraryResult;
begin
  Assert.AreEqual(T_ADDPAIR, Target(FOpqRows, 'Doc'));
end;

procedure TDLV170OpaqueTest.A2_X4_HelperResult;
begin
  Assert.AreEqual(T_STARTS, Target(FOpqRows, 'T'));
end;

procedure TDLV170OpaqueTest.A2_X5_HelperElement;
begin
  Assert.AreEqual(T_STARTS, Target(FOpqRows, 'Part'));
end;

procedure TDLV170OpaqueTest.A2_X6_OwnMethod;
begin
  Assert.AreEqual(T_ADDPAIR, Target(FOpqRows, 'W'));
end;

procedure TDLV170OpaqueTest.A2_X12_CallWithParens;
begin
  Assert.AreEqual(T_ADDPAIR, Target(FOpqRows, 'Doc2'));
end;

procedure TDLV170OpaqueTest.A2_X13_LibraryMethod;
begin
  Assert.AreEqual(T_DOC_ADD, Target(FA2Rows, 'A'));
  Assert.AreEqual(T_DOC_ADD, Target(FA2Rows, 'B'));
end;

procedure TDLV170OpaqueTest.A2_X14_OwnMethodElement;
begin
  Assert.AreEqual(T_DOC_ADD, Target(FA2Rows, 'E'));
end;

procedure TDLV170OpaqueTest.A2_N1_OverloadsDisagree;
begin
  Assert.AreEqual('', Target(FA2Rows, 'C'));
end;

procedure TDLV170OpaqueTest.A2_N2_NameMeansAnotherType;
begin
  Assert.AreEqual('', Target(FA2Rows, 'D'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170OpaqueTest);

end.
