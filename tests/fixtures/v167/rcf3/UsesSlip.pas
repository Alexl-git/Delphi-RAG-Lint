unit UsesSlip;

{ uses-not-alphabetical intent gate POSITIVE (default threshold 80, 1.70.1 USESALPHA): 5 of the unit's 6 same-group pairs
  are in order (83 %): the unit keeps its uses sorted, so the one slip is reported -- line 16 (System.IOUtils after
  System.Types). }

interface

uses
  System.Classes, System.Generics.Collections, System.SysUtils,
  Vcl.Controls, Vcl.Forms;

implementation

uses
  System.Types, System.IOUtils,
  Alpha, Bravo, Charlie;

end.
