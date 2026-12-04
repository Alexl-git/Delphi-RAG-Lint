unit FrameU;

// EXT-DFMEV fixture: a frame root (TFrame1); TOtherFrame is a second frame class in the same unit.

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TFrame1 = class(TFrame)
    Button1: TButton;
    procedure Button1Click(Sender: TObject);
  end;

  TOtherFrame = class(TFrame)
    procedure Button1Click(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TFrame1.Button1Click(Sender: TObject);
begin
end;

procedure TOtherFrame.Button1Click(Sender: TObject);
begin
end;

end.
