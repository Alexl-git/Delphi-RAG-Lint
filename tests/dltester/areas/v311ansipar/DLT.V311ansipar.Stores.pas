unit DLT.V311ansipar.Stores;

/// <summary>2.11 ANSIPAR311: the small stores beside the index keep and find texts outside the ANSI code page.</summary>
/// <remarks>Category v311ansipar.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Each test makes its files in a folder of its own.</summary>
  [TestFixture]
  [Category('v311ansipar')]
  TDLV311StoresTest = class
  strict private
    FWork: string;
  public
    /// <summary>Makes the folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The language server's type facts: path, name and a signature with a string constant.</summary>
    /// <param name="pText">The letters, \uXXXX.</param>
    /// <param name="pCodePage">The ANSI code page of the simulated machine.</param>
    [Test]
    [TestCase('Cyrillic', '\u041D\u0441,1252')]
    [TestCase('Greek', '\u03A9\u03BC,1252')]
    [TestCase('an emoji', '\uD83D\uDE00,1252')]
    [TestCase('umlaut on a Russian machine', '\u00D6\u00DF,1251')]
    procedure TypeFacts_KeepLetters(const pText: string; pCodePage: Integer);
    /// <summary>A setting of a field repository, and a VARCHAR column of it read through the reader of an index.</summary>
    /// <param name="pText">The letters, \uXXXX.</param>
    [Test]
    [TestCase('Cyrillic', '\u041D\u0441')]
    [TestCase('Greek', '\u03A9\u03BC')]
    [TestCase('an emoji', '\uD83D\uDE00')]
    procedure FieldRepository_KeepsLetters(const pText: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DRagLint.LSP.TypeFacts,
  DRagLint.LSP.TypeFactsStore,
  DRagLint.Storage.FileMembership,
  DLT.WorkDir;

{ \uXXXX in the text of a TestCase }
function Letters(const pText: string): string;
begin
  Result:= pText;
  for var Found: TMatch in TRegEx.Matches(pText, '\\u([0-9A-Fa-f]{4})') do
    Result:= Result.Replace(Found.Value, Char(StrToInt('$' + Found.Groups[1].Value)));
end;

procedure TDLV311StoresTest.Setup;
begin
  FWork:= TDLWorkDir.New('v311ansipar');
end;

procedure TDLV311StoresTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV311StoresTest.TypeFacts_KeepLetters(const pText: string; pCodePage: Integer);
begin
  var Text: string:= Letters(pText);
  var Fact: TTypeFact:= Default(TTypeFact);
  Fact.FilePath:= 'C:\' + Text + '\U.pas';
  Fact.Line:= 1;
  Fact.Col:= 1;
  Fact.Name:= 'Go' + Text;
  Fact.Signature:= 'const A: string = ''' + Text + '''';
  var Before: Integer:= DefaultSystemCodePage;
  SetMultiByteConversionCodePage(pCodePage);
  try
    var Store: TTypeFactsStore:= TTypeFactsStore.Create(TPath.Combine(FWork, 'a.typefacts.sqlite'));
    try
      Store.Put(Fact);
      Store.SetMeta('config_path', Fact.FilePath);
      var Read: TTypeFact;
      Assert.IsTrue(Store.Find(Fact.FilePath, 1, 1, Read), 'found by its path');
      Assert.AreEqual(Fact.FilePath, Read.FilePath);
      Assert.AreEqual(Fact.Name, Read.Name);
      Assert.AreEqual(Fact.Signature, Read.Signature);
      Assert.AreEqual(Fact.FilePath, Store.GetMeta('config_path'));
    finally
      Store.Free;
    end;
  finally
    SetMultiByteConversionCodePage(Before);
  end;
end;

procedure TDLV311StoresTest.FieldRepository_KeepsLetters(const pText: string);
begin
  var Text: string:= Letters(pText);
  var Path: string:= TPath.Combine(FWork, 'a.repo');
  CreateRepository(Path);
  var Repo: TFDConnection:= OpenRepository(Path, False);
  try
    SetRepoMeta(Repo, 'k' + Text, Text);
    Assert.AreEqual(Text, GetRepoMeta(Repo, 'k' + Text));
    Repo.ExecSQL('CREATE TABLE v(x VARCHAR(20))');  // dl:ok sql-table-without-primary-key@ed65 -- scratch table of the test
    Repo.ExecSQL('INSERT INTO v VALUES (''' + Text + ''')');  // dl:ok sql-injection-concat@3681 -- a literal on purpose: the read side is tested alone
  finally
    Repo.Free;
  end;
  var Reader: TFDConnection:= TFDConnection.Create(nil);
  try
    ConnectReadOnly(Reader, Path);
    var Query: TFDQuery:= TFDQuery.Create(nil);
    try
      Query.Connection:= Reader;
      Query.Open('SELECT x FROM v');
      Assert.AreEqual(Text, Query.Fields[0].AsString);
    finally
      Query.Free;
    end;
  finally
    Reader.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311StoresTest);

end.
