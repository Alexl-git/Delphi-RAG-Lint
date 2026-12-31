unit DLT.V315liblink.LibraryLink;

/// <summary>"libraryResolve": "a section name or a path", and the warning about missing listed units that looks into the library first.</summary>
/// <remarks>Category v315liblink. One private engine copy with its own drag-lint.json on scratch folders; the library index is built
/// from the sample, never a real one. The indexes are built once for the fixture.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A small Delphi 5 style program and a folder section that is its library.</summary>
  [TestFixture]
  [Category('v315liblink')]
  TDLTV315LibraryLinkTest = class
  strict private
    FRoot : string;
    FExe  : string; { the engine copy whose manifest names libraries }
    FPlain: string; { the engine copy without the string form, for the tests of the warning alone }
    FOut  : string;
    FDpr  : string;
    FLibDb: string;
    function Run(const pArgs: array of string; out pCode: Integer): string;
    function IndexProject(const pDb: string; const pMore: array of string): string;
    function Bound(const pDb: string): Int64;
  public
    /// <summary>Writes the sample and the engine copy and builds the library index.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: without a library every listed unit without a file is warned about.</summary>
    [Test] procedure NoLibraryWarnsAllThree;
    /// <summary>With --library-db a unit of that library is not missing; a unit nobody has still is.</summary>
    [Test] procedure LibraryDbUnitIsNotMissing;
    /// <summary>A unit whose file is in the library with no symbols is not called missing: found, but not readable.</summary>
    [Test] procedure UnitWithoutSymbolsHasItsOwnWording;
    /// <summary>The dry run says the same as the run.</summary>
    [Test] procedure DryRunLooksIntoTheLibraryToo;
    /// <summary>index --all of a section that names its library by section name.</summary>
    [Test] procedure SectionNameIsOpenedByIndexAll;
    /// <summary>index --project of the same section, and a query that does not call the answer incomplete.</summary>
    [Test] procedure SectionNameIsOpenedByIndexProject;
    /// <summary>A path, relative to the folder of drag-lint.json.</summary>
    [Test] procedure PathIsOpened;
    /// <summary>A name no section has: an error that lists the known names, for every way to index the section.</summary>
    /// <param name="pArgs">The command, parts separated by a space.</param>
    [Test]
    [TestCase('all', 'index --all --only Wrong')]
    [TestCase('dry run', 'index --all --only Wrong --dry-run')]
    [TestCase('project', 'index --project {dpr} --db {out}\wrong.sqlite')]
    procedure UnknownNameIsAnError(const pArgs: string);
    /// <summary>A named library that was never built leaves the index pending and names its file.</summary>
    [Test] procedure NamedLibraryNotBuiltIsPending;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T4fs12.H2Common;

