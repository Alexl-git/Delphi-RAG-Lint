unit DLib;

interface

type
  TA = class
    function Own: string;
    function F(A: Integer): string; overload;
    function G(A: Integer): string; overload;
  end;

  TOldHelper = class helper for TA
    function Own: string;
    function Old: string;
    function Two: string;
    function F(const A: string): string; overload;
    function G(const A: string): string; overload;
  private
    function Hidden: string;
  end;

  TPlainHelper = class helper for TA
    function Plain: string;
  end;

implementation

function TA.Own: string;
begin
  Result:= 'DLib.TA.Own';
end;

function TA.F(A: Integer): string;
begin
  Result:= 'DLib.TA.F';
end;

function TA.G(A: Integer): string;
begin
  Result:= 'DLib.TA.G';
end;

function TOldHelper.G(const A: string): string;
begin
  Result:= 'DLib.TOldHelper.G';
end;

function TOldHelper.Own: string;
begin
  Result:= 'DLib.TOldHelper.Own';
end;

function TOldHelper.Old: string;
begin
  Result:= 'DLib.TOldHelper.Old';
end;

function TOldHelper.Two: string;
begin
  Result:= 'DLib.TOldHelper.Two';
end;

function TOldHelper.F(const A: string): string;
begin
  Result:= 'DLib.TOldHelper.F';
end;

function TOldHelper.Hidden: string;
begin
  Result:= 'DLib.TOldHelper.Hidden';
end;

function TPlainHelper.Plain: string;
begin
  Result:= 'DLib.TPlainHelper.Plain';
end;

end.