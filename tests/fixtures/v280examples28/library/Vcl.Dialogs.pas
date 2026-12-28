unit Vcl.Dialogs;

{ Stand-in for the VCL unit: just the declarations the rule examples need. }

interface

uses
  System.Classes;

type
  TCommonDialog = class(TComponent)
  public
    function Execute: Boolean; virtual;
  end;

  TOpenDialog = class(TCommonDialog)
  private
    FFileName: string;
  published
    property FileName: string read FFileName write FFileName;
  end;

  TSaveDialog = class(TOpenDialog)
  end;

procedure ShowMessage(const AText: string);

implementation

function TCommonDialog.Execute: Boolean;
begin
  Result := False;
end;

procedure ShowMessage(const AText: string);
begin
end;

end.
