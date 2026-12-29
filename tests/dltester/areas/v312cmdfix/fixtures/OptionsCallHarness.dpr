program OptionsCallHarness;

{$APPTYPE CONSOLE}

{ Opens the options page against a RAD Studio of its own making: the options object answers, the services object alone does not. }

uses
  ToolsAPI,
  DragLint.Plugin.OptionsCall;

type
  TOptions = class(TInterfacedObject, IOTAEnvironmentOptions, IOTAEnvironmentOptions140)
    procedure EditOptions(const Area: string; const PageCaption: string);
  end;

  TOldOptions = class(TInterfacedObject, IOTAEnvironmentOptions)
  end;

  TServices = class(TInterfacedObject, IOTAServices)
    FOld: Boolean;
    function GetEnvironmentOptions: IOTAEnvironmentOptions;
  end;

procedure TOptions.EditOptions(const Area: string; const PageCaption: string);
begin
  Writeln('opened [', Area, '] [', PageCaption, ']');
end;

function TServices.GetEnvironmentOptions: IOTAEnvironmentOptions;
begin
  if FOld then Result:= TOldOptions.Create else Result:= TOptions.Create;
end;

procedure Say(const pWhich: string; pOpened: Boolean);
begin
  Writeln(pWhich, ': ', pOpened);
end;

begin
  var Services: TServices:= TServices.Create;
  var Keep: IInterface:= Services;
  Say('new', OpenOptionsPage(Keep, OPTIONS_PAGE_GENERAL));
  Services.FOld:= True;
  Say('old', OpenOptionsPage(Keep, OPTIONS_PAGE_GENERAL));
  Say('none', OpenOptionsPage(nil, OPTIONS_PAGE_GENERAL));
end.
