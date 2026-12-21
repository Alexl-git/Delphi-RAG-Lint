unit uLs3Lib;

{ 2.1 lane N27 (LINTSPEED3C): stand-ins for the RTL / VCL classes the thread rules prove ancestry
  through, indexed into a scratch library DB. }

interface

type
  TComponent = class
  end;

  TControl = class(TComponent)
  public
    Caption: string;
  end;

  TLabel = class(TControl)
  end;

  TThread = class
  public
    procedure Execute; virtual;
  end;

implementation

procedure TThread.Execute;
begin
end;

end.
