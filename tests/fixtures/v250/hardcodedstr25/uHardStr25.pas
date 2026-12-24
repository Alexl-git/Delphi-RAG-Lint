unit uHardStr25;

{ 2.5 HARDCODEDSTR25 fixture: lines 18-21 are the four FP shapes (silent), lines 24-29 are the positive controls (each fires once). }

interface

procedure Work(AFolder: TObject; var p_Tracer: string);

implementation

uses
  System.SysUtils, Vcl.Forms;

procedure Work(AFolder: TObject; var p_Tracer: string);
begin
  if AFolder = nil then
  begin
    MyFolder.PartNmbr:= 'ALEX TEST';
    p_Tracer:= p_Tracer + ' Est %NC' + ' (Z1.9,B5)=';
    DLT('hover', 'resolving index DBs raised: ' + E.Message);
    if ManifestWriteRefused('index --all', Manifest) then Exit;
  end;
  begin
    ShowMessage('Unable to save the inspection');
    MyFolder.Note:= 'Please check the lot number';
    Panel.Caption:= 'SAVE THE FILE NOW';
    pnlTracer.Caption:= 'Generic plan until lot size entered';
    raise Exception.Create('Inspection is still in progress');
    ShowMessage('Run index --all first');
  end;
end;

end.
