unit uTxtUses;

{ RAWBYTESAV24 fixture: a commented-out unit inside a leading-comma uses list
  leaves an empty piece between two commas (`Vcl.Forms // Old,` then `, Vcl.Dialogs`).
  The hardcoded-string scan splits that piece and must not index an empty array. }

interface

uses
  System.SysUtils
  , Vcl.Forms // OldUnit,
  , Vcl.Dialogs;

procedure Hello;

implementation

procedure Hello;
begin
  ShowMessage('Hello there, operator');
end;

end.