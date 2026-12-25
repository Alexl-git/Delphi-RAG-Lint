unit uOpenClass;

{ public-field without a visibility word (mark HIT) and member-hides-ancestor-member in a helper (mark HIDE). }

interface

uses
  System.Classes;

type
  TOpen = class
    Extra: Integer; // HIT
    procedure Show;
  end;

  TOpenChild = class(TComponent)
    Streamed: TComponent;
    procedure Show;
  end;

  TOpenData = class
    Plain: Integer;
  end;

  TOpenRecord = record
    Value: Integer;
    procedure Show;
  end;

  THidden = class
  private
    FKept: Integer;
  public
    procedure Show;
    procedure Late; virtual;
  end;

  THiddenHelper = class helper for THidden
  public
    procedure Late; // HIDE
    procedure Show; // HIDE
    procedure Added;
  end;

implementation

procedure TOpen.Show;
begin
  Writeln(Extra);
end;

procedure TOpenChild.Show;
begin
  Writeln(Streamed.Name);
end;

procedure TOpenRecord.Show;
begin
  Writeln(Value);
end;

procedure THidden.Show;
begin
  Writeln(FKept);
end;

procedure THidden.Late;
begin
  Inc(FKept);
end;

procedure THiddenHelper.Late;
begin
  Writeln('late');
end;

procedure THiddenHelper.Show;
begin
  Writeln('show');
end;

procedure THiddenHelper.Added;
begin
  Writeln('added');
end;

end.