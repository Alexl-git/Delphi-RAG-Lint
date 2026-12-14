unit DLT.V169erename.Rows;

/// <summary>1.69 E-RENAME-RESIDUE: twin of the EXT169-PREP runner run_v169_EXT_E_RENAME_RESIDUE.ps1 (branch
/// lane/v169-ext-prep; the runner stays there, no PowerShell test is added here), read back from a fresh lib + proj
/// folder index of tests\fixtures\v169\e_rename_residue (engine in-process).</summary>
/// <remarks>An element reached through a GENERIC container is typed by the container's type argument, whatever the
/// container's name, how the indexed member is written (default subscript, `.Items[]` by name, a method typed by the
/// parameter) or whether the container is the variable's own type or an ancestor (`class(TLibList&lt;TItem&gt;)`).
/// P* = positive controls green on 1.68.3, X* = the contract (CONTRACT.txt row E-RENAME-RESIDUE), RED on 1.68.3.
/// Category v169erename.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>E-RENAME-RESIDUE: `A[i].X`, `A.Items[i].X` and `A.First.X` on a generic container of TItem bind
  /// RrTypes.TItem.X and record the element type RrTypes.TItem (ref_element_types), for project and library
  /// generics, reached directly or through a class deriving from the generic.</summary>
  [TestFixture]
  [Category('v169erename')]
  TDLV169ERenameResidueTest = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FRefs: TTwinRows;
    function Got(pLine: Integer; const pName: string): string;
  public
    /// <summary>Indexes the fixture's lib\ as the library and proj\ against it, once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1-P9: the shapes typed before 1.69 (name-listed RTL / Spring generics by default subscript, own
    /// classes, a library indexed property, arrays, the inherited default property's index-access).</summary>
    [Test] procedure RR_P_Controls;
    /// <summary>X1 / X2: `L.Items[0].X` on TList&lt;TItem&gt; and IList&lt;TItem&gt;, the indexed property by
    /// name.</summary>
    [Test] procedure RR_X1_ItemsByName;
    /// <summary>X3: `ML[0].X`, ML: class(TMyList&lt;TItem&gt;) -- a project generic ancestor.</summary>
    [Test] procedure RR_X3_ProjectGenericAncestor;
    /// <summary>X4: `LL[0].X`, LL: TLibList&lt;TItem&gt; -- a library generic not on any name list.</summary>
    [Test] procedure RR_X4_LibraryGenericOffList;
    /// <summary>X5: `IL[0].X`, IL: class(TLibList&lt;TItem&gt;) -- a library generic ancestor.</summary>
    [Test] procedure RR_X5_LibraryGenericAncestor;
    /// <summary>X6: `L.First.X` -- a library generic method whose result is the type parameter.</summary>
    [Test] procedure RR_X6_GenericMethodResult;
  end;

implementation

uses
  System.SysUtils;

const
  SQL_LIMIT_ALL = '0';
  RR_P1 = 25;         // RrUse.pas lines, as the prep runner's header pins them
  RR_P2 = 26;
  RR_P3 = 27;
  RR_P4 = 28;
  RR_P5 = 29;
  RR_P6 = 30;
  RR_P7 = 31;
  RR_P8 = 32;
  RR_X1 = 33;
  RR_X2 = 34;
  RR_X3 = 35;
  RR_X4 = 36;
  RR_X5 = 37;
  RR_X6 = 38;
  ITEM_X = 'RrTypes.TItem.X|RrTypes.TItem|';

{ TDLV169ERenameResidueTest }

