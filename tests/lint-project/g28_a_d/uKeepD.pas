unit uKeepD;

{ The harmless shapes behind the exemption: each must stay silent. }

interface

uses
  System.Classes;

type
  TBox = class(TComponent)
  public
    Size: Integer;
    Width: Integer;
    Half: Integer;
    procedure Fit;
  end;
  THost = class(TComponent)
  public
    Size: Integer;
    Width: Integer;
    procedure Go;
  end;

implementation

procedure TBox.Fit; begin Width := 7; end;

procedure THost.Go;
begin
  with TBox.Create(nil) do
  begin
    Fit;
    Half := Width div 2; // OK with-hides-outer-symbol
    Width := Self.Width; // OK with-hides-outer-symbol
    Half := Width; // OK with-hides-outer-symbol
    Free;
  end;
end;

end.
