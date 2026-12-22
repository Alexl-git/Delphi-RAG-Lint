unit FormatSpecInvalid;

interface

implementation

uses System.SysUtils;

procedure Bad;
var
  S: string;
begin
  S := Format('bad %q', [1]);
  S := Format('100%', []);
  S := Format('x %-', []);
  S := Format('%*', [5]);
  S := Format('%.d', [5]);
  FmtStr(S, '%q', [1]);
end;

procedure Good;
var
  S, T: string;
begin
  S := Format('50%% done', []);
  S := Format('%0:s %0:s', ['a']);
  S := Format('%-10s|', ['a']);
  S := Format('%*d', [5, 3]);
  S := Format('%5.2f %.3d %x %m', [1.5, 2, 255, 3.0]);
  S := Format('%.*f', [2, 1.5]);
  S := Format(T, [1]);
  S := Format('a' + 'b', []);
  FmtStr(S, '%s', ['a']);
end;

end.