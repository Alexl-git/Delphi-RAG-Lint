unit uLoop;
interface
uses System.Classes;
type
  TReader = class(TThread)
  private
    FLeft: Integer;
    function NextItem: Boolean;
  protected
    procedure Execute; override;
  end;
  TWriter = class(TThread)
  private
    FLeft: Integer;
    function NextItem: Boolean;
  protected
    procedure Execute; override;
  end;
  TBaseReader = class(TThread)
  protected
    function More: Boolean;
  end;
  TLineReader = class(TBaseReader)
  protected
    procedure Execute; override;
  end;
implementation
function TBaseReader.More: Boolean;
begin
  Result := not Terminated;
end;
procedure TLineReader.Execute;
begin
  while More do // OK thread-loop-without-terminated
    Sleep(10);
end;
function TReader.NextItem: Boolean;
begin
  Dec(FLeft);
  Result := not Terminated and (FLeft > 0);
end;
procedure TReader.Execute;
begin
  while NextItem do // OK thread-loop-without-terminated
    Sleep(10);
end;
function TWriter.NextItem: Boolean;
begin
  Result := True;
end;
procedure TWriter.Execute;
begin
  while NextItem do // HIT thread-loop-without-terminated
    Sleep(10);
end;
end.