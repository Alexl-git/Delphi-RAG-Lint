unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure Run;
begin
  try
    Writeln('a');
  except
    on E: EConvertError do Writeln('x');
    on E: EConvertError do Writeln('x');
  end;
  try
    Writeln('b');
  except
    on E: EConvertError do Writeln('x');
    on E: EConvertError do Writeln('x'); on E: EAbort do Writeln('y');
  end;
  try
    Writeln('c');
  except
    on E: EConvertError do Writeln('x');
    on E: EConvertError do Writeln('x'); // a note
  end;
end;

end.
