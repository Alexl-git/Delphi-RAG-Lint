unit DragLint.Plugin.IndexWait;
{ IDECLOSE29. A refactoring that wrote files leaves the project index behind the source until the queued index job is
  done. A command that asks the index which symbol is at the caret (Rename Symbol) waits here instead of asking an index
  that still has the old name. No ToolsAPI: the index question is a function parameter, so a test can answer it. }

interface

uses
  System.SysUtils
  ;

const
  /// <summary>Longest wait: an index job that is held or hangs must not keep the command away for good.</summary>
  INDEX_WAIT_LIMIT_MS = 60000;

/// <summary>Runs pThen at once when no index job is open, else as soon as the last one has ended.</summary>
/// <param name="pWhat">The command as the user knows it ('Rename Symbol'); used in the note.</param>
/// <param name="pIndexJobOpen">Is an index job running or queued? Asked again every 200 ms.</param>
/// <param name="pNote">Shows the text of what the command waits for, and '' when the wait is over.</param>
/// <param name="pThen">The command itself. Called once, on the main thread.</param>
/// <param name="pLimitMs">After this time pThen runs although the index job is still open.</param>
/// <remarks>Main thread only. One wait at a time: a second call replaces the first, whose pThen is dropped, so pressing the
/// key twice opens one dialog.</remarks>
procedure WhenIndexReady(const pWhat: string; const pIndexJobOpen: TFunc<Boolean>; const pNote: TProc<string>; const pThen: TProc;
  pLimitMs: Cardinal = INDEX_WAIT_LIMIT_MS);

/// <summary>Drops a wait that is under way; its command does not run.</summary>
/// <remarks>Main thread only; called when the plugin is unloaded.</remarks>
procedure CancelIndexWait;

implementation

uses
  Vcl.ExtCtrls
  , Winapi.Windows
  ;

const
  POLL_MS = 200;

type
  TIndexWait = class
  private
    FTimer: TTimer;
    FOpen : TFunc<Boolean>;
    FNote : TProc<string>;
    FThen : TProc;
    FUntil: UInt64;
    procedure Tick(Sender: TObject);
  public
    constructor Create(const pOpen: TFunc<Boolean>; const pNote: TProc<string>; const pThen: TProc; pLimitMs: Cardinal);
    destructor Destroy; override;
  end;

var
  GWait: TIndexWait = nil;

constructor TIndexWait.Create(const pOpen: TFunc<Boolean>; const pNote: TProc<string>; const pThen: TProc; pLimitMs: Cardinal);
begin
  inherited Create;
  FOpen:= pOpen;
  FNote:= pNote;
  FThen:= pThen;
  FUntil:= GetTickCount64 + pLimitMs;
  FTimer:= TTimer.Create(nil);
  FTimer.Interval:= POLL_MS;
  FTimer.OnTimer:= Tick;
end;

destructor TIndexWait.Destroy;
begin
  FTimer.Free;
  inherited;
end;

procedure TIndexWait.Tick(Sender: TObject);
begin
  if FOpen() and (GetTickCount64 < FUntil) then Exit;
  FTimer.Enabled:= False; { the command may open a modal dialog, which pumps this timer's messages }
  var Command: TProc:= FThen;
  FThen:= nil;
  FNote('');
  if Assigned(Command) then Command();
  { This object is freed by the next WhenIndexReady or by CancelIndexWait, never inside its own timer event. }
end;

procedure CancelIndexWait;
begin
  FreeAndNil(GWait);
end;

procedure WhenIndexReady(const pWhat: string; const pIndexJobOpen: TFunc<Boolean>; const pNote: TProc<string>; const pThen: TProc;
  pLimitMs: Cardinal);
begin
  CancelIndexWait;
  if not pIndexJobOpen() then
  begin
    pThen();
    Exit;
  end;
  pNote(pWhat + ' waits until the index knows the last change...');
  GWait:= TIndexWait.Create(pIndexJobOpen, pNote, pThen, pLimitMs);
end;

initialization

finalization
  CancelIndexWait;

end.