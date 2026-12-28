unit Vcl.ActnList;

interface

uses
  System.Classes;

type
  TCustomActionList = class(TComponent)
  end;
  TActionList = class(TCustomActionList)
  end;
  TContainedAction = class(TComponent)
  end;
  TAction = class(TContainedAction)
  published
    property Caption: string read FCaption write FCaption;
    property Hint: string read FHint write FHint;
    property ShortCut: Word read FShortCut write FShortCut;
  end;

implementation

end.
