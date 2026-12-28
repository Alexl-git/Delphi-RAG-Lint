unit FMX.StdCtrls;

{ A stand-in: the second class of the name TLabel, so that a bare TLabel is ambiguous. }

interface

uses
  System.Classes;

type
  TLabel = class(TComponent)
  private
    FText: string;
  published
    property Text: string read FText write FText;
  end;

implementation

end.