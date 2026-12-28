unit Vcl.Menus;

interface

uses
  System.Classes;

type
  TMenuItem = class(TComponent)
  published
    property Caption: string read FCaption write FCaption;
  end;
  TMainMenu = class(TComponent)
  end;

implementation

end.
