unit DLT.T4fs4.LspStdoutHygiene;

/// <summary>Twin of run_lsp_stdout_hygiene.ps1: nothing on the `lsp` / `serve` failure paths may write to STDOUT (stdout IS the JSON-RPC
/// transport there). STATIC: the source of RunCommand / Run (DRagLint.CLI.pas) has a Writeln only to ErrOutput or on the one allow-listed
/// line, the allow-listed write still exists (the scan is not vacuous), the FATAL catch-all and the unknown-command branch write to ErrOutput.
/// BEHAVIOURAL: `lsp --db` with a trailing bare --db ends in argument parsing: exit 3, STDOUT empty, STDERR says what is missing. A real fault (a folder
/// where export enums is to write a file) leaves a breadcrumb (drag-lint-fatal.log, beside the exe) with the command and the exception.</summary>
/// <remarks>10 tests, 1:1 with the runner's Check lines (the last one runs only when the breadcrumb exists, as the runner). One spawned engine
/// with the initialize frame as stdin. The breadcrumb lands in the engine's own folder (the lane engine copy). Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_stdout_hygiene.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspStdoutHygieneTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspStdoutHygieneCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  ID_FOUND = 'found the Run implementation';
  ID_OFF = 'every Writeln in Run is ErrOutput or allow-listed';
  ID_SAW = 'the allow-listed write still exists (scan is not vacuous)';
  ID_FATAL = 'the FATAL catch-all writes to ErrOutput';
  ID_UNK = 'the unknown-command branch writes to ErrOutput';
  ID_EXIT = 'exit code is still 3 (behaviour unchanged, only the channel moved)';
  ID_OUT = 'STDOUT is empty -- nothing was injected into the JSON-RPC stream';
  ID_ERR = 'STDERR carries the FATAL, so the client channel can show it'; // the name stands in the parity tables; the text is no FATAL line since 2.11
  ID_CRUMB = 'a fatal breadcrumb was appended beside the exe';
  ID_CRUMB2 = 'the breadcrumb names the command and the exception';
  ALLOW = 'Writeln(''drag-lint '', VERSION)';
  EXIT_FATAL = 3;
  INIT_BODY = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"processId":null,"rootUri":null,"capabilities":{}}}';

procedure TDLT4fs4LspStdoutHygieneTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4sh');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    // ---------- layer 1: static scan of Run
    var Lines: TArray<string>:= TFile.ReadAllText(TDLPaths.Repo('src\cli\DRagLint.CLI.pas')).Replace(#13#10, #10).Split([#10]);
    var RunStarts: Integer:= 0;
    var RunFrom: Integer:= -1;
    var CmdFrom: Integer:= -1;
    for var I: Integer:= 0 to High(Lines) do
    begin
      if TS2.Rx(Lines[I], '^function Run: Integer;') then
      begin
        Inc(RunStarts);
        RunFrom:= I;
      end;
      if TS2.Rx(Lines[I], '^function RunCommand\(') then
        CmdFrom:= I;
    end;
    FRec.Add(ID_FOUND, RunStarts >= 2, 'matches=' + IntToStr(RunStarts));
    if RunStarts < 2 then
      Exit;
    // 1.51: the dispatch body moved into RunCommand (Run, after it, only adds the closed-stdout verdict), so the scan starts at RunCommand when it exists
    if CmdFrom >= 0 then
      RunFrom:= CmdFrom;
    var Offenders: string:= '';
    var SawAllowed: Boolean:= False;
    var Joined: string:= '';
    for var I: Integer:= RunFrom to High(Lines) do
    begin
      var Ln: string:= Lines[I];
      Joined:= Joined + Ln + #10;
      if Ln.Contains(ALLOW) then
        SawAllowed:= True;
      if not Ln.Contains('Writeln(') then
        Continue;
      if TS2.Rx(Ln, 'Writeln\(\s*ErrOutput') then
        Continue;
      if not Ln.Contains(ALLOW) then
        Offenders:= Offenders + #10'        ' + IntToStr(I + 1) + ': ' + Ln.Trim;
    end;
    FRec.Add(ID_OFF, Offenders = '', Offenders);
    FRec.Add(ID_SAW, SawAllowed);
    FRec.Add(ID_FATAL, TS2.Rx(Joined, 'Writeln\(\s*ErrOutput,\s*''FATAL: '''));
    FRec.Add(ID_UNK, TS2.Rx(Joined, 'Writeln\(\s*ErrOutput,\s*''ERROR: unknown command: '''));
    // ---------- layer 2: behavioural: a trailing bare --db ends in argument parsing, before the first store opens
    var Stdin: string:= 'Content-Length: ' + IntToStr(Length(INIT_BODY)) + #13#10#13#10 + INIT_BODY;
    var R: TDLProcResult:= TT4fRpc.RunText(TS2.Exe, ['lsp', '--db'], Stdin, Fx.Work);
    FRec.Add(ID_EXIT, R.ExitCode = EXIT_FATAL, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add(ID_OUT, R.StdOut.Trim = '', 'stdout=' + R.StdOut.Trim);
    FRec.Add(ID_ERR, TS2.Rx(R.StdErr, 'option --db of lsp needs a value'), R.StdErr.Trim);
    // the breadcrumb: a transient fatal has to remain diagnosable after the transport is gone
    var PasFile: string:= TPath.Combine(Fx.Work, 'Only.pas');
    var IndexFile: string:= TPath.Combine(Fx.Work, 'only.sqlite');
    var Target: string:= TPath.Combine(Fx.Work, 'a-folder');
    TFile.WriteAllText(PasFile, 'unit Only;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
    TDirectory.CreateDirectory(Target);
    TT4fRpc.RunText(TS2.Exe, ['index', PasFile, '--db', IndexFile, '--library-db', 'none'], '', Fx.Work);
    TT4fRpc.RunText(TS2.Exe, ['export', 'enums', '--db', IndexFile, '--out', Target], '', Fx.Work);
    var Crumb: string:= TPath.Combine(ExtractFilePath(TS2.Exe), 'drag-lint-fatal.log');
    FRec.Add(ID_CRUMB, TFile.Exists(Crumb), 'path=' + Crumb);
    if TFile.Exists(Crumb) then
    begin
      var All: TArray<string>:= TFile.ReadAllLines(Crumb);
      var Tail: string:= ''; // the last entry; the run-time library may add a line with the path below it
      for var Ln: string in All do
        if Ln.Contains('  cmd=') then
          Tail:= Ln;
      FRec.Add(ID_CRUMB2, TS2.Rx(Tail, 'cmd=export') and TS2.Rx(Tail, 'EInOutError'), Tail);
    end;
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspStdoutHygieneTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspStdoutHygieneTest.T1LspStdoutHygieneCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspStdoutHygieneCheck', [ID_FOUND, ID_OFF, ID_SAW, ID_FATAL, ID_UNK, ID_EXIT, ID_OUT, ID_ERR, ID_CRUMB, ID_CRUMB2]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspStdoutHygieneTest);

end.