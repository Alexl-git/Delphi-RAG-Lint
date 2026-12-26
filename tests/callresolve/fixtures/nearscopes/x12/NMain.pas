unit NMain;

interface

uses
  Thing, Panel9;

type
  TNsThing = class(TThing)
    procedure Go;
  end;

  TNsPanel = class(TPanel9)
    procedure Go;
  end;

procedure Run;

implementation

procedure P(const AId, AText: string);
begin
  Writeln(AId, '|', AText);
end;

procedure TNsThing.Go;
begin
  P('inherited', One);
end;

procedure TNsPanel.Go;
begin
  P('panel', Paint);
end;

procedure Defines;
begin
  {$IFDEF FROM_PLAIN} P('plain', Free1); {$ENDIF}
  {$IFDEF FROM_REPLACED} P('replaced', Free1); {$ENDIF}
  {$IFDEF FROM_BASE} P('base', Free1); {$ENDIF}
  {$IFDEF FROM_DEBUG} P('debug', Free1); {$ENDIF}
  {$IFDEF FROM_RELEASE} P('release', Free1); {$ENDIF}
  {$IFDEF FROM_WIN32} P('win32', Free1); {$ENDIF}
  {$IFDEF FROM_BOTH} P('both', Free1); {$ENDIF}
  {$IFDEF FROM_LATE} P('late', Free1); {$ENDIF}
end;

procedure Run;
var
  LThing: TThing;
  LRec: TRec;
begin
  LThing:= TNsThing.Create;
  P('variable', LThing.One);
  P('record', LRec.Two);
  P('routine', Free1);
  TNsThing(LThing).Go;
  TNsPanel.Create.Go;
  Defines;
end;

end.
