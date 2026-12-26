unit DLT.V240lintjson24.EnableEmpty;

/// <summary>2.4 LINTJSON24 (INBOX lintall-enable-empty-ignores-json): `lint-all --enable '' --json` printed the text report.
/// The Delphi RTL's ParamStr drops an empty argument, so the CLI sees `--enable --json`: the parser took --json as the rule
/// list (output turned to text, exit 0), and `--json --enable ''` died as "Unknown argument: --enable" (exit 3). Now an
/// --enable with no value (end of line, or the next token is a flag) is the empty list and --json is honoured.</summary>
/// <remarks>The tester cannot pass an empty argument (TDLEngine refuses it for the same RTL reason), so each test passes the
/// argv the CLI actually receives: `--enable` followed by `--json`, or last. RED on v2.3.0: T1, T2. T3 is the control
/// (`--enable x --json` unchanged). Category v240lintjson24.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>lint-all with an empty --enable value.</summary>
  [TestFixture]
  [Category('v240lintjson24')]
  TDLV240EnableEmptyTest = class
  strict private
    FDir: string;
    FDb : string;
    function Json(const pArgs: array of string): TArray<string>;
  public
    /// <summary>Copies the lsps4 fixture and indexes it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>`--enable` then `--json`: stdout is a JSON array, exit 0.</summary>
    [Test] procedure T1_EmptyEnableBeforeJsonStaysJson;
    /// <summary>`--json` then a trailing `--enable`: stdout is a JSON array, exit 0 (was exit 3, Unknown argument).</summary>
    [Test] procedure T2_TrailingEnableStaysJson;
    /// <summary>Control: `--enable x --json` still reads x as the list and prints JSON.</summary>
    [Test] procedure T3_ValuedEnableUnchanged;
    /// <summary>--disable then --json: a JSON array (RED on v2.3.0: text output).</summary>
    [Test] procedure T4_EmptyDisableBeforeJsonStaysJson;
    /// <summary>--json then a trailing --disable: a JSON array, no Unknown argument (RED on v2.3.0: exit 3).</summary>
    [Test] procedure T5_TrailingDisableStaysJson;
    /// <summary>Control: --disable x --json unchanged.</summary>
    [Test] procedure T6_ValuedDisableUnchanged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Process,
  DLT.Engine;

const
  FIXTURES = 'tests\fixtures\v220\lsps4';
  F_FILES: array[0..3] of string = ('Typed.pas', 'Reg.pas', 'P.dpr', 'P.dproj');

procedure TDLV240EnableEmptyTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v240lintjson24');
  for var LName: string in F_FILES do
    TFile.Copy(TPath.Combine(TDLPaths.Repo(FIXTURES), LName), TPath.Combine(FDir, LName));
  TDirectory.CreateDirectory(TPath.Combine(FDir, '_D-RAG'));
  TFile.WriteAllText(TPath.Combine(FDir, 'empty.json'), '{}', TEncoding.ASCII);
  FDb:= TPath.Combine(FDir, '_D-RAG\P.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', '--project', TPath.Combine(FDir, 'P.dproj'), '--db', FDb], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'index: ' + R.StdErr);
end;

procedure TDLV240EnableEmptyTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

{ stdout of lint-all with pArgs after the common flags; [stdout, exit code]. }
function TDLV240EnableEmptyTest.Json(const pArgs: array of string): TArray<string>;
begin
  var LArgs: TArray<string>:= ['lint-all', '--db', FDb, '--config', TPath.Combine(FDir, 'empty.json')];
  for var LA: string in pArgs do LArgs:= LArgs + [LA];
  var R: TDLRunResult;
  TDLProcess.PlainDefaults:= True;  { the subject is an --enable without a value: the harness must not give it one }
  try
    R:= TDLEngine.Run(LArgs, FDir);
  finally
    TDLProcess.PlainDefaults:= False;
  end;
  Result:= [R.StdOut.TrimLeft, R.ExitCode.ToString + ' ' + R.StdErr];
end;

procedure TDLV240EnableEmptyTest.T1_EmptyEnableBeforeJsonStaysJson;
begin
  var LOut: TArray<string>:= Json(['--enable', '--json']);
  Assert.IsTrue(LOut[0].StartsWith('['), 'a JSON array; exit/stderr ' + LOut[1] + ' stdout ' + Copy(LOut[0], 1, 120));
  Assert.IsTrue(LOut[1].StartsWith('0 ') or LOut[1].StartsWith('1 '), 'findings exit, not an argument error: ' + LOut[1]);
end;

procedure TDLV240EnableEmptyTest.T2_TrailingEnableStaysJson;
begin
  var LOut: TArray<string>:= Json(['--json', '--enable']);
  Assert.IsTrue(LOut[0].StartsWith('['), 'a JSON array; exit/stderr ' + LOut[1] + ' stdout ' + Copy(LOut[0], 1, 120));
  Assert.IsFalse(LOut[1].Contains('Unknown argument'), LOut[1]);
end;

procedure TDLV240EnableEmptyTest.T3_ValuedEnableUnchanged;
begin
  var LOut: TArray<string>:= Json(['--enable', 'magic-literal', '--json']);
  Assert.IsTrue(LOut[0].StartsWith('['), 'a JSON array; ' + LOut[1]);
end;

procedure TDLV240EnableEmptyTest.T4_EmptyDisableBeforeJsonStaysJson;
begin
  var LOut: TArray<string>:= Json(['--disable', '--json']);
  Assert.IsTrue(LOut[0].StartsWith('['), 'a JSON array; ' + LOut[1] + ' stdout ' + Copy(LOut[0], 1, 120));
end;

procedure TDLV240EnableEmptyTest.T5_TrailingDisableStaysJson;
begin
  var LOut: TArray<string>:= Json(['--json', '--disable']);
  Assert.IsTrue(LOut[0].StartsWith('['), 'a JSON array; ' + LOut[1]);
  Assert.IsFalse(LOut[1].Contains('Unknown argument'), LOut[1]);
end;

procedure TDLV240EnableEmptyTest.T6_ValuedDisableUnchanged;
begin
  var LOut: TArray<string>:= Json(['--disable', 'magic-literal', '--json']);
  Assert.IsTrue(LOut[0].StartsWith('['), 'a JSON array; ' + LOut[1]);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240EnableEmptyTest);

end.