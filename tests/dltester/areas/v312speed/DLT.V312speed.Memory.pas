unit DLT.V312speed.Memory;

/// <summary>The parse trees of a lint run lie in a heap of their own and leave the process after each project-wide pass (2.12).</summary>
/// <remarks>Judged by the line DRAGLINT_PROFILE writes after a pass: what the process holds then and the most it ever held. The rule
/// parses every unit and finds nothing here, so what remains is not findings.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Generated units of about 100 KB each, indexed once for all tests.</summary>
  [TestFixture]
  [Category('v312speed')]
  TDLTV312MemoryTest = class
  strict private
    FWork: string;
    function Path(const pName: string): string;
    function Lint(const pHeap, pRules: string; const pMore: TArray<string>; const pDb: string = 'm.sqlite'): string;
    class function KeptOfPeak(const pStdErr: string): Double;
  public
    /// <summary>Writes the units and indexes them.</summary>
    [SetupFixture] procedure Setup;
    /// <summary>Deletes the work folder.</summary>
    [TearDownFixture] procedure TearDown;
    /// <summary>After the pass that parsed every unit of src\lint this process holds less than KEPT_PART of the most it held; with
    /// DRAGLINT_TS_HEAP=0 it holds more. Generated units are too regular for the second half: their blocks all leave.</summary>
    [Test]
    procedure TreesLeaveWithTheirHeap;
    /// <summary>The same for a scan process of --jobs 2: its line comes before the one of the parent.</summary>
    [Test]
    procedure ScanProcessGivesTreesBackAfterAPass;
    /// <summary>The report is the same byte for byte with DRAGLINT_TS_HEAP=0, the way of 2.11.</summary>
    [Test]
    procedure FindingsEqualWithOwnHeap;
    /// <summary>Once the parser library holds a block of the Delphi memory manager there is no heap for it any more.</summary>
    [Test]
    procedure OwnHeapIsRefusedAfterTheFirstBlock;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  TreeSitter,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.UnderLoad,
  DLT.WorkDir;

const
  UNITS      = 40;
  ROUTINES   = 500; { many small routines: their trees lie between blocks of others, as in real sources }
  DB         = 'm.sqlite';
  REAL_DB    = 'lint.sqlite';
  PASS_RULE  = 'repeated-type-switch'; { its pass is project-rules }
  FOUND_RULE = 'unused-local,repeated-type-switch';
  KEPT_PART  = 0.23; { src\lint: 0.16 with the heap, 0.31 without it }

