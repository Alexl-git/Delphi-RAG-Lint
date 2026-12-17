unit NoRx;

interface

procedure RunNo;

implementation

procedure RunNo;
begin
  var N2 := TRx.Match('a');
  N2.Go;
end;

end.
