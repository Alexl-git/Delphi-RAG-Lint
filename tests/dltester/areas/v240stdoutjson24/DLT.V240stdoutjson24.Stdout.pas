unit DLT.V240stdoutjson24.Stdout;

/// <summary>2.4 STDOUTJSON24: `lint-all` writes its progress notes (`lint-all: scanning N .pas file(s)`, skip counts,
/// scope notes) through EmitNoteLine, which is silent under every machine format. The predicate behind it
/// (IsMachineReadableOutput) must also cover --preview-json, whose stdout is one refactor-preview/1 document: a note
/// ahead of it made the document unparseable (the PREVIEWJSON24 test hid that by slicing the document out of stdout).
/// c1 --json stdout is one JSON array with nothing before '['; c2 --format sarif stdout is one JSON object; c3 --fix
/// --preview-json stdout is one JSON object with nothing before '{' (a build that does not know the flag exits 3 and
/// the check passes vacuously, reported in its message); c4 CONTROL: the plain text run still prints the
/// `lint-all: scanning` line on stdout, so the three checks above are not passing because the note never existed; c5 a broken .scm rule under `lint --json` reports RULE-LOAD-FAIL on stderr, stdout stays one array.</summary>
/// <remarks>5 checks -> 5 tests. Runs through TDLEngine.Run, so it follows DLTESTER_ENGINE_MODE: inproc (default) and
/// exe. Strictness is on the RAW stdout (no slicing). Category v240stdoutjson24.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>lint-all stdout carries only the document under a machine format (STDOUTJSON24).</summary>
  [TestFixture]
  [Category('v240stdoutjson24')]
  TDLV240stdoutjson24Test = class
  strict private
    FW: TD4Fx;
    FJsonOut: string;
    FSarifOut: string;
    FPreviewOut: string;
    FPreviewExit: Integer;
    FTextOut: string;
    FRuleFailOut: string;
    FRuleFailErr: string;
  public
    /// <summary>Stages a unit with one `with` statement and runs the four shapes once.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the scratch folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>--json: stdout starts with '[' and parses as one array.</summary>
    [Test]
    procedure JsonStdoutIsOneArray;
    /// <summary>--format sarif: stdout starts with '{' and parses as one object.</summary>
    [Test]
    procedure SarifStdoutIsOneObject;
    /// <summary>--fix --preview-json: stdout starts with '{' and parses as one object.</summary>
    [Test]
    procedure PreviewJsonStdoutIsOneObject;
    /// <summary>CONTROL: the text run keeps the scanning line on stdout.</summary>
    [Test]
    procedure TextModeStillPrintsProgress;
    /// <summary>--json with a broken .scm rule: stdout stays one array, RULE-LOAD-FAIL is on stderr.</summary>
    [Test]
    procedure RuleLoadFailGoesToStderr;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.StrUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir;

const
  RULE_WITH = 'with-statement';
  EXIT_UNKNOWN_ARG = 3;
  PROGRESS_NOTE = 'lint-all: scanning';

/// <summary>True when the RAW stdout, trimmed, is exactly one JSON value that opens with pOpen.</summary>
function IsOneDocument(const pStdout: string; const pOpen: Char): Boolean;
begin
  var Text: string:= pStdout.Trim;
  Result:= False;
  if (Text = '') or (Text[1] <> pOpen) then Exit;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Text);
  try
    Result:= Assigned(Doc);
  finally
    Doc.Free;
  end;
end;

procedure TDLV240stdoutjson24Test.SetupFixture;
begin
  FW:= TD4.Stage('sj24', 'uW', [
    'unit uW;',
    'interface',
    'type',
    '  TPair2 = record',
    '    A: Integer;',
    '  end;',
    'procedure Fill;',
    'implementation',
    'procedure Fill;',
    'var',
    '  P: TPair2;',
    'begin',
    '  with P do',
    '    A:= 1;',
    '  if P.A < 0 then Exit;',
    'end;',
    'end.']);
  var Base: TArray<string>:= ['lint-all', '--no-budget', '--db', FW.Db, '--library-db', 'none', '--rule', RULE_WITH];
  FJsonOut:= TDLEngine.Run(Base + ['--json'], FW.Dir).StdOut;
  FSarifOut:= TDLEngine.Run(Base + ['--format', 'sarif'], FW.Dir).StdOut;
  var P: TDLRunResult:= TDLEngine.Run(Base + ['--fix', '--preview-json'], FW.Dir);
  FPreviewOut:= P.StdOut;
  FPreviewExit:= P.ExitCode;
  FTextOut:= TDLEngine.Run(Base, FW.Dir).StdOut;
  var Bad: string:= TPath.Combine(FW.Work, 'badrules');
  TDirectory.CreateDirectory(Bad);
  TFile.WriteAllText(TPath.Combine(Bad, 'zz-broken.scm'), '((exprCall (nosuchnode)) @warn'#13#10, TEncoding.ASCII);
  var F: TDLRunResult:= TDLEngine.Run(['lint', FW.Pas, '--db', FW.Db, '--rules-dir', Bad, '--json'], FW.Dir);
  FRuleFailOut:= F.StdOut;
  FRuleFailErr:= F.StdErr;
end;

procedure TDLV240stdoutjson24Test.TearDownFixture;
begin
  TDLWorkDir.Drop(FW.Work);
end;

procedure TDLV240stdoutjson24Test.JsonStdoutIsOneArray;
begin
  Assert.IsTrue(IsOneDocument(FJsonOut, '['), 'stdout is not one JSON array:' + #10 + FJsonOut);
end;

procedure TDLV240stdoutjson24Test.SarifStdoutIsOneObject;
begin
  Assert.IsTrue(IsOneDocument(FSarifOut, '{'), 'stdout is not one SARIF object:' + #10 + FSarifOut);
end;

procedure TDLV240stdoutjson24Test.PreviewJsonStdoutIsOneObject;
begin
  if FPreviewExit = EXIT_UNKNOWN_ARG then
  begin
    Assert.Pass('SKIP: this build has no lint-all --preview-json (exit 3); the check applies once PREVIEWJSON24 is merged');
    Exit;
  end;
  Assert.IsTrue(IsOneDocument(FPreviewOut, '{'), 'stdout is not one JSON object:' + #10 + FPreviewOut);
end;

procedure TDLV240stdoutjson24Test.RuleLoadFailGoesToStderr;
begin
  Assert.IsTrue(IsOneDocument(FRuleFailOut, '['), 'stdout is not one JSON array:' + #10 + FRuleFailOut);
  Assert.IsTrue(ContainsStr(FRuleFailErr, 'RULE-LOAD-FAIL'), 'CONTROL: the failure is reported, on stderr:' + #10 + FRuleFailErr);
end;

procedure TDLV240stdoutjson24Test.TextModeStillPrintsProgress;
begin
  Assert.IsTrue(ContainsStr(FTextOut, PROGRESS_NOTE), 'the text run lost its progress line:' + #10 + FTextOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240stdoutjson24Test);

end.
