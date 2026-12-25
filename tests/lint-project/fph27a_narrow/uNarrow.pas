unit uNarrow;

interface

uses
  System.Generics.Collections;

type
  TFileMap = class
  private
    FCount: NativeInt;
    FItems: TList<string>;
  public
    procedure Fill;
    property Count: NativeInt read FCount;
    property Items: TList<string> read FItems;
  end;

implementation

procedure TFileMap.Fill;
var
  N: Integer;
  W: Word;
  C: Cardinal;
  Other: TFileMap;
begin
  Other:= Self;
  N:= FItems.Count;
  N:= FItems.IndexOf('a');
  N:= Other.Items.Count;
  N:= Other.Count; // HIT
  W:= FItems.Count; // HIT
  C:= FItems.IndexOf('a'); // HIT
end;

end.
