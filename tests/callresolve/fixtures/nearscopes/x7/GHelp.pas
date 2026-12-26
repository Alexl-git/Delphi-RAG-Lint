unit GHelp;

interface

uses
  GLib;

type
  TAHelper = class helper for TA
    function Own: string;
    function Extra: string;
    function K(A: Integer): string; overload;
  end;

  TTwoFar = class helper for TTwo
    function Own: string;
    function Far: string;
  end;

function Extra: string;
function Far: string;

implementation

function Extra: string;
begin
  Result:= 'GHelp.Extra';
end;

function Far: string;
begin
  Result:= 'GHelp.Far';
end;

function TAHelper.Own: string;
begin
  Result:= 'GHelp.TAHelper.Own';
end;

function TAHelper.Extra: string;
begin
  Result:= 'GHelp.TAHelper.Extra';
end;

function TAHelper.K(A: Integer): string;
begin
  Result:= 'GHelp.TAHelper.K';
end;

function TTwoFar.Own: string;
begin
  Result:= 'GHelp.TTwoFar.Own';
end;

function TTwoFar.Far: string;
begin
  Result:= 'GHelp.TTwoFar.Far';
end;

end.