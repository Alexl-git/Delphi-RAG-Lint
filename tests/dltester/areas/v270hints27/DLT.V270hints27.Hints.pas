unit DLT.V270hints27.Hints;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The engine's hints: verbs typed one level wrong, and how to renew a stale index.</summary>
  [TestFixture]
  [Category('v270hints27')]
  TDLTV270Hints27Test = class
  strict private
    FWork: string;
    function Path(const pName: string): string;
    procedure MakeProject;
    procedure IndexAndTouch(const pArgs: array of string);
  public
    /// <summary>A scratch folder with a project that has a .dpr only.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A top-level verb typed after query is named; an unknown word gets no hint; exit code 2.</summary>
    [Test] procedure QuerySubcommand_NamesTopVerb;
    /// <summary>A query subcommand typed as a command is named; exit code 2.</summary>
    [Test] procedure Command_NamesQuerySubcommand;
    /// <summary>The stale note of a .dpr-only project index names that .dpr, no placeholder.</summary>
    [Test] procedure StaleNote_DprOnly;
    /// <summary>The stale note of an index a manifest section writes names that section.</summary>
    [Test] procedure StaleNote_ManifestSection;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine;

const
  UNIT_TEXT = 'unit U1;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  DPR_TEXT  = 'program App;'#13#10'uses'#13#10'  U1 in ''U1.pas'';'#13#10'begin'#13#10'end.'#13#10;

function TDLTV270Hints27Test.Path(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLTV270Hints27Test.Setup;
begin
  FWork:= TPath.Combine(TPath.GetTempPath, 'dlt-hints27-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(FWork);
end;

procedure TDLTV270Hints27Test.TearDown;
begin
  TDirectory.Delete(FWork, True);
end;

procedure TDLTV270Hints27Test.MakeProject;
begin
  TFile.WriteAllText(Path('U1.pas'), UNIT_TEXT, TEncoding.ASCII);
  TFile.WriteAllText(Path('App.dpr'), DPR_TEXT, TEncoding.ASCII);
end;

procedure TDLTV270Hints27Test.IndexAndTouch(const pArgs: array of string);
begin
  var Run: TDLRunResult:= TDLEngine.Run(pArgs, FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  TFile.SetLastWriteTime(Path('U1.pas'), Now + 1);
end;

procedure TDLTV270Hints27Test.QuerySubcommand_NamesTopVerb;
begin
  MakeProject;
  IndexAndTouch(['index', '--project', Path('App.dpr'), '--db', Path('a.sqlite')]);
  var Run: TDLRunResult:= TDLEngine.Run(['query', 'find-callees', '--name', 'X', '--db', Path('a.sqlite')], FWork);
  Assert.AreEqual(2, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, 'did you mean: drag-lint find-callees');
  Run:= TDLEngine.Run(['query', 'nonsense', '--db', Path('a.sqlite')], FWork);
  Assert.AreEqual(2, Run.ExitCode, Run.Both);
  Assert.DoesNotContain(Run.Both, 'did you mean');
end;

procedure TDLTV270Hints27Test.Command_NamesQuerySubcommand;
begin
  var Run: TDLRunResult:= TDLEngine.Run(['find-callers', '--name', 'X'], FWork);
  Assert.AreEqual(2, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, 'did you mean: drag-lint query find-callers');
end;

procedure TDLTV270Hints27Test.StaleNote_DprOnly;
begin
  MakeProject;
  IndexAndTouch(['index', '--project', Path('App.dpr'), '--db', Path('a.sqlite')]);
  var Run: TDLRunResult:= TDLEngine.Run(['query', '--name', 'U1', '--db', Path('a.sqlite')], FWork);
  Assert.Contains(Run.StdErr, 'index --project "' + Path('App.dpr') + '" --db "' + Path('a.sqlite') + '"');
  Assert.DoesNotContain(Run.StdErr, '<file.dproj>');
end;

procedure TDLTV270Hints27Test.StaleNote_ManifestSection;
begin
  MakeProject;
  TFile.WriteAllText(Path('.drag-lint.json'), '{"indexes":{"sections":[{"name":"HintSec","db":"sec.sqlite","include":["App.dpr"]}]}}', TEncoding.ASCII);
  IndexAndTouch(['index', '--all', '--only', 'HintSec']);
  var Run: TDLRunResult:= TDLEngine.Run(['query', '--name', 'U1', '--db', Path('sec.sqlite')], FWork);
  Assert.Contains(Run.StdErr, 'drag-lint index --all --only HintSec');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV270Hints27Test);

end.