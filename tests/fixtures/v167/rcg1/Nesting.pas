unit Nesting;

interface

uses
  System.SysUtils;

procedure Deep;
procedure Wide;
procedure Fine;
procedure WithLambda;

implementation

procedure Deep;

  procedure L1;

    procedure L2;  // FIRE routine-nesting-depth
    begin
      Writeln('l2');
    end;

  begin
    L2;
  end;

begin
  L1;
end;

procedure Wide;  // FIRE routine-nesting-depth

  procedure A;
  begin
    Writeln('a');
  end;

  procedure B;
  begin
    Writeln('b');
  end;

  procedure C;
  begin
    Writeln('c');
  end;

  procedure D;
  begin
    Writeln('d');
  end;

begin
  A;
  B;
  C;
  D;
end;

procedure Fine;

  procedure A;
  begin
    Writeln('a');
  end;

  procedure B;
  begin
    Writeln('b');
  end;

  procedure C;
  begin
    Writeln('c');
  end;

begin
  A;
  B;
  C;
end;

procedure WithLambda;

  procedure Inner;
  var
    P: TProc;
  begin
    P := procedure
      begin
        Writeln('lambda');
      end;
    P;
  end;

begin
  Inner;
end;

end.