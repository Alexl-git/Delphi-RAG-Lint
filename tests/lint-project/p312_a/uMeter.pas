unit uMeter;

{ A control is freed by the control that owns it, and by its parent. }

interface

uses
  Vcl.ExtCtrls;

type
  TMeter = class
  public
    Parent: TObject;
    constructor Create(AOwner: TObject);
  end;

  TDisplay = class
  private
    FPanel: TPanel;
    FMeter: TMeter;
    FView: TMeter;
    FLost: TMeter;
  public
    constructor Create(APanel: TPanel);
    destructor Destroy; override;
  end;

implementation

constructor TMeter.Create(AOwner: TObject);
begin
end;

constructor TDisplay.Create(APanel: TPanel);
begin
  FPanel := APanel;
  FMeter := TMeter.Create(FPanel); // OK field-created-not-freed
  FView := TMeter.Create(nil); // OK field-created-not-freed
  FView.Parent := APanel;
  FLost := TMeter.Create(nil); // HIT field-created-not-freed
end;

destructor TDisplay.Destroy;
begin
  inherited;
end;

end.