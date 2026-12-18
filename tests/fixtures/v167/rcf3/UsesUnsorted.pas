unit UsesUnsorted;

{ uses-not-alphabetical intent gate NEAR-MISS (default threshold 80, 1.70.1 USESALPHA): the IDE's own VCL-form clause.
  Only 2 of its 6 same-group pairs are in order (33 %): the unit follows no alphabetical policy -> silent. Under the strict
  policy (threshold 0) it fires on lines 10 (Winapi.Messages), 10 (System.Classes) and 11 (Vcl.Controls). }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs;

procedure Run;

implementation

procedure Run;
begin
end;

end.
