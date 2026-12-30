unit DLT.V311ansipar.Engine;

/// <summary>2.11 ANSIPAR311: an index of files and names outside the ANSI code page, made and asked by the program.</summary>
/// <remarks>Category v311ansipar.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Each test indexes a small project of its own.</summary>
  [TestFixture]
  [Category('v311ansipar')]
  TDLV311EngineTest = class
  strict private
    FWork: string;
    procedure MakeIndex(const pLetters: string);
    function Cell(const pSql: string): string;
    function DbPath: string;
  public
    /// <summary>Makes the folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A path: the size of each file is noted, the include list and the regions name the real file, and a routine whose body
    /// stands in an include is one symbol, not two.</summary>
    /// <param name="pLetters">Letters of the folder, the files and the names, \uXXXX.</param>
    [Test]
    [TestCase('Cyrillic', '\u041D\u0441')]
    [TestCase('Greek', '\u03A9\u03BC')]
    [TestCase('umlaut', '\u00D6\u00DF')]
    [TestCase('ASCII', 'Ab')]
    procedure Paths_AreStored(const pLetters: string);
    /// <summary>A name: the dependency graph around it and the concept search find it.</summary>
    /// <param name="pLetters">Letters of the names, \uXXXX.</param>
    [Test]
    [TestCase('Cyrillic', '\u041D\u0441')]
    [TestCase('Greek', '\u03A9\u03BC')]
    [TestCase('umlaut', '\u00D6\u00DF')]
    [TestCase('ASCII', 'Ab')]
    procedure Names_AreFound(const pLetters: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir;

const
  { %0:s = the letters, ~ = a line end }
  LIB_TEXT = 'unit Unit%0:s;~interface~procedure Host%0:s;~implementation~{$I Body%0:s.inc}~end.~';
  INC_TEXT = '{$IFDEF DEBUG}~procedure Host%0:s;~begin~end;~{$ELSE}~procedure Host%0:s;~begin~  Exit;~end;~{$ENDIF}~';
  USE_TEXT = 'unit Use;~interface~procedure Go;~implementation~uses Unit%0:s;~procedure Go;~begin~  Host%0:s;~end;~end.~';
  DPR_TEXT = 'program App;~uses~  Unit%0:s in ''Unit%0:s.pas'',~  Use in ''Use.pas'';~begin~  Go;~end.~';
  DPROJ_TEXT = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">~<PropertyGroup><MainSource>App.dpr</MainSource>' +
    '<Config Condition="''$(Config)''==''''">Debug</Config><Platform Condition="''$(Platform)''==''''">Win32</Platform></PropertyGroup>~<ItemGroup>~' +
    '<DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>~' +
    '<DCCReference Include="Unit%0:s.pas"/>~<DCCReference Include="Use.pas"/>~</ItemGroup>~</Project>~';

function Letters(const pText: string): string;
begin
  Result:= pText;
  for var Found: TMatch in TRegEx.Matches(pText, '\\u([0-9A-Fa-f]{4})') do
    Result:= Result.Replace(Found.Value, Char(StrToInt('$' + Found.Groups[1].Value)));
end;

procedure TDLV311EngineTest.Setup;
begin
  FWork:= TDLWorkDir.New('v311ansipar');
end;

procedure TDLV311EngineTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLV311EngineTest.DbPath: string;
begin
  Result:= TPath.Combine(FWork, 'a.sqlite');
end;

procedure TDLV311EngineTest.MakeIndex(const pLetters: string);
var
  Folder: string;

  procedure Put(const pName, pText: string);
  begin
    TFile.WriteAllText(TPath.Combine(Folder, pName), Format(pText, [pLetters]).Replace('~', #13#10), TEncoding.UTF8);
  end;

begin
  Folder:= TPath.Combine(FWork, 'P' + pLetters);
  TDirectory.CreateDirectory(Folder);
  Put('Unit' + pLetters + '.pas', LIB_TEXT);
  Put('Body' + pLetters + '.inc', INC_TEXT);
  Put('Use.pas', USE_TEXT);
  Put('App.dpr', DPR_TEXT);
  Put('App.dproj', DPROJ_TEXT);
  var Run: TDLRunResult:= TDLEngine.Run(['index', '--project', TPath.Combine(Folder, 'App.dproj'), '--db', DbPath, '--library-db', 'none'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
end;

{ The only cell of a statement, letters outside ASCII included. }
function TDLV311EngineTest.Cell(const pSql: string): string;
begin
  var Run: TDLRunResult:= TDLEngine.Run(['sql', '--db', DbPath, '--query', pSql, '--json'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  var Found: TMatch:= TRegEx.Match(Run.StdOut, '"rows"\s*:\s*\[\s*\[\s*"?([^"\]]*?)"?\s*\]');
  Assert.IsTrue(Found.Success, Run.StdOut);
  Result:= Letters(Found.Groups[1].Value);
end;

procedure TDLV311EngineTest.Paths_AreStored(const pLetters: string);
begin
  var Name: string:= Letters(pLetters);
  MakeIndex(Name);
  Assert.AreEqual('0', Cell('SELECT COUNT(*) FROM files WHERE size IS NULL'), 'files without a size');
  Assert.AreEqual('1', Cell('SELECT COUNT(*) FROM pp_inc_variants v JOIN files f ON f.path = v.inc_path'), 'the regions name the file');
  Assert.AreEqual('1', Cell('SELECT COUNT(*) FROM schema_meta m JOIN files f ON instr(m.value, f.path) > 0 WHERE m.key LIKE ''file_includes:%'''), 'the include list names the file');
  Assert.AreEqual('Unit' + Name + '.Host' + Name, Cell('SELECT group_concat(qualified_name) FROM symbols WHERE name LIKE ''Host%'''), 'one symbol');
end;

procedure TDLV311EngineTest.Names_AreFound(const pLetters: string);
begin
  var Name: string:= Letters(pLetters);
  MakeIndex(Name);
  var Graph: TDLRunResult:= TDLEngine.Run(['graph', '--name', 'Unit' + Name, '--db', DbPath], FWork);
  Assert.Contains(Graph.StdOut, '"Use"', False, Graph.Both);
  var Search: TDLRunResult:= TDLEngine.Run(['query', '--concept', 'Host' + Name, '--db', DbPath], FWork);
  Assert.Contains(Search.StdOut, '[name]', False, Search.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311EngineTest);

end.
