unit DLT.V300writers.Judge;

/// <summary>2.10 R5: runs cases in chosen forms on several threads, each with both oracles: the ASCII twin (DLT.V290encproof.Core) and the
/// watch (DLT.V300writers.Watch).</summary>

interface

uses
  DLT.V290encproof.Core,
  DLT.V300writers.Watch;

type
  /// <summary>One case in one form.</summary>
  TWriterJob = record
    /// <summary>The case.</summary>
    Item: TEncCase;
    /// <summary>Encoding.</summary>
    Kind: TEncKind;
    /// <summary>Where the core puts the word.</summary>
    Place: TEncPlace;
    /// <summary>Line ends.</summary>
    Eol: TEncEol;
    /// <summary>The word, '' = the one of the kind.</summary>
    Word: string;
    /// <summary>Order of mixed line ends, 0 = the fixed one.</summary>
    MixSeed: Integer;
    /// <summary>What the watch does.</summary>
    Parts: TWatchParts;
  end;

  /// <summary>What was found.</summary>
  TWriterFinding = record
    /// <summary>Verdict of the twin.</summary>
    Verdict: TEncVerdict;
    /// <summary>The fault, '' = none. evNothing is no fault here.</summary>
    Fault: string;
    /// <summary>What the run said when it wrote nothing; the file a second run changed.</summary>
    Said: string;
    /// <summary>The second run wrote again.</summary>
    Repeats: Boolean;
    /// <summary>Files compared with reported edits, units compiled before and after.</summary>
    Compared, Compiled: Integer;
  end;

/// <summary>Runs the jobs.</summary>
/// <param name="pJobs">The jobs.</param>
/// <returns>One finding for each job, in the same order.</returns>
function JudgeJobs(const pJobs: TArray<TWriterJob>): TArray<TWriterFinding>;

/// <summary>Name of a job for messages.</summary>
/// <param name="pJob">The job.</param>
/// <returns>Case, encoding, place and line ends.</returns>
function JobName(const pJob: TWriterJob): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Threading,
  DLT.V300writers.Compile,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir;

const
  WORKERS = 12;
  { a loaded machine: the compile gate builds twice. A run over the limit is no verdict about the command }
  RUN_LIMIT_MS = 900000;
  INDEX_VERB = 'index|';

type
  { the engine was stopped by the test }
  ETimeout = class(Exception);

function JobName(const pJob: TWriterJob): string;
begin
  Result:= string.Join(' ', [pJob.Item.Name, ENC_KIND_NAMES[pJob.Kind], ENC_PLACE_NAMES[pJob.Place], ENC_EOL_NAMES[pJob.Eol]]);
end;

function JudgeOne(const pJob: TWriterJob; const pRoot, pExe: string): TWriterFinding;
begin
  Result:= Default(TWriterFinding);
  var Last: string:= ''; // all the last run said; the verdict shows the first part only
  var Run: TEncRunner:=
    function(const pArgs: TArray<string>; const pDir: string): TEncRun
    begin
      var R: TDLProcResult;
      { with a project the engine builds before and after; unwith and redundant-cast do so with --no-compile-gate too }
      if MatchStr('--project', pArgs) and MatchStr('--apply', pArgs) then WithCompiler(procedure begin R:= TDLProcess.Run(pExe, pArgs, pDir, RUN_LIMIT_MS, True); end)
      else if pArgs[High(pArgs)].StartsWith('<') then R:= TDLProcess.RunStdIn(pExe, Copy(pArgs, 0, High(pArgs)), pArgs[High(pArgs)].Substring(1), pDir, RUN_LIMIT_MS, True)
      else R:= TDLProcess.Run(pExe, pArgs, pDir, RUN_LIMIT_MS, True);
      if R.TimedOut then raise ETimeout.CreateFmt('TIME LIMIT, no verdict (%d ms of processor time in %d ms: next to none = it waited for something): %s [%s]', [R.CpuMs, R.ElapsedMs, string.Join(' ', pArgs), R.StdErr.Trim]);
      Result.Code:= R.ExitCode;
      Result.Text:= R.StdOut + R.StdErr;
      Last:= Result.Text;
    end;
  var IndexStep: string:= if pJob.Item.Steps[0].StartsWith(INDEX_VERB) then pJob.Item.Steps[0] else '';
  var Twin: TWriterWatch:= TWriterWatch.Create(Run, IndexStep, pJob.Parts);
  var Real: TWriterWatch:= TWriterWatch.Create(Run, IndexStep, pJob.Parts);
  var Proof: TEncProof:= TEncProof.Create(pRoot, pJob.Item, Run);
  try
    Proof.TwinWatch:= Twin;
    Proof.RealWatch:= Real;
    Proof.RealWord := pJob.Word;
    Proof.MixSeed  := pJob.MixSeed;
    var R: TEncResult:= Proof.Check(pJob.Kind, pJob.Place, pJob.Eol);
    Result.Verdict := R.Verdict;
    Result.Compared:= Twin.Compared + Real.Compared;
    Result.Compiled:= Real.Compiled;
    Result.Repeats := Twin.Repeats or Real.Repeats;
    if R.Verdict in [evNothing, evRefused] then Result.Said:= Last
    else if Result.Repeats then Result.Said:= (if Real.Repeats then Real.Repeated else Twin.Repeated);
    if R.Verdict in [evWrong, evSilent] then Result.Fault:= ENC_VERDICT_NAMES[R.Verdict] + ' ' + R.Detail
    else if Twin.Fault <> '' then Result.Fault:= 'ASCII twin: ' + Twin.Fault
    else if Real.Fault <> '' then Result.Fault:= Real.Fault
    else if Real.Repeats and not Twin.Repeats then Result.Fault:= 'a second run changes the file, in the ASCII twin it does not';
  finally
    Proof.Free;
    Real.Free;
    Twin.Free;
  end;
end;

function JudgeJobs(const pJobs: TArray<TWriterJob>): TArray<TWriterFinding>;
begin
  var Found: TArray<TWriterFinding>;
  SetLength(Found, Length(pJobs));
  var Work: string:= TDLWorkDir.New('writers');
  var Exe: string:= TDLPaths.EngineExe;
  var Pool: TThreadPool:= TThreadPool.Create;
  try
    Pool.SetMaxWorkerThreads(WORKERS);
    Pool.SetMinWorkerThreads(WORKERS);
    TParallel.For(1, 0, High(pJobs),
      procedure(pIndex: Integer)
      begin
        try
          Found[pIndex]:= JudgeOne(pJobs[pIndex], TPath.Combine(Work, 'j' + IntToStr(pIndex)), Exe);
        except
          on E: Exception do Found[pIndex].Fault:= E.ClassName + ': ' + E.Message; // the test of the job shows it
        end;
      end, Pool);
    Result:= Found;
  finally
    TDLWorkDir.Drop(Work);
    Pool.Free;
  end;
end;

end.
