unit GUtil;

{ COPYBIND-167 fixture (1.67): the project's own routines named like two routines lib\System.Classes declares
  (GText, GYear). GMain uses System.Classes in its interface and GUtil in its implementation, so the compiler
  -- and the resolver through the library -- takes these. Read by run_v167_COPYBIND.ps1 R1 / R2. }

interface

function GText(const B: Boolean): string;
function GYear: Word;

implementation

function GText(const B: Boolean): string;
begin
  Result:= if B then 'yes' else 'no';
end;

function GYear: Word;
begin
  Result:= 2026;
end;

end.