unit Vcl.Dialogs;

interface

uses
  System.Classes;

type
  TCommonDialog = class(TComponent)
  public
    function Execute: Boolean; virtual;
  end;
  TOpenDialog = class(TCommonDialog)
  end;

implementation

end.
