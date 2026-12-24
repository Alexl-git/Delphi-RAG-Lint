unit DLT.Ps2602b.PipemodParadoxMem;

/// <summary>Twin of run_pipemod_paradox.ps1, step 7 (C-MEM): a generated keyless table of 2,000,000 rows is streamed through dl-data-paradox.exe; every row arrives and the module's peak working set stays under 64 MiB + 3 batches.</summary>
/// <remarks>Its own fixture, because generating the table takes minutes: `--run` can put it beside the other Paradox checks. The bound is not vacuous: rows are counted from the R frames, not only from read-end, and the measured peak must be above 4 MiB. SKIP only without a 32-bit BDE, or while a foreign program uses it (DLT.BdeGate). Category ps2602b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_pipemod_paradox.ps1 twin, step 7.</summary>
  [TestFixture]
  [Category('ps2602b')]
  TDLPs2602bPipemodParadoxMemTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Generates the table, streams it once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check name, as the runner prints it.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2602bPipemodParadoxMemCheck(const pId: string);
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.SysUtils,
  DLT.BdeGate,
  DLT.Process,
  DLT.Ps2602b.Common,
  DLT.Ps2602b.Pdx,
  DLT.WorkDir;

const
  BIG_ROWS = 2_000_000;
  MIB = 1024 * 1024;
  BATCH_BYTES = MIB;
  PEAK_BOUND = 64 * MIB + 3 * BATCH_BYTES;
  PEAK_FLOOR = 4 * MIB;
  GENERATE_MS = 1_800_000;
  STREAM_MS = 1_800_000;
  CHECKS: array[0..4] of string = (
    'C-MEM generated BIG (2000000 rows)',
    'C-MEM module exit 0',
    'C-MEM read-end rows = R-frame rows = 2000000',
    'C-MEM peak working set measured (> 4 MiB: not a vacuous measurement)',
    'C-MEM peak working set < 64 MiB + 3 batches');

/// <summary>Counts the rows of a stdout file from its R frame headers.</summary>
/// <param name="pFile">The file; it is walked, not loaded.</param>
/// <param name="pEnd">Receives the rows the read-end message states, -1 without one.</param>
/// <param name="pMessages">Receives the text of the control messages, for a red check.</param>
/// <returns>Rows in the R frames.</returns>
function WalkRows(const pFile: string; out pEnd: Int64; out pMessages: string): Int64;
begin
  Result:= 0;
  pMessages:= '';
  pEnd:= -1;
  var S: TBufferedFileStream:= TBufferedFileStream.Create(pFile, fmOpenRead or fmShareDenyWrite);
  try
    var Head: array[0..PDX_HEADER - 1] of Byte;
    while S.Read(Head, PDX_HEADER) = PDX_HEADER do
    begin
      var Next: Int64:= S.Position + PCardinal(@Head[4])^;
      if Head[2] = Ord('R') then
      begin
        var Batch: array[0..1] of Cardinal;  { batch number, row count }
        S.ReadBuffer(Batch, SizeOf(Batch));
        Inc(Result, Batch[1]);
      end
      else if Head[2] = Ord('J') then
      begin
        var Payload: TBytes;
        SetLength(Payload, Next - S.Position);
        S.ReadBuffer(Payload, Length(Payload));
        pMessages:= pMessages + sLineBreak + TEncoding.UTF8.GetString(Payload);  // dl:ok concat-in-loop@035f -- REVIEWED 2026-12-24 PS26-02B: a few short items for a red check's text
        var Msg: TJSONValue:= TJSONObject.ParseJSONValue(Payload, 0);
        try
          if Assigned(Msg) and (Msg.GetValue<string>('t', '') = 'read-end') then
            pEnd:= Msg.GetValue<Int64>('rows', -1);
        finally
          Msg.Free;
        end;
      end;
      S.Position:= Next;
    end;
  finally
    S.Free;
  end;
end;

procedure Script(pRec: TC4Rec; const pWork: string);
begin
  var Tests: TPrivateExe:= TPdx.Tests;
  var Module: TPrivateExe:= TPdx.Module;
  if not (Tests.Ok and Module.Ok) then
    raise EPdxRun.Create('build failed: ' + Tests.Detail + Module.Detail);
  var Big: string:= TPath.Combine(pWork, 'big');
  var Made: TDLProcResult:= TDLProcess.Run(Tests.Path, ['--make-big', Big, TPath.Combine(pWork, 'big-tmp'), BIG_ROWS.ToString], pWork, GENERATE_MS);
  pRec.Add(CHECKS[0], (Made.ExitCode = 0) and TDirectory.Exists(Big), Made.Both);
  var InFile: string:= TPath.Combine(pWork, 'mem-in.bin');
  var OutFile: string:= TPath.Combine(pWork, 'mem-out.bin');
  var ErrFile: string:= TPath.Combine(pWork, 'mem-err.txt');
  TFile.WriteAllBytes(InFile, TPdx.Input([
    TPdx.Hello,
    TPdx.Open('{"directory":' + TPdx.Quote(Big) + '}', 'pdx-mem', TPath.Combine(pWork, 'mem-job')),  // dl:ok path-traversal@0433 -- REVIEWED 2026-12-24 PS26-02B: a JSON message; its paths are the test's own scratch folders
    Format('{"t":"read","table":"BIG","batch_rows":1000,"max_batch_bytes":%d}', [BATCH_BYTES]),
    '{"t":"close"}']));
  var Peak: UInt64;
  var Code: Integer:= TPdx.Raw(Module.Path, InFile, OutFile, ErrFile, STREAM_MS, Peak);
  pRec.Add(CHECKS[1], Code = 0, 'exit=' + Code.ToString + ' ' + TFile.ReadAllText(ErrFile));
  var EndRows: Int64;
  var Messages: string;
  var Seen: Int64:= WalkRows(OutFile, EndRows, Messages);
  pRec.Add(CHECKS[2], (EndRows = BIG_ROWS) and (Seen = BIG_ROWS), Format('read-end=%d seen=%d%s', [EndRows, Seen, Messages]));
  var Shown: string:= Format('peak %.1f MiB, generated in %d s', [Peak / MIB, Made.ElapsedMs div MSecsPerSec], TFormatSettings.Invariant);
  TDUnitX.CurrentRunner.Log(TLogLevel.Information, 'C-MEM ' + Shown);
  pRec.Add(CHECKS[3], Peak > PEAK_FLOOR, Shown);
  pRec.Add(CHECKS[4], (Peak > 0) and (Peak < PEAK_BOUND), Shown);
end;

/// <summary>CHECKS as a dynamic array.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var Id: string in CHECKS do
    Result:= Result + [Id];
end;

procedure TDLPs2602bPipemodParadoxMemTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if not TPdx.HasBde then
  begin
    Rest(FRec, Ids, True, 'SKIP: no 32-bit BDE installed');
    Exit;
  end;
  var Why: string;
  var Gate: IBdeGate:= TDLBdeGate.Enter(Why);
  if not Assigned(Gate) then
  begin
    Rest(FRec, Ids, True, Why);
    Exit;
  end;
  var Work: string:= TDLWorkDir.New('ps2602bmem');
  try
    try
      Script(FRec, Work);
    except
      on E: Exception do  { the runner's catch: every check not reached turns red with the reason }
        Rest(FRec, Ids, False, 'the script stopped: ' + E.ClassName + ': ' + E.Message);
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLPs2602bPipemodParadoxMemTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2602bPipemodParadoxMemTest.TPs2602bPipemodParadoxMemCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2602bPipemodParadoxMemCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLPs2602bPipemodParadoxMemTest);

end.
