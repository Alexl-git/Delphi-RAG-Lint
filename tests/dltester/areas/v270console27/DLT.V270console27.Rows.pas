unit DLT.V270console27.Rows;

/// <summary>DRagLint.Console.Results: the answers of usages, find-callers and find-callees as rows that name their symbol and an absolute file.</summary>
/// <remarks>The texts are answers of engine 2.6.0, shortened.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Pure cases, no window.</summary>
  [TestFixture]
  [Category('v270console27')]
  TDLTV270Console27RowsTest = class
  public
    /// <summary>usages --json is one object with a list per kind of use: every use is a row that names its kind.</summary>
    [Test] procedure Usages_EveryUseIsARow;
    /// <summary>A usages answer without a use still is a list (of the declaration), not an error.</summary>
    [Test] procedure Usages_OnlyTheDeclaration;
    /// <summary>A caller row shows who calls, and opens by the full path, not the bare file name.</summary>
    [Test] procedure Callers_NameTheCallerAndTheFullPath;
    /// <summary>A callee row shows its name; it has no file.</summary>
    [Test] procedure Callees_NameTheTarget;
    /// <summary>A uses-audit row shows the unit, the verdict and the section, with its line.</summary>
    [Test] procedure UsesAudit_Row;
    /// <summary>Another object is no list (positive control).</summary>
    [Test] procedure OtherObjects_AreNoList;
  end;

implementation

uses
  DRagLint.Console.Results;

const
  USAGES = '{ "name": "Draw", "scope": "symbol", "declarations": [ {"kind": "method", "qname": "U.TShape.Draw", "file": "C:\\w\\U.pas", "line": 6} ],'
    + ' "reads": [ ], "writes": [ {"file": "C:\\w\\V.pas", "line": 9, "col": 1} ], "calls": [ {"file": "C:\\w\\U.pas", "line": 23, "resolution": "exact"},'
    + ' {"file": "C:\\w\\V.pas", "line": 31, "resolution": "exact"} ], "databases": [ "C:\\w\\a.sqlite" ] }';

procedure TDLTV270Console27RowsTest.Usages_EveryUseIsARow;
var
  Rows: TDLResultSet;
begin
  Assert.IsTrue(ParseResultRows(USAGES, Rows), 'a list');
  Assert.AreEqual(4, Integer(Length(Rows.Rows)), 'declaration, write, two calls; the databases are no use');
  Assert.AreEqual('kind', Rows.Columns[0]);
  Assert.AreEqual('declaration', Rows.Rows[0].Cells[0]);
  Assert.AreEqual('write', Rows.Rows[1].Cells[0]);
  Assert.AreEqual('call', Rows.Rows[3].Cells[0]);
  Assert.AreEqual('C:\w\V.pas', Rows.Rows[3].FileName);
  Assert.AreEqual(31, Rows.Rows[3].Line);
end;

procedure TDLTV270Console27RowsTest.Usages_OnlyTheDeclaration;
var
  Rows: TDLResultSet;
begin
  Assert.IsTrue(ParseResultRows('note: x'#10'{ "name": "A", "declarations": [ {"qname": "U.A", "file": "U.pas", "line": 2} ], "calls": [ ] }', Rows));
  Assert.AreEqual(1, Integer(Length(Rows.Rows)));
end;

procedure TDLTV270Console27RowsTest.Callers_NameTheCallerAndTheFullPath;
var
  Rows: TDLResultSet;
begin
  Assert.IsTrue(ParseResultRows('[ {"caller_qname": "U.Hello", "file": "U.pas", "target_qname": "U.TShape.Draw", "line": 23, "caller_line": 9,'
    + ' "path": "C:\\w\\U.pas", "resolution": "exact"} ]', Rows));
  Assert.AreEqual('caller_qname', Rows.Columns[0]);
  Assert.AreEqual('U.Hello', Rows.Rows[0].Cells[0]);
  Assert.AreEqual('C:\w\U.pas', Rows.Rows[0].FileName);
  Assert.AreEqual(23, Rows.Rows[0].Line);
end;

procedure TDLTV270Console27RowsTest.Callees_NameTheTarget;
var
  Rows: TDLResultSet;
begin
  Assert.IsTrue(ParseResultRows('[ {"target_qname": "U.TShape.Draw", "confidence": "certain", "resolution": "exact"} ]', Rows));
  Assert.AreEqual('U.TShape.Draw', Rows.Rows[0].Cells[0]);
  Assert.AreEqual('', Rows.Rows[0].FileName);
end;

procedure TDLTV270Console27RowsTest.UsesAudit_Row;
var
  Rows: TDLResultSet;
begin
  Assert.IsTrue(ParseResultRows('[{"unit":"SysUtils","verdict":"unused","section":"implementation","line":141}]', Rows));
  Assert.AreEqual('SysUtils', Rows.Rows[0].Cells[0]);
  Assert.AreEqual('unused', Rows.Rows[0].Cells[1]);
  Assert.AreEqual('implementation', Rows.Rows[0].Cells[2]);
  Assert.AreEqual(141, Rows.Rows[0].Line);
end;

procedure TDLTV270Console27RowsTest.OtherObjects_AreNoList;
var
  Rows: TDLResultSet;
begin
  Assert.IsFalse(ParseResultRows('{ "file": "U.pas", "line": 3 }', Rows));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV270Console27RowsTest);

end.