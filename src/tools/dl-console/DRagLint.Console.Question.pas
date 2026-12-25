unit DRagLint.Console.Question;

/// <summary>A short engine question of the DL Console whose whole answer goes to one handler.</summary>
/// <remarks>No VCL: the caller polls, usually from a timer.</remarks>

interface

uses
  System.Generics.Collections,
  System.SysUtils,
  DRagLint.Console.Runner;

type
  /// <summary>One question to the engine.</summary>
  /// <remarks>Owned by its list; freeing it cancels the question.</remarks>
  TDLQuestion = class
  strict private
    FRun: TDLEngineRun;
    FText: string;
    FOnAnswer: TProc<Integer, string>;
  public
    /// <summary>Asks the engine.</summary>
    /// <param name="pExe">The engine.</param>
    /// <param name="pArgs">The arguments, quoted.</param>
    /// <param name="pOnAnswer">Receives exit code and output, on the thread that calls Poll.</param>
    constructor Create(const pExe, pArgs: string; const pOnAnswer: TProc<Integer, string>);
    /// <summary>Cancels the question when it is still open.</summary>
    destructor Destroy; override;
    /// <summary>Collects output and delivers the answer once it is complete.</summary>
    /// <returns>True when the question is done and may be freed.</returns>
    function Poll: Boolean;
  end;

  /// <summary>The open questions of one window part.</summary>
  /// <remarks>An answer handler may Add, but must not Clear: the question that answers is still in use.</remarks>
  TDLQuestionList = class(TObjectList<TDLQuestion>)
  public
    /// <summary>Delivers every answer that is complete and drops its question.</summary>
    procedure PollAll;
  end;

implementation

constructor TDLQuestion.Create(const pExe, pArgs: string; const pOnAnswer: TProc<Integer, string>);
begin
  inherited Create;
  FOnAnswer := pOnAnswer;
  FRun := TDLEngineRun.Create(pExe, pArgs);
end;

destructor TDLQuestion.Destroy;
begin
  FRun.Free;
  inherited;
end;

function TDLQuestion.Poll: Boolean;  // dl:ok separate-query-from-modifier@5299 -- REVIEWED 2026-12-25 CONSOLE27: a poll: it takes the new output and tells whether the run has ended
begin
  Result := FRun.Finished;
  FText := FText + FRun.Drain;
  if Result then
    FOnAnswer(FRun.ExitCode, FText);
end;

procedure TDLQuestionList.PollAll;
var
  I: Integer;
  Question: TDLQuestion;
begin
  I := 0;
  while I < Count do
  begin
    Question := Items[I];
    if Question.Poll then
      Remove(Question)
    else
      Inc(I);
  end;
end;

end.
