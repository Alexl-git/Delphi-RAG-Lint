unit uHeir;

interface

uses
  uParent;

type
  { hides a button of its parent: that is how an heir leaves a command out }
  THeirForm = class(TParentForm)
  end;

implementation

{$R *.dfm}

end.
