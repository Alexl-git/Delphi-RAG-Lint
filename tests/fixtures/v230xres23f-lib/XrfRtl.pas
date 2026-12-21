unit XrfRtl;

{ Plays a project copy of System.SysUtils: DeleteFile and Sleep, as the RTL declares them. }

interface

function DeleteFile(const FileName: string): Boolean;
procedure Sleep(milliseconds: Cardinal);
function XrfOnly(const S: string): Boolean;

implementation

function DeleteFile(const FileName: string): Boolean;
begin
  Result:= FileName <> '';
end;

procedure Sleep(milliseconds: Cardinal);
begin
end;

function XrfOnly(const S: string): Boolean;
begin
  Result:= S <> '';
end;

end.
