unit DLT.V169ShowGraph.LibraryDbArg;

/// <summary>1.69.1: `index --library-db` refuses a path that is no file (a folder, a missing file) with one ERROR line
/// and exit 2 before anything is written; `none` and an existing library index still work. Every other verb that
/// takes --library-db refuses a folder the same way.</summary>
/// <remarks>One tiny library and one tiny project, indexed in-process. Category v169showgraph.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The --library-db argument check.</summary>
  [TestFixture]
  [Category('v169showgraph')]
  TDLV169LibraryDbArgTest = class
  strict private
    FWork: string;
    FApp: string;
    FDb: string;
    FLib: string;
    procedure CheckIndexRefuses(const pLib, pTag: string);
    procedure CheckVerbRefuses(const pVerb, pArgs, pLib: string);
  public
    /// <summary>Writes the sources, builds the library index and the project index.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index --library-db &lt;folder&gt;: exit 2, the folder named, no database written.</summary>
    [Test] procedure IndexRefusesAFolder;
    /// <summary>index --library-db &lt;missing file&gt;: the same refusal.</summary>
    [Test] procedure IndexRefusesAMissingFile;
    /// <summary>A bad path behind a good one is refused too: the flag is repeatable.</summary>
    [Test] procedure IndexRefusesABadSecondLibrary;
    /// <summary>`none`, in any case, still means no library.</summary>
    [Test] procedure IndexTakesNone;
    /// <summary>An existing library index, absolute or by its bare file name in the working folder, is still opened.</summary>
    [Test] procedure IndexTakesALibraryFile;
    /// <summary>The other verbs that read --library-db refuse a folder.</summary>
    [Test]
    [TestCase('lint', 'lint,$')]
    [TestCase('lint-all', 'lint-all,')]
    [TestCase('cycles', 'cycles,')]
    [TestCase('implementors', 'implementors,--target|IFoo')]
    [TestCase('find-callees', 'find-callees,--qname|uapp.AppRun')]
    [TestCase('context', 'context,--task|modify uapp.AppRun')]
    procedure OtherVerbsRefuseAFolder(const pVerb, pArgs: string);
    /// <summary>The verbs that read a library name a missing library file: lint, cycles, implementors and warm-rule-cache
    /// ignored it, find-callees and context ended in a SQLite error.</summary>
    [Test]
    [TestCase('lint', 'lint,$')]
    [TestCase('cycles', 'cycles,')]
    [TestCase('implementors', 'implementors,--target|IFoo')]
    [TestCase('warm-rule-cache', 'warm-rule-cache,')]
    [TestCase('find-callees', 'find-callees,--qname|uapp.AppRun')]
    [TestCase('context', 'context,--task|modify uapp.AppRun')]
    procedure ReadersNameAMissingFile(const pVerb, pArgs: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir;

const
  LIB_FLAG  = '--library-db';
  LIB_NONE  = 'none';
  LIB_FILE  = 'lib.sqlite';
  EXIT_USAGE= 2;

procedure TDLV169LibraryDbArgTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v169-libdb-arg');
  FApp:= TPath.Combine(FWork, 'app');
  var LibSrc:= TPath.Combine(FWork, 'libsrc');
  TDirectory.CreateDirectory(FApp);
  TDirectory.CreateDirectory(LibSrc);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(LibSrc, 'ulib.pas'), '''
      unit ulib;

      interface

      procedure LibRun;

      implementation

      procedure LibRun;
      begin
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FApp, 'uapp.pas'), '''
      unit uapp;

      interface

      procedure AppRun;

      implementation

      uses
        ulib;

      procedure AppRun;
      begin
        LibRun;
      end;

      end.
      ''');
  FLib:= TPath.Combine(FWork, LIB_FILE);
  FDb:= TPath.Combine(FWork, 'app.sqlite');
  Assert.AreEqual(0, TDLEngine.Run(['index', LibSrc, '--db', FLib, LIB_FLAG, LIB_NONE, '--quiet'], FWork).ExitCode);
  Assert.AreEqual(0, TDLEngine.Run(['index', FApp, '--db', FDb, LIB_FLAG, LIB_NONE, '--quiet'], FWork).ExitCode);
end;

procedure TDLV169LibraryDbArgTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV169LibraryDbArgTest.CheckIndexRefuses(const pLib, pTag: string);
begin
  var Db:= TPath.Combine(FWork, pTag + '.sqlite');
  var R:= TDLEngine.Run(['index', FApp, '--db', Db, LIB_FLAG, pLib], FWork);
  Assert.AreEqual(EXIT_USAGE, R.ExitCode, R.Both);
  Assert.IsTrue(R.StdErr.Contains('ERROR: index: --library-db') and R.StdErr.Contains(pLib), R.StdErr);
  Assert.IsFalse(TFile.Exists(Db), 'nothing written');
  { positive control: a valid --library-db DOES write its index, so 'nothing written' above is the refusal }
  var OkDb:= TPath.Combine(FWork, pTag + '-ok.sqlite');
  Assert.AreEqual(0, TDLEngine.Run(['index', FApp, '--db', OkDb, LIB_FLAG, FLib], FWork).ExitCode, 'control: valid library indexes');
  Assert.IsTrue(TFile.Exists(OkDb), 'control: the index file is written');
end;

procedure TDLV169LibraryDbArgTest.IndexRefusesAFolder;
begin
  CheckIndexRefuses(FApp, 'folder');
end;

procedure TDLV169LibraryDbArgTest.IndexRefusesAMissingFile;
begin
  CheckIndexRefuses(TPath.Combine(FWork, 'no-such-library.sqlite'), 'missing');
end;

procedure TDLV169LibraryDbArgTest.IndexRefusesABadSecondLibrary;
begin
  var Db:= TPath.Combine(FWork, 'second.sqlite');
  var R:= TDLEngine.Run(['index', FApp, '--db', Db, LIB_FLAG, FLib, LIB_FLAG, FApp], FWork);
  Assert.AreEqual(EXIT_USAGE, R.ExitCode, R.Both);
  Assert.IsFalse(TFile.Exists(Db), 'nothing written');
end;

procedure TDLV169LibraryDbArgTest.IndexTakesNone;
begin
  var R:= TDLEngine.Run(['index', FApp, '--db', TPath.Combine(FWork, 'none.sqlite'), LIB_FLAG, 'NONE'], FWork);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.IsFalse(R.StdOut.Contains('+ library-db'), R.StdOut);
  R:= TDLEngine.Run(['index', FApp, '--db', TPath.Combine(FWork, 'lib-ctl.sqlite'), LIB_FLAG, FLib], FWork);
  Assert.IsTrue(R.StdOut.Contains('+ library-db'), 'control: a real library prints the line, so its absence for NONE is real: ' + R.StdOut);
end;

procedure TDLV169LibraryDbArgTest.IndexTakesALibraryFile;
begin
  for var Lib in [FLib, LIB_FILE] do
  begin
    var R:= TDLEngine.Run(['index', FApp, '--db', TPath.Combine(FWork, 'withlib.sqlite'), LIB_FLAG, Lib], FWork);
    Assert.AreEqual(0, R.ExitCode, R.Both);
    Assert.IsTrue(R.StdOut.Contains('+ library-db ' + Lib), R.Both);
  end;
end;

procedure TDLV169LibraryDbArgTest.CheckVerbRefuses(const pVerb, pArgs, pLib: string);
var
  Args: TArray<string>;
begin
  { pArgs: the verb's own arguments, '|' between them, '$' = the fixture unit }
  Args:= [pVerb];
  if pArgs <> '' then Args:= Args + pArgs.Replace('$', TPath.Combine(FApp, 'uapp.pas')).Split(['|']);
  var R:= TDLEngine.Run(Args + ['--db', FDb, LIB_FLAG, pLib], FWork);
  Assert.AreEqual(EXIT_USAGE, R.ExitCode, R.Both);
  Assert.IsTrue(R.StdErr.Contains('ERROR: ' + pVerb + ': --library-db') and R.StdErr.Contains(pLib), R.Both);
end;

procedure TDLV169LibraryDbArgTest.OtherVerbsRefuseAFolder(const pVerb, pArgs: string);
begin
  CheckVerbRefuses(pVerb, pArgs, FApp);
end;

procedure TDLV169LibraryDbArgTest.ReadersNameAMissingFile(const pVerb, pArgs: string);
begin
  CheckVerbRefuses(pVerb, pArgs, TPath.Combine(FWork, 'no-such-library.sqlite'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169LibraryDbArgTest);

end.
