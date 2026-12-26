unit uLibraryDrop;

{ rtl-result-discarded: a line with the mark HIT is reported, every other line is not. LibText is only in the library index. }

interface

uses
  LibText;

type
  TChild = class(TLibBase)
  public
    procedure Run(const pText: string);
  end;

  TLost = class(TNowhere)
  public
    procedure Run(const pText: string);
  end;

  TPlain = class
  public
    procedure Run(const pText: string);
  end;

procedure Drop(pText: string; pNumber: Integer; pWorker: TLibWorker);
function CountOf(const pText: string; pChar: Char): Integer;

implementation

function CountOf(const pText: string; pChar: Char): Integer;
begin
  Writeln(pText);
  Result := Ord(pChar);
end;

procedure TChild.Run(const pText: string);
begin
  Squeeze(pText);
  LibText.Squeeze(pText); // HIT
end;

procedure TLost.Run(const pText: string);
begin
  Squeeze(pText);
end;

procedure TPlain.Run(const pText: string);
begin
  Squeeze(pText); // HIT
end;

procedure Drop(pText: string; pNumber: Integer; pWorker: TLibWorker);
begin
  Squeeze(pText); // HIT
  Twice(pNumber); // HIT
  Twice(pNumber + 1); // HIT
  LibText.CountOf(pText, 'a'); // HIT
  if pNumber > 0 then
    LibText.Squeeze(pText); // HIT

  CountOf(pText, 'a');
  Counted(pText);
  NeedText(pText);
  NeedDeep(pText);
  Take(pText);
  Same(pNumber);
  NameOf(pWorker);
  Peek(@pNumber);
  Outside(pNumber);
  Built(pNumber);
  Shout(pText);
  pText := Squeeze(pText);
  Writeln(Twice(pNumber));
end;

end.
