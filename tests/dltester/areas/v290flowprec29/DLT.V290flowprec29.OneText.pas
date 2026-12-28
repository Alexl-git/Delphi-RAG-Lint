unit DLT.V290flowprec29.OneText;

/// <summary>used-before-assignment asks once per name whether Inc, Write and their like are the routines of the compiler. The answer
/// belongs to one text of one file: the next text, and the next file of the same name, are asked anew.</summary>
/// <remarks>Without that memory the flow rules took 20 s instead of 1.4 s on a unit of 15000 lines: the timing guard is
/// DLT.T220psf22f.LintPhaseBudget. Category v290flowprec29.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A remembered answer does not outlive the text it came from.</summary>
  [TestFixture]
  [Category('v290flowprec29')]
  TDLTV290OneTextTest = class
  public
    /// <summary>One language server, one file saved three times: Inc of the compiler, an Inc of its own, Inc of the compiler. The
    /// finding is there, gone and there again.</summary>
    [Test] procedure LanguageServerAsksAgainAfterASave;
    /// <summary>lint --fix --apply removes a comment that names the routine; the next lint reports what the comment had hidden.</summary>
    [Test] procedure LintAsksAgainAfterAFix;
    /// <summary>Two units of one name in two folders, only one of them declares its own Inc: the other one is reported.</summary>
    /// <param name="pJobs">Value of --jobs.</param>
    [Test]
    [TestCase('one job', '1')]
    [TestCase('four jobs', '4')]
    procedure TwoUnitsOfOneName(const pJobs: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.T4f.Common,
  DLT.WorkDir;

const
  RULE_ID   = 'used-before-assignment';
  NOTE_RULE = 'commented-out-code';
  UNIT_NAME = 'uTwice.pas';
  CRLF      = #13#10;
  { its own Inc fills the variable, so nothing is read before it is set }
  OWN_INC   = 'procedure Inc(out AValue: Integer);' + CRLF + 'begin' + CRLF + '  AValue := 1;' + CRLF + 'end;' + CRLF + CRLF;
  INC_NOTE  = '  // Total := 1; procedure Inc(Total);' + CRLF;
  FRAME_MS  = 120000;
  ANSWERS_PER_SAVE = 2;
  SHOWN     = 200;

/// <summary>A unit that counts a local up which nothing has set; pDecl stands before the routine, pNote inside it.</summary>
function UnitText(const pDecl, pNote: string): string;
begin
  Result:= 'unit uTwice;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'procedure Run;' + CRLF + CRLF + 'implementation' + CRLF + CRLF + pDecl
    + 'procedure Run;' + CRLF + 'var' + CRLF + '  Total: Integer;' + CRLF + 'begin' + CRLF + pNote + '  Inc(Total);' + CRLF + '  Writeln(Total);' + CRLF
    + 'end;' + CRLF + CRLF + 'end.' + CRLF;
end;

/// <summary>The files a lint --json answer names under RULE_ID, each followed by a bar.</summary>
function Reported(const pJson: string): string;
begin
  Result:= '';
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'lint --json parsed: ' + Copy(pJson, 1, SHOWN));
    for var F: TJSONValue in TJSONArray(Doc) do
      if F.GetValue<string>('rule', '') = RULE_ID then Result:= Result + F.GetValue<string>('file_path', '') + '|';
  finally
    Doc.Free;
  end;
end;

/// <summary>Reads frames until the server has published the diagnostics of a file; True when RULE_ID is among them.</summary>
function PublishedHasRule(const pPipe: TT4fPipe): Boolean;
begin
  { with --full-rules the server first shows its own findings, which lack this rule; the second answer is the full set }
  var Answers: Integer:= 0;
  repeat
    var Frame: TJSONObject:= pPipe.ReadFrame(FRAME_MS);
    Assert.IsNotNull(Frame, 'the server published diagnostics in time');
    try
      if Frame.GetValue<string>('method', '') = 'textDocument/publishDiagnostics' then Inc(Answers);
      if Answers = ANSWERS_PER_SAVE then Exit(Frame.ToJSON.Contains('"' + RULE_ID + '"'));
    finally
      Frame.Free;
    end;
  until False;
