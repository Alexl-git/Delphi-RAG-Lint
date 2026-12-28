unit Vcl.Menus;

interface

uses
  System.Classes;

type
  TMenuItem = class(TComponent)
  published
    property Caption: string read FCaption write FCaption;
    property ShortCut: Word read FShortCut write FShortCut;
  end;
  TMenu = class(TComponent)
  end;
  TMainMenu = class(TMenu)
  end;

implementation

end.
