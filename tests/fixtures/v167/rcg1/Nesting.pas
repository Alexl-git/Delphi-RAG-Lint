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
    procedure L2;  { nested 2 levels deep: silent since 1.68 (max_depth 2, DEFAULTS168) }
      procedure L3;  // FIRE routine-nesting-depth
      begin
        Writeln('l3');
      end;
    begin
      L3;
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

  procedure E;
  begin
    Writeln('e');
  end;

  procedure F;
  begin
    Writeln('f');
  end;

  procedure G;
  begin
    Writeln('g');
  end;

begin
  A;
  B;
  C;
  D;
  E;
  F;
  G;
end;

{ six nested routines: silent since 1.68 (max_nested 6, DEFAULTS168) }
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

  procedure D;
  begin
    Writeln('d');
  end;

  procedure E;
  begin
    Writeln('e');
  end;

  procedure F;
  begin
    Writeln('f');
  end;

begin
  A;
  B;
  C;
  D;
  E;
  F;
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