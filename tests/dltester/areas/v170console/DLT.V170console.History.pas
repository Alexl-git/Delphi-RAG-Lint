unit DLT.V170console.History;

/// <summary>The console's memory: commands per project, the last project, a saved output.</summary>
/// <remarks>White-box on DRagLint.Console.History (slice S2-E: the unit; the window wiring is not part of this test).
/// Category v170console.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>History, last project, save output.</summary>
  [TestFixture]
  [Category('v170console')]
  TDLTV170ConsoleHistoryTest = class
  public
    /// <summary>The newest command is first; a repeated command moves up instead of doubling.</summary>
    [Test] procedure Add_NewestFirstNoDuplicate;
    /// <summary>Only the last MAX_HISTORY commands stay, the oldest go.</summary>
    [Test] procedure Add_KeepsTwenty;
    /// <summary>Each project has its own list; the project name ignores case.</summary>
    [Test] procedure Projects_AreSeparate;
    /// <summary>The last project survives a command being added and a file round trip.</summary>
    [Test] procedure LastProject_RoundTrip;
    /// <summary>Empty or damaged state is empty, never an exception.</summary>
    [Test] procedure Damaged_IsEmpty;
    /// <summary>Save output writes the text and replaces an older file.</summary>
    [Test] procedure SaveOutput_WritesAndReplaces;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Console.History,
  DLT.Temp;

procedure TDLTV170ConsoleHistoryTest.Add_NewestFirstNoDuplicate;
var
  S: string;
  L: TArray<string>;
begin
  S := AddCommand('', 'C:\P\a.dproj', 'query --name A');
  S := AddCommand(S, 'C:\P\a.dproj', 'lint x.pas');
  S := AddCommand(S, 'C:\P\a.dproj', 'query --name A');
  L := CommandsOf(S, 'C:\P\a.dproj');
  Assert.AreEqual<Integer>(2, Length(L));
  Assert.AreEqual('query --name A', L[0]);
  Assert.AreEqual('lint x.pas', L[1]);
end;

procedure TDLTV170ConsoleHistoryTest.Add_KeepsTwenty;
var
  S: string;
  I: Integer;
  L: TArray<string>;
begin
  S := '';
  for I := 1 to MAX_HISTORY + 5 do
    S := AddCommand(S, 'p', 'cmd ' + I.ToString);
  L := CommandsOf(S, 'p');
  Assert.AreEqual<Integer>(MAX_HISTORY, Length(L));
  Assert.AreEqual('cmd ' + (MAX_HISTORY + 5).ToString, L[0]);
  Assert.AreEqual('cmd 6', L[High(L)], 'the five oldest are gone');
end;

procedure TDLTV170ConsoleHistoryTest.Projects_AreSeparate;
var
  S: string;
begin
  S := AddCommand('', 'C:\P\A.dproj', 'one');
  S := AddCommand(S, 'C:\P\b.dproj', 'two');
  Assert.AreEqual<Integer>(1, Length(CommandsOf(S, 'C:\P\a.dproj')), 'case ignored');
  Assert.AreEqual('two', CommandsOf(S, 'C:\P\b.dproj')[0]);
  Assert.AreEqual<Integer>(0, Length(CommandsOf(S, 'C:\P\c.dproj')));
end;

procedure TDLTV170ConsoleHistoryTest.LastProject_RoundTrip;
var
  S, F: string;
begin
  F := TPath.Combine(TDLTemp.NewTestDir('V170ConsoleHistory', 'roundtrip'), 'sub\console-history.json');
  S := SetLastProject('', 'C:\P\a.dproj');
  S := AddCommand(S, 'C:\P\a.dproj', 'one');
  S := SetLastProject(S, 'C:\P\b.dproj');
  SaveHistory(F, S);
  S := LoadHistory(F);
  Assert.AreEqual('C:\P\b.dproj', LastProject(S));
  Assert.AreEqual('one', CommandsOf(S, 'C:\P\a.dproj')[0], 'the commands stay');
  Assert.AreEqual('', LoadHistory(F + '.missing'));
  Assert.Contains(HistoryFile, 'console-history.json');
end;

procedure TDLTV170ConsoleHistoryTest.Damaged_IsEmpty;
begin
  Assert.AreEqual('', LastProject('{ not json'));
  Assert.AreEqual('', LastProject('[1,2]'));
  Assert.AreEqual<Integer>(0, Length(CommandsOf('{"projects":5}', 'p')));
  Assert.AreEqual('x', CommandsOf(AddCommand('{ not json', 'p', 'x'), 'p')[0], 'writing over a damaged file works');
end;

procedure TDLTV170ConsoleHistoryTest.SaveOutput_WritesAndReplaces;
var
  F: string;
begin
  F := TPath.Combine(TDLTemp.NewTestDir('V170ConsoleHistory', 'save'), 'out\answer.txt');
  SaveOutput(F, 'first');
  SaveOutput(F, 'line 1'#13#10'line 2');
  Assert.AreEqual('line 1'#13#10'line 2', TFile.ReadAllText(F, TEncoding.UTF8));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV170ConsoleHistoryTest);

end.
