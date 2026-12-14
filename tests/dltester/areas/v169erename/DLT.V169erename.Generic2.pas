unit DLT.V169erename.Generic2;

/// <summary>1.69 E-RENAME-RESIDUE, round 2 (coordinator 2026-12-13): the generic shapes round 1 declined --
/// parameters wrapped in another type, library parents with concrete arguments, generic METHODS and overloads
/// that differ by result -- read back from a fresh lib + proj index of tests\fixtures\v169\e_rename_residue2.</summary>
/// <remarks>Every row asks the single `X` member-access on one RrUse2.pas line: bound means RrTypes2.TItem.X.
/// P* = green before round 2, W* / C* / M* / O* = the round-2 contract (RED before it), N* = must stay unbound
/// (the resolver declines when the argument types do not pick ONE overload). Category v169erename.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Round 2 of E-RENAME-RESIDUE: element / member typing through wrapped parameters, concrete library
  /// parents, generic methods and result-type overloads.</summary>
  [TestFixture]
  [Category('v169erename')]
  TDLV169ERenameGeneric2Test = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FRefs: TTwinRows;
    function SymAt(pLine: Integer): string;
  public
    /// <summary>Indexes the fixture's lib\ as the library and proj\ against it, once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1-P4: TPair field by name, list for-in, list-of-pairs for-in, concrete-parent indexer.</summary>
    [Test] procedure G2_P_Controls;
    /// <summary>W1 / W2: a member typed TArray&lt;T&gt; (`L.ToArray[0]`, `L.List[0]`) -- the element is the
    /// argument.</summary>
    [Test] procedure G2_W1_WrappedArray;
    /// <summary>W3: for-in over TDictionary&lt;string, TItem&gt; -- the element TPair&lt;string, TItem&gt; (the
    /// enumerator's Current typed TPair&lt;K, V&gt;), then `.Value`.</summary>
    [Test] procedure G2_W3_DictionaryPairs;
    /// <summary>C1-C3: a project class deriving from a library generic with a CONCRETE argument --
    /// `FL.Items[0]`, `FL.First`, `BX.Get` (TBoxItem = class(TLibBox&lt;TItem&gt;)).</summary>
    [Test] procedure G2_C1_ConcreteLibraryParent;
    /// <summary>O1-O3: overloads -- `LB.Get(1)` (every overload returns T), `LB.Pick` (parenless: only the
    /// argument-less overload applies), `LB.Peek(1)` (the Integer argument picks the T overload).</summary>
    [Test] procedure G2_O1_OverloadsPicked;
    /// <summary>N1: `LB.Peek(S)` with S: string picks the overload returning string; N2: `LB.Peek(It)` with a class argument picks neither (it never excludes) -- X stays unbound in both.</summary>
    [Test] procedure G2_N1_OverloadPicksOtherResult;
    /// <summary>M1-M4: generic methods -- explicit `LB.Find&lt;TItem&gt;`, `MB.Cast&lt;TItem&gt;` and inferred
    /// `MB.Make(It)`, `LB.Echo(It)` (It: TItem; the result is the method's own parameter).</summary>
    [Test] procedure G2_M1_GenericMethods;
  end;

implementation

uses
  System.SysUtils;

const
  SQL_LIMIT_ALL = '0';
  ITEM_X = 'RrTypes2.TItem.X';
  G2_W1 = 25;         // RrUse2.pas lines
  G2_W2 = 26;
  G2_P1 = 27;
  G2_P2 = 28;
  G2_P3 = 29;
  G2_W3 = 30;
  G2_C1 = 31;
  G2_C2 = 32;
  G2_P4 = 33;
  G2_C3 = 34;
  G2_O1 = 35;
  G2_O2 = 36;
  G2_O3 = 37;
  G2_N1 = 38;
  G2_M1 = 39;
  G2_M2 = 40;
  G2_M3 = 41;
  G2_M4 = 42;
  G2_N2 = 43;

{ TDLV169ERenameGeneric2Test }

