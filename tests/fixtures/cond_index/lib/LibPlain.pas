unit LibPlain;

{ COND-EXT fixture: no user conditional -- only an environment one, so its active code is the
  same under every fixture project. }

interface

type
  TLibPlain = class
  public
    procedure Bar;
{$IFDEF MSWINDOWS}
    procedure WinBar;
{$ENDIF}
  end;

implementation

procedure TLibPlain.Bar;
begin
end;

{$IFDEF MSWINDOWS}
procedure TLibPlain.WinBar;
begin
end;
{$ENDIF}

end.
