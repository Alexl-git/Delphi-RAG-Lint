unit uMain;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, uPart;

const
  { looked up in this form and in the child form: a name that one of them has is right }
  Shared: array[0..2] of string = ('OkCaption', 'OkOnlyInChild', 'HitShared');

type
  TMainForm = class(TForm)
    OkCaption: TLabel;
    OkBevel: TBevel;
    PartHere: TPart;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
  private
    procedure MakeNamed(const pName: string);
    procedure Colour(pIndex: Integer);
    procedure InTurn;
  end;

var
  MainForm: TMainForm;

implementation

uses
  System.SysUtils, uChild;

{$R *.dfm}

const
  Bevels: array[0..1, 0..2] of string = (('OkCaption', 'OkBevel', ''), ('okbevel', 'HitDeletedBevel', 'OkInPart'));
  Heading = 'HitHeading';
  Empty: array[0..1] of string = ('', '');

procedure TMainForm.MakeNamed(const pName: string);
begin
  var Made:= TLabel.Create(Self);
  Made.Name:= pName;
end;

procedure TMainForm.FormCreate(Sender: TObject);
begin
  var Made:= TLabel.Create(Self);
  Made.Name:= 'OkMade';
  for var Row:= 0 to 3 do
  begin
    Made:= TLabel.Create(Self);
    Made.Name:= 'OkRow' + IntToStr(Row);
    Made:= TLabel.Create(Self);
    Made.Name:= Format('OkCell%d', [Row]);
  end;
  MakeNamed('OkByRoutine');
  with TLabel.Create(Self) do
    Name:= 'OkMadeInWith';
end;

procedure TMainForm.FormShow(Sender: TObject);
begin
  { FindComponent('OkInAComment') }
  FindComponent('OkCaption').Free;
  FindComponent('OKCAPTION').Free;
  FindComponent('OkMade').Free;
  FindComponent('OkMadeInWith').Free;
  FindComponent('OkRow2').Free;
  FindComponent('OkCell2').Free;
  FindComponent('OkByRoutine').Free;
  FindComponent('OkInPart').Free;
  FindComponent('OkOnlyInChild').Free;
  { the name of a form that this one owns }
  FindComponent('ChildForm').Free;
  FindComponent('OkComputed' + IntToStr(1)).Free;
  FindComponent(Format('OkFormat%d', [1])).Free;
  Owner.FindComponent('OkOfTheOwner').Free;
  Application.FindComponent('OkOfTheApplication').Free;
  FindComponent('HitPlain').Free;
  Self.FindComponent( 'HitSelf' ).Free;
  FindComponent(Heading).Free;
  PartHere.FindComponent('OkInPart').Free;
  PartHere.FindComponent('HitInPart').Free;
  if FindComponent('HitAsked') <> nil then
    Close;
  with PartHere do
    FindComponent('OkInsideWith').Free;
end;

procedure TMainForm.Colour(pIndex: Integer);
const
  Own: array[0..1] of string = ('OkBevel', 'HitLocalArray');
begin
  for var I:= 0 to 1 do
    for var J:= 0 to 2 do
      if Bevels[I, J] <> '' then
        FindComponent(Bevels[I, J]).Tag:= 1;
  FindComponent(Own[pIndex]).Tag:= 2;
  FindComponent(Empty[pIndex]).Tag:= 2;
  FindComponent(Shared[pIndex]).Tag:= 3;
end;

procedure TMainForm.InTurn;
const
  Turns: array[0..1] of string = ('OkCaption', 'HitTurn');
begin
  for var Each in Turns do
    FindComponent(Each).Tag:= 4;
  { found in the owner or here }
  var Found:= FindComponent('OkHereOrThere');
  if Found = nil then
    Found:= Owner.FindComponent('OkHereOrThere');
  Found.Free;
end;

end.
