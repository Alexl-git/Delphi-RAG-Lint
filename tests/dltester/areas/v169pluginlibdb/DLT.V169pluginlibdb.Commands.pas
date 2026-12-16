unit DLT.V169pluginlibdb.Commands;

/// <summary>1.69 PLUGIN-LIBDB: the IDE commands that ask the engine about a NAME pass the platform library beside the
/// project index. Covers the command lines the plugin builds (Find Unit for Symbol, Ancestors of Type, Type at Cursor,
/// the Reports caret lookup, Rename's caret lookup), the engine answering for TStringList through exactly those lines,
/// and typeat's JSON when `signature` holds a double quote.</summary>
/// <remarks>Fixture: PlMain uses Classes; the one-unit library holds TPersistent, TStrings and TStringList. Category
/// v169pluginlibdb.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The command lines and what the engine answers for them.</summary>
  [TestFixture]
  [Category('v169pluginlibdb')]
  TDLV169PluginLibDbTest = class
  strict private
    FFx: TC4Fx;
    FIndexExit: Integer;
    function RunTail(const pTail: string): string;
    function TypeAtJson(const pLibraryDb: string; pCol: Integer): string;
  public
    /// <summary>Indexes PlMain and a one-unit library, once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>--db arguments: project then library; none for an empty or repeated library.</summary>
    [Test] procedure D1_DbArgsShape;
    /// <summary>Find Unit for Symbol finds TStringList's unit with the library, and not without it.</summary>
    [Test] procedure F1_FindUnitSeesTheLibrary;
    /// <summary>Ancestors of Type lists TStringList's chain with the library, and not without it.</summary>
    [Test] procedure A1_AncestorsSeesTheLibrary;
    /// <summary>Type at Cursor on a TStringList field names the library class with the library, and not without it.</summary>
    [Test] procedure T1_TypeAtSeesTheLibrary;
    /// <summary>typeat --format json parses when `signature` holds a double quote, and gives it back whole.</summary>
    [Test] procedure J1_QuoteInSignatureIsEscaped;
    /// <summary>Descendants of Type lists a library class derived from TStringList with the library, and not without it.</summary>
    [Test] procedure E1_DescendantsSeesTheLibrary;
    /// <summary>For a project type the descendants rows with the library are the rows without it: none lost, none doubled.</summary>
    [Test] procedure E2_DescendantsOfProjectTypeUnchanged;
    /// <summary>The plugin sources build those commands through the shared builders and the existing library resolver.</summary>
    [Test] procedure S1_PluginUsesTheBuilders;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common,
  DragLint.Plugin.ReportText;

const
  MAIN = 'src\PlMain.pas';
  FIELD_LINE = 4;      // 1-based line of `FList: TStringList;` in the fixture
  FIELD_COL = 33;      // a column inside TStringList on that line
  QUOTE_LINE = 6;      // `procedure Quote(const A: string = 'say "hi"');`
  QUOTE_COL = 14;      // a column inside Quote
  SRC_MAIN = 'unit PlMain;'#13#10 +
    'interface'#13#10 +
    'uses Classes;'#13#10 +
    'type TPlThing = class FList: TStringList;'#13#10 +
    '  public'#13#10 +
    '  procedure Quote(const A: string = ''say "hi"'');'#13#10 +
    '  end;'#13#10 +
    '  TPlList = class(TStringList)'#13#10 +
    '  end;'#13#10 +
    '  TPlKid = class(TPlThing)'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'procedure TPlThing.Quote(const A: string);'#13#10 +
    'begin'#13#10 +
    'end;'#13#10 +
    'end.'#13#10;
  SRC_LIB = 'unit Classes;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TPersistent = class'#13#10 +
    '  end;'#13#10 +
    '  TStrings = class(TPersistent)'#13#10 +
    '  end;'#13#10 +
    '  TStringList = class(TStrings)'#13#10 +
    '  end;'#13#10 +
    '  TLibKid = class(TStringList)'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.'#13#10;

{ TDLV169PluginLibDbTest }