function TDLTV312MemoryTest.Path(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLTV312MemoryTest.Setup;
begin
  FWork:= TDLWorkDir.New('v312speed-memory');
  TDirectory.CreateDirectory(Path('src'));
  for var U: Integer:= 1 to UNITS do
  begin
    var Text: TStringBuilder:= TStringBuilder.Create;
    try
      Text.AppendFormat('unit M%d;'#13#10'interface'#13#10, [U]);
      for var N: Integer:= 1 to ROUTINES do Text.AppendFormat('function Get%d_%d(X: Integer): Integer;'#13#10, [U, N]);
      Text.Append('implementation'#13#10);
      for var N: Integer:= 1 to ROUTINES do
        Text.AppendFormat('function Get%d_%d(X: Integer): Integer;'#13#10'var'#13#10'  I, V, Unused: Integer;'#13#10'begin'#13#10'  V := X * %1:d + 1;'#13#10 +
          '  for I := 0 to X do'#13#10'    V := V + (I mod 3) * (X - I);'#13#10'  Result := V;'#13#10'end;'#13#10, [U, N]);
      Text.Append('end.'#13#10);
      TFile.WriteAllText(Path(Format('src\M%d.pas', [U])), Text.ToString, TEncoding.ASCII);
    finally
      Text.Free;
    end;
  end;
  var R: TDLRunResult:= TDLEngine.Run(['index', Path('src'), '--db', Path(DB), '--library-db', 'none'], FWork);
  Assert.AreEqual(0, R.ExitCode, 'index: ' + R.StdErr);
end;

procedure TDLTV312MemoryTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ stdout, then stderr, with a line of its own between them. }
function TDLTV312MemoryTest.Lint(const pHeap, pRules: string; const pMore: TArray<string>; const pDb: string): string;
begin
  SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
  SetEnvironmentVariable('DRAGLINT_TEST_KEPT_TREES_MB', '0');
  SetEnvironmentVariable('DRAGLINT_TS_HEAP', PChar(pHeap));
  try
    var R: TDLRunResult:= TDLEngine.Run(TArray<string>.Create('lint-all', '--db', Path(pDb), '--library-db', 'none', '--no-reindex', '--no-stand-down',
      '--no-budget', '--json', '--enable', pRules, '--rule', pRules) + pMore, FWork);
    Assert.IsTrue(R.ExitCode in [0, 1], 'lint-all: ' + R.StdErr);
    Result:= R.StdOut + #10'== stderr'#10 + R.StdErr;
  finally
    SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
    SetEnvironmentVariable('DRAGLINT_TEST_KEPT_TREES_MB', nil);
    SetEnvironmentVariable('DRAGLINT_TS_HEAP', nil);
  end;
end;

{ The first line about the pass: what is held after it, as a part of the most that was held. }
class function TDLTV312MemoryTest.KeptOfPeak(const pStdErr: string): Double;
begin
  var M: TMatch:= TRegEx.Match(pStdErr, 'memory after project-rules: private (\d+) MB, most so far (\d+) MB');
  Assert.IsTrue(M.Success, 'no memory line for the pass: ' + pStdErr);
  Assert.IsTrue(M.Groups[2].Value.ToInteger > 100, 'control: the pass parsed the units: ' + M.Value);
  Result:= M.Groups[1].Value.ToInteger / M.Groups[2].Value.ToInteger;
end;

procedure TDLTV312MemoryTest.TreesLeaveWithTheirHeap;
begin
  var R: TDLRunResult:= TDLEngine.Run(['index', TDLPaths.Repo('src\lint'), '--db', Path(REAL_DB), '--library-db', 'none'], FWork);
  Assert.AreEqual(0, R.ExitCode, 'index: ' + R.StdErr);
  { one look at the memory at the end of the pass: on a full machine it was red once (2.19) and green alone }
  Assert.AreEqual('', TDLUnderLoad.Measure('memory given back after a pass',
    function: string
    begin
      var Own: Double:= KeptOfPeak(Lint('1', PASS_RULE, ['--jobs', '1'], REAL_DB));
      var Old: Double:= KeptOfPeak(Lint('0', PASS_RULE, ['--jobs', '1'], REAL_DB));
      Result:= if Own >= KEPT_PART then Format('%.2f of the most is still held', [Own])
        else if Old < KEPT_PART then Format('control: only %.2f is held without the heap too, so this test shows nothing', [Old]) else '';
    end));
end;

procedure TDLTV312MemoryTest.ScanProcessGivesTreesBackAfterAPass;
begin
  var Kept: Double:= KeptOfPeak(Lint('1', PASS_RULE, ['--jobs', '2']));
  Assert.IsTrue(Kept < KEPT_PART, Format('%.2f of the most is still held', [Kept]));
end;

procedure TDLTV312MemoryTest.FindingsEqualWithOwnHeap;
begin
  var Own: string:= Lint('1', FOUND_RULE, ['--jobs', '1']);
  var Old: string:= Lint('0', FOUND_RULE, ['--jobs', '1']);
  Own:= Own.Substring(0, Own.IndexOf(#10'== stderr'));
  Old:= Old.Substring(0, Old.IndexOf(#10'== stderr'));
  Assert.Contains(Own, 'unused-local', 'control: something is found');
  Assert.IsTrue(Own = Old, 'the reports differ');
end;

procedure TDLTV312MemoryTest.OwnHeapIsRefusedAfterTheFirstBlock;
begin
  var Parser: TTSParser:= TTSParser.Create;
  try
    Assert.IsFalse(UseOwnHeapForTrees, 'the parser has a block of the Delphi memory manager');
  finally
    Parser.Free; { freed on the side it came from: a wrong side raises EInvalidPointer }
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312MemoryTest);

end.