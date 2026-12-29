unit DLT.Ps2602b.ShortRead;

/// <summary>dl-data-paradox.exe beside other BDE programs. All BDE programs of a Windows session share one buffer memory: while one
/// writes a BLOB of several megabytes, another one can read wrong rows or an early end of the table, mostly without an error. The
/// module must not pass that on as a table.</summary>
/// <remarks>The disturber is PdxTests.exe --make-blob (a 5 MiB BLOB) in folders of its own. Rows are compared by content, not only
/// counted. Red on the module of 2.10 and 2.11 before the repair of 2026-12-28. SKIP only without a 32-bit BDE, or while a foreign
/// program uses it (DLT.BdeGate). Category ps2602b.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.BdeGate;

type
  /// <summary>Reads of a generated table while other BDE programs run, start, or write.</summary>
  [TestFixture]
  [Category('ps2602b')]
  TDLPs2602bShortReadTest = class
  strict private
    FWork, FSkip: string;
    FGate: IBdeGate;
    procedure NeedBde;
    procedure Disturbed(const pRead: TProc);
    function ExportBig(const pName: string; const pMore: TArray<string>; out pText: string): Integer;
    function CsvOf(const pName: string): string;
    procedure CheckRows(const pName: string);
    function ReadBig(const pTag: string): string;
  public
    /// <summary>Builds both exes and generates the table.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the tables.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: alone, the export exits 0, warns of nothing and every row is right.</summary>
    [Test] procedure ExportAloneIsRight;
    /// <summary>A BDE program that starts during the export ends it: exit 2, E_OTHER_BDE, no CSV file, no entry in export.json.</summary>
    [Test] procedure ExportStopsWhenAnotherProgramStarts;
    /// <summary>A BDE program that starts during a protocol read ends it: the error E_OTHER_BDE and no read-end.</summary>
    [Test] procedure ProtocolReadStopsWhenAnotherProgramStarts;
    /// <summary>A BDE program that runs already: refused before a row is read; the message names program and process number.</summary>
    [Test] procedure RefusesBesideARunningProgram;
    /// <summary>--other-bde allow and "other-bde":"allow" read beside a harmless program: every row right, warning W_OTHER_BDE,
    /// exit 1; another value is refused.</summary>
    [Test] procedure AllowReadsWithAWarning;
    /// <summary>Allowed beside the BLOB writer: never exit 0, and a file stays only when it has the full number of rows.</summary>
    [Test] procedure AllowStillChecksTheRowCount;
    /// <summary>Three exports of this module at once wait for each other: all exit 0, every row right.</summary>
    [Test] procedure OwnRunsWaitForEachOther;
  end;

implementation

{$POINTERMATH ON}

uses
  System.Classes,
  System.IOUtils,
  System.Diagnostics,
  System.Threading,
  DLT.Process,
  DLT.Ps2602b.Common,
  DLT.Ps2602b.Pdx,
  DLT.WorkDir;

const
  ROWS = 500_000;
  GENERATE_MS = 900_000;
  READ_MS = 600_000;
  BLOB_MS = 60_000;
  HOLD_MS = 60_000;
  START_MS = 700; // the module has its session open by then, and the read is not over
  TRIES = 4;
  ALLOW_TRIES = 6;
  OWN_RUNS = 3;
  EXIT_WARNED = 1;
  EXIT_FAILED = 2;
  OTHER = 'E_OTHER_BDE';
  WARNED = 'W_OTHER_BDE';
  ALLOW: array[0..1] of string = ('--other-bde', 'allow');