end;

procedure TDLTV290OneTextTest.LanguageServerAsksAgainAfterASave;
begin
  var Work: string:= TDLWorkDir.New('v290onetext');
  var Pipe: TT4fPipe:= nil;
  try
    var Src: string:= TPath.Combine(Work, 'src');
    TDirectory.CreateDirectory(Src);
    var Pas: string:= TPath.Combine(Src, UNIT_NAME);
    var Uri: string:= TT4fRpc.JStr('file:///' + Pas.Replace('\', '/'));
    TFile.WriteAllText(Pas, UnitText('', ''), TEncoding.ASCII);
    var Db: string:= TPath.Combine(Work, 'm.sqlite');
    TDLEngine.Run(['index', Src, '--db', Db, '--library-db', 'none'], Work);
    Pipe:= TT4fPipe.Create(TDLPaths.EngineExe, ['lsp', '--db', Db, '--full-rules'], Work);
    Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')));
    Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + Uri + ',"languageId":"pascal","version":1,"text":'
      + TT4fRpc.JStr(UnitText('', '')) + '}}')));
    Assert.IsTrue(PublishedHasRule(Pipe), 'opened: Inc of the compiler reads the variable');
    for var Step: Integer:= 2 to 3 do
    begin
      var Text: string:= UnitText(IfThen(Step = 2, OWN_INC), '');
      TFile.WriteAllText(Pas, Text, TEncoding.ASCII);
      Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didChange', '{"textDocument":{"uri":' + Uri + ',"version":' + Step.ToString
        + '},"contentChanges":[{"text":' + TT4fRpc.JStr(Text) + '}]}')));
      Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didSave', '{"textDocument":{"uri":' + Uri + '}}')));
      Assert.AreEqual(Step = 3, PublishedHasRule(Pipe), 'saved text ' + Step.ToString);
    end;
  finally
    Pipe.Free;
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV290OneTextTest.LintAsksAgainAfterAFix;
begin
  var Work: string:= TDLWorkDir.New('v290onetext');
  try
    var Pas: string:= TPath.Combine(Work, UNIT_NAME);
    TFile.WriteAllText(Pas, UnitText('', INC_NOTE), TEncoding.ASCII);
    var Lint: TArray<string>:= ['lint', Pas, '--rule', NOTE_RULE + ',' + RULE_ID];
    Assert.AreEqual('', Reported(TDLEngine.Run(Lint + ['--json'], Work).StdOut), 'the comment names an Inc of the file');
    TDLEngine.Run(Lint + ['--fix', '--apply', '--no-compile-gate'], Work);
    Assert.AreEqual(UnitText('', ''), TFile.ReadAllText(Pas), 'the fix removed the comment');
    Assert.AreEqual(Pas + '|', Reported(TDLEngine.Run(Lint + ['--json'], Work).StdOut), 'Inc is the routine of the compiler now');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV290OneTextTest.TwoUnitsOfOneName(const pJobs: string);
begin
  var Work: string:= TDLWorkDir.New('v290onetext');
  try
    var Src: string:= TPath.Combine(Work, 'src');
    var Plain: string:= TPath.Combine(Src, 'b\' + UNIT_NAME);
    for var Dir: string in ['a', 'b', 'c'] do
    begin
      TDirectory.CreateDirectory(TPath.Combine(Src, Dir));
      TFile.WriteAllText(TPath.Combine(Src, Dir + '\' + UNIT_NAME), UnitText(IfThen(Dir <> 'b', OWN_INC), ''), TEncoding.ASCII);
    end;
    var Db: string:= TPath.Combine(Work, 'm.sqlite');
    TDLEngine.Run(['index', Src, '--db', Db, '--library-db', 'none'], Work);
    var Json: string:= TDLEngine.Run(['lint-all', '--db', Db, '--library-db', 'none', '--json', '--quiet', '--jobs', pJobs, '--rule', RULE_ID], Work).StdOut;
    Assert.AreEqual(Plain.ToLower + '|', Reported(Json).ToLower, 'only the unit without an Inc of its own');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290OneTextTest);

end.
