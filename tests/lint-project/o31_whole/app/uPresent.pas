unit uPresent; // OK dfm-component-unused @uPresent.dfm:10
// HIT dfm-component-unused @uPresent.dfm:15
// OK dfm-component-unused @uPresent.dfm:19

interface

uses
  Classes, Forms;

type
  TControl = class(TComponent)
  end;

  TTreeBox = class(TControl)
  end;

  TBoxPresenter = class(TComponent)
  end;

  TFIBErrorHandler = class(TComponent)
  end;

  TPresent = class(TForm)
    Box: TTreeBox;
    Presenter: TBoxPresenter;
    IdlePresenter: TBoxPresenter;
    Handler: TFIBErrorHandler;
  end;

implementation

{$R *.dfm}

end.