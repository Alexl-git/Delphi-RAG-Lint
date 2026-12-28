unit DLT.V312cmdfix.Commands;

/// <summary>rename with attributes above the name, document by unit name.</summary>
/// <remarks>Category v312cmdfix. fixtures\uAttr.pas is a record with attributes on the line of the name and on lines of their own.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>A small project, indexed once per test.</summary>
  [TestFixture]
  [Category('v312cmdfix')]
  TDLTV312CommandsTest = class
  strict private
    FWork: TC4Fx;
    function Rename(const pName: string; const pMore: TArray<string>): TC4Res;
    procedure Index;
  public
    /// <summary>Copies the project and indexes it.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A name with an attribute on a line of its own is renamed at every place; the line of the declaration is the one of the name.</summary>
    [Test]
    [TestCase('field', 'FName;8;4', '|')]
    [TestCase('same line', 'FSame;9;2', '|')]
    [TestCase('two lines, a comment', 'FFirst;13;2', '|')]
    [TestCase('method', 'Go;15;2', '|')]
    [TestCase('property', 'Name;17;2', '|')]
    procedure Rename_AttributeAboveTheName(const pCase: string);
    /// <summary>--apply writes such a rename and the project still compiles.</summary>
    [Test] procedure Rename_IsWritten;
    /// <summary>An index that is older than the file is still refused, and the file keeps its bytes.</summary>
    [Test] procedure Rename_StaleIndexIsRefused;
    /// <summary>--unit takes the name of a unit, with or without .pas, and does what it does for the path.</summary>
    [Test]
    [TestCase('name', 'uAttr', '|')]
    [TestCase('other case', 'UATTR', '|')]
    [TestCase('file name', 'uAttr.pas', '|')]
    procedure Document_UnitByName(const pUnit: string);
    /// <summary>A unit the index does not hold is an error (exit 2), not "0 public decl(s)".</summary>
    [Test] procedure Document_UnknownUnit;
  end;

implementation

uses
  System.RegularExpressions,
  System.SysUtils,
  DLT.T4e.Dcc;

const
  FIXTURES = 'tests\dltester\areas\v312cmdfix\fixtures';
  UNIT_FILE = 'src\uAttr.pas';
  LIBRARY_DB = 'lib.sqlite';
  EDIT_LINE = '(?m)^\s+L\d+:C\d+\s';

procedure TDLTV312CommandsTest.Setup;
begin
  FWork:= TC4Fx.Create('v312cmdfix');
  FWork.CopyFixture(FIXTURES, 'src');
  FWork.Put('lib\uLib.pas', 'unit uLib;'#10'interface'#10'implementation'#10'end.'#10);
  FWork.Run(['index', FWork.P('lib'), '--db', FWork.P(LIBRARY_DB), '--library-db', 'none']);
  Index;
end;

procedure TDLTV312CommandsTest.TearDown;
begin
  FWork.Free;
end;

procedure TDLTV312CommandsTest.Index;
begin
  var Ran: TC4Res:= FWork.Run(['index', '--project', FWork.P('src\P.dproj'), '--db', FWork.Db, '--library-db', 'none']);
  Assert.AreEqual(0, Ran.Code, Ran.Out);
end;

function TDLTV312CommandsTest.Rename(const pName: string; const pMore: TArray<string>): TC4Res;
begin
  Result:= FWork.Run(TArray<string>.Create('rename', '--kind', 'symbol', '--name', 'uAttr.TBox.' + pName, '--to', pName + 'New', '--db', FWork.Db,
    '--library-db', FWork.P(LIBRARY_DB)) + pMore);
end;

procedure TDLTV312CommandsTest.Rename_AttributeAboveTheName(const pCase: string);
begin
  var Parts: TArray<string>:= pCase.Split([';']);
  var Ran: TC4Res:= Rename(Parts[0], ['--plan']);
  Assert.AreEqual(0, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'L' + Parts[1] + ':C', 'the declaration');
  Assert.AreEqual(StrToInt(Parts[2]), TRegEx.Matches(Ran.Out, EDIT_LINE).Count, Ran.Out);
end;

procedure TDLTV312CommandsTest.Rename_IsWritten;
begin
  if not TT4eDcc.Available then Assert.Pass('SKIP: RAD Studio is not installed');
  var Before: string:= FWork.Text(UNIT_FILE);
  var Ran: TC4Res:= Rename('FFirst', ['--project', FWork.P('src\P.dproj'), '--apply', '--no-backup']);
  Assert.AreEqual(0, Ran.Code, Ran.Out);
  Assert.AreEqual(Before.Replace('FFirst', 'FFirstNew'), FWork.Text(UNIT_FILE));
end;

procedure TDLTV312CommandsTest.Rename_StaleIndexIsRefused;
begin
  var Shifted: string:= FWork.Text(UNIT_FILE).Replace('  TBox = record', '  TOther = Integer;'#13#10'  TBox = record');
  FWork.Put(UNIT_FILE, Shifted);
  var Ran: TC4Res:= Rename('FName', ['--project', FWork.P('src\P.dproj'), '--apply', '--no-backup']);
  Assert.AreNotEqual(0, Ran.Code, Ran.Out);
  Assert.AreEqual(Shifted, FWork.Text(UNIT_FILE));
end;

procedure TDLTV312CommandsTest.Document_UnitByName(const pUnit: string);
begin
  var ByPath: TC4Res:= FWork.Run(['document', '--unit', FWork.P(UNIT_FILE), '--db', FWork.Db]);
  Assert.IsFalse(ByPath.Out.Contains('doc: 0 public'), 'control: the path has something to document: ' + ByPath.Out);
  var ByName: TC4Res:= FWork.Run(['document', '--unit', pUnit, '--db', FWork.Db]);
  Assert.AreEqual(ByPath.Code, ByName.Code, ByName.Out);
  Assert.AreEqual(ByPath.Out, ByName.Out);
end;

procedure TDLTV312CommandsTest.Document_UnknownUnit;
begin
  var Ran: TC4Res:= FWork.Run(['document', '--unit', 'uNowhere', '--db', FWork.Db]);
  Assert.AreEqual(2, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'uNowhere');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312CommandsTest);

end.
