unit uSender;

{ 2.20, unsafe-typecast-without-is: the form file says which components call an event handler. }

interface

uses
  uBase;

type
  TSenderForm = class(TForm)
    cbMode: TCombo;
    cbWide: TWideCombo;
    edName: TEdit;
    grList: TGrid;
    cxMode: TcxCombo;
    cxName: TcxCustomEdit;
    procedure ModeChange(Sender: TObject);
    procedure ModeExit(Sender: TObject);
    procedure ModeLater(Sender: TObject);
    procedure ModeCalled(Sender: TObject);
    procedure ModeReplaced(Sender: TObject);
    procedure ModeNested(Sender: TObject);
    procedure PartChange(Sender: TObject);
    procedure EditorChange(Sender: TObject);
    procedure EditorBoth(Sender: TObject);
    procedure EditorPart(Sender: TObject);
    procedure NobodyCalls(Sender: TObject);
    procedure Inherited1(Sender: TObject);
  public
    procedure Connect;
  end;

implementation

{$R *.dfm}

procedure TSenderForm.Connect;
begin
  cbWide.OnExit:= ModeLater;
  ModeCalled(edName);
end;

procedure TSenderForm.ModeChange(Sender: TObject);
begin
  Tag:= TCombo(Sender).ItemIndex;
end;

procedure TSenderForm.ModeExit(Sender: TObject);
begin
  Tag:= TCombo(Sender).ItemIndex; // HIT unsafe-typecast-without-is
end;

procedure TSenderForm.ModeLater(Sender: TObject);
begin
  Tag:= TCombo(Sender).ItemIndex; // HIT unsafe-typecast-without-is
end;

procedure TSenderForm.ModeCalled(Sender: TObject);
begin
  Tag:= TCombo(Sender).ItemIndex; // HIT unsafe-typecast-without-is
end;

procedure TSenderForm.ModeReplaced(Sender: TObject);
begin
  Sender:= edName;
  Tag:= TCombo(Sender).ItemIndex; // HIT unsafe-typecast-without-is
end;

procedure TSenderForm.ModeNested(Sender: TObject);

  procedure Take(Sender: TObject);
  begin
    Tag:= TCombo(Sender).ItemIndex; // HIT unsafe-typecast-without-is
  end;

begin
  Take(edName);
end;

procedure TSenderForm.PartChange(Sender: TObject);
begin
  Tag:= TGrid(Sender).Tag; // HIT unsafe-typecast-without-is
end;

{ an editor of DevExpress calls the events of its Properties with itself as Sender }
procedure TSenderForm.EditorChange(Sender: TObject);
begin
  Tag:= TcxCombo(Sender).ItemIndex;
end;

procedure TSenderForm.EditorBoth(Sender: TObject);
begin
  Tag:= TcxCombo(Sender).ItemIndex; // HIT unsafe-typecast-without-is
end;

procedure TSenderForm.EditorPart(Sender: TObject);
begin
  Tag:= TcxCombo(Sender).ItemIndex; // HIT unsafe-typecast-without-is
end;

procedure TSenderForm.NobodyCalls(Sender: TObject);
begin
  Tag:= TCombo(Sender).ItemIndex; // HIT unsafe-typecast-without-is
end;

procedure TSenderForm.Inherited1(Sender: TObject);
begin
  Tag:= TCombo(Sender).ItemIndex; // HIT unsafe-typecast-without-is
end;

end.
