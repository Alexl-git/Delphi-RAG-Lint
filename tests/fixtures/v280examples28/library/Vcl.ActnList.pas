unit Vcl.ActnList;

{ Stand-in for the VCL unit: just the declarations the rule examples need. }

interface

uses
  System.Classes;

type
  TCustomActionList = class(TComponent)
  end;

  TActionList = class(TCustomActionList)
  end;

  TAction = class(TComponent)
  private
    FCaption: string;
    FOnExecute: TNotifyEvent;
  published
    property Caption: string read FCaption write FCaption;
    property OnExecute: TNotifyEvent read FOnExecute write FOnExecute;
  end;

implementation

end.
