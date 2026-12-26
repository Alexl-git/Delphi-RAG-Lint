unit uPicForm;

interface

uses
  System.Classes, LibGraphics, LibBoxes, NotIndexedPictures;

type
  TfrmPic = class(TForm)
    Logo: TPicture;
    Frame: TBox;
  end;

implementation

{$R *.dfm}

end.
