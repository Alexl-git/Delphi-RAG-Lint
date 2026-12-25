unit DRagLint.Console.CallView;

/// <summary>The engine behind the Calls page: one `drag-lint lsp` process on the database of the project bar, started when the page first
/// asks something.</summary>
/// <remarks>The page itself is the callers view of the RAD Studio plugin (DragLint.Plugin.CallView, DragLint.Plugin.CallViewPanel). Main
/// thread only; nothing here waits.</remarks>

interface

uses
  DragLint.Plugin.CallView,
  DragLint.Plugin.LspClient;

type
  /// <summary>Owns the process.</summary>
  TDLCallViewServer = class
  strict private
    FClient: TDragLintLspClient;
    FEngine: string;
    FDb: string;
    FRetryAt: UInt64;
    function Client: TDragLintLspClient;
    function WhyNot: string;
  public
    /// <summary>Ends the process.</summary>
    destructor Destroy; override;
    /// <summary>Which engine and database to use; a change ends the process, the next question starts a new one.</summary>
    /// <param name="pEngine">Full path of drag-lint.exe; '' = none.</param>
    /// <param name="pDb">The database; '' = none.</param>
    procedure Configure(const pEngine, pDb: string);
    /// <summary>Ends the process: the index was built again.</summary>
    procedure Restart;
    /// <summary>What the view asks; valid while this object lives.</summary>
    /// <returns>A new adapter.</returns>
    function NewEngine: ICallViewEngine;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  DragLint.Plugin.CallViewLsp,
  DRagLint.Core.EngineHold;

const
  RETRY_MS = 3000; { an engine that ends at once is not started in a loop }

destructor TDLCallViewServer.Destroy;
begin
  Restart;
  inherited;
end;

procedure TDLCallViewServer.Restart;
begin
  if Assigned(FClient) then
  begin
    FClient.Stop;
  end;
  FreeAndNil(FClient);
  FRetryAt := 0;
end;

procedure TDLCallViewServer.Configure(const pEngine, pDb: string);
begin
  if SameText(FEngine, pEngine) and SameText(FDb, pDb) then
  begin
    Exit;
  end;
  Restart;
  FEngine := pEngine;
  FDb := pDb;
end;

function TDLCallViewServer.Client: TDragLintLspClient;
var
  SecondsLeft: Integer;
begin
  if (FEngine = '') or (FDb = '') then
  begin
    Exit(nil);
  end;
  if Assigned(FClient) and (EngineIsHeld(SecondsLeft) or not FClient.IsAlive or FClient.IsStuck) then
  begin
    Restart;
    FRetryAt := GetTickCount64 + RETRY_MS;
  end;
  if (not Assigned(FClient)) and (GetTickCount64 >= FRetryAt) and not EngineIsHeld(SecondsLeft) then
  begin
    FRetryAt := GetTickCount64 + RETRY_MS;
    FClient := TDragLintLspClient.Create;
    if FClient.Start(FEngine, [FDb]) then
    begin
      FClient.InitializeAsync(nil)
    end
    else
    begin
      FreeAndNil(FClient);
    end;
  end;
  Result := FClient;
end;

function TDLCallViewServer.WhyNot: string;
var
  SecondsLeft: Integer;
begin
  if FEngine = '' then
  begin
    Result := 'No engine found.'
  end
  else if FDb = '' then
  begin
    Result := 'No index: open a project first.'
  end
  else if EngineIsHeld(SecondsLeft) then
  begin
    Result := EngineHoldNote(SecondsLeft)
  end
  else
  begin
    Result := 'Starting the engine ...';
  end;
end;

function TDLCallViewServer.NewEngine: ICallViewEngine;
begin
  Result := TCallViewLspEngine.Create(Client, WhyNot);
end;

end.
