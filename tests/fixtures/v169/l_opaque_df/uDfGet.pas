unit uDfGet;

{ 1.69 L-OPAQUE-REST data-flow fixture: a parenless method call `K.GetCmd` must flow like `K.GetCmd()`;
  a property read (`K.Cmd2`, getter Cmd) keeps its pre-1.69 rows. Read by DLT.V169lopaque.DataFlow. }

interface

type
  TKeeper = class
  public
    function GetCmd: string;
    function Cmd: string;
    property Cmd2: string read Cmd;
  end;

procedure UseParen(K: TKeeper; var S: string);
procedure UseBare(K: TKeeper; var S: string);
procedure UseParenLocal(var S: string);
procedure UseBareLocal(var S: string);
procedure UseProp(K: TKeeper; var S: string);

implementation

function TKeeper.GetCmd: string;
begin
  Result:= '';
end;

function TKeeper.Cmd: string;
begin
  Result:= '';
end;

procedure UseParen(K: TKeeper; var S: string);
begin
  S:= K.GetCmd();
end;

procedure UseBare(K: TKeeper; var S: string);
begin
  S:= K.GetCmd;
end;

procedure UseParenLocal(var S: string);
var
  K: TKeeper;
begin
  K:= TKeeper.Create;
  S:= K.GetCmd();
end;

procedure UseBareLocal(var S: string);
var
  K: TKeeper;
begin
  K:= TKeeper.Create;
  S:= K.GetCmd;
end;

procedure UseProp(K: TKeeper; var S: string);
begin
  S:= K.Cmd2;
end;

end.