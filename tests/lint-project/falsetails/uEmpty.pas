unit uEmpty;

{ 2.18, empty-except: silent where try-except-swallowed is, and nowhere else. }

interface

uses
  System.Classes;

procedure NameForDebugger;
procedure Rebuilt(AStream: TStream);
procedure Closed(AStream: TStream);
procedure Written(AStream: TStream);

implementation

uses
  Winapi.Windows;

const
  MS_VC_EXCEPTION = $406D1388;

procedure NameForDebugger;
begin
  try
    RaiseException(MS_VC_EXCEPTION, 0, 0, nil);
  except
  end;
end;

{ the first error goes on }
procedure Rebuilt(AStream: TStream);
begin
  try
    AStream.Position:= 0;
  except
    try
      AStream.Free;
    except
    end;
    raise;
  end;
end;

procedure Closed(AStream: TStream);
begin
  try
    AStream.Free; // HIT+1 empty-except
  except
  end;
end;

procedure Written(AStream: TStream);
begin
  try
    AStream.Position:= 0;
  except
    try
      AStream.Position:= 1; // HIT+1 empty-except
    except
    end;
    raise;
  end;
end;

end.