procedure TDLV169ERenameGeneric2Test.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169erename2');
  FFx.CopyFixture('tests\fixtures\v169\e_rename_residue2');
  var Lib:= FFx.P('lib.sqlite');
  FRc:= TTwinKit.Eng(FFx, ['index', FFx.P('lib'), '--db', Lib, '--library-db', 'none']).ExitCode;
  FRc:= FRc + TTwinKit.Eng(FFx, ['index', FFx.P('proj'), '--db', FFx.Db, '--library-db', Lib]).ExitCode;
  FRefs:= TTwinKit.Sql(FFx, FFx.Db,
    'SELECT r.start_line AS l, COALESCE(s.qualified_name, '''') AS sym ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE f.path LIKE ''%RrUse2.pas'' AND r.kind = ''member-access'' AND r.name_text = ''X''', SQL_LIMIT_ALL);
end;

procedure TDLV169ERenameGeneric2Test.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

/// <summary>The bound symbol of the single `X` member-access on RrUse2.pas:pLine ('' unbound), or "&lt;n rows&gt;".</summary>
function TDLV169ERenameGeneric2Test.SymAt(pLine: Integer): string;
begin
  var Rows:= FRefs.Idx(['l', IntToStr(pLine)]);
  Result:= if Length(Rows) = 1 then FRefs.Cell(Rows[0], 'sym') else '<' + IntToStr(Length(Rows)) + ' rows>';
end;

procedure TDLV169ERenameGeneric2Test.G2_P_Controls;
begin
  Assert.AreEqual(0, FRc, 'index exit codes');
  Assert.AreEqual(ITEM_X, SymAt(G2_P1), 'P1 P.Value.X');
  Assert.AreEqual(ITEM_X, SymAt(G2_P2), 'P2 for E in L');
  Assert.AreEqual(ITEM_X, SymAt(G2_P3), 'P3 for Q in PL: Q.Value.X');
  Assert.AreEqual(ITEM_X, SymAt(G2_P4), 'P4 FL[0].X');
end;

procedure TDLV169ERenameGeneric2Test.G2_W1_WrappedArray;
begin
  Assert.AreEqual(ITEM_X, SymAt(G2_W1), 'W1 L.ToArray[0].X');
  Assert.AreEqual(ITEM_X, SymAt(G2_W2), 'W2 L.List[0].X');
end;

procedure TDLV169ERenameGeneric2Test.G2_W3_DictionaryPairs;
begin
  Assert.AreEqual(ITEM_X, SymAt(G2_W3), 'W3 for Q2 in D: Q2.Value.X');
end;

procedure TDLV169ERenameGeneric2Test.G2_C1_ConcreteLibraryParent;
begin
  Assert.AreEqual(ITEM_X, SymAt(G2_C1), 'C1 FL.Items[0].X');
  Assert.AreEqual(ITEM_X, SymAt(G2_C2), 'C2 FL.First.X');
  Assert.AreEqual(ITEM_X, SymAt(G2_C3), 'C3 BX.Get.X');
end;

procedure TDLV169ERenameGeneric2Test.G2_O1_OverloadsPicked;
begin
  Assert.AreEqual(ITEM_X, SymAt(G2_O1), 'O1 LB.Get(1).X');
  Assert.AreEqual(ITEM_X, SymAt(G2_O2), 'O2 LB.Pick.X');
  Assert.AreEqual(ITEM_X, SymAt(G2_O3), 'O3 LB.Peek(1).X');
end;

procedure TDLV169ERenameGeneric2Test.G2_N1_OverloadPicksOtherResult;
begin
  Assert.AreEqual('', SymAt(G2_N1), 'N1 LB.Peek(S).X stays unbound');
  Assert.AreEqual('', SymAt(G2_N2), 'N2 LB.Peek(It).X: a class argument picks no overload -- unbound');
end;

procedure TDLV169ERenameGeneric2Test.G2_M1_GenericMethods;
begin
  Assert.AreEqual(ITEM_X, SymAt(G2_M1), 'M1 LB.Find<TItem>.X');
  Assert.AreEqual(ITEM_X, SymAt(G2_M2), 'M2 MB.Cast<TItem>.X');
  Assert.AreEqual(ITEM_X, SymAt(G2_M3), 'M3 MB.Make(It).X');
  Assert.AreEqual(ITEM_X, SymAt(G2_M4), 'M4 LB.Echo(It).X');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ERenameGeneric2Test);

end.
