unit uMain;
interface
type
  TBox = class
  private
    FKept: Integer;
    FAlone: Integer;
    Worth: Integer;
    Price: Integer;
    procedure Inner;
    procedure Outer(AMore: Integer);
  public
    procedure Go(ALimit: Integer);
  end;
procedure Run(ALimit: Integer);
implementation
uses uHelp;
procedure TBox.Inner;
begin
  Writeln('inner');
end;
{$I methods.inc}
procedure TBox.Go(ALimit: Integer);
var
  Total, Seen: Integer;
begin
  Seen := 1;
  Total := 0;
  Worth := Price;
  Price := Worth;
  {$I body.inc}
  Seen := 2;
  Writeln(Seen);
end;
procedure Plain;
var
  Twice: Integer;
begin
  Twice := 1;
  Twice := 2;
  Writeln(Twice);
end;
procedure Run(ALimit: Integer);
begin
  var B := TBox.Create;
  try
    B.Go(ALimit);
    Plain;
{$IFDEF NEVERSET}
    {$I old.inc}
{$ENDIF}
  finally
    B.Free;
  end;
end;
procedure Calm;
var
  Loud: Integer;
begin
  Loud := 1;
  {$I calm.inc}
  Loud := 2;
  Writeln(Loud);
end;
end.
