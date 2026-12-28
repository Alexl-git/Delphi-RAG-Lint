unit uSwap;

interface

procedure Copy2(const ASource, ATarget: string; AOverwrite: Boolean);
procedure Resize(AWidth, AHeight: Integer);
function Compare(const AFirst, ASecond: string): Integer;
procedure Mixed(const AName: string; ACount: Integer);
procedure Run(const Source, Target: string; Width, Height, Count: Integer; const First, Second, Name: string);
procedure Split(const S: string; out Head, Tail: string);
procedure Both(const Source, Target: string);

implementation

procedure Copy2(const ASource, ATarget: string; AOverwrite: Boolean);
begin
end;

procedure Resize(AWidth, AHeight: Integer);
begin
end;

function Compare(const AFirst, ASecond: string): Integer;
begin
  Result := 0;
end;

procedure Mixed(const AName: string; ACount: Integer);
begin
end;

procedure Run(const Source, Target: string; Width, Height, Count: Integer; const First, Second, Name: string);
begin
  Copy2(Target, Source, True); // HIT
  Resize(Height, Width);
  if Compare(Second, First) = 0 then
    Mixed(Name, Count);
end;

procedure Split(const S: string; out Head, Tail: string);
begin
end;

{ Head is only the input, and Head2 and S say nothing about the order }
procedure SplitTwice(const Text: string);
var
  Head, Head2, Tail, Tail2: string;
begin
  Split(Text, Head, Tail);
  Split(Head, Head2, Tail2);
end;

{ there and back: on purpose }
procedure Both(const Source, Target: string);
begin
  Copy2(Source, Target, True);
  Copy2(Target, Source, True);
end;

end.
