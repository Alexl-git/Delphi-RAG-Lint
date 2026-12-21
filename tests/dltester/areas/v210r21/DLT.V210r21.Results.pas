unit DLT.V210r21.Results;

/// <summary>The plain functions behind the console result list: which verbs show a list, and how the --json answer
/// becomes rows. Category v210r21.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DRagLint.Console.Results.</summary>
  [TestFixture]
  [Category('v210r21')]
  TDLTV210R21ResultsTest = class
  public
    /// <summary>Only query, lint, lint-all, usages and impact with a --json token are list verbs.</summary>
    [Test] procedure IsListVerb_CuratedVerbsWithJson;
    /// <summary>Notices before the array are skipped; the columns and the file:line come from the first object.</summary>
    [Test] procedure Parse_SkipsNoticesAndReadsFileLine;
    /// <summary>Text that holds no array is not a result set; an empty array is one with no rows.</summary>
    [Test] procedure Parse_NoArrayAndEmptyArray;
  end;

implementation

uses
  DRagLint.Console.Results;

procedure TDLTV210R21ResultsTest.IsListVerb_CuratedVerbsWithJson;
begin
  Assert.IsTrue(IsListVerb('query --name X --json'), 'query');
  Assert.IsTrue(IsListVerb('query find-callers --name X --db "a b" --json'), 'find-callers');
  Assert.IsTrue(IsListVerb('lint-all --db d --json'), 'lint-all');
  Assert.IsFalse(IsListVerb('query --name X'), 'no --json');
  Assert.IsFalse(IsListVerb('rules --json'), 'verb not curated');
  Assert.IsFalse(IsListVerb(''), 'empty');
end;

procedure TDLTV210R21ResultsTest.Parse_SkipsNoticesAndReadsFileLine;
var
  S: TDLResultSet;
begin
  Assert.IsTrue(ParseResultRows('repository: not configured'#13#10'[{"rule":"r1","severity":"info","file_path":"C:\\a.pas",'
    + '"start_line":7,"message":"m"},{"rule":"r2","severity":"warn","file_path":"C:\\b.pas","start_line":9,"message":"n"}]', S));
  Assert.AreEqual(2, Integer(Length(S.Rows)), 'rows');
  Assert.AreEqual('rule', S.Columns[0]);
  Assert.AreEqual('Line', S.Columns[High(S.Columns)]);
  Assert.AreEqual('C:\b.pas', S.Rows[1].FileName);
  Assert.AreEqual(9, S.Rows[1].Line);
  Assert.AreEqual('n', S.Rows[1].Cells[2]);
end;

procedure TDLTV210R21ResultsTest.Parse_NoArrayAndEmptyArray;
var
  S: TDLResultSet;
begin
  Assert.IsFalse(ParseResultRows('No symbol matched: X', S), 'text');
  Assert.IsTrue(ParseResultRows('[]', S), 'empty array');
  Assert.AreEqual(0, Integer(Length(S.Rows)));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV210R21ResultsTest);

end.