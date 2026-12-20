unit Web.HTTPApp;

{ Stand-in for the RTL unit Web.HTTPApp: the request file member the taint catalogue names. }

interface

uses
  System.Classes;

type
  TAbstractWebRequestFile = class
  private
    function GetFileName: string;
    function GetStream: TStream;
  public
    property FileName: string read GetFileName;
    property Stream: TStream read GetStream;
  end;

implementation

function TAbstractWebRequestFile.GetFileName: string;
begin
  Result := '';
end;

function TAbstractWebRequestFile.GetStream: TStream;
begin
  Result := nil;
end;

end.
