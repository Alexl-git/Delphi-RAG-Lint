unit AMain;

{ A name declared inside an anonymous method ends with it: after the method the same name means what it meant before. }

interface

type
  TBox = class
    function Memb: string;
    procedure Run;
  end;

function Loc: string;
function Par: string;
function Inl: string;
function Deep: string;
function Memb: string;
function Con: string;
procedure RunPlain;

implementation

uses
  System.SysUtils;

function Loc: string;
begin
  Result:= 'AMain.Loc';
end;

function Par: string;
begin
  Result:= 'AMain.Par';
end;

function Inl: string;
begin
  Result:= 'AMain.Inl';
end;

function Deep: string;
begin
  Result:= 'AMain.Deep';
end;

function Memb: string;
begin
  Result:= 'AMain.Memb';
end;

function Con: string;
begin
  Result:= 'AMain.Con';
end;

function TBox.Memb: string;
begin
  Result:= 'AMain.TBox.Memb';
end;

procedure P(const AId, ATarget: string);
begin
  Writeln(AId, '|', ATarget);
end;

procedure Take(const AProc: TProc<string>);
begin
  AProc('x');
end;

procedure RunPlain;
var
  F: TProc<string>;
begin
  P('before-loc', Loc);
  P('before-par', Par);
  F:= procedure(Par: string)
    const
      Con = 'c';
    var
      Loc: string;
    begin
      Loc:= Par + Con;
      var Inl: string:= Loc;
      Take(procedure(Deep: string)
        begin
          Inl:= Deep;
        end);
      P('inside-deep', Deep);
      if Inl = '' then Writeln;
    end;
  F('x');
  P('after-loc', Loc);
  P('after-par', Par);
  P('after-inl', Inl);
  P('after-deep', Deep);
  P('after-con', Con);
  Take(procedure(Par: string) begin if Par = '' then Writeln; end); P('same-line-par', Par);
  F:= procedure(Other: string)
    begin
      P('second-loc', Loc);
      P('second-par', Par);
      P('second-inl', Inl);
    end;
  F('y');
end;

procedure TBox.Run;
begin
  Take(procedure(S: string)
    var
      Memb: string;
    begin
      Memb:= S;
      if Memb = '' then Writeln;
    end);
  P('method-after', Memb);
  P('method-after-self', Self.Memb);
end;

end.