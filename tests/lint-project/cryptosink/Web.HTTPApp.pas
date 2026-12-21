unit Web.HTTPApp;

{ Stand-in for the RTL unit Web.HTTPApp: the request members the taint catalogue names. }

interface

uses
  System.Classes;

type
  TWebRequest = class
  private
    FContentFields: TStrings;
    function GetMethod: string;
  public
    property ContentFields: TStrings read FContentFields;
    property Method: string read GetMethod;
  end;

implementation

function TWebRequest.GetMethod: string;
begin
  Result := '';
end;

end.
