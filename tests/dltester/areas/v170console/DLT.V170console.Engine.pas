unit DLT.V170console.Engine;

/// <summary>The DL Console's engine lookup, resolve-dbs reader, command box and hold notice.</summary>
/// <remarks>White-box on DRagLint.Console.Engine. The hold test points LOCALAPPDATA at a scratch folder: a real
/// hold of the machine is neither read nor written. Category v170console.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Engine location and text helpers.</summary>
  [TestFixture]
  [Category('v170console')]
  TDLTV170ConsoleEngineTest = class
  public
    /// <summary>An engine beside the console wins; the sibling dll-win64 is next.</summary>
    [Test] procedure Locate_BesideThenSibling;
    /// <summary>No engine: '' and the list of paths tried.</summary>
    [Test] procedure Locate_ReportsPathsTried;
    /// <summary>A wrong --engine is not replaced by another engine.</summary>
    [Test] procedure Locate_WrongHintIsNotReplaced;
    /// <summary>The db value is read past a stderr note; garbage gives ''.</summary>
    [Test] procedure Resolve_ReadsDb;
    /// <summary>A project no manifest names gets the path index --project would write.</summary>
    [Test] procedure Resolve_ConventionDb;
    /// <summary>A pasted `drag-lint.exe ...` line and a bare verb give the same arguments.</summary>
    [Test] procedure Command_StripsExeName;
    /// <summary>A live hold is named with its owner; without one the notice is ''.</summary>
    [Test] procedure Hold_NamesOwner;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DRagLint.Console.Engine,
  DRagLint.Core.EngineHold,
  DLT.Temp;

const
  ENGINE_NAME = 'drag-lint.exe';
  HOLD_SECONDS = 60;

function NewDir: string;
begin
  Result := TDLTemp.NewTestDir('V170ConsoleEngine', 'case');
end;

procedure TDLTV170ConsoleEngineTest.Locate_BesideThenSibling;
var
  Root, Home, Sibling: string;
  Tried: TArray<string>;
begin
  Root := NewDir;
  Home := TPath.Combine(Root, 'console');
  Sibling := TPath.Combine(Root, 'dll-win64');
  TDirectory.CreateDirectory(Home);
  TDirectory.CreateDirectory(Sibling);
  TFile.WriteAllText(TPath.Combine(Sibling, ENGINE_NAME), '');
  Assert.AreEqual(TPath.Combine(Sibling, ENGINE_NAME), LocateEngine('', Home, Tried));
  TFile.WriteAllText(TPath.Combine(Home, ENGINE_NAME), '');
  Assert.AreEqual(TPath.Combine(Home, ENGINE_NAME), LocateEngine('', Home, Tried));
end;

procedure TDLTV170ConsoleEngineTest.Locate_ReportsPathsTried;
var
  Home: string;
  Tried: TArray<string>;
begin
  Home := TPath.Combine(NewDir, 'console');
  Assert.AreEqual('', LocateEngine('', Home, Tried));
  Assert.AreEqual(2, Integer(Length(Tried)));
  Assert.AreEqual(TPath.Combine(Home, ENGINE_NAME), Tried[0]);
end;

procedure TDLTV170ConsoleEngineTest.Locate_WrongHintIsNotReplaced;
var
  Home: string;
  Tried: TArray<string>;
begin
  Home := NewDir;
  TFile.WriteAllText(TPath.Combine(Home, ENGINE_NAME), '');
  Assert.AreEqual('', LocateEngine(TPath.Combine(Home, 'nope.exe'), Home, Tried));
  Assert.AreEqual(1, Integer(Length(Tried)));
end;

procedure TDLTV170ConsoleEngineTest.Resolve_ReadsDb;
begin
  Assert.AreEqual('C:\a b\_D-RAG\x.sqlite', DbFromResolveJson(  // dl:ok hardcoded-absolute-path@076f -- REVIEWED 2026-12-16 CONSOLE-S1: sample text, no file access
    'note: something'#13#10'{"project":"C:\\a b\\x.dproj","db":"C:\\a b\\_D-RAG\\x.sqlite","repo":"none"}'#13#10));
  Assert.AreEqual('', DbFromResolveJson('ERROR: no such project'));
  Assert.AreEqual('', DbFromResolveJson('{"project":"x"}'));
end;

procedure TDLTV170ConsoleEngineTest.Resolve_ConventionDb;
begin
  Assert.AreEqual('C:\a b\_D-RAG\My.App.sqlite', ConventionDb('C:\a b\My.App.dproj'));  // dl:ok hardcoded-absolute-path@d6df -- REVIEWED 2026-12-16 CONSOLE-S1: sample text, no file access
end;

procedure TDLTV170ConsoleEngineTest.Command_StripsExeName;
begin
  Assert.AreEqual('lint "a b.pas"', ArgsFromCommandText('  drag-lint.exe lint "a b.pas" '));
  Assert.AreEqual('lint x', ArgsFromCommandText('drag-lint lint'#13#10'x'));
  Assert.AreEqual('lint x', ArgsFromCommandText('lint x'));
  Assert.AreEqual('', ArgsFromCommandText('drag-lint'));
end;

procedure TDLTV170ConsoleEngineTest.Hold_NamesOwner;
var
  Saved, Err: string;
begin
  Saved := GetEnvironmentVariable('LOCALAPPDATA');
  SetEnvironmentVariable('LOCALAPPDATA', PChar(NewDir));
  try
    Assert.AreEqual('', HoldNotice);
    Assert.IsTrue(HoldEngine(HOLD_SECONDS, Err, 'console-test'), Err);
    Assert.Contains(HoldNotice, 'console-test');
  finally
    SetEnvironmentVariable('LOCALAPPDATA', PChar(Saved));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV170ConsoleEngineTest);

end.
