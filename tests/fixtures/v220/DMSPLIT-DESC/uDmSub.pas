unit uDmSub;

{ D12C fixture: the descendant of DmRoot; its own consumers reach DmRoot's datasets through it. }

interface

uses
  System.Classes, uDmRoot;

type
  TDmSub = class(TDmRoot)
  end;

var
  DmSub: TDmSub;

implementation

{$R *.dfm}

end.