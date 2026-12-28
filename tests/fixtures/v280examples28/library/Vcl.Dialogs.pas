unit Vcl.Dialogs;

{ Stand-in for the VCL unit: just the declarations the rule examples need. }

interface

uses
  System.Classes;

type
  TCommonDialog = class(TComponent)
  end;

  TOpenDialog = class(TCommonDialog)
  end;

  TSaveDialog = class(TOpenDialog)
  end;

procedure ShowMessage(const AText: string);

implementation

procedure ShowMessage(const AText: string);
begin
end;

end.
