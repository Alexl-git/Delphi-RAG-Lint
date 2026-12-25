unit Vcl.ActnList;

{ Stand-in for the VCL unit: just the declarations the rule examples need. }

interface

uses
  System.Classes;

type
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
