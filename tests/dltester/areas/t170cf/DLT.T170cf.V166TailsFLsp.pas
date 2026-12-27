unit DLT.T170cf.V166TailsFLsp;

/// <summary>Twin of run_v166_TAILS_F_lsp.ps1 (lane TAILS166-F, N14): with `lsp --proxy --merge-diagnostics`, didOpen only lints a real Pascal file. An untitled: buffer, a non-Pascal file and a Pascal URI whose file does not exist must not reach the linter (no publishDiagnostics for the URI on the client side, no `skipped a lint` stderr line); a real .pas file still does (positive control: it is linted, merged, a publishDiagnostics carrying a drag-lint finding).</summary>
/// <remarks>The runner's 4 Check lines = 4 tests, 1:1 (control + three N14 cases). Each case is one live session as in the runner: the didOpen frame, an 8 s pause, an idle `initialized` frame, 1.5 s, stdin closed, the child is waited for 60 s (killed after). Uses the prebuilt fixture LspStubServer.exe (tests\autotest\fixtures\lspproxy\Win64\Debug, built by tests\battery.bat prepare) as the language server; SKIP when it is absent. The sessions spawn the engine and a stub child (the runner is dl:serial: LSP proxy family); the stub dies with the proxy's job object. Category t170cf.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_TAILS_F_lsp.ps1 twin.</summary>
  [TestFixture]
  [Category('t170cf')]
  TDLT170cfV166TailsFLspTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the four sessions once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T170cfTailsF_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  IDS: array[0..3] of string = (
    'control: a real .pas file IS linted (a publishDiagnostics for it, with a drag-lint finding)',
    'N14 untitled: buffer: no lint run (nothing published for it, no ''skipped a lint'')',
    'N14 non-Pascal file: no lint run (nothing published for it, no ''skipped a lint'')',
    'N14 missing .pas file: no lint run (nothing published for it, no ''skipped a lint'')');
  DELAY_MS = 8000;
  TAIL_MS = 1500;
  EXIT_MS = 60000;
  READ_MS = 5000;
  ERR_PREVIEW = 120;

function Frame(const pBody: string): string;
begin
  Result:= 'Content-Length: ' + IntToStr(TEncoding.UTF8.GetByteCount(pBody)) + #13#10#13#10 + pBody;
end;

function DocNote(const pMethod, pUri: string): string;
begin
  Result:= Frame('{"jsonrpc":"2.0","method":"' + pMethod + '","params":{"textDocument":{"uri":"' + pUri + '","version":2},"contentChanges":[]}}');
end;

function Uri(const pPath: string): string;
begin
  Result:= 'file:///' + pPath.Replace('\', '/');
end;

/// <summary>The runner's Published: the client side output has a publishDiagnostics frame for the URI.</summary>
function Published(const pOut, pUri: string): Boolean;
begin
  Result:= pOut.Contains('publishDiagnostics') and pOut.Contains('"uri":"' + pUri + '"');
end;

/// <summary>The runner's Run-Open: one proxy session over a didOpen, an idle initialized frame after a pause.</summary>
procedure RunOpen(const pStub, pWork, pUri: string; out pOut, pErr: string);
begin
  var P: TT4fPipe:= TT4fPipe.Create(TS2.Exe, ['lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', '20000', '--delphi-lsp', pStub], pWork);
  TDLProcess.NoteSpawn;  { the pipe starts the engine itself: book the child for the P4 evidence }
  try
    P.Send(DocNote('textDocument/didOpen', pUri));
    Sleep(DELAY_MS);
    P.Send(Frame('{"jsonrpc":"2.0","method":"initialized","params":{}}'));
    Sleep(TAIL_MS);
    P.CloseStdIn;
    pOut:= P.ReadToEnd(EXIT_MS);
    if not P.WaitExit(READ_MS) then
      P.Kill;
    pErr:= P.StdErr;
  finally
    P.Free;
  end;
end;

procedure TDLT170cfV166TailsFLspTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Stub: string:= TDLPaths.Repo('tests\autotest\fixtures\lspproxy\Win64\Debug\LspStubServer.exe');
  if not TFile.Exists(Stub) then
  begin
    FSkip:= 'LspStubServer.exe not built (tests\battery.bat prepare --only stub)';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t170cftf');
  try
    Fx.Put('Dirty.pas', 'unit Dirty;'#13#10#13#10'interface'#13#10#13#10'procedure Foo;'#13#10#13#10'implementation'#13#10#13#10'procedure Foo;'#13#10'var'#13#10'  I: Integer;'#13#10'begin'#13#10
      + '  I:= 1;'#13#10'  I:= I;'#13#10'end;'#13#10#13#10'end.'#13#10);
    Fx.Put('notes.txt', 'hello'#13#10);
    var Out_, Err: string;
    RunOpen(Stub, Fx.Work, Uri(Fx.P('Dirty.pas')), Out_, Err);
    FRec.Add(IDS[0], Published(Out_, Uri(Fx.P('Dirty.pas'))) and Out_.ToLower.Contains('drag-lint'), 'out=' + IntToStr(Length(Out_)) + ' bytes');
    var Cases: TArray<string>:= ['untitled:Untitled-1', Uri(Fx.P('notes.txt')), Uri(Fx.P('Gone.pas'))];
    for var N: Integer:= 0 to 2 do
    begin
      RunOpen(Stub, Fx.Work, Cases[N], Out_, Err);
      FRec.Add(IDS[N + 1], (not Published(Out_, Cases[N])) and (not Err.ToLower.Contains('skipped a lint')), 'out=' + IntToStr(Length(Out_)) + ' bytes err=' + Copy(Err, 1, ERR_PREVIEW));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT170cfV166TailsFLspTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170cfV166TailsFLspTest.T170cfTailsF_Check(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass('SKIP: ' + FSkip)
  else
    FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T170cfTailsF_Check', IDS);
  TDUnitX.RegisterTestFixture(TDLT170cfV166TailsFLspTest);

end.
