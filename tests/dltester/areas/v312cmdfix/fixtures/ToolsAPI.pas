unit ToolsAPI;

{ The part of ToolsAPI that DragLint.Plugin.OptionsCall uses, with the GUIDs of RAD Studio 13. }

interface

type
  IOTAEnvironmentOptions = interface
    ['{9C0E91FC-FA5A-11D1-AB28-00C04FB16FB3}']
  end;

  IOTAEnvironmentOptions140 = interface
    ['{9C0E91FB-FA5A-11D1-AB28-00C04FB16FB3}']
    procedure EditOptions(const Area: string; const PageCaption: string = '');
  end;

  IOTAServices = interface
    ['{D1358CFB-9B5C-4E6C-BC4B-C6D06C6689C1}']
    function GetEnvironmentOptions: IOTAEnvironmentOptions;
  end;

implementation

end.
