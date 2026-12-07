unit lslog;
interface
implementation
uses System.SysUtils;
procedure ResolveLog(const S: string);
begin
end;
procedure P(X: Double; var S: string);
begin
  Writeln(ErrOutput, Format('  %-14s %8.2f s', ['walk', X]));
  ResolveLog(Format('fts rebuilt [%.1fs]', [X]));
  S:= Format('%.2f', [X]);
  S:= FloatToStr(X);
end;
end.