procedure TDLV169PluginLibDbTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169pluginlibdb');
  FFx.Put(MAIN, SRC_MAIN);
  FFx.Put('lib\Classes.pas', SRC_LIB);
  FIndexExit:= TT3.Go(FFx, ['index', FFx.P('lib'), '--db', FFx.P('lib.sqlite'), '--library-db', 'none']).ExitCode;
  FIndexExit:= FIndexExit + TT3.Go(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none']).ExitCode;
end;

procedure TDLV169PluginLibDbTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

/// <summary>Runs a command tail the plugin built (the engine's arguments, every value quoted) and returns stdout + stderr.</summary>
function TDLV169PluginLibDbTest.RunTail(const pTail: string): string;
begin
  var Words: TArray<string>:= nil;
  for var M: TMatch in TRegEx.Matches(pTail, '"([^"]*)"|(\S+)') do
    Words:= Words + [M.Value.Trim(['"'])];
  Result:= TDLProcess.Run(TT3.Exe, Words, FFx.Work).Both;
end;

function TDLV169PluginLibDbTest.TypeAtJson(const pLibraryDb: string; pCol: Integer): string;
begin
  Result:= RunTail(TypeAtCmdTail(FFx.P(MAIN), FIELD_LINE, pCol, FFx.Db, pLibraryDb, 'json'));
end;

procedure TDLV169PluginLibDbTest.D1_DbArgsShape;
begin
  Assert.AreEqual(' --db "p" --db "l"', DbArgsWithLibrary('p', 'l'));
  Assert.AreEqual(' --db "p"', DbArgsWithLibrary('p', ''), 'no library resolved: the project index alone');
  Assert.AreEqual(' --db "p"', DbArgsWithLibrary('p', 'P'), 'the same file twice is one --db');
  Assert.AreEqual('', DbArgsWithLibrary('', ''));
end;

procedure TDLV169PluginLibDbTest.F1_FindUnitSeesTheLibrary;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit codes');
  var Without: string:= RunTail(FindUnitCmdTail('TStringList', FFx.P(MAIN), '', FFx.Db, ''));
  Assert.DoesNotContain(Without, 'Classes.pas', 'control: the project index alone does not know TStringList');
  var Lib: string:= RunTail(FindUnitCmdTail('TStringList', FFx.P(MAIN), '', FFx.Db, FFx.P('lib.sqlite')));
  Assert.Contains(Lib, 'Classes', 'the declaring unit');
end;

procedure TDLV169PluginLibDbTest.A1_AncestorsSeesTheLibrary;
begin
  var Without: string:= RunTail(AncestorsCmdTail('TStringList', FFx.Db, ''));
  Assert.DoesNotContain(Without, 'TPersistent', 'control: the project index alone does not know TStringList');
  var Lib: string:= RunTail(AncestorsCmdTail('TStringList', FFx.Db, FFx.P('lib.sqlite')));
  Assert.Contains(Lib, 'TStrings');
  Assert.Contains(Lib, 'TPersistent');
end;

procedure TDLV169PluginLibDbTest.T1_TypeAtSeesTheLibrary;
begin
  Assert.DoesNotContain(TypeAtJson('', FIELD_COL), '"resolved":"Classes.TStringList"', 'control: no library');
  Assert.Contains(TypeAtJson(FFx.P('lib.sqlite'), FIELD_COL), '"resolved":"Classes.TStringList"');
end;

procedure TDLV169PluginLibDbTest.J1_QuoteInSignatureIsEscaped;
begin
  var Ran: string:= RunTail(TypeAtCmdTail(FFx.P(MAIN), QUOTE_LINE, QUOTE_COL, FFx.Db, FFx.P('lib.sqlite'), 'json'));
  var B: Integer:= Ran.IndexOf('{');
  var E: Integer:= Ran.LastIndexOf('}');
  Assert.IsTrue((B >= 0) and (E > B), 'JSON in the output: ' + Ran);
  var Obj: TJSONValue:= TJSONObject.ParseJSONValue(Ran.Substring(B, E - B + 1));
  try
    Assert.IsNotNull(Obj, 'the output parses as JSON: ' + Ran);
    var Sig: string:= Obj.GetValue<string>('signature', '');
    Assert.Contains(Sig, 'say "hi"', 'the signature comes back whole, quote included');
  finally
    Obj.Free;
  end;
end;

procedure TDLV169PluginLibDbTest.E1_DescendantsSeesTheLibrary;
begin
  var Without: string:= RunTail(DescendantsCmdTail('TStringList', FFx.Db, ''));
  Assert.DoesNotContain(Without, 'TLibKid', 'control: the project index alone does not hold the library descendants');
  var Lib: string:= RunTail(DescendantsCmdTail('TStringList', FFx.Db, FFx.P('lib.sqlite')));
  Assert.Contains(Lib, 'TLibKid', 'the library descendant');
  Assert.Contains(Lib, 'TPlList', 'the project descendant stays');
end;

procedure TDLV169PluginLibDbTest.E2_DescendantsOfProjectTypeUnchanged;
begin
  var Without: string:= RunTail(DescendantsCmdTail('TPlThing', FFx.Db, '')).Trim;
  var Lib: string:= RunTail(DescendantsCmdTail('TPlThing', FFx.Db, FFx.P('lib.sqlite'))).Trim;
  Assert.Contains(Without, 'TPlKid', 'control: the project row is there');
  Assert.AreEqual(Without, Lib, 'same rows with the library: none lost, none doubled');
end;

procedure TDLV169PluginLibDbTest.S1_PluginUsesTheBuilders;
begin
  var Plugin: string:= TDLPaths.Repo('src\delphi-plugin');
  var Editor: string:= TFile.ReadAllText(TPath.Combine(Plugin, 'DragLint.Plugin.Editor.pas'));
  var Reports: string:= TFile.ReadAllText(TPath.Combine(Plugin, 'DragLint.Plugin.Reports.pas'));
  Assert.IsTrue(TRegEx.IsMatch(Editor, 'FindUnitCmdTail\(Sym, Pas, DLApplyArg\(Apply\), Db, DLExistingLibraryDb\)'), 'Find Unit for Symbol');
  Assert.IsTrue(TRegEx.IsMatch(Editor, 'AncestorsCmdTail\(T, Db, DLExistingLibraryDb\)'), 'Ancestors of Type');
  Assert.IsTrue(TRegEx.IsMatch(Editor, 'DescendantsCmdTail\(T, Db, DLExistingLibraryDb\)'), 'Descendants of Type');
  Assert.IsTrue(TRegEx.IsMatch(Editor, 'TypeAtCmdTail\(Pas, Row, ColN, Db, DLExistingLibraryDb, ''text''\)'), 'Type at Cursor');
  Assert.IsTrue(TRegEx.IsMatch(Editor, 'TypeAtCmdTail\(FileName, Line \+ 1, Col \+ 1, ProjDb, LibraryDb, ''json''\)'), 'Rename caret lookup');
  Assert.IsTrue(TRegEx.IsMatch(Reports, 'TypeAtCmdTail\(pInFile, pView.Position.Row, pView.Position.Column, Db, DLExistingLibraryDb, ''json''\)'), 'Reports caret lookup');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169PluginLibDbTest);

end.
