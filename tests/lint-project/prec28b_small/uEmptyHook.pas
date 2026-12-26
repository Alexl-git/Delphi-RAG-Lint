unit uEmptyHook;

{ missing-inherited-call: an ancestor whose Paint is empty has no work to skip (PREC28-B). }

interface

type
  THook = class
  protected
    procedure Paint; virtual;
    procedure Loaded; virtual;
  end;

  TButtonHook = class(THook)
  protected
    procedure Paint; override;
    procedure Loaded; override; // the body is the finding
  end;

implementation

procedure THook.Paint;
begin
end;

procedure THook.Loaded;
begin
  Writeln('loaded');
end;

procedure TButtonHook.Paint;
begin
  Writeln('button');
end;

procedure TButtonHook.Loaded; // HIT
begin
  Writeln('button loaded');
end;

end.
