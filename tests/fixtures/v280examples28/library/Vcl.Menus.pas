unit Vcl.Menus;

{ Stand-in for the VCL unit: just the declarations the rule examples need. }

interface

uses
  System.Classes;

type
  TMenuItem = class(TComponent)
  private
    FCaption: string;
    FOnClick: TNotifyEvent;
    FShortCut: Word;
  published
    property Caption: string read FCaption write FCaption;
    property OnClick: TNotifyEvent read FOnClick write FOnClick;
    property ShortCut: Word read FShortCut write FShortCut;
  end;

  TMainMenu = class(TComponent)
  end;

implementation

end.
