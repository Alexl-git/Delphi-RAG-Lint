unit xfp;

interface

uses
  System.SysUtils;

type
  EDbErr = class(Exception);
  EBar = class(Exception);
  EBaz = class(Exception);
  EInvalidOp = class(Exception);

  IStore = interface
    ['{6A1D3C55-0B7E-4C61-9C1E-2F4B8E0A7D11}']
    /// <summary>Writes the rows.</summary>
    /// <exception cref="EInvalidOp">The store is read-only.</exception>
    procedure Put;
    /// <summary>Reads the rows.</summary>
    procedure Get;
  end;

  TStore = class(TInterfacedObject, IStore)
  public
    procedure Put;
    procedure Get;
  end;

  TStage = class
  private
    FStore: IStore;
  public
    /// <summary>Runs the stage.</summary>
    /// <exception cref="EInvalidOp">Propagated from Put.</exception>
    procedure Run;
    /// <summary>Runs the read half.</summary>
    /// <exception cref="EInvalidOp">Wrong: Get declares no such contract.</exception>
    procedure RunGet;
  end;

/// <summary>Does nothing.</summary>
procedure Helper;
/// <summary>Re-raises from a catch-all handler.</summary>
/// <exception cref="EDbErr">Re-raised for every other failure.</exception>
procedure ExecCatchAll;
/// <summary>Re-raises from a bare except block.</summary>
/// <exception cref="EDbErr">Re-raised.</exception>
procedure ExecBareExcept;
/// <summary>Re-raises EBar only.</summary>
/// <exception cref="EBar">Re-raised.</exception>
procedure ExecNarrowSame;
/// <summary>Re-raises EBar only.</summary>
/// <exception cref="EBaz">Wrong: only EBar is re-raised.</exception>
procedure ExecNarrow;
/// <summary>Swallows everything.</summary>
/// <exception cref="EDbErr">Wrong: swallowed.</exception>
procedure ExecSwallow;
/// <summary>Engine-written stale tag.</summary>
/// <exception cref="Exception"><!-- drag-lint:auto exc -->via xfp.Helper: gone</exception>
procedure AutoStale;
/// <summary>Hand-written stale tag.</summary>
/// <exception cref="Exception">Hand written and wrong.</exception>
procedure HandStale;
/// <summary>Four hops from its raise.</summary>
procedure Deep0;
/// <summary>Calls Deep0.</summary>
procedure Deep1;
/// <summary>Calls Deep1.</summary>
procedure Deep2;
/// <summary>Calls Deep2; its contract names the class (accepted: Deep0 is three hops away).</summary>
/// <exception cref="EBaz">Propagated from Deep0.</exception>
procedure Deep3;
/// <summary>Calls Deep3, a DOCUMENTED bodied callee.</summary>
/// <exception cref="EBaz">Propagated from Deep3.</exception>
procedure TopViaContract;
/// <summary>Calls Helper, which documents nothing.</summary>
/// <exception cref="EBaz">Wrong: nothing below raises it.</exception>
procedure TopNoContract;

implementation

procedure TStore.Put;
begin
  raise EInvalidOp.Create('read-only');
end;

procedure TStore.Get;
begin
end;

procedure TStage.Run;
begin
  FStore.Put;
end;

procedure TStage.RunGet;
begin
  FStore.Get;
end;

procedure Helper;
begin
end;

procedure ExecCatchAll;
begin
  try
    Helper;
  except on E: Exception do
    if E.Message <> '' then raise;
  end;
end;

procedure ExecBareExcept;
begin
  try
    Helper;
  except
    raise;
  end;
end;

procedure ExecNarrowSame;
begin
  try
    Helper;
  except on E: EBar do
    raise;
  end;
end;

procedure ExecNarrow;
begin
  try
    Helper;
  except on E: EBar do
    raise;
  end;
end;

procedure ExecSwallow;
begin
  try
    Helper;
  except on E: Exception do
    ;
  end;
end;

procedure AutoStale;
begin
  Helper;
end;

procedure HandStale;
begin
  Helper;
end;

procedure Deep0;
begin
  raise EBaz.Create('deep');
end;

procedure Deep1;
begin
  Deep0;
end;

procedure Deep2;
begin
  Deep1;
end;

procedure Deep3;
begin
  Deep2;
end;

procedure TopViaContract;
begin
  Deep3;
end;

procedure TopNoContract;
begin
  Helper;
end;

end.
