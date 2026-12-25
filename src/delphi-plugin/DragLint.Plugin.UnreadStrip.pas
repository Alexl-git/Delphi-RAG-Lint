unit DragLint.Plugin.UnreadStrip;

{ LOCK28 (2.8): the strip at the top of a settings page that says why the page could not read its file, with a button to try
  again. One look for every settings page of the plugin and of DL Console. No colors of its own: the page's theme decides. }

interface

uses
  System.Classes
  , Vcl.Controls
  , Vcl.ExtCtrls
  , Vcl.StdCtrls
  ;

type
  /// <summary>A strip with the reason and the button "Try again"; not visible while there is no reason.</summary>
  /// <remarks>UI thread only. The page switches its fields off itself.</remarks>
  TUnreadStrip = class(TPanel)
  strict private
    FText: TLabel;
    FWhy : string;
    procedure MoveOthers(pBy: Integer);
  public
    /// <summary>Creates the strip, not visible, at the top of the page.</summary>
    /// <param name="pPage">Parent and owner.</param>
    /// <param name="pOnTryAgain">Called by the button.</param>
    constructor CreateIn(pPage: TWinControl; const pOnTryAgain: TNotifyEvent);
    /// <summary>Shows the strip with a reason, or hides it.</summary>
    /// <param name="pWhy">The sentence of TSettingsStamp.WhyNotShown; '' hides the strip.</param>
    /// <remarks>Moves the controls of the page that have a fixed place, so that it covers none of them.</remarks>
    procedure Tell(const pWhy: string);
    /// <summary>The reason on show; '' while the page could read its file.</summary>
    property Why: string read FWhy;
  end;

implementation

const
  STRIP_H  = 64;
  BUTTON_W = 90;
  GAP      = 8;

constructor TUnreadStrip.CreateIn(pPage: TWinControl; const pOnTryAgain: TNotifyEvent);
begin
  inherited Create(pPage);
  Visible:= False;
  BevelOuter:= bvNone;
  ShowCaption:= False;
  Parent:= pPage;
  Align:= alTop;
  Height:= ScaleValue(STRIP_H);
  var Again: TButton:= TButton.Create(Self);
  Again.Parent:= Self;
  Again.Caption:= 'Try again';
  Again.AlignWithMargins:= True;
  Again.Align:= alRight;
  Again.Width:= ScaleValue(BUTTON_W);
  Again.OnClick:= pOnTryAgain;
  FText:= TLabel.Create(Self);
  FText.Parent:= Self;
  FText.AlignWithMargins:= True;
  FText.Margins.Left:= ScaleValue(GAP);
  FText.Align:= alClient;
  FText.WordWrap:= True;
end;

procedure TUnreadStrip.MoveOthers(pBy: Integer);
begin
  for var I: Integer:= 0 to Parent.ControlCount - 1 do
    if Parent.Controls[I].Align = alNone then Parent.Controls[I].Top:= Parent.Controls[I].Top + pBy;
end;

procedure TUnreadStrip.Tell(const pWhy: string);
begin
  FText.Caption:= if pWhy = '' then '' else pWhy + ' Nothing on this page is saved until it is read.';
  if (pWhy = '') <> (FWhy = '') then
  begin
    MoveOthers(if pWhy = '' then -Height else Height);
    Top:= 0; { above the other strips of the page }
    Visible:= pWhy <> '';
  end;
  FWhy:= pWhy;
end;

end.