procedure TDLPs2602bShortReadTest.SetupFixture;
begin
  FSkip:= '';
  if not TPdx.HasBde then
  begin
    FSkip:= 'SKIP: no 32-bit BDE installed';
    Exit;
  end;
  FGate:= TDLBdeGate.Enter(FSkip);
  if not Assigned(FGate) then Exit;
  Assert.IsTrue(TPdx.Tests.Ok and TPdx.Module.Ok, 'build failed: ' + TPdx.Tests.Detail + TPdx.Module.Detail);
  FWork:= NewShortWork('ps2602bshort');
  var Made: TDLProcResult:= TDLProcess.Run(TPdx.Tests.Path, ['--make-big', TPath.Combine(FWork, 'big'), TPath.Combine(FWork, 'big-tmp'), ROWS.ToString], FWork, GENERATE_MS);
  Assert.AreEqual(0, Integer(Made.ExitCode), Made.Both);
  TFile.WriteAllText(TPath.Combine(FWork, 'conn.json'), '{"directory":' + TPdx.Quote(TPath.Combine(FWork, 'big')) + '}');
end;

procedure TDLPs2602bShortReadTest.TearDownFixture;
begin
  FGate:= nil;
  if FWork <> '' then TDLWorkDir.Drop(FWork);
end;

procedure TDLPs2602bShortReadTest.NeedBde;
begin
  if FSkip <> '' then Assert.Pass(FSkip);
end;

{ Runs pRead; shortly after its start PdxTests begins to write large BLOBs, one new folder after the other. }
procedure TDLPs2602bShortReadTest.Disturbed(const pRead: TProc);
begin
  var Root:= TPath.Combine(FWork, 'blob-' + TGUID.NewGuid.ToString.Substring(1, 8));
  var Exe:= TPdx.Tests.Path;
  var Work:= FWork;
  var Fault:= '';
  var Writer:= TThread.CreateAnonymousThread(
    procedure
    begin
      try
        Sleep(START_MS);
        var I:= 0;
        while not TThread.CheckTerminated do
        begin
          Inc(I);
          TDLProcess.Run(Exe, ['--make-blob', Root + I.ToString, Root + I.ToString + 't'], Work, BLOB_MS);
        end;
      except // dl:ok try-except-swallowed@5736 -- not swallowed: the text fails the test after the thread has ended
        on E: Exception do Fault:= E.ClassName + ': ' + E.Message;
      end;
    end);
  Writer.FreeOnTerminate:= False;
  try
    Writer.Start;
    pRead();
  finally
    Writer.Terminate;
    Writer.WaitFor;
    Writer.Free;
  end;
  Assert.AreEqual('', Fault, 'the BLOB writer');
end;

function TDLPs2602bShortReadTest.ExportBig(const pName: string; const pMore: TArray<string>; out pText: string): Integer;
begin
  var Args: TArray<string>:= ['export', '--conn-file', TPath.Combine(FWork, 'conn.json'), '--table', 'BIG', '--out', TPath.Combine(FWork, pName)];
  Args:= Args + pMore;
  var Done: TDLProcResult:= TDLProcess.Run(TPdx.Module.Path, Args, FWork, READ_MS);
  pText:= Done.Both;
  Result:= Integer(Done.ExitCode);
end;

function TDLPs2602bShortReadTest.CsvOf(const pName: string): string;
begin
  Result:= TPath.Combine(TPath.Combine(FWork, pName), 'BIG.csv');
end;

{ Row n of BIG is n, 'row' + n, n / 4 (PdxMakeBig). }
procedure TDLPs2602bShortReadTest.CheckRows(const pName: string);
begin
  var Reader:= TStreamReader.Create(CsvOf(pName));
  try
    Reader.ReadLine;
    var N:= 0;
    while not Reader.EndOfStream do
    begin
      Inc(N);
      var Line:= Reader.ReadLine.Replace('"', '');
      if not Line.StartsWith(N.ToString + ',row' + N.ToString + ',') then
        Assert.Fail(Format('%s: row %d is wrong: %s', [pName, N, Line]));
    end;
    Assert.AreEqual<Integer>(ROWS, N, pName);
  finally
    Reader.Free;
  end;
end;

procedure TDLPs2602bShortReadTest.ExportAloneIsRight;
begin
  NeedBde;
  var Text: string;
  Assert.AreEqual(0, ExportBig('alone', [], Text), Text);
  Assert.IsFalse(Text.Contains(WARNED), Text);
  CheckRows('alone');
