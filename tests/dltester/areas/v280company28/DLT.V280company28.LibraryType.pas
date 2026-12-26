unit DLT.V280company28.LibraryType;

/// <summary>2.8 SILENT28. A type of the library stays known to is-always-true and unsafe-typecast-without-is when the library
/// has its name twice, and when a unit of the project that the file does not use has a class of that name.</summary>
/// <remarks>The project alone was silent in a development build of 2.8; the project with the stranger is the general case.
/// Category v280company28.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One small project, linted with and without the unit nobody uses.</summary>
  [TestFixture]
  [Category('v280company28')]
  TDLTV280LibraryTypeTest = class
  strict private
    FFx: TC4Fx;
    function Lint(const pName: string; const pFolders: TArray<string>): string;
  public
    /// <summary>Copies the units and indexes the library.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the fixture folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The project has no type of the name.</summary>
    [Test] procedure OnlyTheLibraryHasTheName;
    /// <summary>The project has one, in a unit the file does not use.</summary>
    [Test] procedure AStrangerHasTheNameToo;
    /// <summary>with-hides-outer-symbol: the members of the project's own class count, not those of a library class of its
    /// name.</summary>
    [Test] procedure ALibraryNamesakeAddsNoMembers;
  end;

implementation

uses
  System.StrUtils,
  System.SysUtils;

const
  AREA = 'v280company28';
  FIXTURE = 'tests\dltester\areas\v280company28\fixture';
  RULES = 'is-always-true,unsafe-typecast-without-is';

{ Indexes the folders as one project; the rules that report, one name per rule. }
function TDLTV280LibraryTypeTest.Lint(const pName: string; const pFolders: TArray<string>): string;
begin
  var Db: string:= FFx.P(pName + '\app.sqlite');
  ForceDirectories(ExtractFilePath(Db));
  for var Folder: string in pFolders do
    FFx.CopyFixture(FIXTURE + '\' + Folder, pName + '\src');
  FFx.Run(['index', FFx.P(pName + '\src'), '--db', Db, '--library-db', FFx.P('lib\library.sqlite')]);
  var Text: string:= FFx.Run(['lint-all', '--db', Db, '--library-db', FFx.P('lib\library.sqlite'), '--enable', RULES, '--json']).Out;
  Result:= '';
  for var Rule: string in RULES.Split([',']) do
    if ContainsText(Text, '"' + Rule + '"') then Result:= Result + Rule + ' ';
end;

procedure TDLTV280LibraryTypeTest.SetupFixture;
begin
  FFx:= TC4Fx.Create(AREA);
  FFx.CopyFixture(FIXTURE + '\library', 'library');
  ForceDirectories(FFx.P('lib'));
  FFx.Run(['index', FFx.P('library'), '--db', FFx.P('lib\library.sqlite'), '--library-db', 'none']);
end;

procedure TDLTV280LibraryTypeTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLTV280LibraryTypeTest.OnlyTheLibraryHasTheName;
begin
  Assert.AreEqual(RULES.Replace(',', ' '), Lint('alone', ['app']).Trim);
end;

procedure TDLTV280LibraryTypeTest.AStrangerHasTheNameToo;
begin
  Assert.AreEqual(RULES.Replace(',', ' '), Lint('stranger', ['app', 'stranger']).Trim);
end;

procedure TDLTV280LibraryTypeTest.ALibraryNamesakeAddsNoMembers;
begin
  FFx.CopyFixture(FIXTURE + '\caption', 'caption\src');
  var Db: string:= FFx.P('caption\app.sqlite');
  FFx.Run(['index', FFx.P('caption\src'), '--db', Db, '--library-db', FFx.P('lib\library.sqlite')]);
  var Text: string:= FFx.Run(['lint-all', '--db', Db, '--library-db', FFx.P('lib\library.sqlite'), '--rule', 'with-hides-outer-symbol', '--json']).Out;
  Assert.Contains(Text, 'it hides TWiCaption.Name');
  Assert.DoesNotContain(Text, 'TWiCaption.Handle');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280LibraryTypeTest);

end.