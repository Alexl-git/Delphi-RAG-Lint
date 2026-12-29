program StringNames;

uses
  Vcl.Forms,
  uQuiet in 'uQuiet.pas',
  uHolder in 'uHolder.pas' {HolderForm},
  uStore in 'uStore.pas' {StoreData: TDataModule};

begin
  Application.CreateForm(TStoreData, StoreData);
  Application.CreateForm(THolderForm, HolderForm);
  Application.Run;
end.