end;

procedure TDLPs2602bShortReadTest.ExportStopsWhenAnotherProgramStarts;
begin
  NeedBde;
  for var I:= 1 to TRIES do
  begin
    var Name:= 'export' + I.ToString;
    var Text: string;
    var Done:= -1;
    Disturbed(procedure begin Done:= ExportBig(Name, [], Text); end);
    Assert.AreEqual(EXIT_FAILED, Done, Text);
    Assert.IsTrue(Text.Contains(OTHER), Text);
    Assert.IsFalse(TFile.Exists(CsvOf(Name)), 'a part of the table must not stay as BIG.csv');
    var Json:= TFile.ReadAllText(TPath.Combine(TPath.Combine(FWork, Name), 'export.json'));
    Assert.IsFalse(Json.Contains('"BIG"'), 'the export had begun, and export.json lists whole tables only: ' + Json);
  end;
end;

{ The control messages of one protocol read of BIG, with the raw rows between them. }
function TDLPs2602bShortReadTest.ReadBig(const pTag: string): string;
begin
  var InFile:= TPath.Combine(FWork, pTag + '-in.bin');
  var OutFile:= TPath.Combine(FWork, pTag + '-out.bin');
  TFile.WriteAllBytes(InFile, TPdx.Input([TPdx.Hello,
    TPdx.Open(TFile.ReadAllText(TPath.Combine(FWork, 'conn.json')), pTag, TPath.Combine(FWork, pTag + '-job')),
    '{"t":"read","table":"BIG","batch_rows":1000}', '{"t":"close"}']));
  var Peak: UInt64;
  TPdx.Raw(TPdx.Module.Path, InFile, OutFile, TPath.Combine(FWork, pTag + '-err.txt'), READ_MS, Peak);
  Result:= TEncoding.ANSI.GetString(TFile.ReadAllBytes(OutFile));
  TFile.Delete(OutFile);
end;

procedure TDLPs2602bShortReadTest.ProtocolReadStopsWhenAnotherProgramStarts;
begin
  NeedBde;
  Assert.IsTrue(ReadBig('calm').Contains('"read-end"'), 'control: alone, the read ends');
  for var I:= 1 to TRIES do
  begin
    var Got: string;
    var Tag:= 'read' + I.ToString;
    Disturbed(procedure begin Got:= ReadBig(Tag); end);
    Assert.IsTrue(Got.Contains('row1000'), 'control: the read had begun');
    Assert.IsTrue(Got.Contains(OTHER), 'no refusal: ' + Got.Substring(Got.Length - 400));
    Assert.IsFalse(Got.Contains('"read-end"'), 'a refused read has no read-end');
  end;
end;

procedure TDLPs2602bShortReadTest.RefusesBesideARunningProgram;
begin
  NeedBde;
  var Ready:= TPath.Combine(FWork, 'hold.ready');
  var Tables:= TPdx.CopyTables(TPath.Combine(FWork, 'hold'));
  var Holder: TDLAsyncProcess:= TDLAsyncProcess.Start(TPdx.Tests.Path, ['--hold', Tables, TPath.Combine(FWork, 'hold-net'), 'ALLTYPES.DB', Ready, HOLD_MS.ToString], FWork);
  try
    var Sw: TStopwatch:= TStopwatch.StartNew;
    while not TFile.Exists(Ready) and Holder.Running and (Sw.ElapsedMilliseconds < HOLD_MS) do
      Sleep(50);
    Assert.IsTrue(TFile.Exists(Ready), 'control: the other program holds its table: ' + Holder.StdOutSoFar);
    var Text: string;
    Assert.AreEqual(EXIT_FAILED, ExportBig('beside', [], Text), Text);
    Assert.IsTrue(Text.Contains(OTHER) and Text.Contains('PdxTests.exe (process ') and Text.Contains('--other-bde allow'), Text);
    Assert.IsFalse(TFile.Exists(CsvOf('beside')), 'no row was read');
  finally
    Holder.Free; // ends the program
  end;
