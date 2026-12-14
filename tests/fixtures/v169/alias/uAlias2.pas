unit uAlias2;

{ 1.69 EXT169-ALIAS2 (facts for G-66 slice 2, request READ169-ALIAS ALIAS2-REQUEST.md):
  R1 recv events on obj sets whose only events are method calls (TwoInstances),
  R2 the depth-0 'escapes' summary of Self (Register, AttachTo, Me; none for SetCmd),
  R3 the alloc slot sits at the `Create` leaf, where the constructor's call ref is.
  Line and column numbers are pinned by tests\dltester\areas\v169alias\DLT.V169alias.Alias2.pas --
  edit both together. }

interface

type
  TKeeper = class;

  TOwner = class
  public
    FKeeper: TKeeper;
  end;

  TKeeper = class
  private
    FCmd: string;
  public
    constructor Create;
    procedure SetCmd(const S: string);
    function GetCmd: string;
    procedure Register;
    procedure AttachTo(O: TOwner);
    function Me: TKeeper;
  end;

var
  GKeepers: TList;

procedure TwoInstances;

implementation

constructor TKeeper.Create;
begin
  inherited Create;
end;

procedure TKeeper.SetCmd(const S: string);
begin
  FCmd:= S;
end;

function TKeeper.GetCmd: string;
begin
  Result:= FCmd;
end;

procedure TKeeper.Register;
begin
  GKeepers.Add(Self);
end;

procedure TKeeper.AttachTo(O: TOwner);
begin
  O.FKeeper:= Self;
end;

function TKeeper.Me: TKeeper;
begin
  Result:= Self;
end;

procedure Run(const S: string);
begin
end;

procedure TwoInstances;
var
  K1, K2: TKeeper;
begin
  K1:= TKeeper.Create;
  K2:= TKeeper.Create;
  K1.SetCmd(ParamStr(1));
  K2.SetCmd('notepad.exe');
  Run(K2.GetCmd);
end;

end.
