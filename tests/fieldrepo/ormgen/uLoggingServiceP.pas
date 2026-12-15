unit uLoggingServiceP;

{ Stub of the ORM3 unit of the same name: only what the generated DI unit uDIContainerConfig references (v169 ORM-TAIL). }

interface

uses
  System.SysUtils,
  iLoggingServiceP;

type
  TABZLoggingSys = class(TInterfacedObject, IABZLoggingSys)
  public
    procedure Warning(const AMsg: string; const AContext: TLogContext);
    procedure Trace(const AMsg: string; const AContext: TLogContext);
    procedure LogFireDACError(E: Exception; const AContext: TLogContext);
    procedure LogException(E: Exception; const AMsg: string; const AContext: TLogContext);
    procedure LogTransactionCommit(const AContext: TLogContext);
    procedure LogTransactionRollback(const AMsg: string; const AContext: TLogContext);
    procedure LogMessage(AType: TMessageType; const AMsg: string; ALevel: Integer);
  end;

implementation

procedure TABZLoggingSys.Warning(const AMsg: string; const AContext: TLogContext);
begin
  { stub: the lint fixture never logs }
end;

procedure TABZLoggingSys.Trace(const AMsg: string; const AContext: TLogContext);
begin
  { stub: the lint fixture never logs }
end;

procedure TABZLoggingSys.LogFireDACError(E: Exception; const AContext: TLogContext);
begin
  { stub: the lint fixture never logs }
end;

procedure TABZLoggingSys.LogException(E: Exception; const AMsg: string; const AContext: TLogContext);
begin
  { stub: the lint fixture never logs }
end;

procedure TABZLoggingSys.LogTransactionCommit(const AContext: TLogContext);
begin
  { stub: the lint fixture never logs }
end;

procedure TABZLoggingSys.LogTransactionRollback(const AMsg: string; const AContext: TLogContext);
begin
  { stub: the lint fixture never logs }
end;

procedure TABZLoggingSys.LogMessage(AType: TMessageType; const AMsg: string; ALevel: Integer);
begin
  { stub: the lint fixture never logs }
end;

end.