procedure TDLV169ERenameResidueTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169erename');
  FFx.CopyFixture('tests\fixtures\v169\e_rename_residue');
  var Lib:= FFx.P('lib.sqlite');
  FRc:= TTwinKit.Eng(FFx, ['index', FFx.P('lib'), '--db', Lib, '--library-db', 'none']).ExitCode;
  FRc:= FRc + TTwinKit.Eng(FFx, ['index', FFx.P('proj'), '--db', FFx.Db, '--library-db', Lib]).ExitCode;
  FRefs:= TTwinKit.Sql(FFx, FFx.Db,
    'SELECT r.start_line AS l, r.kind AS k, r.name_text AS n, COALESCE(s.qualified_name, '''') AS sym, ' +
    'COALESCE(r.external_target, '''') AS xt, ' +
    'COALESCE((SELECT e.type_qname FROM ref_element_types e WHERE e.ref_id = r.id), '''') AS elem ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE f.path LIKE ''%RrUse.pas'' AND r.kind IN (''member-access'', ''index-access'')', SQL_LIMIT_ALL);
end;

procedure TDLV169ERenameResidueTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

/// <summary>"sym|elem|xt" of the single member-access named pName on RrUse.pas:pLine, or "&lt;n rows&gt;".</summary>
function TDLV169ERenameResidueTest.Got(pLine: Integer; const pName: string): string;
begin
  var Rows:= FRefs.Idx(['l', IntToStr(pLine), 'k', 'member-access', 'n', pName]);
  Result:= if Length(Rows) = 1
           then FRefs.Cell(Rows[0], 'sym') + '|' + FRefs.Cell(Rows[0], 'elem') + '|' + FRefs.Cell(Rows[0], 'xt')
           else '<' + IntToStr(Length(Rows)) + ' rows>';
end;

procedure TDLV169ERenameResidueTest.RR_P_Controls;
begin
  Assert.AreEqual(0, FRc, 'index exit codes');
  Assert.AreEqual(ITEM_X, Got(RR_P1, 'X'), 'P1 L[0].X TList<TItem>');
  Assert.AreEqual(ITEM_X, Got(RR_P2, 'X'), 'P2 SL[0].X IList<TItem>');
  Assert.AreEqual(ITEM_X, Got(RR_P3, 'X'), 'P3 IOL[0].X class(TObjectList<TItem>)');
  Assert.AreEqual(ITEM_X, Got(RR_P4, 'X'), 'P4 CO[0].X own default property');
  Assert.AreEqual(ITEM_X, Got(RR_P5, 'X'), 'P5 CO.Items[0].X own indexed property by name');
  Assert.EndsWith('|LibGen.TLibComponent.Name', Got(RR_P6, 'Name'), 'P6 pO.Components[0].Name external_target');
  Assert.StartsWith('RrDupB.TDup.X|', Got(RR_P7, 'X'), 'P7 DA[0].X last uses wins');
  Assert.StartsWith('RrDupA.TDup.X|', Got(RR_P8, 'X'), 'P8 DQ[0].X unit-qualified element');
  var Ix:= FRefs.Idx(['l', IntToStr(RR_X3), 'k', 'index-access']);
  Assert.AreEqual(1, Integer(Length(Ix)),'P9 one index-access on ML[0]');
  Assert.AreEqual('RrTypes.TMyList.Items', FRefs.Cell(Ix[0], 'sym'), 'P9 ML[0] -> inherited default property');
end;

procedure TDLV169ERenameResidueTest.RR_X1_ItemsByName;
begin
  Assert.AreEqual(ITEM_X, Got(RR_X1, 'X'), 'X1 L.Items[0].X TList<TItem>');
  Assert.AreEqual(ITEM_X, Got(RR_X2, 'X'), 'X2 SL.Items[0].X IList<TItem>');
end;

procedure TDLV169ERenameResidueTest.RR_X3_ProjectGenericAncestor;
begin
  Assert.AreEqual(ITEM_X, Got(RR_X3, 'X'), 'X3 ML[0].X class(TMyList<TItem>)');
end;

procedure TDLV169ERenameResidueTest.RR_X4_LibraryGenericOffList;
begin
  Assert.AreEqual(ITEM_X, Got(RR_X4, 'X'), 'X4 LL[0].X TLibList<TItem>');
end;

procedure TDLV169ERenameResidueTest.RR_X5_LibraryGenericAncestor;
begin
  Assert.AreEqual(ITEM_X, Got(RR_X5, 'X'), 'X5 IL[0].X class(TLibList<TItem>)');
end;

procedure TDLV169ERenameResidueTest.RR_X6_GenericMethodResult;
begin
  Assert.StartsWith('RrTypes.TItem.X|', Got(RR_X6, 'X'), 'X6 L.First.X');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ERenameResidueTest);

end.