end;

procedure TDLPs2602bShortReadTest.AllowReadsWithAWarning;
begin
  NeedBde;
  var Ready:= TPath.Combine(FWork, 'hold2.ready');
  var Tables:= TPdx.CopyTables(TPath.Combine(FWork, 'hold2'));
  var Holder: TDLAsyncProcess:= TDLAsyncProcess.Start(TPdx.Tests.Path, ['--hold', Tables, TPath.Combine(FWork, 'hold2-net'), 'ALLTYPES.DB', Ready, HOLD_MS.ToString], FWork);
  try
    var Sw: TStopwatch:= TStopwatch.StartNew;
    while not TFile.Exists(Ready) and Holder.Running and (Sw.ElapsedMilliseconds < HOLD_MS) do
      Sleep(50);
    var Text: string;
    Assert.AreEqual(EXIT_WARNED, ExportBig('allow', [ALLOW[0], ALLOW[1]], Text), Text);
    Assert.IsTrue(Text.Contains(WARNED) and Text.Contains('PdxTests.exe (process '), Text);
    CheckRows('allow');
    var Conn:= TPath.Combine(FWork, 'conn-allow.json');
    TFile.WriteAllText(Conn, Format('{"directory":%s,"other-bde":"allow"}', [TPdx.Quote(TPath.Combine(FWork, 'big'))]));
    var Listed: TDLProcResult:= TDLProcess.Run(TPdx.Module.Path, ['list', '--conn-file', Conn], FWork);
    Assert.IsTrue(Listed.Both.Contains(WARNED) and Listed.StdOut.Contains('BIG'), Listed.Both);
    Assert.AreEqual(EXIT_FAILED, ExportBig('typo', [ALLOW[0], 'alow'], Text), Text);
  finally
    Holder.Free;
  end;
end;

procedure TDLPs2602bShortReadTest.AllowStillChecksTheRowCount;
begin
  NeedBde;
  var Failed:= 0;
  for var I:= 1 to ALLOW_TRIES do
  begin
    var Name:= 'risk' + I.ToString;
    var Text: string;
    var Done:= -1;
    Disturbed(procedure begin Done:= ExportBig(Name, [ALLOW[0], ALLOW[1]], Text); end);
    Assert.IsTrue(Text.Contains(WARNED), Text);
    Assert.AreNotEqual(0, Done, 'never a plain success: ' + Text);
    if Done = EXIT_WARNED then
      Assert.IsTrue(Text.Contains(Format('exported BIG: %d row(s)', [ROWS])), 'a short table passed: ' + Text)
    else
    begin
      Inc(Failed);
      Assert.IsFalse(TFile.Exists(CsvOf(Name)), 'a part of the table must not stay as BIG.csv: ' + Text);
    end;
  end;
  Assert.IsTrue(Failed > 0, 'control: the BLOB writer disturbed no read, so nothing was proved');
end;

procedure TDLPs2602bShortReadTest.OwnRunsWaitForEachOther;
begin
  NeedBde;
  var Texts: array[1..OWN_RUNS] of string;
  var Codes: array[1..OWN_RUNS] of Integer;
  var TextsAt: PString:= @Texts[1];
  var CodesAt: PInteger:= @Codes[1];
  TParallel.&For(1, 1, OWN_RUNS, procedure(I: Integer)
    begin
      CodesAt[I - 1]:= ExportBig('own' + I.ToString, [], TextsAt[I - 1]);
    end);
  var Waited:= False;
  for var I:= 1 to OWN_RUNS do
  begin
    Assert.AreEqual(0, Codes[I], Texts[I]);
    CheckRows('own' + I.ToString);
    Waited:= Waited or Texts[I].Contains('waiting for another run');
  end;
  Assert.IsTrue(Waited, 'control: the runs overlapped');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLPs2602bShortReadTest);

end.
