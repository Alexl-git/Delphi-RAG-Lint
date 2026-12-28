unit uWatchedMem;

{ 2.11 SELF311: a leak tool declares FreeAndNil a second time, so the index cannot tell which one uWatched calls. }

interface

procedure FreeAndNil(const [ref] AObj: TObject);

implementation

procedure FreeAndNil(const [ref] AObj: TObject);
begin
  AObj.Free;
  TObject(Pointer(@AObj)^):= nil;
end;

end.
