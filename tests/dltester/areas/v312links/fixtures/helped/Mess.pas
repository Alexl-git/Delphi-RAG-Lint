unit Mess;
interface
type
  TA = record Msg: Cardinal; end;
  TB = record Msg: Cardinal; end;
  TBase = class
    procedure WMSize(var M: TA); message 5;
    procedure WMOther(var M: TA); message 6;
    procedure WMOdd(var M: TA); message 7;
    procedure WMLate(var M: TA); message 9;
  end;
  TMid = class(TBase)
    procedure WMSize(var M: TB); message 5;
    procedure WMOther(var M: TB); message 8;
  end;
  TTop = class(TMid)
    procedure WMSize(var M: TA); message 5;
    procedure WMOther(var M: TA); message 6;
    procedure WMStrange(var M: TA); message 7;
    procedure WMLate(var M: TB);

      // the message stands behind an empty line
      message 9; // of its own
  end;
procedure Go;
implementation
procedure TBase.WMSize(var M: TA); begin Writeln('base size') end;
procedure TBase.WMOther(var M: TA); begin Writeln('base other') end;
procedure TBase.WMOdd(var M: TA); begin Writeln('base odd') end;
procedure TMid.WMSize(var M: TB); begin Writeln('mid size') end;
procedure TMid.WMOther(var M: TB); begin Writeln('mid other') end;
procedure TTop.WMSize(var M: TA); begin inherited; end;
procedure TTop.WMOther(var M: TA); begin inherited; end;
procedure TTop.WMStrange(var M: TA); begin inherited; end;
procedure TBase.WMLate(var M: TA); begin Writeln('base late') end;
procedure TTop.WMLate(var M: TB); begin inherited; end;
procedure Go;
var T: TTop; A: TA;
begin T:= TTop.Create; A.Msg:= 5; T.Dispatch(A); A.Msg:= 6; T.Dispatch(A); A.Msg:= 7; T.Dispatch(A); end;
end.
