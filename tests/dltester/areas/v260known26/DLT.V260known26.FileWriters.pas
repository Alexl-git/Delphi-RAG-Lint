unit DLT.V260known26.FileWriters;

/// <summary>KNOWN26 item 7: a routine whose only file work is a SysUtils / Windows writer has the `file system` touch.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>symbol_facts.touches of one routine with one statement.</summary>
  [TestFixture]
  [Category('v260known26')]
  TDLTV260FileWritersTest = class
  public
    /// <summary>A writer, bare or qualified by its unit; also beside a path-text call.</summary>
    /// <param name="pStatement">The one statement of the routine.</param>
    [TestCase('ForceDirectories', 'ForceDirectories(S);')]
    [TestCase('CreateDir', 'if CreateDir(S) then S := '''';')]
    [TestCase('DeleteFile', 'DeleteFile(S);')]
    [TestCase('RenameFile', 'RenameFile(TPath.Combine(S; S); S);')]
    [TestCase('Qualified', 'System.SysUtils.DeleteFile(S);')]
    procedure Writer_Touches(const pStatement: string);
    /// <summary>Control: an object's own method, a call without arguments, path text and a query touch nothing.</summary>
    /// <param name="pStatement">The one statement of the routine.</param>
    [TestCase('ObjectMethod', 'O.DeleteFile(S);')]
    [TestCase('NoArguments', 'CreateDir;')]
    [TestCase('PathText', 'S := TPath.Combine(S; S);')]
    [TestCase('Other', 'S := Trim(S);')]
    procedure Other_TouchesNothing(const pStatement: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.V260known26.Common;

{ A test-case text cannot hold a comma: the statements write ';' between two arguments. }
procedure CheckTouches(const pStatement, pExpected: string);
begin
  var Dir: string:= TDLWorkDir.New('v260kfw');
  var Db: string:= TPath.Combine(Dir, 'x.sqlite');
  WriteSource(TPath.Combine(Dir, 'src\Fw.pas'), UnitText('Fw', '  ' + pStatement.Replace('; S', ', S') + CRLF, 'Go(O: TStore; S: string)'));
  EngineExits(0, Dir, ['index', TPath.Combine(Dir, 'src'), '--db', Db, '--library-db', 'none']);
  var R: TDLProcResult:= EngineExits(0, Dir, ['sql', '--db', Db, '--json', '--query',
    'SELECT coalesce(f.touches, '''') AS t FROM symbols s LEFT JOIN symbol_facts f ON f.symbol_id = s.id WHERE s.name = ''Go''']);
  Assert.IsTrue(TRegEx.IsMatch(R.StdOut, '"rows"\s*:\s*\[\s*\[\s*"' + TRegEx.Escape(pExpected) + '"\s*\]'), R.Both);
end;

procedure TDLTV260FileWritersTest.Writer_Touches(const pStatement: string);
begin
  CheckTouches(pStatement, 'file system|');
end;

procedure TDLTV260FileWritersTest.Other_TouchesNothing(const pStatement: string);
begin
  CheckTouches(pStatement, '');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV260FileWritersTest);

end.