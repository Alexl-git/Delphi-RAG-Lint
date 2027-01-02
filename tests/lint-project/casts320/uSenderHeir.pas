unit uSenderHeir;

{ 2.20: this form inherits a handler of uSender and gives it to a component of another class. }

interface

uses
  uBase, uSender;

type
  THeirForm = class(TSenderForm)
    edMore: TEdit;
  end;

implementation

{$R *.dfm}

end.
