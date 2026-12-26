unit HMain;

interface

uses
  System.SysUtils, HLib;

type
  TKid = class(TBase)
    procedure Run;
  end;

var
  FCount: string = 'HMain.FCount';
  FOpen : string = 'HMain.FOpen';
  Prop  : string = 'HMain.Prop';

const
  CName = 'HMain.CName';

function FBoth: string;

implementation

function FBoth: string;
begin
  Result:= 'HMain.FBoth';
end;

procedure P(const AId, ATarget: string);
begin
  Writeln(AId, '|', ATarget);
end;

procedure TKid.Run;
begin
  P('field-count', FCount);
  P('field-both', FBoth);
  P('field-open', FOpen);
  P('field-prop', Prop);
  P('field-const', CName);
  FCount:= 'HMain.FCount';
  FCount.Length.ToString;
end;

procedure Late;
var
  Loc: string;
begin
  Loc:= 'x';
  var Q: TProc:= procedure
    type
      TIn = record
        Z: Integer;
      end;
    var
      R: TIn;
    begin
      R.Z:= 1;
      if R.Z = 2 then Writeln;
    end;
  Q();
end;

initialization
  Late;

end.