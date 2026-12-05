unit UReach;

interface

type
  IGreeter = interface
    ['{6E1C9A52-3D4B-4C1E-9F00-1670000000A1}']
    procedure Greet;
  end;

  TGreeter = class(TInterfacedObject, IGreeter)
  public
    procedure Greet;
  end;

  TBase = class
  public
    procedure Run; virtual;
  end;

  TDerived = class(TBase)
  public
    procedure Run; override;
  end;

  TOther = class(TBase)
  public
    procedure Run; override;
  end;

  TDeep = class
  public
    procedure D1;
    procedure D2;
    procedure D3;
    procedure D4;
    procedure D5;
    procedure D6;
    procedure D7;
    procedure D8;
    procedure D9;
    procedure D10;
  end;

  TFoo = class
  private
    function GetValue: Integer;
  public
    procedure Run;
    procedure Quiet;
    procedure Talk;
    property Value: Integer read GetValue;
  end;

procedure ShowDone;

implementation

uses
  Vcl.Dialogs;

procedure LocalHelper;
begin
  ShowMessage('helper');
end;

procedure ShowDone;
begin
  ShowMessage('done');
end;

procedure TGreeter.Greet;
begin
  ShowMessage('hello');
end;

procedure TBase.Run;
begin
end;

procedure TDerived.Run;
begin
  ShowMessage('derived');
end;

procedure TOther.Run;
begin
  inherited Run;
end;

procedure TDeep.D1;
begin
  D2;
end;

procedure TDeep.D2;
begin
  D3;
end;

procedure TDeep.D3;
begin
  D4;
end;

procedure TDeep.D4;
begin
  D5;
end;

procedure TDeep.D5;
begin
  D6;
end;

procedure TDeep.D6;
begin
  D7;
end;

procedure TDeep.D7;
begin
  D8;
end;

procedure TDeep.D8;
begin
  D9;
end;

procedure TDeep.D9;
begin
  D10;
end;

procedure TDeep.D10;
begin
  ShowMessage('deep');
end;

function TFoo.GetValue: Integer;
begin
  ShowMessage('value');
  Result:= 1;
end;

procedure TFoo.Run;
begin
  LocalHelper;
end;

procedure TFoo.Quiet;
begin
end;

procedure TFoo.Talk;
begin
  { ShowMessage('only a comment') }
  Writeln('ShowMessage(''only a string'')');
end;

end.