const
  MISSING = 'unit %s: not found in the project, on its search path or in the library';
  EXT_COUNT = 'select count(*) from refs where external_target is not null and external_target <> ''''';
  NO_SYMBOLS = 'unit lempty: found in the library, but nothing could be read from it';

procedure TDLTV315LibraryLinkTest.SetupFixture;
begin
  FRoot:= TDLWorkDir.New('v315liblink');
  var Lib: string:= TPath.Combine(FRoot, 'lib');
  var App: string:= TPath.Combine(FRoot, 'app');
  FOut:= TPath.Combine(FRoot, 'out');
  for var Folder: string in [Lib, App, FOut] do TDirectory.CreateDirectory(Folder);
  TH12.Ascii(TPath.Combine(Lib, 'lbase.pas'), 'unit lbase;'#10'interface'#10'type'#10'  TLibBase = class'#10'    procedure Hit;'#10'  end;'#10 +
    'implementation'#10'procedure TLibBase.Hit;'#10'begin'#10'end;'#10'end.'#10);
  TH12.Ascii(TPath.Combine(Lib, 'lempty.pas'), '{ nothing here }'#10);
  FDpr:= TPath.Combine(App, 'App.dpr');
  TH12.Ascii(FDpr, 'program App;'#10'uses'#10'  uMain in ''uMain.pas'','#10'  lbase,'#10'  lempty,'#10'  lgone;'#10'begin'#10'end.'#10);
  TH12.Ascii(TPath.Combine(App, 'uMain.pas'), 'unit uMain;'#10'interface'#10'uses lbase;'#10'procedure Run;'#10'implementation'#10'procedure Run;'#10 +
    'var B: TLibBase;'#10'begin'#10'  B := TLibBase.Create;'#10'  B.Hit;'#10'  B.Free;'#10'end;'#10'end.'#10);
  var O: string:= FOut.Replace('\', '/');
  var A: string:= FDpr.Replace('\', '/');
  var Section: string:= '    { "name": "%s", "db": "%s.sqlite", "include": ["' + A + '"], "libraryResolve": "%s" }';
  var Head: string:= '{'#10'  "settings": { "defaultPlatform": "Win32", "maxJobs": 1 },'#10'  "indexes": { "outDir": "' + O + '", "sections": ['#10 +
    '    { "name": "Library-D5", "db": "lib-d5.sqlite", "include": ["' + Lib.Replace('\', '/') + '"] },'#10 +
    '    { "name": "Library-D4", "db": "lib-d4.sqlite", "include": ["' + Lib.Replace('\', '/') + '"] }';
  FPlain:= TH12.NewEngine(TDLPaths.EngineExe, TPath.Combine(FRoot, 'plain'), Head + #10'  ] }'#10'}'#10);
  FExe:= TH12.NewEngine(TDLPaths.EngineExe, TPath.Combine(FRoot, 'eng'), Head + ','#10 +
    Format(Section, ['ByName', 'byname', 'library-d5']) + ','#10 +
    Format(Section, ['ByPath', 'bypath', '../out/lib-d5.sqlite']) + ','#10 +
    Format(Section, ['Wrong', 'wrong', 'Library-D6']) + ','#10 +
    Format(Section, ['NotBuilt', 'notbuilt', 'Library-D4']) + #10 +
    '  ] }'#10'}'#10);
  FLibDb:= TPath.Combine(FOut, 'lib-d5.sqlite');
  var Code: Integer;
  var Text: string:= TH12.Both(FPlain, ['index', '--all', '--only', 'Library-D5'], FRoot, Code);
  Assert.IsTrue((Code = 0) and TFile.Exists(FLibDb), Text);
end;

procedure TDLTV315LibraryLinkTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FRoot);
end;

function TDLTV315LibraryLinkTest.Run(const pArgs: array of string; out pCode: Integer): string;
begin
  Result:= TH12.Both(FExe, pArgs, FRoot, pCode);
end;

function TDLTV315LibraryLinkTest.IndexProject(const pDb: string; const pMore: array of string): string;
begin
  var Args: TArray<string>:= ['index', '--project', FDpr, '--db', TPath.Combine(FOut, pDb)];
  for var More: string in pMore do Args:= Args + [More];
  var Code: Integer;
  Result:= TH12.Both(FPlain, Args, FRoot, Code);
end;

function TDLTV315LibraryLinkTest.Bound(const pDb: string): Int64;
begin
  Result:= TH12.Num(FExe, TPath.Combine(FOut, pDb), EXT_COUNT, FRoot);
end;

procedure TDLTV315LibraryLinkTest.NoLibraryWarnsAllThree;
begin
  var Text: string:= IndexProject('plain.sqlite', []);
  for var Name: string in ['lbase', 'lempty', 'lgone'] do Assert.Contains(Text, Format(MISSING, [Name]));
end;

procedure TDLTV315LibraryLinkTest.LibraryDbUnitIsNotMissing;
begin
  var Text: string:= IndexProject('withlib.sqlite', ['--library-db', FLibDb]);
  Assert.DoesNotContain(Text, Format(MISSING, ['lbase']));
  Assert.Contains(Text, Format(MISSING, ['lgone']));
  Assert.Contains(Text, 'WARNING: 2 unit(s) that the program lists are missing'); { lempty and lgone }
end;

procedure TDLTV315LibraryLinkTest.UnitWithoutSymbolsHasItsOwnWording;
begin
  var Text: string:= IndexProject('empty.sqlite', ['--library-db', FLibDb]);
  Assert.DoesNotContain(Text, Format(MISSING, ['lempty']));
  Assert.Contains(Text, NO_SYMBOLS);
end;

procedure TDLTV315LibraryLinkTest.DryRunLooksIntoTheLibraryToo;
begin
  var Text: string:= IndexProject('dry.sqlite', ['--library-db', FLibDb, '--dry-run']);
  Assert.DoesNotContain(Text, Format(MISSING, ['lbase']));
  Assert.Contains(Text, NO_SYMBOLS);
  Assert.Contains(Text, Format(MISSING, ['lgone']));
end;

procedure TDLTV315LibraryLinkTest.SectionNameIsOpenedByIndexAll;
begin
  var Code: Integer;
  var Text: string:= Run(['index', '--all', '--only', 'ByName'], Code);
  Assert.AreEqual(0, Code, Text);
  Assert.Contains(Text, 'lib-d5.sqlite');
  Assert.DoesNotContain(Text, 'no library index');
  Assert.DoesNotContain(Text, 'PENDING');
  Assert.DoesNotContain(Text, Format(MISSING, ['lbase']));
  Assert.IsTrue(Bound('byname.sqlite') > 0, Text);
end;

procedure TDLTV315LibraryLinkTest.SectionNameIsOpenedByIndexProject;
begin
  var Code: Integer;
  var Text: string:= Run(['index', '--project', FDpr, '--db', TPath.Combine(FOut, 'byname.sqlite')], Code);
  Assert.Contains(Text, 'lib-d5.sqlite');
  Assert.DoesNotContain(Text, 'PENDING');
  Assert.DoesNotContain(Text, Format(MISSING, ['lbase']));
  Assert.IsTrue(Bound('byname.sqlite') > 0, Text);
  var Answer: string:= Run(['query', 'find-callers', '--name', 'Hit', '--db', TPath.Combine(FOut, 'byname.sqlite')], Code);
  Assert.DoesNotContain(Answer, 'INCOMPLETE');
end;

procedure TDLTV315LibraryLinkTest.PathIsOpened;
begin
  var Code: Integer;
  var Text: string:= Run(['index', '--all', '--only', 'ByPath'], Code);
  Assert.AreEqual(0, Code, Text);
  Assert.DoesNotContain(Text, 'PENDING');
  Assert.IsTrue(Bound('bypath.sqlite') > 0, Text);
end;

procedure TDLTV315LibraryLinkTest.UnknownNameIsAnError(const pArgs: string);
begin
  var Args: TArray<string>:= pArgs.Split([' ']);
  for var I: Integer:= 0 to High(Args) do Args[I]:= Args[I].Replace('{dpr}', FDpr).Replace('{out}', FOut);
  var Code: Integer;
  var Text: string:= Run(Args, Code);
  Assert.AreNotEqual(0, Code, Text);
  Assert.Contains(Text, 'Library-D6');
  Assert.Contains(Text, 'Library-D5, Library-D4');
end;

procedure TDLTV315LibraryLinkTest.NamedLibraryNotBuiltIsPending;
begin
  var Code: Integer;
  var Text: string:= Run(['index', '--all', '--only', 'NotBuilt'], Code);
  Assert.AreEqual(0, Code, Text);
  Assert.Contains(Text, 'lib-d4.sqlite');
  Assert.Contains(Text, 'PENDING');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV315LibraryLinkTest);

end.
